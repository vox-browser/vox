module css

import dom
import platform

fn svg_hint_reuse_element(mut document dom.Document, attributes map[string]string) &dom.Element {
	mut element := document.create_element_ns('http://www.w3.org/2000/svg', 'path') or { panic(err) }
	for name, value in attributes { element.set_attribute_value(name, value) }
	return element
}

fn svg_hint_reuse_values(element &dom.Element, computer &StyleComputer) map[PropertyID]voidptr {
	mut hints := []StyleProperty{}
	collect_svg_presentational_hints_with(mut hints, element, [], computer)
	mut values := map[PropertyID]voidptr{}
	for hint in hints { values[hint.property_id] = voidptr(hint.value) }
	return values
}

// Inside style batches equal attributes share one parsed value with the same
// serialization as an uncached parse, also in a later batch; a different
// attribute text and callers outside a batch parse their own.
fn test_svg_presentation_hints_share_parsed_values_within_a_batch() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	computer := css_style_computer_for(document)
	attributes := {'d': 'M0 0L10 10Z', 'fill': 'currentColor', 'stroke-width': '2'}
	first := svg_hint_reuse_element(mut document, attributes)
	second := svg_hint_reuse_element(mut document, attributes)
	other := svg_hint_reuse_element(mut document, {'d': 'M0 0L10 11Z', 'fill': 'red', 'stroke-width': '2'})
	computer.begin_computed_property_page_batch()
	a := svg_hint_reuse_values(first, computer)
	b := svg_hint_reuse_values(second, computer)
	c := svg_hint_reuse_values(other, computer)
	computer.end_computed_property_page_batch()
	assert a.len == 3 && b.len == 3 && c.len == 3
	for id, value in a {
		assert b[id] == value
	}
	assert c[.d] != a[.d] && c[.fill] != a[.fill]
	assert c[.stroke_width] == a[.stroke_width]
	// The cached values serialize as uncached parses do.
	mut uncached := []StyleProperty{}
	collect_svg_presentational_hints(mut uncached, first, [])
	for hint in uncached {
		cached := unsafe { &dom.StyleValue(a[hint.property_id]) }
		assert cached.css_text == hint.value.css_text
		assert voidptr(hint.value) != a[hint.property_id]
	}
	computer.begin_computed_property_page_batch()
	next := svg_hint_reuse_values(first, computer)
	computer.end_computed_property_page_batch()
	assert next[.d] == a[.d]
	assert svg_hint_reuse_values(first, computer)[.d] != svg_hint_reuse_values(first, computer)[.d]
	assert svg_hint_reuse_values(first, unsafe { nil })[.d] != a[.d]
}

fn test_svg_hint_keys_separate_property_mode_and_exact_text() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	element := svg_hint_reuse_element(mut document, {})
	computer := css_style_computer_for(document)
	computer.begin_computed_property_page_batch()
	defer { computer.end_computed_property_page_batch() }
	fill := svg_presentation_hint_value(computer, element, .fill, 'red')?
	stroke := svg_presentation_hint_value(computer, element, .stroke, 'red')?
	other := svg_presentation_hint_value(computer, element, .fill, 'RED')?
	assert voidptr(fill) != voidptr(stroke)
	assert voidptr(fill) != voidptr(other)
	document.set_quirks_mode(.yes)
	quirks := svg_presentation_hint_value(computer, element, .fill, 'red')?
	assert voidptr(quirks) != voidptr(fill)
	document.set_quirks_mode(.no)
	again := svg_presentation_hint_value(computer, element, .fill, 'red')?
	assert voidptr(again) == voidptr(fill)
	assert computer.svg_presentation_hints_.count == 4
}

fn test_repeated_svg_path_cache_hits_do_not_allocate_lookup_keys() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	element := svg_hint_reuse_element(mut document, {})
	computer := css_style_computer_for(document)
	computer.begin_computed_property_page_batch()
	defer { computer.end_computed_property_page_batch() }
	path := 'M0 0' + 'L1 2L3 4'.repeat(128) + 'Z'
	first := svg_presentation_hint_value(computer, element, .d, path)?
	before := platform.thread_arena_usage().used
	for _ in 0 .. 256 {
		current := svg_presentation_hint_value(computer, element, .d, path)?
		assert voidptr(first) == voidptr(current)
	}
	used := platform.thread_arena_usage().used - before
	$if prealloc {
		eprintln('SVG hint lookup bytes: ${used}')
		if !format_svg_hint_keys && !trace_svg_hint_keys { assert used == 0 }
	}
}

fn test_svg_hint_limit_is_shared_across_properties_and_preserves_hits() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	element := svg_hint_reuse_element(mut document, {})
	computer := css_style_computer_for(document)
	computer.begin_computed_property_page_batch()
	defer { computer.end_computed_property_page_batch() }
	first := svg_presentation_hint_value(computer, element, .fill, 'red')?
	mut cache := computer.svg_presentation_hints_
	cache.count = svg_presentation_hint_reuse_limit - 1
	last := svg_presentation_hint_value(computer, element, .stroke, 'blue')?
	assert cache.count == svg_presentation_hint_reuse_limit
	a := svg_presentation_hint_value(computer, element, .stroke_width, '2')?
	b := svg_presentation_hint_value(computer, element, .stroke_width, '2')?
	assert voidptr(a) != voidptr(b)
	assert cache.count == svg_presentation_hint_reuse_limit
	assert voidptr(svg_presentation_hint_value(computer, element, .fill, 'red')?) == voidptr(first)
	assert voidptr(svg_presentation_hint_value(computer, element, .stroke, 'blue')?) == voidptr(last)
}
