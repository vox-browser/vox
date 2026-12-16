@[has_globals]
module layout

import css
import dom
import os

const svg_item_lookups = os.getenv('VOX_SVG_ITEM_LOOKUPS') == '1'
const trace_svg_input_comparison = os.getenv('VOX_TRACE_SVG_INPUT_COMPARISON') == '1'
const disable_retained_simple_svg = os.getenv('VOX_DISABLE_RETAINED_SIMPLE_SVG') != ''
const disable_measurement_svg_use = os.getenv('VOX_DISABLE_MEASUREMENT_SVG_USE') != ''
const retained_simple_svg_diagnostics = os.getenv('VOX_RETAINED_SIMPLE_SVG_DIAGNOSTICS') != ''

__global retained_simple_svg_reported bool

struct RetainedSVGAttribute {
	name string
	local_name string
	namespace_uri ?string
	prefix ?string
	value string
}

struct RetainedSVGElement {
	element &dom.Element
	attributes []RetainedSVGAttribute
	children []u64
}

@[heap]
struct RetainedSimpleSVGInput {
	elements []RetainedSVGElement
}

struct RetainedSVGInputBudget {
mut:
	bytes int = 65536
}

// A materialized <use> lays out the clone in its shadow root (or, before a
// shadow root exists, in its light children). Changing the referenced element
// replaces that clone, so the clone's identities and attributes are its input.
fn simple_svg_layout_child_parent(element &dom.Element) &dom.Node {
	if element.local_name() == 'use' {
		if shadow_root := element.shadow_root() { return unsafe { &dom.Node(shadow_root) } }
	}
	return element.as_node()
}

fn simple_svg_use_reference_is_local(element &dom.Element, attribute &dom.Attr_) bool {
	return element.local_name() == 'use' && attribute.local_name() == 'href'
		&& attribute.value().trim_space().starts_with('#')
}

fn collect_simple_svg_dom_inputs(element &dom.Element, mut result []RetainedSVGElement, mut budget RetainedSVGInputBudget, allow_use bool) bool {
	// These shapes have no external geometry, text shaping, resource instances
	// or animation elements. SVG paths/transforms already live in UsedValues.
	// Within-pass measurement snapshots also admit same-document <use> clones
	// of these shapes; retained trees across passes keep their full builder.
	local_name := element.local_name()
	if !element.is_svg_element() || (local_name !in ['svg', 'g', 'path',
		'rect', 'circle', 'ellipse', 'line', 'polyline', 'polygon']
		&& !(allow_use && local_name in ['use', 'symbol'])) || result.len >= 128
		|| element.attribute_list_size() > 256 {
		return false
	}
	child_parent := simple_svg_layout_child_parent(element)
	if child_parent.children.len > 256 { return false }
	mut attributes := []RetainedSVGAttribute{cap: element.attribute_list_size()}
	if list := element.attribute_list() {
		for index in 0 .. list.length() {
			attribute := list.item(index) or { return false }
			bytes := attribute.name().len + attribute.value().len
			if bytes > budget.bytes { return false }
			budget.bytes -= bytes
			if (attribute.local_name() == 'href' && !(allow_use
				&& simple_svg_use_reference_is_local(element, attribute)))
				|| attribute.value().contains('url(') {
				return false
			}
			// Attribute strings are immutable and owned by the document; a
			// mutation installs a new string. Comparing against the strings
			// themselves avoids copying long path data on every layout pass.
			attributes << RetainedSVGAttribute{
				name: attribute.name()
				local_name: attribute.local_name()
				namespace_uri: attribute.namespace_uri()
				prefix: attribute.prefix__
				value: attribute.value()
			}
		}
	}
	mut children := []u64{cap: child_parent.children.len}
	for child in child_parent.children { children << u64(child.unique_id()) }
	result << RetainedSVGElement{ element: element, attributes: attributes, children: children }
	for child in child_parent.children {
		if value := child.as_element() {
			if !collect_simple_svg_dom_inputs(value, mut result, mut budget, allow_use) { return false }
		} else if !child.is_text() || (child.text_content() or { '' }).trim_space() != '' {
			return false
		}
	}
	return true
}

fn retained_simple_svg_input(node &Node) ?&RetainedSimpleSVGInput {
	return retained_simple_svg_input_with_use(node, false)
}

fn retained_simple_svg_input_with_use(node &Node, allow_use bool) ?&RetainedSimpleSVGInput {
	if disable_retained_simple_svg || !node.is_svg_svg_box()
		|| node.document().is_svg_image_document() { return none }
	owner := node.dom_node() or { return none }
	element := owner.as_element() or { return none }
	mut allocations := retain_geometry_allocations()
	defer { allocations.finish() }
	mut elements := []RetainedSVGElement{}
	mut budget := RetainedSVGInputBudget{}
	if !collect_simple_svg_dom_inputs(element, mut elements, mut budget, allow_use) { return none }
	return &RetainedSimpleSVGInput{ elements: elements }
}

fn (previous &RetainedSVGAttribute) matches_attribute(current &dom.Attr_) bool {
	return current.name() == previous.name && current.local_name() == previous.local_name
		&& current.namespace_uri() == previous.namespace_uri
		&& current.prefix__ == previous.prefix && current.value() == previous.value
}

// Both lists are read synchronously without callbacks. Check their lengths
// before indexing them together, including when an attribute list disappeared.
@[direct_array_access]
fn retained_svg_attributes_match(element &dom.Element, saved []RetainedSVGAttribute) bool {
	list := element.attribute_list() or { return saved.len == 0 }
	if list.attrs.len != saved.len { return false }
	for index in 0 .. saved.len {
		if !saved[index].matches_attribute(list.attrs[index]) { return false }
	}
	return true
}

@[direct_array_access]
fn retained_svg_children_match(parent &dom.Node, saved []u64) bool {
	if parent.children.len != saved.len { return false }
	for index in 0 .. saved.len {
		if u64(parent.children[index].unique_id()) != saved[index] { return false }
	}
	return true
}

fn retained_simple_svg_input_is_current(input &RetainedSimpleSVGInput) bool {
	if trace_svg_input_comparison && !svg_item_lookups {
		eprintln('Vox paired SVG input comparison')
	}
	for saved in input.elements {
		element := saved.element
		child_parent := simple_svg_layout_child_parent(element)
		if !svg_item_lookups {
			if !retained_svg_attributes_match(element, saved.attributes)
				|| !retained_svg_children_match(child_parent, saved.children) { return false }
			continue
		}
		if element.attribute_list_size() != saved.attributes.len
			|| child_parent.children.len != saved.children.len { return false }
		if list := element.attribute_list() {
			for index, previous in saved.attributes {
				current := list.item(index) or { return false }
				if !previous.matches_attribute(current) { return false }
			}
		}
		for index, child in child_parent.children {
			if u64(child.unique_id()) != saved.children[index] { return false }
		}
	}
	return true
}

fn retained_simple_svg_style_is_closed(node &Node) bool {
	for property_id in [css.PropertyID.fill, .stroke, .filter, .clip_path, .mask_image] {
		if value := node.computed_values().property(property_id, .yes) {
			if value.css_text.contains('url(') { return false }
		}
	}
	return true
}

fn report_retained_simple_svg(inputs []RetainedInlineInput) {
	if !retained_simple_svg_diagnostics || retained_simple_svg_reported { return }
	if inputs.any(it.simple_svg != none) {
		retained_simple_svg_reported = true
		eprintln('Vox retained simple SVG: reused unchanged SVG geometry inside independent context')
	}
}
