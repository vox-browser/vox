module libjs

import math
import os

// Intrinsics.cpp / ArrayConstructor.cpp: install the ordinary collection
// graph once per realm. The individual String algorithms retain their source
// translations; their implicit Array dependencies now point to this graph.
fn initialize_collection_intrinsics(mut vm VM, mut realm Realm) ! {
	mut array := ArrayObject.create(mut vm, &realm, 0, realm.object_prototype_record())!.object
	realm.array_prototype = array
	// Watch the intrinsic prototype: any later mutation of it must invalidate
	// guards that assume its method identities (intrinsic_epoch_test.v).
	vm.watch_intrinsic(array)
	for name, behaviour in {
		'indexOf':       NativeFunctionPointer(array_prototype_index_of)
		'lastIndexOf':   array_prototype_last_index_of
		'join':          array_prototype_join
		'push':          array_prototype_push
		'pop':           array_prototype_pop
		'unshift':       array_prototype_unshift
		'slice':         array_prototype_slice
		'concat':        array_prototype_concat
		'fill':          array_prototype_fill
		'splice':        array_prototype_splice
		'forEach':       array_prototype_for_each
		'map':           array_prototype_map
		'findIndex':     array_prototype_find_index
		'findLast':      array_prototype_find_last
		'findLastIndex': array_prototype_find_last_index
		'at':            array_prototype_at
		'sort':          array_prototype_sort
		'toSorted':      array_prototype_to_sorted
		'reverse':       array_prototype_reverse
		'shift':         array_prototype_shift
		'includes':      array_prototype_includes
		'every':         array_prototype_every
		'filter':        array_prototype_filter
		'flatMap':       array_prototype_flat_map
		'flat':          array_prototype_flat
		'find':          array_prototype_find
		'some':          array_prototype_some
		'reduce':        array_prototype_reduce
		'reduceRight':   array_prototype_reduce_right
	} {
		install_intrinsic_method(mut vm, &realm, mut array, name, if name in ['slice', 'splice'] {
			2
		} else if name in ['pop', 'shift', 'reverse', 'flat'] {
			0
		} else {
			1
		}, behaviour)
	}
	install_intrinsic_method(mut vm, &realm, mut array, 'toString', 0, fn (mut vm VM) !Value {
		object := vm.this_value().to_object_with_prototypes(mut vm, realm_primitive_prototypes())!
		join := object.get(mut vm, PropertyName.from_str('join'))!
		if join.is_function() { return call(mut vm, join, Value.from_object(object), []) }
		return object_prototype_to_string(mut vm, realm_primitive_prototypes())
	})
	constructor := NativeFunction.create_constructor(mut vm, &realm, realm.function_prototype,
		array_constructor_call, fn (mut vm VM, new_target &Object) !&Object {
			parent := get_prototype_from_constructor(mut vm, new_target, fn (realm &Realm) &Object {
				return realm.array_prototype_record()
			})!
			return array_constructor_with_prototype(mut vm, parent)!.as_object()
		}, 1, PropertyName.from_str('Array'))
	mut array_constructor := constructor.object
	array_constructor.define_direct_property(PropertyName.from_str('prototype'), Value.from_object(array), 0)
	array.define_direct_property(PropertyName.from_str('constructor'), Value.from_object(array_constructor), attribute_writable | attribute_configurable)
	install_intrinsic_method(mut vm, &realm, mut array_constructor, 'from', 1, array_constructor_from)
	install_intrinsic_method(mut vm, &realm, mut array_constructor, 'isArray', 1, fn (mut vm VM) !Value {
		return Value.from_bool(vm.argument(0).is_array(mut vm)!)
	})
	realm.array_constructor = array_constructor
	array_constructor.define_native_accessor(mut vm, &realm, PropertyName.from_symbol(vm.well_known_symbol_species()), fn (mut vm VM) !Value {
		return vm.this_value()
	}, unsafe { nil }, attribute_configurable, realm.function_prototype)
	vm.capture_array_intrinsic_guards(array)
	mut text := StringObject.create(&realm, vm.empty_string(), realm.object_prototype_record()).object
	realm.string_prototype = text
	for name, behaviour in {
		'toString':          NativeFunctionPointer(string_prototype_to_string)
		'valueOf':           string_prototype_value_of
		'charAt':            string_prototype_char_at
		'charCodeAt':        string_prototype_char_code_at
		'indexOf':           string_prototype_index_of
		'lastIndexOf':       string_prototype_last_index_of
		'includes':          string_prototype_includes
		'startsWith':        string_prototype_starts_with
		'endsWith':          string_prototype_ends_with
		'slice':             string_prototype_slice
		'substring':         string_prototype_substring
		'substr':            string_prototype_substr
		'toLowerCase':       string_prototype_to_lowercase
		'toUpperCase':       string_prototype_to_uppercase
		'toLocaleLowerCase': string_prototype_to_locale_lowercase
		'toLocaleUpperCase': string_prototype_to_locale_uppercase
		'localeCompare':     string_prototype_locale_compare
		'replace':           string_prototype_replace
	} {
		install_intrinsic_method(mut vm, &realm, mut text, name, if name in ['toString', 'valueOf',
			'toLowerCase', 'toUpperCase', 'toLocaleLowerCase', 'toLocaleUpperCase'] {
			0
		} else if name in ['slice', 'substring', 'substr', 'replace'] {
			2
		} else {
			1
		}, behaviour)
	}
	install_intrinsic_method(mut vm, &realm, mut text, 'split', 2, fn (mut vm VM) !Value {
		return string_prototype_split(mut vm, vm.realm().array_prototype_record())
	})
	initialize_string_text_methods(mut vm, &realm, mut text)
	string_constructor := StringConstructor.create(mut vm, &realm, StringConstructorDependencies{
		prototype:        text
		prototype_getter: fn (realm &Realm) &Object {
			return realm.string_prototype or { panic('String prototype absent') }
		}
		primitives:       realm_primitive_prototypes()
	})
	realm.string_constructor = string_constructor.object
}

fn install_intrinsic_method(mut vm VM, realm &Realm, mut object Object, name string, length int, behaviour NativeFunctionPointer) {
	method := NativeFunction.create(mut vm, realm, realm.function_prototype, behaviour, f64(length), PropertyName.from_str(name), none)
	object.define_direct_property(PropertyName.from_str(name), Value.from_object(method.object), attribute_writable | attribute_configurable)
}

fn realm_primitive_prototypes() PrimitiveObjectPrototypes {
	return PrimitiveObjectPrototypes{
		string: fn (realm &Realm) &Object {
			return realm.string_prototype or { panic('String prototype absent') }
		}
		number: fn (realm &Realm) &Object {
			return realm.number_prototype or { realm.object_prototype_record() }
		}
		bigint: fn (realm &Realm) &Object {
			return realm.bigint_prototype or { panic('BigInt prototype absent') }
		}
	}
}

fn array_constructor_call(mut vm VM) !Value {
	return array_constructor_with_prototype(mut vm, vm.realm().array_prototype_record())
}

fn array_constructor_with_prototype(mut vm VM, prototype &Object) !Value {
	realm := vm.realm()
	if vm.argument_count() == 1 && vm.argument(0).is_number() {
		length := vm.argument(0).as_double()
		if length < 0 || length > 0xffffffff || math.trunc(length) != length || math.is_nan(length) {
			return vm.throw_error_type(.range_error, .invalid_length, 'array')
		}
		return Value.from_object(ArrayObject.create(mut vm, realm, u64(length), prototype)!.object)
	}
	mut values := []Value{}
	for index in 0 .. vm.argument_count() { values << vm.argument(index) }
	return Value.from_object(ArrayObject.create_from(mut vm, realm, values, prototype)!.object)
}

fn array_receiver(mut vm VM) !(&Object, u64) {
	object := vm.this_value().to_object_with_prototypes(mut vm, realm_primitive_prototypes())!
	return object, length_of_array_like(mut vm, object)!
}

fn relative_array_index(mut vm VM, value Value, length u64) !u64 {
	n := value.to_integer_or_infinity(mut vm)!
	return if n < 0 { u64(math.max(f64(length) + n, 0)) } else { u64(math.min(n, f64(length))) }
}

// ArrayPrototype.cpp algorithms use ordinary Get/HasProperty/Set/Delete so
// borrowed methods preserve live array-like behavior and accessor exceptions.
fn array_prototype_index_of(mut vm VM) !Value {
	object, length := array_receiver(mut vm)!
	if length == 0 { return Value.from_i32(-1) }
	mut index := relative_array_index(mut vm, vm.argument(1), length)!
	search := vm.argument(0)
	// fromIndex coercion may change the receiver, so inspect the live storage
	// only after it finishes. Fall back at the first non-dense or accessor slot.
	if object.can_scan_array_search_storage(length) {
		for index < length {
			property := object.own_property_at(int(index))
			if !is_array_index_key(property.key) || u64(property.key.number) != index
				|| property.value.is_accessor() {
				break
			}
			// Match the generic loop's iteration and HasProperty budget charges.
			vm.consume_execution_budget()!
			vm.consume_execution_budget()!
			if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.direct_array_search_reads++ }
			}
			if is_strictly_equal(search, property.value) { return Value.from_f64(f64(index)) }
			index++
		}
	}
	for index < length {
		vm.consume_execution_budget()!
		value, present := object.read_present_array_index(mut vm, array_index_key(index))!
		if present && is_strictly_equal(search, value) { return Value.from_f64(f64(index)) }
		index++
	}
	return Value.from_i32(-1)
}

fn array_prototype_join(mut vm VM) !Value {
	object, length := array_receiver(mut vm)!
	identity := voidptr(object)
	if identity in vm.array_join_objects { return Value.from_string(vm.empty_string()) }
	vm.array_join_objects[identity] = true
	defer { vm.array_join_objects.delete(identity) }
	separator := if vm.argument(0).is_undefined() {
		utf16_string(',')
	} else {
		vm.argument(0).to_primitive_string(mut vm)!.utf16
	}
	mut parts := []Utf16String{}
	for index := u64(0); index < length; index++ {
		vm.consume_execution_budget()!
		if index > 0 { parts << separator }
		value := object.get(mut vm, array_index_key(index))!
		if !value.is_nullish() { parts << value.to_primitive_string(mut vm)!.utf16 }
	}
	return Value.from_string(vm.create_generated_join(parts))
}

const array_for_each_stack_arguments = os.getenv('VOX_LIBJS_FOR_EACH_STACK_ARGUMENTS') != '0'
const trace_for_each_arguments = os.getenv('VOX_LIBJS_TRACE_FOR_EACH') == '1'

fn array_prototype_for_each(mut vm VM) !Value {
	object, length := array_receiver(mut vm)!
	callback := vm.argument(0)
	if !callback.is_function() {
		return vm.throw_error_type(.type_error, .not_a_function, callback.str())
	}
	this_argument := vm.argument(1)
	// Allocate once per invocation. Nested calls get independent storage.
	source := Value.from_object(object)
	mut snapshot := if array_for_each_stack_arguments { unsafe { &Value(C.alloca(3 * uint(sizeof(Value)))) } }
		else { unsafe { &Value(nil) } }
	for index := u64(0); index < length; index++ {
		vm.consume_execution_budget()!
		value, present := object.read_present_array_index(mut vm, array_index_key(index))!
		if !present { continue }
		index_value := Value.from_f64(f64(index))
		// A getter can replace the target. Resolve after each read and only
		// lend arguments to callees that copy them before invoking user code.
		if array_for_each_stack_arguments {
			if target := borrowing_call_target(callback) {
				unsafe {
					snapshot[0] = value
					snapshot[1] = index_value
					snapshot[2] = source
				}
				if trace_for_each_arguments { eprintln('VOX_FOR_EACH stack') }
				arguments := unsafe { borrow_argument_values(snapshot, 3) }
				call_resolved_function(mut vm, target, this_argument, arguments)!
				continue
			}
		}
		call(mut vm, callback, this_argument, [value, index_value, source])!
	}
	return js_undefined()
}

fn array_prototype_push(mut vm VM) !Value {
	mut object, length := array_receiver(mut vm)!
	count := u64(vm.argument_count())
	if length + count > 9007199254740991 {
		return vm.throw_error(.type_error, 'Array-like length exceeds maximum safe integer')
	}
	if new_length := object.push_dense_array_elements(mut vm, length) {
		return Value.from_f64(f64(new_length))
	}
	for index in 0 .. vm.argument_count() {
		object.set(mut vm, array_index_key(length + index), vm.argument(index), .yes)!
	}
	object.set(mut vm, vm.length_key(), Value.from_f64(f64(length + count)), .yes)!
	return Value.from_f64(f64(length + count))
}

// Same-binary control: every push takes the specification's Set calls.
const generic_array_push = os.getenv('VOX_LIBJS_GENERIC_ARRAY_PUSH') == '1'

// Array.prototype.push on an extensible array whose own keys are exactly
// 0 .. length-1 with default attributes, with a writable length, and whose
// prototype chain is ordinary and has no array-index property: each Set(O,
// length + i, value, true) then finds no own or inherited property and
// creates a default data property, and the final Set of "length" only stores
// the new length. Appending to the packed values is observably the same.
fn (mut object Object) push_dense_array_elements(mut vm VM, length u64) ?u64 {
	if generic_array_push { return none }
	count := vm.argument_count()
	mut array := object.array_object or { return none }
	if count == 0 || length != u64(array.length) || !array.length_writable || !object.extensible
		|| !object.has_dense_array_properties() || u64(object.properties.len) != length
		|| voidptr(object.exotic_slots) != voidptr(empty_exotic_object_slots)
		|| length + u64(count) > u64(0xffffffff)
		|| !prototype_chain_has_no_array_index_properties(object) {
		return none
	}
	for index in 0 .. count {
		key := PropertyName.from_number(u32(length) + u32(index))
		object.append_own_property(own_property_record(key, vm.argument(index), dense_array_attributes))
	}
	array.length = u32(length) + u32(count)
	return u64(array.length)
}

// No prototype is exotic or holds an array-index key, so inherited lookups
// of any index find nothing. An array prototype keeps its index keys below
// its length; others are scanned.
fn prototype_chain_has_no_array_index_properties(object &Object) bool {
	mut current := object.prototype
	for _ in 0 .. 32 {
		prototype := current or { return true }
		// slots.indexed_properties is a key-position index of a dictionary,
		// not element storage; the key scan below covers its keys.
		if voidptr(prototype.exotic_slots) != voidptr(empty_exotic_object_slots) { return false }
		if array := prototype.array_object {
			if array.length != 0 { return false }
		} else if index := prototype.slots.indexed_properties {
			if !index.keys_have_no_array_index(prototype) { return false }
		} else {
			for index in 0 .. prototype.properties.len {
				if is_array_index_key(prototype.own_key_at(index)) { return false }
			}
		}
		current = prototype.prototype
	}
	return false
}

fn array_prototype_pop(mut vm VM) !Value {
	mut object, length := array_receiver(mut vm)!
	if value := object.pop_dense_array_element(length) { return value }
	if length == 0 {
		object.set(mut vm, vm.length_key(), Value.from_i32(0), .yes)!
		return js_undefined()
	}
	key := array_index_key(length - 1)
	value := object.get(mut vm, key)!
	object.delete_property_or_throw(mut vm, key)!
	object.set(mut vm, vm.length_key(), Value.from_f64(f64(length - 1)), .yes)!
	return value
}

// Array.prototype.pop on an array whose own keys are exactly 0 .. length-1
// (no other keys, as many properties as the length) and whose last element
// is a configurable data property, with a writable length: Get reads it,
// DeletePropertyOrThrow removes it, and ArraySetLength then has nothing above
// the new length to remove. Each step's observable result is unchanged;
// the general path rescans every property on every pop.
fn (mut object Object) pop_dense_array_element(length u64) ?Value {
	mut array := object.array_object or { return none }
	if length == 0 || length != u64(array.length) || !array.length_writable || array.named_properties != 0
		|| u64(object.properties.len) != length || object.slots.indexed_properties != none {
		return none
	}
	last := object.properties.len - 1
	property := object.own_property_at(last)
	if !property.key.is_number() || u64(property.key.number) != length - 1 || !property.configurable
		|| property.value.is_accessor() {
		return none
	}
	if object.has_dense_array_properties() {
		object.truncate_dense_array_properties(last)
	} else {
		object.properties.set[OwnProperty](last, OwnProperty{})
		object.properties.len = last
	}
	array.length = u32(last)
	return property.value
}

fn array_prototype_unshift(mut vm VM) !Value {
	mut object, length := array_receiver(mut vm)!
	count := u64(vm.argument_count())
	if length + count > 9007199254740991 {
		return vm.throw_error(.type_error, 'Array-like length exceeds maximum safe integer')
	}
	if count > 0 {
		for index := length; index > 0; index-- {
			vm.consume_execution_budget()!
			from := array_index_key(index - 1)
			to := array_index_key(index + count - 1)
			if object.has_property_checked(mut vm, from)! {
				object.set(mut vm, to, object.get(mut vm, from)!, .yes)!
			} else {
				object.delete_property_or_throw(mut vm, to)!
			}
		}
		for index in 0 .. vm.argument_count() {
			object.set(mut vm, array_index_key(index), vm.argument(index), .yes)!
		}
	}
	object.set(mut vm, vm.length_key(), Value.from_f64(f64(length + count)), .yes)!
	return Value.from_f64(f64(length + count))
}

fn array_species_constructor(mut vm VM, original &Object) !Value {
	mut constructor := js_undefined()
	if Value.from_object(original).is_array(mut vm)! {
		constructor = original.get(mut vm, PropertyName.from_str('constructor'))!
		if constructor.is_object() {
			constructor = constructor.as_object().get(mut vm, PropertyName.from_symbol(vm.well_known_symbol_species()))!
			if constructor.is_null() { constructor = js_undefined() }
		}
	}
	return constructor
}

fn array_create_with_species_constructor(mut vm VM, constructor Value, length u64) !&Object {
	if constructor.is_undefined() {
		return ArrayObject.create(mut vm, vm.realm(), length, vm.realm().array_prototype_record())!.object
	}
	return construct(mut vm, constructor, [Value.from_f64(f64(length))], none)
}

fn array_species_create(mut vm VM, original &Object, length u64) !&Object {
	constructor := array_species_constructor(mut vm, original)!
	return array_create_with_species_constructor(mut vm, constructor, length)
}

fn array_prototype_slice(mut vm VM) !Value {
	object, length := array_receiver(mut vm)!
	start := relative_array_index(mut vm, vm.argument(0), length)!
	end := if vm.argument(1).is_undefined() {
		length
	} else {
		relative_array_index(mut vm, vm.argument(1), length)!
	}
	count := if end > start { end - start } else { u64(0) }
	mut result := array_species_create(mut vm, object, count)!
	for index := u64(0); index < count; index++ {
		vm.consume_execution_budget()!
		from := array_index_key(start + index)
		if object.has_property_checked(mut vm, from)! {
			result.create_data_property_or_throw(mut vm, array_index_key(index), object.get(mut vm, from)!)!
		}
	}
	result.set(mut vm, vm.length_key(), Value.from_f64(f64(count)), .yes)!
	return Value.from_object(result)
}

fn array_prototype_splice(mut vm VM) !Value {
	mut object, length := array_receiver(mut vm)!
	start := relative_array_index(mut vm, vm.argument(0), length)!
	insert_count := u64(if vm.argument_count() > 2 { vm.argument_count() - 2 } else { 0 })
	deleted := if vm.argument_count() == 0 {
		u64(0)
	} else if vm.argument_count() == 1 {
		length - start
	} else {
		u64(math.min(math.max(vm.argument(1).to_integer_or_infinity(mut vm)!, 0), f64(length - start)))
	}
	if length + insert_count - deleted > 9007199254740991 {
		return vm.throw_error(.type_error, 'Array-like length exceeds maximum safe integer')
	}
	mut result := array_species_create(mut vm, object, deleted)!
	for index := u64(0); index < deleted; index++ {
		vm.consume_execution_budget()!
		from := array_index_key(start + index)
		if object.has_property_checked(mut vm, from)! {
			result.create_data_property_or_throw(mut vm, array_index_key(index), object.get(mut vm, from)!)!
		}
	}
	result.set(mut vm, vm.length_key(), Value.from_f64(f64(deleted)), .yes)!
	if insert_count < deleted {
		for index := start; index < length - deleted; index++ {
			move_array_property(mut vm, mut object, index + deleted, index + insert_count)!
		}
		for index := length; index > length - deleted + insert_count; index-- {
			object.delete_property_or_throw(mut vm, array_index_key(index - 1))!
		}
	} else if insert_count > deleted {
		for index := length - deleted; index > start; index-- {
			move_array_property(mut vm, mut object, index + deleted - 1, index + insert_count - 1)!
		}
	}
	for index := u64(0); index < insert_count; index++ {
		object.set(mut vm, array_index_key(start + index), vm.argument(u32(index + 2)), .yes)!
	}
	object.set(mut vm, vm.length_key(), Value.from_f64(f64(length - deleted + insert_count)), .yes)!
	return Value.from_object(result)
}

fn move_array_property(mut vm VM, mut object Object, from u64, to u64) ! {
	vm.consume_execution_budget()!
	key := array_index_key(from)
	if object.has_property_checked(mut vm, key)! {
		object.set(mut vm, array_index_key(to), object.get(mut vm, key)!, .yes)!
	} else {
		object.delete_property_or_throw(mut vm, array_index_key(to))!
	}
}
