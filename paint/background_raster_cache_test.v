module main

import cpuraster
import css
import layout
import painting

fn sample_background_key() PortableBackgroundRasterKey {
	rect := painting.Rect{0, 0, 40, 30}
	return PortableBackgroundRasterKey{
		bounds:       painting.IntRect{0, 0, 40, 30}
		inverse:      painting.Affine{ a: 1, d: 1 }
		tiles:        [PortableBackgroundTile{rect, rect, rect}]
		has_gradient: true
		gradient:     layout.LinearGradient{
			stops:                [
				layout.GradientStop{css.Color{1, 2, 3, 255}, 0},
				layout.GradientStop{css.Color{4, 5, 6, 255}, 1},
			]
			interpolation_method: css.ColorInterpolationMethod(css.RectangularColorSpace.srgb)
			css_angle_degrees:    f64(135)
		}
		opacity:      1
	}
}

fn test_background_rasters_are_reused_only_for_equal_inputs() {
	mut app := &BrowserApp{}
	key := sample_background_key()
	app.retain_portable_background(key, [u8(7)])
	// Rebuilding the display list yields equal values in new allocations.
	assert app.retained_portable_background(sample_background_key()) or { []u8{} } == [u8(7)]
	for changed in [
		PortableBackgroundRasterKey{ ...key, bounds: painting.IntRect{0, 1, 40, 30} },
		PortableBackgroundRasterKey{ ...key, inverse: painting.Affine{ a: 1, d: 1, e: 0.5 } },
		PortableBackgroundRasterKey{ ...key, tiles: [] },
		PortableBackgroundRasterKey{ ...key, has_gradient: false },
		PortableBackgroundRasterKey{ ...key, gradient: layout.LinearGradient{
			...key.gradient
			css_angle_degrees: f64(90)
		} },
		PortableBackgroundRasterKey{ ...key, gradient: layout.LinearGradient{
			...key.gradient
			interpolation_method: css.ColorInterpolationMethod(css.RectangularColorSpace.srgb_linear)
		} },
		PortableBackgroundRasterKey{ ...key, gradient: layout.LinearGradient{
			...key.gradient
			stops: [key.gradient.stops[0], layout.GradientStop{css.Color{4, 5, 7, 255}, 1}]
		} },
		PortableBackgroundRasterKey{ ...key, fill: css.Color{1, 0, 0, 1} },
		PortableBackgroundRasterKey{ ...key, opacity: 0.5 },
		PortableBackgroundRasterKey{ ...key, gradient_layer: true },
		PortableBackgroundRasterKey{ ...key, has_clip: true },
	] {
		assert app.retained_portable_background(changed) == none
	}
	shape := cpuraster.RoundedClipGeometry{
		rect:      cpuraster.Rect{0, 0, 40, 30}
		radii:     [f32(8), 8, 8, 8, 8, 8, 8, 8]!
		transform: cpuraster.Matrix{1, 0, 0, 1, 0, 0}
	}
	narrower := cpuraster.RoundedClipGeometry{ ...shape, rect: cpuraster.Rect{0, 0, 39, 30} }
	first := PortableBackgroundRasterKey{
		...key
		has_clip: true
		clip:     cpuraster.canvas_raster_clip(40, 30, [shape.path()])
	}
	app.retain_portable_background(first, [u8(8)])
	assert app.retained_portable_background(PortableBackgroundRasterKey{
		...key
		has_clip: true
		clip:     cpuraster.canvas_raster_clip(40, 30, [shape.path()])
	}) or { []u8{} } == [u8(8)]
	assert app.retained_portable_background(PortableBackgroundRasterKey{
		...key
		has_clip: true
		clip:     cpuraster.canvas_raster_clip(40, 30, [narrower.path()])
	}) == none
}

fn test_backgrounds_missing_from_a_replay_are_released() {
	mut app := &BrowserApp{}
	key := sample_background_key()
	other := PortableBackgroundRasterKey{ ...key, opacity: 0.5 }
	app.retain_portable_background(key, [u8(1)])
	app.retain_portable_background(other, [u8(2)])
	app.finish_portable_background_rasters()
	assert app.portable_background_rasters.len == 2
	assert app.retained_portable_background(other) or { []u8{} } == [u8(2)]
	app.finish_portable_background_rasters()
	assert app.portable_background_rasters.len == 1
	assert app.retained_portable_background(key) == none
	app.finish_portable_background_rasters()
	assert app.portable_background_rasters.len == 0
}
