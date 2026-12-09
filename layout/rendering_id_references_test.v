module layout

import dom
import html

// Only ids that layout or paint resolved from a URL fragment can change
// rendering when an element enters, leaves or renames them.
fn id_reference_document(markup string) &dom.Document {
	address := dom.URL{value: 'https://id-references.example/'}
	return html.parse_navigation_document(markup, address, address.origin(), none) or { panic(err) }
}

fn id_reference_paint(mut document dom.Document) string {
	document.update_layout(.debugging)
	return (document.record_display_list() or { panic('paint') }).dump()
}

fn id_reference_full_oracle(mut document dom.Document, painted string) {
	document.set_needs_full_layout_tree_update(true)
	assert id_reference_paint(mut document) == painted
}

fn test_unreferenced_ids_keep_the_layout_tree() {
	mut document := id_reference_document('<!doctype html><div id="changed">a</div><section id="stable"><p>text</p></section><svg width="10" height="10"><rect width="10" height="10" fill="url(#paint) red"/></svg>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 200, 100)
	_ = id_reference_paint(mut document)
	assert document.rendering_references_id('paint')
	assert !document.rendering_references_id('changed')

	mut changed := document.get_element_by_id('changed') or { panic('changed') }
	changed.set_attribute_value('id', 'renamed')
	assert !document.needs_full_layout_tree_update()
	mut fresh := document.create_element('div') or { panic(err) }
	fresh.set_attribute_value('id', 'fresh')
	mut stable := document.get_element_by_id('stable') or { panic('stable') }
	mut stable_node := stable.as_node()
	stable_node.append_child(fresh.as_node()) or { panic(err) }
	assert !document.needs_full_layout_tree_update()
	mut fresh_node := fresh.as_node()
	fresh_node.remove(false)
	assert !document.needs_full_layout_tree_update()
	painted := id_reference_paint(mut document)
	id_reference_full_oracle(mut document, painted)

	// The referenced id resolves to the renamed element now.
	mut renamed := document.get_element_by_id('renamed') or { panic('renamed') }
	renamed.set_attribute_value('id', 'paint')
	assert document.needs_full_layout_tree_update()
	collided := id_reference_paint(mut document)
	id_reference_full_oracle(mut document, collided)
}

fn test_referenced_ids_rebuild_when_a_paint_server_takes_them() {
	mut document := id_reference_document('<!doctype html><svg width="10" height="10"><defs><linearGradient id="other"><stop stop-color="green"/></linearGradient></defs><rect width="10" height="10" fill="url(#late) red"/></svg>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 200, 100)
	before := id_reference_paint(mut document)
	assert document.rendering_references_id('late')
	mut gradient := document.get_element_by_id('other') or { panic('gradient') }
	gradient.set_attribute_value('id', 'late')
	assert document.needs_full_layout_tree_update()
	after := id_reference_paint(mut document)
	assert after != before
	id_reference_full_oracle(mut document, after)

	// Removing the id again restores the fallback color.
	mut taken := document.get_element_by_id('late') or { panic('late') }
	taken.set_attribute_value('id', 'gone')
	assert id_reference_paint(mut document) == before
}

// typed_paint_adapter_test.v covers the same collision with command fields.
fn test_referenced_id_collisions_resolve_to_the_next_element_in_tree_order() {
	mut document := id_reference_document('<!doctype html><div id="paint" style="display:none"></div><svg width="10" height="10"><defs><linearGradient id="paint"><stop stop-color="green"/></linearGradient></defs><rect width="10" height="10" fill="url(#paint) red"/></svg>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 200, 100)
	before := id_reference_paint(mut document)
	mut collision := document.get_element_by_id('paint') or { panic('collision') }
	collision.set_attribute_value('id', 'other')
	assert document.needs_full_layout_tree_update()
	after := id_reference_paint(mut document)
	assert after != before
	id_reference_full_oracle(mut document, after)
	mut moved := document.get_element_by_id('other') or { panic('other') }
	moved.set_attribute_value('id', 'paint')
	assert id_reference_paint(mut document) == before
}

// The display-list dump omits gradient stops; read them from the renderer
// snapshot the paint recording consumed.
fn svg_gradient_stop_colors(document &dom.Document) string {
	result := document_layout_result(document) or { panic('layout') }
	mut colors := []string{}
	for command in result.paint_tree.paint_commands() {
		gradient := command.fill_linear_gradient() or { continue }
		for stop in gradient.gradient.color_stops {
			colors << '${stop.color.r},${stop.color.g},${stop.color.b}'
		}
	}
	return colors.join(' ')
}

fn svg_paint_resource_layout_root(document &dom.Document) voidptr {
	result := document_layout_result(document) or { panic('layout') }
	return voidptr(result.root)
}

// Gradients own no layout boxes: their changes refresh the paint tree and keep
// the committed layout tree, painting what a complete rebuild paints.
fn test_gradient_changes_refresh_paint_without_rebuilding_the_layout_tree() {
	mut document := id_reference_document('<!doctype html><svg width="10" height="10"><defs><linearGradient id="paint"><stop id="stop" stop-color="red"/></linearGradient></defs><rect width="10" height="10" fill="url(#paint)"/></svg>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 200, 100)
	_ = id_reference_paint(mut document)
	assert svg_gradient_stop_colors(document) == '255,0,0'
	root := svg_paint_resource_layout_root(document)

	mut stop := document.get_element_by_id('stop') or { panic('stop') }
	stop.set_attribute_value('stop-color', 'green')
	assert !document.needs_full_layout_tree_update()
	recolored := id_reference_paint(mut document)
	assert svg_gradient_stop_colors(document) == '0,128,0'
	assert svg_paint_resource_layout_root(document) == root
	id_reference_full_oracle(mut document, recolored)

	// Stops entering and leaving the gradient request no complete rebuild.
	// The inserted node itself still updates the layout tree; a gradient
	// taking a referenced id is an id change, which rebuilds (tests above).
	mut late_stop := document.create_element_ns('http://www.w3.org/2000/svg', 'stop') or { panic(err) }
	late_stop.set_attribute_value('offset', '1')
	late_stop.set_attribute_value('stop-color', 'yellow')
	mut gradient := document.get_element_by_id('paint') or { panic('paint') }
	mut gradient_node := gradient.as_node()
	mut late_node := late_stop.as_node()
	gradient_node.append_child(late_node) or { panic(err) }
	assert !document.needs_full_layout_tree_update()
	inserted := id_reference_paint(mut document)
	assert svg_gradient_stop_colors(document) == '0,128,0 255,255,0'
	id_reference_full_oracle(mut document, inserted)

	late_node.remove(false)
	assert !document.needs_full_layout_tree_update()
	assert id_reference_paint(mut document) == recolored
	assert svg_gradient_stop_colors(document) == '0,128,0'
}

// Masks instantiate layout boxes under each referencing box.
fn test_mask_changes_still_rebuild_the_layout_tree() {
	mut document := id_reference_document('<!doctype html><svg width="10" height="10"><defs><mask id="mask"><rect width="10" height="10" fill="white"/></mask></defs><rect width="10" height="10" fill="green" mask="url(#mask)"/></svg>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 200, 100)
	before := id_reference_paint(mut document)
	mut extra := document.create_element_ns('http://www.w3.org/2000/svg', 'rect') or { panic(err) }
	extra.set_attribute_value('width', '5')
	extra.set_attribute_value('height', '5')
	mut mask := document.get_element_by_id('mask') or { panic('mask') }
	mut mask_node := mask.as_node()
	mask_node.append_child(extra.as_node()) or { panic(err) }
	assert document.needs_full_layout_tree_update()
	after := id_reference_paint(mut document)
	assert after != before
	id_reference_full_oracle(mut document, after)
}
