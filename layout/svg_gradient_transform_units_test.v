module layout

import html

fn test_svg_gradient_transform_is_applied_before_the_object_box_transform() {
	mut document := html.parse_document('<!doctype html><svg width="200" height="100"><defs>' +
		'<linearGradient id="g" gradientTransform="translate(.25 .5)"><stop stop-color="red"/>' +
		'<stop offset="1" stop-color="blue"/></linearGradient></defs>' +
		'<rect x="10" y="5" width="80" height="40" fill="url(#g)"/></svg>')
	defer { document.finalize() }
	for policy in [false, true] {
		document.set_font_rendering_policy(if policy { .chromium } else { .libweb })
		mut root := layout_document_typed_in_viewport(document, 200, 100)
		paths := root.paint_commands().filter(it.kind == 'draw_svg_path')
		gradient := paths[0].fill_linear_gradient() or { panic('missing gradient') }
		transform := gradient.gradient.gradient_transform or { panic('missing transform') }
		assert transform.a == 80 && transform.d == 40
		assert transform.e == 30 && transform.f == 25
		assert gradient.start_point.x == 0 && gradient.end_point.x == 1
	}
}
