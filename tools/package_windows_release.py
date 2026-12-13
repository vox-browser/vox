#!/usr/bin/env python3
"""Prepare JavaScriptCore and package a portable Windows x86-64 Vox release.

`webkit` downloads the pinned Playwright Windows WebKit build (see
tools/windows_webkit.json), verifies it and extracts it. `package` copies
Vox.exe, Mesa's WGL/GLES runtime and every non-system DLL they import into a
ZIP with deterministic entries. DLLs are resolved from the search directories
in order, so Mesa's libEGL/libGLESv2 always win over WebKit's ANGLE copies.
A DLL that is neither bundled nor a Windows system library fails the package.
"""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.request
import zipfile

TOOLS = Path(__file__).resolve().parent
WEBKIT_PIN = TOOLS / 'windows_webkit.json'
# Loaded beside Vox: Mesa's EGL/GLES for WebGL and its WGL driver/loader.
MESA_RUNTIME = ('libEGL.dll', 'libGLESv2.dll', 'libgallium_wgl.dll', 'opengl32.dll')
# Libraries every supported Windows installation provides. API sets
# (api-ms-win-*, ext-ms-*) are resolved by the loader and never shipped.
SYSTEM_DLLS = frozenset(name.lower() for name in '''
    advapi32.dll avrt.dll bcrypt.dll bcryptprimitives.dll cfgmgr32.dll comctl32.dll
    comdlg32.dll crypt32.dll d2d1.dll d3d11.dll d3d12.dll d3dcompiler_47.dll dbghelp.dll
    dcomp.dll dinput8.dll dnsapi.dll dsound.dll dwmapi.dll dwrite.dll dxgi.dll gdi32.dll
    gdiplus.dll hid.dll imm32.dll iphlpapi.dll kernel32.dll kernelbase.dll ksuser.dll
    mf.dll mfplat.dll mfreadwrite.dll msimg32.dll msvcrt.dll ncrypt.dll netapi32.dll
    normaliz.dll ntdll.dll ole32.dll oleaut32.dll powrprof.dll propsys.dll psapi.dll
    rpcrt4.dll secur32.dll setupapi.dll shcore.dll shell32.dll shlwapi.dll ucrtbase.dll
    user32.dll userenv.dll uxtheme.dll version.dll winhttp.dll wininet.dll winmm.dll
    winspool.drv wintrust.dll wldap32.dll ws2_32.dll wsock32.dll xinput1_4.dll
'''.split())


def sha256(path):
    digest = hashlib.sha256()
    with Path(path).open('rb') as file:
        for chunk in iter(lambda: file.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def is_system_dll(name, system_dirs=()):
    lower = name.lower()
    if lower.startswith(('api-ms-win-', 'ext-ms-')) or lower in SYSTEM_DLLS:
        return True
    return any((Path(directory) / name).is_file() for directory in system_dirs)


def pe_imports(path, objdump):
    output = subprocess.check_output([objdump, '-p', str(path)], text=True,
                                     stderr=subprocess.STDOUT)
    if 'pei-x86-64' not in output:
        raise SystemExit('%s is not a Windows x86-64 executable or DLL' % path)
    return re.findall(r'^\s*DLL Name:\s*(\S+)\s*$', output, re.MULTILINE)


def resolve_runtime(seeds, search_dirs, objdump, system_dirs=()):
    """Return {lowercase DLL name: path} for every non-system DLL the seeds import.

    `seeds` maps file names to paths that are always packaged; each listed
    search directory is consulted in order for imported DLLs.
    """
    indexes = []
    for directory in search_dirs:
        directory = Path(directory)
        indexes.append({entry.name.lower(): entry for entry in directory.iterdir()
                        if entry.is_file()} if directory.is_dir() else {})
    files = {name.lower(): Path(path) for name, path in seeds.items()}
    pending = list(files.values())
    missing = {}
    while pending:
        current = pending.pop()
        for imported in pe_imports(current, objdump):
            lower = imported.lower()
            if lower in files:
                continue
            found = next((index[lower] for index in indexes if lower in index), None)
            if found:
                files[lower] = found
                pending.append(found)
            elif not is_system_dll(imported, system_dirs):
                missing.setdefault(imported, set()).add(current.name)
    if missing:
        raise SystemExit('Unresolved Windows DLL imports: ' + '; '.join(
            '%s (needed by %s)' % (name, ', '.join(sorted(users)))
            for name, users in sorted(missing.items())))
    return files


def write_zip(archive, prefix, files):
    """Write `files` ({name: path}) under `prefix/` with fixed timestamps."""
    temporary = archive.with_name(archive.name + '.tmp')
    with zipfile.ZipFile(temporary, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as output:
        for name in sorted(files, key=str.lower):
            info = zipfile.ZipInfo(prefix + '/' + name, date_time=(1980, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            with Path(files[name]).open('rb') as source, output.open(info, 'w') as target:
                shutil.copyfileobj(source, target, 1024 * 1024)
    temporary.replace(archive)


def package(args):
    executable = args.executable.resolve()
    if executable.read_bytes()[:2] != b'MZ':
        raise SystemExit('%s is not a Windows executable' % executable)
    mesa, webkit = args.mesa.resolve(), args.webkit.resolve()
    seeds = {'Vox.exe': executable, 'JavaScriptCore.dll': webkit / 'JavaScriptCore.dll'}
    for name in MESA_RUNTIME:
        seeds[name] = mesa / name
    for name, path in seeds.items():
        if not path.is_file():
            raise SystemExit('Missing release input %s: %s' % (name, path))
    system_dirs = args.system_dir or ([Path(os.environ.get('SystemRoot', r'C:\Windows'), 'System32')]
                                      if os.name == 'nt' else [])
    # Mesa first: WebKit ships ANGLE's libEGL/libGLESv2, which Vox must not load.
    search = [mesa, *args.search_dir, webkit]
    files = resolve_runtime(seeds, search, args.objdump, system_dirs)
    for name in ('libegl.dll', 'libglesv2.dll'):
        if files[name].parent != mesa:
            raise SystemExit('%s must come from Mesa, not %s' % (name, files[name]))
    packaged = {path.name if lower != 'vox.exe' else 'Vox.exe': path
                for lower, path in files.items()}
    prefix = 'Vox-%s-windows-x64' % args.version
    args.output_dir.mkdir(parents=True, exist_ok=True)
    archive = args.output_dir / (prefix + '.zip')
    write_zip(archive, prefix, packaged)
    manifest = dict(version=args.version, archive=archive.name, sha256=sha256(archive),
                    files={name: dict(sha256=sha256(path), source=str(path))
                           for name, path in sorted(packaged.items(), key=lambda item: item[0].lower())})
    archive.with_name(archive.name + '.json').write_text(json.dumps(manifest, indent=2) + '\n')
    print('Packaged %d files into %s (SHA-256 %s)' % (len(packaged), archive, manifest['sha256']))


def download(urls, target, expected):
    errors = []
    for url in urls:
        staged = target.with_name(target.name + '.download')
        try:
            with urllib.request.urlopen(url, timeout=300) as response, staged.open('wb') as output:
                shutil.copyfileobj(response, output, 1024 * 1024)
        except OSError as error:
            errors.append('%s: %s' % (url, error))
            continue
        actual = sha256(staged)
        if actual != expected:
            staged.unlink()
            errors.append('%s: SHA-256 %s, expected %s' % (url, actual, expected))
            continue
        staged.replace(target)
        return
    raise SystemExit('Could not download a verified %s:\n  %s' % (target.name, '\n  '.join(errors)))


def webkit(args):
    pin = json.loads(WEBKIT_PIN.read_text())
    output = args.output.resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    archive = output.parent / ('webkit-%s-%s' % (pin['revision'], pin['archive']))
    if not archive.is_file() or sha256(archive) != pin['sha256']:
        download(['%s/builds/webkit/%s/%s' % (mirror, pin['revision'], pin['archive'])
                  for mirror in pin['mirrors']], archive, pin['sha256'])
    # Re-extract into an empty directory so no earlier file survives verification.
    staged = output.with_name(output.name + '.extract')
    for directory in (staged, output):
        if directory.exists():
            shutil.rmtree(directory)
    with zipfile.ZipFile(archive) as source:
        for member in source.infolist():
            name = Path(member.filename)
            if name.is_absolute() or '..' in name.parts:
                raise SystemExit('Unsafe WebKit archive entry: ' + member.filename)
        source.extractall(staged)
    library = staged / 'JavaScriptCore.dll'
    if not library.is_file() or sha256(library) != pin['javascriptcore_sha256']:
        raise SystemExit('WebKit revision %s does not contain the pinned JavaScriptCore.dll'
                         % pin['revision'])
    staged.rename(output)
    library = output / 'JavaScriptCore.dll'
    print('Prepared WebKit %s JavaScriptCore: %s' % (pin['revision'], library))


def installer(archive):
    """Embed the exact portable runtime, with no install-time ZIP dependency."""
    manifest = json.loads(archive.with_name(archive.name + '.json').read_text())
    version = manifest['version']
    prefix = f'Vox-{version}-windows-x64'
    if (not re.fullmatch(r'[0-9A-Za-z][0-9A-Za-z.+-]*', version)
            or archive.name != prefix + '.zip' or sha256(archive) != manifest['sha256']):
        raise SystemExit('Portable package identity mismatch')
    with tempfile.TemporaryDirectory(dir=archive.parent) as directory:
        stage = Path(directory)
        names = set()
        with zipfile.ZipFile(archive) as source:
            for member in source.infolist():
                name = member.filename.removeprefix(prefix + '/')
                if (not re.fullmatch(r'(?i:Vox\.exe|[\w.+-]+\.dll)', name)
                        or member.filename != prefix + '/' + name or name.lower() in names):
                    raise SystemExit('Invalid installer input: ' + member.filename)
                names.add(name.lower())
                path = stage / name
                with source.open(member) as src, path.open('xb') as dst:
                    shutil.copyfileobj(src, dst)
                if sha256(path) != manifest['files'][name]['sha256']:
                    raise SystemExit('File identity mismatch: ' + name)
        if 'vox.exe' not in names or len(names) != len(manifest['files']):
            raise SystemExit('Incomplete portable runtime')
        files = sorted(manifest['files'])
        (stage / 'install.nsh').write_text(''.join(f'File "{name}"\n' for name in files))
        (stage / 'uninstall.nsh').write_text(''.join(f'Delete "$INSTDIR\\{name}"\n' for name in files))
        shutil.copyfile(TOOLS.parent / 'packaging/windows/vox.nsi', stage / 'vox.nsi')
        subprocess.run(['makensis', '-DAPPVERSION=' + version, 'vox.nsi'], cwd=stage, check=True)
        setup = stage / f'Vox-{version}-setup.exe'
        setup.replace(archive.parent / setup.name)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest='command', required=True)
    fetch = commands.add_parser('webkit', help='download and extract the pinned Windows WebKit')
    fetch.add_argument('--output', type=Path, required=True)
    build = commands.add_parser('package', help='package Vox.exe and its runtime DLLs')
    build.add_argument('--executable', type=Path, required=True)
    build.add_argument('--version', required=True)
    build.add_argument('--webkit', type=Path, required=True,
                       help='extracted WebKit directory containing JavaScriptCore.dll')
    build.add_argument('--mesa', type=Path, required=True,
                       help='Mesa release-mingw/x64 runtime directory')
    build.add_argument('--search-dir', type=Path, action='append', default=[],
                       help='MinGW runtime DLL directory, such as $MINGW_PREFIX/bin')
    build.add_argument('--system-dir', type=Path, action='append', default=[],
                       help='Windows system DLL directory (default: System32 on Windows)')
    build.add_argument('--objdump', default=os.environ.get('OBJDUMP', 'objdump'))
    build.add_argument('--output-dir', type=Path, required=True)
    setup = commands.add_parser('installer', help='build a self-contained per-user NSIS installer')
    setup.add_argument('archive', type=Path)
    args = parser.parse_args(argv)
    if args.command == 'webkit':
        webkit(args)
    elif args.command == 'installer':
        installer(args.archive)
    else:
        if not re.fullmatch(r'[0-9A-Za-z][0-9A-Za-z.+-]*', args.version):
            parser.error('Invalid release version: ' + args.version)
        package(args)


if __name__ == '__main__':
    sys.exit(main())
