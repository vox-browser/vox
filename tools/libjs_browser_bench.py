#!/usr/bin/env python3
"""Run a LibJS microbenchmark page in a Vox bundle and print its result.

The page writes its result text into #result, starting with "done"; the
capture audit reports it. Compiled code runs through the packaged bulk
runner, as in browsing; test harnesses compile it differently.

  python3 tools/libjs_browser_bench.py [--executable PATH] [--page PATH]
      [--runs N] [VAR=VALUE ...]
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def run_once(executable, page, extra, timeout):
    work = Path(tempfile.mkdtemp(prefix='vox-libjs-bench-'))
    try:
        config = work / 'audit-config.json'
        audit = work / 'audit.json'
        config.write_text(json.dumps(dict(selectors=[dict(name='result', selector='#result')])))
        env = {k: v for k, v in os.environ.items()
               if not k.startswith(('VOX_', 'LADYBIRD_')) and 'proxy' not in k.lower()}
        env.update(VOX_TEST_WINDOW='1', VOX_PROFILE_DIR=str(work / 'profile'), LADYBIRD_CACHE_DIR=str(work / 'cache'),
                   VOX_CAPTURE_AUDIT_CONFIG=str(config), VOX_CAPTURE_AUDIT_PATH=str(audit),
                   VOX_NATIVE_OBSERVATION_INTERVAL_MS='200')
        env.update(extra)
        with open(work / 'log.txt', 'wb') as log:
            process = subprocess.Popen([str(executable), '--enable-javascript', '--js-engine=libjs', str(page)],
                                       env=env, stdout=log, stderr=subprocess.STDOUT)
            result = None
            deadline = time.monotonic() + timeout
            while time.monotonic() < deadline and result is None:
                time.sleep(0.5)
                try:
                    match = re.search(r'done[^"]*', audit.read_text())
                    result = match.group(0) if match else None
                except OSError:
                    pass
            process.terminate()
            try:
                process.wait(timeout=10)
            except subprocess.TimeoutExpired:
                process.kill()
        return result or 'NO RESULT'
    finally:
        shutil.rmtree(work, ignore_errors=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--executable', type=Path)
    parser.add_argument('--page', type=Path, default=ROOT / 'tools/libjs_string_loops_bench.html')
    parser.add_argument('--runs', type=int, default=1)
    parser.add_argument('--timeout', type=float, default=90)
    parser.add_argument('env', nargs='*', help='VAR=VALUE settings for Vox')
    args = parser.parse_args()
    executable = args.executable
    if executable is None:
        executable = Path(json.loads((ROOT / 'Build/production-build/latest.json').read_text())['executable'])
    extra = dict(item.split('=', 1) for item in args.env)
    for _ in range(args.runs):
        print(run_once(executable, args.page.resolve(), extra, args.timeout), flush=True)


if __name__ == '__main__':
    main()
