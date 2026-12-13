import json
from pathlib import Path
import shutil
import tarfile
import tempfile
import unittest
from unittest.mock import patch
from xml.etree import ElementTree

import package_linux_formats as formats


class LinuxFormats(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        self.payload = self.root / 'payload'
        usr = self.payload / 'usr'
        self.icon = usr / 'share/icons/hicolor/1024x1024/apps/vox.png'
        self.desktop = usr / 'share/applications/vox.desktop'
        for directory in (self.icon.parent, self.desktop.parent, usr / 'bin', usr / 'lib/vox'):
            directory.mkdir(parents=True)
        self.icon.write_bytes(b'icon')
        shutil.copy(formats.PACKAGING / 'vox.desktop', self.desktop)
        (usr / 'bin/vox').symlink_to('../lib/vox/vox')
        self.binary = usr / 'lib/vox/vox'
        self.binary.write_bytes(b'executable')
        self.binary.chmod(0o755)
        (usr / 'lib/vox/libVoxAVIF.so').write_bytes(b'avif')

    def test_tarball_preserves_relative_launcher_and_checks_identity(self):
        deb = self.root / 'vox.deb'
        deb.write_bytes(b'deb')
        commit = 'a' * 40
        state = dict(head=commit, dirty=False)
        build = dict(exit=0, inputs=state, verified_inputs=state,
                     c_compile=dict(backend='c', mode='single', requested='single', v_prod=True))
        receipt = dict(version='0.1.8', architecture='arm64', dependencies='libexample',
                       source_build=build, packaged_executable_sha256=formats.sha256(self.binary),
                       deb_sha256=formats.sha256(deb))
        deb.with_suffix('.deb.json').write_text(json.dumps(receipt))
        def extract(command, check):
            self.assertEqual(command[:3], ['dpkg-deb', '--extract', deb])
            shutil.copytree(self.payload, command[3], symlinks=True)
        with patch.object(formats.subprocess, 'run', side_effect=extract):
            output = formats.package(deb, 'tar', commit)
            with tarfile.open(output) as archive:
                top = 'Vox-0.1.8-linux-aarch64/'
                self.assertTrue(archive.getmember(top + 'vox').mode & 0o111)
                self.assertEqual(archive.getmember(top + 'usr/bin/vox').linkname, '../lib/vox/vox')
                self.assertEqual(archive.extractfile(top + 'usr/lib/vox/libVoxAVIF.so').read(), b'avif')
            self.binary.write_bytes(b'mismatch')
            with self.assertRaisesRegex(ValueError, 'executable'):
                formats.package(deb, 'tar', commit)
            deb.write_bytes(b'changed')
            with self.assertRaisesRegex(ValueError, 'archive'):
                formats.package(deb, 'tar', commit)

    def test_appdir(self):
        formats.stage(self.payload, 'appimage', '0.2', 'amd64')
        self.assertIn('"$@"', (self.payload / 'AppRun').read_text())
        self.assertEqual(self.desktop.read_bytes(), (self.payload / 'vox.desktop').read_bytes())
        self.assertEqual(self.icon.read_bytes(), (self.payload / 'vox.png').read_bytes())

    def test_snap_and_rpm(self):
        formats.stage(self.payload, 'snap', '0.1.8', 'arm64')
        snap = (self.payload / 'meta/snap.yaml').read_text()
        self.assertIn('architectures: [arm64]', snap)
        self.assertIn("version: '0.1.8'", snap)
        self.assertIn('command: usr/lib/vox/vox', snap)
        formats.stage(self.payload, 'rpm', '0.1.8', 'arm64')
        spec = (self.root / 'vox.spec').read_text()
        self.assertIn('Version: 0.1.8', spec)
        self.assertIn('/usr/lib/vox', spec)

    def test_flatpak_ids_and_inputs_match(self):
        formats.stage(self.payload, 'flatpak', '0.2', 'amd64')
        app = formats.APP_ID
        manifest = json.loads((self.root / (app + '.json')).read_text())
        self.assertEqual(manifest['app-id'], app)
        self.assertTrue((self.payload / 'usr/bin' / manifest['command']).is_file())
        meta = ElementTree.parse(self.payload / 'usr/share/metainfo' / (app + '.metainfo.xml'))
        self.assertEqual(meta.findtext('id'), app)
        entry = self.desktop.with_name(meta.findtext('launchable')).read_text()
        self.assertIn('Icon=' + app, entry)
        self.assertTrue(self.icon.with_name(app + '.png').is_file())


if __name__ == '__main__':
    unittest.main()
