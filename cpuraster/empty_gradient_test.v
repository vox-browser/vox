module cpuraster

fn test_empty_canvas_gradients_are_transparent_for_fill_and_stroke() {
	identity := [f32(1), 0, 0, 1, 0, 0]!
	mut rectangle := PathBuilder{}
	rectangle.move_to(0, 0)
	rectangle.line_to(2, 0)
	rectangle.line_to(2, 2)
	rectangle.line_to(0, 2)
	rectangle.close()
	fill_path := rectangle.detach()
	mut line := PathBuilder{}
	line.move_to(0, 1)
	line.line_to(2, 1)
	stroke_path := line.detach()
	background := [u8(255), 0, 0, 255, 255, 0, 0, 255, 255, 0, 0, 255, 255, 0, 0, 255]
	for kind in [1, 2, 3] {
		gradient := CanvasGradient{kind: kind, x1: 2, y1: 2, r1: 2}
		for mode in [BlendMode.src, .src_over] {
			mut filled := background.clone()
			assert fill_canvas_path(mut filled, 2, 2, 8, 2, fill_path, identity, 0xff000000,
				gradient, 1, mode, 0, [], none)
			mut stroked := background.clone()
			assert stroke_canvas_path(mut stroked, 2, 2, 8, 2, stroke_path, identity, 0xff000000,
				gradient, 1, mode, 0, 2, .butt, .miter, 10, [], 0, [], none)
			expected := if mode == .src { []u8{len: 16} } else { background }
			assert filled == expected, 'fill kind=${kind}, mode=${mode}'
			assert stroked == expected, 'stroke kind=${kind}, mode=${mode}'
		}
	}
}
