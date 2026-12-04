module buildtools

import os
import json2 as json

fn test_gg_staging_keeps_portable_headers_in_c() ! {
	root := temporary(os.temp_dir(), 'vox-gg-native-language-')!
	defer { remove(root) or {} }
	vlib := join(root, 'vlib')
	source := join(vlib, 'gg/canvas')
	modules := join(root, 'modules')
	mkdir(source)!
	os.write_file(join(source, 'gpu_gradient.v'), 'module canvas\n')!
	portable := 'module canvas\n#include "@DIR/path_math.h"\nfn C.gg_canvas_sincosf(f32, &f32, &f32)\n'
	os.write_file(join(source, 'path.v'), portable)!
	os.write_file(join(source, 'path_math.h'), 'static inline int portable_math(void) { return 7; }\n')!
	os.write_file(join(source, 'context.v'), 'module canvas\n#include "@DIR/gpu_metal_darwin.h"\nfn C.native_metal()\n')!
	os.write_file(join(source, 'gpu_metal_darwin.h'), '// Darwin native integration\n')!
	prepare_gg_gradient(modules, vlib)!
	canvas := join(modules, 'gg/canvas')
	assert read(join(canvas, 'path.v'))! == portable
	assert real(join(canvas, 'path_math.h')) == real(join(source, 'path_math.h'))
	assert !os.exists(join(canvas, 'vox_path_math.m'))
	assert read(join(canvas, 'context.v'))!.contains('#include "@DIR/vox_gpu_metal_darwin.m"')
	assert read(join(canvas, 'vox_gpu_metal_darwin.m'))! == '#include ' + json.encode(real(join(source, 'gpu_metal_darwin.h'))) + '\n'
}

fn test_gg_staging_removes_the_retired_msaa_adapter_without_removing_source_modules() ! {
	root := temporary(os.temp_dir(), 'vox-gg-obsolete-msaa-')!
	defer { remove(root) or {} }
	vlib := join(root, 'vlib')
	source := join(vlib, 'gg/canvas')
	modules := join(root, 'modules')
	canvas := join(modules, 'gg/canvas')
	mkdir(source)!
	mkdir(canvas)!
	os.write_file(join(source, 'gpu_gradient.v'), 'module canvas\n')!
	adapter := join(canvas, 'vox_document_msaa.v')
	os.write_file(adapter, 'module canvas\nfn obsolete() {}\n')!
	prepare_gg_gradient(modules, vlib)!
	assert !exists(adapter)
	// If GG itself later supplies this module, normal source staging owns it.
	owned := join(source, 'vox_document_msaa.v')
	os.write_file(owned, 'module canvas\nfn current() {}\n')!
	prepare_gg_gradient(modules, vlib)!
	assert read(adapter)! == read(owned)!
}

fn test_gg_staging_keeps_shared_image_samplers_across_linux_and_ui2_preparation() ! {
	root := temporary(os.temp_dir(), 'vox-gg-image-samplers-')!
	defer { remove(root) or {} }
	vlib := join(root, 'vlib')
	source := join(vlib, 'gg')
	modules := join(root, 'modules')
	target := join(modules, 'gg')
	mkdir(join(source, 'canvas'))!
	mkdir(target)!
	os.write_file(join(source, 'canvas/gpu_gradient.v'), 'module canvas\n')!
	context := 'module gg\nfn cleanup() {\n\tgfx.shutdown()\n}\n'
	upload := '\timg.ssmp = gfx.make_sampler(&smp_desc)\n'
	ready := '\timg.simg_ok = true\n'
	image := 'module gg\n' + upload + '\n' + ready + upload + ready +
		'\tgfx.destroy_sampler(image.ssmp)\n\tif buf == unsafe { nil } {\n'
	os.write_file(join(source, 'gg.c.v'), context)!
	os.write_file(join(source, 'image.c.v'), image)!
	legacy := join(target, 'vox_linux_image_samplers.v')
	os.write_file(legacy, 'old copy of the sampler helper')!
	link_to(join(target, 'image.c.v'), join(source, 'image.c.v'))!
	for _ in 0 .. 2 {
		prepare_gg_gradient(modules, vlib)!
		assert !exists(legacy)
		assert !os.is_link(join(target, 'image.c.v'))
		patched := read(join(target, 'image.c.v'))!
		assert patched.count('img.vox_finish_image_upload(&smp_desc)') == 2
		assert patched.contains('vox_destroy_image_sampler(image.ssmp)')
		assert patched.contains('if !img.simg_ok || buf == unsafe { nil }')
		assert read(join(target, 'gg.c.v'))!.contains('gfx.shutdown()\n\tvox_reset_image_samplers()')
		assert read(join(target, gg_image_sampler_module))! == read(join(root_dir(), 'tools/ui2/gg_image_samplers.v'))!
		stage_linux_module(source, target, 'gg')!
		assert read(join(target, 'image.c.v'))! == patched
		assert read(join(source, 'image.c.v'))! == image
		assert read(join(source, 'gg.c.v'))! == context
	}
}
