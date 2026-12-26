module layout

import dom
import html

// Compare exact 1/64px sizes from the layout boxes. Column and reversed
// containers assign the same remainder to the same item in flex order.
fn flex_distribution_sizes(policy dom.FontRenderingPolicy, direction string, size string,
	items []string) []int {
	mut source := '<!doctype html><style>body{margin:0}section{display:flex;flex-direction:${direction};
		width:${size}px;height:${size}px}div{min-width:0;min-height:0}</style><section>'
	for i, item in items {
		source += '<div id="i${i}" style="flex:${item}"></div>'
	}
	mut document := html.parse_document(source + '</section>')
	defer { document.finalize() }
	document.set_font_rendering_policy(policy)
	_ = layout_document_typed_in_viewport(document, 800, 600)
	mut sizes := []int{}
	for i in 0 .. items.len {
		element := document.get_element_by_id('i${i}') or { panic('missing item') }
		rect := element.get_bounding_client_rect()
		sizes << int(64 * if direction.starts_with('row') { rect.width } else { rect.height })
	}
	return sizes
}

fn test_chromium_flex_fractional_growth_and_shrinkage_preserve_the_line_size() {
	items := ['1 1 25px'].repeat(5)
	for direction in ['row', 'row-reverse', 'column', 'column-reverse'] {
		assert flex_distribution_sizes(.chromium, direction, '125.0625', items) == [
			1600, 1601, 1601, 1601, 1601], direction
		assert flex_distribution_sizes(.chromium, direction, '124.984375', items) == [
			1600, 1599, 1600, 1600, 1600], direction
	}
	assert flex_distribution_sizes(.libweb, 'row', '125.0625', items) == [
		1601, 1601, 1600, 1601, 1601]
}

fn test_chromium_flex_distribution_uses_weighted_and_unfrozen_factors() {
	assert flex_distribution_sizes(.chromium, 'row', '150.953125',
		['0 1 25px', '0 1 50px', '0 1 75px', 'none;width:1px']) == [1600, 3199, 4798, 64]
	assert flex_distribution_sizes(.chromium, 'row', '50.046875',
		['0.25 0 25px', '0.25 0 25px']) == [1600, 1601]
	assert flex_distribution_sizes(.chromium, 'row', '130.046875',
		['1 0 25px;max-width:25px', '1 0 25px', '1 0 25px', '1 0 25px', '1 0 25px']) == [
		1600, 1680, 1681, 1681, 1681]
}

// The second centered label moves by 1/64px if each cumulative share is
// rounded from the original free space. This crosses a glyph raster boundary.
fn test_chromium_flex_tab_label_keeps_its_fractional_position() {
	mut document := html.parse_document('<!doctype html><style>
		body{margin:0}nav{display:flex;width:545px}
		div{display:flex;flex:1 0 auto;justify-content:center;padding:0 16px}
		</style><nav>
		<div><span style="width:52.265625px"></span></div>
		<div><span id="label" style="width:70.078125px"></span></div>
		<div><span style="width:27.921875px"></span></div>
		<div><span style="width:31.015625px"></span></div>
		<div><span style="width:150.140625px"></span></div>
		</nav>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout_document_typed_in_viewport(document, 800, 600)
	label := document.get_element_by_id('label') or { panic('missing label') }
	assert label.get_bounding_client_rect().x == 116.328125
}
