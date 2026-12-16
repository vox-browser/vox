import shlex
import subprocess
import tempfile
import unittest
from pathlib import Path

from dev_build_env import build_flags, compiler_shell_environment, shell_environment


class DevelopmentBuildEnvironmentTests(unittest.TestCase):
    def test_paths_with_spaces_remain_one_compiler_argument(self):
        flags = shlex.split(build_flags(Path('/my source/vox'), ['/my modules'], 'darwin'))
        self.assertEqual(flags[flags.index('-path') + 1], '/my source/vox|/my modules|@vmodules|@vlib')
        self.assertEqual(flags[:4], ['-b', 'c', '-enable-globals', '-memory-limit'])

    def test_linux_uses_native_dependencies_and_explicit_process_feature_macros(self):
        flags = shlex.split(build_flags(Path('/vox'), [], 'linux'))
        self.assertIn('dynamic_boehm', flags)
        self.assertIn('use_openssl', flags)
        self.assertEqual(flags[flags.index('-cflags') + 1], '-D_GNU_SOURCE=1')

    def test_windows_embeds_resources_and_selects_the_shared_ui2_renderer(self):
        flags = shlex.split(build_flags(Path('C:/vox'), [], 'win32'))
        for flag in ['-prod', '-no-prod-options', 'vox_require_gc', 'sokol_d3d11', 'vox_gg_svg', 'ui_custom_rendering']:
            self.assertIn(flag, flags)
        self.assertEqual(flags[flags.index('-gc') + 1], 'boehm')
        self.assertEqual(flags[flags.index('-cc') + 1], 'gcc')

    def test_shell_exports_preserve_quotes_and_literal_substitutions(self):
        values = {'VFLAGS': "a'b $(literal) `literal`"}
        sh = shell_environment(values, 'sh')
        self.assertEqual(shlex.split(sh.removeprefix('export '))[0], "VFLAGS=" + values['VFLAGS'])
        self.assertEqual(shell_environment(values, 'powershell'),
                         "$env:VFLAGS = 'a''b $(literal) `literal`'")

    def test_plain_command_uses_the_compiler_selected_for_adapter_preparation(self):
        with tempfile.TemporaryDirectory(prefix='vox compiler ') as directory:
            compiler = Path(directory) / 'custom-v'
            compiler.write_text('#!/bin/sh\nprintf "%s\\n" "$@"\n')
            compiler.chmod(0o700)
            setup = compiler_shell_environment({'V_BIN': str(compiler)}, 'sh')
            result = subprocess.run(['sh', '-c', setup + '\nv . "two words" \'$literal\''],
                                    check=True, capture_output=True, text=True)
            self.assertEqual(result.stdout.splitlines(), ['.', 'two words', '$literal'])
        self.assertIn('function global:v { & $env:V_BIN @args }',
                      compiler_shell_environment({'V_BIN': 'C:/V/v.exe'}, 'powershell'))


if __name__ == '__main__':
    unittest.main()
