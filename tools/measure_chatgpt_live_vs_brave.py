#!/usr/bin/env python3
"""Compare live ChatGPT render and prompt-answer latency between Vox and Brave.

Each browser gets its own private, logged-out profile that persists across
its trials, so after an unmeasured warm-up visit every measured trial is a
returning visit (HTTP cache, compiled code caches, cookies). Trials alternate
between the browsers. Each trial launches a fresh process, waits for the
composer, types the prompt, presses Return and waits for an answer naming
Rome. Times are wall-clock seconds from process launch, observed by polling:
Vox through its native capture audit (VOX_NATIVE_OBSERVATION_INTERVAL_MS) and
Brave through CDP Runtime.evaluate at the same interval. Typing uses native
key events in Vox (injected driver) and CDP input events in Brave; submit
times are taken when Return is sent.

ChatGPT needs the user's SOCKS proxy in both browsers. Wall-clock results
depend on host load; every row records the load average.
"""
import argparse
import json
import os
from pathlib import Path
import socket
import statistics
import subprocess
import sys
import time
import urllib.request

sys.path.insert(0, str(Path(__file__).resolve().parent))
from measure_browser_instructions import CDP  # noqa: E402
from measure_chatgpt_engines import Driver, build_js_engine_driver  # noqa: E402
from test_chatgpt_libjs_guest import (SELECTORS, composer_window_point, use_laptop_display,  # noqa: E402
                                      visible_elements)

ROOT = Path(__file__).resolve().parents[1]
URL = 'https://chatgpt.com/'
BRAVE = Path('/Applications/Brave Browser.app/Contents/MacOS/Brave Browser')
WIDTH, HEIGHT = 1024, 880

BRAVE_STATE = r"""(() => {
  const editor = document.querySelector('#prompt-textarea, #mobile-composer-prompt, textarea[name=prompt-textarea]');
  const rect = editor && document.readyState === 'complete' ? editor.getBoundingClientRect() : null;
  const text = selector => [...document.querySelectorAll(selector)].map(node => node.textContent).join('\n');
  const main = document.querySelector('main');
  return JSON.stringify({
    href: location.href, ready: document.readyState,
    editor: !!(rect && rect.width > 0 && rect.height > 0),
    focused: !!editor && (document.activeElement === editor || editor.contains(document.activeElement)),
    composer: editor ? (editor.value !== undefined ? editor.value : editor.textContent) : '',
    user: text('[data-message-author-role=user]'),
    assistant: text('[data-message-author-role=assistant]'),
    main: main ? main.innerText : '',
    stop: !!document.querySelector('button[data-testid=stop-button], button[aria-label="Stop generating"]'),
    alert: text('[role=alert]').slice(0, 300),
  });
})()"""


def clean_environment():
    return {k: v for k, v in os.environ.items()
            if not k.startswith(('VOX_', 'LADYBIRD_', 'JSC_', 'GC_', 'DYLD_')) and 'proxy' not in k.lower()}


def vox_state(audit):
    def texts(name):
        return [element['text'].strip() for element in visible_elements(audit, name)]
    editors = visible_elements(audit, 'editor')
    focus = (audit.get('active_element') or {}).get('id')
    editor = editors[0] if editors else None
    return dict(
        href=audit.get('url', ''), ready=audit.get('ready'), editor=bool(editor),
        focused=bool(editor and focus and editor['attributes'].get('id') == focus),
        composer=((editor or {}).get('input') or {}).get('value', (editor or {}).get('text', '')),
        user='\n'.join(texts('user')), assistant='\n'.join(texts('assistant')),
        main='\n'.join(texts('paragraphs')), stop=bool(visible_elements(audit, 'stop')),
        alert='\n'.join(texts('sign_in_alert')))


def answer_text(state):
    return state['assistant'] + '\n' + state['main']


class Milestones:
    def __init__(self, prompt):
        self.prompt = prompt
        self.times = {}
        self.submit = None
        self.submit_unix = None
        self.last = None

    def note(self, t, state):
        self.last = state
        def mark(name, condition):
            if condition and name not in self.times:
                self.times[name] = t
        mark('dom_complete', state['ready'] == 'complete')
        mark('composer', state['ready'] == 'complete' and state['editor'])
        if self.submit is not None:
            mark('user_message', self.prompt in (state['user'] + '\n' + state['main']))
            mark('assistant_text', state['assistant'].strip() != '')
            mark('rome', 'Rome' in answer_text(state))
            mark('complete', 'Rome' in answer_text(state) and not state['stop'])


def wait_until(poll, interval, timeout, predicate, stage):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        state = poll()
        if state is not None:
            lowered = (state['alert'] + ' ' + state['main'][:400]).lower()
            if 'unusual activity' in lowered or 'something went wrong' in lowered:
                raise RuntimeError('Service refused the query: ' + lowered[:200])
            if predicate(state):
                return state
        time.sleep(interval)
    raise TimeoutError('Timed out waiting for ' + stage)


def guarded(output, command):
    return [sys.executable, str(ROOT / 'tools/run_memory_bounded.py'), '--lock', str(output / 'guard.lock'),
            '--report', str(output / 'guard.json'), '--', *command]


def run_vox(args, output, profile, start_milestones):
    control = output / 'control'
    control.mkdir()
    audit = output / 'audit.json'
    config = output / 'audit-config.json'
    config.write_text(json.dumps(dict(selectors=SELECTORS)))
    if args.vox_executable:
        executable = args.vox_executable
    else:
        receipt = json.loads((ROOT / 'Build/production-build/latest.json').read_text())
        executable = Path(receipt['executable'])
    environment = clean_environment()
    environment.update(VOX_TEST_WINDOW='1', VOX_PROFILE_DIR=str(profile / 'profile'),
                       LADYBIRD_CACHE_DIR=str(profile / 'cache'), VOX_COOKIE_FILE='',
                       VOX_PROXY=args.vox_proxy, VOX_CAPTURE_AUDIT_CONFIG=str(config),
                       VOX_CAPTURE_AUDIT_PATH=str(audit),
                       VOX_NATIVE_OBSERVATION_INTERVAL_MS=str(int(args.interval * 1000)),
                       VOX_JS_DRIVER_DIR=str(control), VOX_JS_DRIVER_ORIGIN=URL)
    # Diagnostic variables; '{output}' expands to this trial's directory.
    environment.update({k: v.replace('{output}', str(output)) for k, v in json.loads(args.vox_env).items()})
    # Inject the driver into Vox only, not into the memory guard's interpreter.
    command = guarded(output, ['/usr/bin/env', 'DYLD_INSERT_LIBRARIES=' + str(args.driver),
                               str(executable), '--enable-javascript', '--js-engine=libjs',
                               f'--window-width={WIDTH}', f'--window-height={HEIGHT}', URL])
    driver = Driver(control)
    milestones = start_milestones
    log = (output / 'browser.log').open('wb')
    started = time.monotonic()
    process = subprocess.Popen(command, env=environment, stdout=log, stderr=subprocess.STDOUT)
    last_mtime = [0]
    latest = [None]

    def poll():
        if process.poll() is not None:
            raise RuntimeError('Vox exited')
        try:
            stat = audit.stat()
            if stat.st_mtime_ns == last_mtime[0]:
                return None
            data = json.loads(audit.read_text())
            last_mtime[0] = stat.st_mtime_ns
        except (OSError, ValueError):
            return None
        latest[0] = data
        state = vox_state(data)
        milestones.note(time.monotonic() - started, state)
        return state
    try:
        driver.wait('window', 60)
        state = wait_until(poll, 0.02, args.load_timeout, lambda s: s['ready'] == 'complete' and s['editor'],
                           'the composer')
        # As a user would: click the composer when the page did not focus it,
        # again if the click landed before the page's handlers were attached.
        attempts = 0
        while not state['focused']:
            attempts += 1
            if attempts > 15:
                raise RuntimeError('The composer did not take focus')
            x, y = composer_window_point(latest[0])
            driver.request('click', f'{x} {y}')
            try:
                state = wait_until(poll, 0.02, 1, lambda s: s['focused'], 'the focused composer')
            except TimeoutError:
                state = vox_state(latest[0])
        if state['composer'].strip():
            raise RuntimeError('The composer restored a draft: %r' % state['composer'][:80])
        if args.no_submit:
            # A load-only baseline for diagnostics that report per visit.
            time.sleep(args.settle)
            return started, process, log, driver, None
        # Slow diagnostic builds can show the server-rendered composer before
        # the app attaches its input handlers.
        time.sleep(args.type_delay)
        driver.request('type', args.prompt, timeout=30)
        wait_until(poll, 0.02, 15, lambda s: s['composer'].strip() == args.prompt, 'the typed prompt')
        if args.type_only:
            # A typing baseline: the visit's costs without the submit and answer.
            time.sleep(args.settle)
            return started, process, log, driver, None
        milestones.submit = time.monotonic() - started
        milestones.submit_unix = time.time()
        driver.request('type', '\r')
        wait_until(poll, 0.02, args.answer_timeout, lambda s: 'Rome' in answer_text(s) and not s['stop'],
                   'a complete answer naming Rome')
        return started, process, log, driver, None
    except Exception as error:
        return started, process, log, driver, error


def stop_vox(process, log, driver):
    # Close the window so the runtime shuts down normally (per-visit
    # diagnostics report at close); quit directly only if it does not exit.
    try:
        driver.request('close', timeout=5)
        process.wait(timeout=20)
    except Exception:
        try:
            driver.request('quit', timeout=5)
        except Exception:
            pass
    try:
        process.wait(timeout=20)
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait()
    log.close()


def free_port():
    with socket.socket() as sock:
        sock.bind(('127.0.0.1', 0))
        return sock.getsockname()[1]


def page_target(port, timeout=30):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        try:
            targets = json.loads(urllib.request.urlopen(f'http://127.0.0.1:{port}/json', timeout=2).read())
            pages = [t for t in targets if t.get('type') == 'page' and t.get('url', '').startswith('https://chatgpt.com')]
            if pages:
                return pages[0]['webSocketDebuggerUrl']
        except OSError:
            pass
        time.sleep(0.05)
    raise TimeoutError('Brave page target')


def run_brave(args, output, profile, milestones):
    port = free_port()
    command = guarded(output, [str(BRAVE), '--user-data-dir=' + str(profile / 'brave'), '--no-first-run',
                               '--no-default-browser-check', f'--remote-debugging-port={port}',
                               f'--window-size={WIDTH},{HEIGHT}', '--window-position=40,40',
                               '--proxy-server=' + args.brave_proxy, URL])
    log = (output / 'browser.log').open('wb')
    started = time.monotonic()
    process = subprocess.Popen(command, env=clean_environment(), stdout=log, stderr=subprocess.STDOUT)
    cdp = None
    try:
        cdp = CDP(page_target(port))
        next_poll = [0.0]

        def poll():
            if time.monotonic() < next_poll[0]:
                return None
            next_poll[0] = time.monotonic() + args.interval
            try:
                result = cdp.call('Runtime.evaluate', {'expression': BRAVE_STATE, 'returnByValue': True})
                state = json.loads(result['result']['value'])
            except (KeyError, ValueError, RuntimeError):
                return None
            milestones.note(time.monotonic() - started, state)
            return state
        wait_until(poll, 0.01, args.load_timeout, lambda s: s['ready'] == 'complete' and s['editor'], 'the composer')
        # Focus the composer and select any restored draft so the prompt replaces it.
        cdp.call('Runtime.evaluate', {'expression': "(() => { const e = document.querySelector('#prompt-textarea, "
                 "#mobile-composer-prompt, textarea[name=prompt-textarea]'); if (!e) return 0; e.focus();"
                 " if (e.select) e.select(); else document.execCommand('selectAll'); return 1 })()"})
        # ChatGPT restores an unsent draft after focus; clear it with real keys.
        time.sleep(0.5)
        for kind in ('keyDown', 'keyUp'):
            cdp.call('Input.dispatchKeyEvent', {'type': kind, 'key': 'a', 'code': 'KeyA', 'modifiers': 4,
                                                'windowsVirtualKeyCode': 65, 'commands': ['selectAll'] if kind == 'keyDown' else []})
        for kind in ('keyDown', 'keyUp'):
            cdp.call('Input.dispatchKeyEvent', {'type': kind, 'key': 'Backspace', 'code': 'Backspace',
                                                'windowsVirtualKeyCode': 8})
        cdp.call('Input.insertText', {'text': args.prompt})
        wait_until(poll, 0.01, 15, lambda s: s['composer'].strip() == args.prompt, 'the typed prompt')
        button_expression = ("(() => { const b = "
                          "document.querySelector('[data-testid=send-button], #composer-submit-button, "
                          "button[aria-label=\\'Send message\\'], button[aria-label=\\'Send prompt\\']'); if (!b || b.disabled) return null; const r = "
                          "b.getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2] })()")
        button = cdp.call('Runtime.evaluate', {'returnByValue': True, 'expression': button_expression})
        point = button.get('result', {}).get('value')
        # The send button can be disabled until the app accepts the input.
        enable_deadline = time.monotonic() + 5
        while point is None and time.monotonic() < enable_deadline:
            time.sleep(0.1)
            button = cdp.call('Runtime.evaluate', {'returnByValue': True, 'expression': button_expression})
            point = button.get('result', {}).get('value')
        milestones.submit = time.monotonic() - started
        milestones.submit_unix = time.time()
        if point:
            # A trusted click on the send button, as a user would.
            for kind in ('mousePressed', 'mouseReleased'):
                cdp.call('Input.dispatchMouseEvent', {'type': kind, 'x': point[0], 'y': point[1],
                                                      'button': 'left', 'clickCount': 1})
        else:
            for kind in ('keyDown', 'keyUp'):
                event = {'type': kind, 'key': 'Enter', 'code': 'Enter', 'windowsVirtualKeyCode': 13,
                         'nativeVirtualKeyCode': 13}
                if kind == 'keyDown':
                    event['text'] = '\r'
                cdp.call('Input.dispatchKeyEvent', event)
        wait_until(poll, 0.01, args.answer_timeout, lambda s: 'Rome' in answer_text(s) and not s['stop'],
                   'a complete answer naming Rome')
        error = None
    except Exception as failure:
        error = failure
    try:
        if cdp:
            cdp.call('Browser.close')
    except Exception:
        pass
    try:
        process.wait(timeout=20)
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait()
    log.close()
    return error


def trial(args, browser, index):
    output = args.output / f'{index:02d}-{browser}'
    output.mkdir(parents=True)
    profile = args.output / 'profiles'
    profile.mkdir(exist_ok=True)
    milestones = Milestones(args.prompt)
    row = dict(browser=browser, trial=index, load_before=os.getloadavg(), started_unix=time.time())
    if browser == 'vox':
        _, process, log, driver, error = run_vox(args, output, profile, milestones)
        stop_vox(process, log, driver)
    else:
        error = run_brave(args, output, profile, milestones)
    if error and milestones.last:
        row['last_state'] = {k: (v[:400] if isinstance(v, str) else v) for k, v in milestones.last.items()}
    row.update(failure=f'{type(error).__name__}: {error}' if error else None, times=milestones.times,
               submit=milestones.submit, submit_unix=milestones.submit_unix, load_after=os.getloadavg())
    if milestones.submit is not None:
        row['after_submit'] = {name: round(milestones.times[name] - milestones.submit, 3)
                               for name in ('user_message', 'assistant_text', 'rome', 'complete')
                               if name in milestones.times}
    (output / 'row.json').write_text(json.dumps(row, indent=1))
    return row


def summarize(rows):
    summary = {}
    for browser in ('vox', 'brave'):
        good = [r for r in rows if r['browser'] == browser and not r['failure'] and not r.get('warmup')]
        entry = dict(successful=len(good), attempted=len([r for r in rows if r['browser'] == browser]))
        metrics = {'launch_to_composer': lambda r: r['times'].get('composer')}
        for name in ('user_message', 'assistant_text', 'rome', 'complete'):
            metrics['submit_to_' + name] = lambda r, n=name: r.get('after_submit', {}).get(n)
        for name, value in metrics.items():
            values = [v for v in (value(r) for r in good) if v is not None]
            if values:
                entry[name] = dict(median=round(statistics.median(values), 3), min=round(min(values), 3),
                                   max=round(max(values), 3), values=[round(v, 3) for v in values])
        summary[browser] = entry
    return summary


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--pairs', type=int, default=5)
    parser.add_argument('--prompt', default='capital of italy')
    parser.add_argument('--interval', type=float, default=0.15, help='Observation interval in seconds')
    parser.add_argument('--vox-proxy', default='socks5h://127.0.0.1:1337')
    parser.add_argument('--brave-proxy', default='socks5://127.0.0.1:1337')
    parser.add_argument('--load-timeout', type=float, default=90)
    parser.add_argument('--answer-timeout', type=float, default=90)
    parser.add_argument('--laptop-display', action='store_true')
    parser.add_argument('--browsers', default='vox,brave', help='Comma-separated subset of vox,brave')
    parser.add_argument('--no-submit', action='store_true',
                        help='Vox only: load and focus the composer, wait --settle seconds and quit')
    parser.add_argument('--type-only', action='store_true',
                        help='Vox only: type the prompt without sending it, wait --settle seconds and quit')
    parser.add_argument('--settle', type=float, default=8)
    parser.add_argument('--type-delay', type=float, default=0,
                        help='Vox only: seconds to wait after the composer is focused before typing')
    parser.add_argument('--vox-env', default='{}',
                        help="JSON object of extra Vox variables; '{output}' names the trial directory")
    parser.add_argument('--vox-executable', type=Path,
                        help='Vox executable to measure (default: the published production bundle)')
    args = parser.parse_args()
    args.output = args.output.resolve()
    args.output.mkdir(parents=True, exist_ok=False)
    args.driver = args.output / 'js-engine-driver.dylib'
    build_js_engine_driver(args.driver)
    rows = []
    with use_laptop_display(args.laptop_display):
        # One unmeasured visit per browser makes every measured trial a return visit.
        browsers = [b for b in ('vox', 'brave') if b in args.browsers.split(',')]
        for browser in browsers:
            row = trial(args, browser, 0)
            row['warmup'] = True
            rows.append(row)
            print(json.dumps(row), flush=True)
        for pair in range(args.pairs):
            order = browsers if pair % 2 == 0 else list(reversed(browsers))
            for browser in order:
                row = trial(args, browser, 1 + 2 * pair + order.index(browser))
                rows.append(row)
                print(json.dumps({k: row.get(k) for k in ('browser', 'trial', 'failure', 'times', 'after_submit',
                                                          'load_before')}), flush=True)
    summary = summarize(rows)
    (args.output / 'rows.json').write_text(json.dumps(rows, indent=1))
    (args.output / 'summary.json').write_text(json.dumps(summary, indent=1))
    print(json.dumps(summary, indent=1))


if __name__ == '__main__':
    main()
