import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from bbc_replay_clock import URL, clock_script, freeze
from page_archive import checked_response_body, digest, load_archive


class ReplayClockTest(unittest.TestCase):
    def test_only_inserts_clock_and_preserves_source_and_subresources(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            source, output = root / 'original', root / 'fixed'
            (source / 'bodies').mkdir(parents=True)
            original = b'<html><head><script src="/a.js"></script></head></html>'
            entries = {}
            for url, body in [(URL, original), (URL + 'a.js', b'window.seen = Date.now()')]:
                (source / 'bodies' / digest(body)).write_bytes(body)
                entries[url] = dict(bytes=len(body), sha256=digest(body), headers=[
                    dict(name='Date', value='Thu, 01 Jan 1970 00:00:03 GMT')])
            manifest = dict(version=1, sealed_unix=1, url=URL, responses=entries)
            (source / 'manifest.json').write_text(json.dumps(manifest))
            freeze(source, output)
            fixed = load_archive(output)
            self.assertEqual(manifest, load_archive(source))
            self.assertEqual(fixed['benchmark_clock']['epoch_ms'], 3000)
            self.assertEqual(fixed['responses'][URL + 'a.js'], entries[URL + 'a.js'])
            self.assertEqual(checked_response_body(output, URL, fixed['responses'][URL]),
                             original.replace(b'<head>', b'<head>' + clock_script(3000)))
            with self.assertRaises(ValueError):
                freeze(output, root / 'twice')
            with self.assertRaises(FileExistsError):
                freeze(source, output)

    @unittest.skipUnless(shutil.which('node'), 'Node required')
    def test_date_calls_and_explicit_dates_keep_monotonic_clock(self):
        script = clock_script(1234000).decode().removeprefix('<script>').removesuffix('</script>')
        subprocess.run(['node', '-e', """
const assert = require('node:assert/strict'), timer = performance.now;
""" + script + """
assert.equal(Date.now(), 1234000);
assert.equal(+new Date(), 1234000);
assert.equal(Date(0), new Date(1234000).toString());
assert.equal(+new Date(0), 0);
assert.equal(Date.parse('1970-01-01'), 0);
assert.equal(Date.UTC(1970, 0), 0);
class Sub extends Date {}
assert.ok(new Sub() instanceof Sub);
assert.equal(+new Sub(), 1234000);
assert.equal(performance.now, timer);
"""], check=True)
