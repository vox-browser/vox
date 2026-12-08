#!/usr/bin/env python3
"""Verify a live signed-out ChatGPT turn through the native Vox input view."""

import argparse
from contextlib import contextmanager
import ctypes
import json
import os
from pathlib import Path
import subprocess
import time
from urllib.parse import urlsplit

from browser_bundle_lease import ROOT, publication_lease
from chatgpt_browser_instructions import vox_libjs_gate
from measure_chatgpt_engines import Driver, URL, build_js_engine_driver
from measure_sealed_github_instructions import clean_environment, fingerprint


PROMPT = 'reply with exactly hello'
SELECTORS = [
    dict(name='editor', selector='#mobile-composer-prompt, #prompt-textarea, textarea[name=prompt-textarea]',
         attributes=['id'], input_state=True),
    dict(name='user', selector='[data-message-author-role=user]'),
    dict(name='assistant', selector='[data-message-author-role=assistant] p, [data-message-author-role=assistant]'),
    dict(name='paragraphs', selector='main p'),
    dict(name='stop', selector='button[data-testid=stop-button], button[aria-label="Stop generating"]'),
]


class Point(ctypes.Structure):
    _fields_ = [('x', ctypes.c_double), ('y', ctypes.c_double)]


class Size(ctypes.Structure):
    _fields_ = [('width', ctypes.c_double), ('height', ctypes.c_double)]


class Rect(ctypes.Structure):
    _fields_ = [('origin', Point), ('size', Size)]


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


def visible_elements(audit, name):
    elements = next((item['elements'] for item in audit.get('selections', []) if item['name'] == name), [])
    width, height = audit['viewport_width'], audit['viewport_height']
    return [element for element in elements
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
        if process.poll() is not None:
            raise RuntimeError(f'Verification browser exited during {stage}')
        time.sleep(0.15)
    raise TimeoutError(f'Timed out waiting for {stage}')


def verified_browser_revision(receipt, executable_sha256):
    if receipt['exit'] != 0 or receipt['executable_sha256'] != executable_sha256:
        raise RuntimeError('The executable did not match a successful production build receipt')
    return receipt['verified_inputs']['head']


def check(output, laptop):
    output.mkdir(parents=True)
    control = output / 'control'
    control.mkdir()
    profile = output / 'profile'
    profile.mkdir()
    audit_path = output / 'audit.json'
    config = output / 'audit-config.json'
    config.write_text(json.dumps(dict(selectors=SELECTORS, describe_native_errors=True)))
    library = output / 'driver.dylib'
    build_js_engine_driver(library)
    environment = clean_environment()
    proxy = os.environ.get('ALL_PROXY') or os.environ.get('all_proxy') or ''
    if urlsplit(proxy).scheme in ('socks5', 'socks5h'):
        environment['VOX_PROXY'] = proxy
    environment.update(VOX_TEST_WINDOW='1', VOX_PROFILE_DIR=str(profile), VOX_COOKIE_FILE='',
                       LADYBIRD_CACHE_DIR=str(output / 'cache'), VOX_CAPTURE_AUDIT_CONFIG=str(config),
                       VOX_CAPTURE_AUDIT_PATH=str(audit_path), VOX_NATIVE_OBSERVATION_INTERVAL_MS='350',
                       VOX_LIBJS_NATIVE_DIAGNOSTICS='1', VOX_JS_DRIVER_DIR=str(control),
                       VOX_JS_DRIVER_ORIGIN=URL, DYLD_INSERT_LIBRARIES=str(library))
    driver = Driver(control)
    result = {}
    with publication_lease(ROOT, shared=True):
        receipt = json.loads((ROOT / 'Build/production-build/latest.json').read_text())
        executable = Path(receipt['executable'])
        command = [str(executable), '--enable-javascript', '--js-engine=libjs',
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
                ready = observe(audit_path, process, 60,
                                lambda a: a.get('ready') == 'complete' and focused_editor(a),
                                'the focused guest composer')
                vox_libjs_gate(ready)
                driver.request('type', PROMPT)

                def typed(audit):
                    editor = focused_editor(audit)
                    return editor and (editor.get('input') or {}).get('value', editor['text']) == PROMPT

                observe(audit_path, process, 15, typed, 'the typed prompt')
                result['typed_prompt'] = PROMPT
                driver.request('type', '\r')
                final = observe(audit_path, process, 75, visible_turn, 'a visible hello reply')
                result['reply'] = 'hello'
                result['message_layout'] = visible_turn(final)
                result['runtime'] = vox_libjs_gate(final)
                result['document_url'] = final['url']
                if urlsplit(final['url']).hostname != urlsplit(URL).hostname:
                    raise RuntimeError('The reply audit is outside ChatGPT')
                result['native_script_errors'] = final['native_reported_error_count']
                if result['native_script_errors']:
                    raise RuntimeError('LibJS reported uncaught script errors')
                cache = final['compiled_javascript_cache']
                result['native_entries'] = (cache.get('native_execution') or {}).get('entries', 0)
                result['compiled_bodies'] = cache['native']['compiled_executables']
                if not result['native_entries']:
                    raise RuntimeError('The audit recorded no compiled LibJS execution')
            except (OSError, RuntimeError, TimeoutError, ValueError) as error:
                result['error'] = str(error)
            finally:
                if process.poll() is None:
                    try:
                        driver.request('quit', timeout=8)
                    except (OSError, TimeoutError):
                        process.terminate()
                try:
                    result['browser_exit'] = process.wait(timeout=12)
                except subprocess.TimeoutExpired:
                    process.kill()
                    result['browser_exit'] = process.wait()
        if pins != fingerprint(files):
            result['error'] = 'The browser or driver changed during verification'
    (output / 'result.json').write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result, indent=2))
    return int(bool(result.get('error') or result['browser_exit']))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--built-in-display', action='store_true')
    args = parser.parse_args()
    return check(args.output.resolve(), args.built_in_display)


if __name__ == '__main__':
    raise SystemExit(main())
