#!/usr/bin/env python3
"""Verify real tab PIDs, retained documents, crash isolation and native chrome.

Run through tools/run_memory_bounded.py on macOS. Retains logs and snapshots in
--output; browser windows use the display away from the pointer.

--spare-tabs enables the spare new-tab process (off by default in test
windows) and requires Command-T to show the ready spare within
--spare-latency-ms of the key event, measured on the window server.

--fullscreen runs just the native Space handoff and restore-frame check.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import signal
import subprocess
import time


def main():
    repo = Path(__file__).resolve().parent.parent
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--binary', type=Path, default=repo / 'Build/v/Vox.app/Contents/MacOS/Vox')
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--spare-tabs', action='store_true')
    parser.add_argument('--fullscreen', action='store_true')
    parser.add_argument('--spare-latency-ms', type=float, default=150)
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    binary = args.binary.resolve()
    identity_paths = [binary, *sorted(binary.parent.glob('*.dylib'))]
    worker = binary.parent / 'VoxAdblockWorker'
    if worker.is_file():
        identity_paths.append(worker)
    identities = {str(path): hashlib.sha256(path.read_bytes()).hexdigest() for path in identity_paths}
    library = output / 'probe.dylib'
    subprocess.run(['clang', '-dynamiclib', '-fobjc-arc', '-fblocks', '-framework', 'Cocoa',
                    '-framework', 'QuartzCore', str(repo / 'tools/native_browser_tab_process_test.m'),
                    '-o', str(library)], check=True)
    sampler = output / 'tab-switch-sampler'
    subprocess.run(['clang', '-O2', '-framework', 'ApplicationServices',
                    str(repo / 'tools/native_tab_switch_sampler.c'), '-o', str(sampler)], check=True)
    page = output / 'first.html'
    page.write_text('<!doctype html><title>Process First</title><body style="background:#159b53">'
                    '<input id="retained" value="Keep this document">'
                    '<script>window.processIdentity=Math.random();document.title="Process First "+window.processIdentity;</script>')
    second_page = output / 'second.html'
    second_page.write_text('<!doctype html><title>Process Second</title><body style="background:#394cad">Second process')
    profile = output / 'profile'
    profile.mkdir()
    (profile / 'settings.json').write_text(json.dumps({'allow_any_site': True}) + '\n')
    env = dict(os.environ, VOX_TEST_WINDOW='1', VOX_PROFILE_DIR=str(output / 'profile'),
               LADYBIRD_CACHE_DIR=str(output / 'cache'), VOX_TAB_PROBE_DIR=str(output),
               DYLD_INSERT_LIBRARIES=str(library))
    for name in ('VOX_TAB_GROUP', 'VOX_TAB_ID', 'VOX_PROFILE_SCROLL', 'VOX_PROFILE_INSTRUCTIONS',
                 'VOX_SPARE_TAB'):
        env.pop(name, None)
    if args.spare_tabs:
        env['VOX_SPARE_TAB'] = '1'
    spare_checks = []
    log = (output / 'browser.log').open('w')
    root = subprocess.Popen([str(binary), '--window-width=800', '--window-height=684', str(page)],
                            env=env, stdout=log, stderr=subprocess.STDOUT)
    snapshots = []
    known = {root.pid}
    folder = None

    def state():
        nonlocal folder
        if folder is None:
            # Current V uses /tmp; older compilers honor the launcher's TMPDIR.
            roots = {Path('/tmp'), Path(os.environ.get('TMPDIR', '/tmp'))}
            for candidate in (path for root in roots for path in root.glob('vox-tabs-*')):
                try:
                    data = json.loads((candidate / 'state.json').read_text())
                    if any(tab['pid'] == root.pid and tab['url'] == page.as_uri()
                           for tab in data['tabs']):
                        folder = candidate
                        break
                except (OSError, ValueError, KeyError):
                    continue
        if folder is None:
            return None
        try:
            data = json.loads((folder / 'state.json').read_text())
            known.update(tab['pid'] for tab in data['tabs'])
            if spare_pid(data):
                known.add(spare_pid(data))
            return data
        except (OSError, ValueError):
            return None

    def report(pid):
        try:
            return json.loads((output / f'{pid}.json').read_text())
        except (OSError, ValueError):
            return {}

    def wait(description, predicate, timeout=45):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            data = state()
            if data and predicate(data):
                for tab in data['tabs']:
                    window = report(tab['pid'])
                    if window.get('painted'):
                        assert Path(window['executable']).resolve() == binary, window
                snapshots.append({'check': description, 'state': data,
                                  'windows': {pid: report(pid) for pid in sorted(known)}})
                return data
            time.sleep(.05)
        raise AssertionError(f'timed out: {description}; state={state()}; reports={[(pid,report(pid)) for pid in known]}')

    def command(pid, action, **values):
        temporary = output / f'{pid}.command.tmp'
        temporary.write_text(json.dumps(dict(action=action, **values)))
        temporary.replace(output / f'{pid}.command.json')

    def spare_pid(data):
        return (data.get('spare') or {}).get('pid') or 0

    def selected(data):
        return next(tab['pid'] for tab in data['tabs'] if tab['id'] == data['selected'])

    def application_types(pids):
        # LaunchServices' own view: only a "Foreground" application has a Dock
        # icon and an entry in the Cmd-Tab application switcher.
        types, pid = {}, None
        for line in subprocess.run(['lsappinfo', 'list'], capture_output=True, text=True,
                                   check=True).stdout.splitlines():
            line = line.strip()
            if line.startswith('pid = '):
                pid = int(line.split()[2])
                if pid in pids and 'type="' in line:
                    types[pid] = line.split('type="', 1)[1].split('"', 1)[0]
        return types

    def single_switcher_entry(data):
        # Each tab is a process; only the shown tab may be a regular application.
        pids = {tab['pid'] for tab in data['tabs']}
        policies = {pid: report(pid).get('policy') for pid in pids}
        shown = selected(data)
        return (policies == {pid: 0 if pid == shown else 1 for pid in pids} and
                application_types(pids) == {pid: 'Foreground' if pid == shown else 'UIElement'
                                            for pid in pids})

    switches = []
    highlights = []

    def window_orders(pid):
        # (CLOCK_UPTIME_RAW ns, front|out, highlighted tab index) from the probe.
        try:
            lines = (output / f'{pid}.orders').read_text().splitlines()
        except OSError:
            return []
        return [(int(time_ns), kind, int(index)) for time_ns, kind, index in map(str.split, lines)]

    def without_blank(description, source, target, pids, act, done, settle=.3):
        # Every tab owns its own window. A switch or close must never leave the
        # screen without one of the group's windows: that reads as the browser
        # blinking.
        sampling = subprocess.Popen([str(sampler), '30000', *map(str, pids)],
                                    stdout=subprocess.PIPE, text=True)
        time.sleep(.3)
        started = time.clock_gettime_ns(time.CLOCK_UPTIME_RAW)
        act()
        data = wait(description, done)
        time.sleep(settle)
        sampling.terminate()
        lines = sampling.communicate(timeout=10)[0].splitlines()
        (output / f'switch-{len(switches)}.jsonl').write_text(''.join(line + '\n' for line in lines))
        samples = [json.loads(line) for line in lines]
        assert samples and samples[0]['windows'] and samples[0]['windows'][0][0] == source, samples[:3]
        size = samples[0]['windows'][0][3:]
        # Each sample lasts until the next change.
        blank = [(sample['t'], following['t']) for sample, following in zip(samples, samples[1:])
                 if not any(window[3:] == size for window in sample['windows'])]
        if samples and not any(window[3:] == size for window in samples[-1]['windows']):
            blank.append((samples[-1]['t'], None))
        switches.append({'check': description, 'source': source, 'target': target,
                         'samples': len(samples), 'blank_ns': blank})
        assert not blank, f'no tab window on screen (ns intervals): {blank}; {samples}'
        assert {window[0] for window in samples[-1]['windows']} == {target}, samples[-1]
        # The strip must already highlight the shown tab when its window is
        # ordered in, and the replaced window must keep its own highlight
        # until it is ordered out: otherwise the selection visibly flips.
        positions = {tab['pid']: index for index, tab in enumerate(data['tabs'])}
        shown = [order for order in window_orders(target) if order[0] >= started and order[1] == 'front']
        assert shown and shown[-1][2] == positions[target], \
            f'{description}: window ordered in highlighting tab {shown}, expected {positions[target]}'
        hidden = [order for order in window_orders(source) if order[0] >= started and order[1] == 'out']
        assert source not in positions or (hidden and hidden[-1][2] == positions[source]), \
            f'{description}: replaced window highlighted {hidden} when ordered out, expected {positions.get(source)}'
        highlights.append({'check': description, 'shown': shown, 'hidden': hidden})

    def switch_without_blank(source, index, target, pids):
        without_blank(f'switch from {source} to {target} completes', source, target, pids,
                      lambda: command(source, 'select', index=index),
                      lambda s: selected(s) == target and report(target).get('visible') and
                      not any(report(pid).get('visible') for pid in pids if pid != target))

    try:
        wait('initial page rendered', lambda s: report(root.pid).get('painted') and
             report(root.pid).get('title', '').startswith('Process First'))
        assert Path(report(root.pid)['first_image']).resolve() == library, 'probe did not become dyld image zero'
        first_frame = report(root.pid)['frame']
        first_title = report(root.pid)['title']
        if args.fullscreen:
            def completed(pid, event, count=1):
                events = output / f'{pid}.events'
                return events.exists() and events.read_text().count(event) >= count

            def shown_fullscreen(s, pid):
                window = report(pid)
                return (selected(s) == pid and s['shown'] == s['selected'] and
                        window.get('visible') and window.get('fullscreen') and window.get('active'))

            entered = 'NSWindowDidEnterFullScreenNotification'
            exited = 'NSWindowDidExitFullScreenNotification'
            command(root.pid, 'fullscreen')
            wait('green button entered fullscreen', lambda s:
                 shown_fullscreen(s, root.pid) and completed(root.pid, entered))
            command(root.pid, 'new')
            data = wait('foreground tab entered fullscreen', lambda s:
                        len(s['tabs']) == 2 and selected(s) != root.pid and
                        shown_fullscreen(s, selected(s)) and completed(selected(s), entered) and
                        completed(root.pid, exited) and not report(root.pid).get('visible'))
            second = selected(data)
            assert data['frame']['fullscreen']
            command(second, 'select', index=0)
            wait('original tab regained fullscreen', lambda s:
                 shown_fullscreen(s, root.pid) and completed(root.pid, entered, 2) and
                 completed(second, exited) and not report(second).get('visible'))
            command(root.pid, 'fullscreen')
            wait('green button restored original window bounds', lambda s:
                 completed(root.pid, exited, 2) and not report(root.pid).get('fullscreen') and
                 report(root.pid).get('frame') == first_frame)
            print('PASS native fullscreen across new tab, tab switch and restore')
            return

        def opened_new_tab(s):
            return (len(s['tabs']) == 2 and selected(s) != root.pid and
                    report(selected(s)).get('visible') and report(selected(s)).get('painted') and
                    report(selected(s)).get('address_focused') and
                    report(selected(s)).get('title', '').startswith('New Tab') and
                    not report(root.pid).get('visible'))

        if args.spare_tabs:
            was_active = report(root.pid).get('active')
            data = wait('a hidden spare presents its first frame', lambda s: len(s['tabs']) == 1 and
                        (s.get('spare') or {}).get('ready') and report(spare_pid(s)).get('painted') and
                        not report(spare_pid(s)).get('visible'))
            spare = spare_pid(data)
            assert spare not in (root.pid, 0) and all(tab['pid'] != spare for tab in data['tabs'])
            # Starting the spare must not take activation from the shown tab.
            time.sleep(.5)
            assert not was_active or report(root.pid).get('active'), 'the spare took activation'
            assert report(spare).get('policy') == 1, report(spare)
            without_blank('Command-T shows the ready spare', root.pid, spare, [root.pid, spare],
                          lambda: command(root.pid, 'command-new'),
                          lambda s: opened_new_tab(s) and selected(s) == spare)
            samples = [json.loads(line) for line in
                       (output / f'switch-{len(switches) - 1}.jsonl').read_text().splitlines()]
            pressed = int((output / f'{root.pid}.command-time').read_text())
            shown = next(sample['origin'] + sample['t'] for sample in samples
                         if sample['windows'] and sample['windows'][0][0] == spare)
            latency = (shown - pressed) / 1e6
            spare_checks.append({'check': 'Command-T shows the ready spare', 'spare': spare,
                                 'latency_ms': latency})
            assert 0 <= latency <= args.spare_latency_ms, f'spare shown {latency:.1f} ms after Command-T'
            data = wait('the shown spare starts a replacement spare', lambda s: spare_pid(s) not in (0, spare)
                        and (s.get('spare') or {}).get('ready'))
            assert data['tabs'][1]['pid'] == spare and spare_pid(data) not in (root.pid, spare)
        else:
            command(root.pid, 'command-new')
            data = wait('Command-T opens a ready tab from the document', opened_new_tab)
        second = selected(data)
        assert second != root.pid
        wait('hidden original leaves the application switcher', lambda s:
             selected(s) == second and single_switcher_entry(s))
        assert report(second)['frame'] == first_frame
        # AppKit schedules its last-window termination check after orderOut:.
        # Keep the original hidden long enough to catch a group-wide shutdown.
        time.sleep(3)
        assert root.poll() is None, 'hiding the original tab terminated its process'
        os.kill(second, 0)
        command(second, 'navigate', url=second_page.as_uri())
        wait('second process navigated', lambda s: report(second).get('title','').startswith('Process Second'))
        command(second, 'minimize')
        wait('selected tab minimized', lambda s: report(second).get('minimized'))
        command(root.pid, 'reopen')
        wait('reopening hidden original restores selected tab', lambda s: selected(s) == second and
             report(second).get('active') and report(second).get('visible') and
             not report(second).get('minimized') and not report(root.pid).get('visible'))
        assert report(second)['title'].startswith('Process Second')
        assert report(second)['frame'] == first_frame
        command(second, 'select', index=0)
        wait('original document retained after switch', lambda s: selected(s) == root.pid and
             report(root.pid).get('visible') and report(root.pid).get('title') == first_title and
             not report(second).get('visible'))
        wait('switching tabs moves the application switcher entry', lambda s:
             selected(s) == root.pid and single_switcher_entry(s))
        for source, index, target in [(root.pid, 1, second), (second, 0, root.pid)] * 2:
            switch_without_blank(source, index, target, [root.pid, second])
        wait('the shown tab keeps the single switcher entry', lambda s:
             selected(s) == root.pid and single_switcher_entry(s))
        command(root.pid, 'command-new-from-address', executable_image_removed=True)
        data = wait('Command-T opens a ready tab after the mapped executable is removed',
                    lambda s: len(s['tabs']) == 3 and selected(s) not in (root.pid, second) and
                    report(selected(s)).get('visible') and report(selected(s)).get('painted') and
                    report(selected(s)).get('address_focused') and
                    report(selected(s)).get('title', '').startswith('New Tab'))
        third = selected(data)
        assert len({root.pid, second, third}) == 3
        wait('only the shown tab is in the Dock and application switcher', lambda s:
             len(s['tabs']) == 3 and selected(s) == third and single_switcher_entry(s))
        # Closing the shown tab hands the window to its neighbour the same way.
        command(third, 'new')
        data = wait('fourth tab is shown', lambda s: len(s['tabs']) == 4 and
                    selected(s) not in (root.pid, second, third) and report(selected(s)).get('visible'))
        fourth = selected(data)
        without_blank('closing the shown tab shows its neighbour', fourth, third,
                      [root.pid, second, third, fourth], lambda: command(fourth, 'close', index=3),
                      lambda s: len(s['tabs']) == 3 and selected(s) == third and
                      report(third).get('visible'), settle=1.5)
        # Kill an inactive page. The selected document must survive and the
        # dead process must disappear from every responsive tab's chrome.
        os.kill(second, signal.SIGKILL)
        wait('crashed background tab removed', lambda s: len(s['tabs']) == 2 and
             selected(s) == third and report(third).get('visible'))
        command(third, 'close', index=0)
        root.wait(timeout=15)
        wait('closing original process leaves child running', lambda s: len(s['tabs']) == 1 and
             s['tabs'][0]['pid'] == third and report(third).get('visible'))
        command(third, 'new')
        data = wait('surviving child can create another process', lambda s: len(s['tabs']) == 2 and
                    selected(s) != third and report(selected(s)).get('visible'))
        fourth = selected(data)
        # A foreground crash transfers selection back to the surviving page.
        os.kill(fourth, signal.SIGKILL)
        wait('foreground crash recovers surviving tab', lambda s: len(s['tabs']) == 1 and
             selected(s) == third and report(third).get('visible'))
        command(third, 'close', index=0)
        data = wait('closing last tab starts replacement process', lambda s: len(s['tabs']) == 1 and
                    s['tabs'][0]['pid'] != third and report(s['tabs'][0]['pid']).get('visible'))
        replacement = data['tabs'][0]['pid']
        command(replacement, 'window-close')
        deadline = time.monotonic() + 15
        while folder.exists() and time.monotonic() < deadline:
            time.sleep(.05)
        assert not folder.exists(), 'closing the visible window did not end the group'
        snapshots.append({'check': 'closing the window ends the group', 'pid': replacement})
        if args.spare_tabs:
            for pid in known - {root.pid}:
                deadline = time.monotonic() + 10
                while time.monotonic() < deadline:
                    try:
                        os.kill(pid, 0)
                    except ProcessLookupError:
                        break
                    time.sleep(.05)
                else:
                    raise AssertionError(f'tab or spare process {pid} outlived its window')
            print(f"PASS spare new tab: shown {spare_checks[0]['latency_ms']:.1f} ms after Command-T")
        print('PASS native tab processes: unique PIDs, selection, navigation, reopen, one switcher entry, switches and closes without a blank screen, crashes, parent exit, last-tab replacement, window close')
    finally:
        state()
        for pid in known:
            try:
                os.kill(pid, signal.SIGTERM)
            except ProcessLookupError:
                pass
        try:
            root.wait(timeout=10)
        except subprocess.TimeoutExpired:
            root.kill()
            root.wait()
        log.close()
        (output / 'results.json').write_text(json.dumps(dict(binary=str(binary),
             sha256=identities[str(binary)], identities=identities,
             pids=sorted(known), checks=snapshots, switches=switches, highlights=highlights, spare=spare_checks), indent=2))
        if folder and folder.exists():
            import shutil
            shutil.rmtree(folder)
        assert all(hashlib.sha256(Path(path).read_bytes()).hexdigest() == digest
                   for path, digest in identities.items()), 'browser build changed during the run'


if __name__ == '__main__':
    main()
