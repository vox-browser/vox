module layout

import css
import dom

fn test_retained_inline_inputs_publish_exact_size_and_keep_transformed_text() {
	$if !prealloc { return }
	mut document := dom.Document.create(dom.url_about_blank())
	document.enable_native_storage()
	mut owner := document.enter_native_storage()
	defer {
		owner.finish()
		document.finalize()
		document.release_native_storage()
	}
	mut element := document.create_element('div')!
	element.set_attribute_value('style', 'display:block;font:16px/20px SerenitySans;text-transform:uppercase')
	style := css.css_style_computer_for(document).compute_style(dom.AbstractElement.new(element, none))
	mut container := BlockContainer.new(document, none, style)
	container.set_children_are_inline(true)
	for source in ['first ', 'second ', 'third ', 'fourth '] {
		text := TextNode.new(document, document.create_text_node(source).as_node(), source)
		container.append_child(unsafe { &Node(text) })
	}
	assign_layout_indexes(unsafe { &Node(container) })
	mut state := LayoutState.new()
	mut used := state.get_mutable(unsafe { &NodeWithStyle(container) })
	width := CSSPixels.new(180)
	used.set_content_width(width)
	space := AvailableSpace.new(AvailableSize.make_definite(width), AvailableSize.make_indefinite())
	_ = run_inline_formatting_context_internal(mut state, container, mut used, .normal, space, none)
	key := u64(voidptr(container))
	cached := state.inline_layouts_[key] or { panic('missing retained inline layout') }
	assert cached.inputs.len == 5
	assert cached.inputs.cap == cached.inputs.len
	arena := document.native_storage().arena
	assert arena.contains(cached.inputs.data)
	assert arena.contains(cached.inputs[1].text.str)
	assert cached.inputs[1].text == 'FIRST '
	assert cached.inputs[4].text == 'FOURTH '
	assert used.line_boxes.len > 0
}
