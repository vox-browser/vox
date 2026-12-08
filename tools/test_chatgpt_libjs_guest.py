#!/usr/bin/env python3
"""Verify a live signed-out ChatGPT conversation through the native Vox input view."""

import argparse
from contextlib import ExitStack, contextmanager
import ctypes
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
import time
from urllib.parse import urlsplit

from browser_bundle_lease import ROOT, publication_lease
from chatgpt_browser_instructions import vox_libjs_gate
from libjs_browser_diagnostic import native_lookup_only_verified
from measure_chatgpt_engines import Driver, URL, build_js_engine_driver
from measure_sealed_github_instructions import clean_environment, fingerprint


PROMPT = 'reply with exactly hello'
FOLLOW_UP_PROMPT = 'reply with exactly goodbye'
RELOAD_PROMPT = 'reply with exactly zebra'
FOLLOW_UP_TURNS = (PROMPT, 'hello', FOLLOW_UP_PROMPT, 'goodbye')
RELOAD_TURNS = (*FOLLOW_UP_TURNS, RELOAD_PROMPT, 'zebra')
GUEST_POST_PATHS = frozenset({
    '/unauth-mweb/sentinel/chat-requirements/prepare',
    '/unauth-mweb/sentinel/chat-requirements/finalize',
    '/unauth-mweb/conversation/prepare',
    '/unauth-mweb/conversation/updates',
})
ENTRY_TRANSPORT_ERROR = 'lightweight_web_app_entry_transport_failed initial transport_error'
SELECTORS = [
    dict(name='editor', selector='#mobile-composer-prompt, #prompt-textarea, textarea[name=prompt-textarea]',
         attributes=['id'], input_state=True),
    dict(name='user', selector='[data-message-author-role=user]'),
    dict(name='assistant', selector='[data-message-author-role=assistant] p, [data-message-author-role=assistant]'),
    dict(name='paragraphs', selector='main p'),
    dict(name='stop', selector='button[data-testid=stop-button], button[aria-label="Stop generating"]'),
    dict(name='sign_in_alert', limit=8,
         selector='[role=alert]:not([aria-hidden=true]) :is(strong, h1, h2, h3, [role=heading]):not([aria-hidden=true])'),
]
MESSAGE_ROLES = dict(name='message_roles', selector='[data-message-author-role=user], [data-message-author-role=assistant]',
                     attributes=['data-message-author-role'])


class Point(ctypes.Structure):
    _fields_ = [('x', ctypes.c_double), ('y', ctypes.c_double)]


class Size(ctypes.Structure):
    _fields_ = [('width', ctypes.c_double), ('height', ctypes.c_double)]


class Rect(ctypes.Structure):
    _fields_ = [('origin', Point), ('size', Size)]


class SignInRequired(RuntimeError):
    pass


def native_function(library, name, result, *arguments):
    function = getattr(library, name)
    function.restype = result
    function.argtypes = arguments
    return function


@contextmanager
def use_laptop_display(required):
    if not required:
        yield lambda: None
        return

    cg = ctypes.CDLL('/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics')
    cf = ctypes.CDLL('/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation')
    is_builtin = native_function(cg, 'CGDisplayIsBuiltin', ctypes.c_uint32, ctypes.c_uint32)
    bounds = native_function(cg, 'CGDisplayBounds', Rect, ctypes.c_uint32)
    warp = native_function(cg, 'CGWarpMouseCursorPosition', ctypes.c_int, Point)
    create = native_function(cg, 'CGEventCreate', ctypes.c_void_p, ctypes.c_void_p)
    location = native_function(cg, 'CGEventGetLocation', Point, ctypes.c_void_p)
    release = native_function(cf, 'CFRelease', None, ctypes.c_void_p)
    displays = (ctypes.c_uint32 * 8)()
    count = ctypes.c_uint32()
    active_displays = native_function(cg, 'CGGetActiveDisplayList', ctypes.c_int,
                                      ctypes.c_uint32, ctypes.POINTER(ctypes.c_uint32),
                                      ctypes.POINTER(ctypes.c_uint32))
    if active_displays(len(displays), displays, ctypes.byref(count)) or not 1 <= count.value <= 2:
        raise RuntimeError('Laptop placement requires one or two active displays')
    active = displays[:count.value]
    if sum(bool(is_builtin(display)) for display in active) != 1:
        raise RuntimeError('A single built-in display must be active')

    def pointer():
        event = create(None)
        if not event:
            raise RuntimeError('Cannot inspect pointer position')
        try:
            return location(event)
        finally:
            release(event)

    old = pointer()
    parked = None
    for display in active:
        if is_builtin(display):
            continue
        box = bounds(display)
        x, y = box.origin.x, box.origin.y
        width, height = box.size.width, box.size.height
        if x <= old.x < x + width and y <= old.y < y + height:
            continue
        parked = Point(x + width / 2, y + height / 2)
        if warp(parked):
            raise RuntimeError('Cannot select the built-in display for the test')

    def restore():
        nonlocal parked
        if parked is not None:
            current = pointer()
            if abs(current.x - parked.x) < 1 and abs(current.y - parked.y) < 1:
                warp(old)
            parked = None

    try:
        yield restore
    finally:
        restore()


def audit_elements(audit, name):
    return next((item['elements'] for item in audit.get('selections', []) if item['name'] == name), [])


def visible_elements(audit, name):
    zoom = audit.get('page_zoom', 1)
    if not (isinstance(zoom, (int, float)) and math.isfinite(zoom) and zoom > 0):
        raise RuntimeError('The capture audit reported an invalid page zoom')
    width, height = audit['viewport_width'] / zoom, audit['viewport_height'] / zoom
    return [element for element in audit_elements(audit, name)
            if (box := element['rect'])['width'] > 0 and box['height'] > 0
            and box['x'] < width and box['y'] < height
            and box['x'] + box['width'] > 0 and box['y'] + box['height'] > 0]


def focused_editor(audit):
    focus = audit.get('active_element') or {}
    return next((element for element in visible_elements(audit, 'editor')
                 if focus.get('id') and element['attributes'].get('id') == focus['id']), None)


def visible_turn(audit):
    def contents(name):
        return [element['text'].strip() for element in visible_elements(audit, name)]

    if visible_elements(audit, 'stop'):
        return None
    user, assistant = contents('user'), contents('assistant')
    if user or assistant:
        if PROMPT in user and 'hello' in assistant:
            return 'message roles'
        return None
    # The signed-out mobile conversation renders separate paragraphs in main
    # without the desktop message-role attributes.
    paragraphs = contents('paragraphs')
    if PROMPT in paragraphs and 'hello' in paragraphs[paragraphs.index(PROMPT) + 1:]:
        return 'conversation paragraphs'
    return None


def conversation_path(audit):
    location = urlsplit(audit.get('url', ''))
    path = location.path.rstrip('/')
    if location.scheme == 'https' and location.hostname == urlsplit(URL).hostname:
        if path.startswith(('/c/', '/uc/')):
            return path
    return None


def follow_up_layout(audit, path, *, visible=True, expected=FOLLOW_UP_TURNS):
    if not path or conversation_path(audit) != path or visible_elements(audit, 'stop'):
        return None
    elements = visible_elements if visible else audit_elements
    roles = elements(audit, 'message_roles')
    if roles:
        actual = tuple((element['attributes'].get('data-message-author-role'), element['text'].strip())
                       for element in roles)
        if actual == tuple(zip(('user', 'assistant') * (len(expected) // 2), expected)):
            return 'message roles'
        return None
    paragraphs = [element['text'].strip() for element in elements(audit, 'paragraphs')]
    if tuple(text for text in paragraphs if text in expected) == expected:
        return 'conversation paragraphs'
    return None


def reloaded_conversation(audit, path, earlier_start):
    start = audit.get('navigation_start_ms')
    if (type(start) not in (int, float) or not math.isfinite(start) or start <= earlier_start
            or audit.get('ready') != 'complete' or audit.get('fully_active') is not True
            or not visible_elements(audit, 'editor')):
        return None
    creation_url = audit.get('environment_creation_url')
    if creation_url and conversation_path(dict(url=creation_url)) != path:
        return None
    if follow_up_layout(audit, path, visible=False):
        return 'conversation restored'
    if audit.get('url') == URL:
        if creation_url:
            return 'fresh guest composer'
        # Older bundles expose the original route in LibJS's inline module URL.
        modules = (audit.get('javascript_runtime') or {}).get('modules', [])
        for module in modules:
            if (urlsplit(module.get('url', '')).fragment.startswith('vox-libjs-inline-')
                    and conversation_path(module) == path):
                return 'fresh guest composer'
    return None


def element_window_point(audit, element):
    zoom, top = audit.get('page_zoom'), audit.get('viewport_top')
    if not (isinstance(zoom, (int, float)) and math.isfinite(zoom) and zoom > 0
            and isinstance(top, (int, float)) and math.isfinite(top) and top >= 0):
        raise RuntimeError('The capture audit did not report the document viewport position and zoom')
    box = element['rect']
    left, top_edge = max(box['x'] * zoom, 0), max(box['y'] * zoom, 0)
    right = min((box['x'] + box['width']) * zoom, audit['viewport_width'])
    bottom = min((box['y'] + box['height']) * zoom, audit['viewport_height'])
    return (left + right) / 2, top + (top_edge + bottom) / 2


def composer_window_point(audit):
    editor = next(iter(visible_elements(audit, 'editor')), None)
    if editor is None:
        raise RuntimeError('The follow-up composer is outside the visible viewport')
    return element_window_point(audit, editor)


def visible_sign_in_alert(audit):
    origin = urlsplit(audit.get('url', ''))
    if origin.scheme != 'https' or origin.netloc != urlsplit(URL).netloc:
        return False
    return any(' '.join(element['text'].split()).casefold() == 'sign in to continue'
               for element in visible_elements(audit, 'sign_in_alert'))


def observe(path, process, timeout, predicate, stage):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        try:
            audit = json.loads(path.read_text())
        except (OSError, ValueError):
            pass
        else:
            if predicate(audit):
                return audit
            if visible_sign_in_alert(audit):
                raise SignInRequired(f'ChatGPT requested sign-in while waiting for {stage}')
        if process.poll() is not None:
            raise RuntimeError(f'Verification browser exited during {stage}')
        time.sleep(0.15)
    raise TimeoutError(f'Timed out waiting for {stage}')


def submit_prompt(driver, audit_path, process, prompt, result):
    driver.request('type', prompt)

    def typed(audit):
        editor = focused_editor(audit)
        return editor and (editor.get('input') or {}).get('value', editor['text']) == prompt

    observe(audit_path, process, 15, typed, 'the typed prompt')
    result['typed_prompt'] = prompt
    result['prompt_submitted_us'] = time.time_ns() // 1000
    driver.request('type', '\r')


def focus_composer(driver, audit_path, process, audit):
    if not focused_editor(audit):
        x, y = composer_window_point(audit)
        click = driver.request('click', f'{x} {y}')['result']
        if click.get('clicked') is not True:
            raise RuntimeError(click.get('error', 'The composer click was rejected'))
        observe(audit_path, process, 15, lambda a: a.get('url') == audit['url'] and focused_editor(a),
                'the focused composer in the current document')


def reveal_follow_up(driver, audit_path, process, audit, path):
    if follow_up_layout(audit, path):
        return audit
    for name in ('message_roles', 'paragraphs'):
        for element in visible_elements(audit, name):
            if element['text'].strip() == 'goodbye':
                x, y = element_window_point(audit, element)
                delta = math.ceil(audit['viewport_height'] / 4)
                response = driver.request('scroll-up', f'{x} {y} {delta}')['result']
                if response.get('scrolled') is not True:
                    raise RuntimeError(response.get('error', 'The history scroll was rejected'))
                return observe(audit_path, process, 15, lambda a: follow_up_layout(a, path),
                               'both replies visible after scrolling to the earlier turn')
    raise RuntimeError('The follow-up reply was outside the visible viewport')


def guest_runtime_gate(audit, engine):
    if engine == 'libjs':
        return vox_libjs_gate(audit)
    runtime = audit.get('javascript_runtime', {})
    if (audit.get('configured_javascript_engine') != 'javascriptcore'
            or runtime.get('engine') != 'javascriptcore'
            or runtime.get('native_context_initialized') is not True):
        raise RuntimeError('Vox did not execute the page with JavaScriptCore')
    return dict(engine='javascriptcore', native_context_initialized=True,
                libjs_execution_generation=runtime.get('libjs_execution_generation'))


def record_reply(result, audit, reply, message_layout, engine):
    result['runtime'] = guest_runtime_gate(audit, engine)
    result['document_url'] = audit['url']
    if urlsplit(audit['url']).hostname != urlsplit(URL).hostname:
        raise RuntimeError('The reply audit is outside ChatGPT')
    result['reply'] = reply
    result['message_layout'] = message_layout
    result['native_script_errors'] = audit['native_reported_error_count']
    if result['native_script_errors']:
        label = 'LibJS' if engine == 'libjs' else 'JavaScriptCore'
        raise RuntimeError(f'{label} reported uncaught script errors')
    if engine != 'libjs':
        return None
    cache = audit['compiled_javascript_cache']
    result['native_entries'] = (cache.get('native_execution') or {}).get('entries', 0)
    result['compiled_bodies'] = cache['native']['compiled_executables']
    result['cache_hits'] = cache['native']['cache_hits']
    result['cache_misses'] = cache['native']['cache_misses']
    return cache


def verified_browser_revision(receipt, executable_sha256):
    if receipt['exit'] != 0 or receipt['executable_sha256'] != executable_sha256:
        raise RuntimeError('The executable did not match a successful production build receipt')
    return receipt['verified_inputs']['head']


def close_browser(process, driver, shutdown_path):
    failure = None
    if process.poll() is None:
        try:
            # A retired document might have written an earlier audit.
            shutdown_path.unlink(missing_ok=True)
            response = driver.request('close', timeout=8)
            reply = response.get('result') if isinstance(response, dict) else None
            if not isinstance(reply, dict):
                raise RuntimeError('Browser returned a malformed close response')
            if reply.get('requested') is not True:
                raise RuntimeError(reply.get('error', 'Browser did not acknowledge the close request'))
        except (OSError, RuntimeError, TimeoutError, ValueError) as error:
            failure = str(error)
            process.terminate()
    else:
        failure = 'Browser exited before the close request'
    try:
        return process.wait(timeout=12), failure
    except subprocess.TimeoutExpired:
        process.kill()
        return process.wait(), 'Browser did not exit after the close request'


def verify_shutdown_cache(capture, shutdown, lookup_only):
    for receipt in (capture, shutdown):
        if (not isinstance(receipt, dict) or receipt.get('engine') != 'libjs'
                or receipt.get('native_context_initialized') is not False
                or not isinstance(receipt.get('native'), dict)
                or not isinstance(receipt.get('native_execution'), dict)):
            raise RuntimeError('Live reply and shutdown must both record LibJS native execution')
    before, after = capture['native'], shutdown['native']
    if not before.get('abi') or before['abi'] != after.get('abi'):
        raise RuntimeError('Shutdown did not report the native ABI observed at the live reply')
    if before.get('lookup_only') is not lookup_only or after.get('lookup_only') is not lookup_only:
        raise RuntimeError('The native cache mode did not match the requested mode at live reply and shutdown')
    counters = [('execution generation', capture.get('libjs_execution_generation'),
                 shutdown.get('libjs_execution_generation')),
                ('native entries', capture['native_execution'].get('entries'),
                 shutdown['native_execution'].get('entries'))]
    counters.extend((key, before.get(key), after.get(key)) for key in
                    ('cache_hits', 'cache_misses', 'compiled_executables'))
    for name, initial, final in counters:
        if type(initial) is not int or type(final) is not int or initial < 0 or final < initial:
            raise RuntimeError(f'Shutdown did not preserve the live reply counter for {name}')
    if not capture['native_execution']['entries']:
        raise RuntimeError('The live reply audit recorded no compiled LibJS execution')
    if lookup_only and (not native_lookup_only_verified(capture, shutdown) or before['cache_hits'] == 0):
        raise RuntimeError('Live reply and shutdown did not verify native reuse without compilation')
    return dict(abi=after['abi'], lookup_only=after['lookup_only'],
                native_entries=shutdown['native_execution']['entries'], cache_hits=after['cache_hits'],
                cache_misses=after['cache_misses'], compiled_bodies=after['compiled_executables'],
                compiler_invocations=after.get('compiler_invocations'))


def wait_for_code_cache_helpers(executable, profile, timeout=8):
    # Document cleanup can hand partial bytecode back to the helper. The
    # helper can re-exec itself without the inherited-lock argument.
    directory = profile / 'libjs-native-code' / 'compiled-js'
    command = f'{executable} --vox-complete-code-cache-v1 {directory}'
    expected = {command, command + ' --inherited-lock'}
    group = str(os.getpgrp())
    observed = set()
    deadline = time.monotonic() + timeout
    quiet = False
    while time.monotonic() < deadline:
        snapshot = subprocess.check_output(['/bin/ps', '-ww', '-axo',
                                            'pid=,pgid=,stat=,lstart=,command='], text=True, timeout=2)
        active = set()
        for line in snapshot.splitlines():
            fields = line.split(None, 8)
            if len(fields) != 9 or fields[1] != group or fields[2].startswith('Z'):
                continue
            identity = (fields[0], *fields[3:8])
            if fields[8] in expected or identity in observed:
                active.add(identity)
        if not active and quiet:
            return len(observed)
        quiet = not active
        observed.update(active)
        time.sleep(0.05)
    raise RuntimeError('The private LibJS bytecode helper did not finish after browser shutdown')


def record_libjs_shutdown(result, capture, shutdown_path, executable, profile, lookup_only):
    if not (result.get('error') or result.get('shutdown_error') or result['browser_exit']):
        try:
            shutdown = json.loads(shutdown_path.read_text())
            result['native_cache_shutdown'] = verify_shutdown_cache(capture, shutdown, lookup_only)
        except (OSError, RuntimeError, ValueError) as error:
            result['shutdown_error'] = str(error)
    try:
        result['code_cache_helpers_drained'] = wait_for_code_cache_helpers(executable, profile)
    except (OSError, RuntimeError, ValueError, subprocess.SubprocessError) as error:
        result['code_cache_helper_error'] = str(error)


def guest_conversation_path(address):
    url = urlsplit(address)
    if (url.scheme, url.netloc) == ('https', urlsplit(URL).netloc) and url.path in GUEST_POST_PATHS:
        return url.path
    return None


def conversation_post_lifecycle(lifecycle_log):
    events = []
    enabled = False
    with lifecycle_log.open() as records:
        for line in records:
            record = json.loads(line)
            event = record['event']
            if event == 'enabled':
                enabled = True
                continue
            if (path := guest_conversation_path(record['url'])) is None:
                continue
            receipt = dict(id=record['id'], path=path, event=event, at_us=record['at_us'])
            if event in ('completed', 'cancelled'):
                receipt['status'] = record['status']
            if event == 'completed':
                receipt['curl_result'] = record['curl_result']
            events.append(receipt)
    return events if enabled else None


def conversation_fetch_lifecycle(fetch_log):
    enabled = False
    paths = {}
    promises = {}
    observed_targets = set()
    records = []
    with fetch_log.open() as lines:
        for line in lines:
            record = json.loads(line)
            if record['event'] == 'enabled':
                enabled = True
            elif record['event'] == 'target':
                observed_targets.add(record['id'])
                if path := guest_conversation_path(record['url']):
                    paths[record['id']] = path
            elif record['event'] == 'body_called' and record.get('promise_id'):
                promises[record['promise_id']] = (record['id'], record['body_method'])
            elif record['event'] == 'promise_link' and (parent := promises.get(record['parent_promise_id'])):
                promises[record['promise_id']] = parent
            records.append(record)
    if not enabled:
        return None
    events = []
    unaddressed_rejections = 0
    for record in records:
        event = record['event']
        call_id = record.get('id')
        if path := paths.get(call_id):
            receipt = dict(id=call_id, event=event, path=path, at_us=record['at_us'])
            if event == 'response':
                receipt['status'] = record['status']
            if method := record.get('body_method'):
                receipt['body_method'] = method
            if promise_id := record.get('promise_id'):
                receipt['promise_id'] = promise_id
            events.append(receipt)
        elif not call_id and (source := promises.get(record.get('promise_id'))):
            fetch_id, method = source
            if path := paths.get(fetch_id):
                receipt = dict(id=fetch_id, path=path, event=event, at_us=record['at_us'],
                               body_method=method, promise_id=record['promise_id'])
                for key in ('parent_promise_id', 'link_kind', 'rejected'):
                    if key in record:
                        receipt[key] = record[key]
                if event == 'promise_rejection':
                    receipt['reason_kind'] = record['reason_kind']
                    for key in ('error_site', 'rejection_site'):
                        if site := record.get(key):
                            receipt[key] = {field: site[field] for field in ('script', 'line', 'column')}
                if job_id := record.get('job_id'):
                    receipt['job_id'] = job_id
                events.append(receipt)
        elif event == 'request_rejected' and call_id not in observed_targets:
            unaddressed_rejections += 1
    return dict(events=events, unaddressed_rejections=unaddressed_rejections)


def conversation_transfer_trace(transfer_log, audit_path):
    completed = []
    with transfer_log.open() as transfers:
        for line in transfers:
            transfer = json.loads(line)
            if transfer['method'] != 'POST':
                continue
            if (path := guest_conversation_path(transfer['url'])) is None:
                continue
            completed.append(dict(path=path, status=transfer['status'], curl_result=transfer['result'],
                                  started_us=transfer['started_us'], finished_us=transfer['finished_us']))
    completed.sort(key=lambda transfer: transfer['started_us'])
    try:
        audit = json.loads(audit_path.read_text())
    except (OSError, ValueError):
        entry_error = None
    else:
        entry_error = ENTRY_TRANSPORT_ERROR in audit['javascript_diagnostics']
    return dict(completed_posts=completed, entry_transport_error=entry_error)


def check(output, laptop, lookup_seed=None, follow_up=False, reload=False, record_fault_location=False,
          *, trace_transfers=False, engine='libjs'):
    follow_up = follow_up or reload
    lookup_only = lookup_seed is not None
    output.mkdir(parents=True)
    control = output / 'control'
    control.mkdir()
    profile = output / 'profile'
    profile.mkdir()
    if lookup_seed is not None:
        shutil.copytree(lookup_seed, profile / 'libjs-native-code')
    audit_path = output / 'audit.json'
    shutdown_path = output / 'native-cache-final.json'
    config = output / 'audit-config.json'
    selectors = SELECTORS + [MESSAGE_ROLES] if follow_up else SELECTORS
    config.write_text(json.dumps(dict(selectors=selectors, describe_native_errors=True)))
    library = output / 'driver.dylib'
    build_js_engine_driver(library)
    environment = clean_environment()
    proxy = os.environ.get('ALL_PROXY') or os.environ.get('all_proxy') or ''
    if urlsplit(proxy).scheme in ('socks5', 'socks5h'):
        environment['VOX_PROXY'] = proxy
    environment.update(VOX_TEST_WINDOW='1', VOX_PROFILE_DIR=str(profile), VOX_COOKIE_FILE='',
                       LADYBIRD_CACHE_DIR=str(output / 'cache'), VOX_CAPTURE_AUDIT_CONFIG=str(config),
                       VOX_CAPTURE_AUDIT_PATH=str(audit_path), VOX_NATIVE_OBSERVATION_INTERVAL_MS='350',
                       VOX_JS_DRIVER_DIR=str(control),
                       VOX_JS_DRIVER_ORIGIN=URL, DYLD_INSERT_LIBRARIES=str(library))
    if engine == 'libjs':
        environment.update(VOX_LIBJS_NATIVE_DIAGNOSTICS='1',
                           VOX_LIBJS_NATIVE_CACHE_FINAL_AUDIT_PATH=str(shutdown_path))
    if lookup_seed is not None:
        environment['VOX_LIBJS_NATIVE_CACHE_LOOKUP_ONLY'] = '1'
    if record_fault_location:
        environment['VOX_JS_DRIVER_FAULT_LOCATION'] = '1'
    driver = Driver(control)
    result = {}
    cache = None
    with ExitStack() as cleanup, publication_lease(ROOT, shared=True):
        if trace_transfers:
            transfer_log = output / '.curl-transfers.jsonl'
            lifecycle_log = output / '.curl-post-lifecycle.jsonl'
            trace_paths = dict(VOX_CURL_TRANSFER_LOG=transfer_log,
                               VOX_CURL_POST_LIFECYCLE_LOG=lifecycle_log)
            if engine == 'libjs':
                trace_paths['VOX_LIBJS_FETCH_TRACE'] = output / '.libjs-fetch.jsonl'
            for variable, log in trace_paths.items():
                log.touch(mode=0o600)
                cleanup.callback(log.unlink, missing_ok=True)
                environment[variable] = str(log)
        receipt = json.loads((ROOT / 'Build/production-build/latest.json').read_text())
        executable = Path(receipt['executable'])
        command = [str(executable), '--enable-javascript', f'--js-engine={engine}',
                   '--window-width=1024', '--window-height=880', URL]
        files = [library, *(path for path in executable.parent.parent.rglob('*') if path.is_file())]
        pins = fingerprint(files)
        executable_sha256 = pins[str(executable)]['sha256']
        result.update(command=command, executable_sha256=executable_sha256,
                      revision=verified_browser_revision(receipt, executable_sha256))
        with (output / 'browser.log').open('wb') as log, use_laptop_display(laptop) as restore:
            process = subprocess.Popen(command, env=environment, stdout=log, stderr=subprocess.STDOUT)
            result['pid'] = process.pid
            try:
                window = driver.wait('window', 30)['result']
                restore()
                result['window'] = window
                if laptop and not window['built_in_display']:
                    raise RuntimeError('The test window is outside the built-in display')
                if record_fault_location and not window.get('fault_location_ready'):
                    raise RuntimeError('The native fault recorder did not install')
                ready = observe(audit_path, process, 60,
                                lambda a: a.get('ready') == 'complete' and focused_editor(a),
                                'the focused guest composer')
                result['runtime'] = guest_runtime_gate(ready, engine)
                submit_prompt(driver, audit_path, process, PROMPT, result)
                final = observe(audit_path, process, 75,
                                lambda a: visible_turn(a) and (not follow_up or conversation_path(a)),
                                'a visible hello reply')
                cache = record_reply(result, final, 'hello', visible_turn(final), engine)
                if follow_up:
                    path = conversation_path(final)
                    focus_composer(driver, audit_path, process, final)
                    follow_up_result = result['follow_up'] = {}
                    submit_prompt(driver, audit_path, process, FOLLOW_UP_PROMPT, follow_up_result)
                    final = observe(audit_path, process, 75, lambda a: follow_up_layout(a, path, visible=False),
                                    'both replies in the same conversation')
                    final = reveal_follow_up(driver, audit_path, process, final, path)
                    cache = record_reply(follow_up_result, final, 'goodbye', follow_up_layout(final, path), engine)
                if reload:
                    earlier_start = final.get('navigation_start_ms')
                    if type(earlier_start) not in (int, float) or not math.isfinite(earlier_start) or earlier_start <= 0:
                        raise RuntimeError('The first conversation document did not report its navigation start')
                    shutdown_path.unlink(missing_ok=True)
                    response = driver.request('reload')['result']
                    if response.get('requested') is not True:
                        raise RuntimeError(response.get('error', 'The reload shortcut was rejected'))
                    reload_result = result['reload'] = dict(earlier_navigation_start_ms=earlier_start)
                    reloaded = observe(audit_path, process, 75,
                                       lambda a: reloaded_conversation(a, path, earlier_start),
                                       'the composer after reloading the conversation URL')
                    guest_runtime_gate(reloaded, engine)
                    reloaded_start = reloaded['navigation_start_ms']
                    outcome = reloaded_conversation(reloaded, path, earlier_start)
                    reload_result.update(navigation_start_ms=reloaded_start, outcome=outcome, settled_url=reloaded['url'],
                                         environment_creation_url=reloaded.get('environment_creation_url'))
                    if engine == 'libjs':
                        retired = json.loads(shutdown_path.read_text())
                        reload_result['retired_native_cache_shutdown'] = verify_shutdown_cache(cache, retired, lookup_only)
                    focus_composer(driver, audit_path, process, reloaded)
                    submit_prompt(driver, audit_path, process, RELOAD_PROMPT, reload_result)

                    def reloaded_turn(audit):
                        if audit.get('navigation_start_ms') != reloaded_start:
                            return None
                        if outcome == 'fresh guest composer':
                            new_path = conversation_path(audit)
                            if new_path and new_path != path:
                                return follow_up_layout(audit, new_path, expected=RELOAD_TURNS[-2:])
                            return None
                        layout = follow_up_layout(audit, path, visible=False, expected=RELOAD_TURNS)
                        if layout:
                            selector = 'message_roles' if layout == 'message roles' else 'paragraphs'
                            if any(element['text'].strip() == 'zebra'
                                   for element in visible_elements(audit, selector)):
                                return layout
                        return None

                    final = observe(audit_path, process, 75, reloaded_turn, 'a visible reply after reload')
                    cache = record_reply(reload_result, final, 'zebra', reloaded_turn(final), engine)
            except SignInRequired as error:
                result['error'] = str(error)
                result['failure_reason'] = 'sign_in_required'
                result['sign_in_observed_us'] = time.time_ns() // 1000
            except (OSError, RuntimeError, TimeoutError, ValueError) as error:
                result['error'] = str(error)
            finally:
                if trace_transfers:
                    result['close_requested_us'] = time.time_ns() // 1000
                result['browser_exit'], shutdown_error = close_browser(process, driver, shutdown_path)
                if shutdown_error:
                    result['shutdown_error'] = shutdown_error
            if engine == 'libjs':
                record_libjs_shutdown(result, cache, shutdown_path, executable, profile, lookup_only)
        if pins != fingerprint(files):
            result['error'] = 'The browser or driver changed during verification'
        if trace_transfers:
            try:
                trace = conversation_transfer_trace(transfer_log, audit_path)
                trace['post_lifecycle'] = conversation_post_lifecycle(lifecycle_log)
                trace['document_fetch'] = conversation_fetch_lifecycle(trace_paths['VOX_LIBJS_FETCH_TRACE']) if engine == 'libjs' else None
                result['transfer_trace'] = trace
            except (OSError, ValueError, TypeError, KeyError) as error:
                result['transfer_trace_error'] = type(error).__name__
    (output / 'result.json').write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result, indent=2))
    return int(bool(result.get('error') or result.get('shutdown_error') or result.get('code_cache_helper_error')
                    or result.get('transfer_trace_error') or result['browser_exit']))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--built-in-display', action='store_true')
    parser.add_argument('--engine', choices=['libjs', 'javascriptcore'], default='libjs',
                        help='Run the LibJS verifier or its JavaScriptCore control')
    parser.add_argument('--follow-up', action='store_true',
                        help='Submit a second prompt in the same conversation and check both replies')
    parser.add_argument('--reload', action='store_true',
                        help='Reload after two replies, check the guest composer and submit a third prompt')
    parser.add_argument('--lookup-only-from', type=Path, metavar='NATIVE_CACHE',
                        help='Copy an existing LibJS native cache and run without native compilation')
    parser.add_argument('--record-fault-location', action='store_true',
                        help='Record the signal and linked instruction address in browser.log if Vox faults')
    parser.add_argument('--trace-transfers', action='store_true',
                        help='Record guest conversation Fetch and curl stages and the entry transport diagnostic')
    args = parser.parse_args()
    output = args.output.resolve()
    lookup_seed = args.lookup_only_from
    if lookup_seed is not None:
        if args.engine != 'libjs':
            parser.error('--lookup-only-from requires --engine=libjs')
        lookup_seed = lookup_seed.resolve()
        if not lookup_seed.is_dir():
            parser.error('--lookup-only-from requires a LibJS native cache directory')
        if output.is_relative_to(lookup_seed):
            parser.error('--output must be outside the native cache seed')
    return check(output, args.built_in_display, lookup_seed, args.follow_up, args.reload,
                 args.record_fault_location, trace_transfers=args.trace_transfers, engine=args.engine)


if __name__ == '__main__':
    raise SystemExit(main())
