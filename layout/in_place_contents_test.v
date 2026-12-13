module layout

import dom
import html
import os

fn contents_handle(document &dom.Document, id string) voidptr {
	element := document.get_element_by_id(id) or { panic(id) }
	mirror := element.as_node().unsafe_layout_node() or { panic('no box for ${id}') }
	return mirror.real_layout_handle()
}

fn contents_matches_full_rebuild(mut document dom.Document, label string) {
	before := (document.record_display_list() or { panic('paint') }).dump()
	document.set_needs_full_layout_tree_update(true)
	document.update_layout(.debugging)
	assert (document.record_display_list() or { panic('full paint') }).dump() == before, label
}

fn contents_document(group string) &dom.Document {
	return html.parse_document('<!doctype html><style>
		body{margin:0;font:16px/20px sans-serif}
		#app{padding:4px}
		.box{height:30px;margin:2px 0;background:#eee}
		.row{display:flex;height:20px;background:#ccc}
		.flex{display:flex;gap:3px}
		.group{display:contents}
		.marked::before{content:"*"}
		.group .gone{display:none}
	</style><body>
		<div id="app">
			<div id="a" class="box">a</div>
			${group}
		</div>
		<p id="tail">tail</p>
	</body>')
}

// A display: contents child places its children's boxes in its parent's
// list. The in-place update re-syncs that flattened list and keeps the
// committed tree, painting what a complete rebuild paints.
fn test_contents_children_keep_the_committed_tree() {
	mut document := contents_document('<div id="group" class="group">
				<div id="x" class="box">x</div>
				<div id="y" class="box">y</div>
			</div>
			<div id="wrap"><div id="w1" class="box">w1</div> <div id="w2" class="box gone">w2</div></div>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 300)
	enabled := os.getenv('VOX_DISABLE_IN_PLACE_TREE_UPDATE') == ''
		&& os.getenv('VOX_DISABLE_IN_PLACE_CONTENTS_CHILDREN') == ''
	mut app := document.get_element_by_id('app') or { panic('app') }
	mut app_node := app.as_node()
	for step in ['append-parent', 'append-group', 'restyle', 'remove', 'unbox', 'flex-group'] {
		kept_app := contents_handle(document, 'app')
		kept_tail := contents_handle(document, 'tail')
		updated_before, _ := in_place_tree_update_statistics()
		match step {
			'append-parent' {
				mut added := document.create_element('div') or { panic(err) }
				added.set_attribute_value('class', 'box')
				mut added_node := added.as_node()
				added_node.append_child(document.create_text_node('c').as_node()) or { panic(err) }
				app_node.append_child(added_node) or { panic(err) }
			}
			'append-group' {
				mut group := document.get_element_by_id('group') or { panic('group') }
				mut added := document.create_element('div') or { panic(err) }
				added.set_attribute_value('id', 'z')
				added.set_attribute_value('class', 'box')
				mut group_node := group.as_node()
				group_node.append_child(added.as_node()) or { panic(err) }
			}
			'restyle' {
				mut y := document.get_element_by_id('y') or { panic('y') }
				y.set_attribute_value('class', 'row')
			}
			'remove' {
				mut x := document.get_element_by_id('x') or { panic('x') }
				x.as_node().remove(false)
			}
			'unbox' {
				// #wrap had a box: its children now join #app's list, and
				// #w2 stops being rendered.
				mut wrap := document.get_element_by_id('wrap') or { panic('wrap') }
				wrap.set_attribute_value('class', 'group')
			}
			else {
				app.set_attribute_value('class', 'flex')
			}
		}
		document.update_layout(.debugging)
		updated_after, _ := in_place_tree_update_statistics()
		if enabled && step != 'flex-group' {
			assert updated_after == updated_before + 1, step
			assert contents_handle(document, 'app') == kept_app, step
			assert contents_handle(document, 'tail') == kept_tail, step
		}
		if step == 'unbox' {
			for id in ['wrap', 'w2'] {
				element := document.get_element_by_id(id) or { panic(id) }
				assert element.as_node().unsafe_layout_node() == none, id
			}
		}
		contents_matches_full_rebuild(mut document, step)
	}
}

// Visible text and generated content of a contents element get boxes of their
// own from the complete builder; such lists keep it.
fn test_contents_text_and_generated_boxes_keep_the_complete_builder() {
	for group in ['<div class="group">loose text<div class="box">x</div></div>',
		'<div class="group marked"><div class="box">x</div></div>'] {
		mut document := contents_document(group)
		defer { document.finalize() }
		_ = layout_document_typed_in_viewport(document, 400, 300)
		mut app := document.get_element_by_id('app') or { panic('app') }
		updated_before, declined_before := in_place_tree_update_statistics()
		mut added := document.create_element('div') or { panic(err) }
		added.set_attribute_value('class', 'box')
		mut app_node := app.as_node()
		app_node.append_child(added.as_node()) or { panic(err) }
		document.update_layout(.debugging)
		updated_after, declined_after := in_place_tree_update_statistics()
		assert updated_after == updated_before, group
		if os.getenv('VOX_DISABLE_IN_PLACE_TREE_UPDATE') == '' {
			assert declined_after == declined_before + 1, group
		}
		contents_matches_full_rebuild(mut document, group)
	}
}
