module main

import fastsha256
import gg
import imageraster
import layout
import painting
import platform
import yuv
import os

fn C.native_decode_jpeg_yuv_for_scaled_paint(bytes &u8, length uint, width &i32, height &i32,
	size &i32, chroma_subsampling &i32) &u8

fn jpeg_background_pixels(bytes []u8, image &gg.Image, crop [4]f64, tw int, th int, original bool) ?[]u8 {
	if !yuv.jpeg_scaled_paint_supported(bytes) { return none }
	mut w, mut h, mut size, mut sampling := i32(0), i32(0), i32(0), i32(0)
	planes := C.native_decode_jpeg_yuv_for_scaled_paint(bytes.data, uint(bytes.len), &w, &h,
		&size, &sampling)
	if planes == unsafe { nil } { return none }
	defer { C.native_free_jpeg_pixels(planes) }
	if w != image.width || h != image.height { return none }
	return yuv.jpeg_background_pixels(unsafe { planes.vbytes(size) }, w, h, sampling == 2,
		crop, tw, th, original_planes: original)
}

// The plane-scaling path is limited to small circular minified avatars.
// Other image geometry, color profiles and sampling modes retain replay.
fn (mut app BrowserApp) draw_sampled_jpeg(command &layout.PaintCommand, image &gg.Image, url string,
	destination painting.IntRect, source [4]f32, clip [12]f32, matrix [6]f64,
	page_x f32, page_y f32, scroll_y f64, nearest bool) bool {
	if app.document == unsafe { nil } || app.document.font_rendering_policy() != .chromium
		|| command.apply_force_dark_to_image || nearest || command.opacity != 1
		|| matrix[0] != 1 || matrix[1] != 0 || matrix[2] != 0 || matrix[3] != 1
		|| source != [f32(0), 0, f32(image.width), f32(image.height)]!
		|| destination.width != destination.height || destination.width > 32 || destination.width <= 0
		|| image.width < destination.width * 2 || image.height < destination.height * 2
		|| clip[0] != f32(destination.x) || clip[1] != f32(destination.y)
		|| clip[2] != f32(destination.width) || clip[3] != f32(destination.height) {
		return false
	}
	for radius in clip[4..] { if radius != f32(destination.width) * .5 { return false } }
	dw, dh := imageraster.decode_size(image.width, image.height, f64(destination.width), f64(destination.height)) or { return false }
	bytes := app.background_image_decode_bytes(url) or { return false }
	if bytes.len < 4 || bytes[0] != 255 || bytes[1] != 216 { return false }
	key := '\x00scaled-planar-jpeg:${fastsha256.sum(bytes).hex()}:${dw}x${dh}'
	mut decoded := &gg.Image{}
	if id := app.background_image_ids[key] {
		decoded = app.ctx.get_cached_image_by_idx(id)
	} else {
		if !yuv.jpeg_scaled_paint_supported(bytes) { return false }
		mut w, mut h, mut size, mut sampling := i32(0), i32(0), i32(0), i32(0)
		planes := C.native_decode_jpeg_yuv_for_scaled_paint(bytes.data, uint(bytes.len), &w, &h,
			&size, &sampling)
		if planes == unsafe { nil } { return false }
		defer { C.native_free_jpeg_pixels(planes) }
		if w != image.width || h != image.height { return false }
		pixels := yuv.jpeg_scaled_upload(unsafe { planes.vbytes(size) }, w, h, dw, dh, sampling == 2) or { return false }
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		retained := pixels.clone()
		mut uploaded := gg.Image{ width: dw, height: dh, nr_channels: 5, ok: true, data: retained.data }
		uploaded.id = app.ctx.cache_image(uploaded)
		app.background_image_ids[key.clone()] = uploaded.id
		decoded = app.ctx.get_cached_image_by_idx(uploaded.id)
	}
	mut clipping := unsafe { clip }
	clipping[0] += f32(matrix[4])
	clipping[1] += f32(matrix[5])
	drawn := C.native_draw_sampled_png(decoded.data, i32(dw), i32(dh), i32(image.width), i32(image.height), 6,
		f32(destination.x) + f32(matrix[4]), f32(destination.y) + f32(matrix[5]), f32(destination.width), f32(destination.height), &clipping[0], page_x, page_y, f32(scroll_y), f32(app.ctx.width), f32(app.ctx.height)) != 0
	if drawn && os.getenv('VOX_DIAGNOSTIC_PNG') != '' {
		eprintln('VOX_SCALED_JPEG ${image.width}x${image.height}->${dw}x${dh}')
	}
	return drawn
}
