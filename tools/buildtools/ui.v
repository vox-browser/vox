module buildtools

import os
import json2 as json
import time

// GG includes these patches since vlang/v gained the document canvas, formatted
// by vfmt. Accept a replacement whose text differs only in whitespace.
fn gg_patch_applied(source string, replacement string) bool {
	if source.contains(replacement) { return true }
	return without_whitespace(source).contains(without_whitespace(replacement))
}

fn gg_contains(source string, marker string) bool {
	return gg_patch_applied(source, marker)
}

fn without_whitespace(text string) string {
	mut bytes := []u8{cap: text.len}
	for c in text {
		if !c.is_space() { bytes << c }
	}
	return bytes.bytestr()
}

// Write the current Vox helper over the same-named file of the source canvas.
// Earlier staging added it beside GG with a vox_ prefix; remove that copy so
// a staged module never defines the helper twice.
fn stage_gg_helper(canvas string, name string, text string) ! {
	remove(join(canvas, 'vox_' + name))!
	write_changed(join(canvas, name), text)!
}

// Newer V ships the Metal floating alpha-mask draw in gg.canvas itself
// (shadow_mask_darwin.c.v). Stage Vox's copy only for a canvas without it.
fn stage_gg_float_alpha_mask(canvas string) ! {
	staged := 'float_alpha_mask.v'
	for entry in listing(canvas)! {
		name := os.file_name(entry)
		if name == staged || name == 'vox_' + staged || !name.ends_with('.v') { continue }
		if read(entry)!.contains(') draw_float_alpha_mask_texture(') {
			remove(join(canvas, staged))!
			remove(join(canvas, 'vox_' + staged))!
			return
		}
	}
	stage_gg_helper(canvas, staged, read(join(root_dir(), 'tools/ui2/gg_float_alpha_mask.v'))!)!
}

fn gg_patches(canvas string, name string) ! {
	all := json.parse($embed_file('gg_patches.json').to_string())!.as_map()
	for operation in (all[name] or { json.Null{} }).as_array() {
		row := operation.as_map()
		path := join(canvas, (row['file'] or { json.Null{} }).str())
		write_changed(path, replace_once(read(path)!, (row['old'] or { json.Null{} }).str(), (row['new'] or { json.Null{} }).str())!)!
	}
}

// A shader may contain only some coordinate patches after staging stops.
// Repair each operation independently before accepting its completion marker.
fn gg_repair_patches(canvas string, name string) ! {
	all := json.parse($embed_file('gg_patches.json').to_string())!.as_map()
	for operation in (all[name] or { json.Null{} }).as_array() {
		row := operation.as_map()
		path := join(canvas, (row['file'] or { json.Null{} }).str())
		replacement := (row['new'] or { json.Null{} }).str()
		source := read(path)!
		if gg_patch_applied(source, replacement) { continue }
		write_changed(path, replace_once(source, (row['old'] or { json.Null{} }).str(), replacement)!)!
	}
}

fn prepare_gg_canvas(canvas string) ! {
	layer := join(canvas, 'gpu_layer.v')
	if !os.is_file(layer) { return }
	if !gg_contains(read(layer)!, 'mask_color') {
		gg_patches(canvas, 'prepare_gg_shadow')!
		path := join(canvas, 'shaders/paint_snippets.metal')
		text := read(path)!
		marker := '// @@ main_image\n'
		if text.count(marker) != 1 || !text.all_after(marker).trim_space().ends_with('float4 outColor_1 = _10_sk_csxform_prealpha;') {
			return error('Unsupported GG image shader tail')
		}
		write_changed(path, text.all_before(marker) + marker + snippet('gg_image_shader'))!
	}
	if !gg_contains(read(layer)!, 'document_linear_filter') { gg_patches(canvas, 'prepare_gg_image')! }
	image_helper := read(join(root_dir(), 'tools/ui2/gg_document_image.v'))!
	if image_helper.contains('struct DocumentImageColorTransform') && !gg_contains(read(layer)!, 'color_transform') {
		gg_patches(canvas, 'prepare_gg_gamma')!
	}
	if image_helper.contains('yuv_rec601_limited') && !gg_contains(read(layer)!, 'document_image_yuv_upload_supported') {
		gg_patches(canvas, 'prepare_gg_yuv')!
	}
    if image_helper.contains('yuv420_atlas') {
        if !gg_contains(read(layer)!, 'out << if u.color_transform.yuv420_atlas {') {
            gg_patches(canvas, 'prepare_gg_yuv_atlas_uniform')!
        }
        if !gg_contains(read(layer)!, 'fn document_image_yuv_atlas_upload_supported()') {
            gg_patches(canvas, 'prepare_gg_yuv_atlas_support')!
        }
        if !gg_contains(read(join(canvas, 'shaders/paint_snippets.metal'))!, 'gammaParameters_7.z > 0.0f') {
            gg_patches(canvas, 'prepare_gg_yuv_atlas_shader')!
        }
    }
    if image_helper.contains('yuv_jpeg_full') {
        if !gg_contains(read(layer)!, 'u.color_transform.yuv_jpeg_full') {
            gg_patches(canvas, 'prepare_gg_jpeg_uniform')!
        }
        if !gg_contains(read(layer)!, 'fn document_image_jpeg_upload_supported()') {
            gg_patches(canvas, 'prepare_gg_jpeg_support')!
        }
        if !gg_contains(read(join(canvas, 'shaders/paint_snippets.metal'))!, 'gammaParameters_7.w > 0.0f') {
            gg_patches(canvas, 'prepare_gg_jpeg_shader')!
        }
    }
	if !gg_contains(read(layer)!, 'document_opaque bool') { gg_patches(canvas, 'prepare_gg_opaque_layer')! }
	if !gg_contains(read(join(canvas, 'gpu_surface.v'))!, 'layer.document_opaque') { gg_patches(canvas, 'prepare_gg_opaque_surface')! }
	gg_repair_patches(canvas, 'prepare_gg_yuv_coordinates')!
	gg_repair_patches(canvas, 'prepare_gg_yuv_subset')!
	gg_repair_patches(canvas, 'prepare_gg_yuv_luma_subset')!
	gg_repair_patches(canvas, 'prepare_gg_image_repeat')!
	gg_repair_patches(canvas, 'prepare_gg_image_quad')!
	gg_repair_patches(canvas, 'prepare_gg_srgb_gamut')!
	stage_gg_helper(canvas, 'document_image.v', image_helper)!
	stage_gg_helper(canvas, 'shadow_mask.v', read(join(root_dir(), 'tools/ui2/gg_shadow_mask.v'))!)!
	stage_gg_float_alpha_mask(canvas)!
	stage_gg_helper(canvas, 'document_clip.v', read(join(root_dir(), 'tools/ui2/gg_document_clip.v'))!)!
	if os.is_file(join(canvas, 'gpu_context.v')) {
		gg_repair_patches(canvas, 'prepare_gg_windows_canvas')!
		gg_repair_patches(canvas, 'prepare_gg_d3d11_canvas')!
		gg_repair_patches(canvas, 'prepare_gg_gl_msaa_resolve')!
		gg_repair_patches(canvas, 'prepare_gg_discard_attachments')!
		gg_repair_patches(canvas, 'prepare_gg_gl_image')!
		gg_repair_patches(canvas, 'prepare_gg_document_gradient_hole')!
		gg_repair_patches(canvas, 'prepare_gg_conical_gradient')!
		for name in ['document_surface.v', 'window_gpu_windows.c.v', 'd3d11_canvas_windows.v',
			'd3d11_canvas_rrect_windows.v'] {
			stage_gg_helper(canvas, name, read(join(root_dir(), 'tools/ui2/gg_' + name))!)!
		}
	}
}

const gg_image_sampler_module = 'vox_image_samplers.v'

fn patch_gg_image_samplers(name string, source string) !string {
	if name == 'gg.c.v' {
		shutdown := '\tgfx.shutdown()\n'
		return replace_once(source, shutdown, shutdown + '\tvox_reset_image_samplers()\n')
	}
	if name != 'image.c.v' { return source }
	upload := '\timg.ssmp = gfx.make_sampler(&smp_desc)\n'
	ready := '\timg.simg_ok = true\n'
	finish := '\timg.vox_finish_image_upload(&smp_desc)\n'
	mut text := replace_once(source, upload + '\n' + ready, finish)!
	text = replace_once(text, upload + ready, finish)!
	text = replace_once(text, 'gfx.destroy_sampler(image.ssmp)', 'vox_destroy_image_sampler(image.ssmp)')!
	return replace_once(text, 'if buf == unsafe { nil } {', 'if !img.simg_ok || buf == unsafe { nil } {')
}

fn stage_gg_image_sampler_helper(target string) ! {
	remove(join(target, 'vox_linux_image_samplers.v'))!
	write_changed(join(target, gg_image_sampler_module),
		read(join(root_dir(), 'tools/ui2/gg_image_samplers.v'))!)!
}

// Staging only adds and updates files. Remove entries whose source file no
// longer exists (V renamed or deleted it, or a symlink target was removed) so
// stale copies cannot redefine or import what the current GG replaced.
// Generated helpers are written again by the same staging pass.
fn prune_staged_gg(target string, source string, keep []string) ! {
	for entry in listing(target)! {
		name := os.file_name(entry)
		if name in keep { continue }
		counterpart := join(source, name)
		if os.is_dir(entry) && !os.is_link(entry) {
			if os.is_dir(counterpart) {
				prune_staged_gg(entry, counterpart, [])!
			} else {
				os.rmdir_all(entry)!
			}
		} else if !exists(counterpart) || (os.is_link(entry) && !os.exists(entry)) {
			os.rm(entry)!
		}
	}
}

fn prepare_gg_gradient(modules string, vlib string) ! {
	source := join(vlib, 'gg')
	gradient := join(source, 'canvas/gpu_gradient.v')
	if !os.is_file(gradient) { return }
	original := "(snippets['bodies_tile'] + snippets['body_colorize_\${stops}']).replace('_skTemp',"
	text := read(gradient)!.replace('bodies_tile := ' + original, "tile_source := snippets['bodies_tile'] + snippets['body_colorize_\${stops}']\n\tbodies_tile := tile_source.replace('_skTemp',")
	target := join(modules, 'gg')
	mkdir(target)!
	prune_staged_gg(target, source, [gg_image_sampler_module])!
	image_samplers := os.is_file(join(source, 'image.c.v'))
	for entry in listing(source)! {
		name := os.file_name(entry)
		if name == 'canvas' { continue }
		output := join(target, name)
		if os.is_dir(entry) {
			link_files(output, entry)!
		} else if image_samplers && name in ['image.c.v', 'gg.c.v'] {
			write_changed(output, patch_gg_image_samplers(name, read(entry)!)!)!
		} else {
			link_to(output, entry)!
		}
	}
	if image_samplers { stage_gg_image_sampler_helper(target)! }
	canvas := join(target, 'canvas')
	mkdir(canvas)!
	// The retired MSAA experiment added an adapter outside the source GG tree.
	// Re-staging restores GpuContext, so retaining that adapter breaks compilation.
	obsolete_msaa := join(canvas, 'vox_document_msaa.v')
	if exists(obsolete_msaa) && !exists(join(source, 'canvas/vox_document_msaa.v')) {
		remove(obsolete_msaa)!
	}
	for entry in listing(join(source, 'canvas'))! {
		output := join(canvas, os.file_name(entry))
		if entry == gradient {
			write_changed(output, text)!
		} else if os.is_file(entry) && entry.ends_with('.v') && read(entry)!.contains('fn C.') {
			mut context := read(entry)!
			for line in context.split_into_lines() {
				directive := line.trim_space()
				if !directive.starts_with('#include "@DIR/') || !directive.ends_with('.h"') {
					continue
				}
				name := directive.all_after('#include "@DIR/').trim_right('"')
				// A .m include selects Objective-C for the generated program.
				// Keep portable C helpers in C on Windows and Linux.
				if !name.contains('darwin') { continue }
				wrapper := 'vox_' + name.all_before_last('.') + '.m'
				header := real(join(source, 'canvas', name))
				if !os.is_file(header) { return error('Missing GG native helper: ${header}') }
				write_changed(join(canvas, wrapper), '#include ' + json.encode(header) + '\n')!
				context = context.replace(directive, '#include "@DIR/${wrapper}"')
			}
			write_changed(output, context)!
		} else if os.is_dir(entry) {
			link_files(output, entry)!
		} else {
			link_to(output, entry)!
		}
	}
	prepare_gg_canvas(canvas)!
}

fn patch_sokol_metal(text string, helper string) !string {
	start := '_SOKOL_PRIVATE bool _sg_v_mtl_transfer('
	ending := '\n}\n#endif\n\n#if defined(_SOKOL_ANY_GL)'
	if text.count(start) != 1 { return error('Unsupported Sokol Metal transfer') }
	first := text.index(start) or { return error('Missing Metal transfer') }
	last := (text.index_after(ending, first) or { return error('Missing Metal transfer end') }) + 2
	body := text[first..last]
	for token in ['_sg_v_mtl_flush()', '[cmd_buffer waitUntilCompleted]', 'copyFromTexture:tex',
		'_SG_OBJC_RELEASE(staging)'] {
		if body.count(token) != 1 { return error('Unsupported Sokol Metal transfer: ${token}') }
	}
	return text[..first] + body.replace_once('_sg_v_mtl_transfer(', '_sg_v_mtl_transfer_separate(') + '\n#include ' + json.encode(real(helper)) + text[last..]
}

fn patch_sokol_metal_shaders(text string, helper string) !string {
	marker := '_SOKOL_PRIVATE id<MTLLibrary> _sg_mtl_library_from_bytecode('
	included := replace_once(text, marker, '#include ' + json.encode(real(helper)) + '\n\n' + marker)!
	pair := '        vs_lib = _sg_mtl_compile_library(desc->vs.source);\n        fs_lib = _sg_mtl_compile_library(desc->fs.source);'
	patched := replace_once(included, pair, '        vox_gg_metal_compile_shader_sources(desc, &vs_lib, &fs_lib);')!
	vertex := '        vs_lib = _sg_mtl_compile_library(desc->vs.source);\n        if (nil == vs_lib) {'
	return replace_once(patched, vertex, '        vs_lib = vox_gg_metal_compile_vertex_source(desc);\n        if (nil == vs_lib) {')
}

fn patch_sokol_metal_host_transfers(text string, helper string) !string {
	queue := '    id<MTLCommandQueue> cmd_queue;'
	image := '\n    } mtl;\n} _sg_mtl_image_t;'
	setup := '_SOKOL_PRIVATE void _sg_mtl_setup_backend(const sg_desc* desc) {'
	release := '    _SG_OBJC_RELEASE(_sg.mtl.cmd_queue);'
	create := 'mtl_tex = [_sg.mtl.device newTextureWithDescriptor:mtl_desc];'
	commit := '        [_sg.mtl.cmd_buffer commit];'
	mut patched := replace_once(text, queue, queue +
		'\n    bool vox_host_transfers, vox_frame_failed;\n    id<MTLCommandBuffer> vox_submitted[SG_NUM_INFLIGHT_FRAMES];')!
	patched = replace_once(patched, image, '\n        bool vox_host_transfer;' + image)!
	patched = replace_once(patched, setup, '#include ' + json.encode(real(helper)) + '\n\n' + setup)!
	patched = replace_once(patched, release, '    vox_gg_metal_finish_frames();\n' + release)!
	patched = replace_once(patched, create, 'mtl_tex = vox_gg_metal_make_texture(mtl_desc, img, desc->label);')!
	patched = replace_once(patched, commit, '        vox_gg_metal_track_frame();\n' + commit)!
	pass_start := patched.index('_SOKOL_PRIVATE void _sg_mtl_begin_pass(const sg_pass* pass) {') or {
		return error('Missing Sokol Metal render pass')
	}
	begin := patched.index_after('    if (nil == _sg.mtl.cmd_buffer) {', pass_start) or {
		return error('Missing Sokol Metal frame command allocation')
	}
	end := patched.index_after('\n\n    // if this is first pass in frame, get uniform buffer base pointer', begin) or {
		return error('Missing Sokol Metal frame command allocation end')
	}
	patched = patched[..begin] + '    if (!vox_gg_metal_begin_frame_commands()) {\n        _sg.cur_pass.valid = false;\n        return;\n    }' + patched[end..]
	shutdown := '    // wait for the last frame to finish\n'
	patched = replace_once(patched, shutdown, '    vox_gg_metal_submit_compute_only_frame();\n' + shutdown)!
	return patch_sokol_metal_uniforms(patched)
}

fn patch_sokol_metal_uniforms(text string) !string {
	storage := '    id<MTLBuffer> uniform_buffers[SG_NUM_INFLIGHT_FRAMES];'
	initial := 'newBufferWithLength:(NSUInteger)_sg.mtl.ub_size'
	bind := '_SOKOL_PRIVATE void _sg_mtl_bind_uniform_buffers(void) {'
	copy_destination := '    uint8_t* dst = &_sg.mtl.cur_ub_base_ptr[_sg.mtl.cur_ub_offset];'
	mut patched := replace_once(text, storage, storage + '\n    bool vox_uniform_buffer_grew;')!
	patched = replace_once(patched, initial, 'newBufferWithLength:vox_gg_metal_initial_uniform_capacity((NSUInteger)_sg.mtl.ub_size)')!
	patched = replace_once(patched, bind, bind + '\n    _sg.mtl.vox_uniform_buffer_grew = false;')!
	patched = replace_once(patched, copy_destination, '    if (!vox_gg_metal_reserve_uniforms(data->size)) return;\n' + copy_destination)!
	for stage in ['Vertex', 'Fragment'] {
		offset := '[_sg.mtl.cmd_encoder set${stage}BufferOffset:(NSUInteger)_sg.mtl.cur_ub_offset atIndex:(NSUInteger)ub_index];'
		buffer := '[_sg.mtl.cmd_encoder set${stage}Buffer:_sg.mtl.uniform_buffers[_sg.mtl.cur_frame_rotate_index] offset:(NSUInteger)_sg.mtl.cur_ub_offset atIndex:(NSUInteger)ub_index];'
		name := stage.to_lower()
		offset_stat := '_sg_stats_add(metal.uniforms.num_set_${name}_buffer_offset, 1);'
		buffer_stat := '_sg_stats_add(metal.bindings.num_set_${name}_buffer, 1);'
		patched = replace_once(patched, offset + '\n        ' + offset_stat,
			'if (_sg.mtl.vox_uniform_buffer_grew) {\n            ' + buffer + '\n            ' + buffer_stat +
			'\n        } else {\n            ' + offset + '\n            ' + offset_stat + '\n        }')!
	}
	return patched
}

fn patch_sokol_metal_pipelines(text string, helper string) !string {
	start := '_SOKOL_PRIVATE sg_resource_state _sg_mtl_create_pipeline('
	end := '_SOKOL_PRIVATE void _sg_mtl_discard_pipeline('
	if text.count(start) != 1 || text.count(end) != 1 {
		return error('Unsupported Sokol Metal pipeline builder')
	}
	first := text.index(start) or { return error('Missing Sokol Metal pipeline builder') }
	last := text.index_after(end, first) or { return error('Missing Sokol Metal pipeline teardown') }
	body := text[first..last]
	render := '    NSError* err = NULL;\n    id<MTLRenderPipelineState> mtl_rps = '
	depth := '    // depth-stencil-state'
	create_depth := '    id<MTLDepthStencilState> mtl_dss = '
	render_start := body.index(render) or { return error('Missing Sokol Metal render pipeline') }
	depth_start := body.index_after(depth, render_start) or { return error('Missing Sokol Metal depth descriptor') }
	depth_end := body.index_after(create_depth, depth_start) or { return error('Missing Sokol Metal depth state') }
	replacement := '#include ' + json.encode(real(helper)) + '\n\n' + body[..render_start] +
		body[depth_start..depth_end] + '    return vox_gg_metal_create_pipeline_states(pip, rp_desc, ds_desc);\n}\n\n'
	init := '_SOKOL_PRIVATE void _sg_init_pipeline('
	mut patched := replace_once(text[..first] + replacement + text[last..], init,
		'#ifndef VOX_GG_METAL_PIPELINE_PENDING\n#define VOX_GG_METAL_PIPELINE_PENDING(pip) false\n#endif\n\n' + init)!
	for separator, count in {'||': 1, ' || ': 2} {
		assertion := '(pip->slot.state == SG_RESOURCESTATE_VALID)${separator}(pip->slot.state == SG_RESOURCESTATE_FAILED)'
		original := 'SOKOL_ASSERT(${assertion});'
		if patched.count(original) != count { return error('Unsupported Sokol pipeline state assertion') }
		patched = patched.replace(original, 'SOKOL_ASSERT(${assertion} || VOX_GG_METAL_PIPELINE_PENDING(pip));')
	}
	return patched
}

fn patch_sokol_capture_host(source string, helper string) !string {
	anchor := '_SOKOL_PRIVATE void _sapp_macos_run(const sapp_desc *desc) {'
	init := '  _sapp_macos_init_keytable();'
	header := replace_once(source, anchor, '#include ' + json.encode(real(helper)) + '\n' + anchor)!
	return replace_once(header, init, init + '\n#if defined(SOKOL_METAL)\n  if (vox_sokol_run_document_canvas()) return;\n#endif')
}

fn prepare_sokol(modules string, vlib string) !string {
	d3d11_helper := join(root_dir(), 'native/include/native_gg_d3d11_transfer.h')
	source := join(os.dir(vlib), 'thirdparty/sokol/sokol_gfx.h')
	original := read(join(vlib, 'sokol/c/declaration.c.v'))!
	include := '#include "sokol_gfx.h"'
	if original.count(include) != 1 { return error('Unsupported Sokol native include') }
	mut header := read(source)!
	mut helpers := [d3d11_helper]
	mut app_header := ''
	$if macos {
		capture_helper := join(root_dir(), 'native/include/native_sokol_capture_darwin.h')
		app_header = patch_sokol_capture_host(read(join(os.dir(source), 'sokol_app.h'))!, capture_helper)!
		helpers << capture_helper
		metal_helper := join(root_dir(), 'native/include/native_gg_metal_transfer.h')
		host_helper := join(root_dir(), 'native/include/native_gg_metal_host_transfer.h')
		shader_helper := join(root_dir(), 'native/include/native_gg_metal_shaders.h')
		pipeline_helper := join(root_dir(), 'native/include/native_gg_metal_pipelines.h')
		header = patch_sokol_metal(header, metal_helper)!
		header = patch_sokol_metal_shaders(header, shader_helper)!
		header = patch_sokol_metal_host_transfers(header, host_helper)!
		header = patch_sokol_metal_pipelines(header, pipeline_helper)!
		helpers << [metal_helper, host_helper, shader_helper, pipeline_helper]
	}
	patches := json.parse($embed_file('gg_patches.json').to_string())!.as_map()
	d3d11_patches := patches['prepare_sokol_d3d11_transfers'] or { return error('Missing Sokol D3D11 transfer patches') }
	for operation in d3d11_patches.as_array() {
		row := operation.as_map()
		old := row['old'] or { return error('Missing Sokol D3D11 patch source') }
		replacement := row['new'] or { return error('Missing Sokol D3D11 patch replacement') }
		header = replace_once(header, old.str(), replacement.str())!
	}
	header = replace_once(header, '#include "native_gg_d3d11_transfer.h"',
		'#include ' + json.encode(real(d3d11_helper)))!
	mut helper_hashes := map[string]json.Any{}
	for helper in helpers {
		helper_hashes[helper] = json.Any(digest(helper)!)
	}
	sha := hash(read(@FILE)! + real(vlib) + header + app_header + json.encode(helper_hashes) + original)
	root := build_cache('v/native-gg-runtime', sha)
	mkdir(os.dir(root))!
	mut held := acquire(root + '.lock', false)!
	defer { held.release() }
	mut staged_text := original.replace(include, '#include ' + json.encode(join(root, 'sokol_gfx.h')))
	if app_header != '' {
		staged_text = replace_once(staged_text, '#include "sokol_app.h"',
			'#include ' + json.encode(join(root, 'sokol_app.h')))!
	}
	mut outputs := {
		'sokol_gfx.h':     header
		'declaration.c.v': staged_text
	}
	if app_header != '' { outputs['sokol_app.h'] = app_header }
	if exists(root) {
		for name, value in outputs {
			if !os.is_file(join(root, name)) || read(join(root, name))! != value {
				return error('Modified staged Sokol runtime: ${root}')
			}
		}
	} else {
		tmp := temporary(os.dir(root), 'sokol-')!
		defer { remove(tmp) or {} }
		for name, value in outputs { os.write_file(join(tmp, name), value)! }
		write_json(join(tmp, 'manifest.json'), json.Any(map[string]json.Any{
			'source':        real(source)
			'source_sha256': digest(source)!
			'helpers':       helper_hashes
			'sha256':        sha
		}))!
		os.rename(tmp, root)!
	}
	os.utime(root, time.now().unix(), time.now().unix())!
	link_files(join(modules, 'sokol/c'), join(vlib, 'sokol/c'))!
	link_to(join(modules, 'sokol/c/declaration.c.v'), join(root, 'declaration.c.v'))!
	return root
}

// V UI's manifest marks it `value_semantics`, which only matters for
// -ownership builds; the browser is not one. A compiler whose vmod parser
// predates the key rejects the whole manifest, and without it cannot find
// `ui`, whose sources are in `subdirs`. The parallel C compiler is built from
// the sources beside the selected V binary, which can be older than the binary
// (12-10: every production build failed with `cannot import module "ui"`).
fn ui_manifest_without_ownership_keys(manifest string) ?string {
	lines := manifest.split_into_lines()
	kept := lines.filter(!it.trim_space().starts_with('value_semantics:'))
	if kept.len == lines.len { return none }
	return kept.join('\n') + '\n'
}

fn prepare_ui2_native_owners(source string) !string {
	guard := '#if !defined(V_PARALLEL_CC) || defined(V_PARALLEL_CC_OUT_0)\n'
	mut overrides := map[string]string{}
	// Extend the embedded V UI backend in the same overlay as the native
	// owners. A borderless host has no standard button for performMiniaturize:.
	input := 'appkit/embedded_input_darwin.v'
	if os.is_file(join(source, input)) {
		original := read(join(source, input))!
		overrides[input] = replace_once(original,
			"'minimize' { macos.msg_void1(window, 'performMiniaturize:', macos.Id(native_nil_view())) }",
			"'minimize' {
				style := macos.msg_u64(window, 'styleMask')
				miniaturizable := u64(1) << 2
				fullscreen := u64(1) << 14
				if style & miniaturizable != 0 && style & fullscreen == 0 {
					macos.msg_void1(window, 'miniaturize:', macos.Id(native_nil_view()))
				}
			}
			'fullscreen' { macos.msg_void1(window, 'toggleFullScreen:', macos.Id(native_nil_view())) }")!
	}
	audio := 'core/audio_apple.h'
	if os.is_file(join(source, audio)) {
		overrides[audio] = guard + read(join(source, audio))! + '\n#endif\n'
		audio_binding := 'core/audio_apple.c.v'
		overrides[audio_binding] = read(join(source, audio_binding))!
	}
	geometry := 'appkit/ui_macos_geometry_darwin.h'
	if os.is_file(join(source, geometry)) {
		mut header := read(join(source, geometry))!
		// The function-local dlsym caches belong to a single C unit. Keep the
		// related types and the stateless message helpers in the shared header.
		for name in ['ui2_macos_set_shadow_path', 'ui2_macos_set_shape_path'] {
			start, end := function_span(header, 'static inline void ${name}(')!
			header = header[..start] + guard + header[start..end] + '\n#endif' + header[end..]
		}
		overrides[geometry] = header
		geometry_binding := 'appkit/ui_macos_darwin.v'
		overrides[geometry_binding] = read(join(source, geometry_binding))!
	}
	return stage_ui_module(source, mut overrides)!
}

// Portable builds use the same manifest compatibility as the macOS backend,
// while retaining their own native implementations.
fn stage_ui_module(source string, mut overrides map[string]string) !string {
	if manifest := ui_manifest_without_ownership_keys(read(join(source, 'v.mod'))!) {
		overrides['v.mod'] = manifest
	}
	if overrides.len == 0 { return source }
	cache := os.getenv_opt('VOX_BUILD_TOOLS_CACHE_ROOT') or {
		os.getenv_opt('XDG_CACHE_HOME') or { join(os.home_dir(), '.cache') }
	}
	root := join(cache, 'vox/ui-native', hash(source + json.encode(overrides)))
	mut held := acquire(root + '.lock', false)!
	defer { held.release() }
	if !exists(root) {
		staged := temporary(os.dir(root), 'ui-')!
		defer { remove(staged) or {} }
		stage_source_overlay(source, staged, overrides.keys())!
		for name, contents in overrides { write_changed(join(staged, name), contents)! }
		os.rename(staged, root)!
	}
	for name, contents in overrides {
		if read(join(root, name))! != contents { return error('Modified staged UI source: ${name}') }
	}
	os.utime(root, time.now().unix(), time.now().unix())!
	return root
}

fn prepare_ui(selected string) !string {
	modules := os.getenv_opt('VMODULES') or { join(os.home_dir(), '.vmodules') }
	source := real(os.getenv_opt('UI2_SOURCE_DIR') or { join(modules, 'ui') })
	for name in ['v.mod', 'core/ui.v', 'core/embedding.v'] {
		if !os.is_file(join(source, name)) {
			return error('The V UI module is missing its embedding API. Update it with v install ui / v up ui, or set UI2_SOURCE_DIR.')
		}
	}
	target := build_cache(platform(), 'modules')
	mkdir(target)!
	$if macos {
		link_to(join(target, 'ui'), prepare_ui2_native_owners(source)!)!
	} $else {
		mut overrides := map[string]string{}
		link_to(join(target, 'ui'), stage_ui_module(source, mut overrides)!)!
	}
	vlib := real(join(os.dir(real(selected)), 'vlib'))
	prepare_gg_gradient(target, vlib)!
	prepare_sokol(target, vlib)!
	$if macos {
		macos := join(vlib, 'macos')
		if !os.is_file(join(macos, 'objc_bridge.h')) {
			return error('V UI requires current V with vlib/macos')
		}
		cached := join(target, 'macos')
		if os.is_dir(cached) && !os.is_link(cached) { remove(cached)! }
		link_to(cached, macos)!
	}
	return target
}
