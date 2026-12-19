import sqlite3
from pathlib import Path
import tempfile
import unittest

from import_brave_session import SITES, copy_site_database, merged_jar, site_cookie_lines


def cookie(domain, name='auth_token', **overrides):
    return dict(domain=domain, path='/', secure=True, httpOnly=True,
                session=True, expires=-1, name=name, value='fixture', **overrides)


class BraveSessionImportTests(unittest.TestCase):
    def test_x_export_keeps_x_and_twitter_hosts_only(self):
        domains = SITES['x']['domains']
        lines = site_cookie_lines([cookie('.x.com'), cookie('api.x.com', 'ct0'), cookie('.twitter.com'),
                                   cookie('.notx.com'), cookie('.x.com.evil.test'),
                                   cookie('.x.com', partitionKey={'topLevelSite': 'https://other.test'})], domains)
        self.assertEqual([line.split('\t')[0] for line in lines],
                         ['#HttpOnly_.x.com', '#HttpOnly_api.x.com', '#HttpOnly_.twitter.com'])

    def test_merge_replaces_only_the_imported_site(self):
        existing = '\n'.join(['# Netscape HTTP Cookie File',
                              '#HttpOnly_.reddit.com\tTRUE\t/\tTRUE\t0\treddit_session\told',
                              '.x.com\tTRUE\t/\tTRUE\t0\tct0\tstale',
                              '#HttpOnly_.x.com\tTRUE\t/\tTRUE\t0\tauth_token\tstale']) + '\n'
        fresh = site_cookie_lines([cookie('.x.com')], SITES['x']['domains'])
        self.assertEqual(merged_jar(existing, fresh, SITES['x']['domains']).splitlines(), [
            '# Netscape HTTP Cookie File',
            '#HttpOnly_.reddit.com\tTRUE\t/\tTRUE\t0\treddit_session\told',
            '#HttpOnly_.x.com\tTRUE\t/\tTRUE\t0\tauth_token\tfixture'])
        self.assertEqual(merged_jar('', fresh, SITES['x']['domains']).splitlines()[0],
                         '# Netscape HTTP Cookie File')

    def test_profile_copy_contains_only_the_site(self):
        with tempfile.TemporaryDirectory() as directory:
            source, destination = Path(directory) / 'source', Path(directory) / 'Cookies'
            with sqlite3.connect(source) as database:
                database.execute('CREATE TABLE cookies(host_key TEXT, value TEXT)')
                database.executemany('INSERT INTO cookies VALUES(?,?)', [
                    ('.x.com', 'fixture'), ('api.x.com', 'fixture'), ('.twitter.com', 'fixture'),
                    ('.reddit.com', 'unrelated'), ('x.com.evil.test', 'unrelated'), ('notx.com', 'unrelated')])
            before = source.read_bytes()
            copy_site_database(source, destination, SITES['x']['domains'])
            self.assertEqual(source.read_bytes(), before)
            with sqlite3.connect(destination) as database:
                hosts = database.execute('SELECT host_key FROM cookies ORDER BY host_key').fetchall()
            self.assertEqual(hosts, [('.twitter.com',), ('.x.com',), ('api.x.com',)])


if __name__ == '__main__':
    unittest.main()
