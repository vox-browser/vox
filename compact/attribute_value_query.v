module main

import browserjs
import dom
import os
import platform

// Same-binary control: getAttribute and hasAttribute use the JSON element
// query transport, as before.
const retain_attribute_json_reads = os.getenv('VOX_RETAIN_ATTRIBUTE_JSON_READS') != ''

fn install_compact_attribute_value_query(binding &CompactElementQueryBinding, mut runtime browserjs.Runtime) ! {
	if retain_attribute_json_reads { return }
	runtime.install_attribute_value_query(fn [binding] (key string, name string) !browserjs.AttributeValueReply {
		mut owner := unsafe { &CompactElementQueryBinding(binding) }
		return owner.attribute_value(key, name)
	})!
}

// An attribute read of a registered element of this document. Others take
// the JSON transport, which also resolves created and foreign receivers.
fn (mut binding CompactElementQueryBinding) attribute_value(key string, name string) !browserjs.AttributeValueReply {
	node := binding.nodes[key] or {
		element := binding.elements[key] or { return browserjs.AttributeValueReply{} }
		element.as_node()
	}
	element := node.as_element() or { return browserjs.AttributeValueReply{} }
	if voidptr(element.document()) != voidptr(binding.document) { return browserjs.AttributeValueReply{} }
	mut scope := platform.RetainedArenaScope{}
	storage := binding.document.native_storage()
	if storage != unsafe { nil } { scope = storage.enter_nested() }
	defer { scope.finish() }
	mut messages := []string{}
	settle_compact_dom_reactions(binding.document, binding.runtime, mut messages)!
	if messages.len != 0 { return error(messages.join('\n')) }
	value := element.get_attribute(name) or { return browserjs.AttributeValueReply{handled: true} }
	return browserjs.AttributeValueReply{handled: true, present: true, value: value}
}

// Same-binary control: Attr and NamedNodeMap reads use the JSON element
// query transport, as before.
const retain_attribute_node_json_reads = os.getenv('VOX_RETAIN_ATTRIBUTE_NODE_JSON_READS') != ''

// __ladybirdAttrField(attrKey, field) and __ladybirdAttrAt(elementKey, index):
// Polymer's template stamping walks element.attributes and reads each Attr's
// name and value. Each read took a JSON query that replied with the Attr's
// whole state, including its owner element (about 5 us; 5,000 reads per
// YouTube load). These answer a string field or an Attr key directly.
fn install_compact_attribute_node_queries(binding &CompactElementQueryBinding, mut runtime browserjs.Runtime) ! {
	if retain_attribute_node_json_reads { return }
	runtime.install_string_pair_query('__ladybirdAttrField', fn [binding] (key string, field string) !browserjs.AttributeValueReply {
		mut owner := unsafe { &CompactElementQueryBinding(binding) }
		return owner.attribute_node_field(key, field)
	})!
	runtime.install_string_pair_query('__ladybirdAttrAt', fn [binding] (key string, index string) !browserjs.AttributeValueReply {
		mut owner := unsafe { &CompactElementQueryBinding(binding) }
		return owner.attribute_node_at(key, index)
	})!
}

fn (mut binding CompactElementQueryBinding) attribute_node_field(key string, field string) !browserjs.AttributeValueReply {
	handle := binding.attribute_handles[key] or { return browserjs.AttributeValueReply{} }
	mut scope := platform.RetainedArenaScope{}
	storage := binding.document.native_storage()
	if storage != unsafe { nil } { scope = storage.enter_nested() }
	defer { scope.finish() }
	mut messages := []string{}
	settle_compact_dom_reactions(binding.document, binding.runtime, mut messages)!
	if messages.len != 0 { return error(messages.join('\n')) }
	attribute := handle.attribute
	value := match field {
		'name' { ?string(attribute.name()) }
		'localName' { ?string(attribute.local_name()) }
		'value' { ?string(attribute.value()) }
		'prefix' { attribute.prefix() }
		'namespaceURI' { attribute.namespace_uri() }
		else { return browserjs.AttributeValueReply{} }
	}
	text := value or { return browserjs.AttributeValueReply{handled: true} }
	return browserjs.AttributeValueReply{handled: true, present: true, value: text}
}

fn (mut binding CompactElementQueryBinding) attribute_node_at(key string, index string) !browserjs.AttributeValueReply {
	node := binding.nodes[key] or {
		element := binding.elements[key] or { return browserjs.AttributeValueReply{} }
		element.as_node()
	}
	element := node.as_element() or { return browserjs.AttributeValueReply{} }
	if voidptr(element.document()) != voidptr(binding.document) { return browserjs.AttributeValueReply{} }
	if index.len == 0 || index.len > 10 || !index.bytes().all(it >= `0` && it <= `9`) {
		return browserjs.AttributeValueReply{}
	}
	position := index.u64()
	mut scope := platform.RetainedArenaScope{}
	storage := binding.document.native_storage()
	if storage != unsafe { nil } { scope = storage.enter_nested() }
	defer { scope.finish() }
	mut messages := []string{}
	settle_compact_dom_reactions(binding.document, binding.runtime, mut messages)!
	if messages.len != 0 { return error(messages.join('\n')) }
	list := element.attribute_list() or { return browserjs.AttributeValueReply{handled: true} }
	if position >= u64(max_int) { return browserjs.AttributeValueReply{handled: true} }
	attribute := list.item(int(position)) or { return browserjs.AttributeValueReply{handled: true} }
	return browserjs.AttributeValueReply{handled: true, present: true, value: binding.native_attribute_key(attribute, element.document())}
}

// Same-binary control: tree navigation always asks the native DOM.
const retain_navigation_queries = os.getenv('VOX_RETAIN_NAVIGATION_QUERIES') != ''

// __ladybirdTreeVersion(): the document's tree version. The facade's
// firstChild/lastChild/nextSibling/previousSibling reuse an element's last
// answer while it is unchanged and no facade edits are pending; React's
// hydration walks thousands of server nodes this way.
fn install_compact_tree_version_query(binding &CompactElementQueryBinding, mut runtime browserjs.Runtime) ! {
	if retain_navigation_queries { return }
	runtime.install_number_query('__ladybirdTreeVersion', fn [binding] () f64 {
		return f64(binding.document.dom_tree_version())
	})!
	// __ladybirdTreeVersionCell: the same version as two little-endian words
	// the document keeps current, read without a host call. The facade takes
	// it at startup and removes the global.
	if !retain_tree_version_host_calls {
		mut document := unsafe { &dom.Document(binding.document) }
		runtime.install_native_word_view('__ladybirdTreeVersionCell', voidptr(document.dom_tree_version_cell()), 2)!
	}
}

// Same-binary control: navigation caches ask the native document for its tree
// version on every read.
const retain_tree_version_host_calls = os.getenv('VOX_RETAIN_TREE_VERSION_HOST_CALLS') != ''

