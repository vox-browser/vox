module browserwindow

// VkKeyScanW packs the virtual key into the low byte and the required
// modifiers into the high byte. Do not take over an unshifted digit or AltGr.
fn windows_plus_key(key u32, mapping i16, shift bool) bool {
	if key == 0x6b || key == 0xbb { return true } // VK_ADD, VK_OEM_PLUS
	if mapping < 0 || key != u32(mapping & 0xff) { return false }
	return mapping >> 8 == int(shift)
}
