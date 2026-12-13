module libjs

import math

fn test_packed_value_preserves_numeric_bits_and_raw_cell_addresses() {
	assert sizeof(Value) == 8
	assert Value{}.is_undefined()
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	text := vm.create_string_from_str('retained payload')
	object := Object.create(vm.realm(), none)
	symbol := Symbol.create(utf16_string('payload'), .unique)
	mut values := [js_undefined(), js_null(), js_special_empty_value(), Value.from_bool(true),
		Value.from_bool(false), Value.from_i32(-2147483647), Value.from_f64(2147483648.0),
		Value.from_f64(-0.0), Value.from_f64(math.f64_from_bits(u64(0xffff000000000003))), Value.from_f64(math.inf(1)),
		Value.from_string(text), Value.from_object(object), Value.from_symbol(symbol)]
	copy := values.clone()
	values[10] = Value.from_i32(7)
	assert copy[0].is_undefined() && copy[1].is_null() && copy[2].is_special_empty_value()
	assert copy[3].as_bool() && !copy[4].as_bool()
	assert copy[5].as_double() == -2147483647 && copy[6].as_double() == 2147483648.0
	assert copy[7].is_double() && math.signbit(copy[7].as_double())
	assert math.is_nan(copy[8].as_double()) && math.is_inf(copy[9].as_double(), 1)
	assert copy[10].as_string().str() == 'retained payload'
	assert copy[10].bits == voidptr(text) && copy[11].bits == voidptr(object)
	assert copy[10].tag() == .string && copy[11].tag() == .object && copy[12].tag() == .symbol
	assert math.f64_bits(Value.from_f64(math.f64_from_bits(1)).as_double()) == 1
	assert Value.from_f64(-math.max_f64).as_double() == -math.max_f64
	assert math.is_inf(Value.from_f64(math.inf(-1)).as_double(), -1)
	assert Value.from_i32(-2147483648).as_i32() == -2147483648
	assert voidptr(copy[11].as_object()) == voidptr(object)
	assert voidptr(copy[12].as_symbol()) == voidptr(symbol)
	mut roots := HeapRoots{}
	for value in copy { roots.add_value(value) }
	assert roots.cells.len == 3
	assert roots.contains(voidptr(text)) && roots.contains(voidptr(object)) && roots.contains(voidptr(symbol))
}

fn test_value_payload_survives_mixed_registers_throwing_and_nested_native_calls() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('var marker={x:42};function pass(a,b,c,d){try{if(a)throw b;return c}catch(e){return e}finally{d()}}var count=0;pass(true,marker,-0,()=>count++).x===42&&1/pass(false,marker,-0,()=>count++)===-Infinity&&count===2',vm.realm(),'payload.js',unsafe { nil })!
	assert vm.run(mut script)!.as_bool()
	assert vm.interpreter_stack().depth() == 0
}

$if gcboehm ? {
	#include "@VMODROOT/libjs/weak_cells_test.h"
	fn C.vox_libjs_weak_test_collect()
}

@[noinline]
fn object_kept_only_in_packed_values(realm &Realm) !([]Value, WeakCellReference) {
	mut object := Object.create(realm, none)
	object.define_direct_property(PropertyName.from_str('answer'), Value.from_i32(42), 7)
	return [Value.from_object(object)], WeakCellReference.create(voidptr(object))!
}

fn test_packed_values_keep_raw_cells_reachable_through_collection() {
	$if gcboehm ? {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		values, observer := object_kept_only_in_packed_values(vm.realm())!
		for _ in 0 .. 5 {
			C.vox_libjs_weak_test_collect()
		}
		assert observer.cell() != unsafe { nil }
		assert values[0].as_object().get(mut vm, PropertyName.from_str('answer'))!.as_i32() == 42
	}
}
