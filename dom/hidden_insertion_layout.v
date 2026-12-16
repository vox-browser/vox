module dom

import os

const retain_hidden_insertion_tree_updates = os.getenv('VOX_RETAIN_HIDDEN_INSERTION_TREE_UPDATES') != ''

// An element computed as display: none, without a box, renders no boxes for
// any descendant, so an insertion below it cannot change the layout tree.
// Scripts keep inserting <link>, <script> and <meta> elements into <head>,
// and each insertion used to make the next layout rebuild the document's
// layout tree (about 200 million instructions on the archived
// github.com/vlang/v page). A later display change of the element marks its
// own tree update. VOX_RETAIN_HIDDEN_INSERTION_TREE_UPDATES=1 marks it anyway.
fn (n &Node) insertion_cannot_create_boxes() bool {
	if retain_hidden_insertion_tree_updates || n.unsafe_layout_node() != none { return false }
	element := n.as_element() or { return false }
	properties := element.el_computed_properties() or { return false }
	return properties.display().is_none()
}

const retain_hidden_text_clear_layout = os.getenv('VOX_RETAIN_HIDDEN_TEXT_CLEAR_LAYOUT') == '1'

// Clearing a lone unrendered text node cannot remove any boxes below a
// display:none boundary. Missing layout alone is insufficient (display:
// contents, deferred layout and whitespace collapsing can all lack boxes).
fn (n &Node) clears_hidden_text_without_boxes() bool {
	if retain_hidden_text_clear_layout || n.children.len != 1 || !n.children[0].is_text()
		|| n.children[0].unsafe_layout_node() != none || !n.is_connected() {
		return false
	}
	for current := ?&Node(n); current != none; {
		node := current or { break }
		if node.unsafe_layout_node() != none { return false }
		element := node.as_element() or { return false }
		if !element.is_html_element() || element.rendered_in_top_layer()
			|| element.shadow_root() != none { return false }
		if properties := element.el_computed_properties() {
			if properties.display().is_none() { return true }
		}
		current = node.parent()
	}
	return false
}
