module layout

import html

fn test_visible_overflow_propagates_through_a_non_scrolling_box() {
	mut document := html.parse_document('<!doctype html><style>
		body{margin:0}
		#outer{width:100px;height:50px;overflow:auto}
		#middle{width:80px;height:20px}
		#inner{width:180px;height:110px;margin-right:50px}
	</style><div id="outer"><div id="middle"><div id="inner"></div></div></div>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 300)
	for id in ['outer', 'middle'] {
		element := document.get_element_by_id(id)?
		used := element.paintable_box()?
		rect := used.scrollable_overflow_rect()?
		assert rect.width_ == 180
		assert rect.height_ == 110
		assert used.has_scrollable_overflow() == (id == 'outer')
	}
}

fn test_scroll_container_includes_normal_flow_end_margin_and_padding() {
	mut document := html.parse_document('<!doctype html><style>
		body{margin:0}
		#outer{width:100px;height:50px;overflow:auto;padding:10px}
		#inner{width:180px;height:110px;margin-right:50px}
	</style><div id="outer"><div id="inner"></div></div>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 300)
	element := document.get_element_by_id('outer')?
	used := element.paintable_box()?
	rect := used.scrollable_overflow_rect()?
	assert rect.width_ == 250
	assert rect.height_ == 130
}

fn test_overflow_preserves_child_translation_with_untransformed_ancestors() {
	for effect in ['transform:translateX(50px)', 'translate:50px'] {
		mut document := html.parse_document('<!doctype html><style>
			body{margin:0}
			#outer{width:100px;height:50px;overflow:auto}
			#inner{width:80px;height:20px;${effect}}
		</style><div id="outer"><div><div id="inner"></div></div></div>')
		defer { document.finalize() }
		_ = layout_document_typed_in_viewport(document, 400, 300)
		element := document.get_element_by_id('outer')?
		used := element.paintable_box()?
		rect := used.scrollable_overflow_rect()?
		assert rect.width_ == 130
		assert used.has_scrollable_overflow()
	}
}

fn test_overflow_index_preserves_interleaved_containing_block_order() {
	mut boxes := ContainedLayoutBoxes{slots: []u32{len: 4}}
	mut expected := []&Node{}
	for i in 0 .. 80 {
		node := &Node{}
		expected << node
		boxes.add(u32(i % 4) * 3, node)
	}
	assert boxes.groups.len == 2
	assert boxes.sparse.len == 2
	assert boxes.children(1) == none
	assert boxes.children(4) == none
	for i in 0 .. 4 {
		children := boxes.children(u32(i) * 3) or { panic('missing group') }
		assert children.len == 20
		for j, child in children {
			assert voidptr(child) == voidptr(expected[j * 4 + i])
		}
	}
}

fn test_nested_overflow_uses_child_origin_before_transforming_descendants() {
	mut document := html.parse_document('<!doctype html><style>
		body{margin:0}
		#outer{width:100px;height:60px;overflow:auto}
		#middle{margin-left:15px;width:40px;transform:translateX(20px)}
		#inner{width:130px;height:10px}
	</style><div id="outer"><div id="middle"><div id="inner"></div></div></div>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 300)
	outer := document.get_element_by_id('outer')?.paintable_box()?
	middle := document.get_element_by_id('middle')?.paintable_box()?
	assert middle.scrollable_overflow_rect()?.width_ == 130
	assert outer.scrollable_overflow_rect()?.width_ == 165
}

fn test_overflow_containment_keeps_child_border_and_stops_descendants() {
	for containment in ['none', 'layout', 'paint', 'size'] {
		mut document := html.parse_document('<!doctype html><style>
			body{margin:0}
			#outer{width:60px;height:40px;overflow:auto}
			#middle{contain:${containment};width:80px;height:50px;border:2px solid}
			#inner{width:180px;height:110px}
		</style><div id="outer"><div id="middle"><div id="inner"></div></div></div>')
		defer { document.finalize() }
		_ = layout_document_typed_in_viewport(document, 400, 300)
		outer := document.get_element_by_id('outer')?.paintable_box()?
		rect := outer.scrollable_overflow_rect()?
		if containment in ['layout', 'paint'] {
			assert rect.width_ == 84
			assert rect.height_ == 54
		} else {
			assert rect.width_ == 182
			assert rect.height_ == 112
		}
	}
}

fn test_packed_overflow_keeps_root_sparse_and_interleaved_boxes_in_preorder() {
	mut packed := ContainedLayoutBoxes{packed: true, slots: []u32{len: 5}}
	mut reference := ContainedLayoutBoxes{slots: []u32{len: 5}}
	root := &Node{}
	packed.visit(root, &UsedValues{})
	for i in 0 .. 80 {
		child := &Node{}
		key := u32(i % 4) * 2
		packed.visit(child, &UsedValues{})
		packed.add(key, child)
		reference.add(key, child)
	}
	packed.pack()
	assert packed.preorder.len == 81
	assert voidptr(packed.preorder[0].node) == voidptr(root)
	assert packed.flat.len == 60
	assert packed.groups.len == 0
	for key in 0 .. 8 {
		expected := reference.children(u32(key)) or {
			assert packed.children(u32(key)) == none
			continue
		}
		actual := packed.children(u32(key))?
		assert actual.len == expected.len
		for i, node in actual {
			assert voidptr(node) == voidptr(expected[i])
			assert voidptr(node) == voidptr(packed.preorder[1 + i * 4 + key / 2].node)
		}
	}
}

fn test_transformed_overflow_propagates_only_extra_descendant_extent() {
	for width in [40, 130] {
		mut document := html.parse_document('<!doctype html><style>
			body{margin:0}
			#outer{width:100px;height:60px;overflow:auto}
			#middle{width:40px;height:20px;transform:translateX(80px)}
			#inner{width:${width}px;height:10px}
		</style><div id="outer"><div id="middle"><div id="inner"></div></div></div>')
		defer { document.finalize() }
		_ = layout_document_typed_in_viewport(document, 400, 300)
		outer := document.get_element_by_id('outer')?.paintable_box()?
		middle := document.get_element_by_id('middle')?.paintable_box()?
		assert middle.scrollable_overflow_rect()?.width_ == width
		assert outer.scrollable_overflow_rect()?.width_ == width + 80
		assert outer.has_scrollable_overflow()
	}
}
