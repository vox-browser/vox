module libjs

import math

fn string_search_call(mut vm VM, last bool, receiver Value, arguments []Value) !Value {
	function := NativeFunction.create_raw(mut vm, vm.realm(), vm.realm().function_prototype, if last {
		NativeFunctionPointer(string_prototype_last_index_of)
	} else {
		NativeFunctionPointer(string_prototype_index_of)
	}, 1, PropertyName.from_str(if last { 'lastIndexOf' } else { 'indexOf' }), none)
	return call(mut vm, Value.from_object(function.object), receiver, arguments)
}

fn test_string_search_helpers_and_native_bodies_find_code_unit_offsets_and_empty_needles() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	text := Value.from_string(vm.create_string_from_str('hello friends'))
	friends := Value.from_string(vm.create_string_from_str('friends'))
	needle := Value.from_string(vm.create_string_from_str('e'))
	empty := Value.from_string(vm.empty_string())
	assert string_search_call(mut vm, false, text, [friends])!.as_double() == 6
	assert string_search_call(mut vm, false, text, [friends, Value.from_i32(7)])!.as_double() == -1
	assert string_search_call(mut vm, false, text, [needle, Value.from_i32(2)])!.as_double() == 9
	assert string_search_call(mut vm, true, text, [needle])!.as_double() == 9
	assert string_search_call(mut vm, true, text, [needle, Value.from_i32(-7)])!.as_double() == -1
	assert string_search_call(mut vm, true, text, [empty])!.as_double() == 13
	assert string_search_call(mut vm, true, text, [empty, Value.from_i32(4)])!.as_double() == 4
	assert string_search_call(mut vm, false, text, [empty, Value.from_f64(math.inf(1))])!.as_double() == 13
	assert string_search_call(mut vm, false, text, [needle, Value.from_f64(math.nan())])!.as_double() == 1
	assert string_search_call(mut vm, true, text, [needle, Value.from_f64(math.nan())])!.as_double() == 9
	for last in [false, true] {
		assert string_search_call(mut vm, last, text, []Value{})!.as_double() == -1
		assert string_search_call(mut vm, last, text, [
			Value.from_string(vm.create_string_from_str('a very long needle')),
		])!.as_double() == -1
		pair := Value.from_string(vm.create_string_from_str('😀'))
		for index, unit in [u16(0xd83d), 0xde00] {
			search := Value.from_string(vm.create_string(Utf16String.from_slice([unit])))
			assert string_search_call(mut vm, last, pair, [search])!.as_double() == index
		}
		assert string_search_call(mut vm, last, pair, [pair])!.as_double() == 0
	}
	assert string_index_of(utf16_string('aa'), utf16_string('a'), ~uint(0)) == none
	assert string_index_of(utf16_string('aa'), utf16_string(''), 3) == none
	assert string_index_of(utf16_string('aa'), utf16_string(''), 2)? == 2
	assert string_last_index_of(utf16_string('aaa'), utf16_string('aa'), 1)? == 1
}

@[heap]
struct StringSearchLog {
mut:
	events []string
}

fn test_string_search_conversion_order_and_last_index_nan_rule_precede_impossible_match_fast_path() {
	mut vm := VM.create()
	base := create_simple_execution_context(mut vm)
	mut log := &StringSearchLog{}
	mut values := []Value{}
	for name in ['receiver', 'needle', 'position'] {
		mut object := Object.create(vm.realm(), none)
		converter := NativeFunction.create(mut vm, vm.realm(), vm.realm().function_prototype, fn [name, mut log] (mut vm VM) !Value {
			log.events << name + ':' + vm.argument(0).as_string().str()
			if name == 'position' { return throw_completion(Value.from_i32(77)) }
			return Value.from_string(vm.create_string_from_str(if name == 'needle' {
				'too long'
			} else {
				'x'
			}))
		}, 1, PropertyName.from_str('convert'), none)
		object.define_direct_property(PropertyName.from_symbol(vm.well_known_symbol_to_primitive()),
			Value.from_object(converter.object), 7)
		values << Value.from_object(object)
	}
	for last in [false, true] {
		if _ := string_search_call(mut vm, last, values[0], values[1..]) {
			assert false
		} else {
			assert thrown_value(err).as_double() == 77
		}
		assert log.events == ['receiver:string', 'needle:string', 'position:number']
		log.events.clear()
		if _ := string_search_call(mut vm, last, js_null(), values[1..]) {
			assert false
		} else {
			assert thrown_value(err).as_object().error_kind()? == .type_error
		}
		assert log.events.len == 0
	}
	assert vm.running_execution_context() == base && vm.interpreter_stack().depth() == 0
}

fn string_search_reference(text []u16, search []u16, from int, last bool) int {
	if last {
		for index := from; index >= 0; index-- {
			if index + search.len <= text.len && text[index..index + search.len] == search { return index }
		}
		return -1
	}
	for index in from .. text.len - search.len + 1 {
		if text[index..index + search.len] == search { return index }
	}
	return -1
}

// The first-unit scan must agree with a plain comparison at every start,
// including repeated prefixes, lone surrogates and needles at both ends.
fn test_string_search_first_unit_scan_matches_a_plain_comparison() {
	alphabet := [u16(`a`), `b`, 0xd83d, 0xde00, 0xdc00, `a`]
	mut seed := u32(12345)
	for _ in 0 .. 400 {
		seed = seed * 1103515245 + 12345
		text_length := int(seed >> 16) % 24
		mut text := []u16{cap: text_length}
		for _ in 0 .. text_length {
			seed = seed * 1103515245 + 12345
			text << alphabet[int(seed >> 16) % alphabet.len]
		}
		for search_length in 1 .. 5 {
			for start in 0 .. text_length + 1 {
				if search_length > text_length { continue }
				mut search := []u16{}
				if start + search_length <= text_length && start % 2 == 0 {
					search = text[start..start + search_length].clone()
				} else {
					for _ in 0 .. search_length {
						seed = seed * 1103515245 + 12345
						search << alphabet[int(seed >> 16) % alphabet.len]
					}
				}
				haystack := Utf16String.from_units(text)
				needle := Utf16String.from_units(search)
				expected := if start > text_length - search_length { -1 } else { string_search_reference(text, search, start, false) }
				actual := if found := string_index_of(haystack, needle, uint(start)) { int(found) } else { -1 }
				assert actual == expected
				if start <= text_length - search_length {
					last := if found := string_last_index_of(haystack, needle, uint(start)) { int(found) } else { -1 }
					assert last == string_search_reference(text, search, start, true)
				}
			}
		}
	}
}
