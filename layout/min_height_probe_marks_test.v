module layout

import dom
import html
import os

fn min_height_probe_matches_full_rebuild(mut document dom.Document, label string) {
	before := (document.record_display_list() or { panic('paint') }).dump()
	document.set_needs_full_layout_tree_update(true)
	document.update_layout(.debugging)
	assert (document.record_display_list() or { panic('full paint') }).dump() == before, label
}

fn min_height_probe_shell(rows int) &dom.Document {
	mut paragraphs := []string{}
	for index in 0 .. rows {
		paragraphs << '<p id="p${index}">row ${index} <a href="#">link</a></p>'
	}
	mut document := html.parse_document('<!doctype html><style>body{margin:0;font:16px/20px sans-serif}p{margin:4px 0}#app{display:flex;flex-direction:column;min-height:100vh}header{display:flex;gap:8px;border-bottom:1px solid}main{flex:1;border:2px solid}footer{height:30px;border-top:1px solid}</style><body><div id="app"><header><span>logo</span><nav><a href="#">one</a><a href="#">two</a></nav></header><main id="main"><div id="deep"><section id="rows">${paragraphs.join('')}</section></div></main><footer>end</footer></div></body>')
	_ = layout_document_typed_in_viewport(document, 800, 600)
	_ = layout_document_typed_in_viewport(document, 800, 600)
	return document
}

// An app shell with `min-height: 100vh` and taller content: its min-height
// probe matched its real layout, so a change inside the page that keeps the
// heights relays out from a root below the shell instead of running the
// complete pass.
fn test_changes_inside_a_tall_min_height_shell_relayout_incrementally() {
	mut document := min_height_probe_shell(60)
	defer { document.finalize() }
	enabled := os.getenv('VOX_RETAIN_MIN_HEIGHT_PROBE_MARKS') == ''
		&& os.getenv('VOX_DISABLE_INCREMENTAL_LAYOUT') == ''
	if enabled {
		assert min_height_probe_cleared_mark_count() > 0
	}
	for step in ['style', 'text', 'insert'] {
		before := incremental_layout_pass_count()
		match step {
			'style' {
				mut deep := document.get_element_by_id('deep') or { panic('deep') }
				deep.set_attribute_value('style', 'padding-left:3px')
			}
			'text' {
				mut row := document.get_element_by_id('p7') or { panic('p7') }
				mut text := row.as_node().first_child() or { panic('text') }
				text.set_node_value('row 7, edited ') or { panic(err) }
			}
			else {
				mut row := document.get_element_by_id('p9') or { panic('p9') }
				mut extra := document.create_element('b') or { panic(err) }
				extra.as_node().append_child(document.create_text_node('new').as_node()) or { panic(err) }
				row.as_node().append_child(extra.as_node()) or { panic(err) }
			}
		}
		document.update_layout(.debugging)
		if enabled {
			assert incremental_layout_pass_count() > before, step
		}
		min_height_probe_matches_full_rebuild(mut document, step)
	}
}

// Content shorter than the minimum: the real layout used the minimum, so the
// probe keeps its marks; changes still lay out exactly as a rebuild.
fn test_changes_inside_a_short_min_height_shell_match_a_rebuild() {
	mut document := min_height_probe_shell(3)
	defer { document.finalize() }
	mut row := document.get_element_by_id('p1') or { panic('p1') }
	mut text := row.as_node().first_child() or { panic('text') }
	text.set_node_value('a longer first row') or { panic(err) }
	document.update_layout(.debugging)
	min_height_probe_matches_full_rebuild(mut document, 'short')
}

// Removing content until the shell is shorter than its minimum changes the
// probe's outcome: the main area must grow to fill the minimum again.
fn test_content_falling_below_the_minimum_matches_a_rebuild() {
	mut document := min_height_probe_shell(60)
	defer { document.finalize() }
	mut rows := document.get_element_by_id('rows') or { panic('rows') }
	for index in 2 .. 60 {
		mut row := document.get_element_by_id('p${index}') or { panic('p${index}') }
		rows.as_node().remove_child(row.as_node()) or { panic(err) }
	}
	document.update_layout(.debugging)
	min_height_probe_matches_full_rebuild(mut document, 'shrunk')
}

fn min_height_probe_test_node(document &dom.Document, id string) &Node {
	element := document.get_element_by_id(id) or { panic('missing ${id}') }
	handle := element.as_node().unsafe_layout_node() or { panic('missing layout for ${id}') }
	return unsafe { &Node(handle.real_layout_handle()) }
}

fn test_nested_grid_min_height_uses_only_ancestor_geometry_available_to_the_probe() {
	mut document := html.parse_document('<!doctype html><style>
		#outer { width: 200px }
		#root { display: grid; width: 160px }
		#minimum { display: grid; min-height: 80px }
		#content { height: 32px }
	</style><div id="outer"><div><div id="root">
		<div><div id="minimum"><div id="content"></div></div></div>
	</div></div></div>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 300)
	root := min_height_probe_test_node(document, 'root')
	styled := root.as_node_with_style()?
	containing := root.containing_block()?
	parent := unsafe { &Node(containing) }.as_node_with_style()?
	outer := min_height_probe_test_node(document, 'outer').as_node_with_style()?
	minimum := min_height_probe_test_node(document, 'minimum').as_node_with_style()?
	mut source := LayoutState.new()
	mut parent_values := source.get_mutable(parent)
	parent_values.set_content_width(CSSPixels.new(200))
	parent_values.set_has_definite_width(true)
	mut probe := LayoutState.new_for_subtree(styled)
	defer { probe.release_measurement() }
	probe.populate_node_from(mut source, parent)
	assert probe.try_get(outer) == none
	mut used := probe.get_mutable(styled)
	used.set_content_width(CSSPixels.new(160))
	used.set_has_definite_width(true)
	space := AvailableSpace.new(AvailableSize.make_definite(CSSPixels.new(160)), AvailableSize.make_indefinite())
	result := run_grid_formatting_context(mut probe, root, mut used, .normal, space)
	assert result.automatic_content_height == CSSPixels.new(80)
	assert probe.get(minimum).content_height() == CSSPixels.new(80)
	assert probe.try_get(outer) == none
}
