module painting

fn test_transparent_box_shadows_emit_no_paint_operations() {
	converter := new_device_pixel_converter(1) or { panic(err) }
	for placement in [ShadowPlacement.outer, .inner] {
		layers := [ShadowData{color: Color{a: 0}, blur_radius: 4, spread_distance: 2, placement: placement}]
		assert resolve_box_shadows(Rect{0, 0, 10, 10}, BorderRadiiData{}, layers, converter).len == 0
	}
}

fn test_spread_that_collapses_an_outer_shadow_emits_no_operation() {
	converter := new_device_pixel_converter(1) or { panic(err) }
	for spread in [-5.0, -6.0] {
		layers := [ShadowData{color: Color{r: 255}, blur_radius: 10, spread_distance: spread}]
		assert resolve_box_shadows(Rect{0, 0, 10, 20}, BorderRadiiData{}, layers, converter).len == 0
	}
	layers := [ShadowData{color: Color{r: 255}, blur_radius: 10, spread_distance: -4}]
	assert resolve_box_shadows(Rect{0, 0, 10, 20}, BorderRadiiData{}, layers, converter).len == 1
}
