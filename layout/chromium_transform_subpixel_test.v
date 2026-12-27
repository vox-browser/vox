module layout

import html
import css
import math

// Brave 156 draws a rotate(90deg) octicon at x=247.15625 exactly as at
// x=247: the rotated path's top edge stays on the pixel boundary at y=32.
fn test_chromium_rotated_svg_discards_subpixel_offset() {
	mut document := html.parse_document('<!doctype html><style>body{margin:0}
		svg{position:absolute;top:26px;left:247.15625px;transform:rotate(90deg)}</style>
		<svg viewBox="0 0 16 16" width="16" height="16"><path d="M6 4L10 8L6 12Z"/></svg>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout_document_typed_in_viewport(document, 400, 300)
	commands := display_list_commands(document.record_display_list() or { panic('paint') })
	paths := commands.filter(it.kind == 'draw_svg_path')
	assert paths.len == 1
	t := paths[0].transform
	svg_data := paths[0].svg()
	p := svg_data.path_transform
	// Map the path's flat edge start (6, 4) through the path and visual
	// transforms; Blink rotates (253, 30) about (255, 34) to (259, 32).
	px := p[0] * 6 + p[2] * 4 + p[4]
	py := p[1] * 6 + p[3] * 4 + p[5]
	x := t[0] * px + t[2] * py + t[4]
	y := t[1] * px + t[3] * py + t[5]
	assert math.abs(x - 259) < 1e-6, '${x},${y}'
	assert math.abs(y - 32) < 1e-6, '${x},${y}'
}

fn test_chromium_scaled_transform_keeps_subpixel_offset_on_unscaled_axes() {
	mut scale_x := css.FloatMatrix4x4.identity()
	scale_x.m11 = 2
	dx, dy := chromium_discarded_transform_subpixel_offset(scale_x, 10.25, 3.75, 1)
	assert dx == -0.25 && dy == 0
	tx, ty := chromium_discarded_transform_subpixel_offset(css.FloatMatrix4x4.identity(), 10.25, 3.75, 1)
	assert tx == 0 && ty == 0
}

fn test_chromium_transformed_text_shares_the_snapped_border_and_background_origin() {
	mut document := html.parse_document('<!doctype html><style>
		body{margin:0}section{position:absolute;left:20.625px;top:10.5px;width:100px;height:60px;
		border:1px solid red;border-radius:8px;background:blue;padding:4.25px;
		transform-origin:0 0;transform:rotate(-3deg)}</style>
		<section id="card"><div>Label</div></section>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	root := layout_document_typed_in_viewport(document, 400, 300)
	mut card := document.get_element_by_id('card') or { panic('card') }
	box := root.find_box(i64(card.as_node().unique_id())) or { panic('box') }
	assert box.border_box().x == 20.625 && box.border_box().y == 10.5
	for style, expected_x in {
		'rotate(-3deg)': 26.25
		'rotate(8deg)': 26.25
		'translateX(.25px)': 25.875
		'scaleY(.75)': 25.875
		'scaleX(.75)': 26.25
		'rotate(90deg)': 26.25
	} {
		card.set_attribute_value('style', 'transform:' + style)
		document.update_layout(.html_event_loop_rendering_update)
		commands := display_list_commands(document.record_display_list() or { panic('paint') })
		text := commands.filter(it.kind == 'draw_text' && it.text == 'Label')
		assert text.len == 1
		assert text[0].glyph_translation_x == expected_x, style
		if !style.starts_with('rotate') { continue }
		t := text[0].transform
		assert math.abs(t[0] * 21 + t[2] * 11 + t[4] - 21) < 1e-8, style
		assert math.abs(t[1] * 21 + t[3] * 11 + t[5] - 11) < 1e-8, style
		borders := commands.filter(it.kind == 'paint_uniform_border')
		assert borders.len == 1
		assert math.abs(borders[0].transform[4] - 21) < 1e-8
		assert math.abs(borders[0].transform[5] - 11) < 1e-8
		fills := commands.filter(it.kind == 'fill_rect' && it.radius > 0)
		assert fills.len == 1
		assert fills[0].transform == borders[0].transform
	}
}

fn test_chromium_nested_rotation_snaps_inside_the_parent_fragment() {
	mut document := html.parse_document('<!doctype html><style>
		body{margin:0}section{position:absolute;left:10.375px;top:20.375px;contain:paint;width:220px;height:150px}
		div{position:absolute;left:5.25px;top:6.25px;width:100px;height:60px;
		transform-origin:0 0;transform:rotate(90deg)}
		svg{position:absolute;left:4.375px;top:3.375px;width:8px;height:8px}
		</style><section><div>Nested<svg viewBox="0 0 8 8"><path d="M0 0H8V8Z"/></svg></div></section>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout_document_typed_in_viewport(document, 400, 300)
	commands := display_list_commands(document.record_display_list() or { panic('paint') })
	text := commands.filter(it.kind == 'draw_text' && it.text == 'Nested')
	paths := commands.filter(it.kind == 'draw_svg_path')
	assert text.len == 1 && paths.len == 1
	assert text[0].glyph_translation_x == 15
	t := text[0].transform
	assert math.abs(t[4] - 41) < 1e-8
	assert math.abs(t[5] - 11) < 1e-8
	assert paths[0].svg().path_transform == [f64(1), 0, 0, 1, 19, 29]!
}

fn test_translated_border_snaps_both_edges_in_the_containing_fragment() {
	mut document := html.parse_document('<!doctype html><style>
		body{margin:0}main{position:absolute;left:34.4375px;top:18.375px;contain:paint;width:340px;height:220px}
		section{position:absolute;left:10.25px;top:10.375px;width:291.6875px;height:189.75px;
		box-sizing:border-box;border:1px solid white;border-radius:20px;background:blue;
		transform:translate(.75px,.125px)}</style><main><section></section></main>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout_document_typed_in_viewport(document, 400, 300)
	commands := display_list_commands(document.record_display_list() or { panic('paint') })
	borders := commands.filter(it.kind == 'paint_uniform_border')
	assert borders.len == 1
	border := borders[0]
	assert border.x == 44.5 && border.y == 28.5
	assert border.width == 291 && border.height == 189
	assert border.transform == [f64(1), 0, 0, 1, .75, .125]!
}
