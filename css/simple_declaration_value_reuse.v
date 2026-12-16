@[has_globals]
module css

import os

const tokenize_inline_blocks = os.getenv('VOX_TOKENIZE_INLINE_BLOCKS') == '1'
const trace_simple_inline_blocks = os.getenv('VOX_TRACE_SIMPLE_INLINE_BLOCKS') == '1'

const disable_simple_declaration_value_reuse = os.getenv('VOX_DISABLE_SIMPLE_DECLARATION_VALUE_REUSE') != ''
const simple_declaration_value_diagnostics = os.getenv('VOX_SIMPLE_DECLARATION_VALUE_DIAGNOSTICS') != ''
__global simple_declaration_value_reported bool

// These spellings have no URL, escape, namespace, function-definition or
// document parsing dependencies. The ordinary property grammar still validates
// every cache miss. A single fallback-free var() retains its unresolved tokens;
// substitution and element-specific computation still happen in the cascade.
fn simple_declaration_spelling(text string) bool {
	if text.len == 0 || text.len > 128 { return false }
	if text.starts_with('var(') && text.ends_with(')') {
		mut start := 4
		mut end := text.len - 1
		for start < end && text[start] in [` `, `\t`, `\n`, `\r`, `\f`] { start++ }
		for end > start && text[end - 1] in [` `, `\t`, `\n`, `\r`, `\f`] { end-- }
		if end - start <= 2 || text[start] != `-` || text[start + 1] != `-` { return false }
		for byte in text[start + 2..end] {
			if !((byte >= `a` && byte <= `z`) || (byte >= `A` && byte <= `Z`)
				|| (byte >= `0` && byte <= `9`) || byte in [`-`, `_`]) { return false }
		}
		return true
	}
	for byte in text {
		if !((byte >= `a` && byte <= `z`) || (byte >= `A` && byte <= `Z`)
			|| (byte >= `0` && byte <= `9`) || byte in [`-`, `_`, `.`, `%`, `#`, `+`, ` `, `\t`, `\n`, `\r`, `\f`]) { return false }
	}
	return true
}

fn parse_simple_source_declaration(params ParsingParams, name string, text string) ?StyleValue {
	if disable_simple_declaration_value_reuse || !parsed_value_cache_available()
		|| params.document == unsafe { nil } || params.document.in_quirks_mode()
		|| params.mode != .normal || params.is_ua_style_sheet != .no
		|| params.value_context.len != 0 || params.declared_namespaces.len != 0
		|| is_a_custom_property_name_string(name) || !simple_declaration_spelling(text) { return none }
	property := PropertyNameAndID.from_name(name) or { return none }
	id := property.id() or { return none }
	if simple_declaration_value_diagnostics && !simple_declaration_value_reported {
		if _ := css_parsed_value_cache[int(id)][text] {
			simple_declaration_value_reported = true
			eprintln('Vox declaration values: reused validated literal/var grammar before tokenization')
		}
	}
	return parse_css_value_logic(id, text)
}

// Literal values and a single fallback-free var() cannot contain a colon
// or semicolon. Hand the entire block back to the tokenizer on any miss,
// so it still owns escaping, priorities and malformed declaration recovery.
fn simple_inline_block(params ParsingParams, text string) ?&CSSStyleProperties {
	if tokenize_inline_blocks || text.len == 0 || text.len > 256
		|| !parsed_value_cache_available() { return none }
	mut builder := CSSOMDeclarationBuilder{}
	mut rest := text.trim(' \t\r\n\f')
	for rest.len != 0 {
		end := rest.index_u8(`;`)
		part := if end < 0 { rest } else { rest[..end] }
		colon := part.index_u8(`:`)
		if colon <= 0 { return none }
		name := part[..colon].trim_right(' \t\r\n\f')
		for ch in name {
			if ch != `-` && (ch < `a` || ch > `z`) { return none }
		}
		id := property_id_from_canonical_name(name) or { return none }
		value := parse_simple_source_declaration(params, name, part[colon + 1..].trim(' \t\r\n\f')) or {
			return none
		}
		append_parsed_cssom_declaration(voidptr(&builder), StyleProperty{
			property_id: id
			value: dom_style_value_from_value_logic(value)
			important: .no
		})
		if end < 0 { break }
		rest = rest[end + 1..].trim_left(' \t\r\n\f')
	}
	mut result := &CSSStyleProperties{}
	publish_cssom_declarations(voidptr(&builder), voidptr(result))
	if trace_simple_inline_blocks { eprintln('Vox CSS: simple inline block') }
	return result
}
