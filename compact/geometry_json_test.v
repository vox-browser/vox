module main

import math
import strings
import x.json2

fn test_geometry_numbers_match_json2_encoding() {
	values := [0.0, -0.0, 1.0, -5.0, 2.5, 0.1 + 0.2, 123456.75, 1e-7, 1e21, 1e300, -1e-300,
		9007199254740991.0, 9007199254740992.0, 9007199254740994.0, -9007199254740994.0, math.nan(),
		math.inf(1), math.inf(-1)]
	for value in values {
		mut out := strings.new_builder(32)
		compact_write_json_number(mut out, value)
		assert out.str() == json2.encode(value), 'value ${value}'
	}
}

fn test_geometry_rect_json_matches_the_json2_map_encoding() {
	for rect in [[f64(8), 16, 784, 21], [8.5, -0.25, 100.125, 0.1 + 0.2], [-0.0, 0, 0, 0]] {
		x, y, width, height := rect[0], rect[1], rect[2], rect[3]
		assert compact_dom_rect_json(x, y, width, height) == json2.encode({
			'x':      x
			'y':      y
			'width':  width
			'height': height
			'top':    y
			'left':   x
			'right':  x + width
			'bottom': y + height
		})
	}
}

fn test_geometry_client_rect_json_matches_the_json2_list_encoding() {
	mut out := strings.new_builder(128)
	out.write_u8(`[`)
	compact_client_rect_json(mut out, 8, 16, 784.5, 0.1 + 0.2)
	out.write_u8(`,`)
	compact_client_rect_json(mut out, -0.0, 1e-7, 0, 1e21)
	out.write_u8(`]`)
	assert out.str() == json2.encode([
		{
			'x':      f64(8)
			'y':      16
			'width':  784.5
			'height': 0.1 + 0.2
		},
		{
			'x':      -0.0
			'y':      1e-7
			'width':  0
			'height': 1e21
		},
	])
}
