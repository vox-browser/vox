import os
from pathlib import Path
import struct
import tempfile
import unittest
from unittest.mock import patch

import measure_discord_chat as bench


class ChatBenchmarkTest(unittest.TestCase):
    def test_thread_profile_separates_stylesheet_encoding_and_publication(self):
        log = """Vox thread instruction stage begin: 1 1 10 css_parsing
Vox thread instruction stage begin: 1 2 12 compiled_stylesheet_encode
Vox thread instruction stage end: 1 2 15
Vox thread instruction stage begin: 1 3 16 compiled_stylesheet_publish
Vox thread instruction stage end: 1 3 23
Vox thread instruction stage end: 1 1 30
Vox instructions cumulative: capture_encoded 300"""
        stages = bench.profile_counts(log, profile_thread=True)['main_thread_inclusive_stages']
        self.assertEqual(stages['css_parsing']['instructions'], 20)
        self.assertEqual(stages['compiled_stylesheet_encode']['instructions'], 3)
        self.assertEqual(stages['compiled_stylesheet_publish']['instructions'], 7)

    def test_thread_clocks_merge_nested_intervals_and_keep_cpu_separate(self):
        log = """Vox thread instruction stage begin: 1 1 10 paint_leaf_border
Vox thread stage time: 1 1 begin 20 100
Vox thread instruction stage begin: 1 2 15 paint_leaf_border
Vox thread stage time: 1 2 begin 21 101
Vox thread stage time: 1 2 end 24 200
Vox thread instruction stage end: 1 2 25
Vox thread stage time: 1 1 end 27 210
Vox thread instruction stage end: 1 1 30
Vox instructions cumulative: capture_encoded 300"""
        result = bench.profile_counts(log, profile_thread=True)
        self.assertEqual(result['main_thread_inclusive_stages']['paint_leaf_border'],
                         dict(calls=2, instructions=20, cpu_ns=7, wall_ns=110))
        for invalid in [log.replace('27 210', '19 210'), log.replace('24 200', '24 90'),
                        log.replace('2 end', '2 begin'),
                        log.replace('Vox thread stage time: 1 1 end 27 210', ''),
                        '\n'.join(line for line in log.splitlines() if 'time: 1 2' not in line)]:
            with self.assertRaises(ValueError):
                bench.profile_counts(invalid, profile_thread=True)

    def test_paired_gaps_can_disagree_with_pooled_medians(self):
        result = bench.timing_summary({'vox': [900, 800, 4500], 'chrome': [700, 1700, 1100]})
        self.assertEqual(result['median_ms'], {'vox': 900, 'chrome': 1100})
        self.assertEqual(result['max_ms'], {'vox': 4500, 'chrome': 1700})
        self.assertEqual(result['median_paired_vox_minus_chrome_ms'], 200)
        self.assertEqual(result['pairs'], 3)
        self.assertEqual(result['wins'], {'vox': 1, 'chrome': 2})
        self.assertEqual(result['ties'], 0)

    def test_timing_summary_preserves_ties_and_rejects_partial_pairs(self):
        result = bench.timing_summary({'vox': [10, 11], 'chrome': [10, 14]})
        self.assertEqual(result['wins'], {'vox': 1, 'chrome': 0})
        self.assertEqual(result['ties'], 1)
        self.assertEqual(result['median_paired_vox_minus_chrome_ms'], -1.5)
        for vox, chrome in [([], []), ([10], []), ([10], [10, 12])]:
            with self.assertRaises(ValueError):
                bench.timing_summary({'vox': vox, 'chrome': chrome})

    def test_total_only_counts_exclude_stage_diagnostics_and_reject_trace_leaks(self):
        with tempfile.TemporaryDirectory() as directory:
            chat = Path(directory) / 'chat.html'
            def run(cmd, *, env, stderr, **kwargs):
                flags = {k for k in env if k.startswith('VOX_')}
                self.assertEqual(flags, {'VOX_PROFILE_INSTRUCTIONS', 'VOX_PROXY', 'VOX_PROFILE_DIR'})
                self.assertEqual(env['VOX_PROFILE_INSTRUCTIONS'], '1')
                stderr.write(trace + b'Vox instructions cumulative: capture_encoded 123\n')
                return bench.subprocess.CompletedProcess(cmd, 0)
            with patch.object(bench.subprocess, 'run', run), patch.object(bench, 'png_ms', return_value=1), \
                    patch.dict(os.environ, VOX_DIAGNOSTIC_LOAD_STAGES='1'):
                trace = b''
                result = bench.capture(chat, 'vox', 0, False, profile_total=True)
                self.assertEqual(result['instructions'], 123)
                self.assertEqual(result['profile'], 'total')
                self.assertNotIn('inclusive_stages', result)
                for trace in (b'Vox instruction stage ', b'Vox thread instruction stage '):
                    with self.assertRaisesRegex(ValueError, 'Unexpected stage tracing'):
                        bench.capture(chat, 'vox', 0, False, profile_total=True)

    def test_total_only_rejects_mixed_modes(self):
        for engine, profile, thread in [('chrome', False, False), ('vox', True, False),
                                        ('vox', False, True)]:
            with self.assertRaisesRegex(ValueError, 'Total-only'):
                bench.capture(None, engine, 0, profile, thread, profile_total=True)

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
                         font_task_instructions=30, display_invalidations=1,
                         inclusive_stages={
                             'html_font_loading_task': dict(calls=1, instructions=30),
                             'style_update': dict(calls=1, instructions=5),
                         }))
        with self.assertRaises(ValueError):
            bench.profile_counts(log.replace('end: 1 10', 'end: 1 12'))

    def test_profile_merges_overlapping_spans_per_process_and_stops_at_capture(self):
        log = """Vox instruction stage begin: 1 1 10 css_parsing
Vox instruction stage begin: 1 2 20 css_parsing
Vox instruction stage begin: 2 1 15 css_parsing
Vox instruction stage end: 1 1 30
Vox instruction stage end: 2 1 25
Vox instruction stage end: 1 2 40
Vox instruction stage begin: 1 3 50 css_parsing
Vox instruction stage end: 1 3 55
Vox instructions cumulative: capture_encoded 60
Vox instruction stage begin: 1 4 70 css_parsing"""
        result = bench.profile_counts(log)
        self.assertEqual(result['inclusive_stages']['css_parsing'], dict(calls=4, instructions=45))
        with self.assertRaises(ValueError):
            bench.profile_counts(log.replace('1 3 55', '1 3 49'))
        with self.assertRaises(ValueError):
            bench.profile_counts(log.replace('end: 1 3', 'end: 1 4'))

    def test_thread_profile_separates_shared_ids_and_merges_nested_css_work(self):
        log = """Vox instruction stage begin: 1 2 100 style_update
Vox thread instruction stage begin: 1 2 10 style_update
Vox thread instruction stage begin: 1 3 12 style_rule_cache
Vox thread instruction stage begin: 1 4 13 style_rule_cache
Vox thread instruction stage end: 1 4 15
Vox thread instruction stage end: 1 3 17
Vox thread instruction stage end: 1 2 20
Vox instruction stage end: 1 2 200
Vox instructions cumulative: capture_encoded 300
Vox thread instruction stage begin: 1 5 21 style_update"""
        result = bench.profile_counts(log, profile_thread=True)
        self.assertEqual(result['inclusive_stages']['style_update']['instructions'], 100)
        self.assertEqual(result['main_thread_inclusive_stages'], {
            'style_update': dict(calls=1, instructions=10),
            'style_rule_cache': dict(calls=2, instructions=5),
        })
        self.assertNotIn('main_thread_inclusive_stages', bench.profile_counts(log))
        for invalid in [log.replace('end: 1 4', 'end: 1 7'),
                        log.replace('end: 1 3 17', 'end: 1 3 11'),
                        'Vox thread instruction stage unavailable: 1 0 error=1\n' + log,
                        'Vox instructions cumulative: capture_encoded 200']:
            with self.assertRaises(ValueError):
                bench.profile_counts(invalid, profile_thread=True)


if __name__ == '__main__':
    unittest.main()
