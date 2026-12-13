"""Compare fresh macOS browser coalitions on a sealed BBC homepage.

Run under run_memory_bounded with the same private PID registry. A separate
pilot per engine pins its PNG. Report observed intervals, including failures.
"""
import argparse
import base64
import hashlib
from pathlib import Path
import statistics
import subprocess
import threading
from urllib.parse import urlsplit

import bbc_browser_instructions as bbc
import hacker_news_firefox_instructions as ff

hn = bbc.browser


def summarize(rounds):
    """Retain both sides of the PNG delivery bracket, including startup."""
    result = {}
    for engine in ('vox', 'brave', 'firefox'):
        rows = [r[engine] for r in rounds]
        hn.require(all(0 < r['lower'] <= r['upper'] for r in rows), 'Invalid counter bracket')
        result[engine] = dict(median_lower=statistics.median(r['lower'] for r in rows),
                              median_upper=statistics.median(r['upper'] for r in rows),
                              minimum=min(r['lower'] for r in rows),
                              maximum=max(r['upper'] for r in rows))
    return result


def measure(engine, app, folder, args):
    if engine == 'firefox':
        row = ff.capture(args, folder)
        hn.require(row['accept_insecure_certs'] and row['content_audit']['passed'],
                   'Firefox replay session or content validation failed')
        row['launch_instruction_interval'] = dict(lower=row['lower'], upper=row['upper'])
    else:
        row = bbc.run_trial(engine, app, folder, args)
    hn.write_json(folder / 'result.json', row)
    print(folder.name, row.get('launch_instruction_interval'), row.get('error', ''), flush=True)
    return row


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--archive', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--memory-guard-registry', required=True, type=Path)
    parser.add_argument('--pilot-only', action='store_true')
    opts = parser.parse_args()
    args = bbc.parse_args(['--archive', str(opts.archive), '--output', str(opts.output),
                           '--memory-guard-registry', str(opts.memory_guard_registry),
                           '--capture-reference', '--timeout', '60'])
    expected = bbc.prepare_capture(args)
    args.firefox = Path('/Applications/Firefox.app')
    apps = dict(vox=args.vox_app, brave=args.brave_app, firefox=args.firefox)
    paths = {p for root in [*apps.values(), args.archive] for p in root.rglob('*') if p.is_file()}
    paths.update([args.diff_tool, args.audit_config, Path(__file__), Path(ff.__file__),
                  Path(bbc.__file__), Path(hn.__file__)])
    paths.update(p for p in hn.COALITION_SERVICES if p.is_file())
    paths.update(hn.native_dependencies(args.vox_app / 'Contents/MacOS/Vox'))
    replay = bbc.Replay(args.archive, args.output / 'replay')
    args.url = bbc.URL
    args.vox_environment = bbc.replay_vox_environment(args, replay.ready)
    args.firefox_replay = urlsplit(replay.ready['proxy']).port
    args.brave_proxy_argument = '--proxy-server=' + replay.ready['proxy'].replace('socks5h:', 'socks5:')
    public = subprocess.check_output(['openssl', 'x509', '-in', replay.ready['ca'], '-pubkey', '-noout'])
    der = subprocess.check_output(['openssl', 'pkey', '-pubin', '-outform', 'der'], input=public)
    args.brave_arguments = ['--ignore-certificate-errors-spki-list=' +
                            base64.b64encode(hashlib.sha256(der).digest()).decode()]
    paths.add(Path(replay.ready['ca']))
    paths.update(Path(__file__).with_name(name) for name in (
        'page_archive.py', 'coalition_instruction_counts.py', 'run_memory_bounded.py',
        'measure_sealed_github_instructions.py', 'site_engines_instructions.py'))
    pinned = hn.fingerprint(paths)
    hn.write_json(args.output / 'inputs.json', dict(files=pinned, expected=expected))
    threading.Thread(target=replay.server.serve_forever, daemon=True).start()
    passed = True
    rounds = []
    try:
        for i in range(1 if opts.pilot_only else 8):
            measurements = {}
            for engine in ff.order(max(0, i - 1), True):
                folder = args.output / f'{engine}-{i}'
                hn.require(hn.fingerprint(paths) == pinned, 'Input changed before launch')
                row = measure(engine, apps[engine], folder, args)
                passed &= row['exit'] == 0
                measurements[engine] = row.get('launch_instruction_interval')
                if i and row['exit'] == 0:
                    verdict = hn.compare(args.output / f'{engine}-0/document.png',
                                         folder / 'document.png', folder / 'diff.png', args.diff_tool)
                    hn.write_json(folder / 'pixels.json', verdict)
                    passed &= verdict['exact']
                hn.require(hn.fingerprint(paths) == pinned, 'Input changed during launch')
            if i:
                rounds.append(measurements)
                hn.write_json(args.output / 'intervals.json', rounds)
            else:
                hn.require(passed, 'Pilot failed')
                for engine in apps:
                    png = args.output / f'{engine}-0/document.png'
                    paths.add(png)
                    pinned.update(hn.fingerprint([png]))
        if rounds and all(all(r.values()) for r in rounds):
            hn.write_json(args.output / 'summary.json', dict(
                validation_passed=passed, observed_instructions=summarize(rounds)))
        hn.require(passed, 'One or more captures failed validation')
    finally:
        replay.server.shutdown()
        replay.server.server_close()


if __name__ == '__main__':
    main()
