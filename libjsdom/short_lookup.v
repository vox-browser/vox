// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import dom
import libjs
import os

const owned_lookup_keys = os.getenv('VOX_LIBJS_OWNED_DOM_KEYS') == '1'
const trace_short_lookups = os.getenv('VOX_LIBJS_TRACE_SHORT_LOOKUPS') == '1'

const reuse_short_tag = os.getenv('VOX_LIBJS_REUSE_SHORT_TAG') != '0'

// One immutable string cell keeps its identity live across a sequence of
// matches, querySelector and registry.get calls. Only the spelling is
// reusable. A callback between calls can change the tree or registry.
struct ShortTagKey {
mut:
	cell &libjs.PrimitiveString = unsafe { nil }
	bytes [64]u8
	length int
}

@[inline]
fn (key &ShortTagKey) spelling() string {
	return unsafe { tos(&key.bytes[0], key.length) }
}

// Only borrow bytes for synchronous comparisons. Never pass the temporary
// key into a parser, a cache insertion, or a callback.
@[direct_array_access]
fn (mut host Host) short_tag_query(value libjs.Value, root &dom.Node, match_self bool) ?bool {
	if owned_lookup_keys || !value.is_string() { return none }
	cell := value.as_string()
	if reuse_short_tag && voidptr(host.last_tag.cell) == voidptr(cell) {
		if trace_short_lookups { eprintln('VOX_TAG_REUSE selector') }
		return check_short_tag(host.last_tag.spelling(), root, match_self)
	}
	mut buffer := [64]u8{}
	length := cell.utf16.copy_short_ascii(mut buffer)
	if length <= 0 { return none }
	// This subset is always a single unqualified type selector. Lowercase
	// ASCII compares exactly in both HTML and XML. Leave escapes, namespace
	// prefixes, compound selectors and syntax errors to the CSS parser.
	for i in 0 .. length {
		c := buffer[i]
		if c >= `a` && c <= `z` { continue }
		if i == 0 || (c != `-` && (c < `0` || c > `9`)) { return none }
	}
	if reuse_short_tag && match_self {
		host.last_tag.bytes = buffer
		host.last_tag.length = length
		host.last_tag.cell = cell
	}
	return check_short_tag(unsafe { tos(&buffer[0], length) }, root, match_self)
}

@[inline]
fn check_short_tag(tag string, root &dom.Node, match_self bool) ?bool {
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

fn (binding &RegistryBinding) short_registry_get(value libjs.Value, last &ShortTagKey) ?libjs.Value {
	if owned_lookup_keys || !value.is_string() { return none }
	cell := value.as_string()
	mut buffer := [64]u8{}
	key := if reuse_short_tag && voidptr(last.cell) == voidptr(cell) {
		if trace_short_lookups { eprintln('VOX_TAG_REUSE registry') }
		last.spelling()
	} else {
		length := cell.utf16.copy_short_ascii(mut buffer)
		if length <= 0 { return none }
		unsafe { tos(&buffer[0], length) }
	}
	if trace_short_lookups { eprintln('VOX_SHORT_LOOKUP get') }
	id := binding.native.get(key) or { return libjs.js_undefined() }
	// Preserve the existing exception path for another realm's constructor.
	return binding.constructors[id] or { none }
}
