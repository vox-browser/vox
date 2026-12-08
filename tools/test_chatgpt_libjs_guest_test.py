import copy
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import Mock, patch

from test_chatgpt_libjs_guest import (
    PROMPT, close_browser, focused_editor, verified_browser_revision, verify_shutdown_cache, visible_turn,
    wait_for_code_cache_helpers,
)


def element(text, *, y=20, width=30, **attributes):
    return dict(text=text, attributes=attributes,
                rect=dict(x=20, y=y, width=width, height=20))


def audit(**selections):
    return dict(viewport_width=1024, viewport_height=768,
                selections=[dict(name=name, elements=elements)
                            for name, elements in selections.items()])


def cache_receipt(*, lookup_only=False):
    return dict(engine='libjs', native_context_initialized=False, libjs_execution_generation=24,
                native=dict(abi='test-abi', lookup_only=lookup_only, cache_hits=2, cache_misses=1,
                            compiled_executables=0 if lookup_only else 1, pending_executables=0,
                            compiler_invocations=0, mapped_batches=0, last_error=''),
                native_execution=dict(entries=5))


class GuestAuditTest(unittest.TestCase):
    def test_live_verifier_reports_the_revision_of_the_published_binary(self):
        receipt = dict(exit=0, executable_sha256='published-executable',
                       request=dict(head='queued-revision'), verified_inputs=dict(head='built-revision'))
        self.assertEqual(verified_browser_revision(receipt, 'published-executable'), 'built-revision')
        with self.assertRaises(RuntimeError):
            verified_browser_revision(receipt, 'different-executable')
        with self.assertRaises(RuntimeError):
            verified_browser_revision(dict(receipt, exit=1), 'published-executable')

    def test_desktop_message_roles_take_precedence(self):
        self.assertEqual(visible_turn(audit(user=[element(PROMPT)], assistant=[element('hello')])),
                         'message roles')
        self.assertIsNone(visible_turn(audit(user=[element(PROMPT)],
                                             assistant=[element('different')],
                                             paragraphs=[element(PROMPT), element('hello')])))

    def test_mobile_requires_separate_visible_paragraphs_in_order(self):
        self.assertEqual(visible_turn(audit(paragraphs=[element(PROMPT), element('hello')])),
                         'conversation paragraphs')
        for paragraphs in [[element('hello'), element(PROMPT)],
                           [element(PROMPT + 'hello')],
                           [element(PROMPT), element('hello', width=0)],
                           [element(PROMPT), element('hello', y=800)]]:
            with self.subTest(paragraphs=paragraphs):
                self.assertIsNone(visible_turn(audit(paragraphs=paragraphs)))

    def test_reply_must_have_stopped_generating(self):
        turn = dict(paragraphs=[element(PROMPT), element('hello')])
        self.assertIsNone(visible_turn(audit(**turn, stop=[element('Stop')])))
        self.assertIsNotNone(visible_turn(audit(**turn, stop=[element('Stop', width=0)])))

    def test_only_the_visible_focused_editor_is_used(self):
        mobile = element('', id='mobile-composer-prompt')
        snapshot = audit(editor=[element('', id='prompt-textarea', width=0), mobile])
        snapshot['active_element'] = dict(id='mobile-composer-prompt')
        self.assertEqual(focused_editor(snapshot), mobile)
        snapshot['active_element']['id'] = 'prompt-textarea'
        self.assertIsNone(focused_editor(snapshot))

    def test_close_discards_stale_audit_and_uses_a_normal_window_close(self):
        process = Mock()
        process.poll.return_value = None
        process.wait.return_value = 0
        driver = Mock()
        with tempfile.TemporaryDirectory() as folder:
            shutdown = Path(folder) / 'native-cache-final.json'
            shutdown.write_text('stale audit')

            def answer(command, timeout):
                self.assertEqual(command, 'close')
                self.assertGreater(timeout, 0)
                self.assertFalse(shutdown.exists())
                shutdown.write_text('new audit')
                return dict(result=dict(requested=True))

            driver.request.side_effect = answer
            self.assertEqual(close_browser(process, driver, shutdown), (0, None))
            self.assertEqual(shutdown.read_text(), 'new audit')
            process.terminate.assert_not_called()
            process.kill.assert_not_called()

    def test_an_unconfirmed_close_cannot_pass_even_if_the_process_exits_zero(self):
        process = Mock()
        process.poll.return_value = None
        process.wait.return_value = 0
        driver = Mock()
        driver.request.return_value = dict(result=dict(error='no browser window to close'))
        with tempfile.TemporaryDirectory() as folder:
            result = close_browser(process, driver, Path(folder) / 'missing.json')
        self.assertEqual(result, (0, 'no browser window to close'))
        process.terminate.assert_called_once()

    def test_a_close_that_does_not_exit_is_killed_and_reported(self):
        process = Mock()
        process.poll.return_value = None
        process.wait.side_effect = [subprocess.TimeoutExpired('Vox', 12), -9]
        driver = Mock()
        driver.request.return_value = dict(result=dict(requested=True))
        with tempfile.TemporaryDirectory() as folder:
            result = close_browser(process, driver, Path(folder) / 'missing.json')
        self.assertEqual(result, (-9, 'Browser did not exit after the close request'))
        process.kill.assert_called_once()

    def test_shutdown_audit_must_match_the_reply_and_report_cumulative_counters(self):
        capture = cache_receipt()
        shutdown = copy.deepcopy(capture)
        shutdown['native_execution']['entries'] += 1
        verify_shutdown_cache(capture, shutdown, lookup_only=False)
        for name, alternate in [('abi', 'unrelated-abi'), ('cache_hits', 0), ('lookup_only', True)]:
            with self.subTest(name=name):
                unrelated = copy.deepcopy(shutdown)
                unrelated['native'][name] = alternate
                with self.assertRaises(RuntimeError):
                    verify_shutdown_cache(capture, unrelated, lookup_only=False)
        with self.assertRaises(RuntimeError):
            verify_shutdown_cache(capture, None, lookup_only=False)

    def test_lookup_only_replay_allows_misses_and_rejects_compilation_at_shutdown(self):
        capture = cache_receipt(lookup_only=True)
        shutdown = copy.deepcopy(capture)
        shutdown['native']['cache_misses'] += 1
        verify_shutdown_cache(capture, shutdown, lookup_only=True)
        shutdown['native']['compiled_executables'] = 1
        with self.assertRaises(RuntimeError):
            verify_shutdown_cache(capture, shutdown, lookup_only=True)

    def test_wait_for_the_private_cache_helper_across_reexec(self):
        executable = Path('/path with spaces/Vox')
        profile = Path('/private test profile')
        directory = profile / 'libjs-native-code' / 'compiled-js'
        command = f'{executable} --vox-complete-code-cache-v1 {directory}'
        birth = 'Tue Dec 8 20:00:00 2026'
        unrelated = f'15 206 R {birth} {command}\n'
        snapshots = [
            unrelated + f'12 204 R {birth} {command} --inherited-lock\n',
            unrelated + f'12 204 R {birth} (Vox)\n',
            unrelated + f'12 204 R Tue Dec 8 20:00:01 2026 (different-process)\n',
            unrelated,
        ]
        with patch('test_chatgpt_libjs_guest.os.getpgrp', return_value=204), \
                patch('test_chatgpt_libjs_guest.subprocess.check_output', side_effect=snapshots) as ps, \
                patch('test_chatgpt_libjs_guest.time.sleep'):
            self.assertEqual(wait_for_code_cache_helpers(executable, profile), 1)
        self.assertEqual(ps.call_count, 4)

    def test_cache_helper_timeout_is_reported(self):
        executable = Path('/Vox')
        profile = Path('/profile')
        line = '12 204 R Tue Dec 8 20:00:00 2026 /Vox --vox-complete-code-cache-v1 /profile/libjs-native-code/compiled-js\n'
        with patch('test_chatgpt_libjs_guest.os.getpgrp', return_value=204), \
                patch('test_chatgpt_libjs_guest.subprocess.check_output', return_value=line), \
                patch('test_chatgpt_libjs_guest.time.sleep'), \
                patch('test_chatgpt_libjs_guest.time.monotonic', side_effect=[0, 0.01, 0.1]):
            with self.assertRaisesRegex(RuntimeError, 'bytecode helper did not finish'):
                wait_for_code_cache_helpers(executable, profile, timeout=0.05)


if __name__ == '__main__':
    unittest.main()
