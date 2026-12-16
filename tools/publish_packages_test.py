import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import publish_packages as release


class PublishTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.commit = 'a' * 40
        self.remote = {}
        self.uploads = []
        self.paths = []
        for target, template, key in release.TARGETS:
            path = self.root / ('publish-' + target) / template.format('0.1.9')
            path.parent.mkdir()
            path.write_bytes(target.encode())
            state = dict(head=self.commit, dirty=False)
            manifest = dict(version='0.1.9', source_build=dict(
                exit=0, inputs=state, verified_inputs=state))
            manifest[key] = hashlib.sha256(path.read_bytes()).hexdigest()
            Path(str(path) + '.json').write_text(json.dumps(manifest))
            self.paths.append(path)
        mock = patch.object(release, 'gh', side_effect=self.gh)
        self.gh_mock = mock.start()
        self.addCleanup(mock.stop)

    def gh(self, *args):
        if args[0] == 'api':
            return self.commit
        if args[1] == 'view':
            if self.remote is None:
                raise subprocess.CalledProcessError(1, args)
            return json.dumps(dict(assets=[dict(name=n, digest=d) for n, d in self.remote.items()]))
        if args[1] == 'create':
            self.assertIn('--verify-tag', args)
            self.remote = {'windows.zip': 'existing'}
            raise subprocess.CalledProcessError(1, args)  # Windows won the race.
        self.assertEqual(args[1], 'upload')
        path = Path(args[3])
        self.uploads.append(path)
        self.remote[path.name] = 'sha256:' + hashlib.sha256(path.read_bytes()).hexdigest()

    def test_concurrent_creation_and_repeat_publish_preserve_existing_assets(self):
        self.remote = None
        release.publish(self.root, 'v0.1.9', self.commit)
        release.publish(self.root, 'v0.1.9', self.commit)
        self.assertEqual(self.uploads, self.paths)
        self.assertEqual(self.remote['windows.zip'], 'existing')

    def test_partial_build_publishes_successes_and_reports_failure(self):
        self.paths[1].unlink()
        with self.assertRaisesRegex(RuntimeError, 'pkg.tar.zst'):
            release.publish(self.root, '0.1.9', self.commit)
        self.assertEqual(len(self.uploads), 3)

    def test_reject_moved_tag_and_modified_package_before_upload(self):
        with self.assertRaisesRegex(RuntimeError, 'moved'):
            release.publish(self.root, '0.1.9', 'b' * 40)
        self.paths[-1].write_bytes(b'changed')
        with self.assertRaisesRegex(RuntimeError, 'Checksum'):
            release.publish(self.root, '0.1.9', self.commit)
        self.assertFalse(self.uploads)

    def test_reject_dirty_build_and_wrong_remote_digest(self):
        self.assertRaisesRegex(RuntimeError, 'dirty', release.verify, self.paths[0],
                               'dmg_sha256', '0.1.9', 'b' * 40)
        with patch.object(release, 'assets', return_value={}):
            with self.assertRaisesRegex(RuntimeError, 'Uploaded checksum'):
                release.publish(self.root, '0.1.9', self.commit)


if __name__ == '__main__':
    unittest.main()
