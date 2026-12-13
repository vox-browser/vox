#!/usr/bin/env python3
"""Derive Linux artifacts from a validated Vox Debian release and its receipt."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tarfile
import tempfile

from build_linux_release_ci import verify_package_manifest

PACKAGING = Path(__file__).resolve().parents[1] / 'packaging'
APP_ID = 'org.vox_browser.vox'
ARCHES = {'amd64': 'x86_64', 'arm64': 'aarch64'}


def sha256(path):
    digest = hashlib.sha256()
    with path.open('rb') as src:
        for chunk in iter(lambda: src.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def stage(payload, kind, version, arch):
    """Keep the executable beside libVoxAVIF, including on process-tab launches."""
    work = payload.parent
    desktop = payload / 'usr/share/applications/vox.desktop'
    icon = payload / 'usr/share/icons/hicolor/1024x1024/apps/vox.png'
    if (payload / 'usr/bin/vox').readlink() != Path('../lib/vox/vox'):
        raise ValueError('Unexpected Vox launcher')
    if kind == 'appimage':
        shutil.copy2(PACKAGING / 'appimage/AppRun', payload / 'AppRun')
        shutil.copyfile(desktop, payload / 'vox.desktop')
        shutil.copyfile(icon, payload / 'vox.png')
    elif kind == 'flatpak':
        meta = payload / 'usr/share/metainfo'
        meta.mkdir(exist_ok=True)
        shutil.copy(PACKAGING / f'flatpak/{APP_ID}.metainfo.xml', meta)
        desktop.with_name(APP_ID + '.desktop').write_text(
            desktop.read_text().replace('Icon=vox\n', f'Icon={APP_ID}\n'))
        desktop.unlink()
        icon.rename(icon.with_name(APP_ID + '.png'))
        shutil.copy(PACKAGING / f'flatpak/{APP_ID}.json', work)
    elif kind == 'snap':
        meta = payload / 'meta'
        (meta / 'gui').mkdir(parents=True)
        shutil.copyfile(icon, meta / 'gui/icon.png')
        (meta / 'gui/vox.desktop').write_text(
            desktop.read_text().replace('Icon=vox\n', 'Icon=${SNAP}/meta/gui/icon.png\n'))
        spec = (PACKAGING / 'snap/snap.yaml').read_text()
        (meta / 'snap.yaml').write_text(spec.replace('@VERSION@', version).replace('@ARCH@', arch))
    elif kind == 'rpm':
        spec = (PACKAGING / 'rpm/vox.spec').read_text()
        (work / 'vox.spec').write_text(spec.replace('@VERSION@', version))


def package(deb, kind, commit):
    deb = deb.resolve()
    receipt = json.loads(deb.with_suffix('.deb.json').read_text())
    arch, version = receipt['architecture'], receipt['version']
    if arch not in ARCHES or not re.fullmatch(r'\d+(?:\.\d+)+', version):
        raise ValueError('Invalid Linux release architecture or version')
    verify_package_manifest(receipt, commit, arch)
    if sha256(deb) != receipt['deb_sha256']:
        raise ValueError('Debian archive differs from the verified release')
    name = f'Vox-{version}-linux-{ARCHES[arch]}'
    ext = {'tar': 'tar.gz', 'appimage': 'AppImage'}.get(kind, kind)
    with tempfile.TemporaryDirectory(dir=deb.parent) as directory:
        work = Path(directory)
        payload = work / 'payload'
        output = work / f'{name}.{ext}'
        subprocess.run(['dpkg-deb', '--extract', deb, payload], check=True)
        binary = payload / 'usr/lib/vox/vox'
        if sha256(binary) != receipt['packaged_executable_sha256']:
            raise ValueError('Unexpected Linux executable')
        stage(payload, kind, version, arch)
        if kind == 'tar':
            with tarfile.open(output, 'w:gz') as tar:
                tar.add(payload / 'usr', arcname=name + '/usr')
                tar.add(PACKAGING / 'appimage/AppRun', arcname=name + '/vox')
                deps = work / 'dependencies.txt'
                deps.write_text(receipt['dependencies'] + '\n')
                tar.add(deps, arcname=name + '/dependencies.txt')
        elif kind == 'appimage':
            subprocess.run(['appimagetool', payload, output], check=True,
                           env=dict(os.environ, ARCH=ARCHES[arch], VERSION=version))
        elif kind == 'rpm':
            subprocess.run(['rpmbuild', '-bb', '--target', ARCHES[arch], '--define',
                            f'_topdir {work}', '--define', f'_sourcedir {payload}',
                            work / 'vox.spec'], check=True)
            rpm, = (work / 'RPMS').glob('*/vox-*.rpm')
            rpm.rename(output)
        elif kind == 'snap':
            subprocess.run(['snap', 'pack', payload, work, '--filename=' + output.name], check=True)
        elif kind == 'flatpak':
            subprocess.run(['flatpak-builder', '--repo=repo', 'build', APP_ID + '.json'],
                           cwd=work, check=True)
            subprocess.run(['flatpak', 'build-bundle', 'repo', output, APP_ID], cwd=work, check=True)
        if sha256(deb) != receipt['deb_sha256'] or sha256(binary) != receipt['packaged_executable_sha256']:
            raise ValueError('Release inputs changed')
        if not output.stat().st_size:
            raise ValueError('Empty package')
        result = deb.parent / output.name
        output.replace(result)
        result.with_name(result.name + '.sha256').write_text(sha256(result) + '  ' + result.name + '\n')
        return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('deb', type=Path)
    parser.add_argument('--expected-commit', required=True)
    parser.add_argument('--format', choices=['tar', 'appimage', 'flatpak', 'snap', 'rpm'], default='tar')
    args = parser.parse_args()
    print(package(args.deb, args.format, args.expected_commit))
