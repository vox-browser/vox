module main

import cpuraster
import fastsha256
import gg
import ggshape
import hash
import imageraster
import math
import os
import painting
import platform
import yuv

// Quartz expands a fractional source crop to whole texels before scaling it.
// Resolve minified tiles at the snapped destination size so the native
// draw only clips and composites the already sampled pixels.
fn (mut app BrowserApp) sampled_background_tile(image &gg.Image, url string, source painting.Rect,
	destination painting.Rect, strict bool) ?&gg.Image {
	if image.path != '' || image.nr_channels != 6 || image.width < 1 || image.height < 1
		|| destination.width < 1 || destination.height < 1
		|| image.width > 4096 || image.height > 4096 || image.width * image.height > 4 * 1024 * 1024
		|| C.native_raster_device_pixel_ratio() != 1 { return none }
	tw, th := int(destination.width), int(destination.height)
	crop := [source.x, source.y, source.width, source.height]!
	if tw > 2048 || th > 2048 || source.width < tw || source.height < th
		|| (source.width == tw && source.height == th) { return none }
	half_size := source.width >= tw * 2 && source.height >= th * 2
	mut scratch := platform.begin_thread_scratch('Background image sampling')
	defer { scratch.finish() }
	bytes := app.background_image_decode_bytes(url) or { return none }
	if bytes.len < 4 { return none }
	jpeg := bytes[0] == 255 && bytes[1] == 216
	if !jpeg && (bytes[0] != 137 || image.data == unsafe { nil } || app.document == unsafe { nil }
		|| source.width <= tw || source.height <= th
		|| app.document.rendering_device_pixel_ratio() != 1) { return none }
	if jpeg && !half_size && !yuv.jpeg_native_crop_supported(image.width, image.height, crop, tw, th) {
		return none
	}
	digest := fastsha256.sum(bytes).hex()
	mut original := false
	mut decode := [2]int{}
	if jpeg && half_size {
		original = app.jpeg_decode_history.select_decode(app.navigation_generation, url,
			image.width, image.height, f64(tw) * image.width / source.width,
			f64(th) * image.height / source.height, yuv.jpeg_background_subset(image.width, image.height, crop))
	} else if !jpeg {
		dw, dh := imageraster.decode_size(image.width, image.height, f64(tw) * image.width / source.width,
			f64(th) * image.height / source.height) or { return none }
		requested := [dw, dh]!
		required := if yuv.jpeg_background_subset(image.width, image.height, crop) {
			[image.width, image.height]!
		} else {
			requested
		}
		resource := app.png_background_resource(url, digest)
		decode = app.png_background_history.select_decode(resource, requested, required)
	}
	key := '\x00sampled-background:${original}:${decode}:${strict}:${digest}:${tw}x${th}:${crop}'
	for i in 0 .. app.sampled_background_tiles.len {
		if app.sampled_background_tiles[i].key == key {
			return &app.sampled_background_tiles[i].image
		}
	}
	pixels := if jpeg {
		jpeg_background_pixels(bytes, image, crop, tw, th, original) or { return none }
	} else {
		rgba := unsafe { (&u8(image.data)).vbytes(image.width * image.height * 4) }
		sampled_png_background_pixels(bytes, rgba, image.width, image.height, crop, tw, th, decode, strict) or { return none }
	}
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut tile := &app.sampled_background_tiles[app.next_sampled_background_tile]
	app.next_sampled_background_tile = (app.next_sampled_background_tile + 1) % app.sampled_background_tiles.len
	tile.key = key.clone()
	tile.pixels.clear()
	tile.pixels << pixels
	tile.image = gg.Image{ width: tw, height: th, nr_channels: 5, ok: true, data: tile.pixels.data }
	if os.getenv('VOX_DIAGNOSTIC_PNG') != '' {
		kind := if jpeg { 'JPEG' } else { 'PNG' }
		eprintln('VOX_${kind}_BACKGROUND ${image.width}x${image.height} -> ${tw}x${th} crop=${crop}')
	}
	return &tile.image
}

// Match the document, navigation and compositor isolation of sampled_png_decode.
// The tile cache also checks the complete content digest and selected dimensions.
fn (app &BrowserApp) png_background_resource(url string, digest string) u64 {
	scope := '${u64(voidptr(app.document))}:${app.navigation_generation}:${png_decode_scope.scope}:${digest}'
	return hash.sum64_string(url, hash.sum64_string(scope, 0))
}

// Keep a subpixel source crop through decode and filtering. The tile surface
// itself clips the expanded image, leaving the caller's rounded clip intact.
fn sampled_png_background_pixels(bytes []u8, rgba []u8, width int, height int,
	crop [4]f64, tw int, th int, decode [2]int, strict bool) ?[]u8 {
	if tw <= 0 || th <= 0 || tw > 2048 || th > 2048
		|| crop.any(!math.is_finite(it) || it < 0) || crop[2] <= tw || crop[3] <= th
		|| crop[0] + crop[2] > width || crop[1] + crop[3] > height { return none }
	dw, dh := decode[0], decode[1]
	if crop == [f64(0), 0, f64(width), f64(height)]! && dw < tw * math.sqrt2 && dh < th * math.sqrt2 {
		if pixels := imageraster.png_background_pixels(bytes, rgba, width, height, tw, th) {
			return pixels
		}
	}
	profile := imageraster.png_sampling_profile(bytes) or { return none }
	if profile.gamma != 0 { return none }
	image := imageraster.decode_rgba(rgba, width, height, dw, dh) or { return none }
	if strict {
		scale_x, scale_y := f64(dw) / width, f64(dh) / height
		subset := [crop[0] * scale_x, crop[1] * scale_y, crop[2] * scale_x, crop[3] * scale_y]!
		return cpuraster.downsample_rgba_subset(image.pixels, dw, dh, subset, tw, th)
	}
	sx, sy := tw / crop[2], th / crop[3]
	fw, fh := width * sx, height * sy
	mut pixels := []u8{len: tw * th * 4}
	if ggshape.draw_sampled_rgba_clipped(pixels.data, i32(tw), i32(th), i32(tw * 4), 0,
		image.pixels, dw, dh, f32(-crop[0] * sx), f32(-crop[1] * sy), f32(fw), f32(fh),
		1, width, height, [12]f32{}, false) == 0 { return none }
	swap_document_raster_channels(pixels.data, i32(tw), i32(th), i32(tw * 4))
	return pixels
}
