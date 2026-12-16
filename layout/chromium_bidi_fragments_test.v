module layout

import html

fn rtl_word_positions(source string) []f64 {
	mut document := html.parse_document('<!doctype html><html dir="rtl" lang="fa"><body style="font:16px sans-serif">${source}</body>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout_document_typed_in_viewport(document, 500, 100)
	mut positions := []f64{}
	for command in display_list_commands(document.record_display_list() or { panic('paint') }) {
		if command.kind == 'draw_text' && command.text.trim_space() != '' {
			positions << command.x
		}
	}
	return positions
}

fn test_rtl_inline_edges_and_images_preserve_persian_word_order() {
	for source in ['<span style="padding:0 8px">کمک مالی</span>',
		'<img width="40" height="40"><b>مقالهٔ برگزیده</b>',
		'<ul style="padding:0"><li style="display:inline">کمک مالی</li> <li style="display:inline">ساخت حساب</li></ul>'] {
		x := rtl_word_positions(source)
		assert x.len >= 2
		for i in 1 .. x.len {
			assert x[i - 1] > x[i]
		}
		if source.starts_with('<img') {
			assert x[0] < 452
		}
	}
}

fn test_rtl_objects_keep_adjacent_latin_runs_in_order() {
	x := rtl_word_positions('<img width="40" height="40"><span>abc</span><span>def</span>')
	assert x.len == 2
	assert x[0] < x[1]
	assert x[1] < 452
}

fn test_rtl_float_height_probe_does_not_align_preceding_words_twice() {
	before := rtl_word_positions('<b>ادامه…</b>')
	after := rtl_word_positions('<b>ادامه…</b><span style="float:left;width:120px;height:20px"></span>')
	assert before.len > 0
	assert before[0] > 350
	assert after == before
}

fn test_rtl_parentheses_around_inline_persian_text_shape_in_resolved_direction() {
	mut document := html.parse_document('<!doctype html><div dir="rtl"><span>(</span><b>فارسی</b><span>)</span></div>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout_document_typed_in_viewport(document, 500, 100)
	mut brackets := 0
	for command in display_list_commands(document.record_display_list() or { panic('paint') }) {
		if command.kind != 'draw_text' || command.text !in ['(', ')'] { continue }
		run := command.glyph_run or { panic('missing bracket') }
		assert run.text_type() == .rtl
		brackets++
	}
	assert brackets == 2
}

fn test_persian_fallback_spaces_round_the_text_item_once() {
	mut document := html.parse_document('<!doctype html><html dir="rtl" lang="fa"><body style="margin:0;font:14px sans-serif">صفحهٔ اصلی صفحهٔ اصلی</body>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout_document_typed_in_viewport(document, 500, 100)
	mut precise := 0.0
	mut left := 500.0
	mut count := 0
	for command in display_list_commands(document.record_display_list() or { panic('paint') }) {
		if command.kind != 'draw_text' { continue }
		run := command.glyph_run or { panic('missing text') }
		precise += f64(run.width())
		if command.x < left { left = command.x }
		count++
	}
	assert count > 0
	assert 500.0 - left >= precise
	assert 500.0 - left < precise + 1.0 / 64
}

fn test_fractional_rtl_fallback_runs_keep_adjacent_number_fragments_in_order() {
	x := rtl_word_positions('صفحهٔ اصلی صفحهٔ اصلی <span>۱۲</span><span>۳۴</span>')
	assert x.len >= 3
	assert x[0] > x.last()
	assert x[x.len - 2] < x.last()
}
