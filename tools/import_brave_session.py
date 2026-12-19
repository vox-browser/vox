#!/usr/bin/env python3
"""Copy one site's Brave session into Vox's private, read-only cookie jar.

usage: import_brave_session.py --site x [--site reddit] [--output JAR]

Run explicitly when the account owner wants to reuse their Brave login. Brave
decrypts its own cookies in an isolated temporary profile that holds only the
selected site's rows; no Keychain password or cookie value is printed, and the
original profile is never changed. Rows for other sites already in the jar are
kept, so importing X does not drop an earlier Reddit import.

macOS protects Brave's profile from other applications. Run this from a
terminal that may read it (System Settings > Privacy & Security > Full Disk
Access, or approve the prompt), with Brave closed so its database is complete.
"""

import argparse
import json
import os
from pathlib import Path
import shutil
import sqlite3
import subprocess
import tempfile
import time
import urllib.request

from measure_browser_instructions import CDP, chrome_debugger_endpoint, stop_process

# domains: registrable domains whose cookies belong to the session.
# urls: pages whose cookies Brave reports. session: the login cookie.
SITES = {
    'reddit': dict(domains=['reddit.com'], urls=['https://old.reddit.com/', 'https://www.reddit.com/'],
                   session='reddit_session', label='Reddit'),
    'x': dict(domains=['x.com', 'twitter.com'],
              urls=['https://x.com/', 'https://api.x.com/', 'https://twitter.com/'],
              session='auth_token', label='X'),
}


def in_domains(domain, domains):
    host = domain.lower().lstrip('.')
    return any(host == site or host.endswith('.' + site) for site in domains)


def site_cookie_lines(cookies, domains):
    lines = []
    for cookie in cookies:
        domain = cookie['domain'].lower()
        if not in_domains(domain, domains):
            continue
        # A Netscape jar cannot represent partition keys. Do not flatten them.
        if cookie.get('partitionKey') or cookie.get('partitionKeyOpaque'):
            continue
        if not cookie.get('session') and cookie['expires'] <= time.time():
            continue
        fields = [('#HttpOnly_' if cookie['httpOnly'] else '') + domain,
                  'TRUE' if domain.startswith('.') else 'FALSE', cookie['path'],
                  'TRUE' if cookie['secure'] else 'FALSE',
                  str(max(0, int(cookie['expires']))), cookie['name'], cookie['value']]
        if any(any(char in field for char in '\r\n\t') for field in fields):
            raise ValueError('Cookie contains a control character')
        lines.append('\t'.join(fields))
    return lines


def merged_jar(existing, lines, domains):
    """Replace the site's rows in an existing Netscape jar and keep the rest."""
    kept = []
    for line in existing.splitlines():
        if line == '# Netscape HTTP Cookie File' or not line.strip():
            continue
        entry = line[len('#HttpOnly_'):] if line.startswith('#HttpOnly_') else line
        if not entry.startswith('#') and in_domains(entry.split('\t', 1)[0], domains):
            continue
        kept.append(line)
    return '\n'.join(['# Netscape HTTP Cookie File', *kept, *lines]) + '\n'


def copy_site_database(source, destination, domains):
    """Copy WAL alongside the database, then remove all unrelated cookie rows."""
    for suffix in ['', '-wal', '-shm']:
        path = source.with_name(source.name + suffix)
        if path.exists():
            shutil.copy2(path, destination.with_name(destination.name + suffix))
    with sqlite3.connect(destination) as database:
        if database.execute('PRAGMA quick_check').fetchone() != ('ok',):
            raise RuntimeError('Cookie database changed during copy; retry the import')
        clauses = ' AND '.join("host_key != ? AND host_key NOT LIKE ?" for _ in domains)
        arguments = [value for site in domains for value in (site, '%.' + site)]
        database.execute('DELETE FROM cookies WHERE ' + clauses, arguments)
        database.commit()
        database.execute('VACUUM')


def export_session(binary, source, output, site):
    config = SITES[site]
    client = process = None
    with tempfile.TemporaryDirectory(prefix='vox-brave-session-') as temporary:
        profile = Path(temporary)
        (profile / 'Default').mkdir()
        copy_site_database(source, profile / 'Default/Cookies', config['domains'])
        try:
            with (profile / 'brave.log').open('w') as log:
                process = subprocess.Popen([
                    str(binary), '--headless=new', '--no-first-run', '--no-default-browser-check',
                    '--disable-background-networking', '--disable-sync', '--remote-debugging-port=0',
                    '--user-data-dir=' + str(profile), 'about:blank'],
                    stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
                deadline = time.monotonic() + 30
                while not (endpoint := chrome_debugger_endpoint(profile / 'DevToolsActivePort')):
                    if process.poll() is not None or time.monotonic() >= deadline:
                        raise RuntimeError('Isolated Brave cookie reader did not start')
                    time.sleep(.05)
                opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
                with opener.open(f'http://127.0.0.1:{endpoint[0]}/json/list', timeout=10) as response:
                    targets = json.load(response)
                client = CDP(next(t['webSocketDebuggerUrl'] for t in targets if t['type'] == 'page'))
                cookies = client.call('Network.getCookies', {'urls': config['urls']})['cookies']
                lines = site_cookie_lines(cookies, config['domains'])
                if not any(line.split('\t')[5] == config['session'] for line in lines):
                    raise RuntimeError(f"Brave has no unexpired {config['label']} session; sign in there first")
                output.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
                existing = output.read_text() if output.exists() else ''
                descriptor, staged = tempfile.mkstemp(prefix='.imported-cookies-', dir=output.parent)
                try:
                    with os.fdopen(descriptor, 'w') as jar:
                        jar.write(merged_jar(existing, lines, config['domains']))
                    os.replace(staged, output)
                finally:
                    if os.path.exists(staged):
                        os.unlink(staged)
                client.call('Browser.close')
                process.wait(timeout=10)
                return len(lines)
        finally:
            if client is not None:
                client.sock.close()
            if process is not None:
                stop_process(process)


def main(default_sites=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument('--site', action='append', choices=sorted(SITES),
                        help='site session to import; repeatable')
    parser.add_argument('--binary', type=Path, default=Path('/Applications/Brave Browser.app/Contents/MacOS/Brave Browser'))
    parser.add_argument('--cookies', type=Path, default=Path.home() / 'Library/Application Support/BraveSoftware/Brave-Browser/Default/Cookies')
    parser.add_argument('--output', type=Path, default=Path.home() / 'Library/Application Support/Vox/imported-cookies.txt')
    args = parser.parse_args()
    sites = args.site or default_sites
    if not sites:
        parser.error('choose at least one --site')
    for site in sites:
        count = export_session(args.binary, args.cookies, args.output, site)
        print(f"Imported {count} {SITES[site]['label']} cookies into {args.output} (mode 0600).")


if __name__ == '__main__':
    main()
