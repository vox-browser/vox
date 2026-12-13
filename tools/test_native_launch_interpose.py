"""Check libVoxLaunch.dylib's deferral of AppKit's TCC and App Nap launch calls."""
import os
from pathlib import Path
import plistlib
import re
import subprocess
import sys
import tempfile
import unittest
import uuid

LSREGISTER = ('/System/Library/Frameworks/CoreServices.framework/Frameworks/'
              'LaunchServices.framework/Support/lsregister')


@unittest.skipUnless(sys.platform == 'darwin', 'macOS AppKit launch interposing')
class LaunchInterposeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temporary = tempfile.TemporaryDirectory(prefix='vox-launch-interpose-')
        cls.output = Path(cls.temporary.name)
        cls.root = Path(__file__).resolve().parents[1]
        cls.script = (cls.root / 'build-prod-browser.sh').read_text()
        # The same library and link flags as build-prod-browser.sh.
        cls.library = cls.output / 'libVoxLaunch.dylib'
        subprocess.run(['clang', '-std=c11', '-O2', '-fPIC', '-fvisibility=hidden', '-Wall', '-Wextra',
                        '-Werror', '-dynamiclib', str(cls.root / 'native/launch_interpose_darwin.c'),
                        '-Wl,-U,_TCCAccessLaunchDisclosurePromptIfNeeded',
                        '-Wl,-U,_rbs_acquire_appnap_assertion', '-Wl,-install_name,@rpath/libVoxLaunch.dylib', '-o', str(cls.library)],
                       check=True)
        cls.binary = cls.output / 'probe'
        subprocess.run(['clang', '-O2', '-fobjc-arc', '-Wall', '-Wextra', '-Werror',
                        str(cls.root / 'tools/native_launch_interpose_test.m'), '-framework', 'AppKit',
                        '-Wl,-dead_strip,-dead_strip_dylibs', '-Wl,-rpath,@executable_path',
                        '-L' + str(cls.output), '-Wl,-needed-lVoxLaunch', '-Wl,-weak-lVoxLaunch',
                        '-o', str(cls.binary)],
                       check=True)
        cls.apps = []

    @classmethod
    def tearDownClass(cls):
        for app in cls.apps:
            subprocess.run([LSREGISTER, '-u', str(app)], capture_output=True)
        cls.temporary.cleanup()

    def launch(self, library=True, **environment):
        identity = uuid.uuid4().hex
        app = self.output / (identity + '.app')
        self.apps.append(app)
        macos = app / 'Contents/MacOS'
        macos.mkdir(parents=True)
        (macos / 'probe').write_bytes(self.binary.read_bytes())
        (macos / 'probe').chmod(0o755)
        if library:
            (macos / 'libVoxLaunch.dylib').write_bytes(self.library.read_bytes())
        (app / 'Contents/Info.plist').write_bytes(plistlib.dumps({
            'CFBundleExecutable': 'probe', 'CFBundleIdentifier': 'org.vox.launch-interpose-test.' + identity,
            'CFBundlePackageType': 'APPL', 'NSPrincipalClass': 'NSApplication'}))
        if library:
            subprocess.run(['codesign', '--force', '--sign', '-', str(macos / 'libVoxLaunch.dylib')],
                           check=True, capture_output=True)
        subprocess.run(['codesign', '--force', '--sign', '-', str(app)], check=True, capture_output=True)
        env = {k: v for k, v in os.environ.items() if not k.startswith('DYLD_')
               and k not in ('VOX_RETAIN_SYNC_TCC_LAUNCH_DISCLOSURE', 'VOX_RETAIN_SYNC_APP_NAP_ASSERTION')}
        env.update(environment)
        completed = subprocess.run([str(macos / 'probe')], env=env, capture_output=True, text=True,
                                   timeout=30)
        self.assertEqual(completed.returncode, 0, completed.stdout + completed.stderr)
        return completed.stdout.strip()

    def test_appkit_defers_the_disclosure_call_and_tcc_still_answers_it(self):
        self.assertEqual(self.launch(), 'deferred=1 completed=1 app_nap=deferred')

    def test_the_control_keeps_the_synchronous_call(self):
        self.assertEqual(self.launch(VOX_RETAIN_SYNC_TCC_LAUNCH_DISCLOSURE='1'),
                         'deferred=0 completed=0 app_nap=deferred')

    def test_the_app_nap_control_keeps_the_synchronous_policy_update(self):
        self.assertEqual(self.launch(VOX_RETAIN_SYNC_APP_NAP_ASSERTION='1'),
                         'deferred=1 completed=1 app_nap=synchronous')

    def test_an_executable_without_the_library_still_launches(self):
        self.assertEqual(self.launch(library=False), 'library=missing')

    def test_the_library_stays_linked_and_its_system_imports_are_optional(self):
        commands = subprocess.run(['otool', '-l', str(self.binary)], capture_output=True,
                                  text=True, check=True).stdout
        self.assertRegex(commands, r'cmd LC_LOAD_WEAK_DYLIB\s+cmdsize \d+\s+name @rpath/libVoxLaunch\.dylib')
        symbols = subprocess.run(['nm', '-m', str(self.library)], capture_output=True, text=True,
                                 check=True).stdout
        for symbol in ('_TCCAccessLaunchDisclosurePromptIfNeeded', '_rbs_acquire_appnap_assertion'):
            self.assertRegex(symbols, r'\(undefined\) weak external ' + symbol + r' \(dynamically looked up\)')
        # The linker moves the section to __DATA_CONST; dyld reads it there.
        load_commands = subprocess.run(['otool', '-l', str(self.library)], capture_output=True,
                                       text=True, check=True).stdout
        self.assertRegex(load_commands, r'sectname __interpose\s+segname __DATA')
        for flag in ('-Wl,-U,_TCCAccessLaunchDisclosurePromptIfNeeded', '-Wl,-U,_rbs_acquire_appnap_assertion',
                     '-Wl,-needed-lVoxLaunch -Wl,-weak-lVoxLaunch',
                     '@rpath/libVoxLaunch.dylib', 'codesign --force --sign - "$binary_dir/libVoxLaunch.dylib"'):
            self.assertIn(flag, self.script)
        self.assertTrue(re.search(r'native/launch_interpose_darwin\.c', self.script))


if __name__ == '__main__':
    unittest.main()
