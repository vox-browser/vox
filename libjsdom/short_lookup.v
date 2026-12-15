// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import dom
import libjs
import os

const owned_lookup_keys = os.getenv('VOX_LIBJS_OWNED_DOM_KEYS') == '1'
const trace_short_lookups = os.getenv('VOX_LIBJS_TRACE_SHORT_LOOKUPS') == '1'

// Only borrow bytes for synchronous comparisons. Never pass the temporary
// key into a parser, a cache insertion, or a callback.
@[direct_array_access]
fn short_tag_query(value libjs.Value, root &dom.Node, match_self bool) ?bool {
	if owned_lookup_keys || !value.is_string() { return none }
	mut buffer := [64]u8{}
	length := value.as_string().utf16.copy_short_ascii(mut buffer)
	if length <= 0 { return none }
	// This subset is always a single unqualified type selector. Lowercase
	// ASCII compares exactly in both HTML and XML. Leave escapes, namespace
	// prefixes, compound selectors and syntax errors to the CSS parser.
	for i in 0 .. length {
		c := buffer[i]
		if c >= `a` && c <= `z` { continue }
		if i == 0 || (c != `-` && (c < `0` || c > `9`)) { return none }
	}
	tag := unsafe { tos(&buffer[0], length) }
	if match_self {
		element := root.as_element() or { return none }
		if trace_short_lookups { eprintln('VOX_SHORT_LOOKUP matches') }
		return element.local_name() == tag
	}
	// A possible hit, including a hash collision, needs the ordered walk.
	// Detached roots may contain names absent from document history.
	if root.children.len > 0 && (dom.retain_unpruned_tag_queries
		|| root.subtree_may_match_tag_query(dom.tag_query_bit(tag))) {
		if (!root.is_document() && !root.is_connected())
			|| root.document().has_seen_element_local_name(tag) { return none }
	}
	if trace_short_lookups { eprintln('VOX_SHORT_LOOKUP querySelector') }
	return false
}

fn (binding &RegistryBinding) short_registry_get(value libjs.Value) ?libjs.Value {
	if owned_lookup_keys || !value.is_string() { return none }
	mut buffer := [64]u8{}
	length := value.as_string().utf16.copy_short_ascii(mut buffer)
	if length <= 0 { return none }
	if trace_short_lookups { eprintln('VOX_SHORT_LOOKUP get') }
	key := unsafe { tos(&buffer[0], length) }
	id := binding.native.get(key) or { return libjs.js_undefined() }
	// Preserve the existing exception path for another realm's constructor.
	return binding.constructors[id] or { none }
}
