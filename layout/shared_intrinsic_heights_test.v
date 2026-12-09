module layout

import dom
import html

fn shared_height_item(document &dom.Document) &Node {
	element := document.get_element_by_id('item') or { panic('missing item') }
	return unsafe { &Node(element.as_node().unsafe_layout_node() or { panic('missing layout') }.real_layout_handle()) }
}

fn shared_height_document(style string, content string) &dom.Document {
	return html.parse_document('<!doctype html><style>body{margin:0}main{position:absolute;display:grid;width:260px}p{margin:2px}${style}</style><main><section id="item">${content}</section></main>')
}

const shared_height_content = '<p>A wrapped line with several words and a deliberately longer second part.</p><div style="display:flex"><span>Nested row</span><svg width="16" height="20" viewBox="0 0 16 20"><rect width="16" height="20"/></svg></div><aside style="display:grid;grid-template-rows:auto minmax(0,1fr)"><p>Top</p><p style="height:20px">Fixed height</p></aside><img style="width:30px;aspect-ratio:2"><p style="position:absolute">Out of flow</p>'

// Row flex containers on one line and grids with at most one flexible row
// measure the same min- and max-content heights, so the max-content
// measurement answers both.
fn test_row_flex_and_grid_intrinsic_heights_share_the_max_content_measurement() {
	for chromium in [false, true] {
		for style in ['#item{display:flex;gap:8%;align-items:start}',
			'#item{display:flex;flex-direction:row-reverse}',
			'#item{display:grid;grid-template-columns:1fr 1fr;gap:6px}',
			'#item{display:grid;grid-template-rows:auto 1fr auto;grid-template-columns:repeat(2,1fr)}',
			'#item{display:grid;grid-template-rows:minmax(0,1fr)}'] {
			mut document := shared_height_document(style, shared_height_content)
			defer { document.finalize() }
			if chromium { document.set_font_rendering_policy(.chromium) }
			result := run_document_layout(document, 500, 400)?
			item := shared_height_item(document)
			mut box := item.as_box()?
			assert flex_grid_shares_intrinsic_heights(item, box) == share_flex_grid_intrinsic_heights, style
			mut state := result.state
			for width in [CSSPixels.new(90), CSSPixels.new(240)] {
				minimum := calculate_content_height_with_constraint(mut state, box, width, .min_content)
				maximum := calculate_content_height_with_constraint(mut state, box, width, .max_content)
				assert minimum == maximum, style
				box.reset_cached_intrinsic_sizes()
				assert calculate_min_content_height(mut state, box, width) == minimum, style
				cache := box.cached_intrinsic_sizes()
				assert (cache.cached_content_height(false, width.raw_value()) != none) == share_flex_grid_intrinsic_heights, style
				assert calculate_max_content_height(mut state, box, width) == maximum, style
			}
		}
	}
}

// Containers whose items can size differently under a min-content block
// constraint keep separate measurements.
fn test_flex_and_grid_heights_stay_separate_when_items_can_differ() {
	for case in [
		['#item{display:flex;flex-wrap:wrap}', '<p>Text</p>'],
		['#item{display:flex}', '<div style="display:flex;flex-direction:column;flex-wrap:wrap"><p>a</p><p>b</p></div>'],
		['#item{display:flex}', '<div style="writing-mode:vertical-rl"><p>Text</p></div>'],
		['#item{display:flex}', '<svg><rect width="10" height="10"/></svg>'],
		['#item{display:flex;aspect-ratio:2}', '<p>Text</p>'],
		['#item{display:grid;grid-template-rows:1fr 2fr}', '<p>a</p><p>b</p>'],
		['#item{display:grid;grid-auto-rows:1fr}', '<p>a</p><p>b</p>'],
		['#item{display:grid;grid-template-rows:repeat(2,1fr)}', '<p>a</p><p>b</p>'],
		['#item{display:grid;grid-auto-flow:column}', '<p>a</p><p>b</p>'],
		['#item{display:grid}', '<div style="display:grid;grid-template-rows:1fr 1fr"><p>a</p><p>b</p></div>'],
		['#item{display:grid;grid-template-columns:1fr 1fr}', '<p style="min-height:20%">a</p><p>b</p>'],
		['#item{display:flex}', '<p style="height:50%">a</p>'],
		['#item{display:flex}', '<p style="max-height:calc(10px + 5%)">a</p>'],
	] {
		mut document := shared_height_document(case[0], case[1])
		result := run_document_layout(document, 500, 400)?
		item := shared_height_item(document)
		box := item.as_box()?
		shares := flex_grid_shares_intrinsic_heights(item, box)
		assert !shares, case.str()
		assert result.state != unsafe { nil }
		document.finalize()
	}
}
