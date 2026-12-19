module buildtools

import os

// V renames and deletes GG files; staging must not keep the old copies.
fn test_link_files_removes_entries_missing_from_the_source() ! {
	root := temporary(os.temp_dir(), 'vox-link-prune-')!
	defer { remove(root) or {} }
	source := join(root, 'source')
	target := join(root, 'target')
	write_changed(join(source, 'kept.v'), 'module kept\n')!
	write_changed(join(source, 'nested/kept.v'), 'module nested\n')!
	link_files(target, source)!
	write_changed(join(root, 'gone.v'), 'module gone\n')!
	link_to(join(target, 'deleted.v'), join(root, 'gone.v'))!
	remove(join(root, 'gone.v'))!
	write_changed(join(target, 'stale_copy.v'), 'module stale\n')!
	write_changed(join(target, 'old_dir/file.v'), 'module old\n')!
	link_files(target, source)!
	assert listing(target)!.map(os.file_name(it)) == ['kept.v', 'nested']
	assert read(join(target, 'nested/kept.v'))! == 'module nested\n'
}

fn test_gg_staging_prunes_removed_and_dangling_files_but_keeps_generated_ones() ! {
	root := temporary(os.temp_dir(), 'vox-gg-prune-')!
	defer { remove(root) or {} }
	source := join(root, 'vlib/gg')
	target := join(root, 'modules/gg')
	write_changed(join(source, 'gg.v'), 'module gg\n')!
	write_changed(join(source, 'canvas/text.v'), 'module canvas\n')!
	write_changed(join(target, 'gg.v'), 'module gg\n')!
	write_changed(join(target, gg_image_sampler_module), 'module gg\n')!
	write_changed(join(target, 'canvas/text.v'), 'module canvas\n')!
	write_changed(join(target, 'canvas/text_darwin.c.v'), 'module canvas\n')!
	write_changed(join(target, 'removed_dir/file.v'), 'module removed\n')!
	os.symlink(join(root, 'missing.v'), join(target, 'canvas/dangling.v'))!
	prune_staged_gg(target, source, [gg_image_sampler_module])!
	assert listing(target)!.map(os.file_name(it)) == ['canvas', 'gg.v', gg_image_sampler_module]
	assert listing(join(target, 'canvas'))!.map(os.file_name(it)) == ['text.v']
}

// Current V bounds the prealloc realloc copy itself.
fn test_allocator_staging_accepts_v_with_a_bounded_realloc_copy() ! {
	allocation := 'module builtin\npub fn v_realloc(b &u8, n int) &u8 {\n\tavailable := unsafe { prealloc_block_available(b) }\n\treturn b\n}\n'
	prealloc := 'module builtin\nfn prealloc_realloc() {}\n'
	patched, staged := patch_allocator(allocation, prealloc)!
	assert patched == allocation
	assert staged == prealloc
}

// Current V spells the proxy check with a bare nil.
fn test_request_adapter_tunnels_either_proxy_nil_spelling() ! {
	for check in ['req.proxy == unsafe { nil }', 'req.proxy == nil'] {
		patched := tunnel_proxy_connection_reuse('\tif ${check} && !req.disable_connection_reuse {\n')!
		assert patched == '\tif (${check} || vox_transport_tunnels_proxy()) && !req.disable_connection_reuse {\n'
	}
	tunnel_proxy_connection_reuse('\tif req.proxy != nil {\n') or {
		assert err.msg().contains('proxy connection-reuse check')
		return
	}
	assert false
}
