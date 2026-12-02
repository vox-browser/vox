#!/usr/bin/env python3
"""Stage Vox's Sokol texture transfers without changing the V checkout."""
import fcntl
import hashlib
import json
import os
from pathlib import Path
import tempfile


def patch_header(source, helper):
    start = '_SOKOL_PRIVATE bool _sg_v_mtl_transfer('
    end = '\n}\n#endif\n\n#if defined(_SOKOL_ANY_GL)'
    if source.count(start) != 1 or source.count(end, source.index(start)) != 1:
        raise RuntimeError('Unsupported Sokol Metal image-transfer implementation')
    first = source.index(start)
    last = source.index(end, first) + len('\n}')
    body = source[first:last]
    for token in ['_sg_v_mtl_flush()', '[cmd_buffer waitUntilCompleted]',
                  'copyFromTexture:tex', '_SG_OBJC_RELEASE(staging)']:
        if body.count(token) != 1:
            raise RuntimeError('Unsupported Sokol Metal transfer: ' + token)
    body = body.replace('_sg_v_mtl_transfer(', '_sg_v_mtl_transfer_separate(', 1)
    return source[:first] + body + '\n#include ' + json.dumps(str(helper.resolve())) + source[last:]


def patch_shader_compilation(source, helper):
    marker = '_SOKOL_PRIVATE id<MTLLibrary> _sg_mtl_library_from_bytecode('
    pair = ('        vs_lib = _sg_mtl_compile_library(desc->vs.source);\n'
            '        fs_lib = _sg_mtl_compile_library(desc->fs.source);')
    vertex = ('        vs_lib = _sg_mtl_compile_library(desc->vs.source);\n'
              '        if (nil == vs_lib) {')
    if source.count(marker) != 1 or source.count(pair) != 1 or source.count(vertex) != 1:
        raise RuntimeError('Unsupported Sokol Metal shader compiler')
    include = '#include ' + json.dumps(str(helper.resolve()))
    patched = source.replace(marker, include + '\n\n' + marker, 1).replace(
        pair, '        vox_gg_metal_compile_shader_sources(desc, &vs_lib, &fs_lib);', 1)
    return patched.replace(vertex, '        vs_lib = vox_gg_metal_compile_vertex_source(desc);\n'
                           '        if (nil == vs_lib) {', 1)


def patch_host_transfers(source, helper):
    queue = '    id<MTLCommandQueue> cmd_queue;'
    image = '\n    } mtl;\n} _sg_mtl_image_t;'
    setup = '_SOKOL_PRIVATE void _sg_mtl_setup_backend(const sg_desc* desc) {'
    release = '    _SG_OBJC_RELEASE(_sg.mtl.cmd_queue);'
    create = 'mtl_tex = [_sg.mtl.device newTextureWithDescriptor:mtl_desc];'
    commit = '        [_sg.mtl.cmd_buffer commit];'
    for old, new in [
        (queue, queue + '\n    bool vox_host_transfers, vox_frame_failed;\n'
         '    id<MTLCommandBuffer> vox_submitted[SG_NUM_INFLIGHT_FRAMES];'),
        (image, '\n        bool vox_host_transfer;' + image),
        (setup, '#include ' + json.dumps(str(helper.resolve())) + '\n\n' + setup),
        (release, '    vox_gg_metal_finish_frames();\n' + release),
        (create, 'mtl_tex = vox_gg_metal_make_texture(mtl_desc, img, desc->label);'),
        (commit, '        vox_gg_metal_track_frame();\n' + commit),
    ]:
        if source.count(old) != 1:
            raise RuntimeError('Unsupported Sokol Metal host transfer: ' + old)
        source = source.replace(old, new, 1)
    pass_start = source.index('_SOKOL_PRIVATE void _sg_mtl_begin_pass(const sg_pass* pass) {')
    begin = source.index('    if (nil == _sg.mtl.cmd_buffer) {', pass_start)
    end = source.index('\n\n    // if this is first pass in frame, get uniform buffer base pointer', begin)
    source = (source[:begin] + '    if (!vox_gg_metal_begin_frame_commands()) {\n'
              '        _sg.cur_pass.valid = false;\n        return;\n    }' + source[end:])
    shutdown = '    // wait for the last frame to finish\n'
    if source.count(shutdown) != 1:
        raise RuntimeError('Unsupported Sokol Metal shutdown')
    source = source.replace(shutdown, '    vox_gg_metal_submit_compute_only_frame();\n' + shutdown, 1)
    return patch_uniform_storage(source)


def patch_uniform_storage(source):
    storage = '    id<MTLBuffer> uniform_buffers[SG_NUM_INFLIGHT_FRAMES];'
    initial = 'newBufferWithLength:(NSUInteger)_sg.mtl.ub_size'
    bind = '_SOKOL_PRIVATE void _sg_mtl_bind_uniform_buffers(void) {'
    copy = '    uint8_t* dst = &_sg.mtl.cur_ub_base_ptr[_sg.mtl.cur_ub_offset];'
    replacements = [
        (storage, storage + '\n    bool vox_uniform_buffer_grew;'),
        (initial, 'newBufferWithLength:vox_gg_metal_initial_uniform_capacity((NSUInteger)_sg.mtl.ub_size)'),
        (bind, bind + '\n    _sg.mtl.vox_uniform_buffer_grew = false;'),
        (copy, '    if (!vox_gg_metal_reserve_uniforms(data->size)) return;\n' + copy),
    ]
    for stage in ('Vertex', 'Fragment'):
        offset = (f'[_sg.mtl.cmd_encoder set{stage}BufferOffset:(NSUInteger)_sg.mtl.cur_ub_offset '
                  'atIndex:(NSUInteger)ub_index];')
        buffer = (f'[_sg.mtl.cmd_encoder set{stage}Buffer:_sg.mtl.uniform_buffers[_sg.mtl.cur_frame_rotate_index] '
                  'offset:(NSUInteger)_sg.mtl.cur_ub_offset atIndex:(NSUInteger)ub_index];')
        name = stage.lower()
        offset_stat = f'_sg_stats_add(metal.uniforms.num_set_{name}_buffer_offset, 1);'
        buffer_stat = f'_sg_stats_add(metal.bindings.num_set_{name}_buffer, 1);'
        replacements.append((offset + '\n        ' + offset_stat,
                             'if (_sg.mtl.vox_uniform_buffer_grew) {\n            ' + buffer +
                             '\n            ' + buffer_stat + '\n        } else {\n            ' + offset +
                             '\n            ' + offset_stat + '\n        }'))
    for old, new in replacements:
        if source.count(old) != 1:
            raise RuntimeError('Unsupported Sokol Metal uniform storage: ' + old)
        source = source.replace(old, new, 1)
    return source


def patch_pipeline_compilation(source, helper):
    start = '_SOKOL_PRIVATE sg_resource_state _sg_mtl_create_pipeline('
    end = '_SOKOL_PRIVATE void _sg_mtl_discard_pipeline('
    if source.count(start) != 1 or source.count(end) != 1:
        raise RuntimeError('Unsupported Sokol Metal pipeline builder')
    first, last = source.index(start), source.index(end)
    body = source[first:last]
    render = body.index('    NSError* err = NULL;\n    id<MTLRenderPipelineState> mtl_rps = ')
    depth = body.index('    // depth-stencil-state', render)
    create_depth = body.index('    id<MTLDepthStencilState> mtl_dss = ', depth)
    include = '#include ' + json.dumps(str(helper.resolve()))
    replacement = (include + '\n\n' + body[:render] + body[depth:create_depth]
                   + '    return vox_gg_metal_create_pipeline_states(pip, rp_desc, ds_desc);\n}\n\n')
    patched = source[:first] + replacement + source[last:]
    marker = '_SOKOL_PRIVATE void _sg_init_pipeline('
    if patched.count(marker) != 1:
        raise RuntimeError('Missing Sokol pipeline initialization')
    patched = patched.replace(marker, '#ifndef VOX_GG_METAL_PIPELINE_PENDING\n'
                              '#define VOX_GG_METAL_PIPELINE_PENDING(pip) false\n#endif\n\n' + marker, 1)
    for separator, count in [('||', 1), (' || ', 2)]:
        condition = ('(pip->slot.state == SG_RESOURCESTATE_VALID)' + separator
                     + '(pip->slot.state == SG_RESOURCESTATE_FAILED)')
        assertion = f'SOKOL_ASSERT({condition});'
        if patched.count(assertion) != count:
            raise RuntimeError('Unsupported Sokol pipeline state assertion')
        patched = patched.replace(assertion,
                                  f'SOKOL_ASSERT({condition} || VOX_GG_METAL_PIPELINE_PENDING(pip));')
    return patched


def patch_d3d11_transfers(source, helper):
    patches = json.loads(Path(__file__).with_name('buildtools').joinpath('gg_patches.json').read_text())
    for operation in patches['prepare_sokol_d3d11_transfers']:
        old = operation['old']
        if source.count(old) != 1:
            raise RuntimeError('Unsupported Sokol D3D11 transfer implementation: ' + old)
        source = source.replace(old, operation['new'], 1)
    return source.replace('#include "native_gg_d3d11_transfer.h"',
                          '#include ' + json.dumps(str(helper.resolve())), 1)


def prepare_sokol_metal(modules, vlib, output_root=None, *, d3d11=False):
    repo = Path(__file__).resolve().parents[1]
    helper = repo / 'native/include/native_gg_metal_transfer.h'
    host_helper = repo / 'native/include/native_gg_metal_host_transfer.h'
    shader_helper = repo / 'native/include/native_gg_metal_shaders.h'
    pipeline_helper = repo / 'native/include/native_gg_metal_pipelines.h'
    source = vlib.parent / 'thirdparty/sokol/sokol_gfx.h'
    declaration = vlib / 'sokol/c/declaration.c.v'
    original = declaration.read_text()
    include = '#include "sokol_gfx.h"'
    if original.count(include) != 1:
        raise RuntimeError('Unsupported Sokol native include declaration')
    header = patch_shader_compilation(patch_header(source.read_text(), helper), shader_helper)
    header = patch_host_transfers(header, host_helper)
    header = patch_pipeline_compilation(header, pipeline_helper)
    helpers = [helper, host_helper, shader_helper, pipeline_helper]
    if d3d11:
        d3d11_helper = repo / 'native/include/native_gg_d3d11_transfer.h'
        header = patch_d3d11_transfers(header, d3d11_helper)
        helpers.append(d3d11_helper)
    digest = hashlib.sha256(Path(__file__).read_bytes())
    for data in [str(vlib.resolve()).encode(), header.encode(), original.encode(),
                 *(path.read_bytes() for path in helpers)]:
        digest.update(data)
    root = (output_root or repo / 'Build/v/native-gg-runtime') / digest.hexdigest()
    target = root / 'sokol_gfx.h'
    text = original.replace(include, '#include ' + json.dumps(str(target.resolve())))
    # Retain real cache directories; later module staging may write into them.
    from prepare_ui2 import link_directory_files
    root.parent.mkdir(parents=True, exist_ok=True)
    with (root.parent / (root.name + '.lock')).open('w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        files = {'sokol_gfx.h': header, 'declaration.c.v': text}
        if root.exists():
            if any(not (root / name).is_file() or (root / name).read_text() != value
                   for name, value in files.items()):
                raise RuntimeError('Modified staged Sokol runtime: ' + str(root))
        else:
            with tempfile.TemporaryDirectory(dir=root.parent) as temporary:
                stage = Path(temporary) / 'runtime'
                stage.mkdir()
                for name, value in files.items():
                    (stage / name).write_text(value)
                (stage / 'manifest.json').write_text(json.dumps({
                    'source': str(source.resolve()),
                    'source_sha256': hashlib.sha256(source.read_bytes()).hexdigest(),
                    'helpers': {str(path): hashlib.sha256(path.read_bytes()).hexdigest() for path in helpers},
                    'sha256': digest.hexdigest(),
                }, indent=2) + '\n')
                stage.rename(root)
        os.utime(root)
    link_directory_files(modules / 'sokol/c', vlib / 'sokol/c')
    staged = modules / 'sokol/c/declaration.c.v'
    staged.unlink()
    staged.symlink_to(root / 'declaration.c.v')
    return root
