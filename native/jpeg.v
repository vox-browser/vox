module main

import dom
import gg
import os
import processmetrics

fn C.native_decode_jpeg_yuv(bytes &u8, length uint, width &int, height &int, size &int, chroma_subsampling &int) &u8
fn C.native_decode_jpeg_rgba_with_owner(bytes &u8, length uint, width &i32, height &i32, pitch &i32, cached &i32) &u8
fn C.native_prepare_paint_jpeg(pixels &u8, size uint) i32
fn C.native_open_jpeg_rgba(bytes &u8, length uint, width &i32, height &i32) voidptr
fn C.native_read_jpeg_rgba(handle voidptr, bytes &u8, length uint, pixels &u8, width i32, height i32) bool
fn C.native_close_jpeg_rgba(handle voidptr)

const retain_jpeg_bitmap_pixel_copy = os.getenv('VOX_RETAIN_JPEG_BITMAP_PIXEL_COPY') == '1'

// Decode JPEG pixels with libjpeg-turbo's default islow IDCT and fancy chroma
// upsampling, as Chromium and upstream LibWeb do. Color-managed, CMYK and
// undecodable streams return none and keep the existing decoder.
fn native_jpeg_bitmap(bytes []u8) ?&dom.Bitmap_ {
	$if macos {
		if bytes.len < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8 || bytes[2] != 0xFF {
			return none
		}
		stage := processmetrics.begin_thread_instruction_substage('jpeg_bitmap_decode')
		defer { stage.finish() }
		if retain_jpeg_bitmap_pixel_copy {
			return native_jpeg_bitmap_with_pixel_copy(bytes)
		}
		mut width, mut height := i32(0), i32(0)
		length := uint(bytes.len)
		decoder := C.native_open_jpeg_rgba(bytes.data, length, &width, &height)
		if decoder == unsafe { nil } { return none }
		defer { C.native_close_jpeg_rgba(decoder) }
		pitch := int(width) * 4
		pixels := []u8{len: pitch * int(height)}
		if !C.native_read_jpeg_rgba(decoder, bytes.data, length, pixels.data, width, height) {
			unsafe { pixels.free() }
			return none
		}
		return &dom.Bitmap_{
			width:                    int(width)
			height:                   int(height)
			pitch:                    pitch
			data:                     pixels
			native_rows_are_top_down: true
		}
	} $else {
		_ = bytes
		return none
	}
}

fn native_jpeg_bitmap_with_pixel_copy(bytes []u8) ?&dom.Bitmap_ {
	$if macos {
		mut width, mut height, mut pitch := 0, 0, 0
		decoded := C.native_decode_jpeg_rgba(bytes.data, uint(bytes.len), &width, &height, &pitch)
		if decoded == unsafe { nil } { return none }
		defer { C.native_free_jpeg_pixels(decoded) }
		pixels := []u8{len: pitch * height}
		unsafe { vmemcpy(pixels.data, decoded, pixels.len) }
		return &dom.Bitmap_{width: width, height: height, pitch: pitch, data: pixels,
			native_rows_are_top_down: true}
	} $else {
		_ = bytes
		return none
	}
}

fn native_jpeg_paint_image(bytes []u8) ?gg.Image {
	$if macos {
		mut width, mut height, mut pitch, mut cached := i32(0), i32(0), i32(0), i32(0)
		decoded := C.native_decode_jpeg_rgba_with_owner(bytes.data, uint(bytes.len), &width,
			&height, &pitch, &cached)
		if decoded == unsafe { nil } { return none }
		mut pixels := unsafe { decoded }
		if cached == 0 {
			copied := []u8{len: int(pitch) * int(height)}
			unsafe { vmemcpy(copied.data, decoded, copied.len) }
			C.native_free_jpeg_pixels(decoded)
			pixels = copied.data
		}
		return gg.Image{width: int(width), height: int(height), nr_channels: 6,
			ok: true, data: pixels}
	} $else {
		_ = bytes
		return none
	}
}

fn prepare_background_image_pixels(image &gg.Image, native_rendering bool) bool {
	$if macos {
		if native_rendering && image.nr_channels == 6 && image.path == '' {
			return C.native_prepare_paint_jpeg(image.data, uint(image.width) * uint(image.height) * 4) != 0
		}
	}
	return true
}

// Chromium-policy documents hand 4:2:0 and 4:4:4 JPEG planes to the GPU as
// Chromium does, converting full-range BT.601 while sampling chroma
// bilinearly. Markers 9 (4:2:0) and 10 (4:4:4) identify the packed planes.
fn (mut app BrowserApp) chromium_jpeg_yuv_image(bytes []u8) ?gg.Image {
	$if macos {
		if !app.ctx.native_rendering || C.native_webp_yuv_paint_supported() == 0
			|| app.document == unsafe { nil } || app.document.font_rendering_policy() != .chromium {
			return none
		}
		mut width := 0
		mut height := 0
		mut size := 0
		mut chroma_subsampling := 0
		planes := C.native_decode_jpeg_yuv(bytes.data, uint(bytes.len), &width, &height, &size,
			&chroma_subsampling)
		if planes == unsafe { nil } {
			return none
		}
		mut data := []u8{len: size}
		unsafe { vmemcpy(data.data, planes, size) }
		C.native_free_jpeg_pixels(planes)
		mut image := gg.Image{
			width:       width
			height:      height
			nr_channels: if chroma_subsampling == 0 { 10 } else { 9 }
			ok:          true
			data:        data.data
		}
		image.id = app.ctx.cache_image(image)
		return image
	} $else {
		_ = bytes
		return none
	}
}
