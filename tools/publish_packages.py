"""Attach validated Actions packages to the matching Vox release without replacing assets."""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess


# Artifact directory, package name, manifest checksum key.
TARGETS = (
    ('macos', 'Vox-{}-macos-arm64.dmg', 'dmg_sha256'),
    ('arch', 'vox-{}-1-x86_64.pkg.tar.zst', 'package_sha256'),
    ('debian-amd64', 'Vox-{}-amd64.deb', 'deb_sha256'),
    ('debian-arm64', 'Vox-{}-arm64.deb', 'deb_sha256'),
)


def gh(*args):
    return subprocess.check_output(['gh', *args], text=True).strip()


def verify(path, key, version, commit):
    manifest = json.loads(path.with_name(path.name + '.json').read_text())
    build = manifest['source_build']
    if manifest['version'] != version or build['exit'] != 0:
        raise RuntimeError(f'Wrong version or unsuccessful build for {path.name}')
    for state in (build['inputs'], build['verified_inputs']):
        if state['head'] != commit or state['dirty'] is not False:
            raise RuntimeError(f'Wrong or dirty checkout for {path.name}')
    with path.open('rb') as stream:
        digest = hashlib.file_digest(stream, 'sha256').hexdigest()
    if digest != manifest[key]:
        raise RuntimeError(f'Checksum mismatch for {path.name}')
    return 'sha256:' + digest


def assets(tag):
    data = gh('release', 'view', tag, '--json', 'assets')
    return {item['name']: item['digest'] for item in json.loads(data)['assets']}


def publish(root, tag, commit):
    if not re.fullmatch(r'v?[0-9]+\.[0-9]+\.[0-9]+', tag):
        raise ValueError('Expected a Vox version tag')
    version = tag.removeprefix('v')
    if gh('api', f'repos/{{owner}}/{{repo}}/commits/refs/tags/{tag}', '--jq', '.sha') != commit:
        raise RuntimeError('Release tag moved after checkout')
    packages = {}
    missing = []
    for target, template, key in TARGETS:
        path = root / ('publish-' + target) / template.format(version)
        if path.is_file():
            packages[path] = verify(path, key, version, commit)
        else:
            missing.append(path.name)
    if not packages:
        raise RuntimeError('No validated packages to publish')
    try:
        existing = assets(tag)
    except subprocess.CalledProcessError:
        # Windows can create the same release concurrently. Re-read after either outcome.
        try:
            gh('release', 'create', tag, '--verify-tag', '--title', tag,
               '--notes', f'Vox {version} built from {commit}.')
        except subprocess.CalledProcessError:
            pass
        existing = assets(tag)
    for path, digest in packages.items():
        if path.name in existing:
            # deploy.vsh can already have published a signed DMG. A rebuild need
            # not be byte-identical. Never replace an existing release asset.
            print(f'Keeping existing {path.name} ({existing[path.name]})')
            continue
        gh('release', 'upload', tag, str(path))
        if assets(tag).get(path.name) != digest:
            raise RuntimeError(f'Uploaded checksum mismatch for {path.name}')
        print(f'Published {path.name} ({digest})')
    if missing:
        raise RuntimeError('Missing build artifacts: ' + ', '.join(missing))


if __name__ == '__main__':
    publish(Path('packages'), os.environ['RELEASE_TAG'], os.environ['RELEASE_COMMIT'])
