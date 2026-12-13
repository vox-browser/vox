import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import package_windows_release as release

# Fixture PE files list their imports one per line after an MZ header; the
# fake objdump prints them in binutils' private-header format.
FAKE_OBJDUMP = '''import sys
data = open(sys.argv[-1], 'rb').read()
if not data.startswith(b'MZ'):
    sys.exit('not PE')
print(sys.argv[-1] + ':     file format pei-x86-64')
for name in data[2:].decode().split():
    print('\\tDLL Name: ' + name)
'''


class WindowsReleasePackageTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix='vox-windows-release-test-')
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        script = self.root / 'objdump.py'
        script.write_text(FAKE_OBJDUMP)
        self.objdump = self.root / 'objdump'
        self.objdump.write_text('#!/bin/sh\nexec "%s" "%s" "$@"\n' % (sys.executable, script))
        self.objdump.chmod(0o755)
        self.mesa, self.mingw, self.webkit = (self.root / name for name in ('mesa', 'mingw', 'webkit'))
        self.pe(self.root / 'build/Vox.exe', 'KERNEL32.dll', 'libcurl-4.dll', 'JavaScriptCore.dll',
                'libEGL.dll', 'api-ms-win-crt-runtime-l1-1-0.dll')
        self.pe(self.mingw / 'libcurl-4.dll', 'zlib1.dll', 'WS2_32.dll')
        self.pe(self.mingw / 'zlib1.dll', 'KERNEL32.dll')
        self.pe(self.mingw / 'unused.dll')
        self.pe(self.webkit / 'JavaScriptCore.dll', 'icuuc77.dll', 'MSVCP140.dll')
        self.pe(self.webkit / 'icuuc77.dll', 'KERNEL32.dll')
        self.pe(self.webkit / 'msvcp140.dll', 'KERNEL32.dll')
        self.pe(self.webkit / 'zlib1.dll', 'KERNEL32.dll')
        self.pe(self.webkit / 'libEGL.dll', 'KERNEL32.dll')  # ANGLE
        self.pe(self.webkit / 'libGLESv2.dll', 'KERNEL32.dll')  # ANGLE
        for name in release.MESA_RUNTIME:
            self.pe(self.mesa / name, 'KERNEL32.dll')

    def pe(self, path, *imports):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(b'MZ' + ' '.join(imports).encode())

    def package(self, output='out', version='0.1.9'):
        release.main(['package', '--executable', str(self.root / 'build/Vox.exe'),
                      '--version', version, '--webkit', str(self.webkit),
                      '--mesa', str(self.mesa), '--search-dir', str(self.mingw),
                      '--objdump', str(self.objdump), '--output-dir', str(self.root / output)])
        return self.root / output / ('Vox-%s-windows-x64.zip' % version)

    def test_installer_embeds_only_verified_portable_runtime(self):
        (self.root / 'build/old-setup.exe').write_bytes(b'old')
        archive = self.package()
        def compile_setup(command, cwd, check):
            self.assertIn('-DAPPVERSION=0.1.9', command)
            files = (cwd / 'install.nsh').read_text()
            self.assertIn('File "Vox.exe"', files)
            self.assertIn('File "libcurl-4.dll"', files)
            self.assertNotIn('old-setup', files)
            self.assertIn('Delete "$INSTDIR\\Vox.exe"', (cwd / 'uninstall.nsh').read_text())
            (cwd / 'Vox-0.1.9-setup.exe').write_bytes(b'MZ')
        with patch.object(release.subprocess, 'run', side_effect=compile_setup):
            release.installer(archive)
        self.assertTrue((archive.parent / 'Vox-0.1.9-setup.exe').exists())
        archive.write_bytes(b'changed')
        with self.assertRaisesRegex(SystemExit, 'identity mismatch'):
            release.installer(archive)

    def test_packages_import_closure_with_mesa_and_mingw_precedence(self):
        archive = self.package()
        with zipfile.ZipFile(archive) as package:
            names = package.namelist()
            self.assertEqual(package.read('Vox-0.1.9-windows-x64/zlib1.dll'),
                             (self.mingw / 'zlib1.dll').read_bytes())
            self.assertEqual(package.read('Vox-0.1.9-windows-x64/libEGL.dll'),
                             (self.mesa / 'libEGL.dll').read_bytes())
        self.assertEqual(sorted(name.split('/', 1)[1] for name in names), sorted([
            'Vox.exe', 'JavaScriptCore.dll', 'icuuc77.dll', 'msvcp140.dll', 'libcurl-4.dll',
            'zlib1.dll', 'libEGL.dll', 'libGLESv2.dll', 'libgallium_wgl.dll', 'opengl32.dll']))
        manifest = json.loads(archive.with_name(archive.name + '.json').read_text())
        self.assertEqual(manifest['sha256'], release.sha256(archive))
        self.assertEqual(manifest['files']['Vox.exe']['sha256'],
                         release.sha256(self.root / 'build/Vox.exe'))

    def test_archive_is_reproducible(self):
        first = self.package('first').read_bytes()
        self.assertEqual(first, self.package('second').read_bytes())

    def test_unresolved_non_system_import_fails(self):
        self.pe(self.mingw / 'libcurl-4.dll', 'zlib1.dll', 'libssh2-1.dll')
        with self.assertRaises(SystemExit) as raised:
            self.package()
        self.assertIn('libssh2-1.dll (needed by libcurl-4.dll)', str(raised.exception))

    def test_system_directory_satisfies_imports(self):
        self.pe(self.mingw / 'libcurl-4.dll', 'zlib1.dll', 'secur32x.dll')
        system = self.root / 'System32'
        self.pe(system / 'secur32x.dll')
        files = release.resolve_runtime({'Vox.exe': self.root / 'build/Vox.exe'},
                                        [self.mesa, self.mingw, self.webkit],
                                        str(self.objdump), [system])
        self.assertNotIn('secur32x.dll', files)
        self.assertEqual(files['libcurl-4.dll'], self.mingw / 'libcurl-4.dll')

    def test_missing_mesa_runtime_fails(self):
        (self.mesa / 'libgallium_wgl.dll').unlink()
        with self.assertRaises(SystemExit) as raised:
            self.package()
        self.assertIn('libgallium_wgl.dll', str(raised.exception))

    def test_rejects_unsafe_version(self):
        with self.assertRaises(SystemExit):
            self.package(version='../0.1.9')


if __name__ == '__main__':
    unittest.main()
