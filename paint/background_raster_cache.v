module main

import cpuraster
import css
import layout
import os
import painting

const disable_portable_background_reuse = os.getenv('VOX_DISABLE_PORTABLE_BACKGROUND_REUSE') == '1'

// Every input of a gradient's device pixels. Angled and radial gradients
// interpolate a color per pixel, which took most of each frame on pages with a
// large hero background although only an animation elsewhere had changed.
struct PortableBackgroundRasterKey {
	bounds           painting.IntRect
	inverse          painting.Affine
	tiles            []PortableBackgroundTile
	has_gradient     bool
	gradient         layout.LinearGradient
	gradient_layer   bool
	fill             css.Color
	opacity          f64
	has_clip         bool
	clip             cpuraster.RasterClip
}

struct PortableBackgroundRaster {
	key    PortableBackgroundRasterKey
	pixels []u8
mut:
	used bool
}

fn portable_background_raster_key(command &layout.PaintCommand, bounds painting.IntRect,
	inverse painting.Affine, tiles []PortableBackgroundTile, fill css.Color, opacity f64,
	rounded_clip ?cpuraster.RasterClip) PortableBackgroundRasterKey {
	mut has_gradient := false
	mut gradient := layout.LinearGradient{}
	if value := command.gradient {
		has_gradient = true
		gradient = *value
	}
	mut has_clip := false
	mut clip := cpuraster.RasterClip{}
	if value := rounded_clip {
		has_clip = true
		clip = value
	}
	return PortableBackgroundRasterKey{
		bounds:         bounds
		inverse:        inverse
		tiles:          tiles
		has_gradient:   has_gradient
		gradient:       gradient
		gradient_layer: command.gradient_background_layer
		fill:           fill
		opacity:        opacity
		has_clip:       has_clip
		clip:           clip
	}
}

fn (mut app BrowserApp) retained_portable_background(key PortableBackgroundRasterKey) ?[]u8 {
	for index in 0 .. app.portable_background_rasters.len {
		if app.portable_background_rasters[index].key == key {
			app.portable_background_rasters[index].used = true
			return app.portable_background_rasters[index].pixels
		}
	}
	return none
}

fn (mut app BrowserApp) retain_portable_background(key PortableBackgroundRasterKey, pixels []u8) {
	// A document arena would reclaim the key and pixels with the document.
	$if !prealloc {
		app.portable_background_rasters << PortableBackgroundRaster{
			key:    key
			pixels: pixels
			used:   true
		}
	}
}

// Keep only the rasters of the replay that just finished, so the cache never
// holds more than one frame's visible backgrounds.
fn (mut app BrowserApp) finish_portable_background_rasters() {
	mut kept := 0
	for index in 0 .. app.portable_background_rasters.len {
		mut raster := app.portable_background_rasters[index]
		if !raster.used { continue }
		raster.used = false
		app.portable_background_rasters[kept] = raster
		kept++
	}
	if kept == app.portable_background_rasters.len { return }
	for index in kept .. app.portable_background_rasters.len {
		// Truncation alone would leave the pixels reachable from the array.
		app.portable_background_rasters[index] = PortableBackgroundRaster{}
	}
	app.portable_background_rasters.trim(kept)
}
