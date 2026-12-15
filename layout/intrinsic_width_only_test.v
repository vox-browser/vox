module layout

import css
import dom
import platform

fn intrinsic_width_container(document &dom.Document, text string, extra string) &BlockContainer {
	mut element := document.create_element('div') or { panic(err) }
	element.set_attribute_value('style', 'display:block;font:20px/24px Arial;overflow-wrap:anywhere;${extra}')
	style := css.css_style_computer_for(document).compute_style(dom.AbstractElement.new(element, none))
	mut container := BlockContainer.new(document, none, style)
	container.set_children_are_inline(true)
	container.append_child(unsafe { &Node(TextNode.new(document, document.create_text_node(text).as_node(), text)) })
	assign_layout_indexes(unsafe { &Node(container) })
	return container
}

fn test_disposable_width_matches_complete_intrinsic_layout() {
	for text in ['minimum WWW narrow ii', 'small W iiii final', 'extraordinary',
		'AVATAR ffi To Wa Y word  ', 'Кириллица слова 😀 á', 'אבג xyz العربية',
		'a\tb\nAV To', '', ' \t\n '] {
		for extra in ['', 'letter-spacing:-40px;word-spacing:1.25px', 'white-space:pre-wrap',
			'direction:rtl', 'writing-mode:vertical-rl', 'text-align:justify',
			'text-indent:13px', 'text-indent:13px hanging each-line', 'text-align:center'] {
			mut document := dom.Document.create(dom.url_about_blank())
			defer { document.finalize() }
			document.set_font_rendering_policy(.chromium)
			container := intrinsic_width_container(document, text, extra)
			for width in [AvailableSize.make_min_content(), AvailableSize.make_max_content()] {
				space := AvailableSpace.new(width, AvailableSize.make_indefinite())
				mut reference_state := LayoutState.new()
				mut reference := reference_state.get_mutable(unsafe { &NodeWithStyle(container) })
				reference.set_indefinite_content_width()
				oracle := run_inline_formatting_context(mut reference_state, container, mut reference, .intrinsic_sizing, space)
				mut state := LayoutState.new()
				mut used := state.get_mutable(unsafe { &NodeWithStyle(container) })
				used.set_indefinite_content_width()
				assert measure_disposable_inline_width(mut state, container, mut used, space) == oracle.automatic_content_width
				// The public entry point still finalizes complete geometry afterward.
				published := run_inline_formatting_context(mut state, container, mut used, .intrinsic_sizing, space)
				assert published.automatic_content_width == oracle.automatic_content_width
				assert published.automatic_content_height == oracle.automatic_content_height
				assert used.line_boxes.len == reference.line_boxes.len
				for i in 0 .. used.line_boxes.len {
					assert used.line_boxes[i].baseline() == reference.line_boxes[i].baseline()
					assert used.line_boxes[i].height() == reference.line_boxes[i].height()
				}
			}
		}
	}
}

fn test_independent_overflow_prefix_only_consumes_completed_lines() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	container := intrinsic_width_container(document, 'mmmm', '')
	node := unsafe { &Node(container) }.first_child() or { panic('text') }
	mut state := LayoutState.new()
	mut used := state.get_mutable(unsafe { &NodeWithStyle(container) })
	used.set_indefinite_content_width()
	mut builder := LineBuilder.new(mut state, container, used, AvailableSize.make_min_content(),
		.ltr, .horizontal_tb)
	builder.intrinsic_width_only = true
	font := &platform.Font{ family: 'Arial', point_size: 20, font_rendering_policy: .chromium }
	run := platform.shape_text(0, 0, 'mmmm', font, .ltr)
	mut item := InlineLevelItem{
		type_: .text
		node: node
		glyph_run: run
		length_in_node: 4
		width: shaped_inline_width(run, 0)
		margin_start: CSSPixels.new(3)
	}
	assert !builder.measure_independent_overflow_prefix(mut item)
	assert item.length_in_node == 4
	assert builder.intrinsic_completed_width.raw_value() == 0
	item.margin_start = CSSPixels.new(0)
	$if macos {
		assert builder.measure_independent_overflow_prefix(mut item)
		assert item.offset_in_node == 3
		assert item.length_in_node == 1
		assert item.width == builder.intrinsic_completed_width
	}
}

fn test_intrinsic_width_walk_checks_styled_descendants_and_rechecks_each_probe() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	for extra in ['', 'direction:rtl', 'text-align:justify', 'text-overflow:ellipsis',
		'writing-mode:vertical-rl', 'position:absolute'] {
		mut container := intrinsic_width_container(document, 'before', '')
		root := unsafe { &Node(container) }
		assert inline_layout_workspace_is_closed(root, true) && intrinsic_inline_width_is_independent(root)
		mut element := document.create_element_ns(dom.namespace_html_uri, 'span')!
		element.set_attribute_value('style', 'display:inline;${extra}')
		style := css.css_style_computer_for(document).compute_style(dom.AbstractElement.new(element, none))
		mut span := InlineNode.new(document, element.as_node(), style)
		text := TextNode.new_generated(document, 'nested')
		span.append_child(unsafe { &Node(text) })
		container.append_child(unsafe { &Node(span) })
		eligible := inline_layout_workspace_is_closed(root, true)
			&& intrinsic_inline_width_is_independent(root)
		assert eligible == (extra == ''), extra
	}
}

fn test_single_run_disposable_width_skips_only_unbroken_unindented_lines() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	for extra in ['overflow-wrap:normal', 'overflow-wrap:normal;text-indent:12px', 'overflow-wrap:anywhere'] {
		container := intrinsic_width_container(document, 'AVATAR', extra)
		for width in [AvailableSize.make_min_content(), AvailableSize.make_max_content()] {
			space := AvailableSpace.new(width, AvailableSize.make_indefinite())
			mut state := LayoutState.new()
			mut used := state.get_mutable(unsafe { &NodeWithStyle(container) })
			used.set_indefinite_content_width()
			measured := measure_disposable_inline_width(mut state, container, mut used, space)
			skipped := direct_single_text_width && (extra == 'overflow-wrap:normal'
				|| (extra == 'overflow-wrap:anywhere' && width.is_max_content()))
			assert (used.line_boxes.len == 0) == skipped
			published := run_inline_formatting_context(mut state, container, mut used, .intrinsic_sizing, space)
			assert measured == published.automatic_content_width
			assert used.line_boxes.len > 0
		}
	}
}
