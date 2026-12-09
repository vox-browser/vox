// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const bulk_json_string_scans = os.getenv('VOX_LIBJS_BULK_JSON_STRING_SCANS') != '0'
const skip_unused_json_source_records = os.getenv('VOX_LIBJS_SKIP_UNUSED_JSON_SOURCE_RECORDS') != '0'
const direct_json_data_properties = os.getenv('VOX_LIBJS_DIRECT_JSON_DATA_PROPERTIES') != '0'
// Restores the per-value reviver maps, the eager key cache and string-built
// integers of JSON.parse.
const retain_json_parse_allocations = os.getenv('VOX_LIBJS_RETAIN_JSON_PARSE_ALLOCATIONS') != ''
// Property names decoded before the key cache is allocated: a small object
// gains nothing from a 128-entry cache.
const json_uncached_property_names = 16

// Runtime/JSONObject.cpp::parse/parse_json/InternalizeJSONProperty. The native
// simdjson dependency is replaced by a strict UTF-16 JSON grammar; JavaScript
// conversion, ordinary property creation and reviver semantics stay in the VM.
// Stringification is implemented separately; rawJSON remains untranslated.
fn create_json_object(mut vm VM, realm &Realm) &Object {
	mut object := Object.create(realm, realm.object_prototype)
	install_intrinsic_method(mut vm, realm, mut object, 'parse', 2, json_parse)
	install_intrinsic_method(mut vm, realm, mut object, 'stringify', 3, json_stringify)
	object.define_direct_property(PropertyName.from_symbol(vm.well_known_symbol_to_string_tag()),
		Value.from_string(vm.create_string_from_str('JSON')), attribute_configurable)
	return object
}

@[heap]
struct JSONParseRecord {
	value    Value
	start    int
	end_     int
	children map[string]&JSONParseRecord
}

@[heap]
struct JSONChildRecords {
mut:
	items map[string]&JSONParseRecord
}

struct JSONParsedValue {
	value  Value
	source ?&JSONParseRecord
}

struct JSONPropertyKeyCacheEntry {
	start int
	end_  int
	key   ?PropertyName
}

struct JSONPropertyKeyCache {
mut:
	entries [128]JSONPropertyKeyCacheEntry
}

struct JSONTextParser {
	text          []u16
	record_source bool
	stack         StackInfo
mut:
	position      int
	property_names int
	plain_string_units u64
	values_without_source_records u64
	direct_data_properties u64
	property_keys &JSONPropertyKeyCache = unsafe { nil }
}

struct JSONStringToken {
	start       int
	end_        int
	has_escapes bool
}

fn (mut parser JSONTextParser) take(mut vm VM) !u16 {
	vm.consume_execution_budget()!
	if parser.position >= parser.text.len {
		return vm.throw_error_type(.syntax_error, .json_malformed)
	}
	character := parser.text[parser.position]
	parser.position++
	return character
}

fn (mut parser JSONTextParser) whitespace(mut vm VM) ! {
	for parser.position < parser.text.len && parser.text[parser.position] in [u16(9), 10, 13, 32] {
		parser.take(mut vm)!
	}
}

fn (parser &JSONTextParser) at(character u16) bool {
	return parser.position < parser.text.len && parser.text[parser.position] == character
}

fn json_hex_digit(character u16) int {
	if character >= `0` && character <= `9` { return int(character - `0`) }
	if character >= `a` && character <= `f` { return int(character - `a`) + 10 }
	if character >= `A` && character <= `F` { return int(character - `A`) + 10 }
	return -1
}

// Scan only the ordinary characters the caller could consume one at a time.
// The next take() still handles quotes, escapes, controls, EOF and exhaustion.
fn (mut parser JSONTextParser) skip_plain_string_units(mut vm VM) {
	start := parser.position
	mut end := parser.text.len
	limited := vm.instruction_budget_active
	if limited && vm.instruction_budget < u64(end - start) {
		end = start + int(vm.instruction_budget)
	}
	units := unsafe { &u16(parser.text.data) }
	mut position := start
	for position < end {
		unit := unsafe { units[position] }
		if unit < 0x20 || unit == `"` || unit == `\\` { break }
		position++
	}
	count := u64(position - start)
	if limited { vm.instruction_budget -= count }
	parser.position = position
	parser.plain_string_units += count
}

// Validate each source code unit once, retaining its range rather than growing
// a temporary UTF-16 array for the common unescaped string case.
fn (mut parser JSONTextParser) string_token(mut vm VM) !JSONStringToken {
	if parser.take(mut vm)! != `"` { return vm.throw_error_type(.syntax_error, .json_malformed) }
	start := parser.position
	mut has_escapes := false
	if bulk_json_string_scans { parser.skip_plain_string_units(mut vm) }
	for {
		character := parser.take(mut vm)!
		if character == `"` {
			return JSONStringToken{ start: start, end_: parser.position - 1, has_escapes: has_escapes }
		}
		if character < 0x20 { return vm.throw_error_type(.syntax_error, .json_malformed) }
		if character != `\\` { continue }
		has_escapes = true
		escaped := parser.take(mut vm)!
		match escaped {
			`"`, `\\`, `/`, `b`, `f`, `n`, `r`, `t` {}
			`u` {
				for _ in 0 .. 4 {
					digit := json_hex_digit(parser.take(mut vm)!)
					if digit < 0 { return vm.throw_error_type(.syntax_error, .json_malformed) }
				}
			}
			else { return vm.throw_error_type(.syntax_error, .json_malformed) }
		}
		if bulk_json_string_scans { parser.skip_plain_string_units(mut vm) }
	}
	return error('Unreachable JSON string parser')
}

fn (parser &JSONTextParser) decode_string(token JSONStringToken) Utf16String {
	if !token.has_escapes {
		// Ladybird ed7562519e69: construct unescaped strings directly from
		// their source storage. Vox already parses UTF-16, preserving lone
		// surrogates without a UTF-8 conversion or an intermediate builder.
		return utf16_string_from_code_units(parser.text[token.start..token.end_])
	}
	mut units := []u16{cap: token.end_ - token.start}
	mut position := token.start
	for position < token.end_ {
		character := parser.text[position]
		position++
		if character != `\\` {
			units << character
			continue
		}
		escaped := parser.text[position]
		position++
		match escaped {
			`"`, `\\`, `/` { units << escaped }
			`b` { units << u16(8) }
			`f` { units << u16(12) }
			`n` { units << u16(10) }
			`r` { units << u16(13) }
			`t` { units << u16(9) }
			`u` {
				mut unit := u16(0)
				for _ in 0 .. 4 {
					unit = (unit << 4) | u16(json_hex_digit(parser.text[position]))
					position++
				}
				units << unit
			}
			else { panic('Invalid validated JSON escape') }
		}
	}
	return utf16_string_from_code_units(units)
}

fn (mut parser JSONTextParser) string_value(mut vm VM) !Utf16String {
	token := parser.string_token(mut vm)!
	return parser.decode_string(token)
}

fn (mut parser JSONTextParser) property_name(mut vm VM) !PropertyName {
	token := parser.string_token(mut vm)!
	raw := unsafe { parser.text[token.start..token.end_] }
	// Ladybird 9ac3fde4d8ba: reuse decoded keys within one parse. The
	// bounded direct-mapped cache retains source ranges, so even escaped
	// keys avoid another decode on a hit without allocating lookup strings.
	mut hash := u64(raw.len) * 31
	if raw.len > 0 { hash += u64(raw[0]) * 17 + u64(raw.last()) }
	// Scalar and array-only JSON parses never need a property cache, and
	// a small object decodes its few names directly.
	if parser.property_keys == unsafe { nil } {
		if !retain_json_parse_allocations && parser.property_names < json_uncached_property_names {
			parser.property_names++
			return PropertyName.from_utf16(parser.decode_string(token))
		}
		parser.property_keys = &JSONPropertyKeyCache{}
	}
	slot := int(hash % 128)
	entry := parser.property_keys.entries[slot]
	if key := entry.key {
		// Hash collisions must compare the complete raw UTF-16 spelling.
		if raw == parser.text[entry.start..entry.end_] { return key }
	}
	key := PropertyName.from_utf16(parser.decode_string(token))
	parser.property_keys.entries[slot] = JSONPropertyKeyCacheEntry{
		start: token.start
		end_: token.end_
		key: key
	}
	return key
}

fn (mut parser JSONTextParser) digits(mut vm VM) ! {
	start := parser.position
	for parser.position < parser.text.len && parser.text[parser.position] >= `0` && parser.text[parser.position] <= `9` {
		parser.take(mut vm)!
	}
	if parser.position == start { return vm.throw_error_type(.syntax_error, .json_malformed) }
}

fn (mut parser JSONTextParser) number_value(mut vm VM) !Value {
	start := parser.position
	if parser.at(`-`) { parser.take(mut vm)! }
	if parser.at(`0`) { parser.take(mut vm)! } else { parser.digits(mut vm)! }
	if parser.at(`.`) {
		parser.take(mut vm)!
		parser.digits(mut vm)!
	}
	if parser.at(`e`) || parser.at(`E`) {
		parser.take(mut vm)!
		if parser.at(`+`) || parser.at(`-`) { parser.take(mut vm)! }
		parser.digits(mut vm)!
	}
	// A plain integer of at most 15 digits is exact as an f64.
	if !retain_json_parse_allocations {
		negative := parser.text[start] == `-`
		first := if negative { start + 1 } else { start }
		count := parser.position - first
		if count > 0 && count <= 15 {
			mut integer := i64(0)
			mut plain := true
			for index in first .. parser.position {
				unit := parser.text[index]
				if unit < `0` || unit > `9` {
					plain = false
					break
				}
				integer = integer * 10 + i64(unit - `0`)
			}
			if plain {
				// -0 stays a negative zero.
				return Value.from_f64(if negative { -f64(integer) } else { f64(integer) })
			}
		}
	}
	return Value.from_f64(string_to_number(utf16_string_from_code_units(parser.text[start..parser.position])))
}

fn (mut parser JSONTextParser) value(mut vm VM, depth int) !JSONParsedValue {
	vm.consume_execution_budget()!
	if depth > 512 || parser.stack.size_free() < 512 * 1024 {
		return vm.throw_error(.range_error, 'JSON nesting limit exceeded')
	}
	parser.whitespace(mut vm)!
	start := parser.position
	mut result := js_undefined()
	// Only a reviver reads source records and their child maps.
	keep_children := parser.record_source || retain_json_parse_allocations
		|| !skip_unused_json_source_records
	mut children := if keep_children { &JSONChildRecords{} } else { unsafe { &JSONChildRecords(nil) } }
	if parser.at(`"`) {
		result = Value.from_string(vm.create_string(parser.string_value(mut vm)!))
	} else if parser.at(`{`) || parser.at(`[`) {
		array := parser.at(`[`)
		parser.take(mut vm)!
		mut object := if array {
			ArrayObject.create(mut vm, vm.realm(), 0, vm.realm().array_prototype_record())!.object
		} else {
			Object.create(vm.realm(), vm.realm().object_prototype)
		}
		close := if array { u16(`]`) } else { u16(`}`) }
		parser.whitespace(mut vm)!
		mut index := u32(0)
		if !parser.at(close) {
			for {
				key := if array {
					PropertyName.from_number(index)
				} else {
					name := parser.property_name(mut vm)!
					parser.whitespace(mut vm)!
					if parser.take(mut vm)! != `:` {
						return vm.throw_error_type(.syntax_error, .json_malformed)
					}
					name
				}
				child := parser.value(mut vm, depth + 1)!
				if direct_json_data_properties {
					// The parser still owns this new object. It only adds
					// ordinary data keys or sequential array elements.
					object.define_direct_property(key, child.value,
						attribute_writable | attribute_enumerable | attribute_configurable)
					parser.direct_data_properties++
				} else {
					object.create_data_property_or_throw(mut vm, key, child.value)!
				}
				if parser.record_source {
					children.items[key.str()] = child.source or { panic('Missing JSON reviver source record') }
				}
				index++
				parser.whitespace(mut vm)!
				if parser.at(close) { break }
				if parser.take(mut vm)! != `,` {
					return vm.throw_error_type(.syntax_error, .json_malformed)
				}
				parser.whitespace(mut vm)!
			}
		}
		parser.take(mut vm)!
		result = Value.from_object(object)
	} else if parser.at(`t`) || parser.at(`f`) || parser.at(`n`) {
		word := if parser.at(`t`) {
			'true'
		} else if parser.at(`f`) {
			'false'
		} else {
			'null'
		}
		for character in word {
			if parser.take(mut vm)! != u16(character) {
				return vm.throw_error_type(.syntax_error, .json_malformed)
			}
		}
		result = if word == 'null' { js_null() } else { Value.from_bool(word == 'true') }
	} else {
		result = parser.number_value(mut vm)!
	}
	if skip_unused_json_source_records && !parser.record_source {
		parser.values_without_source_records++
		return JSONParsedValue{value: result}
	}
	return JSONParsedValue{
		value: result
		source: &JSONParseRecord{value: result, start: start, end_: parser.position, children: children.items}
	}
}

fn json_parse(mut vm VM) !Value {
	text := vm.argument(0).to_primitive_string(mut vm)!.utf16
	reviver := vm.argument(1)
	stack := StackInfo.new()
	mut parser := JSONTextParser{ text: text.as_slice(), record_source: reviver.is_function(), stack: stack }
	defer {
		if mut tier := vm.native_tier {
			if tier.diagnostics {
				tier.activity.json_plain_string_units += parser.plain_string_units
				tier.activity.json_values_without_source_records += parser.values_without_source_records
				tier.activity.json_direct_data_properties += parser.direct_data_properties
			}
		}
	}
	record := parser.value(mut vm, 0)!
	parser.whitespace(mut vm)!
	if parser.position != parser.text.len {
		return vm.throw_error_type(.syntax_error, .json_malformed)
	}
	if !reviver.is_function() { return record.value }
	mut root := Object.create(vm.realm(), vm.realm().object_prototype)
	key := PropertyName.from_str('')
	root.create_data_property_or_throw(mut vm, key, record.value)!
	return internalize_json_property(mut vm, root, key, reviver, record.source, text, stack, 0)
}

fn internalize_json_property(mut vm VM, holder &Object, key PropertyName, reviver Value, record ?&JSONParseRecord, text Utf16String, stack StackInfo, depth int) !Value {
	vm.consume_execution_budget()!
	if depth > 512 || stack.size_free() < 512 * 1024 {
		return vm.throw_error(.range_error, 'JSON reviver nesting limit exceeded')
	}
	value := holder.get(mut vm, key)!
	mut context := Object.create(vm.realm(), vm.realm().object_prototype)
	mut children := map[string]&JSONParseRecord{}
	if original := record {
		if same_value(original.value, value) {
			children = original.children
			if !value.is_object() {
				context.create_data_property_or_throw(mut vm, PropertyName.from_str('source'),
					Value.from_string(vm.adopt_string(utf16_string_from_code_units(text.as_slice()[original.start..original.end_]))))!
			}
		}
	}
	if value.is_object() {
		mut object := value.as_object()
		mut keys := []PropertyName{}
		if value.is_array(mut vm)! {
			length := length_of_array_like(mut vm, object)!
			for index in u64(0) .. length {
				vm.consume_execution_budget()!
				keys << PropertyName.from_str(index.str())
			}
		} else {
			for name in object.own_property_keys_checked(mut vm)! {
				vm.consume_execution_budget()!
				if name.is_symbol() { continue }
				descriptor := object.get_own_property_checked(mut vm, name)!.descriptor or { continue }
				if descriptor.enumerable or { false } { keys << name }
			}
		}
		for name in keys {
			child := if original := children[name.str()] {
				?&JSONParseRecord(original)
			} else {
				none
			}
			replacement := internalize_json_property(mut vm, object, name, reviver, child, text, stack, depth + 1)!
			if replacement.is_undefined() {
				object.delete_checked(mut vm, name)!
			} else {
				object.create_data_property(mut vm, name, replacement)!
			}
		}
	}
	return call(mut vm, reviver, Value.from_object(holder), [key.to_value(mut vm), value,
		Value.from_object(context)])
}
