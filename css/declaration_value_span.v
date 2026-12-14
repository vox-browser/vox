@[has_globals]
module css

import os

const disable_borrowed_declaration_value_scan = os.getenv('VOX_DISABLE_BORROWED_DECLARATION_VALUE_SCAN') != ''
const borrowed_declaration_value_scan_diagnostics = os.getenv('VOX_BORROWED_DECLARATION_VALUE_SCAN_DIAGNOSTICS') != ''
__global borrowed_declaration_value_scan_reported bool

// The stream already contains complete immutable component values. Nested
// blocks/functions cannot terminate a declaration. Inspect each top-level token
// once, without copying the stream and component headers for every predicate.
fn declaration_value_span_end(input &ParserTokenStream, nested ParserNested) int {
	mut end := input.index
	if end < 0 { return end }
	for end < input.values.len {
		component := unsafe { &input.values[end] }
		if component.value is &Token {
			type_ := component.value.type_
			if type_ in [.end_of_file, .semicolon]
				|| (nested == .yes && type_ == .close_curly) { break }
		}
		end++
	}
	if borrowed_declaration_value_scan_diagnostics && !borrowed_declaration_value_scan_reported {
		borrowed_declaration_value_scan_reported = true
		eprintln('Vox CSS declaration: scanned borrowed component span without repeated lookahead copies')
	}
	return end
}

const disable_plain_style_block = os.getenv('VOX_DISABLE_PLAIN_STYLE_BLOCK') != ''

// The tokenizer has already grouped functions and brackets. For ordinary
// style rules made entirely of declarations, borrow each value directly and
// avoid the nested-rule vector, parser marks and subsequent front removal.
// On ambiguity the caller replays the untouched block with the full grammar.
fn plain_style_declarations(values []ComponentValue) ?[]Declaration {
	mut declarations := []Declaration{}
	mut i := 0
	for i < values.len {
		if values[i].is(.whitespace) || values[i].is(.semicolon) {
			i++
			continue
		}
		if !values[i].is(.ident) { return none }
		name := values[i].token().ident()
		if name.len == 0 || name.starts_with('--') { return none }
		i++
		for i < values.len && values[i].is(.whitespace) { i++ }
		if i == values.len || !values[i].is(.colon) { return none }
		i++
		for i < values.len && values[i].is(.whitespace) { i++ }
		start := i
		mut end := i
		for i < values.len {
			component := &values[i]
			if component.value is &Token {
				kind := component.value.type_
				if kind == .semicolon { break }
				if kind in [.end_of_file, .close_curly] || (kind == .delim
					&& component.value.delim() == u32(`!`)) { return none }
				if kind != .whitespace { end = i + 1 }
			} else {
				if component.is_curly_block() { return none }
				end = i + 1
			}
			i++
		}
		declarations << Declaration{name: name, value: values[start..end]}
		if i < values.len { i++ }
	}
	return declarations
}
