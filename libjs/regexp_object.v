module libjs

import os
import processmetrics
import platform

// RegExpObject.cpp / RegExpPrototype.cpp: ordinary builtin execution over the
// translated UTF-16 RegexEngine. No native regex or JavaScript engine is used.
@[heap]
pub struct RegExpObject {
	object &Object
	pattern Utf16String
	flags_text Utf16String
	flags RegExpFlags
mut:
	// Nil until the object of a cached literal first matches; see compiled().
	engine  &RegexEngine = unsafe { nil }
	literal &LazyRegexEngine = unsafe { nil }
}

@[inline]
fn (regex &RegExpObject) compiled() &RegexEngine {
	if regex.engine != unsafe { nil } { return regex.engine }
	mut owner := unsafe { &RegExpObject(regex) }
	owner.engine = regex.literal.compiled()
	return owner.engine
}

const regexp_last_index_key = PropertyName.from_str('lastIndex')
const regexp_exec_key = PropertyName.from_str('exec')
const retain_individual_flag_reads = os.getenv('VOX_LIBJS_INDIVIDUAL_FLAG_READS') == '1'
const regexp_flags_key = PropertyName.from_str('flags')
const regexp_index_key = PropertyName.from_str('index')
const regexp_input_key = PropertyName.from_str('input')
const regexp_groups_key = PropertyName.from_str('groups')

pub fn (object &Object) regexp_object() ?&RegExpObject {
	if object.exotic_slots.regexp_data == unsafe { nil } { return none }
	return object.exotic_slots.regexp_data
}

fn regexp_pattern_points(pattern Utf16String) []rune {
	mut points := []rune{}
	for index := 0; index < pattern.len(); {
		point := string_code_point_at(pattern, index)
		points << rune(point.code_point)
		index += point.code_unit_count
	}
	return points
}

// The code points the regex parser reads. Like upstream's ParsePattern
// preprocessing (parse_regex_pattern), a pattern with non-ASCII code units
// spells each one as a \u escape first: a lone surrogate, which a
// non-Unicode pattern may contain (KaTeX's lexer builds [\uD800-\uDBFF]
// from a string), is not a scalar value the parser accepts literally.
fn regexp_engine_points(pattern Utf16String, flags RegExpFlags) ![]rune {
	for unit in pattern.as_slice() {
		if unit > 0x7f {
			normalized := parse_regex_pattern(pattern, flags.has(.unicode), flags.has(.unicode_sets))!
			return regexp_pattern_points(normalized)
		}
	}
	return regexp_pattern_points(pattern)
}

fn compile_regexp_engine(pattern Utf16String, text Utf16String) !&RegexEngine {
	flags := validate_regexp_flags(text)!
	return RegexEngine.compile(regexp_engine_points(pattern, flags)!, regexp_ast_flags(flags))
}

fn check_regex_literal_syntax(pattern Utf16String, text Utf16String) ! {
	flags := validate_regexp_flags(text)!
	parse_regex_ast_chars(regexp_engine_points(pattern, flags)!, regexp_ast_flags(flags))!
}

fn regexp_ast_flags(flags RegExpFlags) RegexAstFlags {
	return RegexAstFlags{
		global: flags.has(.global)
		ignore_case: flags.has(.ignore_case)
		multiline: flags.has(.multiline)
		dot_all: flags.has(.dot_all)
		unicode: flags.has(.unicode)
		unicode_sets: flags.has(.unicode_sets)
		sticky: flags.has(.sticky)
		has_indices: flags.has(.has_indices)
	}
}

fn create_regexp_object(mut vm VM, pattern Utf16String, text Utf16String) !&Object {
	engine := vm.cached_regexp_engine(pattern, text) or { return vm.throw_error(.syntax_error, err.msg()) }
	return create_regexp_object_with_engine(mut vm, pattern, text, engine)
}

// Runtime `new RegExp(source, flags)` calls repeat the same few patterns.
// Compiled engines are immutable apart from their match scratch, and regular
// expression literals already share one engine between all their objects,
// so reuse an engine compiled for the same source and flags. The table is
// direct-mapped and bounded: a collision replaces the older entry.
const regexp_engine_cache_slots = 256
const regexp_engine_cache_max_units = 4096
const keep_regexp_engine_compiles = os.getenv('VOX_LIBJS_COMPILE_EVERY_REGEXP') == '1'

struct RegexEngineCacheEntry {
	hash    u64
	pattern Utf16String
	flags   Utf16String
	engine  &RegexEngine = unsafe { nil }
}

fn regexp_engine_cache_hash(pattern Utf16String, flags Utf16String) u64 {
	mut hash := u64(14695981039346656037)
	for unit in pattern.as_slice() {
		hash = (hash ^ u64(unit)) * 1099511628211
	}
	hash = (hash ^ 0x10000) * 1099511628211
	for unit in flags.as_slice() {
		hash = (hash ^ u64(unit)) * 1099511628211
	}
	return hash
}

fn (mut vm VM) cached_regexp_engine(pattern Utf16String, flags Utf16String) !&RegexEngine {
	if keep_regexp_engine_compiles || pattern.len() > regexp_engine_cache_max_units {
		return compile_regexp_engine(pattern, flags)
	}
	hash := regexp_engine_cache_hash(pattern, flags)
	slot := int(hash % u64(regexp_engine_cache_slots))
	if vm.regexp_engine_cache.len != 0 {
		entry := vm.regexp_engine_cache[slot]
		if entry.engine != unsafe { nil } && entry.hash == hash && entry.pattern == pattern
			&& entry.flags == flags {
			return entry.engine
		}
	}
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	engine := compile_regexp_engine(pattern, flags)!
	if vm.regexp_engine_cache.len == 0 {
		vm.regexp_engine_cache = []RegexEngineCacheEntry{len: regexp_engine_cache_slots}
	}
	vm.regexp_engine_cache[slot] = RegexEngineCacheEntry{
		hash:    hash
		pattern: pattern.clone()
		flags:   flags.clone()
		engine:  engine
	}
	return engine
}

fn create_regexp_object_with_engine(mut vm VM, pattern Utf16String, text Utf16String, engine &RegexEngine) &Object {
	return create_regexp_object_record(mut vm, pattern, text, engine, unsafe { nil })
}

fn create_regexp_object_from_literal(mut vm VM, pattern Utf16String, text Utf16String, literal &LazyRegexEngine) &Object {
	return create_regexp_object_record(mut vm, pattern, text, literal.engine, literal)
}

fn create_regexp_object_record(mut vm VM, pattern Utf16String, text Utf16String, engine &RegexEngine, literal &LazyRegexEngine) &Object {
	mut object := Object.create(vm.realm(), vm.realm().regexp_prototype)
	object.class_name = 'RegExp'
	object.mut_exotic_slots().regexp_data = &RegExpObject{object: object, pattern: pattern, flags_text: text, flags: regexp_to_flag_bits(text), engine: engine, literal: literal}
	object.reserve_properties(1)
	object.define_direct_property(regexp_last_index_key, Value.from_i32(0), attribute_writable)
	return object
}

fn initialize_regexp_intrinsics(mut vm VM, mut realm Realm) {
	mut prototype := Object.create(&realm, realm.object_prototype)
	realm.regexp_prototype = prototype
	mut flag_layout := &RegExpFlagLayout{}
	replacement := NativeFunction.create(mut vm, &realm, realm.function_prototype, fn [flag_layout] (mut vm VM) !Value {
		return regexp_symbol_replace(mut vm, flag_layout)
	}, 2, PropertyName.from_symbol(vm.well_known_symbol_replace()), none)
	prototype.define_direct_property(PropertyName.from_symbol(vm.well_known_symbol_replace()), Value.from_object(replacement.object), attribute_writable | attribute_configurable)
	mut exec_function := NativeFunction.create(mut vm, &realm, realm.function_prototype, regexp_prototype_exec, 1, PropertyName.from_str('exec'), none)
	exec_function.intrinsic_regexp_exec = true
	prototype.define_direct_property(PropertyName.from_str('exec'), Value.from_object(exec_function.object), attribute_writable | attribute_configurable)
	install_intrinsic_method(mut vm, &realm, mut prototype, 'test', 1, fn (mut vm VM) !Value {
		object := vm.this_value()
		if !object.is_object() { return vm.throw_error(.type_error, 'RegExp test requires an object') }
		text := vm.argument(0).to_primitive_string(mut vm)!
		return Value.from_bool(!regexp_exec_for_test(mut vm, object.as_object(), text)!.is_null())
	})
	flag_keys := ['hasIndices','global','ignoreCase','multiline','dotAll','unicode','unicodeSets','sticky'].map(PropertyName.from_str(it))
	for name in ['source', 'flags', 'global', 'ignoreCase', 'multiline', 'dotAll', 'unicode', 'unicodeSets', 'sticky', 'hasIndices'] {
		mut getter := NativeFunction.create(mut vm, &realm, realm.function_prototype, fn [name, flag_keys, flag_layout] (mut vm VM) !Value {
			if name == 'flags' {
				if !vm.this_value().is_object() { return vm.throw_error(.type_error, 'RegExp flags requires an object') }
				object := vm.this_value().as_object()
				if use_intrinsic_regexp_flags() {
					if !retain_individual_flag_reads {
						if bits := flag_layout.read(mut vm, object) {
							return Value.from_string(vm.create_string_from_str(regexp_flag_spellings[int(bits)]))
						}
					}
					mut bits := u8(0)
					for index, key in flag_keys {
						if object.get(mut vm, key)!.to_boolean() { bits |= u8(1 << index) }
					}
					return Value.from_string(vm.create_string_from_str(regexp_flag_spellings[int(bits)]))
				}
				mut flags := ''
				for index, key in ['hasIndices','global','ignoreCase','multiline','dotAll','unicode','unicodeSets','sticky'] {
					if object.get(mut vm, PropertyName.from_str(key))!.to_boolean() { flags += ['d','g','i','m','s','u','v','y'][index] }
				}
				return Value.from_string(vm.create_string_from_str(flags))
			}
			if vm.this_value().is_object() && voidptr(vm.this_value().as_object()) == voidptr(vm.realm().regexp_prototype or { panic('Missing RegExp prototype') }) {
				return if name == 'source' { Value.from_string(vm.create_string_from_str('(?:)')) } else { js_undefined() }
			}
			regex := regexp_receiver(mut vm)!
			if name == 'source' { return Value.from_string(vm.create_string(escape_regexp_pattern(regex.pattern))) }
			flag := match name {
				'global' { RegExpFlags.global }
				'ignoreCase' { RegExpFlags.ignore_case }
				'multiline' { RegExpFlags.multiline }
				'dotAll' { RegExpFlags.dot_all }
				'unicode' { RegExpFlags.unicode }
				'unicodeSets' { RegExpFlags.unicode_sets }
				'sticky' { RegExpFlags.sticky }
				else { RegExpFlags.has_indices }
			}
			return Value.from_bool(regex.flags.has(flag))
		}, 0, PropertyName.from_str(name), 'get')
		getter.intrinsic_regexp_flags = name == 'flags'
		if name !in ['source', 'flags'] {
			getter.intrinsic_regexp_flag = match name {
				'global' { RegExpFlags.global }
				'ignoreCase' { RegExpFlags.ignore_case }
				'multiline' { RegExpFlags.multiline }
				'dotAll' { RegExpFlags.dot_all }
				'unicode' { RegExpFlags.unicode }
				'unicodeSets' { RegExpFlags.unicode_sets }
				'sticky' { RegExpFlags.sticky }
				else { RegExpFlags.has_indices }
			}
		}
		prototype.define_direct_accessor(PropertyName.from_str(name), getter.object, none, attribute_configurable)
	}
	flag_layout.capture(prototype, flag_keys)
	match_function := NativeFunction.create(mut vm, &realm, realm.function_prototype, regexp_symbol_match, 1, PropertyName.from_symbol(vm.well_known_symbol_match()), none)
	prototype.define_direct_property(PropertyName.from_symbol(vm.well_known_symbol_match()), Value.from_object(match_function.object), attribute_writable | attribute_configurable)
	install_intrinsic_method(mut vm, &realm, mut prototype, 'toString', 0, fn (mut vm VM) !Value {
		if !vm.this_value().is_object() { return vm.throw_error(.type_error, 'RegExp toString requires an object') }
		object := vm.this_value().as_object()
		source := object.get(mut vm, PropertyName.from_str('source'))!.to_primitive_string(mut vm)!
		flags := object.get(mut vm, PropertyName.from_str('flags'))!.to_primitive_string(mut vm)!
		return Value.from_string(vm.create_string(utf16_concat([utf16_string('/'), source.utf16, utf16_string('/'), flags.utf16])))
	})
	constructor := NativeFunction.create_constructor(mut vm, &realm, realm.function_prototype, regexp_constructor_call,
		regexp_constructor_construct, 2, PropertyName.from_str('RegExp'))
	mut object := constructor.object
	object.define_direct_property(PropertyName.from_str('prototype'), Value.from_object(prototype), 0)
	object.define_native_accessor(mut vm, &realm, PropertyName.from_symbol(vm.well_known_symbol_species()), fn (mut vm VM) !Value { return vm.this_value() }, unsafe { nil }, attribute_configurable, realm.function_prototype)
	prototype.define_direct_property(PropertyName.from_str('constructor'), Value.from_object(object), attribute_writable | attribute_configurable)
	realm.regexp_constructor = object
	mut text := realm.string_prototype or { panic('Missing String prototype') }
	install_intrinsic_method(mut vm, &realm, mut text, 'match', 1, string_prototype_match)
	install_intrinsic_method(mut vm, &realm, mut text, 'replaceAll', 2, string_prototype_replace_all)
	initialize_regexp_match_all_intrinsics(mut vm, mut realm)
	initialize_regexp_search_intrinsics(mut vm, mut realm)
	initialize_regexp_split_intrinsics(mut vm, mut realm)
}

fn regexp_receiver(mut vm VM) !&RegExpObject {
	if vm.this_value().is_object() {
		if regex := vm.this_value().as_object().regexp_object() { return regex }
	}
	return vm.throw_error(.type_error, 'RegExp method called on incompatible receiver')
}

fn regexp_prototype_exec(mut vm VM) !Value {
	mut regex := regexp_receiver(mut vm)!
	text := vm.argument(0).to_primitive_string(mut vm)!
	return regex.builtin_exec(mut vm, text)
}

fn regexp_exec(mut vm VM, object &Object, text &PrimitiveString) !Value {
	return regexp_exec_with_result(mut vm, object, text, .full)
}

// VOX_LIBJS_REGEXP_DIAGNOSTIC_TRACE: one line per match attempt with the
// pattern, flags, input length, result and calling-thread instructions.
const regexp_diagnostic_trace = os.getenv('VOX_LIBJS_REGEXP_DIAGNOSTIC_TRACE') != ''

fn (regex &RegExpObject) match_into_slots(mut vm VM, text &PrimitiveString, mut slots []i32) !bool {
	if regexp_diagnostic_trace {
		direct := regex.direct_last_index() != none
		start := processmetrics.thread_instruction_snapshot()
		matched := regex.match_into_slots_untraced(mut vm, text, mut slots)!
		end := processmetrics.thread_instruction_snapshot()
		eprintln('VOX_LIBJS_REGEXP instructions=${end.instructions - start.instructions} length=${text.utf16.len()} matched=${matched} direct_index=${direct} flags=${regex.flags_text.str()} pattern=${regex.pattern.str().limit(160)}')
		return matched
	}
	return regex.match_into_slots_untraced(mut vm, text, mut slots)
}

const direct_regexp_last_index = os.getenv('VOX_LIBJS_DIRECT_REGEXP_LAST_INDEX') != '0'

// RegExp creation installs lastIndex first. Only keep a slot across the
// engine call if reading it cannot invoke JavaScript. In particular, ToLength
// on an object can reenter exec or make lastIndex read-only before the write.
@[inline]
fn (regex &RegExpObject) direct_last_index() ?i32 {
	object := regex.object
	if !direct_regexp_last_index || object.properties.len != 1 || !object.reads_directly()
		|| !object.writes_directly() { return none }
	property := object.own_property_at(0)
	if !property.writable || !property.value.is_int32()
		|| !property.key.equals(regexp_last_index_key) { return none }
	return property.value.as_i32()
}

fn (regex &RegExpObject) match_into_slots_untraced(mut vm VM, text &PrimitiveString, mut slots []i32) !bool {
	vm.consume_execution_budget()!
	mut object := regex.object
	stateful := regex.flags.has(.global) || regex.flags.has(.sticky)
	mut direct := false
	mut start := u64(0)
	if index := regex.direct_last_index() {
		direct = true
		record_direct_property_read()
		if stateful && index > 0 { start = u64(index) }
	} else {
		index := object.get(mut vm, regexp_last_index_key)!.to_length(mut vm)!
		if stateful { start = index }
	}
	mut matched := false
	if start <= u64(text.utf16.len()) {
		// Execution is synchronous and the engine only reads the immutable
		// PrimitiveString. The public code_units() copy is unnecessary here.
		status := regex.execute_engine(mut vm, text, uint(start), mut slots)
		if status == .limit_exceeded { return vm.throw_error(.internal_error, 'LibJS regular expression execution limit exceeded') }
		matched = status == .match
	}
	if stateful {
		next := Value.from_i32(if matched { slots[1] } else { i32(0) })
		if direct && !vm.did_reach_stack_space_limit() {
			object.set_own_property_value(0, next)
		} else {
			object.set(mut vm, regexp_last_index_key, next, .yes)!
		}
	}
	return matched
}

fn (regex &RegExpObject) builtin_exec_slots(mut vm VM, text &PrimitiveString) ![]i32 {
	mut slots := []i32{len: int(regex.compiled().program.capture_count + 1) * 2, init: -1}
	if !regex.match_into_slots(mut vm, text, mut slots)! { return []i32{} }
	return slots
}

fn (mut regex RegExpObject) builtin_exec(mut vm VM, text &PrimitiveString) !Value {
	slots := regex.builtin_exec_slots(mut vm, text)!
	if slots.len == 0 { return js_null() }
	mut values := []Value{}
	for index := 0; index < slots.len; index += 2 {
		values << if pair := regex_capture_pair(slots,uint(index/2)) { Value.from_string(vm.adopt_string(utf16_string_from_code_units(text.utf16.as_slice()[int(pair.start)..int(pair.end)]))) } else { js_undefined() }
	}
	mut result := ArrayObject.create_from(mut vm, vm.realm(), values, vm.realm().array_prototype_record())!.object
	result.create_data_property_or_throw(mut vm, regexp_index_key, Value.from_i32(slots[0]))!
	result.create_data_property_or_throw(mut vm, regexp_input_key, Value.from_string(text))!
	mut groups := js_undefined()
	if regex.compiled().program.named_groups.len > 0 {
		mut named := Object.create(vm.realm(), none)
		for group in regex.compiled().program.named_groups {
			key := PropertyName.from_str(group.name)
			if !named.has_own_property(key) || named.get(mut vm, key)!.is_undefined() {
				named.create_data_property_or_throw(mut vm, key, values[int(group.index)])!
			}
		}
		groups = Value.from_object(named)
	}
	result.create_data_property_or_throw(mut vm, regexp_groups_key, groups)!
	if regex.flags.has(.has_indices) {
		mut indices := []Value{}
		for index := 0; index < slots.len; index += 2 {
			indices << if pair := regex_capture_pair(slots,uint(index/2)) {
				Value.from_object(ArrayObject.create_from(mut vm,vm.realm(),[Value.from_f64(f64(pair.start)),Value.from_f64(f64(pair.end))],vm.realm().array_prototype_record())!.object)
			} else { js_undefined() }
		}
		mut array := ArrayObject.create_from(mut vm, vm.realm(), indices, vm.realm().array_prototype_record())!.object
		mut named_indices := js_undefined()
		if regex.compiled().program.named_groups.len > 0 {
			mut named := Object.create(vm.realm(), none)
			for group in regex.compiled().program.named_groups {
				key := PropertyName.from_str(group.name)
				if !named.has_own_property(key) || named.get(mut vm, key)!.is_undefined() { named.create_data_property_or_throw(mut vm, key, indices[int(group.index)])! }
			}
			named_indices = Value.from_object(named)
		}
		array.create_data_property_or_throw(mut vm, regexp_groups_key, named_indices)!
		result.create_data_property_or_throw(mut vm, PropertyName.from_str('indices'), Value.from_object(array))!
	}
	return Value.from_object(result)
}

fn regexp_symbol_match(mut vm VM) !Value {
	if !vm.this_value().is_object() { return vm.throw_error(.type_error, 'RegExp match requires an object') }
	mut object := vm.this_value().as_object()
	text := vm.argument(0).to_primitive_string(mut vm)!
	if regexp_can_bulk_match(mut vm,object) {
		if regex := object.regexp_object() {
			if matches := regex.find_all_matches(mut vm,text) {
				defer { unsafe { matches.free() } }
				object.set(mut vm,regexp_last_index_key,Value.from_i32(0),.yes)!
				if matches.len == 0 { return js_null() }
				mut values := []Value{cap:matches.len}
				for pair in matches {
					vm.consume_execution_budget()!
					values << Value.from_string(vm.adopt_string(utf16_string_from_code_units(text.utf16.as_slice()[int(pair.start)..int(pair.end)])))
				}
				return Value.from_object(ArrayObject.create_from(mut vm,vm.realm(),values,vm.realm().array_prototype_record())!.object)
			}
		}
	}
	flags := object.get(mut vm,regexp_flags_key)!.to_primitive_string(mut vm)!.utf16
	if !flags.as_slice().contains(u16(`g`)) { return regexp_exec(mut vm,object,text) }
	unicode := flags.as_slice().contains(u16(`u`)) || flags.as_slice().contains(u16(`v`))
	object.set(mut vm, regexp_last_index_key, Value.from_i32(0), .yes)!
	mut matches := []Value{}
	for {
		vm.consume_execution_budget()!
		result := regexp_exec_with_result(mut vm, object, text, .match_text)!
		if result.is_null() { break }
		value := result.as_string()
		matches << Value.from_string(value)
		if value.is_empty() {
			index := object.get(mut vm, regexp_last_index_key)!.to_length(mut vm)!
			next := if unicode && index < u64(text.utf16.len()) { index + u64(string_code_point_at(text.utf16, int(index)).code_unit_count) } else { index + 1 }
			object.set(mut vm, regexp_last_index_key, Value.from_f64(f64(next)), .yes)!
		}
	}
	if matches.len == 0 { return js_null() }
	return Value.from_object(ArrayObject.create_from(mut vm, vm.realm(), matches, vm.realm().array_prototype_record())!.object)
}

fn string_prototype_match(mut vm VM) !Value {
	receiver := vm.this_value()
	require_object_coercible(mut vm, receiver)!
	pattern := vm.argument(0)
	if !pattern.is_nullish() {
		object := pattern.to_object_with_prototypes(mut vm, realm_primitive_prototypes())!
		method := object.get_method(mut vm, PropertyName.from_symbol(vm.well_known_symbol_match()))!
		if !method.is_undefined() { return call(mut vm, method, pattern, [receiver]) }
	}
	text := receiver.to_primitive_string(mut vm)!
	pattern_text := if pattern.is_undefined() { Utf16String.new() } else { pattern.to_primitive_string(mut vm)!.utf16 }
	object := create_regexp_object(mut vm, pattern_text, Utf16String.new())!
	method := object.get(mut vm, PropertyName.from_symbol(vm.well_known_symbol_match()))!
	return call(mut vm, method, Value.from_object(object), [Value.from_string(text)])
}
