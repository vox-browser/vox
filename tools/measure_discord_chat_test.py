import os
from pathlib import Path
import struct
import tempfile
import unittest
from unittest.mock import patch

import measure_discord_chat as bench


class ChatBenchmarkTest(unittest.TestCase):
    def test_prepare_preserves_source_and_links_saved_assets(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            cache = root / 'cache'
            cache.mkdir()
            source = cache / 'Discord #channel.html'
            assets = cache / 'Discord #channel_files'
            assets.mkdir()
            original = b'<img src="./Discord #channel_files/a.png"><div style="height: 1729px;">'
            source.write_bytes(original)
            expected = b'<img src="./assets/a.png"><div style="height: 1729px;display:none;">'
            with patch.object(bench, 'CHAT_HASH', bench.hashlib.sha256(expected).hexdigest()):
                output = bench.prepare(cache, root / 'trial')
                self.assertEqual(output.read_bytes(), expected)
                self.assertEqual(source.read_bytes(), original)
                self.assertTrue((output.parent / 'assets').samefile(assets))
                source.write_bytes(original + b'changed')
                with self.assertRaises(ValueError):
                    bench.prepare(cache, root / 'other')

    def test_png_endpoint_checks_scale_and_window_chrome(self):
        with tempfile.TemporaryDirectory() as directory:
            png = Path(directory) / 'capture.png'
            for width, height, engine in [(1280, 800, 'chrome'), (1280, 884, 'vox')]:
                png.write_bytes(b'\x89PNG\r\n\x1a\n' + bytes(8) + struct.pack('>II', width, height))
                os.utime(png, (100, 100))
                self.assertEqual(bench.png_ms(png, engine, 99000), 1000)
                with self.assertRaises(ValueError):
                    bench.png_ms(png, engine, 101000)
            with self.assertRaises(ValueError):
                bench.png_ms(png, 'chrome', 99000)

    def test_nested_style_work_is_not_counted_twice(self):
        log = """Vox instruction stage begin: 1 10 100 html_font_loading_task
Vox instruction stage begin: 1 11 105 style_update
Vox font display invalidation: family=Example
Vox instruction stage end: 1 11 110
Vox instruction stage end: 1 10 130
Vox instructions cumulative: capture_encoded 150"""
        self.assertEqual(bench.profile_counts(log), dict(instructions=150,
                         font_task_instructions=30, display_invalidations=1))
        with self.assertRaises(ValueError):
            bench.profile_counts(log.replace('end: 1 10', 'end: 1 12'))


if __name__ == '__main__':
    unittest.main()
