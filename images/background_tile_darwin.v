module main

import fastsha256
import gg
import imageraster
import os
import painting
import platform
import yuv

// Quartz expands a fractional source crop to whole texels before scaling it.
// Resolve minified tiles at the snapped destination size so the native
// draw only clips and composites the already sampled pixels.
fn (mut app BrowserApp) sampled_background_tile(image &gg.Image, url string, source painting.Rect,
	destination painting.Rect) ?&gg.Image {
	if image.path != '' || image.nr_channels != 6 || image.width < 1 || image.height < 1
		|| destination.width < 1 || destination.height < 1
		|| image.width > 4096 || image.height > 4096 || image.width * image.height > 4 * 1024 * 1024
		|| C.native_raster_device_pixel_ratio() != 1 { return none }
	tw, th := int(destination.width), int(destination.height)
	crop := [source.x, source.y, source.width, source.height]!
	if (source.width < destination.width * 2 || source.height < destination.height * 2)
		&& !yuv.jpeg_native_crop_supported(image.width, image.height, crop, tw, th) { return none }
	mut scratch := platform.begin_thread_scratch('Background image sampling')
	defer { scratch.finish() }
	bytes := app.background_image_decode_bytes(url) or { return none }
	if bytes.len < 4 { return none }
	jpeg := bytes[0] == 255 && bytes[1] == 216
	if !jpeg && (bytes[0] != 137 || image.data == unsafe { nil } || app.document == unsafe { nil }
		|| source != painting.Rect{0, 0, f64(image.width), f64(image.height)}
		|| app.document.rendering_device_pixel_ratio() != 1) { return none }
	mut original := false
	if jpeg && source.width >= 2 * tw && source.height >= 2 * th {
		original = app.jpeg_decode_history.select_decode(app.navigation_generation, url,
			image.width, image.height, f64(tw) * image.width / source.width,
			f64(th) * image.height / source.height, yuv.jpeg_background_subset(image.width, image.height, crop))
	}
	key := '\x00sampled-background:${original}:${fastsha256.sum(bytes).hex()}:${tw}x${th}:${crop}'
	for i in 0 .. app.sampled_background_tiles.len {
		if app.sampled_background_tiles[i].key == key {
			return &app.sampled_background_tiles[i].image
		}
	}
	pixels := if jpeg {
		jpeg_background_pixels(bytes, image, crop, tw, th, original) or { return none }
	} else {
		rgba := unsafe { (&u8(image.data)).vbytes(image.width * image.height * 4) }
		imageraster.png_background_pixels(bytes, rgba, image.width, image.height, tw, th) or { return none }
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
