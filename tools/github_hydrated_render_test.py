import copy
import errno
import json
import shutil
import tempfile
from unittest.mock import patch
from pathlib import Path
from types import SimpleNamespace
import unittest

import github_hydrated_render as render
import measure_browser_instructions as measurement


def audit():
    return dict(url=render.URL, ready='complete', viewport_width=1024, viewport_height=768,
                selections=[dict(name=name, count=len(elements), elements=elements)
                            for name, elements in {
                                'rows': [dict(text='README.mdFix documentation', attributes={'id': 'folder-row-0'})],
                                'latest': [dict(text='Fix documentation', attributes={'id': ''})],
                                'readme': [dict(text='The complete README', attributes={'id': ''})],
                                'commits': [dict(text='Fix documentation', attributes={'id': '', 'href': '/vlang/v/commit/abc'})],
                            }.items()])


class HydratedRenderTests(unittest.TestCase):
    def test_completed_watchdog_capture_is_retained_once_and_disqualifies_the_run(self):
        with tempfile.TemporaryDirectory() as directory:
            prefix = Path(directory) / '0-brave'
            receipt = prefix.with_suffix('.failure-123.json')
            row = dict(exit=2, valid=False, shutdown_forced=False, instructions=123,
                       document_audit=audit(), pixels=dict(exact=True))
            receipt.write_text(json.dumps(row))
            prefix.with_suffix('.log').write_text('Teardown watchdog expired')
            with patch.object(render, 'MacCounters'), patch.object(
                    measurement, 'run_chrome', side_effect=measurement.ChromeShutdownError(row, receipt)) as run:
                captured = render.capture_brave(None, prefix)
                run.assert_called_once()
            self.assertEqual(captured['instructions'], 123)
            self.assertEqual(captured['document_audit'], audit())
            self.assertEqual(captured['failure_receipt'], str(receipt))
            self.assertFalse(render.clean_exits([dict(exit=0), captured]))
            self.assertTrue(render.clean_exits([dict(exit=0), dict(exit=0, shutdown_forced=False)]))

    def test_forced_crashed_or_unidentified_shutdown_still_stops_collection(self):
        with tempfile.TemporaryDirectory() as directory:
            prefix = Path(directory) / '0-brave'
            receipt = prefix.with_suffix('.failure.json')
            for code, forced, log in [(2, True, 'Teardown watchdog expired'),
                                      (-11, False, 'Teardown watchdog expired'), (2, False, '')]:
                row = dict(exit=code, valid=False, shutdown_forced=forced)
                receipt.write_text(json.dumps(row))
                prefix.with_suffix('.log').write_text(log)
                with patch.object(render, 'MacCounters'), patch.object(
                        measurement, 'run_chrome', side_effect=measurement.ChromeShutdownError(row, receipt)):
                    with self.assertRaises(measurement.ChromeShutdownError):
                        render.capture_brave(None, prefix)

    def test_late_cache_write_retries_cleanup_only(self):
        remove = shutil.rmtree
        captures = []
        with tempfile.TemporaryDirectory() as output:
            def race(path):
                cache = Path(path) / 'compiled-js'
                if not cache.exists():
                    cache.mkdir()
                    raise OSError(errno.ENOTEMPTY, 'late write')
                remove(path)

            with patch.object(render.shutil, 'rmtree', side_effect=race), patch.object(render.time, 'sleep'):
                with render.trial_profile(output) as profile:
                    captures.append(profile)
            self.assertEqual(captures, [profile])
            self.assertFalse(Path(profile).exists())

    def test_cache_rename_retries_cleanup_without_recapturing(self):
        remove = shutil.rmtree
        with tempfile.TemporaryDirectory() as output:
            def race(path):
                cache = Path(path) / 'script.jscc'
                if not cache.exists():
                    cache.touch()
                    raise FileNotFoundError(errno.ENOENT, 'renamed', 'script.jscc.tmp')
                remove(path)

            with patch.object(render.shutil, 'rmtree', side_effect=race) as cleanup, patch.object(render.time, 'sleep'):
                with render.trial_profile(output) as profile:
                    self.assertEqual(cleanup.call_count, 0)
                self.assertEqual(cleanup.call_count, 2)
                self.assertFalse(Path(profile).exists())

    def test_profile_cleanup_fails_on_persistent_or_unrelated_errors(self):
        with tempfile.TemporaryDirectory() as output:
            for code, calls in [(errno.ENOTEMPTY, 6), (errno.ENOENT, 6), (errno.EACCES, 1)]:
                with patch.object(render.shutil, 'rmtree', side_effect=OSError(code, 'failure')) as remove, \
                        patch.object(render.time, 'sleep'):
                    with self.assertRaises(OSError):
                        with render.trial_profile(output):
                            pass
                    self.assertEqual(remove.call_count, calls)

    def test_ssr_names_and_partial_rows_cannot_pass_retained_react_text(self):
        expected = render.content(audit())
        for name, text in [('rows', 'README.md'), ('latest', ''), ('readme', 'The complete')]:
            changed = copy.deepcopy(audit())
            next(g for g in changed['selections'] if g['name'] == name)['elements'][0]['text'] = text
            with self.assertRaises(ValueError):
                render.validate(changed, expected)
        missing = audit()
        next(g for g in missing['selections'] if g['name'] == 'commits')['elements'].clear()
        with self.assertRaises(ValueError):
            render.content(missing)

    def test_readiness_requires_each_pinned_row_without_nested_has(self):
        expected = render.content(audit())
        expected['rows'].append(dict(id='folder-row-1', text='docCommit text'))
        selector = render.ready_selector(expected)
        self.assertIn(':has(#folder-row-0 a[href*="/commit/"])', selector)
        self.assertIn(':has(#folder-row-1 a[href*="/commit/"])', selector)
        self.assertIn('[data-testid=sponsor-button]:not([aria-disabled="true"])', selector)
        self.assertNotIn(':has(tr', selector)

    def test_capture_rejects_errors_wrong_viewport_and_reordered_identity(self):
        expected = render.content(audit())
        for update in [dict(javascript_diagnostics=['author failed']),
                       dict(native_reported_errors=['native failed']),
                       dict(native_reported_error_count=1),
                       dict(native_reported_error_information=['native failed']),
                       dict(url='https://github.com/login'), dict(ready='loading'),
                       dict(viewport_height=700)]:
            with self.assertRaises(ValueError):
                render.validate(dict(audit(), **update), expected)
        changed = audit()
        changed['selections'][0]['elements'][0]['attributes']['id'] = 'folder-row-2'
        with self.assertRaises(ValueError):
            render.validate(changed, expected)
        render.validate(audit(), expected)

    def test_windowed_comparison_and_document_viewport_are_explicit(self):
        args = SimpleNamespace(width=1024, height=768, url=render.URL, vox_chrome_height=112,
                               vox_arg=['--enable-javascript'])
        cmd = measurement.vox_launch_command(args, Path('/Vox'), Path('/out.png'))
        self.assertEqual(cmd[cmd.index('--window-height') + 1], '880')
        self.assertIn('--enable-javascript', cmd)
        args.chrome_windowed = True
        self.assertNotIn('--headless=new', measurement.chrome_launch_command(args, Path('/Brave'), '/profile'))
        args.chrome_windowed = False
        self.assertIn('--headless=new', measurement.chrome_launch_command(args, Path('/Brave'), '/profile'))


if __name__ == '__main__':
    unittest.main()
