@[has_globals]
module layout

import css
import dom
import os

const disable_retained_flow_items = os.getenv('VOX_DISABLE_RETAINED_FLOW_ITEMS') != ''
const retained_flow_item_diagnostics = os.getenv('VOX_RETAINED_FLOW_ITEM_DIAGNOSTICS') != ''

__global retained_flow_item_reported bool

struct RetainedFlowSubtree {
	root     &Node
	elements []&dom.Element
}

@[heap]
struct RetainedFlowValidationCache {
	inputs []RetainedInlineInput
	elements []&dom.Element
}

fn collect_retained_flow_validation_inputs(node &Node, root bool,
	mut inputs []RetainedInlineInput) bool {
	style := node.computed_values()
	revision := style.mutation_revision()
	if revision == 0 { return false }
	svg_input := if node.is_svg_svg_box() { retained_simple_svg_input(node) } else { none }
	if node.is_svg_svg_box() && svg_input == none { return false }
	inputs << RetainedInlineInput{
		node: node
		style: style
		style_revision: revision
		child_count: node.child_count()
		parent_id: if root { u64(0) } else if parent := node.parent() { u64(voidptr(parent)) } else { 0 }
		sibling_index: node.index_in_parent_
		text: if text := node.as_text_node() { text.text_for_rendering() } else { '' }
		simple_svg: svg_input
	}
	for child in node.children() {
		if !collect_retained_flow_validation_inputs(child, false, mut inputs) { return false }
	}
	return true
}

fn retained_flow_validation_is_current(cache &RetainedFlowValidationCache) bool {
	if !retained_inline_inputs_are_current(cache.inputs) { return false }
	for element in cache.elements {
		if retained_flow_element_has_generated_pseudo_style(element) { return false }
		computed := css.computed_properties_for_element(element) or { return false }
		mirror := element.as_node().unsafe_layout_node() or { return false }
		if mirror.real_layout_handle() == unsafe { nil } { return false }
		typed := unsafe { &Node(mirror.real_layout_handle()) }
		if !retained_flow_style_matches(typed, computed) { return false }
	}
	for input in cache.inputs {
		// A provider can change kind or availability without changing CSS.
		// Revalidate it even when this branch already has a validation cache.
		if input.node.is_replaced_element() && !input.node.is_svg_box() && !input.node.is_svg_svg_box()
			&& !retained_flow_raster_image_is_ordinary(input.node) {
			return false
		}
		if dom_node := input.node.dom_node() {
			mirror := dom_node.unsafe_layout_node() or { return false }
			if mirror.real_layout_handle() != voidptr(input.node) { return false }
		}
		if text := input.node.as_text_node() {
			dom_node := input.node.dom_node() or { return false }
			data := dom_node.as_character_data() or { return false }
			if text.source_text_ != data.data() || text.source_range_length_ != none
				|| text.first_letter_ != none { return false }
		}
	}
	return true
}

fn retained_flow_element_has_generated_pseudo_style(element &dom.Element) bool {
	if !layout_may_have_pseudo_records(element) { return false }
	// A new generated pseudo invalidates the parent's child construction. The
	// originating element can still have its old ordinary principal box, with
	// unchanged main style and DOM children. That old tree cannot supply the
	// newly generated boxes, even when its cached validation inputs still match.
	for pseudo in [dom.PseudoElement.before, .after, .first_letter, .marker, .backdrop]! {
		if dom.AbstractElement.new(element, pseudo).computed_properties() != none { return true }
		// A removed rule clears its computed style before the builder retires
		// the previous generated box. Keeping that box would paint stale text.
		if pseudo in [.before, .after] && element.get_pseudo_element_node(int(pseudo)) != none {
			return true
		}
	}
	return false
}

// TreeBuilder's DOM invalidation flags identify the branches which need new
// boxes. Keep ordinary flow and text-only block grid/flex branches outside
// those mutations, including text shaping caches and live DOM layout boundaries.
// Formatting and geometry
// still run against a fresh LayoutState for the whole resulting tree.
fn reusable_clean_flow_subtree(element &dom.Element, mut rejected map[u64]bool) ?RetainedFlowSubtree {
	if rejected[u64(voidptr(element))] { return none }
	dom_root := element.as_node()
	if dom_root.needs_layout_tree_update_() || dom_root.child_needs_layout_tree_update_() {
		return none
	}
	// SVG references can instantiate one DOM subtree at several positions.
	// Namespace-bridging descendants keep independent boxes in the full builder.
	mut ancestor := dom_root.parent_or_shadow_host()
	for ancestor != none {
		current := ancestor or { break }
		if parent_element := current.as_element() {
			if !parent_element.is_html_element() { return none }
		}
		ancestor = current.parent_or_shadow_host()
	}
	computed := css.computed_properties_for_element(element) or { return none }
	// Display changes invalidate the parent which owns this insertion. A node
	// which just became unboxed can still have its previous principal box here.
	if !retained_tree_display_is_supported(computed.display()) {
		return none
	}
	mirror := dom_root.unsafe_layout_node() or { return none }
	if mirror.real_layout_handle() == unsafe { nil } { return none }
	root := unsafe { &Node(mirror.real_layout_handle()) }
	if (!root.is_block_container() && !root.is_inline_node() && !root.is_svg_svg_box()
		&& !retained_tree_is_block_formatting_container(root)) || root.is_anonymous() { return none }
	parent := root.parent() or { return none }
	if parent.is_anonymous() { return none }
	parent_dom := parent.dom_node() or { return none }
	dom_parent := dom_root.parent() or { return none }
	if voidptr(parent_dom) != voidptr(dom_parent) { return none }
	if root.flow_validation_cache_ != unsafe { nil }
		&& retained_flow_layout_node_is_ordinary(root)
		&& retained_flow_validation_is_current(root.flow_validation_cache_) {
		report_retained_flow_item(root)
		report_retained_formatting_tree(root)
		report_retained_flow_style_reuse(root, root.flow_validation_cache_.elements)
		report_retained_flow_image_tree(root.flow_validation_cache_.elements)
		report_retained_flow_svg_tree(root, root.flow_validation_cache_.elements)
		return RetainedFlowSubtree{root: root, elements: root.flow_validation_cache_.elements}
	}
	mut elements := []&dom.Element{}
	if !collect_retained_flow_elements(element, mut elements, mut rejected) { return none }
	mut inputs := []RetainedInlineInput{}
	if collect_retained_flow_validation_inputs(root, true, mut inputs) {
		mut mutable_root := unsafe { &Node(root) }
		mutable_root.flow_validation_cache_ = &RetainedFlowValidationCache{
			inputs: inputs
			elements: elements
		}
	}
	report_retained_flow_item(root)
	report_retained_formatting_tree(root)
	report_retained_flow_style_reuse(root, elements)
	report_retained_flow_image_tree(elements)
	report_retained_flow_svg_tree(root, elements)
	return RetainedFlowSubtree{
		root:     root
		elements: elements
	}
}

// Elements whose boxes the tree builder constructs from their computed style
// alone. Autonomous custom elements (a hyphenated name) are ordinary HTML
// elements to the tree builder; one with a shadow root is rejected above.
fn retained_flow_element_name_is_generic(name string) bool {
	return name in ['div', 'section', 'article', 'aside', 'header', 'footer', 'main', 'nav', 'p',
		'span', 'a', 'strong', 'b', 'em', 'i', 's', 'del', 'small', 'code', 'pre', 'blockquote',
		'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'ul', 'ol', 'li', 'time', 'br', 'form', 'img', 'kbd',
		'label', 'abbr', 'sup', 'sub', 'u', 'mark', 'cite', 'var', 'samp', 'dfn', 'ins', 'dl', 'dt',
		'dd', 'figure', 'figcaption'] || (name.contains('-') && name.len > 1 && name[0] >= `a` && name[0] <= `z`)
}

// VOX_RETAINED_FLOW_REJECTION_DIAGNOSTICS=1: which eligibility rule first
// rejected each clean element whose boxes were rebuilt, cumulative counts with
// the number of DOM elements below each rejected element.
const retained_flow_rejection_diagnostics = os.getenv('VOX_RETAINED_FLOW_REJECTION_DIAGNOSTICS') != ''

__global retained_flow_rejection_counts map[string]int
__global retained_flow_rejection_sizes map[string]int

fn note_retained_flow_rejection(reason string, element &dom.Element) bool {
	if !retained_flow_rejection_diagnostics { return false }
	retained_flow_rejection_counts[reason]++
	retained_flow_rejection_sizes[reason] += retained_flow_rejection_subtree_size(element.as_node())
	return false
}

fn retained_flow_rejection_subtree_size(node &dom.Node) int {
	mut size := if node.is_element() { 1 } else { 0 }
	for child in node.children { size += retained_flow_rejection_subtree_size(child) }
	return size
}

fn report_retained_flow_rejections() {
	if !retained_flow_rejection_diagnostics { return }
	for reason, count in retained_flow_rejection_counts {
		eprintln('VOX_RETAINED_FLOW_REJECTION reason=${reason} count=${count} elements=${retained_flow_rejection_sizes[reason]}')
	}
	retained_flow_rejection_counts = map[string]int{}
	retained_flow_rejection_sizes = map[string]int{}
}

fn retained_flow_ordinary_rejection(node &Node) string {
	if (node.is_svg_box() || node.is_svg_svg_box()) && !retained_flow_svg_node_is_ordinary(node) { return 'svg' }
	if node.is_generated_for_pseudo_element() || node.is_generated_text_node() { return 'generated' }
	if node.is_replaced_element() && !node.is_svg_box() && !node.is_svg_svg_box() && !retained_flow_raster_image_is_ordinary(node) { return 'replaced' }
	if node.is_list_item_box() && !retained_flow_list_item_box_is_static(node) { return 'list-item' }
	if node.is_list_item_marker_box() && !retained_flow_marker_box_is_static(node) { return 'marker' }
	if node.is_absolutely_positioned() && !node.is_image_box() && !retained_flow_absolute_is_ordinary(node) { return 'absolute' }
	if !node.is_text_node() && !retained_tree_display_is_supported(node.display()) {
		return 'display:${node.display().to_string()}'
	}
	if node.is_flex_item() || node.is_grid_item_ { return 'item-role' }
	return 'other'
}

fn collect_retained_flow_elements(element &dom.Element, mut elements []&dom.Element, mut rejected map[u64]bool) bool {
	key := u64(voidptr(element))
	if rejected[key] { return false }
	mut eligible := false
	defer {
		if !eligible { rejected[key] = true }
	}
	node := element.as_node()
	if node.needs_layout_tree_update_() || node.child_needs_layout_tree_update_() { return false }
	if element.is_svg_element() {
		if !collect_retained_flow_svg_elements(element, mut elements) {
			return note_retained_flow_rejection('svg', element)
		}
		return true
	}
	computed := css.computed_properties_for_element(element) or {
		return note_retained_flow_rejection('no-style', element)
	}
	if computed.display().is_none() {
		eligible = true
		return true
	}
	if retained_flow_element_has_generated_pseudo_style_except_static_marker(element, computed) {
		return note_retained_flow_rejection('generated-pseudo', element)
	}
	if retained_flow_rejection_diagnostics {
		if !element.is_html_element() { return note_retained_flow_rejection('non-html', element) }
		if element.shadow_root() != none { return note_retained_flow_rejection('shadow-root', element) }
		if element.rendered_in_top_layer() { return note_retained_flow_rejection('top-layer', element) }
		if computed.content_visibility() != .visible {
			return note_retained_flow_rejection('content-visibility', element)
		}
		if !retained_flow_position_is_supported(element, computed) {
			return note_retained_flow_rejection('position', element)
		}
		if !retained_flow_element_name_is_generic(element.local_name()) {
			return note_retained_flow_rejection('name:${element.local_name()}', element)
		}
	}
	if !element.is_html_element() || element.shadow_root() != none
		|| element.rendered_in_top_layer() || computed.content_visibility() != .visible
		|| !retained_flow_position_is_supported(element, computed)
		|| !retained_flow_element_name_is_generic(element.local_name()) {
		return false
	}
	if value := computed.typed_property_value(.content) {
		if value.to_keyword() !in [.normal, .none_] { return note_retained_flow_rejection('content', element) }
	}
	mirror := node.unsafe_layout_node() or { return note_retained_flow_rejection('no-layout-node', element) }
	if mirror.real_layout_handle() == unsafe { nil } || mirror.continuation_next() != none {
		return note_retained_flow_rejection('no-box-or-continuation', element)
	}
	typed := unsafe { &Node(mirror.real_layout_handle()) }
	if voidptr(typed.document()) != voidptr(element.document()) {
		return note_retained_flow_rejection('document', element)
	}
	if !retained_flow_layout_node_is_ordinary(typed) {
		if !retained_flow_rejection_diagnostics { return false }
		return note_retained_flow_rejection('box:${retained_flow_ordinary_rejection(typed)}', element)
	}
	expects_inline_node := computed.display().is_inline_outside() && computed.display().is_flow_inside()
	if !typed.is_break_node() && !typed.is_image_box()
		&& typed.is_inline_node() != expects_inline_node { return note_retained_flow_rejection('inline-kind', element) }
	for child in typed.children() {
		if !retained_flow_anonymous_layout_is_ordinary(child) {
			if !retained_flow_rejection_diagnostics { return false }
			return note_retained_flow_rejection('child-box:${retained_flow_ordinary_rejection(child)}', element)
		}
	}
	if typed.as_node_with_style() == none { return note_retained_flow_rejection('unstyled', element) }
	if !retained_flow_style_matches(typed, computed)
		|| typed.display() != computed.display() {
		return note_retained_flow_rejection('style-changed', element)
	}
	elements << element
	for child in node.children {
		if child_element := child.as_element() {
			if !collect_retained_flow_elements(child_element, mut elements, mut rejected) {
				return false
			}
		} else if child.is_text() {
			data := child.as_character_data() or { return false }
			text_mirror := child.unsafe_layout_node() or { return note_retained_flow_rejection('text-unboxed', element) }
			if text_mirror.real_layout_handle() == unsafe { nil } { return note_retained_flow_rejection('text-unboxed', element) }
			text := unsafe { &Node(text_mirror.real_layout_handle()) }.as_text_node() or {
				return note_retained_flow_rejection('text-kind', element)
			}
			if text.source_text_ != data.data() || text.source_range_length_ != none
				|| text.first_letter_ != none {
				return note_retained_flow_rejection('text-changed', element)
			}
		}
	}
	eligible = true
	return true
}

fn retained_flow_layout_node_is_ordinary(node &Node) bool {
	if (node.is_svg_box() || node.is_svg_svg_box()) && !retained_flow_svg_node_is_ordinary(node) { return false }
	if node.is_generated_for_pseudo_element() || node.is_generated_text_node()
		|| (node.is_replaced_element() && !node.is_svg_box() && !node.is_svg_svg_box() && !retained_flow_raster_image_is_ordinary(node))
		|| (node.is_list_item_box() && !retained_flow_list_item_box_is_static(node))
		|| (node.is_absolutely_positioned() && !node.is_image_box()
		&& !retained_flow_absolute_is_ordinary(node)) {
		return false
	}
	if node.is_flex_item() || node.is_grid_item_ {
		if disable_retained_flow_items { return false }
		parent := node.parent() or { return false }
		parent_node := parent.dom_node() or { return false }
		parent_element := parent_node.as_element() or { return false }
		parent_computed := css.computed_properties_for_element(parent_element) or { return false }
		// Keep the existing item role only while its formatting parent still
		// supplies that role. Layout runs again in a fresh state, so new tracks,
		// flex bases and containing-block sizes resolve normally.
		// The old parent box can still hold its previous style while its
		// replacement is being built. Read the freshly cascaded DOM style.
		if node.is_flex_item() != parent_computed.display().is_flex_inside()
			|| node.is_grid_item_ != parent_computed.display().is_grid_inside() { return false }
	}
	if !node.is_text_node() && !retained_tree_display_is_supported(node.display()) { return false }
	if node.display().is_grid_inside() {
		computed := node.computed_values()
		if computed.grid_template_columns().is_subgrid() || computed.grid_template_rows().is_subgrid() {
			return false
		}
	}
	if metrics := node.as_node_with_style_and_box_model_metrics() {
		if metrics.continuation_of_node() != none { return false }
	}
	return true
}

fn report_retained_flow_item(node &Node) {
	if retained_flow_item_diagnostics && !retained_flow_item_reported
		&& (node.is_flex_item() || node.is_grid_item_) {
		retained_flow_item_reported = true
		eprintln('Vox retained flow: reused unchanged formatting item')
	}
}

fn retained_flow_anonymous_layout_is_ordinary(node &Node) bool {
	if node.is_list_item_marker_box() { return retained_flow_marker_box_is_static(node) }
	// DOM children are checked in DOM tree order, which counter resolution also
	// consumes. Anonymous flow wrappers belong to this same retained branch.
	if !retained_flow_layout_node_is_ordinary(node) { return false }
	if node.dom_node() != none { return true }
	for child in node.children() {
		if !retained_flow_anonymous_layout_is_ordinary(child) { return false }
	}
	return true
}

// Experimental: VOX_RETAINED_FLOW_ABSOLUTE=1 also retains absolutely positioned
// boxes whose parent box is a block container. The tree builder places such a
// box under its parent like an in-flow block, and layout runs again in a fresh
// state, so containing blocks and static positions resolve normally. Boxes
// inside inline parents keep the rebuild path.
const retained_flow_absolute_from_env = os.getenv('VOX_RETAINED_FLOW_ABSOLUTE') == '1'

// Tests enable the experiment without the environment variable.
__global retained_flow_absolute_for_test bool

fn retained_flow_position_is_supported(element &dom.Element, computed &css.ComputedProperties) bool {
	position := computed.position()
	if position in [.static_, .relative] { return true }
	if position != .absolute { return false }
	return retained_flow_absolute_from_env || retained_flow_absolute_for_test
		|| (element.as_node().is_html_image_element() && !disable_extended_image_trees)
}

fn retained_flow_absolute_is_ordinary(node &Node) bool {
	if !(retained_flow_absolute_from_env || retained_flow_absolute_for_test)
		|| node.is_fixed_position() { return false }
	parent := node.parent() or { return false }
	return !parent.is_inline_node() && !parent.is_anonymous()
}
