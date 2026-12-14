module layout

import html

fn test_box_paint_inputs_keep_effects_and_distinguish_empty_layers() {
	mut document := html.parse_document('<!doctype html><style>
		div{width:100px;height:50px;color:blue;background-color:red}
		#plain{background-image:none,none}
		#effect{filter:blur(2px);border-radius:10px}
		#mixed{background-image:none,linear-gradient(currentColor,white)}
	</style><div id="plain"></div><div id="effect"></div><div id="mixed"></div>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 300)
	state := document_layout_result(document)?.state
	for id in ['plain', 'effect', 'mixed'] {
		element := document.get_element_by_id(id)?
		projection := element.as_node().unsafe_layout_node()?
		node := unsafe { &Node(projection.real_layout_handle()) }
		computed := node.computed_values()
		context, layers := box_paint_inputs(node, computed, computed.color())
		current := context.current_color or { panic('missing current color') }
		assert current == computed.color()
		assert layers == (retain_empty_paint_inputs || id == 'mixed')
		box := uncached_block_box_from_typed_layout_shallow(node, state, [6]f64{})
		assert box.background_color.r == 255
		assert box.filters().filter.has_filters() == (id == 'effect')
		assert (box.decorations().border_radii != BoxRadii{}) == (id == 'effect')
		assert (box.decorations().background_gradient != none) == (id == 'mixed')
	}
}
