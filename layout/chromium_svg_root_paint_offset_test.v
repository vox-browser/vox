module layout

import html
import dom

fn test_chromium_svg_root_snaps_its_paint_origin_without_changing_layout() {
	for policy in [dom.FontRenderingPolicy.libweb, .chromium] {
		mut document := html.parse_document('<!doctype html><style>body{margin:0}svg{position:absolute;left:3.5px;top:6.5px;width:24px;height:24px}</style><svg id="icon" viewBox="0 0 24 24"><path d="M0 0H24V24H0Z"/></svg>')
		defer { document.finalize() }
		document.set_font_rendering_policy(policy)
		root := layout_document_typed_in_viewport(document, 100, 80)
		commands := root.paint_commands().filter(it.kind == 'draw_svg_path')
		assert commands.len == 1
		expected_x := if policy == .chromium { f64(4) } else { f64(3.5) }
		expected_y := if policy == .chromium { f64(7) } else { f64(6.5) }
		assert commands[0].svg().path_transform == [f64(1), 0, 0, 1, expected_x, expected_y]!
		icon := document.get_element_by_id('icon') or { panic('missing SVG') }
		assert icon.get_bounding_client_rect().x == 3.5
		assert icon.get_bounding_client_rect().y == 6.5
	}
}

fn test_chromium_svg_root_retains_fractional_nested_viewports_and_local_transforms() {
	mut document := html.parse_document('<!doctype html><style>body{margin:0}#icon{position:absolute;left:3.5px;top:6.5px;width:24px;height:24px}</style><svg id="icon" viewBox="0 0 24 24"><svg x="0.25" y="0.75" width="20" height="20"><path transform="translate(.125 .25)" d="M0 0H8V8H0Z"/></svg></svg>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	root := layout_document_typed_in_viewport(document, 100, 80)
	commands := root.paint_commands().filter(it.kind == 'draw_svg_path')
	assert commands.len == 1
	assert commands[0].svg().path_transform == [f64(1), 0, 0, 1, 4.375, 8]!
}

fn test_chromium_svg_root_snaps_before_its_fractional_padding() {
	mut document := html.parse_document('<!doctype html><style>body{margin:0}svg{position:absolute;left:3.5px;top:6.5px;width:24px;height:24px;padding:.25px}</style><svg viewBox="0 0 24 24"><path d="M0 0H8V8H0Z"/></svg>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	root := layout_document_typed_in_viewport(document, 100, 80)
	commands := root.paint_commands().filter(it.kind == 'draw_svg_path')
	assert commands.len == 1
	assert commands[0].svg().path_transform == [f64(1), 0, 0, 1, 4.25, 7.25]!
}

fn test_chromium_svg_root_and_clip_share_the_ancestor_paint_origin() {
	for style, snapped in {
		'will-change:transform':          true
		'will-change:scale':              true
		'will-change:rotate':             true
		'will-change:perspective':        true
		'will-change:transform-style':    true
		'contain:paint':                  true
		'will-change:translate':          false
		'will-change:opacity':            false
		'will-change:transform,contents': false
		'transform:translateZ(0)':        false
		'contain:layout':                 false
	} {
		mut document := html.parse_document('<!doctype html><style>
			body{margin:0}section{position:absolute;left:20.5px;top:10.25px;width:80px;height:60px;${style}}
			svg{position:absolute;left:7.59375px;top:7.25px;width:24px;height:24px;overflow:hidden}
			</style><section><div><svg id="icon"><path d="M0 0H24V24H0Z"/></svg></div></section>')
		defer { document.finalize() }
		document.set_font_rendering_policy(.chromium)
		_ = layout_document_typed_in_viewport(document, 150, 100)
		commands := display_list_commands(document.record_display_list() or { panic('paint') })
		paths := commands.filter(it.kind == 'draw_svg_path')
		assert paths.len == 1
		x := if snapped { 29.0 } else { 28.0 }
		y := if snapped { 17.0 } else { 18.0 }
		assert paths[0].svg().path_transform == [f64(1), 0, 0, 1, x, y]!, style
		assert paths[0].has_clip
		assert [paths[0].clip_x, paths[0].clip_y, paths[0].clip_width, paths[0].clip_height] == [
			x, y, 24, 24], style
		icon := document.get_element_by_id('icon') or { panic('missing SVG') }
		rect := icon.get_bounding_client_rect()
		assert rect.x == 28.09375 && rect.y == 17.5
	}
}

fn test_chromium_svg_nested_clip_inherits_each_ancestor_offset_once() {
	mut document := html.parse_document('<!doctype html><style>
		body{margin:0}section{position:absolute;left:10.625px;top:20.625px;will-change:transform}
		div{margin-left:2.625px;contain:paint;width:80px;height:60px}
		#outer{display:block;margin-left:3.25px}
		</style><section><div><svg id="outer" width="48" height="48">
		<svg x="0.25" y="0.75" width="20" height="20"><path d="M0 0H20V20H0Z"/></svg>
		</svg></div></section>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout_document_typed_in_viewport(document, 150, 100)
	commands := display_list_commands(document.record_display_list() or { panic('paint') })
	paths := commands.filter(it.kind == 'draw_svg_path')
	assert paths.len == 1
	assert paths[0].svg().path_transform == [f64(1), 0, 0, 1, 17.25, 21.75]!
	assert paths[0].has_clip
	assert [paths[0].clip_x, paths[0].clip_y] == [17.25, 21.75]
}
