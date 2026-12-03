import base64
import hashlib
import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from unittest import mock

import capture_chatgpt_archive as capture
import chatgpt_browser_instructions as comparison


class ChatGPTInstructionsTests(unittest.TestCase):
    def test_libjs_compiler_ownership_requires_a_live_parent_and_private_job(self):
        profile = Path('/fixture/session/profile')
        clang = Path('/fixture/tools/clang')
        root = dict(pid=101, parent=1, executable='/fixture/Vox', accepted=True)
        job = profile.resolve() / 'libjs-native-code' / ('a' * 64) / ('.compile-' + 'b' * 32)
        command = f'{clang} -O2 -std=c11 -fno-strict-aliasing -dynamiclib {job}/code.c -o {job}/code.dylib'
        driver = dict(pid=102, parent=101, executable=str(clang), command=command)
        frontend = dict(pid=103, parent=102, executable=str(clang), command=f'{clang} -cc1 -x c {job}/code.c')
        verify = comparison.libjs_compiler_helpers(profile, clang)
        self.assertEqual(verify([root, driver, frontend], 101), {102, 103})
        bulk_driver = dict(driver, command=command.replace(' -O2 ', ' -O1 -fno-inline-functions '))
        self.assertEqual(verify([root, bulk_driver, frontend], 101), {102, 103})
        fast_driver = dict(driver, command=command.replace(' -O2 ', ' -O0 '))
        self.assertEqual(verify([root, fast_driver, frontend], 101), {102, 103})
        fast_isel = dict(driver, command=command.replace(' -O2 ', ' -O0 -mllvm -global-isel=0 -mllvm -fast-isel=1 '))
        self.assertEqual(verify([root, fast_isel, frontend], 101), {102, 103})
        integrated = dict(fast_isel, command=fast_isel['command'].replace(' -O0 ', ' -fintegrated-cc1 -O0 '))
        self.assertEqual(verify([root, integrated], 101), {102})
        integrated_optimized = dict(driver, command=command.replace(' -O2 ', ' -fintegrated-cc1 -O2 '))
        self.assertEqual(verify([root, integrated_optimized], 101), set())
        incomplete_isel = dict(fast_isel, command=fast_isel['command'].replace(' -mllvm -fast-isel=1', ''))
        self.assertEqual(verify([root, incomplete_isel, frontend], 101), set())
        self.assertEqual(verify([root, dict(driver, command=command.replace(' -O2 ', ' -O0 -g ')), frontend], 101), set())
        self.assertEqual(verify([root, dict(driver, command=command.replace(' -O2 ', ' -O1 ')), frontend], 101), set())
        self.assertEqual(verify([root, frontend], 101), set())
        self.assertEqual(verify([root, dict(driver, parent=1), frontend], 101), set())
        self.assertEqual(verify([root, dict(driver, command=command.replace('/session/', '/unowned/'))], 101), set())
        self.assertEqual(verify([root, driver, dict(frontend, command=frontend['command'] + '.tmp')], 101), {102})

        preamble = job.parent / ('preamble-' + 'c' * 64)
        fast_flags = fast_isel['command'].split(' -dynamiclib ')[0]
        header = preamble.with_suffix('.h')
        build_header = dict(driver, command=f'{fast_flags} -x c-header {header} -o {job}/preamble.pch')
        header_frontend = dict(frontend, command=f'{clang} -cc1 -emit-pch {header}')
        self.assertEqual(verify([root, build_header, header_frontend], 101), {102, 103})
        foreign_header = dict(build_header, command=build_header['command'].replace(str(header), str(header).replace('a' * 64, 'd' * 64)))
        self.assertEqual(verify([root, foreign_header, header_frontend], 101), set())
        pch = preamble.with_suffix('.pch')
        compile_body = dict(driver, command=f'{fast_flags} -dynamiclib -include-pch {pch} {job}/body.c -o {job}/code.dylib')
        body_frontend = dict(frontend, command=f'{clang} -cc1 -include-pch {pch} {job}/body.c')
        self.assertEqual(verify([root, compile_body, body_frontend], 101), {102, 103})
        for process in [build_header, compile_body]:
            integrated = dict(process, command=process['command'].replace(' -O0 ', ' -fintegrated-cc1 -O0 '))
            self.assertEqual(verify([root, integrated], 101), {102})
        other_output = str(job).replace('b' * 32, 'd' * 32)
        foreign_body = dict(compile_body, command=compile_body['command'].replace(f'{job}/code.dylib', f'{other_output}/code.dylib'))
        self.assertEqual(verify([root, foreign_body, body_frontend], 101), set())
        runner = Path('/fixture/Vox.app/Contents/Resources') / ('libjs-bulk-runner-' + 'e' * 64 + '.o')
        verify_runner = comparison.libjs_compiler_helpers(profile, clang, (runner,))
        linked_body = dict(compile_body, command=compile_body['command'].replace(' -o ', f' {runner} -o '))
        self.assertEqual(verify_runner([root, linked_body, body_frontend], 101), {102, 103})
        self.assertEqual(verify([root, linked_body, body_frontend], 101), set())
        foreign_runner = dict(linked_body, command=linked_body['command'].replace(str(runner), str(job / runner.name)))
        self.assertEqual(verify_runner([root, foreign_runner, body_frontend], 101), set())
        assembly = job / 'code.s'
        assembly_driver = dict(driver, command=f'{clang} -dynamiclib -x assembler {assembly} -x none {runner} -o {job}/code.dylib')
        assembler = dict(frontend, command=f'{clang} -cc1as -triple arm64 {assembly}')
        self.assertEqual(verify_runner([root, assembly_driver, assembler], 101), {102, 103})
        integrated_assembly = dict(assembly_driver, command=assembly_driver['command'].replace(' -dynamiclib', ' -fintegrated-cc1 -dynamiclib'))
        self.assertEqual(verify_runner([root, integrated_assembly], 101), {102})
        self.assertEqual(verify([root, assembly_driver, assembler], 101), set())
        unrelated = dict(assembler, command=assembler['command'].replace(str(assembly), str(job / 'other.s')))
        self.assertEqual(verify_runner([root, assembly_driver, unrelated], 101), {102})
        obj = job / 'code.o'
        linker_driver = dict(driver, command=f'{clang} -dynamiclib {obj} {runner} -o {job}/code.dylib')
        self.assertEqual(verify_runner([root, linker_driver], 101), {102})
        self.assertEqual(verify([root, linker_driver], 101), set())
        for process in (linked_body, assembly_driver, linker_driver):
            hidden = dict(process, command=process['command'].replace(
                ' -o ', ' -Wl,-unexported_symbol,_vox_arm64_bulk_dispatch -o '))
            self.assertEqual(verify_runner([root, hidden], 101), {102})
            self.assertEqual(verify([root, hidden], 101), set())
            unrelated_export = dict(hidden, command=hidden['command'].replace(
                '_vox_arm64_bulk_dispatch', '_unrelated'))
            self.assertEqual(verify_runner([root, unrelated_export], 101), set())
        bad_object = dict(linker_driver, command=linker_driver['command'].replace(str(obj), str(job / 'other.o')))
        self.assertEqual(verify_runner([root, bad_object], 101), set())

    def input_fixture(self, root):
        archive = root / 'archive'
        (archive / 'bodies').mkdir(parents=True)
        body = b'<title>ChatGPT</title>'
        sha = hashlib.sha256(body).hexdigest()
        (archive / 'bodies' / sha).write_bytes(body)
        manifest = dict(version=1, url=capture.URL, sealed_unix=1,
                        responses={capture.URL: dict(status=200, sha256=sha, bytes=len(body), headers=[])})
        (archive / 'manifest.json').write_text(json.dumps(manifest))
        reference, diff = root / 'reference.png', root / 'pixel_diff'
        reference.write_bytes(b'retained reference')
        diff.write_text('test fixture, never executed')
        diff.chmod(0o755)
        return SimpleNamespace(archive=archive, expected=reference, diff_tool=diff,
                               expected_vox=None, reference_audit=None, output=root / 'run'), manifest, sha

    def test_missing_inputs_fail_before_output_or_browser_setup(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            args = SimpleNamespace(archive=root / 'missing', expected=root / 'reference.png',
                diff_tool=root / 'diff', output=root / 'run')
            with mock.patch.object(comparison.measurement, 'reference_browser_apps') as apps, \
                    mock.patch.object(comparison, 'Replay') as replay:
                with self.assertRaises(comparison.MissingBenchmarkInput) as error:
                    comparison.run(args)
                for label in ['sealed page manifest', 'Brave pixel reference', 'pixel comparison executable']:
                    self.assertIn(label, str(error.exception))
                apps.assert_not_called()
                replay.assert_not_called()
                self.assertFalse(args.output.exists())

    def test_preflight_checks_the_audits_own_png_and_optional_vox_reference(self):
        with tempfile.TemporaryDirectory() as temporary:
            args, _, _ = self.input_fixture(Path(temporary))
            args.reference_audit = Path(temporary) / 'audit' / 'audit.json'
            args.reference_audit.parent.mkdir()
            args.reference_audit.write_text('{}')
            args.expected_vox = Path(temporary) / 'vox.png'
            with self.assertRaises(comparison.MissingBenchmarkInput) as error:
                comparison.preflight_inputs(args)
            self.assertIn('Vox pixel reference', str(error.exception))
            self.assertIn('audit pixel reference', str(error.exception))

    def test_preflight_rejects_deleted_or_changed_response_bodies(self):
        for changed in [False, True]:
            with tempfile.TemporaryDirectory() as temporary:
                args, _, sha = self.input_fixture(Path(temporary))
                body = args.archive / 'bodies' / sha
                if changed:
                    body.write_bytes(b'changed')
                else:
                    body.unlink()
                with self.assertRaisesRegex(comparison.MissingBenchmarkInput, 'cannot be verified'):
                    comparison.run(args)
                self.assertFalse(args.output.exists())

    def test_preflight_requires_an_executable_diff_tool(self):
        with tempfile.TemporaryDirectory() as temporary:
            args, _, _ = self.input_fixture(Path(temporary))
            args.diff_tool.chmod(0o644)
            with self.assertRaisesRegex(comparison.MissingBenchmarkInput, 'not executable'):
                comparison.preflight_inputs(args)

    def test_successful_preflight_preserves_the_sealed_inputs(self):
        with tempfile.TemporaryDirectory() as temporary:
            args, manifest, _ = self.input_fixture(Path(temporary))
            before = {p: p.read_bytes() for p in Path(temporary).rglob('*') if p.is_file()}
            self.assertEqual(comparison.preflight_inputs(args), manifest)
            self.assertEqual({p: p.read_bytes() for p in before}, before)
            self.assertFalse(args.output.exists())

    def test_policy_diagnostic_requires_execution_marker_independently_of_bootstrap(self):
        audit = self.audit()
        audit['selections'].append(dict(name='bootstrap', count=1, elements=[]))
        with self.assertRaisesRegex(RuntimeError, 'suppression did not execute'):
            comparison.content_gate(audit, 'ChatGPT', require_bootstrap=True,
                                    require_performance_policy=True)
        audit['selections'].append(dict(name='performance_policy', count=1, elements=[]))
        comparison.content_gate(audit, 'ChatGPT', require_bootstrap=True,
                                require_performance_policy=True)

    def test_replay_disables_presence_based_snapshot_cache_and_matches_focus(self):
        for unfocused, active in [(True, '0'), (False, '1')]:
            settings = comparison.vox_replay_environment('socks5h://replay:1', '/private/ca', unfocused)
            self.assertFalse(settings['LADYBIRD_ENABLE_SNAPSHOT_CACHE'])
            self.assertEqual(settings['VOX_CAPTURE_DOCUMENT_ACTIVE'], active)
            self.assertEqual(settings['VOX_PROXY'], 'socks5h://replay:1')
            self.assertEqual(settings['SSL_CERT_FILE'], '/private/ca')
            self.assertEqual(settings['VOX_CAPTURE_READY_SELECTOR'],
                             'html[data-octane-home-behavior-ready="1"]')

    def test_libjs_gate_requires_actual_page_execution_without_java_script_core(self):
        runtime = dict(engine='libjs', native_context_initialized=False, libjs_execution_generation=1)
        audit = dict(configured_javascript_engine='libjs', javascript_runtime=runtime)
        self.assertEqual(comparison.vox_libjs_gate(audit)['libjs_execution_generation'], 1)
        for field, value in [('engine', 'javascriptcore'), ('native_context_initialized', True),
                             ('libjs_execution_generation', 0)]:
            with self.assertRaisesRegex(RuntimeError, 'did not execute the page with LibJS'):
                comparison.vox_libjs_gate(dict(audit, javascript_runtime=dict(runtime, **{field: value})))
        with self.assertRaisesRegex(RuntimeError, 'did not execute the page with LibJS'):
            comparison.vox_libjs_gate(dict(audit, configured_javascript_engine='javascriptcore'))

    def pairs(self, count=7, vox=95, brave=100):
        def row(value):
            return dict(exit=0, pixels_exact=True, content_exact=True,
                        launch_instruction_interval=dict(lower=value, upper=value))
        return [dict(vox=row(vox), brave=row(brave)) for _ in range(count)]

    def test_five_percent_gate_includes_boundary_exactly(self):
        self.assertTrue(comparison.summarize(self.pairs())['passed'])
        self.assertFalse(comparison.summarize(self.pairs(vox=96))['passed'])

    def test_gate_uses_worst_vox_and_best_brave_including_outliers(self):
        pairs = self.pairs(vox=90)
        pairs[0]['brave']['launch_instruction_interval']['lower'] = 94
        self.assertFalse(comparison.summarize(pairs)['passed'])
        pairs = self.pairs(vox=90)
        pairs[-1]['vox']['launch_instruction_interval']['upper'] = 96
        self.assertFalse(comparison.summarize(pairs)['passed'])

    def test_integer_gate_preserves_counts_above_float_precision(self):
        scale = 2 ** 60
        pairs = self.pairs(vox=95 * scale, brave=100 * scale)
        self.assertTrue(comparison.summarize(pairs)['passed'])
        pairs[0]['vox']['launch_instruction_interval']['upper'] += 1
        self.assertFalse(comparison.summarize(pairs)['passed'])

    def test_diagnostic_cohort_cannot_supply_acceptance(self):
        result = comparison.summarize(self.pairs(count=6, vox=1))
        self.assertFalse(result['passed'])
        self.assertTrue(result['diagnostic_only'])

    def test_failed_load_or_changed_pixels_invalidates_gate(self):
        for key, value in [('exit', 6), ('pixels_exact', False), ('content_exact', False)]:
            pairs = self.pairs(vox=1)
            pairs[0]['vox'][key] = value
            with self.assertRaises(RuntimeError):
                comparison.summarize(pairs)

    def test_rejected_observation_can_continue_only_with_confirmed_clean_exit(self):
        direct = dict(exit=1, kernel_exit_status=0)
        cleaned = dict(exit=1, cleanup_kernel_exit_status=0)
        self.assertTrue(comparison.browser_cleanup_confirmed(direct))
        self.assertTrue(comparison.browser_cleanup_confirmed(cleaned))
        for row in [dict(exit=1), dict(cleaned, cleanup_error='uncertain identity'),
                    dict(cleaned, kernel_exit_status=15), dict(exit=1, cleanup_kernel_exit_status=15)]:
            self.assertFalse(comparison.browser_cleanup_confirmed(row))
        pairs = self.pairs(vox=1)
        pairs[0]['vox'].update(cleaned)
        with self.assertRaises(RuntimeError):
            comparison.summarize(pairs)

    def state(self):
        return dict(url=capture.URL, title='ChatGPT: Chat, Work, Create & Code with AI',
                    ready='complete', editor=True, heading='Where should we begin?',
                    fonts='loaded', viewport=[1024, 768], scale=2, serviceBlocked=False,
                    bootstrap=True)

    def test_capture_requires_real_homepage_editor_and_readiness(self):
        self.assertTrue(capture.ready(self.state()))
        for key, value in [('url', 'https://example.com/'), ('title', 'Just a moment...'),
                           ('editor', False), ('ready', 'interactive'), ('serviceBlocked', True),
                           ('fonts', 'loading'), ('viewport', [800, 600]), ('bootstrap', False)]:
            state = self.state()
            state[key] = value
            self.assertFalse(capture.ready(state), key)

    def test_capture_retains_original_script_bytes_and_response_variation(self):
        with tempfile.TemporaryDirectory() as temporary:
            out = Path(temporary)
            (out / 'bodies').mkdir()
            client = capture.Capture.__new__(capture.Capture)
            client.output, client.responses, client.errors = out, {}, []
            body = b'<script>window.original = true;</script>'
            response = dict(url=capture.URL, status=200,
                            headers={'Content-Type': 'text/html', 'Content-Encoding': 'gzip'})
            client.body(dict(result=dict(body=base64.b64encode(body).decode(), base64Encoded=True)),
                        dict(method='GET'), response)
            entry = client.responses[capture.URL]
            self.assertEqual((out / 'bodies' / entry['sha256']).read_bytes(), body)
            self.assertEqual(entry['headers'], [dict(name='Content-Type', value='text/html')])
            client.body(dict(result=dict(body='different')), dict(method='GET'), response)
            self.assertEqual(client.responses[capture.URL], entry)
            self.assertEqual(len(client.errors), 1)

    def paused_client(self, root):
        client = capture.Capture.__new__(capture.Capture)
        (root / 'bodies').mkdir()
        client.output, client.responses, client.errors, client.events = root, {}, [], []
        calls = []
        client.request = lambda method, params, callback=None: calls.append((method, params, callback))
        return client, calls

    def test_paused_response_is_saved_before_original_response_continues(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            client, calls = self.paused_client(root)
            params = dict(requestId='paused', request=dict(url=capture.URL, method='GET'),
                responseStatusCode=200, responseHeaders=[dict(name='Content-Type', value='text/html'),
                    dict(name='Set-Cookie', value='private'), dict(name='X-Repeat', value='one'),
                    dict(name='X-Repeat', value='two')])
            client.paused_response(params)
            self.assertEqual([c[0] for c in calls], ['Fetch.getResponseBody'])
            self.assertFalse(client.responses)
            calls[0][2](dict(result=dict(body='<title>Original</title>', base64Encoded=False)))
            entry = client.responses[capture.URL]
            self.assertEqual((root / 'bodies' / entry['sha256']).read_text(), '<title>Original</title>')
            self.assertEqual([h['name'] for h in entry['headers']], ['Content-Type', 'X-Repeat', 'X-Repeat'])
            self.assertEqual(calls[-1][:2], ('Fetch.continueResponse', dict(requestId='paused')))

    def test_redirect_keeps_location_without_attempting_to_read_a_body(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            client, calls = self.paused_client(root)
            client.paused_response(dict(requestId='redirect', request=dict(url=capture.URL, method='GET'),
                responseStatusCode=302, responseHeaders=[dict(name='Location', value='/next')]))
            self.assertEqual(client.responses[capture.URL]['bytes'], 0)
            self.assertEqual(client.responses[capture.URL]['headers'], [dict(name='Location', value='/next')])
            self.assertEqual([c[0] for c in calls], ['Fetch.continueResponse'])

    def test_paused_body_error_is_retained_and_resumed_without_retry(self):
        with tempfile.TemporaryDirectory() as temporary:
            client, calls = self.paused_client(Path(temporary))
            client.paused_response(dict(requestId='error', request=dict(url=capture.URL, method='GET'),
                responseStatusCode=200, responseHeaders=[]))
            calls[0][2](dict(error=dict(message='body unavailable')))
            self.assertEqual(len(client.errors), 1)
            self.assertFalse(client.responses)
            self.assertEqual([c[0] for c in calls], ['Fetch.getResponseBody', 'Fetch.continueResponse'])

    def test_failed_response_resumes_the_same_request_without_body_read(self):
        with tempfile.TemporaryDirectory() as temporary:
            client, calls = self.paused_client(Path(temporary))
            client.paused_response(dict(requestId='failed', request=dict(url=capture.URL, method='GET'),
                responseErrorReason='ConnectionClosed'))
            self.assertEqual([c[0] for c in calls], ['Fetch.continueRequest'])
            self.assertEqual(client.events[0]['response_error'], 'ConnectionClosed')

    def test_capture_socket_uses_remaining_watchdog_instead_of_generic_timeout(self):
        client = capture.Capture.__new__(capture.Capture)
        client.sock, client.deadline = mock.Mock(), 100
        client.request = mock.Mock(return_value=5)
        client.receive = mock.Mock(return_value=dict(id=5, result=dict(done=True)))
        with mock.patch.object(capture.time, 'monotonic', return_value=10):
            self.assertEqual(client.call('Page.navigate', dict(url=capture.URL)), dict(done=True))
        client.sock.settimeout.assert_called_with(90)

    def test_expired_capture_watchdog_does_not_issue_a_command(self):
        client = capture.Capture.__new__(capture.Capture)
        client.sock, client.deadline, client.request = mock.Mock(), 5, mock.Mock()
        with mock.patch.object(capture.time, 'monotonic', return_value=10):
            with self.assertRaisesRegex(TimeoutError, 'watchdog'):
                client.call('Page.navigate', dict(url=capture.URL))
        client.request.assert_not_called()

    def audit(self):
        groups = [dict(name=name, count=1, elements=[dict(rect=dict(width=50, height=20))])
                  for name in ['headings', 'editors', 'buttons', 'links']]
        return dict(url=capture.URL, title='ChatGPT', ready='complete',
                    viewport_width=1024, viewport_height=768, selections=groups,
                    native_reported_errors=[], javascript_diagnostics=[])

    def test_content_rejects_truncation_missing_editor_and_runtime_errors(self):
        comparison.content_gate(self.audit(), 'ChatGPT')
        truncated = self.audit()
        truncated['selections'][0]['count'] = 2
        invisible = self.audit()
        invisible['selections'][1]['elements'][0]['rect']['width'] = 0
        native_error = self.audit()
        native_error['native_reported_errors'] = ['error']
        for audit in [truncated, invisible, native_error]:
            with self.assertRaises(RuntimeError):
                comparison.content_gate(audit, 'ChatGPT')

    def test_content_checks_full_source_link_and_heading_identity(self):
        audit = self.audit()
        groups = {g['name']: g for g in audit['selections']}
        groups['headings']['elements'][0]['text'] = 'Where should we begin?'
        groups['links']['elements'][0].update(text='Terms', attributes={'href': '/terms'})
        expected = dict(headings=['Where should we begin?'], links=[('/terms', 'Terms')],
                        buttons=1, editors=1)
        comparison.content_gate(audit, 'ChatGPT', expected)
        groups['links']['elements'][0]['attributes']['href'] = '/different'
        with self.assertRaisesRegex(RuntimeError, 'link identity'):
            comparison.content_gate(audit, 'ChatGPT', expected)

    def test_hydrated_hidden_dialog_count_can_change_with_exact_viewport_controls(self):
        audit = self.audit()
        buttons = next(g for g in audit['selections'] if g['name'] == 'buttons')
        buttons['elements'][0].update(text='Log in', attributes={})
        hidden = dict(text='Sign up for free', attributes={}, rect=dict(width=0, height=0))
        buttons['elements'].append(hidden)
        buttons['count'] = 2
        reference = comparison.viewport_button_identities(audit)
        self.assertEqual(reference, [('Log in', '')])
        comparison.content_gate(audit, 'ChatGPT', reference_buttons=reference)
        buttons['elements'].pop()
        buttons['count'] = 1
        comparison.content_gate(audit, 'ChatGPT', reference_buttons=reference)

    def test_hidden_replacement_cannot_hide_a_missing_viewport_button(self):
        audit = self.audit()
        buttons = next(g for g in audit['selections'] if g['name'] == 'buttons')
        buttons['elements'][0].update(text='Log in', attributes={})
        reference = comparison.viewport_button_identities(audit)
        buttons['elements'][0]['rect']['width'] = 0
        with self.assertRaisesRegex(RuntimeError, 'button identity'):
            comparison.content_gate(audit, 'ChatGPT', reference_buttons=reference)

    def test_bootstrap_marker_is_required_for_scripted_comparison(self):
        audit = self.audit()
        with self.assertRaisesRegex(RuntimeError, 'bootstrap'):
            comparison.content_gate(audit, 'ChatGPT', require_bootstrap=True)
        audit['selections'].append(dict(name='bootstrap', count=1, elements=[]))
        comparison.content_gate(audit, 'ChatGPT', require_bootstrap=True)

    def test_author_exceptions_are_retained_and_fail_content_gate(self):
        client = comparison.ChatGPTCDP.__new__(comparison.ChatGPTCDP)
        client.author_exceptions = []
        event = dict(method='Runtime.exceptionThrown', params=dict(exceptionDetails=dict(text='unhandled')))
        with mock.patch.object(comparison.CDP, 'receive', return_value=event):
            client.receive()
        value = self.audit()
        with mock.patch.object(comparison.CDP, 'call', return_value=dict(result=dict(value=value))):
            result = client.call('Runtime.evaluate', dict(expression=comparison.audit_expression()))
        with self.assertRaisesRegex(RuntimeError, 'script/native errors'):
            comparison.content_gate(result['result']['value'], 'ChatGPT')


if __name__ == '__main__':
    unittest.main()
