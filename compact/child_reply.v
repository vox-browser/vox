module main

import browserjs
import dom
import os
import platform
import strings

const retain_child_reply_maps = os.getenv('VOX_RETAIN_CHILD_REPLY_MAPS') != ''
const retain_mixed_child_maps = os.getenv('VOX_RETAIN_MIXED_CHILD_MAPS') != ''
const trace_child_replies = os.getenv('VOX_TRACE_CHILD_REPLIES') != ''

// Bound the small-list attribute writer's insertion sort. Controls, images
// and foreign documents need additional fields from initial_element_state.
fn (binding &CompactElementQueryBinding) simple_child_record(element &dom.Element) bool {
	if retain_initial_attribute_scans
		|| (!element.is_html_element() && (retain_mixed_child_maps || !element.is_svg_element()))
		|| voidptr(element.document()) != voidptr(binding.document)
		|| element.local_name() in ['input', 'textarea', 'select', 'option', 'video', 'img']
		|| element.custom_element_is_value() != none || element.prefix() != none {
		return false
	}
	if list := element.attribute_list() { return list.attrs.len <= 16 }
	return true
}

fn (mut binding CompactElementQueryBinding) encode_child_reply(root &dom.Node, count int) string {
	if count == 0 { return '[]' }
	mut out := strings.new_builder(128)
	out.write_u8(`[`)
	for i in 0 .. count {
		if i > 0 { out.write_u8(`,`) }
		child := root.children[i]
		if element := child.as_element() {
			if binding.simple_child_record(element) {
				binding.write_child_record(mut out, element)
				continue
			}
		} else if !retain_mixed_child_maps && child.is_character_data() {
			binding.write_character_child(mut out, child)
			continue
		}
		browserjs.write_compact_json_any(mut out, binding.node_state(child))
	}
	out.write_u8(`]`)
	return out.str()
}

// Character data is read live through nodeValue. The navigation record
// carries only identity, type, name and parent, just like node_state.
fn (mut binding CompactElementQueryBinding) write_character_child(mut out strings.Builder, node &dom.Node) {
	key, parent_key := binding.non_element_node_keys(node)
	if trace_child_replies { eprintln('Vox direct character child') }
	out.write_string('{"bridgeKey":')
	browserjs.write_compact_json_string(mut out, key)
	out.write_string(',"id":"","nodeName":')
	browserjs.write_compact_json_string(mut out, node.node_name())
	out.write_string(',"nodeType":')
	out.write_decimal(i64(node.node_type_value()))
	out.write_string(',"parentKey":')
	browserjs.write_compact_json_string(mut out, parent_key)
	out.write_string(',"tagName":"#node"}')
}

// Match the sorted JSON keys of javascript_initial_element_state. Only
// identity bookkeeping outlives the transient childNodes reply.
fn (mut binding CompactElementQueryBinding) write_child_record(mut out strings.Builder, element &dom.Element) {
	mut retained := platform.enter_retained_allocations()
	key := binding.element_key(element)
	known := binding.materialized[key]
	if !known { binding.materialized[key] = true }
	retained.finish()
	if known {
		out.write_string('{"bridgeKey":')
		browserjs.write_compact_json_string(mut out, key)
		out.write_u8(`}`)
		return
	}
	if trace_child_replies {
		eprintln(if element.is_svg_element() { 'Vox direct SVG child' } else { 'Vox direct child record' })
	}
	parent_key := if parent := element.as_node().parent_element() {
		binding.keys[voidptr(parent)] or { '' }
	} else { '' }
	index := if key.starts_with('__element_') { key['__element_'.len..].int() } else { -1 }
	// The first qualified name wins even when different namespaces collide.
	mut id, class_name, width, height := '', '', '', ''
	mut src, style, onclick := '', '', ''
	mut disabled := false
	if list := element.attribute_list() {
		for i := list.attrs.len - 1; i >= 0; i-- {
			attr := list.attrs[i]
			match attr.name() {
				'id' { id = attr.value() }
				'class' { class_name = attr.value() }
				'width' { width = attr.value() }
				'height' { height = attr.value() }
				'src' { src = attr.value() }
				'style' { style = attr.value() }
				'onclick' { onclick = attr.value() }
				'disabled' { disabled = true }
				else {}
			}
		}
	}
	out.write_string('{"attributeRecords":')
	browserjs.write_compact_attribute_records_json(mut out, element)
	out.write_string(',"attributes":')
	browserjs.write_compact_attributes_json(mut out, element)
	out.write_string(',"bridgeKey":')
	browserjs.write_compact_json_string(mut out, key)
	out.write_string(',"className":')
	browserjs.write_compact_json_string(mut out, class_name)
	out.write_string(',"disabled":')
	out.write_string(if disabled { 'true' } else { 'false' })
	out.write_string(',"elementIndex":')
	out.write_decimal(i64(index))
	out.write_string(',"hasChildren":')
	out.write_string(if element.as_node().has_children() { 'true' } else { 'false' })
	out.write_string(',"height":')
	browserjs.write_compact_json_string(mut out, height)
	out.write_string(',"id":')
	browserjs.write_compact_json_string(mut out, id)
	out.write_string(',"namespaceURI":')
	browserjs.write_compact_json_string(mut out, element.namespace_uri() or { '' })
	out.write_string(',"nativeParent":true,"onclick":')
	browserjs.write_compact_json_string(mut out, onclick)
	out.write_string(',"parentKey":')
	browserjs.write_compact_json_string(mut out, parent_key)
	out.write_string(',"src":')
	browserjs.write_compact_json_string(mut out, src)
	out.write_string(',"styleText":')
	browserjs.write_compact_json_string(mut out, style)
	out.write_string(',"tagName":')
	browserjs.write_compact_json_string(mut out, element.local_name())
	out.write_string(',"width":')
	browserjs.write_compact_json_string(mut out, width)
	out.write_u8(`}`)
}
