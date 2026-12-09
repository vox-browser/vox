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
