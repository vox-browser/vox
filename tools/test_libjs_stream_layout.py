#!/usr/bin/env python3
"""Check inline layout during a paced HTTP response in the macOS LibJS browser."""

import argparse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import shutil
import subprocess
import threading

from browser_bundle_lease import ROOT, publication_lease
from chatgpt_browser_instructions import vox_libjs_gate
from measure_chatgpt_engines import Driver, build_js_engine_driver
from measure_sealed_github_instructions import clean_environment, fingerprint
from test_chatgpt_libjs_guest import (
    audit_elements, close_browser, observe, use_laptop_display, verified_browser_revision,
    verify_shutdown_cache, wait_for_code_cache_helpers,
)

FIXTURE = ROOT / 'Tests/Browser/LibJS/streamed-response-layout.html'
RECORDS = (
    b' with several words from the first piece of the streamed response\n',
    b' and another piece with enough words to extend the visible text\n',
    b' followed by a final piece after the page measured the second part\n',
)


class StreamVisit:
    def __init__(self):
        self.condition = threading.Condition()
        self.acks = []
        self.chunks_sent = 0
        self.error = None

    def acknowledge(self, step):
        with self.condition:
            if step != self.chunks_sent or step != len(self.acks) + 1:
                return False
            self.acks.append(step)
            self.condition.notify_all()
            return True

    def send(self, output):
        with self.condition:
            if self.chunks_sent:
                self.error = 'The fixture received a duplicate stream request'
                return
            self.chunks_sent = 1
        for step, record in enumerate(RECORDS, 1):
            with self.condition:
                self.chunks_sent = step
            output.write(record)
            output.flush()
            if step < len(RECORDS):
                with self.condition:
                    if not self.condition.wait_for(lambda: len(self.acks) == step, timeout=15):
                        self.error = f'Missing layout acknowledgement for response chunk {step}'
                        return


class StreamHandler(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def send_headers(self, status, content_type, length):
        self.send_response(status)
        self.send_header('Content-Type', content_type)
        self.send_header('Content-Length', str(length))
        self.send_header('Cache-Control', 'no-store')
        self.end_headers()

    def do_GET(self):
        visit = self.server.visit
        if self.path == '/':
            page = self.server.fixture
            self.send_headers(200, 'text/html; charset=utf-8', len(page))
            self.wfile.write(page)
        elif self.path == '/stream':
            self.send_headers(200, 'text/plain; charset=utf-8', sum(map(len, RECORDS)))
            try:
                visit.send(self.wfile)
            except ConnectionError as error:
                visit.error = str(error)
        elif self.path in ('/ack/1', '/ack/2'):
            accepted = visit.acknowledge(int(self.path[-1]))
            self.send_headers(204 if accepted else 409, 'text/plain', 0)
        else:
            self.send_headers(404, 'text/plain', 0)


def completed(audit):
    elements = audit_elements(audit, 'result')
    return len(elements) == 1 and elements[0]['attributes'].get('data-state') in ('passed', 'failed')


def native_cache_ready(audit):
    cache = audit.get('compiled_javascript_cache') or {}
    native = cache.get('native') or {}
    return native.get('compiled_executables', 0) > 0


def run_visit(output, executable, url, driver_library, lookup_seed, server):
    server.visit = state = StreamVisit()
    output.mkdir()
    profile = output / 'profile'
    profile.mkdir()
    (profile / 'settings.json').write_text('{"allow_any_site":true}\n')
    if lookup_seed is not None:
        shutil.copytree(lookup_seed, profile / 'libjs-native-code')
    config = output / 'audit-config.json'
    config.write_text(json.dumps({'selectors': [
        {'name': 'result', 'selector': '#result', 'attributes': ['data-state']},
    ], 'describe_native_errors': True}))
    audit_path = output / 'audit.json'
    shutdown_path = output / 'native-cache-final.json'
    control = output / 'control'
    control.mkdir()
    driver = Driver(control)
    environment = clean_environment()
    environment.update(
        VOX_TEST_WINDOW='1', VOX_PROFILE_DIR=str(profile), VOX_COOKIE_FILE='',
        LADYBIRD_CACHE_DIR=str(output / 'cache'), VOX_CAPTURE_AUDIT_CONFIG=str(config),
        VOX_CAPTURE_AUDIT_PATH=str(audit_path), VOX_NATIVE_OBSERVATION_INTERVAL_MS='200',
        VOX_LIBJS_NATIVE_DIAGNOSTICS='1',
        VOX_LIBJS_NATIVE_CACHE_FINAL_AUDIT_PATH=str(shutdown_path),
        VOX_JS_DRIVER_DIR=str(control), VOX_JS_DRIVER_ORIGIN=url, DYLD_INSERT_LIBRARIES=str(driver_library),
        VOX_JS_DRIVER_FAULT_LOCATION='1',
    )
    if lookup_seed is not None:
        environment['VOX_LIBJS_NATIVE_CACHE_LOOKUP_ONLY'] = '1'
    command = [str(executable), '--enable-javascript', '--js-engine=libjs',
               '--window-width=1024', '--window-height=880', url]
    with (output / 'browser.log').open('wb') as log, use_laptop_display(True) as restore:
        process = subprocess.Popen(command, env=environment, stdout=log, stderr=subprocess.STDOUT)
        try:
            window = driver.wait('window', 25)['result']
            restore()
            if not window.get('built_in_display') or not window.get('fault_location_ready'):
                raise RuntimeError('The browser must be on the built-in display with fault recording enabled')
            audit = observe(audit_path, process, 45, lambda a: state.error or completed(a),
                            'the streamed layout result')
            if state.error:
                raise RuntimeError(state.error)
            vox_libjs_gate(audit)
            result = audit_elements(audit, 'result')[0]
            if result['attributes']['data-state'] != 'passed':
                raise RuntimeError(result['text'])
            if (audit['url'] != url or audit['native_reported_error_count'] or audit['javascript_diagnostics']
                    or state.chunks_sent != len(RECORDS) or state.acks != [1, 2]):
                raise RuntimeError('The response or script did not complete cleanly')
            if lookup_seed is None:
                observe(audit_path, process, 30, native_cache_ready, 'publication of the trained native cache')
        finally:
            status, error = close_browser(process, driver, shutdown_path)
    if status or error:
        raise RuntimeError(error or f'Verification browser exited with status {status}')
    shutdown = json.loads(shutdown_path.read_text())
    if lookup_seed is not None:
        verify_shutdown_cache(audit['compiled_javascript_cache'], shutdown, lookup_only=True)
    elif shutdown['native']['compiled_executables'] <= 0:
        raise RuntimeError('The training visit did not produce native cache entries')
    wait_for_code_cache_helpers(executable, profile)
    return dict(geometry=json.loads(result['text']), window=window, acknowledgements=state.acks,
                native=shutdown['native'], native_entries=shutdown['native_execution']['entries'])


def check(output):
    output.mkdir(parents=True)
    driver_library = output / 'driver.dylib'
    build_js_engine_driver(driver_library)
    with publication_lease(ROOT, shared=True):
        receipt = json.loads((ROOT / 'Build/production-build/latest.json').read_text())
        executable = Path(receipt['executable'])
        files = [driver_library, FIXTURE,
                 *(path for path in executable.parent.parent.rglob('*') if path.is_file())]
        pins = fingerprint(files)
        digest = pins[str(executable)]['sha256']
        revision = verified_browser_revision(receipt, digest)
        print(f'Verifying production revision {revision} ({digest})', flush=True)
        with ThreadingHTTPServer(('127.0.0.1', 0), StreamHandler) as server:
            server.fixture = FIXTURE.read_bytes()
            worker = threading.Thread(target=server.serve_forever, daemon=True)
            worker.start()
            try:
                url = f'http://127.0.0.1:{server.server_port}/'
                normal = run_visit(output / 'normal', executable, url, driver_library, None, server)
                seed = output / 'normal/profile/libjs-native-code'
                lookup = run_visit(output / 'lookup', executable, url, driver_library, seed, server)
            finally:
                server.shutdown()
                worker.join()
        if normal['geometry'] != lookup['geometry']:
            raise RuntimeError('Lookup-only geometry differed from the training visit')
        if pins != fingerprint(files):
            raise RuntimeError('An executable, driver or fixture changed during verification')
    result = dict(revision=revision, executable_sha256=digest, normal=normal, lookup=lookup)
    (output / 'result.json').write_text(json.dumps(result, indent=2) + '\n')
    print(f'Passed the native stream layout check on {revision[:10]} with {lookup["native"]["cache_hits"]} lookup-only hits')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    check(parser.parse_args().output.resolve())
