module adblock

import os

// The app bundle's snapshot skips the payload CRC-32 on each launch; every
// other snapshot file, and the bundled one with VOX_VERIFY_BUNDLED_ADBLOCK_SNAPSHOT=1,
// still rejects a payload that does not match its header.
fn test_bundled_snapshot_file_skips_only_the_payload_crc() {
	$if !macos {
		return
	}
	directory := os.join_path(os.temp_dir(), 'vox-bundled-snapshot-crc-${os.getpid()}')
	os.mkdir_all(directory)!
	defer { os.rmdir_all(directory) or {} }
	original := os.read_bytes(os.join_path(@DIR, 'engine.snapshot.bin'))!
	mut corrupt := original.clone()
	corrupt[corrupt.len / 2] ^= 1
	path := os.join_path(directory, 'adblock.snapshot.bin')
	os.write_file_array(path, corrupt)!
	previous := os.getenv_opt('VOX_VERIFY_BUNDLED_ADBLOCK_SNAPSHOT')
	defer {
		if value := previous { os.setenv('VOX_VERIFY_BUNDLED_ADBLOCK_SNAPSHOT', value, true) }
		else { os.unsetenv('VOX_VERIFY_BUNDLED_ADBLOCK_SNAPSHOT') }
	}
	os.unsetenv('VOX_VERIFY_BUNDLED_ADBLOCK_SNAPSHOT')
	for verify_bundled in [false, true] {
		if verify_bundled { os.setenv('VOX_VERIFY_BUNDLED_ADBLOCK_SNAPSHOT', '1', true) }
		checked := C.JSGlobalContextCreate(unsafe { nil })
		assert C.vox_adblock_install_snapshot_file(checked, &char(path.str)) == 4
		C.JSGlobalContextRelease(checked)
		bundled := C.JSGlobalContextCreate(unsafe { nil })
		status := C.vox_adblock_install_bundled_snapshot_file(bundled, &char(path.str))
		C.JSGlobalContextRelease(bundled)
		assert status == if verify_bundled { 4 } else { 0 }
	}
	// Header and size checks still apply to the bundled file.
	mut truncated := original.clone()
	truncated.trim(truncated.len - 1)
	os.write_file_array(path, truncated)!
	context := C.JSGlobalContextCreate(unsafe { nil })
	os.unsetenv('VOX_VERIFY_BUNDLED_ADBLOCK_SNAPSHOT')
	assert C.vox_adblock_install_bundled_snapshot_file(context, &char(path.str)) == 2
	C.JSGlobalContextRelease(context)
}

// Restoration passes each trie's expected checksum. A view of the trusted
// bundled snapshot, or a clone of one, returns it unhashed; any other array,
// or the bundled file with VOX_VERIFY_BUNDLED_ADBLOCK_SNAPSHOT=1, is hashed
// as before.
fn test_bundled_snapshot_trie_views_take_the_expected_checksum() {
	$if !macos {
		return
	}
	directory := os.join_path(os.temp_dir(), 'vox-bundled-snapshot-trie-${os.getpid()}')
	os.mkdir_all(directory)!
	defer { os.rmdir_all(directory) or {} }
	path := os.join_path(directory, 'adblock.snapshot.bin')
	os.write_file_array(path, os.read_bytes(os.join_path(@DIR, 'engine.snapshot.bin'))!)!
	previous := os.getenv_opt('VOX_VERIFY_BUNDLED_ADBLOCK_SNAPSHOT')
	defer {
		if value := previous { os.setenv('VOX_VERIFY_BUNDLED_ADBLOCK_SNAPSHOT', value, true) }
		else { os.unsetenv('VOX_VERIFY_BUNDLED_ADBLOCK_SNAPSHOT') }
	}
	for verify in [false, true] {
		if verify { os.setenv('VOX_VERIFY_BUNDLED_ADBLOCK_SNAPSHOT', '1', true) }
		else { os.unsetenv('VOX_VERIFY_BUNDLED_ADBLOCK_SNAPSHOT') }
		context := C.JSGlobalContextCreate(unsafe { nil })
		assert C.vox_adblock_install_bundled_snapshot_file(context, &char(path.str)) == 0
		view := 'new Uint32Array(voxAdblockSnapshotBytes.buffer, voxAdblockSnapshotBytes.byteOffset, 8)'
		expected := evaluate_context(context, 'String(voxAdblockTrieChecksum(${view}, 12345))')!
		hashed := evaluate_context(context, 'String(voxAdblockTrieChecksum(${view}))')!
		fresh := evaluate_context(context, 'String(voxAdblockTrieChecksum(new Uint32Array(8), 12345))')!
		// The engine restores its tables from clones of the snapshot's views.
		cloned := evaluate_context(context, 'String(voxAdblockTrieChecksum(voxAdblockCloneSnapshotView(${view}), 12345))')!
		cloned_fresh := evaluate_context(context, 'String(voxAdblockTrieChecksum(voxAdblockCloneSnapshotView(new Uint32Array(8)), 12345))')!
		assert (expected == '12345') == !verify, 'verify=${verify}: ${expected}'
		assert (cloned == '12345') == !verify, 'verify=${verify}: ${cloned}'
		assert hashed != '12345' && fresh != '12345' && cloned_fresh != '12345'
		if verify { assert expected == hashed }
		C.JSGlobalContextRelease(context)
	}
}
