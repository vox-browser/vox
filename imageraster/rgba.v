module imageraster

import math
import cpuraster

pub struct Image {
pub:
	width  int
	height int
	pixels []u8
}

// Decode requests use a power-of-two size, rounded up in each dimension.
// The CPU resize chooses its own mip from that rounded size before filtering.
pub fn decode_size(width int, height int, target_width f64, target_height f64) ?(int, int) {
	if width <= 0 || height <= 0 || width > 4096 || height > 4096
		|| width * height > 4 * 1024 * 1024 || target_width <= 0 || target_height <= 0
		|| math.is_nan(target_width) || math.is_nan(target_height)
		|| math.is_inf(target_width, 0) || math.is_inf(target_height, 0) {
		return none
	}
	ratio := math.max(f64(width) / target_width, f64(height) / target_height)
	if ratio <= 1 { return none }
	mut divisor := 1
	for divisor < 4096
		&& f64((width + divisor * 2 - 1) / (divisor * 2)) >= target_width
		&& f64((height + divisor * 2 - 1) / (divisor * 2)) >= target_height {
		divisor *= 2
	}
	return math.max(1, (width + divisor - 1) / divisor), math.max(1, (height + divisor - 1) / divisor)
}

// Retain the complete CPU mip chain for the image shader's trilinear filter.
pub fn mip_chain(source Image) ?[]Image {
	if source.width <= 0 || source.height <= 0 || source.width > 4096 || source.height > 4096
		|| source.width * source.height > 4 * 1024 * 1024 || source.pixels.len != source.width * source.height * 4 {
		return none
	}
	mut levels := [source]
	for levels.last().width > 1 || levels.last().height > 1 {
		levels << halve(levels.last())?
	}
	return levels
}

pub fn decode_rgba(source []u8, width int, height int, decoded_width int, decoded_height int) ?Image {
	if width <= 0 || height <= 0 || width > 4096 || height > 4096
		|| width * height > 4 * 1024 * 1024 || source.len != width * height * 4
		|| decoded_width <= 0 || decoded_height <= 0
		|| decoded_width > width || decoded_height > height {
		return none
	}
	pixels := cpuraster.premultiply_rgba_copy(source, width, height)?
	mut image := Image{ width: width, height: height, pixels: pixels }
	// Match Chromium's legacy Skia mip selection for rounded decode extents.
	sx, sy := f32(decoded_width) / f32(width), f32(decoded_height) / f32(height)
	scale := f32(math.sqrt(f64(sx * sy)))
	mut divisor := 1
	for f32(divisor * 2) * scale <= 1 && divisor < 4096 {
		image = halve(image)?
		divisor *= 2
	}
	return resize(image, decoded_width, decoded_height)
}

fn halve(source Image) ?Image {
	level := cpuraster.build_image_mipmap(cpuraster.CanvasBitmap{
		pixels:        source.pixels
		width:         source.width
		height:        source.height
		pitch:         source.width * 4
		premultiplied: true
	}, 1)?
	return Image{width: level.width, height: level.height, pixels: level.pixels}
}

fn resize(source Image, width int, height int) Image {
	if source.width == width && source.height == height { return source }
	output := cpuraster.resize_premultiplied_rgba(source.pixels, source.width, source.height, width, height) or { return Image{} }
	return Image{ width: width, height: height, pixels: output }
}

// A full sRGB background tile uses the same rounded decode as an image
// upload. Filter premultiplied pixels at the final snapped size, leaving
// stronger residual minification and color conversion to the regular painter.
pub fn png_background_pixels(bytes []u8, rgba []u8, width int, height int, tw int, th int) ?[]u8 {
	if tw <= 0 || th <= 0 || tw > width / 2 || th > height / 2 { return none }
	profile := png_sampling_profile(bytes)?
	if profile.gamma != 0 { return none }
	dw, dh := decode_size(width, height, f64(tw), f64(th))?
	if f64(dw) / tw >= math.sqrt2 || f64(dh) / th >= math.sqrt2 { return none }
	image := decode_rgba(rgba, width, height, dw, dh)?
	if dw == tw && dh == th { return image.pixels }
	return cpuraster.resize_premultiplied_rgba(image.pixels, dw, dh, tw, th)
}
