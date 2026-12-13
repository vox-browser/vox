"""macOS HN launch-to-viewport PNG diagnostic. Use the shared memory guard and PID registry.

Firefox uses Marionette in a fresh profile. Establish pixel stability against a
separate Firefox pilot. Report the cross-engine pixel difference independently.
"""
import argparse
import base64
import json
import os
from pathlib import Path
import socket
import sys
import struct
import time
from dataclasses import asdict

import hacker_news_browser_instructions as hn
import hacker_news_launch_pilot as pilot
from site_engines_instructions import FIREFOX_PREFS


class Marionette:
    def __init__(self, connection):
        self.connection = connection
        self.stream = connection.makefile('rb')
        self.sequence = 0
        hn.require(self.receive()['marionetteProtocol'] == 3, 'Unexpected Marionette protocol')

    def receive(self):
        size = b''
        while True:
            byte = self.stream.read(1)
            if byte == b':':
                break
            hn.require(byte.isdigit() and len(size) < 9, 'Invalid Marionette frame')
            size += byte
        hn.require(bool(size), 'Empty Marionette frame length')
        payload = self.stream.read(int(size))
        hn.require(len(payload) == int(size), 'Truncated Marionette frame')
        return json.loads(payload)

    def call(self, command, **params):
        self.sequence += 1
        message = json.dumps([0, self.sequence, command, params]).encode()
        self.connection.sendall(str(len(message)).encode() + b':' + message)
        kind, seq, error, result = self.receive()
        hn.require((kind, seq) == (1, self.sequence) and not error, f'{command}: {error}')
        return result

    def evaluate(self, expression):
        return self.call('WebDriver:ExecuteScript', script='return ' + expression, args=[],
                         newSandbox=True, sandbox='default')['value']


def connect(port):
    try:
        channel = socket.create_connection(('127.0.0.1', port), timeout=1)
        channel.settimeout(20)
        return channel
    except OSError:
        return None


def capture(args, folder):
    folder.mkdir()
    profile = folder / 'profile'
    profile.mkdir()
    with socket.socket() as sock:
        sock.bind(('127.0.0.1', 0))
        port = sock.getsockname()[1]
    prefs = {**FIREFOX_PREFS, 'marionette.port': port, 'layout.css.devPixelsPerPx': '2.0',
             'network.proxy.type': 1, 'network.proxy.http': '127.0.0.1',
             'network.proxy.ssl': '127.0.0.1', 'network.proxy.http_port': 1,
             'network.proxy.ssl_port': 1, 'network.proxy.no_proxies_on': '127.0.0.1',
             'network.captive-portal-service.enabled': False, 'network.connectivity-service.enabled': False}
    replay = getattr(args, 'firefox_replay', None)
    if replay:
        # Private, non-forwarding loopback TLS replay only.
        prefs.update({'network.proxy.http': '', 'network.proxy.ssl': '',
                      'network.proxy.socks': '127.0.0.1', 'network.proxy.socks_port': replay,
                      'network.proxy.socks_version': 5, 'network.proxy.socks_remote_dns': True,
                      'network.proxy.failover_direct': False})
    (profile / 'user.js').write_text(''.join(
        f'user_pref({json.dumps(k)}, {json.dumps(v)});\n' for k, v in prefs.items()))
    deadline = time.monotonic() + 60
    app = args.firefox
    binary = app / 'Contents/MacOS/firefox'
    api = hn.MacCoalitionCounters()
    row = dict(start=time.time(), load=os.getloadavg(), cpu_count=os.cpu_count(), scans=[])
    hn.launch(app, ['-no-remote', '-profile', str(profile), '-marionette', 'about:blank'], folder, {})
    pid = hn.wait_until(lambda: hn.root_for(binary, str(profile)), deadline, 'Firefox launch')['pid']
    hn.publish_adopted_processes(args.memory_guard_registry, [pid])
    queue = hn.exit_watch(pid)
    cid = api.resource_coalition(pid)
    existing = json.loads((folder / 'launch.json').read_text())['existing_processes']
    hn.require(pid not in {p['pid'] for p in existing} and cid != api.resource_coalition(os.getpid()),
               'Firefox needs a fresh exclusive coalition')
    client = channel = None
    verified = False
    try:
        def audit_members():
            scan = hn.membership(api, cid, app, pid, deadline, row['scans'], existing_processes=existing)
            hn.publish_adopted_processes(args.memory_guard_registry, scan['private_app_pids'])
        channel = hn.wait_until(lambda: connect(port), deadline, 'Marionette')
        client = Marionette(channel)
        capabilities = {'acceptInsecureCerts': True} if replay else {'capabilities': {'alwaysMatch': {}}}
        session = client.call('WebDriver:NewSession', **capabilities)
        row['accept_insecure_certs'] = session['capabilities'].get('acceptInsecureCerts')
        row['version'] = session['capabilities']['browserVersion']
        hn.require(session['capabilities']['moz:processID'] == pid, 'Wrong Firefox instance')
        verified = True
        x, y = hn.test_display()['position']
        for _ in range(3):
            w, h, dw, dh = client.evaluate('[innerWidth,innerHeight,outerWidth-innerWidth,outerHeight-innerHeight]')
            row['window'] = client.call('WebDriver:SetWindowRect', x=x, y=y,
                                        width=hn.WIDTH+dw, height=hn.HEIGHT+dh)
            if client.evaluate('[innerWidth,innerHeight,devicePixelRatio]') == [hn.WIDTH, hn.HEIGHT, 2]:
                break
        audit_members()
        client.call('WebDriver:Navigate', url=args.url)
        ready = getattr(args, 'readiness_expression', None) or (
            'document.readyState==="complete" && document.fonts.status==="loaded" && '
            '[...document.images].every(i=>i.complete && i.naturalWidth>0)')
        hn.wait_until(lambda: client.evaluate(ready), deadline, 'Firefox readiness')
        if getattr(args, 'post_readiness_expression', None):
            hn.require(client.evaluate(args.post_readiness_expression) is True, 'Firefox decode failed')
        time.sleep(args.settle_seconds)
        audit_members()
        counter = hn.CoalitionCounter(api, cid)
        counter.sample()
        with hn.CounterSampler(counter, .002):
            data = client.call('WebDriver:TakeScreenshot', full=False)['value']
            endpoint = time.monotonic()
            counter.sample()
        before, after = hn.boundary_bracket(list(counter.snapshots), endpoint)
        row.update(lower=before.instructions, upper=after.instructions,
                   brackets=[asdict(before), asdict(after)])
        png = folder / 'document.png'
        png.write_bytes(base64.b64decode(data, validate=True))
        row['png'] = hn.sha(png)
        size = struct.unpack('>II', png.read_bytes()[16:24])
        hn.require(size == (2048, 1536), f'Unexpected screenshot size {size}')
        if getattr(args, 'audit_expression', None):
            row['audit'] = client.evaluate(args.audit_expression)
            hn.write_json(folder / 'audit.json', row['audit'])
            row['content_audit'] = args.content_validator(row['audit'])
        else:
            row['audit'] = client.evaluate('''({url:location.href,ready:document.readyState,
                viewport_width:innerWidth,viewport_height:innerHeight,scale:devicePixelRatio,
                selections:[{name:"stories",count:document.querySelectorAll("tr.athing").length,
                elements:[...document.querySelectorAll("tr.athing")].map(e=>({attributes:{id:e.id}}))}]})''')
            hn.check_content(row['audit'], args.url, args.expected_comments, 'stories')
            hn.require(row['audit']['scale'] == 2, 'Unexpected Firefox scale')
        audit_members()
    finally:
        try:
            if verified:
                client.call('Marionette:Quit', flags=['eForceQuit'])
                row['exit'] = hn.await_exit(queue, deadline)
                row['teardown'] = hn.await_coalition_exit(api, cid, deadline)
            elif (hn.root_for(binary, str(profile)) or {}).get('pid') == pid:
                os.kill(pid, 15)
        finally:
            if client:
                client.stream.close()
            if channel:
                channel.close()
            queue.close()
            row.update(end=time.time(), load_after=os.getloadavg())
            hn.write_json(folder / 'result.json', row)
    hn.require(row['exit'] == 0, 'Firefox exit failed')
    return row


def order(index, compare):
    if not compare:
        return ('firefox',)
    engines = ('vox', 'brave', 'firefox')
    return engines[::-1] if index % 2 else engines


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--memory-guard-registry', type=Path, required=True)
    parser.add_argument('--reference', type=Path)
    parser.add_argument('--repeat', type=int, default=1)
    parser.add_argument('--compare', action='store_true', help='Alternate with Vox and Brave')
    options = parser.parse_args()
    if options.repeat < 1 or ((options.compare or options.repeat > 1) and not options.reference):
        parser.error('Use a positive repeat count and pin a Firefox pilot PNG for comparisons')
    args = pilot.prepare_capture(options.output, Path('Build/pixel-tools/pixel_diff'),
                                 options.memory_guard_registry)
    args.firefox = Path('/Applications/Firefox.app')
    apps = {'firefox': args.firefox}
    variants = []
    if options.compare:
        apps.update(vox=args.vox_app.absolute(), brave=args.brave_app.absolute())
        variants.append(dict(app=str(apps['vox']), environment={}))
    paths = pilot.input_paths(args, variants)
    for app in apps.values():
        paths.update(p for p in app.rglob('*') if p.is_file())
    paths.update([Path(__file__), Path(__file__).with_name('site_engines_instructions.py')])
    if options.reference:
        paths.add(options.reference)
    pinned = hn.fingerprint(paths)
    hn.write_json(args.output / 'inputs.json', dict(files=pinned, command=sys.argv,
                  stories=args.expected_comments, settle=args.settle_seconds))
    pairs = []
    with hn.fixture_server(args.document, args.output, args.home_archive) as args.url:
        for i in range(options.repeat):
            pair = {}
            for engine in order(i, options.compare):
                folder = args.output / f'{engine}-{i+1}'
                hn.require(hn.fingerprint(paths) == pinned, 'Changed input before launch')
                if engine == 'firefox':
                    row = capture(args, folder)
                    verdict = hn.compare(options.reference or args.expected, folder / 'document.png',
                                         folder / 'diff.png', args.diff_tool)
                    print(engine, row['lower'], row['upper'], verdict, flush=True)
                    if options.reference:
                        hn.require(verdict['exact'], 'Firefox reference mismatch')
                else:
                    result = hn.run_browser(engine, apps[engine], folder, args)
                    print(json.dumps(hn.progress_record(i+1, engine, result, 'launch')), flush=True)
                    hn.require(result['exit'] == 0, result.get('error'))
                    pair[engine] = result
                hn.require(hn.fingerprint(paths) == pinned, 'Changed input after launch')
            if options.compare:
                pairs.append(pair)
                hn.write_json(args.output / 'pairs.json', pairs)
    if len(pairs) >= 2:
        hn.write_json(args.output / 'summary.json', hn.evaluate_pairs(pairs, args.target_vox_fraction, 'launch'))


if __name__ == '__main__':
    main()
