"""Differential checks for the Python-free build tools.

Python is only the test runner/oracle here. Build commands use the V executable.
Run under the memory guard with VOX_BUILD_TOOLS_EXE pointing at build_tools.vsh
compiled using `v -skip-running -b c -memory-limit 10G -o PATH tools/build_tools.vsh`.
"""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

import prepare_http_compat as http
import prepare_font_runtime as font
import prepare_prealloc_runtime as arena
import prepare_ui2 as ui
import prepare_gg_metal as metal
import prepare_linux_modules as linux
from http_tls_dial import patch_transport_tls, tls_dial_helper
from http_proxy_pool import patch_pooled_proxy_request, patch_pooled_proxy_transport
from http_h2_fairness import patch_h2_pooled_transport
from http_h2_receive_credit import patch_h2_mux_receive_credit
from http_h2_wakeup import patch_h2_wakeup, patch_h2_mux_read_chunk
from http_receive_buffer import patch_receive_buffer

ROOT = Path(__file__).resolve().parents[1]


class VToolLauncherTest(unittest.TestCase):
    def test_compiles_dispatcher_once_for_multiple_invocations(self):
        with tempfile.TemporaryDirectory(prefix='vox-v-dispatcher-test-') as directory:
            scratch = Path(directory)
            driver = scratch / 'v'
            output = scratch / 'tools with spaces'
            calls = scratch / 'calls'
            driver.write_text('''#!/bin/sh
set -eu
test "$1 $2 $3 $4 $5" = '-skip-running -b c -memory-limit 10G'
test "$6" = -o
test "$#" -eq 8
test "${8##*/}" = build_tools.vsh
test -z "${VFLAGS:-}"
test -z "${V_MACOS_V3_SOURCE_MANIFEST+x}"
test -z "${V_MACOS_V3_C_ERROR_DIR+x}"
printf 'compile\\n' >> "$TEST_COMPILER_CALLS"
printf '#!/bin/sh\\nprintf "%%s\\\\n" "$@"\\n' > "$7"
chmod +x "$7"
touch "$7.c"
''')
            driver.chmod(0o755)
            env = dict(os.environ, V_BIN=str(driver), VFLAGS='-b js', TEST_COMPILER_CALLS=str(calls),
                       V_MACOS_V3_SOURCE_MANIFEST='1', V_MACOS_V3_C_ERROR_DIR=str(scratch/'manifest'))
            subprocess.run(['sh', str(ROOT/'tools/run_v_tool.sh'), '--compile-dispatcher', str(output)],
                           env=env, check=True)
            self.assertFalse(Path(str(output) + '.c').exists())
            for arguments in (['browser_backend', 'space arg'], ['prepare_ui2']):
                self.assertEqual(subprocess.check_output([output, *arguments], text=True).splitlines(), arguments)
            self.assertEqual(calls.read_text().splitlines(), ['compile'])

    def test_releases_generated_c_before_starting_tool(self):
        with tempfile.TemporaryDirectory(prefix='vox-v-launcher-test-') as directory:
            scratch = Path(directory)
            driver = scratch / 'v'
            tool = '''#!/usr/bin/env python3
import json, os, sys
from pathlib import Path

path = Path(sys.argv[0])
assert not path.with_suffix('.c').exists()
assert 'V_MACOS_V3_SOURCE_MANIFEST' not in os.environ
assert 'V_MACOS_V3_C_ERROR_DIR' not in os.environ
print(json.dumps({'path': str(path), 'args': sys.argv[1:]}))
sys.exit(7)
'''
            driver.write_text('''#!/usr/bin/env python3
import os, sys
from pathlib import Path

assert sys.argv[1:6] == ['-skip-running', '-b', 'c', '-memory-limit', '10G']
assert os.environ['VFLAGS'] == ''
assert 'V_MACOS_V3_SOURCE_MANIFEST' not in os.environ
assert 'V_MACOS_V3_C_ERROR_DIR' not in os.environ
output = Path(sys.argv[sys.argv.index('-o') + 1])
output.with_suffix('.c').touch()
output.write_text(''' + repr(tool) + ''')
output.chmod(0o755)
''')
            driver.chmod(0o755)
            env = dict(os.environ, V_BIN=str(driver), TMPDIR=str(scratch), VFLAGS='-b js',
                       V_MACOS_V3_SOURCE_MANIFEST='1', V_MACOS_V3_C_ERROR_DIR=str(scratch/'manifest'))
            result = subprocess.run(['sh', str(ROOT/'tools/run_v_tool.sh'), 'browser_backend', 'space arg'],
                                    env=env, text=True, capture_output=True)
            self.assertEqual(result.returncode, 7, result.stderr)
            report = json.loads(result.stdout)
            self.assertEqual(report['args'], ['space arg'])
            self.assertFalse(Path(report['path']).parent.exists())


class VBuildMigrationTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.driver = str(Path(os.environ['VOX_BUILD_TOOLS_EXE']).resolve())
        cls.compiler = os.environ.get('V_BIN', str(Path.home() / 'code/v/v'))
        cls.temporary = tempfile.TemporaryDirectory(prefix='vox-v-build-tests-')
        cls.work = Path(cls.temporary.name)
        cls.environment = dict(os.environ, VOX_BUILD_TOOLS_CACHE_ROOT=str(cls.work / 'cache'),
                               V_MACOS_V3_NO_FALLBACK='1')
        # Fail if any V helper still attempts to start Python.
        shim = cls.work / 'no-python'
        shim.mkdir()
        for name in ['python', 'python3']:
            path = shim / name
            path.write_text('#!/bin/sh\necho "Unexpected build dependency on Python" >&2\nexit 99\n')
            path.chmod(0o755)
        cls.environment['PATH'] = str(shim) + os.pathsep + os.environ['PATH']
        with tempfile.TemporaryDirectory() as probe:
            cls.vlib = http.compiler_vlib(cls.compiler, Path(probe))

    @classmethod
    def tearDownClass(cls):
        cls.temporary.cleanup()

    def run_tool(self, name, *args):
        return subprocess.check_output([self.driver, name, *map(str, args)],
                                       env=self.environment, text=True).strip().splitlines()[-1]

    def test_http_staging_matches_existing_patches(self):
        modules = Path(self.run_tool('prepare_http_compat', self.compiler))
        transforms = {
            'header.v': http.patch_header,
            'response.v': http.patch_response,
            'request.v': lambda s: patch_pooled_proxy_request(patch_receive_buffer(http.patch_request(s))),
            'http_proxy.v': http.patch_proxy,
            'transport.v': lambda s: patch_pooled_proxy_transport(patch_transport_tls(s)) + '\n' + tls_dial_helper(),
            'transport_h2.v': lambda s: patch_transport_tls(s, http2=True),
            'h2_pooled_transport.v': lambda s: patch_h2_wakeup(patch_h2_pooled_transport(s)),
            'h2_mux_conn.v': lambda s: patch_h2_mux_read_chunk(patch_h2_mux_receive_credit(s)),
        }
        for name, transform in transforms.items():
            with self.subTest(name=name):
                original = (self.vlib / 'net/http' / name).read_text()
                actual = (modules / 'net/http' / name).read_text()
                self.assertEqual(actual, transform(original))
        source = self.vlib / 'x/compress/brotli/compressor.v'
        self.assertEqual((modules / 'x/compress/brotli/compressor.v').read_text(),
                         http.patch_brotli_compressor(source.read_text()))
        self.assertEqual(modules, Path(self.run_tool('prepare_http_compat', self.compiler)))

    def test_ui2_staging_keeps_existing_adapters(self):
        modules = Path(self.run_tool('prepare_ui2', self.compiler))
        expected = self.work / 'python-ui'
        expected.mkdir(exist_ok=True)
        ui.prepare_gg_gradient(expected, self.vlib)
        for path in (expected / 'gg/canvas').rglob('*'):
            if path.is_file():
                self.assertEqual((modules / path.relative_to(expected)).read_bytes(), path.read_bytes(), str(path))
        self.assertEqual(modules, Path(self.run_tool('prepare_ui2', self.compiler)))

    def test_sokol_transfer_staging_preserves_other_adapters(self):
        modules = Path(self.run_tool('prepare_ui2', self.compiler))
        header = (self.vlib.parent / 'thirdparty/sokol/sokol_gfx.h').read_text()
        if os.uname().sysname == 'Darwin':
            header = metal.patch_header(header, ROOT / 'native/include/native_gg_metal_transfer.h')
            header = metal.patch_shader_compilation(header, ROOT / 'native/include/native_gg_metal_shaders.h')
            header = metal.patch_host_transfers(header, ROOT / 'native/include/native_gg_metal_host_transfer.h')
            header = metal.patch_pipeline_compilation(header, ROOT / 'native/include/native_gg_metal_pipelines.h')
        actual_header = (modules / 'sokol/c/declaration.c.v').resolve().with_name('sokol_gfx.h')
        self.assertEqual(actual_header.read_text(), metal.patch_d3d11_transfers(
            header, ROOT / 'native/include/native_gg_d3d11_transfer.h'))
        window_adapter = modules / 'sokol/sapp/sapp.c.v'
        window_adapter.parent.mkdir(parents=True, exist_ok=True)
        window_adapter.write_text('separately staged Sokol window code')
        self.assertEqual(modules, Path(self.run_tool('prepare_ui2', self.compiler)))
        self.assertEqual(window_adapter.read_text(), 'separately staged Sokol window code')

    def test_canvas_gpu_staging_matches_python(self):
        modules = Path(self.run_tool('prepare_ui2', self.compiler))
        canvas = modules / 'gg/canvas'
        expected = self.work / 'python-gpu-canvas'
        expected.mkdir()
        patches = json.loads((ROOT / 'tools/buildtools/gg_patches.json').read_text())
        gpu_groups = ('prepare_gg_windows_canvas', 'prepare_gg_d3d11_canvas',
                      'prepare_gg_gl_msaa_resolve', 'prepare_gg_gl_image',
                      'prepare_gg_discard_attachments')
        groups = (*gpu_groups, 'prepare_gg_document_gradient_hole', 'prepare_gg_conical_gradient')
        for name in {operation['file'] for group in groups for operation in patches[group]}:
            target = expected / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes((self.vlib / 'gg/canvas' / name).read_bytes())
        ui.stage_document_surface(expected)
        for group in gpu_groups:
            for operation in patches[group]:
                name = operation['file']
                with self.subTest(group=group, file=name):
                    self.assertIn(operation['new'], (expected / name).read_text())
                    self.assertIn(operation['new'], (canvas / name).read_text())
        for name in ('d3d11_canvas_windows.v', 'd3d11_canvas_rrect_windows.v'):
            self.assertEqual((canvas / name).read_bytes(), (expected / name).read_bytes())
        self.assertEqual(modules, Path(self.run_tool('prepare_ui2', self.compiler)))

    def test_linux_modules_match_existing_adapters(self):
        modules = Path(self.run_tool('prepare_linux_modules', self.compiler))
        for package in ['gg', 'net/openssl', 'sokol/sapp']:
            for path in (self.vlib / package).rglob('*.v'):
                if path.name.endswith('_test.v'):
                    continue
                name = path.relative_to(self.vlib / package)
                expected = linux.patch_module(package, path.read_text())
                if package == 'gg' and str(name) == 'text_rendering.c.v':
                    expected = linux.patch_fontstash_callbacks(expected)
                self.assertEqual((modules / package / name).read_text(), expected, str(path))

    def test_guard_forwards_child_help_and_writes_report(self):
        report = self.work / 'help-child.json'
        output = self.run_tool('run_memory_bounded', '--lock', self.work / 'help-child.lock',
                               '--report', report, '--', '/bin/sh', '-c', 'printf child', '--help')
        self.assertEqual(output, 'child')
        self.assertEqual(json.loads(report.read_text())['reason'], 'completed')

    def test_match_scope_c_adapter_matches_existing_patch(self):
        from v_match_scope_cc import patch_compiler
        source = self.work / 'compiler.c'
        original = ('void v__transform__Transformer__lower_remaining_matches_in_used_fns(Transformer* t) {\n'
                    ' string old_file = t->cur_file;\n epoch++;\n t->cur_file = old_file;\n}\n')
        source.write_text(original)
        receipt = self.work / 'patched.txt'
        environment = dict(self.environment, VOX_MATCH_SCOPE_CC='/usr/bin/true',
                           VOX_MATCH_SCOPE_RECEIPT=str(receipt))
        subprocess.run([self.driver, 'v_match_scope_cc', str(source)], env=environment, check=True)
        self.assertEqual(source.read_text(), patch_compiler(original)[0])
        self.assertEqual(receipt.read_text(), 'patched\n')

    def test_match_scope_bootstrap_keeps_prod_optimization_without_lto(self):
        bootstrap = self.work / 'scope-bootstrap'
        bootstrap.mkdir()
        transform = bootstrap / 'vlib/v/transform/transform.v'
        transform.parent.mkdir(parents=True)
        transform.write_text('fn (mut t Transformer) lower_remaining_matches_in_used_fns() {\n}\n')
        compiler = bootstrap / 'v'
        compiler.write_text('''#!/bin/sh
set -eu
while [ "$#" -gt 0 ]; do
    case "$1" in
        run) dirname "$0"; exit ;;
        -o) shift; cp "$0" "$1"; printf 'patched\\n' > "$VOX_MATCH_SCOPE_RECEIPT"; exit ;;
    esac
    shift
done
exit 1
''')
        compiler.chmod(0o755)
        environment = dict(self.environment, XDG_CACHE_HOME=str(bootstrap / 'cache'),
                           V_BIN=self.compiler)
        for preparer in ([self.driver, 'prepare_v_match_scope'],
                         [sys.executable, ROOT / 'tools/prepare_v_match_scope.py']):
            cached = Path(subprocess.check_output([*preparer, compiler], env=environment, text=True).strip())
            self.assertNotEqual(cached, compiler)
            command = json.loads((cached.parent / 'build.log').read_text().splitlines()[-1])['command']
            start = command.index('-prod')
            self.assertEqual(command[start:start + 4], ['-prod', '-no-prod-options', '-cflags', '-O2'])

    def test_windows_dependency_notices_do_not_pollute_shell_setup_stdout(self):
        import re
        mock = self.work / 'windows-build-tools'
        mock.mkdir()
        compiler = mock / 'compiler'
        compiler.write_text("#!/bin/sh\nif [ \"$1\" = --version ]; then echo fake-compiler; exit 0; fi\n"
                            "while [ \"$#\" -gt 0 ]; do if [ \"$1\" = -o ]; then shift; echo object > \"$1\"; exit 0; fi; shift; done\nexit 2\n")
        archiver = mock / 'ar'
        archiver.write_text('#!/bin/sh\necho archive > "$2"\n')
        pkg_config = mock / 'pkg-config'
        pkg_config.write_text('#!/bin/sh\nexit 0\n')
        header = (ROOT / 'browserjs/include/JavaScriptCore/JavaScript.h').read_text()
        required = sorted(set(re.findall(r'^JS_EXPORT\s+.+?\s+(JS\w+)\(', header, re.M)))
        self.assertTrue(required)
        exports = mock / 'exports'
        exports.write_text('pei-x86-64\n' + '\n'.join(' [ %d] %s' % (i, name) for i, name in enumerate(required)) + '\n')
        objdump = mock / 'objdump'
        objdump.write_text('#!/bin/sh\ncat "' + str(exports) + '"\n')
        dlltool = mock / 'dlltool'
        dlltool.write_text('#!/bin/sh\nwhile [ "$#" -gt 0 ]; do if [ "$1" = -l ]; then shift; echo imports > "$1"; exit 0; fi; shift; done\nexit 2\n')
        for tool in [compiler, archiver, pkg_config, objdump, dlltool]:
            tool.chmod(0o755)
        environment = dict(self.environment, CC=str(compiler), CXX=str(compiler), AR=str(archiver),
                           OBJDUMP=str(objdump), DLLTOOL=str(dlltool))
        environment['PATH'] = str(mock) + os.pathsep + environment['PATH']
        dll = mock / 'JavaScriptCore.dll'
        dll.write_bytes(b'MZ fixture inspected by mock objdump')
        for command, arguments, notice in [('build_linux_native', ['--os', 'windows'], 'Built windows'),
                                           ('prepare_windows_jsc', [str(dll)], 'Imported')]:
            result = subprocess.run([self.driver, command, *arguments], env=environment,
                                    text=True, capture_output=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stdout, '')
            self.assertIn(notice, result.stderr)

    def test_parallel_compile_preserves_failure_and_fallback_behavior(self):
        from parallel_browser_compile_test import FAKE_COMPILER
        for mode, supported, expected_mode, expected_code in [
                ('split', True, 'parallel', 0), ('refuse', True, 'single', 0),
                ('unsplit', True, 'single', 0),
                ('split', False, 'single', 0), ('fail', True, 'failed', 1),
                ('silent', True, 'failed', 1)]:
            with self.subTest(mode=mode, supported=supported):
                root = self.work / ('parallel-' + mode + str(supported))
                root.mkdir()
                compiler = root / 'v'
                compiler.write_text(FAKE_COMPILER.format(marker='# V3_PARALLEL_CC_REQUIRE_SPLIT' if supported else '# stock'))
                compiler.chmod(0o755)
                output = root / 'Vox'
                environment = dict(self.environment, FAKE_DIR=str(root), FAKE_MODE=mode,
                                   FAKE_REQUIRE_VARIABLE='V3_PARALLEL_CC_REQUIRE_SPLIT')
                result = subprocess.run([self.driver, 'parallel_browser_compile', '--receipt', str(root),
                                         '--output', str(output), '--', str(compiler), '-b', 'c', '/repo'],
                                        env=environment, capture_output=True, text=True)
                self.assertEqual(result.returncode, expected_code, result.stderr)
                record = json.loads((root / 'c-compile.json').read_text())
                self.assertEqual(record['mode'], expected_mode)
                if expected_mode == 'parallel':
                    self.assertEqual(record['units'], 33)
                elif expected_mode == 'single':
                    self.assertFalse(output.exists())

    def test_font_runtime_matches_existing_patches(self):
        runtime = Path(self.run_tool('prepare_font_runtime', self.compiler))
        original = (self.vlib / 'x/ttf/ttf.v').read_text()
        expected = font.widen_short_loca_offsets(original)
        self.assertEqual((runtime / 'x/ttf/ttf.v').read_text(), expected)
        self.assertEqual((runtime / 'x/ttf/vox_glyph_index_init.v').read_text(),
                         font.glyph_index_initializer(expected))
        self.assertEqual(runtime, Path(self.run_tool('prepare_font_runtime', self.compiler)))

    def test_prealloc_runtime_matches_existing_patches_and_checks_tampering(self):
        base = self.work / 'arena'
        runtime = Path(self.run_tool('prepare_prealloc_runtime', self.compiler, base))
        allocation, prealloc = arena.patch_allocator(
            (self.vlib / 'builtin/allocation.c.v').read_text(),
            (self.vlib / 'builtin/prealloc.c.v').read_text())
        self.assertEqual((runtime / 'builtin/allocation.c.v').read_text(), allocation)
        self.assertEqual((runtime / 'builtin/prealloc.c.v').read_text(), prealloc)
        for name in ['closure.c.v', 'closure_nix.c.v', 'closure_windows.c.v']:
            source = (self.vlib / 'builtin/closure' / name).read_text()
            if name == 'closure.c.v':
                expected = arena.wrap_function(source, 'fn closure_init_body()',
                                              before='\tclosure_metadata_enter()\n',
                                              after='\tclosure_metadata_leave()\n')
            else:
                expected = arena.wrap_function(source, 'fn closure_mtx_lock_platform()',
                                              after='\tclosure_metadata_enter()\n')
                expected = arena.wrap_function(expected, 'fn closure_mtx_unlock_platform()',
                                              before='\tclosure_metadata_leave()\n')
            self.assertEqual((runtime / 'builtin/closure' / name).read_text(), expected)
        self.assertEqual((runtime / 'compiler/vlib/builtin').resolve(), runtime / 'builtin')
        self.assertEqual(runtime, Path(self.run_tool('prepare_prealloc_runtime', self.compiler, base)))
        (runtime / 'builtin/allocation.c.v').write_text('modified')
        result = subprocess.run([self.driver, 'prepare_prealloc_runtime', self.compiler, str(base)],
                                env=self.environment, capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Modified staged V runtime', result.stderr)


if __name__ == '__main__':
    unittest.main()
