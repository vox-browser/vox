module yuv

import imageraster

// Plane decoding does not rotate EXIF pixels. Decline non-default or malformed
// orientation metadata before choosing that paint representation.
pub fn jpeg_plane_orientation_supported(bytes []u8) bool {
	return (jpeg_exif_orientation(bytes) or { return false }) == 1
}

// Missing orientation means top-left. Malformed metadata declines the planar
// shortcut, while the full decoder can still display the unrotated pixels.
pub fn jpeg_exif_orientation(bytes []u8) ?int {
	return jpeg_header_orientation(bytes, false)
}

// Only scaled paint can use the planar decoder with a verified sRGB profile.
// Leave split, duplicate or unrecognized profiles to the regular decoder.
pub fn jpeg_scaled_paint_supported(bytes []u8) bool {
	return (jpeg_header_orientation(bytes, true) or { return false }) == 1
}

fn jpeg_header_orientation(bytes []u8, check_profile bool) ?int {
	if bytes.len < 4 || bytes[0] != 255 || bytes[1] != 216 { return none }
	mut p := 2
	mut orientation := 1
	mut has_profile := false
	for p + 1 < bytes.len {
		if bytes[p] != 255 { return none }
		for p < bytes.len && bytes[p] == 255 { p++ }
		if p >= bytes.len { return none }
		marker := bytes[p]
		p++
		if marker == 218 || marker == 217 { return orientation }
		// Standalone TEM and restart markers have no segment length.
		if marker == 1 || (marker >= 208 && marker <= 215) { continue }
		if p + 2 > bytes.len { return none }
		size := int(bytes[p]) * 256 + int(bytes[p + 1])
		if size < 2 || size > bytes.len - p { return none }
		data := bytes[p + 2 .. p + size]
		if check_profile && marker == 226 && data.len >= 11 && data[..11] == 'ICC_PROFILE'.bytes() {
			if has_profile || data.len < 14 || data[11] != 0 || data[12] != 1 || data[13] != 1
				|| !imageraster.jpeg_icc_is_srgb(data[14..]) { return none }
			has_profile = true
		}
		if marker == 225 && data.len >= 6 && data[..6] == [u8(69), 120, 105, 102, 0, 0] {
			if data.len < 14 { return none }
			t := data[6..]
			little := t[0] == 73 && t[1] == 73
			if !little && !(t[0] == 77 && t[1] == 77) { return none }
			if jpeg_exif_word(t, 2, little) != 42 { return none }
			offset := jpeg_exif_long(t, 4, little)
			if offset < 8 || offset > u32(t.len - 2) { return none }
			count := jpeg_exif_word(t, int(offset), little)
			if int(count) > (t.len - int(offset) - 2) / 12 { return none }
			for i in 0 .. int(count) {
				at := int(offset) + 2 + i * 12
				if jpeg_exif_word(t, at, little) == 274 {
					if jpeg_exif_word(t, at + 2, little) != 3 || jpeg_exif_long(t, at + 4, little) != 1 { return none }
					orientation = int(jpeg_exif_word(t, at + 8, little))
					if orientation < 1 || orientation > 8 { return none }
				}
			}
		}
		p += size
	}
	return none
}

fn jpeg_exif_word(b []u8, p int, little bool) u16 {
	return if little { u16(b[p]) | u16(b[p + 1]) << 8 } else { u16(b[p]) << 8 | u16(b[p + 1]) }
}

fn jpeg_exif_long(b []u8, p int, little bool) u32 {
	return if little {
		u32(b[p]) | u32(b[p + 1]) << 8 | u32(b[p + 2]) << 16 | u32(b[p + 3]) << 24
	} else {
		u32(b[p]) << 24 | u32(b[p + 1]) << 16 | u32(b[p + 2]) << 8 | u32(b[p + 3])
	}
}
