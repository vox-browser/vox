module libjs

import math

// A Value fits in one machine word. Cell values keep the original pointer so
// the conservative collector can trace them even in interpreter registers and
// native frames. Each cell starts with its ValueTag.
pub enum ValueTag as u8 {
	empty
	undefined
	null
	boolean
	int32
	double
	string
	symbol
	object
	bigint
	accessor
	// Private interpreter operands. These cells never become JavaScript values.
	binding_reference
	super_reference
	iterator_record
	property_name_iterator
}

// The low page is reserved for immediates. Biasing double bits separates
// even the smallest positive numeric payloads from the address range. All
// NaNs canonicalize before encoding, leaving the top 16 bits for Int32.
const value_empty_bits = u64(1)
const value_null_bits = u64(2)
const value_false_bits = u64(4)
const value_true_bits = u64(5)
const value_cell_min = u64(4096)
const value_double_bias = u64(1) << 49
const value_i32_tag = u64(0xffff000000000000)
const value_nan_bits = u64(0x7ff8000000000000)
const value_f64_magnitude_mask = u64(0x7fffffffffffffff)
const value_f64_infinity_bits = u64(0x7ff0000000000000)

pub struct Value {
	// A pointer field keeps arrays and enclosing structs visible to the GC.
	bits voidptr = unsafe { nil }
}

@[inline]
fn value_from_bits(bits u64) Value {
	return Value{bits: unsafe { voidptr(bits) }}
}

pub fn js_undefined() Value {
	return Value{}
}

pub fn js_null() Value {
	return value_from_bits(value_null_bits)
}

// The special empty value marks uninitialized registers and bindings.
pub fn js_special_empty_value() Value {
	return value_from_bits(value_empty_bits)
}

pub fn Value.from_bool(value bool) Value {
	return value_from_bits(if value { value_true_bits } else { value_false_bits })
}

pub fn Value.from_i32(value i32) Value {
	return value_from_bits(value_i32_tag | u64(u32(value)))
}

fn value_from_double(value f64) Value {
	bits := if math.is_nan(value) { value_nan_bits } else { math.f64_bits(value) }
	return value_from_bits(bits + value_double_bias)
}

// Keep negative zero as a double so SameValue can distinguish it.
pub fn Value.from_f64(value f64) Value {
	if value >= -2147483648.0 && value <= 2147483647.0 {
		truncated := i32(value)
		if f64(truncated) == value && !(value == 0.0 && math.signbit(value)) {
			return Value.from_i32(truncated)
		}
	}
	return value_from_double(value)
}

fn value_from_cell(cell voidptr) Value {
	assert u64(cell) >= value_cell_min && u64(cell) < value_double_bias
	return Value{bits: cell}
}

pub fn Value.from_string(text &PrimitiveString) Value {
	return value_from_cell(voidptr(text))
}

pub fn Value.from_symbol(symbol &Symbol) Value {
	return value_from_cell(voidptr(symbol))
}

pub fn Value.from_object(object &Object) Value {
	return value_from_cell(voidptr(object))
}

pub fn Value.from_bigint(integer &BigInt) Value {
	return value_from_cell(voidptr(integer))
}

pub fn Value.from_accessor(accessor &Accessor) Value {
	return value_from_cell(voidptr(accessor))
}

@[inline]
pub fn (value Value) tag() ValueTag {
	bits := u64(value.bits)
	if bits >= value_double_bias {
		return if bits >= value_i32_tag { ValueTag.int32 } else { ValueTag.double }
	}
	if bits >= value_cell_min {
		return unsafe { *(&ValueTag(value.bits)) }
	}
	return match bits {
		0 { .undefined }
		value_empty_bits { .empty }
		value_null_bits { .null }
		else { .boolean }
	}
}

@[inline]
pub fn (value Value) is_special_empty_value() bool {
	return u64(value.bits) == value_empty_bits
}

@[inline]
pub fn (value Value) is_undefined() bool {
	return value.bits == unsafe { nil }
}

@[inline]
pub fn (value Value) is_null() bool {
	return u64(value.bits) == value_null_bits
}

@[inline]
pub fn (value Value) is_nullish() bool {
	return u64(value.bits) & ~value_null_bits == 0
}

@[inline]
pub fn (value Value) is_boolean() bool {
	return u64(value.bits) & ~u64(1) == value_false_bits
}

@[inline]
pub fn (value Value) is_int32() bool {
	return u64(value.bits) >= value_i32_tag
}

@[inline]
pub fn (value Value) is_double() bool {
	return value.is_number() && !value.is_int32()
}

@[inline]
pub fn (value Value) is_number() bool {
	return u64(value.bits) >= value_double_bias
}

@[inline]
pub fn (value Value) is_cell() bool {
	bits := u64(value.bits)
	return bits >= value_cell_min && bits < value_double_bias
}

pub fn (value Value) cell() voidptr {
	return if value.is_cell() { value.bits } else { unsafe { nil } }
}

pub fn (value Value) as_bool() bool {
	if !value.is_boolean() {
		panic('Value.as_bool() called on a ${value.tag()} value')
	}
	return u64(value.bits) == value_true_bits
}

pub fn (value Value) as_i32() i32 {
	if !value.is_int32() {
		panic('Value.as_i32() called on a ${value.tag()} value')
	}
	return i32(u32(u64(value.bits)))
}

@[inline]
pub fn (value Value) as_double() f64 {
	bits := u64(value.bits)
	if bits >= value_i32_tag {
		return f64(i32(u32(bits)))
	}
	if bits < value_double_bias {
		panic('Value.as_double() called on a ${value.tag()} value')
	}
	return math.f64_from_bits(bits - value_double_bias)
}

@[inline]
pub fn (value Value) is_string() bool {
	return value.is_cell() && unsafe { *(&ValueTag(value.bits)) == .string }
}

pub fn (value Value) as_string() &PrimitiveString {
	if !value.is_string() {
		panic('Value.as_string() called on a ${value.tag()} value')
	}
	return unsafe { &PrimitiveString(value.bits) }
}

@[inline]
pub fn (value Value) is_symbol() bool {
	return value.is_cell() && unsafe { *(&ValueTag(value.bits)) == .symbol }
}

pub fn (value Value) as_symbol() &Symbol {
	if !value.is_symbol() {
		panic('Value.as_symbol() called on a ${value.tag()} value')
	}
	return unsafe { &Symbol(value.bits) }
}

@[inline]
pub fn (value Value) is_object() bool {
	return value.is_cell() && unsafe { *(&ValueTag(value.bits)) == .object }
}

pub fn (value Value) as_object() &Object {
	if !value.is_object() {
		panic('Value.as_object() called on a ${value.tag()} value')
	}
	return unsafe { &Object(value.bits) }
}

@[inline]
pub fn (value Value) is_bigint() bool {
	return value.is_cell() && unsafe { *(&ValueTag(value.bits)) == .bigint }
}

pub fn (value Value) as_bigint() &BigInt {
	if !value.is_bigint() {
		panic('Value.as_bigint() called on a ${value.tag()} value')
	}
	return unsafe { &BigInt(value.bits) }
}

@[inline]
pub fn (value Value) is_accessor() bool {
	return value.is_cell() && unsafe { *(&ValueTag(value.bits)) == .accessor }
}

pub fn (value Value) as_accessor() &Accessor {
	if !value.is_accessor() {
		panic('Value.as_accessor() called on a ${value.tag()} value')
	}
	return unsafe { &Accessor(value.bits) }
}

pub fn (value Value) is_function() bool {
	return value.is_object() && value.as_object().callable() != none
}

pub fn (value Value) as_function() FunctionObject {
	return value.as_object().callable() or { panic('Value.as_function() called on a non-function') }
}

// 7.1.2 ToBoolean ( argument ), https://tc39.es/ecma262/#sec-toboolean
@[inline]
pub fn (value Value) to_boolean() bool {
	bits := u64(value.bits)
	if bits < value_cell_min { return bits == value_true_bits }
	if bits >= value_double_bias {
		if bits >= value_i32_tag { return u32(bits) != 0 }
		// With the sign stripped, both zeroes have zero magnitude and NaNs
		// have greater magnitude bits than infinity.
		magnitude := (bits - value_double_bias) & value_f64_magnitude_mask
		return magnitude != 0 && magnitude <= value_f64_infinity_bits
	}
	return unsafe {
		match *(&ValueTag(value.bits)) {
			.string { !(&PrimitiveString(value.bits)).is_empty() }
			.bigint { (&BigInt(value.bits)).big_integer.signum != 0 }
			else { true }
		}
	}
}

// Runtime/Value.cpp::SameValue, SameValueZero, and SameValueNonNumber.
// Both numeric storage tags represent the ECMAScript Number type.
pub fn same_value(a Value, b Value) bool {
	if a.is_number() && b.is_number() {
		left, right := a.as_double(), b.as_double()
		if math.is_nan(left) && math.is_nan(right) { return true }
		if left == 0 && right == 0 {
			return math.signbit(left) == math.signbit(right)
		}
		return left == right
	}
	if a.tag() != b.tag() { return false }
	return same_value_non_number(a, b)
}

pub fn same_value_zero(a Value, b Value) bool {
	if a.is_number() && b.is_number() {
		left, right := a.as_double(), b.as_double()
		return left == right || (math.is_nan(left) && math.is_nan(right))
	}
	if a.tag() != b.tag() { return false }
	return same_value_non_number(a, b)
}

pub fn same_value_non_number(a Value, b Value) bool {
	assert a.tag() == b.tag() && !a.is_number()
	return match a.tag() {
		.empty, .undefined, .null { true }
		.boolean { a.bits == b.bits }
		.string { a.as_string().utf16 == b.as_string().utf16 }
		.bigint { a.as_bigint().big_integer == b.as_bigint().big_integer }
		else { a.bits == b.bits }
	}
}

pub fn (value Value) str() string {
	return match value.tag() {
		.empty {
			'<empty>'
		}
		.undefined {
			'undefined'
		}
		.null {
			'null'
		}
		.boolean {
			if value.as_bool() {
				'true'
			} else {
				'false'
			}
		}
		.int32 {
			value.as_i32().str()
		}
		.double {
			format_f64_value(value.as_double())
		}
		.string {
			'"${value.as_string().str()}"'
		}
		.symbol {
			value.as_symbol().descriptive_string().str()
		}
		.object {
			'[object ${value.as_object().class_name}]'
		}
		.bigint {
			value.as_bigint().to_utf16_string().str()
		}
		.accessor {
			'<accessor>'
		}
		.binding_reference { '<binding reference>' }
		.super_reference { '<super reference>' }
		.iterator_record { '<iterator record>' }
		.property_name_iterator { '<property name iterator>' }
	}
}
