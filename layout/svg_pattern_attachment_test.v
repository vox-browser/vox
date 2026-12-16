module layout

import html

fn test_svg_pattern_attachment_uses_resolved_content_per_owner() {
	document := html.parse_document('<!doctype html><svg><defs>
		<pattern id="a" width="1" height="1"><rect width="1" height="1"/></pattern>
		<pattern id="b" width="1" height="1"><circle r="1"/></pattern>
		<pattern id="alias" href="#a"/>
		</defs>
		<rect id="shared" width="10" height="10" fill="url(#a)" stroke="url(#a)"/>
		<rect id="linked" width="10" height="10" fill="url(#alias)" stroke="url(#a)"/>
		<rect id="distinct" width="10" height="10" fill="url(#a)" stroke="url(#b)"/>
		<rect id="stroke" width="10" height="10" stroke="url(#b)"/>
		<rect id="plain" width="10" height="10"/>
	</svg>')
	_ := run_document_layout(document, 200, 100) or { panic('layout failed') }
	for index, id in ['shared', 'linked', 'distinct', 'stroke', 'plain'] {
		element := document.get_element_by_id(id) or { panic(id) }
		bridge := element.as_node().unsafe_layout_node() or { panic(id) }
		node := unsafe { &Node(bridge.real_layout_handle()) }
		count := node.children().len
		assert count == [1, 1, 2, 1, 0][index]
	}
}
