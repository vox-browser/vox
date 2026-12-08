#!/usr/bin/env python3
"""Replay the saved guest YouTube home in Brave and Vox, then check exact RGBA equality."""

import argparse
import base64
from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import threading
import time
from urllib.request import ProxyHandler, build_opener

from capture_brave_reference import launch_command, wait_for_page_debugger
from check_pixel_equality import compare
from completed_browser import completed_browser_lease
from forum_news_pixels import BRAVE, brave_identity, executable_identity, native_capture_environment, write_json
from measure_browser_instructions import CDP, chrome_debugger_endpoint, stop_process
from page_archive import Replay, digest, load_archive

ROOT = Path(__file__).resolve().parents[1]
FIXTURE = ROOT / 'Tests/Browser/Brave/archives/youtube-home-20261208'
ARCHIVE = FIXTURE / 'archive'
REFERENCE = FIXTURE / 'reference/document.png'
URL = 'https://www.youtube.com/'
WIDTH, HEIGHT, SCALE = 1200, 800, 1
SETTLE_SECONDS = 7
SELECTORS = {
    'skeleton': '#home-page-skeleton',
    'header': 'ytd-masthead',
    'search': 'input[name=search_query],input[role=combobox]',
    'page_manager': 'ytd-page-manager',
    'feed': 'ytd-feed-nudge-renderer',
    'consent': 'tp-yt-paper-dialog#dialog',
}
BRAVE_AUDIT = """(() => {
 const selectors = %s;
 const selections = Object.entries(selectors).map(([name, selector]) => ({
  name, elements:[...document.querySelectorAll(selector)].map(element => {
   const {x,y,width,height} = element.getBoundingClientRect();
   const style = getComputedStyle(element);
   return {rect:{x,y,width,height}, text:element.innerText,
           visible:width>0 && height>0 && style.visibility==='visible'};
  })
 }));
 return {url:location.href,title:document.title,ready:document.readyState,
         viewport_width:innerWidth,viewport_height:innerHeight,
         rendering_device_pixel_ratio:devicePixelRatio,selections};
})()""" % json.dumps(SELECTORS)


@contextmanager
def offline_replay(directory):
    directory.mkdir()
    replay = Replay(ARCHIVE, directory / 'replay')
    thread = threading.Thread(target=replay.server.serve_forever)
    thread.start()
    try:
        yield replay
    finally:
        replay.server.shutdown()
        replay.server.server_close()
        thread.join()


def replay_certificate_pin(certificate):
    public = subprocess.check_output(['openssl', 'x509', '-in', certificate, '-noout', '-pubkey'])
    der = subprocess.check_output(['openssl', 'pkey', '-pubin', '-outform', 'der'], input=public)
    return base64.b64encode(hashlib.sha256(der).digest()).decode()


def capture_brave(directory, replay):
    identity = brave_identity(BRAVE)
    write_json(directory / 'identity.json', identity)
    profile = directory / 'profile'
    command = launch_command(str(BRAVE), str(profile), replay.ready['proxy'])
    command += [
        f'--force-device-scale-factor={SCALE}', '--disable-quic',
        '--ignore-certificate-errors-spki-list=' + replay_certificate_pin(replay.ready['ca']),
    ]
    environment = {key: value for key, value in os.environ.items()
                   if not key.lower().endswith('_proxy')}
    client = browser = None
    with (directory / 'browser.log').open('w') as log:
        process = subprocess.Popen(command, env=environment, stdout=log, stderr=log,
                                   start_new_session=True)
        try:
            deadline = time.monotonic() + 30
            while (endpoint := chrome_debugger_endpoint(profile / 'DevToolsActivePort')) is None:
                if process.poll() is not None or time.monotonic() >= deadline:
                    raise RuntimeError('Brave debugger unavailable')
                time.sleep(.05)
            port, socket = endpoint
            browser = CDP(f'ws://127.0.0.1:{port}{socket}')
            opener = build_opener(ProxyHandler({}))
            client = CDP(wait_for_page_debugger(opener, port, deadline))
            for domain in ('Page', 'Runtime', 'Network'):
                client.call(f'{domain}.enable')
            client.call('Network.setCacheDisabled', {'cacheDisabled': True})
            client.call('Network.setBypassServiceWorker', {'bypass': True})
            client.call('Emulation.setDeviceMetricsOverride', dict(
                width=WIDTH, height=HEIGHT, deviceScaleFactor=SCALE, mobile=False))
            client.call('Emulation.setFocusEmulationEnabled', {'enabled': True})
            navigation = client.call('Page.navigate', {'url': URL})
            if navigation.get('errorText'):
                raise RuntimeError(navigation['errorText'])
            deadline = time.monotonic() + 30
            settled_since = None
            while time.monotonic() < deadline:
                audit = client.call('Runtime.evaluate', {
                    'expression': BRAVE_AUDIT, 'returnByValue': True})['result']['value']
                if document_ready(audit):
                    settled_since = settled_since or time.monotonic()
                    if time.monotonic() - settled_since >= SETTLE_SECONDS:
                        break
                else:
                    settled_since = None
                time.sleep(.1)
            write_json(directory / 'audit.json', audit)
            png = client.call('Page.captureScreenshot', {
                'format': 'png', 'captureBeyondViewport': False})['data']
            (directory / 'document.png').write_bytes(base64.b64decode(png))
        finally:
            if client:
                client.sock.close()
            if browser:
                try:
                    browser.call('Browser.close')
                except (OSError, RuntimeError):
                    pass
                browser.sock.close()
            stop_process(process)
    if identity != brave_identity(BRAVE):
        raise RuntimeError('Brave executable or libraries changed during capture')
    return audit


def capture_vox(directory, replay, executable):
    with completed_browser_lease(ROOT, executable) as selected:
        binary = selected.executable
        identity = executable_identity(binary)
        write_json(directory / 'identity.json', identity)
        if selected.receipt:
            write_json(directory / 'production-receipt.json', selected.receipt)
        config = directory / 'config.json'
        audit = directory / 'audit.json'
        write_json(config, dict(describe_native_errors=True, selectors=[
            dict(name=name, selector=selector, limit=4) for name, selector in SELECTORS.items()]))
        environment = native_capture_environment(directory / 'profile', replay.ready['ca'],
            directory / 'cache', audit, config, directory / 'adblock.jsonl', SETTLE_SECONDS)
        # Exercise the ordinary blocker policy so hiding a blocking lightbox
        # fails the same readiness check as a missing consent dialog.
        environment.pop('VOX_BLOCK_COOKIE_BANNERS', None)
        environment.update(VOX_PROXY=replay.ready['proxy'], VOX_CAPTURE_DOCUMENT_ACTIVE='1',
            VOX_CAPTURE_RENDER_DEVICE_PIXEL_RATIO=str(SCALE), VOX_COOKIE_FILE='')
        command = [str(binary), '--headless=screenshot', '--screenshot', str(directory / 'document.png'),
                   '--window-width', str(WIDTH), '--window-height', str(HEIGHT + 84), URL]
        with (directory / 'browser.log').open('w') as log:
            subprocess.run(command, env=environment, stdout=log, stderr=log, timeout=60, check=True)
        if identity != executable_identity(binary):
            raise RuntimeError('Vox executable or libraries changed during capture')
    return json.loads(audit.read_text())


def document_ready(audit):
    if (audit['url'], audit['title'], audit['ready'], audit['viewport_width'],
            audit['viewport_height'], audit['rendering_device_pixel_ratio']) != (
                URL, 'YouTube', 'complete', WIDTH, HEIGHT, SCALE):
        return False
    visible = {group['name'] for group in audit['selections'] if any(
        element.get('visible', True) and element['rect']['width'] > 0
        and element['rect']['height'] > 0 for element in group['elements'])}
    required = SELECTORS.keys() - {'skeleton'}
    return 'skeleton' not in visible and required <= visible


def assert_main_response(directory, expected):
    with (directory / 'replay/requests.jsonl').open() as file:
        responses = [entry for line in file if (entry := json.loads(line)).get('url') == URL]
    if not responses or any(
            row.get('sha256') != expected or row.get('status') != 200 for row in responses):
        raise RuntimeError(f'Replayed main document does not match the archive in {directory.name}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--vox', type=Path)
    parser.add_argument('--diff-tool', type=Path)
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True)
    manifest = load_archive(ARCHIVE)
    receipt = json.loads((FIXTURE / 'RETENTION.json').read_text())
    manifest_hash = digest((ARCHIVE / 'manifest.json').read_bytes())
    reference_hash = digest(REFERENCE.read_bytes())
    if manifest_hash != receipt['manifest_sha256'] or reference_hash != receipt['reference_sha256']:
        raise RuntimeError('Saved archive manifest or Brave reference changed')
    pixel_diff = args.diff_tool.resolve() if args.diff_tool else output / 'pixel_diff'
    if not args.diff_tool:
        compiler = os.environ.get('V_BIN') or shutil.which('v') or str(Path.home() / 'code/v/v')
        subprocess.run([compiler, '-memory-limit', '10G', '-gc', 'none', '-o', str(pixel_diff),
                        str(ROOT / 'tools/pixel_diff.v')], check=True)
    brave, vox = output / 'brave', output / 'vox'
    with offline_replay(brave) as replay:
        brave_audit = capture_brave(brave, replay)
    with offline_replay(vox) as replay:
        vox_audit = capture_vox(vox, replay, args.vox)
    load_archive(ARCHIVE)
    if (manifest_hash != digest((ARCHIVE / 'manifest.json').read_bytes())
            or reference_hash != digest(REFERENCE.read_bytes())):
        raise RuntimeError('Saved archive manifest or reference changed during capture')
    main_sha = manifest['responses'][URL]['sha256']
    for directory in (brave, vox):
        assert_main_response(directory, main_sha)
    stable = compare(REFERENCE, brave / 'document.png', output / 'brave-reference-diff.png', pixel_diff)
    delta = compare(brave / 'document.png', vox / 'document.png', output / 'browser-diff.png', pixel_diff)
    result = dict(main_document_sha256=main_sha, brave_ready=document_ready(brave_audit),
                  vox_ready=document_ready(vox_audit), brave_reference=stable, pixels=delta)
    write_json(output / 'comparison.json', result)
    print(delta['metrics'], end='')
    return 0 if result['brave_ready'] and result['vox_ready'] and stable['exact'] and delta['exact'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
