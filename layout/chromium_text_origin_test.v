module layout

import html

fn test_chromium_text_snaps_only_the_composited_origin() {
	for style, expected in {
		'will-change:transform':       42.34375
		'will-change:scale':           42.34375
		'will-change:rotate':          42.34375
		'will-change:perspective':     42.34375
		'will-change:transform-style': 42.34375
		'contain:paint':               42.34375
		'contain:layout':              41.84375
		'will-change:translate':       41.84375
		'will-change:opacity':         41.84375
		'transform:translateZ(0)':     41.84375
		'':                            41.84375
	} {
		mut document := html.parse_document('<!doctype html><style>
			body{margin:0;height:2000px}header{margin-left:20.5px;position:sticky;top:0;${style}}
			nav{padding-left:21.34375px;overflow-x:auto}span{white-space:nowrap}
			</style><header><nav><span>Tabs</span></nav></header>')
		defer { document.finalize() }
		document.set_font_rendering_policy(.chromium)
		_ = layout_document_typed_in_viewport(document, 800, 600)
		commands := display_list_commands(document.record_display_list() or { panic('paint') })
		text := commands.filter(it.kind == 'draw_text' && it.text == 'Tabs')
		assert text.len == 1
		assert text[0].glyph_translation_x == expected, style
	}
}

fn test_chromium_nested_text_origins_snap_from_outside_in() {
	mut document := html.parse_document('<!doctype html><style>
		body{margin:0}section{will-change:transform;margin-left:10.625px}
		div{contain:paint;margin-left:2.625px;padding-left:3.25px;text-shadow:1px 0 black}
		</style><section><div>Nested</div></section>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout_document_typed_in_viewport(document, 800, 600)
	commands := display_list_commands(document.record_display_list() or { panic('paint') })
	text := commands.filter(it.kind == 'draw_text' && it.text == 'Nested')
	shadows := commands.filter(it.kind == 'draw_text_shadow')
	assert text.len == 1 && shadows.len == 1
	assert text[0].glyph_translation_x == 17.25
	assert shadows[0].glyph_translation_x == 18.25
}

fn test_chromium_text_origin_updates_when_ancestor_hint_changes() {
	mut document := html.parse_document('<!doctype html><style>
		body{margin:0}header{position:sticky;top:0;margin-left:10.5px}
		div{padding-left:5.25px}</style><header id="bar"><div>Label</div></header>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout_document_typed_in_viewport(document, 800, 600)
	mut bar := document.get_element_by_id('bar') or { panic('header') }
	for hint in ['opacity', 'transform', 'opacity'] {
		bar.set_attribute_value('style', 'will-change:' + hint)
		document.update_layout(.debugging)
		commands := display_list_commands(document.record_display_list() or { panic('paint') })
		text := commands.filter(it.kind == 'draw_text' && it.text == 'Label')
		assert text.len == 1
		assert text[0].glyph_translation_x == if hint == 'transform' { 16.25 } else { 15.75 }
	}
}
