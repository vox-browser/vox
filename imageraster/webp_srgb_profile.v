module imageraster

import math

// A conservative subset of SkColorSpace's sRGB canonicalization: RGB/XYZ
// matrix profiles with parametric or sampled sRGB curves. Inspect the numerical tags,
// never the profile's description, producer, date or encoded-image identity.
// LUTs, CICP and other transfer functions keep the color-managed decoder.
pub fn webp_lossless_srgb_profile(bytes []u8) bool {
	return webp_static_srgb_profile(bytes, false)
}

// Opaque VP8 can also avoid an unnecessary color-managed RGB decode. Keep
// this separate from lossless upload eligibility: tagged lossy images still
// retain the ordinary RGB painter, not the untagged YUV sampler.
pub fn webp_srgb_profile(bytes []u8) bool {
	return webp_static_srgb_profile(bytes, true)
}

fn webp_static_srgb_profile(bytes []u8, allow_lossy bool) bool {
	if bytes.len < 30 || bytes[..4].bytestr() != 'RIFF'
		|| bytes[8..16].bytestr() != 'WEBPVP8X' || webp_le32(bytes, 16) != 10
		|| u64(webp_le32(bytes, 4)) + 8 != u64(bytes.len)
		|| bytes[20] & 32 == 0 || bytes[20] & 0xc3 != 0
		|| bytes[21..24] != [u8(0), 0, 0] { return false }
	mut profile, mut image := false, false
	mut at := 30
	for at + 8 <= bytes.len {
		size := u64(webp_le32(bytes, at + 4))
		end := u64(at) + 8 + size
		if end + (size & 1) > u64(bytes.len) { return false }
		kind := bytes[at..at + 4].bytestr()
		if kind == 'ICCP' {
			if profile || image || size > 16 * 1024 * 1024
				|| !icc_matrix_is_srgb(bytes[at + 8..int(end)]) { return false }
			profile = true
		} else if kind == 'VP8L' {
			if image || size < 5 || bytes[at + 8] != 0x2f
				|| bytes[at + 12] & 0xe0 != 0 { return false }
			image = true
		} else if kind == 'VP8 ' && allow_lossy && bytes[20] & 16 == 0 {
			if image || size < 10 || bytes[at + 8] & 1 != 0
				|| bytes[at + 11..at + 14] != [u8(0x9d), 1, 0x2a] { return false }
			image = true
		} else if kind !in ['EXIF', 'XMP '] {
			return false
		}
		at = int(end + (size & 1))
	}
	return at == bytes.len && profile && image
}

fn webp_le32(bytes []u8, at int) u32 {
	return u32(bytes[at]) | u32(bytes[at + 1]) << 8 | u32(bytes[at + 2]) << 16
		| u32(bytes[at + 3]) << 24
}

fn icc_fixed(bytes []u8, at int) f32 {
	return f32(i32(png_u32(bytes, at))) / 65536
}

fn icc_matrix_is_srgb(bytes []u8) bool {
	return icc_matrix_matches_srgb(bytes, f32(1.0 / 4096))
}

// JPEG encoders use slightly different D50 adaptations of the sRGB primaries.
// Allow up to 32 fixed-point units for the matrix only, keeping the same
// transfer curve, tag and color-space checks as the WebP path.
pub fn jpeg_icc_is_srgb(bytes []u8) bool {
	return icc_matrix_matches_srgb(bytes, f32(1.0 / 2048))
}

fn icc_matrix_matches_srgb(bytes []u8, matrix_tolerance f32) bool {
	if bytes.len < 132 || png_u32(bytes, 0) != u32(bytes.len)
		|| bytes[8] !in [u8(2), 4] || bytes[12..16].bytestr() !in ['mntr', 'scnr']
		|| bytes[16..24].bytestr() != 'RGB XYZ ' || bytes[36..40].bytestr() != 'acsp'
		|| png_u32(bytes, 64) > 3 { return false }
	count := u64(png_u32(bytes, 128))
	table_end := 132 + count * 12
	if count > 1024 || table_end > u64(bytes.len) { return false }
	// Column-major sRGB-to-XYZD50, using Skia/skcms's ICC fixed-point matrix.
	xyz := [f32(0.436065674), 0.222488403, 0.013916016,
		0.385147095, 0.716873169, 0.097076416,
		0.143066406, 0.060607910, 0.714096069]!
	mut seen := u32(0)
	mut tags := map[string]bool{}
	for i in 0 .. int(count) {
		at := 132 + 12 * i
		kind := bytes[at..at + 4].bytestr()
		start, size := u64(png_u32(bytes, at + 4)), u64(png_u32(bytes, at + 8))
		if start < table_end || start & 3 != 0 || size < 8 || start + size > u64(bytes.len)
			|| kind in tags { return false }
		tags[kind] = true
		// Avoid overriding higher-priority color representations or LUTs.
		if kind in ['A2B0', 'A2B1', 'A2B2', 'B2A0', 'B2A1', 'B2A2', 'D2B0',
			'D2B1', 'D2B2', 'D2B3', 'B2D0', 'B2D1', 'B2D2', 'B2D3', 'cicp'] {
			return false
		}
		data := bytes[int(start)..int(start + size)]
		if kind in ['rXYZ', 'gXYZ', 'bXYZ'] {
			column := if kind == 'rXYZ' { 0 } else if kind == 'gXYZ' { 1 } else { 2 }
			if size != 20 || data[..8] != 'XYZ \x00\x00\x00\x00'.bytes() { return false }
			for row in 0 .. 3 {
				if math.abs(icc_fixed(data, 8 + row * 4) - xyz[column * 3 + row]) >= matrix_tolerance { return false }
			}
			seen |= u32(1) << column
		} else if kind in ['rTRC', 'gTRC', 'bTRC'] {
			if !icc_curve_is_srgb(data) { return false }
			seen |= if kind == 'rTRC' { u32(8) } else if kind == 'gTRC' { u32(16) } else { u32(32) }
		}
	}
	return seen == 63
}

fn icc_curve_is_srgb(bytes []u8) bool {
	if bytes.len < 12 { return false }
	if bytes[..4].bytestr() == 'para' { return icc_parametric_is_srgb(bytes) }
	if bytes[..8] != 'curv\x00\x00\x00\x00'.bytes() { return false }
	count := u64(png_u32(bytes, 8))
	// Sparse endpoint tables cannot establish the shape between their knots.
	if count < 256 || count > 4096 || 12 + count * 2 != u64(bytes.len) { return false }
	mut previous := -1
	for i in 0 .. int(count) {
		value := int(bytes[12 + i * 2]) * 256 + int(bytes[13 + i * 2])
		if value < previous { return false }
		previous = value
		x := f64(i) / f64(count - 1)
		expected := if x <= .04045 { x / 12.92 } else { math.pow((x + .055) / 1.055, 2.4) }
		if math.abs(f64(value) / 65535 - expected) >= 1.0 / 4096 { return false }
	}
	return true
}

fn icc_parametric_is_srgb(bytes []u8) bool {
	if bytes.len < 12 || bytes[..8] != 'para\x00\x00\x00\x00'.bytes()
		|| bytes[8] != 0 || bytes[9] !in [u8(3), 4] || bytes[10] != 0 || bytes[11] != 0 {
		return false
	}
	count := if bytes[9] == 3 { 5 } else { 7 }
	if bytes.len != 12 + 4 * count { return false }
	expected := [f32(2.4), f32(1.0 / 1.055), f32(0.055 / 1.055), f32(1.0 / 12.92), 0.04045, 0, 0]!
	for i in 0 .. count {
		// Stricter than SkColorSpace's 0.001 coefficient comparison.
		if math.abs(icc_fixed(bytes, 12 + 4 * i) - expected[i]) >= f32(1.0 / 4096) { return false }
	}
	return true
}
