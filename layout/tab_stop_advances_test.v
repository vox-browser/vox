module layout

import css
import dom
import math

fn tab_stop_style(document &dom.Document, declarations string) &css.ComputedProperties {
	mut element := document.create_element_ns('http://www.w3.org/1999/xhtml', 'span') or {
		panic(err)
	}
	element.set_attribute_value('style', declarations)
	return css.css_style_computer_for(document).compute_style(dom.AbstractElement.new(element, none))
}

// Lays out one preserved text node and returns its inline items and node.
fn tab_stop_items(document &dom.Document, text string, tab_size string) ([]InlineLevelItem, &TextNode) {
	style := tab_stop_style(document, 'display:block;font:20px/24px SerenityMono')
	mut container := BlockContainer.new(document, none, style)
	container.set_children_are_inline(true)
	inline_style := tab_stop_style(document, 'display:inline;font:20px/24px SerenityMono;white-space:pre;tab-size:${tab_size}')
	mut inline_node := InlineNode.new(document, none, inline_style)
	node := TextNode.new(document, document.create_text_node(text).as_node(), text)
	inline_node.append_child(unsafe { &Node(node) })
	container.append_child(unsafe { &Node(inline_node) })
	assign_layout_indexes(unsafe { &Node(container) })
	mut state := LayoutState.new()
	mut used := state.get_mutable(unsafe { &NodeWithStyle(container) })
	used.set_content_width(CSSPixels.new(800))
	iterator := InlineLevelIterator.new(mut state, container, used, .normal,
		AvailableSpace.new(AvailableSize.make_definite(CSSPixels.new(800)), AvailableSize.make_indefinite()),
		none)
	return iterator.items(), node
}

fn tab_stop_close(actual f64, expected f64) bool {
	return math.abs(actual - expected) < 0.05
}

// Each tab of a leading run gets its own non-painting spacer glyph covering
// one code unit, and the X lands on the second tab stop. Before df533da42 the
// tabs were stripped from the glyph run (it held only X, offset by 2W).
fn test_leading_tabs_become_non_painting_spacer_glyphs() {
	document := dom.Document.create(dom.url_about_blank())
	items, _ := tab_stop_items(document, '\t\tX', '4')
	assert items.len == 1
	run := items[0].glyph_run or { panic('glyph run') }
	// A fallback face can supply the tab instead of the node's default font.
	tab_width := 4 * f64(run.font().glyph_width(u32(` `)))
	assert run.glyphs_.len == 3
	for index in 0 .. 2 {
		glyph := run.glyphs_[index]
		assert glyph.code_point == u32(`\t`)
		assert !glyph.should_paint
		assert glyph.length_in_code_units == 1
		assert tab_stop_close(glyph.advance, tab_width)
		assert tab_stop_close(glyph.position.x, f64(index) * tab_width)
	}
	assert run.glyphs_[2].code_point == u32(`X`)
	assert tab_stop_close(run.glyphs_[2].position.x, 2 * tab_width)
}

// After "a", the first tab reaches the stop at W=4 spaces and the second
// tab a full W further, so X starts at 2W. Before df533da42 the first tab's
// distance (W - a) was multiplied by the tab count, putting X at 2W - 2a.
// The font may fall back to a proportional face, so "a" is measured.
fn test_each_tab_advances_to_its_own_next_stop() {
	document := dom.Document.create(dom.url_about_blank())
	items, _ := tab_stop_items(document, 'a\t\tX', '4')
	assert items.len == 2
	a_width := items[0].width.to_double()
	run := items[1].glyph_run or { panic('glyph run') }
	// A fallback face can supply the tab instead of the node's default font.
	tab_width := 4 * f64(run.font().glyph_width(u32(` `)))
	assert run.glyphs_.len == 3
	assert a_width > 0 && a_width < tab_width
	assert tab_stop_close(run.glyphs_[0].advance, tab_width - a_width)
	assert tab_stop_close(run.glyphs_[1].advance, tab_width)
	assert tab_stop_close(a_width + run.glyphs_[2].position.x, 2 * tab_width)
	assert tab_stop_close(items[1].width.to_double(), 2 * tab_width - a_width +
		run.glyphs_[2].advance)
}

// A tab stop closer than 0.5ch is skipped for that tab only. With
// tab-size W = width("a") + 1px, the first tab skips the 1px-away stop
// (advancing W + 1px) and the second advances exactly W. The old code
// multiplied the first distance and advanced 2W + 2px in total.
fn test_close_tab_stop_is_skipped_per_tab() {
	document := dom.Document.create(dom.url_about_blank())
	probe_items, probe := tab_stop_items(document, 'a', '4')
	font := probe.font_for_rendering()
	assert f64(font.glyph_width(u32(`0`))) * 0.5 > 1
	tab_width := probe_items[0].width.to_double() + 1
	items, _ := tab_stop_items(document, 'a\t\tX', '${tab_width}px')
	assert items.len == 2
	a_width := items[0].width.to_double()
	assert tab_stop_close(a_width + 1, tab_width)
	run := items[1].glyph_run or { panic('glyph run') }
	assert run.glyphs_.len == 3
	assert tab_stop_close(run.glyphs_[0].advance, tab_width + 1)
	assert tab_stop_close(run.glyphs_[1].advance, tab_width)
	assert tab_stop_close(a_width + run.glyphs_[2].position.x, 3 * tab_width)
}

// tab-size:0 advances nothing, but each tab still keeps a zero-advance
// spacer glyph so code-unit offsets line up. Before df533da42 the run had
// only the X glyph.
fn test_zero_tab_size_keeps_zero_width_spacers() {
	document := dom.Document.create(dom.url_about_blank())
	items, node := tab_stop_items(document, '\t\tX', '0')
	font := node.font_for_rendering()
	assert items.len == 1
	run := items[0].glyph_run or { panic('glyph run') }
	assert run.glyphs_.len == 3
	for index in 0 .. 2 {
		assert run.glyphs_[index].code_point == u32(`\t`)
		assert run.glyphs_[index].advance == 0
		assert run.glyphs_[index].length_in_code_units == 1
		assert !run.glyphs_[index].should_paint
	}
	assert run.glyphs_[2].position.x == 0
	assert tab_stop_close(items[0].width.to_double(), f64(font.glyph_width(u32(`X`))))
}
