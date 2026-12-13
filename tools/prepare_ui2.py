#!/usr/bin/env python3
"""Use the current upstream V UI checkout and prepare compiler compatibility modules."""

import argparse
import os
import re
import json
from pathlib import Path
import shutil
import sys


def write_if_changed(path, text):
    if not path.is_file() or path.read_text() != text:
        path.write_text(text)


def link_to(path, source):
    if path.is_symlink():
        if path.resolve() == source.resolve():
            return
        path.unlink()
    elif path.is_dir():
        raise RuntimeError('Refusing to replace a directory with a module link: ' + str(path))
    elif path.exists():
        path.unlink()
    path.symlink_to(source, target_is_directory=source.is_dir())


def link_directory_files(path, source):
    """Keep cache directories real so later module staging cannot edit vlib."""
    if path.is_symlink() or path.is_file():
        path.unlink()
    path.mkdir(parents=True, exist_ok=True)
    for entry in source.iterdir():
        if entry.is_dir():
            link_directory_files(path / entry.name, entry)
        else:
            link_to(path / entry.name, entry)


GG_IMAGE_SAMPLER_MODULE = 'vox_image_samplers.v'


def patch_gg_image_samplers(name, source):
    def replace_once(text, old, new):
        if text.count(old) != 1:
            raise RuntimeError(f'Unsupported GG sampler source in {name}: expected one {old!r}')
        return text.replace(old, new, 1)

    if name == 'gg.c.v':
        shutdown = '\tgfx.shutdown()\n'
        return replace_once(source, shutdown, shutdown + '\tvox_reset_image_samplers()\n')
    if name != 'image.c.v':
        return source
    upload = '\timg.ssmp = gfx.make_sampler(&smp_desc)\n'
    ready = '\timg.simg_ok = true\n'
    finish = '\timg.vox_finish_image_upload(&smp_desc)\n'
    source = replace_once(source, upload + '\n' + ready, finish)
    source = replace_once(source, upload + ready, finish)
    source = replace_once(source, 'gfx.destroy_sampler(image.ssmp)',
                          'vox_destroy_image_sampler(image.ssmp)')
    return replace_once(source, 'if buf == unsafe { nil } {',
                        'if !img.simg_ok || buf == unsafe { nil } {')


def stage_gg_image_sampler_helper(target):
    (target / 'vox_linux_image_samplers.v').unlink(missing_ok=True)
    helper = target / GG_IMAGE_SAMPLER_MODULE
    if helper.is_symlink():
        helper.unlink()
    source = Path(__file__).with_name('ui2') / 'gg_image_samplers.v'
    write_if_changed(helper, source.read_text())


def prepare_gg_gradient(modules, vlib):
    """Keep FastC's map-string arithmetic separate from its method receiver."""
    source = vlib / 'gg'
    gradient = source / 'canvas/gpu_gradient.v'
    if not gradient.is_file():
        return
    original = "(snippets['bodies_tile'] + snippets['body_colorize_${stops}']).replace('_skTemp',"
    text = gradient.read_text()
    if original in text:
        text = text.replace('bodies_tile := ' + original,
                            "tile_source := snippets['bodies_tile'] + snippets['body_colorize_${stops}']\n"
                            "\tbodies_tile := tile_source.replace('_skTemp',")
    target = modules / 'gg'
    target.mkdir(exist_ok=True)
    image_samplers = (source / 'image.c.v').is_file()
    for entry in source.iterdir():
        if entry.name == 'canvas':
            continue
        output = target / entry.name
        if entry.is_dir():
            link_directory_files(output, entry)
        elif image_samplers and entry.name in {'image.c.v', 'gg.c.v'}:
            if output.is_symlink():
                output.unlink()
            write_if_changed(output, patch_gg_image_samplers(entry.name, entry.read_text()))
        else:
            link_to(output, entry)
    if image_samplers:
        stage_gg_image_sampler_helper(target)
    canvas = target / 'canvas'
    canvas.mkdir(exist_ok=True)
    for entry in (source / 'canvas').iterdir():
        if entry.name == gradient.name:
            if (canvas / entry.name).is_symlink():
                (canvas / entry.name).unlink()
            write_if_changed(canvas / entry.name, text)
        elif entry.is_file() and entry.suffix == '.v' and 'fn C.' in entry.read_text():
            # Native canvas helpers must be exported by FastC's native bridge.
            # Keep Apple's headers and paired sin/cos in that native owner.
            if (canvas / entry.name).is_symlink():
                (canvas / entry.name).unlink()
            def native_include(match):
                name = match[1]
                if 'darwin' not in name and name != 'path_math.h':
                    return match[0]
                wrapper = 'vox_' + Path(name).stem + '.m'
                header = (source / 'canvas' / name).resolve()
                if not header.is_file():
                    raise RuntimeError('Missing GG native helper: ' + str(header))
                write_if_changed(canvas / wrapper, '#include "' + str(header) + '"\n')
                return '#include "@DIR/' + wrapper + '"'
            context = re.sub(r'#include "@DIR/([^"\n]+\.h)"', native_include, entry.read_text())
            write_if_changed(canvas / entry.name, context)
        elif entry.is_dir():
            link_directory_files(canvas / entry.name, entry)
        else:
            link_to(canvas / entry.name, entry)

    if (canvas / 'gpu_layer.v').is_file():
        from prepare_gg_shadow import prepare as prepare_shadow
        prepare_shadow(canvas)
        from prepare_gg_image import prepare as prepare_image
        prepare_image(canvas)

        document_image = Path(__file__).parent / 'ui2/gg_document_image.v'
        stage_gg_helper(canvas, 'document_image.v', document_image.read_text())
        document_clip = Path(__file__).parent / 'ui2/gg_document_clip.v'
        stage_gg_helper(canvas, 'document_clip.v', document_clip.read_text())
        stage_document_surface(canvas)


def stage_gg_helper(canvas, name, text):
    """Replace GG's same-named file; drop the vox_ copy of earlier staging."""
    legacy = canvas / ('vox_' + name)
    if legacy.is_symlink() or legacy.exists():
        legacy.unlink()
    target = canvas / name
    if target.is_symlink():
        target.unlink()
    write_if_changed(target, text)


def stage_document_surface(canvas, windows=True):
    tools = Path(__file__).parent
    if not (canvas / 'gpu_context.v').is_file():
        return
    names = ['document_surface.v']
    from prepare_gg_shadow import replace_once
    patches = json.loads((tools / 'buildtools/gg_patches.json').read_text())
    groups = ['prepare_gg_document_gradient_hole', 'prepare_gg_conical_gradient',
              'prepare_gg_gl_msaa_resolve', 'prepare_gg_discard_attachments']
    if windows:
        groups.extend(('prepare_gg_gl_image', 'prepare_gg_windows_canvas', 'prepare_gg_d3d11_canvas'))
        names.extend(('window_gpu_windows.c.v', 'd3d11_canvas_windows.v', 'd3d11_canvas_rrect_windows.v'))
    for group in groups:
        for operation in patches[group]:
            path = canvas / operation['file']
            source = path.read_text()
            if operation['new'] not in source:
                if path.is_symlink():
                    path.unlink()
                write_if_changed(path, replace_once(source, operation['old'], operation['new']))
    for name in names:
        stage_gg_helper(canvas, name, (tools / 'ui2' / ('gg_' + name)).read_text())


def prepare_ui2_source(source, target):
    """Link the installed V UI checkout directly, without pinning or copying it."""
    source = Path(source).resolve()
    if not all((source / name).is_file() for name in ('v.mod', 'core/ui.v', 'core/embedding.v')):
        raise RuntimeError('The V UI module is missing its embedding API. Install or update '
                           'the latest V UI with v install ui / v up ui, or set UI2_SOURCE_DIR '
                           'to your current V UI checkout.')
    target.parent.mkdir(parents=True, exist_ok=True)
    link_to(target, source)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('compiler', nargs='?', help='V compiler used for compatibility modules')
    args = parser.parse_args()
    repo = Path(__file__).resolve().parent.parent
    modules = Path(os.environ.get('VMODULES', str(Path.home() / '.vmodules')))
    source = Path(os.environ.get('UI2_SOURCE_DIR', str(modules / 'ui'))).resolve()
    platform_dir = 'linux' if sys.platform.startswith('linux') else 'windows' if os.name == 'nt' else 'v'
    target = repo / 'Build' / platform_dir / 'modules'
    target.mkdir(parents=True, exist_ok=True)
    prepare_ui2_source(source, target / 'ui')
    compiler_name = args.compiler or os.environ.get(
        'V_BIN', shutil.which('v') or str(Path.home() / 'code/v/v'))
    compiler = Path(compiler_name).resolve()
    vlib = (compiler.parent / 'vlib').resolve()
    prepare_gg_gradient(target, vlib)
    if sys.platform == 'darwin':
        from prepare_gg_metal import prepare_sokol_metal
        prepare_sokol_metal(target, vlib, d3d11=True)
        macos_source = vlib / 'macos'
        if not (macos_source / 'objc_bridge.h').is_file():
            raise SystemExit('V UI requires a current V checkout with vlib/macos.')
        macos = target / 'macos'
        if macos.is_dir() and not macos.is_symlink():
            shutil.rmtree(macos)
        link_to(macos, macos_source)
    print(target)


if __name__ == '__main__':
    try:
        main()
    except (RuntimeError, OSError) as error:
        raise SystemExit(str(error))
