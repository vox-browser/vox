// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import dom
import libjs
import os

const owned_lookup_keys = os.getenv('VOX_LIBJS_OWNED_DOM_KEYS') == '1'
const extended_selector_keys = os.getenv('VOX_LIBJS_EXTENDED_SELECTOR_KEYS') != '0'
const short_attribute_queries = os.getenv('VOX_LIBJS_SHORT_ATTRIBUTE_QUERIES') != '0'
const trace_short_lookups = os.getenv('VOX_LIBJS_TRACE_SHORT_LOOKUPS') == '1'

// Accept only [name] or [name="value"] with a restricted ASCII alphabet.
// An invalid or more complex suffix must reach the CSS parser even when
// the type selector cannot match (e.g. a comma can add another subject).
fn simple_attribute_suffix(s string) bool {
	if s.len < 3 || s[0] != `[` || s[1] < `a` || s[1] > `z` || s[s.len - 1] != `]` { return false }
	mut i := 2
	for i < s.len - 1 {
		c := s[i]
		if c == `=` { break }
		if (c < `a` || c > `z`) && (c < `0` || c > `9`) && c != `-` && c != `_` { return false }
		i++
	}
	if i == s.len - 1 { return true }
	if i + 4 > s.len || s[i + 1] != `"` || s[s.len - 2] != `"` { return false }
	for j in i + 2 .. s.len - 2 {
		c := s[j]
		if (c < `a` || c > `z`) && (c < `A` || c > `Z`) && (c < `0` || c > `9`) && c != `-` && c != `_` { return false }
	}
	return true
}

// Only borrow bytes for synchronous comparisons. Never pass the temporary
// key into a parser, a cache insertion, or a callback.
@[direct_array_access]
fn short_tag_query(value libjs.Value, root &dom.Node, match_self bool) ?bool {
	if owned_lookup_keys || !value.is_string() { return none }
	text := value.as_string()
	if !extended_selector_keys && text.length_in_utf16_code_units() >= 64 { return none }
	mut buffer := [128]u8{}
	length := text.utf16.copy_short_ascii(mut buffer)
	if length <= 0 { return none }
	// This subset is always a single unqualified type selector. Lowercase
	// ASCII compares exactly in both HTML and XML. Leave escapes, namespace
	// prefixes and syntax errors to the CSS parser. A simple attribute
	// suffix only narrows the subject, so it can prove misses, never hits.
	mut tag_length := length
	for i in 0 .. length {
		c := buffer[i]
		if c >= `a` && c <= `z` { continue }
		if i > 0 && c == `[` && short_attribute_queries {
			if !simple_attribute_suffix(unsafe { tos(&buffer[i], length - i) }) { return none }
			tag_length = i
			break
		}
		if i == 0 || (c != `-` && (c < `0` || c > `9`)) { return none }
	}
	tag := unsafe { tos(&buffer[0], tag_length) }
	if match_self {
		element := root.as_element() or { return none }
		if tag_length != length {
			if element.local_name() == tag { return none }
			if trace_short_lookups {
				if length >= 64 { eprintln('VOX_SHORT_LOOKUP extended_attribute_matches') }
				else { eprintln('VOX_SHORT_LOOKUP attribute_matches') }
			}
			return false
		}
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
	if trace_short_lookups {
		if length >= 64 { eprintln('VOX_SHORT_LOOKUP extended_querySelector') }
		else if tag_length != length { eprintln('VOX_SHORT_LOOKUP attribute_querySelector') }
		else { eprintln('VOX_SHORT_LOOKUP querySelector') }
	}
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
