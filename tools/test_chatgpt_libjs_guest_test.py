import copy
import json
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import Mock, patch

from test_chatgpt_libjs_guest import (
    ENTRY_TRANSPORT_ERROR, FOLLOW_UP_PROMPT, FOLLOW_UP_TURNS, PROMPT, RELOAD_TURNS, SignInRequired, close_browser,
    composer_window_point, conversation_fetch_lifecycle, conversation_post_lifecycle, conversation_transfer_trace,
    focused_editor, follow_up_layout, guest_runtime_gate, main, observe, record_libjs_shutdown, record_reply,
    reloaded_conversation, reveal_follow_up, verified_browser_revision,
    verify_shutdown_cache, visible_sign_in_alert, visible_turn, wait_for_code_cache_helpers,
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
    def test_promise_rejection_receipt_keeps_kind_and_source_coordinates(self):
        path = '/unauth-mweb/sentinel/chat-requirements/prepare'
        site = dict(script='setup.js', line=9, column=12)
        rows = [dict(event='enabled'), dict(id=3, event='target', url='https://chatgpt.com' + path, at_us=1),
                dict(id=3, event='body_called', promise_id=10, body_method='json', at_us=2),
                dict(event='promise_link', promise_id=11, parent_promise_id=10, link_kind='async_result', at_us=3),
                dict(event='promise_rejection', promise_id=11, at_us=4, reason_kind='TypeError', message='private',
                     error_site=dict(site, function='private'), rejection_site=None)]
        with tempfile.TemporaryDirectory() as folder:
            log = Path(folder) / 'fetch.jsonl'
            log.write_text(''.join(json.dumps(row) + '\n' for row in rows))
            event = conversation_fetch_lifecycle(log)['events'][-1]
        self.assertEqual(event, dict(id=3, path=path, event='promise_rejection', at_us=4, body_method='json',
                                     promise_id=11, reason_kind='TypeError', error_site=site))

    def test_promise_links_keep_follow_on_jobs_on_the_original_fetch_receipt(self):
        path = '/unauth-mweb/sentinel/chat-requirements/finalize'
        rows = [dict(event='enabled'), dict(id=3, event='target', url='https://chatgpt.com' + path, at_us=1),
                dict(id=3, event='body_called', promise_id=10, body_method='json', at_us=2),
                dict(event='promise_link', promise_id=11, parent_promise_id=10, link_kind='async_result', at_us=3),
                dict(event='promise_link', promise_id=12, parent_promise_id=11, link_kind='adoption_target', at_us=4),
                dict(event='promise_settled', promise_id=11, job_id=0, rejected=True, at_us=5),
                dict(event='reaction_threw', promise_id=12, job_id=9, rejected=False, at_us=6),
                dict(event='promise_link', promise_id=15, parent_promise_id=99, link_kind='async_result', at_us=7)]
        with tempfile.TemporaryDirectory() as folder:
            log = Path(folder) / 'fetch.jsonl'
            log.write_text(''.join(json.dumps(row) + '\n' for row in rows))
            events = conversation_fetch_lifecycle(log)['events']
        self.assertEqual(events[-4:], [
            dict(id=3, path=path, body_method='json', **rows[3]),
            dict(id=3, path=path, body_method='json', **rows[4]),
            dict(id=3, path=path, event='promise_settled', body_method='json', promise_id=11, rejected=True, at_us=5),
            dict(id=3, path=path, body_method='json', **rows[6]),
        ])

    def test_reactions_are_joined_to_the_exact_body_promise(self):
        path = '/unauth-mweb/sentinel/chat-requirements/finalize'
        target = dict(event='target', id=4, url='https://chatgpt.com' + path, at_us=1)
        body = dict(event='body_called', id=4, promise_id=11, body_method='json', at_us=2)
        reaction = dict(event='reaction_started', promise_id=11, job_id=3, rejected=False, at_us=7)
        records = [dict(event='enabled'), target, body, dict(body, promise_id=12, body_method='text'),
                   reaction, dict(reaction, promise_id=12, job_id=4, rejected=True),
                   dict(reaction, promise_id=13, job_id=5)]
        with tempfile.TemporaryDirectory() as folder:
            log = Path(folder) / 'fetch.jsonl'
            log.write_text(''.join(json.dumps(record) + '\n' for record in records))
            events = conversation_fetch_lifecycle(log)['events']
        self.assertEqual(events[-2:], [
            dict(reaction, id=4, path=path, body_method='json'),
            dict(reaction, id=4, path=path, body_method='text', promise_id=12, job_id=4, rejected=True),
        ])

    def test_body_events_keep_the_method_and_do_not_include_payloads(self):
        path = '/unauth-mweb/sentinel/chat-requirements/finalize'
        with tempfile.TemporaryDirectory() as folder:
            fetch_log = Path(folder) / 'fetch.jsonl'
            records = [dict(event='enabled'), dict(id=4, event='target', url='https://chatgpt.com' + path, at_us=5),
                       dict(id=4, event='body_called', body_method='json', at_us=8),
                       dict(id=4, event='body_converted', body_method='json', body='private', at_us=11)]
            fetch_log.write_text(''.join(json.dumps(record) + '\n' for record in records))
            self.assertEqual(conversation_fetch_lifecycle(fetch_log)['events'][-2:], [
                dict(id=4, event='body_called', body_method='json', path=path, at_us=8),
                dict(id=4, event='body_converted', body_method='json', path=path, at_us=11),
            ])

    def test_document_fetch_trace_keeps_pre_dispatch_rejections_for_the_target(self):
        path = '/unauth-mweb/conversation/updates'
        target = dict(id=4, event='target', url='https://chatgpt.com' + path + '?private=value', at_us=5)
        records = [dict(event='enabled'), dict(id=4, event='called', at_us=3), target,
                   dict(id=4, event='request_rejected', at_us=7),
                   dict(target, id=5, url='https://example.org' + path),
                   dict(id=5, event='request_rejected', at_us=9),
                   dict(id=6, event='request_rejected', at_us=11)]
        with tempfile.TemporaryDirectory() as folder:
            fetch_log = Path(folder) / 'fetch.jsonl'
            fetch_log.touch()
            self.assertIsNone(conversation_fetch_lifecycle(fetch_log))
            fetch_log.write_text(''.join(json.dumps(record) + '\n' for record in records))
            self.assertEqual(conversation_fetch_lifecycle(fetch_log), dict(unaddressed_rejections=1, events=[
                dict(id=4, event='called', path=path, at_us=3),
                dict(id=4, event='target', path=path, at_us=5),
                dict(id=4, event='request_rejected', path=path, at_us=7),
            ]))

    def test_post_lifecycle_distinguishes_an_idle_trace_from_an_older_browser(self):
        with tempfile.TemporaryDirectory() as folder:
            trace = Path(folder) / 'lifecycle.jsonl'
            trace.touch()
            self.assertIsNone(conversation_post_lifecycle(trace))
            trace.write_text('{"event":"enabled"}\n')
            self.assertEqual(conversation_post_lifecycle(trace), [])
            path = '/unauth-mweb/conversation/updates'
            queued = dict(id=5, event='queued', url='https://chatgpt.com' + path + '?private=value',
                          at_us=10, status=0, curl_result=-1)
            with trace.open('a') as records:
                for record in (queued, dict(queued, id=6, url='https://example.org' + path),
                               dict(queued, event='started', at_us=20),
                               dict(queued, event='cancelled', at_us=30, status=200)):
                    records.write(json.dumps(record) + '\n')
            self.assertEqual(conversation_post_lifecycle(trace), [
                dict(id=5, path=path, event='queued', at_us=10),
                dict(id=5, path=path, event='started', at_us=20),
                dict(id=5, path=path, event='cancelled', at_us=30, status=200),
            ])

    def test_transfer_trace_keeps_only_completed_guest_posts_and_no_query(self):
        prepare = '/unauth-mweb/conversation/prepare'
        updates = '/unauth-mweb/conversation/updates'
        first = dict(method='POST', url='https://chatgpt.com' + prepare, status=200, result=0,
                     started_us=10, finished_us=80)
        second = dict(first, url='https://chatgpt.com' + updates + '?private=value', status=0, result=28,
                      started_us=20, finished_us=70)
        rows = [second, dict(first, method='GET'), dict(first, url='https://example.com' + prepare),
                dict(first, url='https://chatgpt.com/other'), first]
        with tempfile.TemporaryDirectory() as folder:
            transfers = Path(folder) / 'transfers.jsonl'
            capture = Path(folder) / 'capture.json'
            transfers.write_text(''.join(json.dumps(row) + '\n' for row in rows))
            capture.write_text(json.dumps(dict(javascript_diagnostics=[ENTRY_TRANSPORT_ERROR])))
            trace = conversation_transfer_trace(transfers, capture)
            capture.unlink()
            self.assertIsNone(conversation_transfer_trace(transfers, capture)['entry_transport_error'])
        self.assertEqual(trace, dict(entry_transport_error=True, completed_posts=[
            dict(path=prepare, status=200, curl_result=0, started_us=10, finished_us=80),
            dict(path=updates, status=0, curl_result=28, started_us=20, finished_us=70),
        ]))

    @unittest.skipUnless(sys.platform == 'darwin' and shutil.which('clang') and shutil.which('nm'),
                         'requires the macOS native toolchain')
    def test_fault_recorder_reports_only_linked_executable_locations(self):
        code = """
#include "js_engine_fault_location_darwin.h"

int main(int argc, char **argv)
{
    (void)argv;
    if (!js_engine_install_fault_location()) return 3;
    if (argc == 1) return raise(SIGBUS);
    ucontext_t context = {0};
    _STRUCT_MCONTEXT64 machine = {0};
    context.uc_mcontext = &machine;
#if defined(__arm64__)
    machine.__ss.__pc = (uintptr_t)&main;
#elif defined(__x86_64__)
    machine.__ss.__rip = (uintptr_t)&main;
#endif
    js_engine_record_fault_location(SIGSEGV, NULL, &context);
    return 4;
}
"""
        with tempfile.TemporaryDirectory() as folder:
            binary = Path(folder) / 'fault-recorder'
            subprocess.run(['clang', '-O2', '-Wall', '-Wextra', '-Werror', '-x', 'c',
                            '-I', str(Path(__file__).resolve().parent), '-', '-o', str(binary)],
                           input=code, text=True, check=True)
            symbols = subprocess.check_output(['nm', str(binary)], text=True).splitlines()
            main_address = next(line.split()[0] for line in symbols if line.endswith(' T _main'))
            linked = subprocess.run([binary, 'linked'], capture_output=True, text=True)
            outside = subprocess.run([binary], capture_output=True, text=True)
        self.assertEqual(linked.returncode, 128 + signal.SIGSEGV)
        self.assertEqual(linked.stderr.splitlines(), [
            'VOX_NATIVE_FAULT signal=11',
            f'VOX_NATIVE_FAULT linked_pc={main_address}',
        ])
        self.assertEqual(outside.returncode, 128 + signal.SIGBUS)
        self.assertEqual(outside.stderr.splitlines(), [
            'VOX_NATIVE_FAULT signal=10',
            'VOX_NATIVE_FAULT outside main executable',
        ])

    def test_live_verifier_reports_the_revision_of_the_published_binary(self):
        receipt = dict(exit=0, executable_sha256='published-executable',
                       request=dict(head='queued-revision'), verified_inputs=dict(head='built-revision'))
        self.assertEqual(verified_browser_revision(receipt, 'published-executable'), 'built-revision')
        with self.assertRaises(RuntimeError):
            verified_browser_revision(receipt, 'different-executable')
        with self.assertRaises(RuntimeError):
            verified_browser_revision(dict(receipt, exit=1), 'published-executable')

    def test_javascriptcore_control_requires_the_active_native_context(self):
        runtime = dict(engine='javascriptcore', native_context_initialized=True,
                       libjs_execution_generation=19)
        page = dict(configured_javascript_engine='javascriptcore', javascript_runtime=runtime)
        self.assertEqual(guest_runtime_gate(page, 'javascriptcore'), runtime)
        for replacement in (dict(engine='libjs'), dict(native_context_initialized=False)):
            with self.subTest(replacement=replacement), self.assertRaisesRegex(RuntimeError, 'JavaScriptCore'):
                guest_runtime_gate(dict(page, javascript_runtime=dict(runtime, **replacement)), 'javascriptcore')
        with self.assertRaisesRegex(RuntimeError, 'JavaScriptCore'):
            guest_runtime_gate(dict(page, configured_javascript_engine='libjs'), 'javascriptcore')
        with self.assertRaisesRegex(RuntimeError, 'LibJS'):
            guest_runtime_gate(page, 'libjs')

    def test_javascriptcore_reply_uses_the_same_audit_without_libjs_cache_data(self):
        page = dict(configured_javascript_engine='javascriptcore', url='https://chatgpt.com/',
                    javascript_runtime=dict(engine='javascriptcore', native_context_initialized=True,
                                            libjs_execution_generation=19), native_reported_error_count=0)
        result = {}
        self.assertIsNone(record_reply(result, page, 'hello', 'message roles', 'javascriptcore'))
        self.assertEqual(result['reply'], 'hello')
        self.assertEqual(result['native_script_errors'], 0)
        self.assertNotIn('cache_hits', result)
        with self.assertRaisesRegex(RuntimeError, 'JavaScriptCore reported uncaught script errors'):
            record_reply(result, dict(page, native_reported_error_count=1), 'hello', 'message roles',
                         'javascriptcore')
        self.assertEqual(result['reply'], 'hello')
        self.assertEqual(result['native_script_errors'], 1)

    def test_guest_cli_defaults_to_libjs_and_rejects_lookup_only_in_javascriptcore(self):
        with patch.object(sys, 'argv', ['verifier', '--output', 'receipt']), \
                patch('test_chatgpt_libjs_guest.check', return_value=0) as check:
            self.assertEqual(main(), 0)
            self.assertEqual(check.call_args.kwargs['engine'], 'libjs')
        with patch.object(sys, 'argv', ['verifier', '--output', 'receipt', '--engine=javascriptcore',
                                       '--lookup-only-from', 'cache']), \
                patch('sys.stderr') as stderr, self.assertRaises(SystemExit):
            main()
        self.assertIn('--lookup-only-from requires --engine=libjs',
                      ''.join(call.args[0] for call in stderr.write.call_args_list))

    def test_sign_in_alert_requires_the_visible_blocking_heading_on_chatgpt(self):
        origin = 'https://chatgpt.com/'
        heading = element(' Sign in\n to continue ')
        self.assertTrue(visible_sign_in_alert(dict(audit(sign_in_alert=[heading]), url=origin)))
        for page in (dict(audit(sign_in_alert=[heading]), url='https://example.com/'),
                     dict(audit(sign_in_alert=[element('Sign in')]), url=origin),
                     dict(audit(sign_in_alert=[element('Sign in to continue', y=800)]), url=origin),
                     dict(audit(paragraphs=[heading]), url=origin)):
            with self.subTest(page=page):
                self.assertFalse(visible_sign_in_alert(page))

    def test_observer_reports_sign_in_without_waiting_and_preserves_a_complete_reply(self):
        page = dict(audit(sign_in_alert=[element('Sign in to continue')]), url='https://chatgpt.com/')
        with tempfile.TemporaryDirectory() as folder, patch('libjs_browser_diagnostic.time.sleep') as sleep:
            path = Path(folder) / 'audit.json'
            path.write_text(json.dumps(page))
            process = Mock()
            with self.assertRaisesRegex(SignInRequired, 'waiting for a visible hello reply'):
                observe(path, process, 75, visible_turn, 'a visible hello reply')
            sleep.assert_not_called()
            process.poll.assert_not_called()

            page = dict(audit(sign_in_alert=[element('Sign in to continue')], user=[element(PROMPT)],
                              assistant=[element('hello')]), url='https://chatgpt.com/')
            path.write_text(json.dumps(page))
            self.assertEqual(observe(path, process, 75, visible_turn, 'a visible hello reply'), page)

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

    def test_follow_up_requires_ordered_visible_turns_in_the_original_conversation(self):
        path = '/uc/first-thread'
        replies = [element(PROMPT), element('hello'), element(FOLLOW_UP_PROMPT), element('goodbye')]
        current = dict(audit(paragraphs=replies), url=f'https://chatgpt.com{path}?view=guest')
        self.assertEqual(follow_up_layout(current, path), 'conversation paragraphs')
        for alternate in ('https://chatgpt.com/uc/different-thread', 'https://chatgpt.com/',
                          f'https://bogus.example{path}'):
            self.assertIsNone(follow_up_layout(dict(current, url=alternate), path))
        for paragraphs in [replies[1:], replies[:2] + replies[2:][::-1],
                           [element(PROMPT, y=800)] + replies[1:], replies + [element('goodbye')]]:
            with self.subTest(paragraphs=paragraphs):
                changed = dict(audit(paragraphs=paragraphs), url=current['url'])
                self.assertIsNone(follow_up_layout(changed, path))
        generating = dict(audit(paragraphs=replies, stop=[element('Stop')]), url=current['url'])
        self.assertIsNone(follow_up_layout(generating, path))

    def test_follow_up_requires_roles_when_the_conversation_exposes_them(self):
        path = '/c/thread'
        expected = (('user', PROMPT), ('assistant', 'hello'),
                    ('user', FOLLOW_UP_PROMPT), ('assistant', 'goodbye'))
        roles = [element(text, **{'data-message-author-role': role}) for role, text in expected]
        desktop = dict(audit(message_roles=roles), url=f'https://chatgpt.com{path}')
        self.assertEqual(follow_up_layout(desktop, path), 'message roles')
        roles[-1] = element('goodbye', **{'data-message-author-role': 'user'})
        wrong_role = dict(audit(message_roles=roles, paragraphs=[element(text) for _, text in expected]),
                          url=desktop['url'])
        self.assertIsNone(follow_up_layout(wrong_role, path))

    def test_reload_requires_a_new_active_document_with_the_earlier_replies_and_composer(self):
        path = '/uc/thread'
        current = dict(audit(paragraphs=[element(text) for text in FOLLOW_UP_TURNS],
                             editor=[element('', id='mobile-composer-prompt')]),
                       url=f'https://chatgpt.com{path}', ready='complete',
                       fully_active=True, navigation_start_ms=110.5)
        self.assertEqual(reloaded_conversation(current, path, 90), 'conversation restored')
        for changes in (dict(navigation_start_ms=90), dict(navigation_start_ms=None),
                        dict(fully_active=False), dict(ready='interactive'),
                        dict(environment_creation_url='https://chatgpt.com/uc/other'),
                        audit(paragraphs=[element(text) for text in FOLLOW_UP_TURNS]),
                        audit(editor=[element('')])):
            with self.subTest(changes=changes):
                self.assertIsNone(reloaded_conversation(dict(current, **changes), path, 90))

    def test_fresh_guest_composer_requires_proof_the_conversation_document_loaded(self):
        path = '/uc/thread'
        current = dict(audit(editor=[element('', id='mobile-composer-prompt')]),
                       url='https://chatgpt.com/', ready='complete', fully_active=True,
                       navigation_start_ms=110.5)
        for module, expected in [('https://chatgpt.com/uc/thread#vox-libjs-inline-12', 'fresh guest composer'),
                                 ('https://chatgpt.com/#vox-libjs-inline-12', None),
                                 ('https://chatgpt.com/uc/other#vox-libjs-inline-12', None),
                                 ('https://chatgpt.com/uc/thread#fake', None)]:
            with self.subTest(module=module):
                snapshot = dict(current, javascript_runtime=dict(modules=[dict(url=module)]))
                self.assertEqual(reloaded_conversation(snapshot, path, 90), expected)

    def test_fresh_guest_composer_uses_native_environment_identity_in_both_engines(self):
        path = '/uc/thread'
        creation_url = f'https://chatgpt.com{path}'
        current = dict(audit(editor=[element('', id='mobile-composer-prompt')]), url='https://chatgpt.com/',
                       ready='complete', fully_active=True, navigation_start_ms=110.5,
                       environment_creation_url=creation_url)
        for engine in ('javascriptcore', 'libjs'):
            with self.subTest(engine=engine):
                snapshot = dict(current, javascript_runtime=dict(engine=engine, modules=[]))
                self.assertEqual(reloaded_conversation(snapshot, path, 90), 'fresh guest composer')
        old_module = dict(url=creation_url + '#vox-libjs-inline-12')
        for address in ('https://chatgpt.com/', 'https://chatgpt.com/uc/other', 'https://unrelated.test/uc/thread'):
            with self.subTest(address=address):
                snapshot = dict(current, environment_creation_url=address,
                                javascript_runtime=dict(modules=[old_module]))
                self.assertIsNone(reloaded_conversation(snapshot, path, 90))

    def test_reply_after_reload_requires_all_three_ordered_turns(self):
        path = '/uc/thread'
        turns = [element(text) for text in RELOAD_TURNS]
        current = dict(audit(paragraphs=turns), url=f'https://chatgpt.com{path}')
        self.assertEqual(follow_up_layout(current, path, expected=RELOAD_TURNS), 'conversation paragraphs')
        for paragraphs in (turns[2:], turns[:-2] + turns[-2:][::-1]):
            self.assertIsNone(follow_up_layout(dict(current, **audit(paragraphs=paragraphs)), path,
                                               expected=RELOAD_TURNS))

    def test_native_scroll_reveals_retained_turns_that_are_above_the_viewport(self):
        path = '/uc/thread'
        after_reply = dict(audit(paragraphs=[element(PROMPT, y=-151), element('hello', y=-29),
                                           element(FOLLOW_UP_PROMPT, y=111), element('goodbye', y=233)]),
                           url=f'https://chatgpt.com{path}', page_zoom=1, viewport_top=88)
        self.assertIsNone(follow_up_layout(after_reply, path))
        self.assertEqual(follow_up_layout(after_reply, path, visible=False), 'conversation paragraphs')
        visible = dict(after_reply, **audit(paragraphs=[element(PROMPT, y=87), element('hello', y=209),
                                                      element(FOLLOW_UP_PROMPT, y=349), element('goodbye', y=471)]))
        driver = Mock()
        driver.request.return_value = dict(result=dict(scrolled=True))
        with patch('test_chatgpt_libjs_guest.observe', return_value=visible) as observer:
            self.assertIs(reveal_follow_up(driver, Path('/audit.json'), Mock(), after_reply, path), visible)
            self.assertEqual(observer.call_args.args[3](visible), 'conversation paragraphs')
            self.assertIsNone(observer.call_args.args[3](after_reply))
        driver.request.assert_called_once_with('scroll-up', '35.0 331.0 192')

    def test_click_uses_the_visible_composer_region_and_window_coordinates(self):
        editor = element('', id='mobile-composer-prompt')
        editor['rect'] = dict(x=-10, y=370, width=30, height=40)
        snapshot = dict(audit(editor=[editor]), viewport_top=88, page_zoom=2)
        self.assertEqual(composer_window_point(snapshot), (20, 842))
        for alternate in (0, float('inf'), None):
            with self.assertRaises(RuntimeError):
                composer_window_point(dict(snapshot, page_zoom=alternate))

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
        shutdown['native']['compiler_invocations'] = 3
        self.assertEqual(verify_shutdown_cache(capture, shutdown, lookup_only=False),
                         dict(abi='test-abi', lookup_only=False, native_entries=6, cache_hits=2,
                              cache_misses=1, compiled_bodies=1, compiler_invocations=3))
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
        summary = verify_shutdown_cache(capture, shutdown, lookup_only=True)
        self.assertEqual(summary['compiler_invocations'], 0)
        self.assertEqual(summary['cache_misses'], 2)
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
        with patch('libjs_browser_diagnostic.os.getpgrp', return_value=204), \
                patch('libjs_browser_diagnostic.subprocess.check_output', side_effect=snapshots) as ps, \
                patch('libjs_browser_diagnostic.time.sleep'):
            self.assertEqual(wait_for_code_cache_helpers(executable, directory), 1)
        self.assertEqual(ps.call_count, 4)

    def test_sign_in_failure_still_drains_the_private_cache_helper(self):
        result = dict(error='ChatGPT requested sign-in', failure_reason='sign_in_required', browser_exit=0)
        executable = Path('/Vox')
        profile = Path('/private profile')
        with patch('test_chatgpt_libjs_guest.wait_for_code_cache_helpers', return_value=1) as drain:
            record_libjs_shutdown(result, None, Path('/missing-audit'), executable, profile, False)
        drain.assert_called_once_with(executable, profile / 'libjs-native-code' / 'compiled-js')
        self.assertEqual(result, dict(error='ChatGPT requested sign-in', failure_reason='sign_in_required',
                                      browser_exit=0, code_cache_helpers_drained=1))

    def test_shutdown_reports_receipt_and_helper_errors_independently(self):
        result = dict(browser_exit=0)
        with tempfile.TemporaryDirectory() as folder:
            missing_audit = Path(folder) / 'missing-audit'
            with patch('test_chatgpt_libjs_guest.wait_for_code_cache_helpers',
                       side_effect=RuntimeError('bytecode helper still running')) as drain:
                record_libjs_shutdown(result, cache_receipt(), missing_audit, Path('/Vox'), Path('/profile'), False)
        drain.assert_called_once_with(Path('/Vox'), Path('/profile/libjs-native-code/compiled-js'))
        self.assertIn('missing-audit', result['shutdown_error'])
        self.assertEqual(result['code_cache_helper_error'], 'bytecode helper still running')

    def test_cache_helper_timeout_is_reported(self):
        executable = Path('/Vox')
        directory = Path('/profile/libjs-native-code/compiled-js')
        line = '12 204 R Tue Dec 8 20:00:00 2026 /Vox --vox-complete-code-cache-v1 /profile/libjs-native-code/compiled-js\n'
        with patch('libjs_browser_diagnostic.os.getpgrp', return_value=204), \
                patch('libjs_browser_diagnostic.subprocess.check_output', return_value=line), \
                patch('libjs_browser_diagnostic.time.sleep'), \
                patch('libjs_browser_diagnostic.time.monotonic', side_effect=[0, 0.01, 0.1]):
            with self.assertRaisesRegex(RuntimeError, 'bytecode helper did not finish'):
                wait_for_code_cache_helpers(executable, directory, timeout=0.05)


if __name__ == '__main__':
    unittest.main()
