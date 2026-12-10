#!/usr/bin/env python3
"""Count retired CPU instructions for live-site loads in several browsers.

Run under tools/run_memory_bounded.py with --adopt-pids-from REGISTRY and pass
the same --memory-guard-registry. Each trial launches a fresh browser process
through LaunchServices (`open -n`), which gives it its own resource coalition.
That coalition's cumulative counter includes every live and exited browser
task since launch; GPU execution and services outside the coalition are
excluded.

Scope: browser launch through load settle. The endpoint is the start of the
first window of --quiet-seconds (no earlier than --min-seconds) whose coalition
instruction rate stays below --quiet-rate, capped at --max-seconds. Runs that
reach the cap are flagged. Each browser uses a private copy of a seed profile
that already completed its first launch on about:blank, so one-time first-run
downloads are not counted, while page caches and cookies start empty.

Page identity is checked after the endpoint from the browser's own history
(title of the loaded URL). This is a live-network comparison of observed counts,
not an acceptance cohort under AGENTS.md: pages, scripts and network responses
are not pinned between browsers or trials.
"""
import argparse
import ctypes
import json
import os
from pathlib import Path
import shutil
import signal
import sqlite3
import statistics
import subprocess
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parent))
from coalition_instruction_counts import MacCoalitionCounters  # noqa: E402
from run_memory_bounded import publish_adopted_processes  # noqa: E402

REPO = Path(__file__).resolve().parents[1]
WIDTH, HEIGHT = 1280, 900

SITES = {
    'chatgpt': 'https://chatgpt.com/',
    'hn': 'https://news.ycombinator.com/',
    'old-reddit': 'https://old.reddit.com/',
    'github-vlang': 'https://github.com/vlang/v',
}

# Sites named by --proxy-sites are fetched through --proxy (SOCKS5, remote DNS)
# in every browser; other sites connect directly.

BROWSERS = {
    'vox': dict(name='Vox', app=REPO / 'Build/v/Vox.app', exe='Contents/MacOS/Vox'),
    'brave': dict(name='Brave', app=Path('/Applications/Brave Browser.app'),
                  exe='Contents/MacOS/Brave Browser'),
    'ungoogled': dict(name='Ungoogled Chromium', app=Path('/Applications/Chromium.app'),
                      exe='Contents/MacOS/Chromium'),
    'firefox': dict(name='Firefox', app=Path('/Applications/Firefox.app'),
                    exe='Contents/MacOS/firefox'),
}

FIREFOX_PREFS = {
    'browser.shell.checkDefaultBrowser': False,
    'browser.startup.homepage_override.mstone': 'ignore',
    'browser.aboutwelcome.enabled': False,
    'trailhead.firstrun.didSeeAboutWelcome': True,
    'startup.homepage_welcome_url': '',
    'startup.homepage_welcome_url.additional': '',
    'datareporting.policy.dataSubmissionPolicyBypassNotification': True,
    'toolkit.telemetry.reportingpolicy.firstRun': False,
    'browser.sessionstore.resume_from_crash': False,
    'browser.tabs.warnOnClose': False,
    'browser.warnOnQuit': False,
    'network.proxy.type': 0,
}

libc = ctypes.CDLL('/usr/lib/libSystem.B.dylib', use_errno=True)
libc.proc_listallpids.argtypes = [ctypes.c_void_p, ctypes.c_int]
libc.proc_listallpids.restype = ctypes.c_int
libc.proc_pidpath.argtypes = [ctypes.c_int, ctypes.c_char_p, ctypes.c_uint32]
libc.proc_pidpath.restype = ctypes.c_int


def all_pids():
    buffer = (ctypes.c_int * 16384)()
    count = libc.proc_listallpids(buffer, ctypes.sizeof(buffer))
    return [buffer[i] for i in range(max(count, 0)) if buffer[i] > 0]


def pid_path(pid):
    buffer = ctypes.create_string_buffer(4096)
    return buffer.value.decode(errors='replace') if libc.proc_pidpath(pid, buffer, 4096) > 0 else ''


def coalition_members(api, cid):
    members = []
    for pid in all_pids():
        try:
            if api.resource_coalition(pid) == cid:
                members.append(dict(pid=pid, executable=pid_path(pid)))
        except (OSError, RuntimeError):
            pass
    return members


def clean_environment():
    return {k: v for k, v in os.environ.items()
            if not k.startswith(('VOX_', 'LADYBIRD_', 'JSC_', 'GC_', 'DYLD_'))
            and 'proxy' not in k.lower()}


def ps_rows():
    output = subprocess.run(['ps', '-axww', '-o', 'pid=,ppid=,command='], capture_output=True,
                            text=True, check=True).stdout
    rows = []
    for line in output.splitlines():
        pid, ppid, command = line.strip().split(None, 2)
        rows.append(dict(pid=int(pid), ppid=int(ppid), command=command))
    return rows


def browser_arguments(key, profile, url, proxy=None):
    if key == 'vox':
        return ['--window-width', str(WIDTH), '--window-height', str(HEIGHT), url]
    if key == 'firefox':
        return ['-no-remote', '-profile', str(profile), '-width', str(WIDTH), '-height', str(HEIGHT), url]
    proxy_arguments = [f'--proxy-server=socks5://{proxy[0]}:{proxy[1]}'] if proxy else []
    return ['--user-data-dir=' + str(profile), '--no-first-run', '--no-default-browser-check',
            f'--window-size={WIDTH},{HEIGHT}', '--window-position=40,40', *proxy_arguments, url]


def environment_for(key, profile, cache, proxy=None):
    if key == 'vox':
        # An empty VOX_COOKIE_FILE keeps the account's imported session jar out,
        # matching the other browsers' logged-out private profiles.
        environment = dict(VOX_PROFILE_DIR=str(profile), LADYBIRD_CACHE_DIR=str(cache),
                           VOX_TEST_WINDOW='1', VOX_COOKIE_FILE='')
        if proxy:
            environment['VOX_PROXY'] = f'socks5h://{proxy[0]}:{proxy[1]}'
        return environment
    return {}


def firefox_proxy_prefs(profile, proxy):
    prefs = {'network.proxy.type': 1, 'network.proxy.socks': proxy[0],
             'network.proxy.socks_port': proxy[1], 'network.proxy.socks_version': 5,
             'network.proxy.socks_remote_dns': True}
    with (profile / 'user.js').open('a') as file:
        file.writelines(f'user_pref("{name}", {json.dumps(value)});\n' for name, value in prefs.items())


def launch(key, profile, cache, url, folder, proxy=None):
    spec = BROWSERS[key]
    exe = str(spec['app'] / spec['exe'])
    existing = {row['pid'] for row in ps_rows()}
    arguments = browser_arguments(key, profile, url, proxy)
    command = ['/usr/bin/open', '-n', '-g', '-a', str(spec['app']),
               '--stdout', str(folder / 'stdout.log'), '--stderr', str(folder / 'stderr.log')]
    for name, value in sorted(environment_for(key, profile, cache, proxy).items()):
        command += ['--env', f'{name}={value}']
    command += ['--args', *arguments]
    started = time.monotonic()
    subprocess.run(command, env=clean_environment(), check=True)
    expected = exe + ' ' + ' '.join(arguments)
    deadline = time.monotonic() + 20
    while time.monotonic() < deadline:
        roots = [row for row in ps_rows() if row['pid'] not in existing
                 and row['command'].startswith(exe) and row['command'].endswith(' '.join(arguments))
                 and (key != 'vox' or row['ppid'] == 1)]
        if len(roots) > 1:
            raise RuntimeError(f'Ambiguous {key} root: {roots}')
        if roots:
            return roots[0], command, started, expected
        time.sleep(.02)
    raise RuntimeError(f'{key} did not start')


def terminate(api, cid, root_pid, graceful=True, timeout=15):
    if graceful:
        try:
            os.kill(root_pid, signal.SIGTERM)
        except ProcessLookupError:
            pass
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline and coalition_members(api, cid):
            time.sleep(.2)
    for row in coalition_members(api, cid):
        try:
            os.kill(row['pid'], signal.SIGKILL)
        except ProcessLookupError:
            pass
    deadline = time.monotonic() + 10
    while time.monotonic() < deadline and coalition_members(api, cid):
        time.sleep(.2)


def prepare_seed(key, seeds, args, registry):
    seeds = seeds.resolve()
    seed = seeds / key
    if seed.exists():
        return seed
    staging = seeds / (key + '.staging')
    shutil.rmtree(staging, ignore_errors=True)
    profile = staging / 'profile'
    profile.mkdir(parents=True)
    if key == 'firefox':
        (profile / 'user.js').write_text(''.join(
            f'user_pref("{name}", {json.dumps(value)});\n' for name, value in FIREFOX_PREFS.items()))
    api = MacCoalitionCounters()
    root, _, _, _ = launch(key, profile, staging / 'cache', 'about:blank', staging)
    cid = api.resource_coalition(root['pid'])
    if registry:
        publish_adopted_processes(registry, [root['pid']])
    time.sleep(args.seed_seconds)
    terminate(api, cid, root['pid'])
    for name in ['Default/History', 'Default/History-journal', 'places.sqlite', 'places.sqlite-wal',
                 'history.json', 'sessionstore-backups', 'sessionstore.jsonlz4', 'Singleton*',
                 '.parentlock', 'lock', '.startup-incomplete', '*.lock']:
        for path in profile.glob(name):
            if path.is_dir():
                shutil.rmtree(path)
            else:
                path.unlink()
    staging.rename(seed)
    return seed


def page_titles(key, profile):
    """Read visited URL/title pairs after the browser has exited."""
    try:
        if key == 'vox':
            path = profile / 'history.json'
            if not path.exists():
                return []
            data = json.loads(path.read_text())
            visits = data if isinstance(data, list) else data.get('visits', data.get('entries', []))
            return [[row.get('url', ''), row.get('title', '')] for row in visits if isinstance(row, dict)]
        path = profile / ('places.sqlite' if key == 'firefox' else 'Default/History')
        if not path.exists():
            return []
        query = ('select url, title from moz_places where visit_count > 0' if key == 'firefox'
                 else 'select url, title from urls')
        with sqlite3.connect(f'file:{path}?mode=ro', uri=True) as db:
            return [list(row) for row in db.execute(query)]
    except Exception as error:  # Identity evidence only; never hides the counters.
        return [['error', repr(error)]]


def settle_endpoint(trace, args):
    """First sample at or after min_seconds followed by a quiet window."""
    for i, (t, instructions) in enumerate(trace):
        if t < args.min_seconds:
            continue
        for later_t, later_instructions in trace[i + 1:]:
            if later_t - t >= args.quiet_seconds:
                rate = (later_instructions - instructions) / (later_t - t)
                if rate < args.quiet_rate:
                    return i
                break
    return None


def run_trial(key, site, trial, args, seeds, registry):
    folder = args.output / f'{trial:02d}-{site}-{key}'
    folder.mkdir(parents=True)
    profile, cache = folder / 'profile', folder / 'cache'
    shutil.copytree(prepare_seed(key, seeds, args, registry) / 'profile', profile, symlinks=True)
    cache.mkdir()
    proxy = args.proxy if site in args.proxy_sites else None
    if proxy and key == 'firefox':
        firefox_proxy_prefs(profile, proxy)
    result = dict(browser=key, site=site, trial=trial, url=SITES[site],
                  proxy=f'socks5://{proxy[0]}:{proxy[1]}' if proxy else None,
                  host_before=dict(cpu_count=os.cpu_count(), load_average=os.getloadavg(),
                                   timestamp=time.time()))
    api = MacCoalitionCounters()
    root, command, started, _ = launch(key, profile, cache, SITES[site], folder, proxy)
    result.update(command=command, root=root)
    cid = api.resource_coalition(root['pid'])
    if cid == api.resource_coalition(os.getpid()):
        raise RuntimeError('Browser inherited the observer coalition')
    result['resource_coalition'] = cid
    trace, members_seen, last_scan = [], {}, 0
    endpoint_index = None
    try:
        while True:
            reading = api.read(cid)
            now = reading.sample_completed - started
            trace.append((now, reading.instructions))
            if now - last_scan >= 1:
                last_scan = now
                for row in coalition_members(api, cid):
                    members_seen.setdefault(row['pid'], row['executable'])
                if registry:
                    publish_adopted_processes(registry, list(members_seen))
            if now >= args.max_seconds:
                break
            if trace[0][0] <= args.min_seconds and now >= args.min_seconds + args.quiet_seconds:
                endpoint_index = settle_endpoint(trace, args)
                if endpoint_index is not None:
                    break
            time.sleep(args.interval)
    finally:
        terminate(api, cid, root['pid'])
    capped = endpoint_index is None
    if capped:
        endpoint_index = len(trace) - 1
    endpoint_seconds, endpoint_instructions = trace[endpoint_index]
    foreign = {pid: path for pid, path in members_seen.items()
               if not path.startswith(str(BROWSERS[key]['app']))}
    result.update(
        endpoint_seconds=endpoint_seconds, instructions=endpoint_instructions,
        capped=capped, first_sample_seconds=trace[0][0],
        instructions_at_max=trace[-1][1], trace=trace,
        coalition_members=[dict(pid=p, executable=e) for p, e in sorted(members_seen.items())],
        non_bundle_members=sorted(set(foreign.values())),
        titles=page_titles(key, profile),
        host_after=dict(load_average=os.getloadavg(), timestamp=time.time()))
    (folder / 'result.json').write_text(json.dumps(result, indent=1))
    shutil.rmtree(profile, ignore_errors=True)
    shutil.rmtree(cache, ignore_errors=True)
    return result


def summarize(results):
    summary = {}
    for row in results:
        cell = summary.setdefault(row['site'], {}).setdefault(row['browser'], dict(values=[], capped=0))
        cell['values'].append(row['instructions'])
        cell['capped'] += row['capped']
    for site in summary.values():
        for cell in site.values():
            cell['median'] = statistics.median(cell['values'])
            cell['min'], cell['max'] = min(cell['values']), max(cell['values'])
    return summary


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--browsers', default=','.join(BROWSERS))
    parser.add_argument('--sites', default=','.join(SITES))
    parser.add_argument('--repeat', type=int, default=3)
    parser.add_argument('--interval', type=float, default=.1)
    parser.add_argument('--min-seconds', type=float, default=3)
    parser.add_argument('--quiet-seconds', type=float, default=3)
    parser.add_argument('--quiet-rate', type=float, default=100e6, help='instructions per second')
    parser.add_argument('--max-seconds', type=float, default=45)
    parser.add_argument('--seed-seconds', type=float, default=15)
    parser.add_argument('--memory-guard-registry', type=Path)
    parser.add_argument('--proxy', default='127.0.0.1:1337', help='SOCKS5 HOST:PORT')
    parser.add_argument('--proxy-sites', default='chatgpt', help='comma-separated sites to proxy')
    args = parser.parse_args()
    host, port = args.proxy.rsplit(':', 1)
    args.proxy, args.proxy_sites = (host, int(port)), set(filter(None, args.proxy_sites.split(',')))
    args.output = args.output.resolve()
    browsers, sites = args.browsers.split(','), args.sites.split(',')
    args.output.mkdir(parents=True, exist_ok=True)
    seeds = args.output / 'seeds'
    seeds.mkdir(exist_ok=True)
    results_path = args.output / 'results.jsonl'
    for trial in range(args.repeat):
        for site_index, site in enumerate(sites):
            shift = (trial + site_index) % len(browsers)
            for key in browsers[shift:] + browsers[:shift]:
                try:
                    row = run_trial(key, site, trial, args, seeds, args.memory_guard_registry)
                    row = {k: v for k, v in row.items() if k != 'trace'}
                except Exception as error:
                    row = dict(browser=key, site=site, trial=trial, error=repr(error))
                with results_path.open('a') as file:
                    file.write(json.dumps(row) + '\n')
                print(json.dumps({k: row.get(k) for k in ('browser', 'site', 'trial', 'instructions',
                                                         'endpoint_seconds', 'capped', 'error')}),
                      flush=True)
    rows = [json.loads(line) for line in results_path.read_text().splitlines()]
    summary = summarize([row for row in rows if 'instructions' in row])
    (args.output / 'summary.json').write_text(json.dumps(summary, indent=1))
    print(json.dumps(summary, indent=1))


if __name__ == '__main__':
    main()
