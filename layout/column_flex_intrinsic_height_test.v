module layout

import dom
import html

fn column_flex_height_test_item(document &dom.Document) &Node {
	element := document.get_element_by_id('item') or { panic('missing flex item') }
	return unsafe { &Node(element.as_node().unsafe_layout_node() or { panic('missing flex layout') }.real_layout_handle()) }
}

fn test_column_flex_intrinsic_heights_share_the_max_content_measurement() {
	for chromium in [false, true] {
		for direction in ['column', 'column-reverse'] {
			mut document := html.parse_document('<!doctype html><style>body{margin:0}main{position:absolute;display:grid;width:220px}#item{display:flex;flex-direction:${direction};gap:12%;align-items:start}p{margin:2px}aside{min-height:30px;display:grid;grid-template-columns:1fr 2fr;gap:4px}</style><main><section id="item"><p id="text">A wrapped line with several words and a deliberately longer second part.</p><aside><p>Nested text</p><p style="height:20%">Cyclic height</p></aside><p style="flex-basis:25%;max-height:80px">Percentage flex basis</p></section></main>')
			defer { document.finalize() }
			if chromium { document.set_font_rendering_policy(.chromium) }
			for text in ['A short label', 'A longer label whose words wrap across several lines at the narrow test width'] {
				mut content := document.get_element_by_id('text')?
				content.as_node().set_text_content(text)!
				result := run_document_layout(document, 500, 400)?
				item := column_flex_height_test_item(document)
				mut box := item.as_box()?
				assert column_flex_shares_intrinsic_heights(item, box)
				mut state := result.state
				for width in [CSSPixels.new(90), CSSPixels.new(230)] {
					minimum := calculate_content_height_with_constraint(mut state, box, width, .min_content)
					maximum := calculate_content_height_with_constraint(mut state, box, width, .max_content)
					assert minimum == maximum
					box.reset_cached_intrinsic_sizes()
					assert calculate_min_content_height(mut state, box, width) == minimum
					cache := box.cached_intrinsic_sizes()
					assert (cache.cached_content_height(false, width.raw_value()) != none) == share_column_flex_intrinsic_heights
					assert calculate_max_content_height(mut state, box, width) == maximum
				}
			}
		}
	}
}

fn test_column_flex_intrinsic_height_sharing_excludes_other_flex_modes() {
	for extra in ['flex-wrap:wrap', 'flex-direction:row', 'writing-mode:vertical-rl',
		'aspect-ratio:2', 'display:-webkit-box'] {
		mut document := html.parse_document('<!doctype html><div id="item" style="display:flex;flex-direction:column;${extra}"><p>Text</p></div>')
		defer { document.finalize() }
		_ = run_document_layout(document, 500, 400)?
		item := column_flex_height_test_item(document)
		assert !column_flex_shares_intrinsic_heights(item, item.as_box()?)
	}
}
