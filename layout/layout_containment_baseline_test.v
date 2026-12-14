module layout

import html

fn contained_baseline_node(root &Node, id string) ?&Node {
	if owner := root.dom_node() {
		if element := owner.as_element() { if element.get_attribute_value('id') == id { return root } }
	}
	for child in root.children() { if found := contained_baseline_node(child, id) { return found } }
	return none
}

fn test_layout_containment_synthesizes_a_baseline_at_the_box_edge() {
	for containment in ['contain:layout', 'content-visibility:auto'] {
		for display in ['inline-block', 'inline-flex', 'inline-grid'] {
			mut document := html.parse_document('<!doctype html><style>body{margin:0}#box{display:${display};${containment};width:100px;height:80px;font:16px/20px monospace}</style><div id="box">First<br>Last</div>')
			defer { document.finalize() }
			result := run_document_layout(document, 800, 600) or { panic('layout') }
			node := contained_baseline_node(result.root, 'box') or { panic('box') }
			assert node.has_layout_containment()
			assert layout_box_baseline(result.state, node, .first).to_double() == 80, '${containment} ${display}'
			assert layout_box_baseline(result.state, node, .last).to_double() == 80, '${containment} ${display}'
		}
	}
}

fn test_stacking_and_positioning_respect_containment_eligibility() {
	mut document := html.parse_document('<!doctype html><div id="ordinary">a</div>
		<span id="inline" style="contain:layout paint">b</span>
		<span id="atomic" style="display:inline-block;contain:paint">c</span>
		<div id="auto" style="content-visibility:auto">d</div>
		<table><tr id="row" style="contain:layout"><td id="cell" style="contain:layout">e</td></tr></table>')
	defer { document.finalize() }
	result := run_document_layout(document, 800, 600) or { panic('layout') }
	for id in ['ordinary', 'inline', 'atomic', 'auto', 'row', 'cell'] {
		node := contained_baseline_node(result.root, id) or { panic(id) }
		expected := id in ['atomic', 'auto', 'cell']
		assert node.has_layout_or_paint_containment(node.computed_values()) == expected, id
		assert node.establishes_stacking_context() == expected, id
		assert node.computed_values_establish_absolute_positioning_containing_block() == expected, id
		assert node.establishes_a_fixed_positioning_containing_block() == expected, id
	}
}

fn test_initial_positioning_effects_preserve_independent_stacking_and_position_triggers() {
	mut document := html.parse_document('<!doctype html>
		<div id="plain"></div><div id="relative" style="position:relative"></div>
		<div id="opacity" style="opacity:0.5"></div><div id="isolated" style="isolation:isolate"></div>
		<div style="display:flex"><div id="item" style="z-index:1"></div></div>
		<div id="hint" style="will-change:transform"></div>
		<div id="offset" style="transform:translateX(1px)"></div>
		<div id="blur" style="filter:blur(1px)"></div>')
	defer { document.finalize() }
	result := run_document_layout(document, 800, 600) or { panic('layout') }
	for id in ['plain', 'relative', 'opacity', 'isolated', 'item', 'hint', 'offset', 'blur'] {
		node := contained_baseline_node(result.root, id) or { panic(id) }
		effects := id in ['hint', 'offset', 'blur']
		assert node.computed_values().has_initial_positioning_effects() == !effects, id
		assert node.establishes_stacking_context() == (id !in ['plain', 'relative']), id
		assert node.establishes_an_absolute_positioning_containing_block() == (effects || id == 'relative'), id
		assert node.establishes_a_fixed_positioning_containing_block() == effects, id
	}
}
