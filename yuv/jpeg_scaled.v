module yuv

import math
import cpuraster
import imageraster

// A single background tile may expose only a fractional rectangle of a
// decoded JPEG. Choose the decode size for the complete scaled image, then
// sample the visible subset in that texture before converting to RGB.
pub fn jpeg_background_pixels(planes []u8, width int, height int, subsampled bool,
	source [4]f64, tw int, th int) ?[]u8 {
	if tw <= 0 || th <= 0 || tw > 2048 || th > 2048 || source.any(!math.is_finite(it) || it < 0)
		|| source[2] < 2 * tw || source[3] < 2 * th
		|| source[0] + source[2] > width || source[1] + source[3] > height {
		return none
	}
	full_width := f64(tw) * width / source[2]
	full_height := f64(th) * height / source[3]
	dw, dh := imageraster.decode_size(width, height, full_width, full_height) or { return none }
	// More severe residual minification needs another mip level.
	if dw / full_width >= math.sqrt2 || dh / full_height >= math.sqrt2 { return none }
	data := jpeg_scaled_planes(planes, width, height, dw, dh, subsampled) or { return none }
	n := dw * dh
	ys, us, vs := data[..n], data[n..2 * n], data[2 * n..]
	mut pixels := []u8{len: tw * th * 4}
	for y in 0 .. th {
		sy := (source[1] + (y + 0.5) * source[3] / th) * dh / height - 0.5
		for x in 0 .. tw {
			sx := (source[0] + (x + 0.5) * source[2] / tw) * dw / width - 0.5
			yy := jpeg_plane_sample(ys, dw, dh, sx, sy)
			u := jpeg_plane_sample(us, dw, dh, sx, sy) - 128
			v := jpeg_plane_sample(vs, dw, dh, sx, sy) - 128
			i := (y * tw + x) * 4
			pixels[i] = jpeg_rgb_byte(yy + 1.402 * v)
			pixels[i + 1] = jpeg_rgb_byte(yy - 0.344136 * u - 0.714136 * v)
			pixels[i + 2] = jpeg_rgb_byte(yy + 1.772 * u)
			pixels[i + 3] = 255
		}
	}
	return pixels
}

// Preserve independent full-range components until the GPU's final sample.
pub fn jpeg_scaled_upload(planes []u8, width int, height int, tw int, th int, subsampled bool) ?[]u8 {
	scaled := jpeg_scaled_planes(planes, width, height, tw, th, subsampled) or { return none }
	size := tw * th
	mut packed := []u8{len: size * 4}
	for i in 0 .. size {
		packed[i * 4] = scaled[i]
		packed[i * 4 + 1] = scaled[size + i]
		packed[i * 4 + 2] = scaled[size * 2 + i]
		packed[i * 4 + 3] = 255
	}
	return packed
}

// Chromium's scaled YUV decode promotes chroma to 4:4:4 at the upload size.
// Filter each plane before RGB conversion; filtering converted RGB changes
// both chroma reconstruction and clipping of out-of-gamut samples.
pub fn jpeg_scaled_rgba(planes []u8, width int, height int, target_width int,
	target_height int, subsampled bool) ?[]u8 {
	scaled := jpeg_scaled_planes(planes, width, height, target_width, target_height, subsampled) or { return none }
	if target_width == width && target_height == height {
		return jpeg_bilinear_rgba(planes, width, height, subsampled)
	}
	return jpeg_bilinear_rgba(scaled, target_width, target_height, false)
}

// Retain fractional RGB until texture coverage and destination blending.
pub fn jpeg_scaled_colors(planes []u8, width int, height int, tw int, th int, subsampled bool) ?[]f32 {
	scaled := jpeg_scaled_planes(planes, width, height, tw, th, subsampled) or { return none }
	size := tw * th
	mut out := []f32{len: size * 4}
	for i in 0 .. size {
		yy, u, v := f64(scaled[i]), f64(scaled[size + i]) - 128, f64(scaled[size * 2 + i]) - 128
		for c, value in [yy + 1.402 * v, yy - .344136 * u - .714136 * v, yy + 1.772 * u, f64(255)] {
			out[i * 4 + c] = f32(math.max(0, math.min(255, value)) / 255)
		}
	}
	return out
}

fn jpeg_scaled_planes(planes []u8, width int, height int, target_width int, target_height int, subsampled bool) ?[]u8 {
	if width <= 0 || height <= 0 || width > 4096 || height > 4096 || width * height > 4 * 1024 * 1024
		|| target_width <= 0 || target_height <= 0 || target_width > width || target_height > height {
		return none
	}
	// TurboJPEG packs unpadded luma followed by two ceil-sized 4:2:0 planes.
	cw, ch := if subsampled { (width + 1) / 2 } else { width }, if subsampled {
		(height + 1) / 2
	} else {
		height
	}
	ys, cs := width * height, cw * ch
	if planes.len != ys + 2 * cs { return none }
	mut scaled := jpeg_scale_plane(planes[..ys], width, height, target_width, target_height) or { return none }
	scaled << jpeg_scale_plane(planes[ys..ys + cs], cw, ch, target_width, target_height) or { return none }
	scaled << jpeg_scale_plane(planes[ys + cs..], cw, ch, target_width, target_height) or { return none }
	return scaled
}

fn jpeg_scale_plane(source []u8, width int, height int, tw int, th int) ?[]u8 {
	// Borrow the input until a mip or resize produces its own output.
	mut data := unsafe { source }
	mut w, mut h := width, height
	// Chromium enables Skia's legacy anisotropic mip selection: use the
	// geometric mean, preserving f32 rounding at power-of-two boundaries.
	sx, sy := f32(tw) / f32(width), f32(th) / f32(height)
	scale := f32(math.sqrt(f64(sx * sy)))
	mut divisor := 1
	for f32(divisor * 2) * scale <= 1 {
		data = cpuraster.halve_mipmap_plane(data, w, h)?
		w = math.max(1, w / 2)
		h = math.max(1, h / 2)
		divisor *= 2
	}
	if w == tw && h == th {
		// The caller appends the other planes to this owned array.
		return if divisor == 1 { source.clone() } else { data }
	}
	// SkYUVAPixmapInfo selects Gray8 for single-channel unorm8 CPU planes.
	return cpuraster.resize_gray8(data, w, h, tw, th)
}
