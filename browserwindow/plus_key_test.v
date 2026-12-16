module browserwindow

fn test_windows_plus_uses_virtual_key_and_active_layout() {
	assert windows_plus_key(0xbb, 0x1bb, false)
	assert windows_plus_key(0xbb, 0x1bb, true)
	assert windows_plus_key(0x6b, -1, false)
	assert windows_plus_key(0xdd, 0xdd, false)
	assert windows_plus_key(0x33, 0x133, true)
	assert !windows_plus_key(0x33, 0x133, false)
	assert !windows_plus_key(0x33, 0x633, true)
	assert !windows_plus_key(0x34, 0x133, true)
	assert !windows_plus_key(0xff, -1, false)
}
