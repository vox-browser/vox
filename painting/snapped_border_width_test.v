module painting

fn test_snapped_border_width_does_not_gain_a_pixel_from_css_rounding() {
	converter := new_device_pixel_converter(1.5) or { panic(err) }
	// 43/64 CSS px is the fixed-point representation of a one-device-pixel
	// border at 1.5x; enclosing it would incorrectly turn it into two pixels.
	assert converter.border_width_device_pixels(43.0 / 64.0) == 1
	assert converter.border_width_device_pixels(0.01) == 1
	assert converter.border_width_device_pixels(0) == 0
	assert converter.border_width_device_pixels(85.0 / 64.0) == 2
	borders := BordersData{
		top: BorderData{Color{}, .solid, 43.0 / 64.0}
		right: BorderData{Color{}, .solid, 85.0 / 64.0}
		bottom: BorderData{Color{}, .solid, 0.01}
	}
	actual := borders.to_device_pixels(converter)
	assert actual.top.width == 1
	assert actual.right.width == 2
	assert actual.bottom.width == 1
	assert actual.left.width == 0
}
