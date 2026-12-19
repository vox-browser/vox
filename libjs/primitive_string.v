module libjs

import math
import os
import sync.stdatomic

// Translated from LibJS/Runtime/PrimitiveString.{h,cpp}: the string cell and the
// VM-owned creation caches. Rope and substring representations are not translated;
// every string stores its UTF-16 code units directly.

@[heap]
pub struct PrimitiveString {
	value_tag ValueTag = .string
	may_grow_tail bool
mut:
	// A flat result can start one growing branch. Other uses of that same
	// prefix still get an exact-size allocation.
	tail_claimed stdatomic.AtomicVal[u32]
pub:
	utf16 Utf16String
}

pub fn (primitive &PrimitiveString) is_empty() bool {
	return primitive.utf16.is_empty()
}

pub fn (primitive &PrimitiveString) utf16_string() Utf16String {
	return primitive.utf16
}

pub fn (primitive &PrimitiveString) length_in_utf16_code_units() int {
	return primitive.utf16.len()
}

pub fn (primitive &PrimitiveString) str() string {
	return primitive.utf16.str()
}

// Runtime/PrimitiveString.cpp::get. Its IgnoreNumericRoundtrip mode accepts
// only PropertyKey's canonical index representation for virtual characters.
pub fn (primitive &PrimitiveString) get_own_property(mut vm VM, key PropertyName) ?Value {
	if key.is_symbol() { return none }
	if key.is_length_property() {
		return Value.from_f64(f64(primitive.utf16.len()))
	}
	if !key.is_number() || u64(key.number) >= u64(primitive.utf16.len()) { return none }
	return Value.from_string(vm.create_single_code_unit_string(primitive.utf16.as_slice()[int(key.number)]))
}

pub const fly_string_cache_size = 1024
pub const numeric_string_cache_size = 1000
pub const large_numeric_string_cache_size = 1024
pub const string_to_atom_cache_size = 2
const fuse_short_ascii_fly_scan = os.getenv('VOX_LIBJS_FUSE_SHORT_ASCII_FLY_SCAN') != '0'
const append_short_string_tails = os.getenv('VOX_LIBJS_APPEND_SHORT_STRING_TAILS') != '0'

const direct_utf16_storage = os.getenv('VOX_LIBJS_DIRECT_UTF16_STORAGE') != '0'
const trace_utf16_storage = os.getenv('VOX_LIBJS_TRACE_UTF16_STORAGE') == '1'

pub fn utf16_string(text string) Utf16String {
	if !direct_utf16_storage { return Utf16String.from_units(utf16(text)) }
	if text.len == 0 { return Utf16String{} }
	// The immutable string needs only the units, without a growable array
	// header. Keep the writable view local until decoding has finished.
	buffer := Utf16String{units: alloc_utf16_units(text.len), count: text.len}
	mut units := buffer.as_slice()
	count := decode_utf16_into(text, mut units)
	if count < 0 { return Utf16String.from_units(utf16_from_runes(text)) }
	if trace_utf16_storage { report_direct_utf16_storage() }
	return Utf16String{units: buffer.units, count: count}
}

fn has_short_ascii_storage(text Utf16String) bool {
	return text.has_short_ascii_storage()
}

@[inline]
fn fly_string_hash_code_unit(hash u32, unit u16) u32 {
	low := (hash ^ u32(unit & 0xff)) * u32(16777619)
	return (low ^ u32(unit >> 8)) * u32(16777619)
}

// Upstream hashes the fly string identity; content hashing gives the same cache
// behavior for equal strings.
fn fly_string_cache_hash(text Utf16String) u32 {
	mut hash := u32(2166136261)
	for code_unit in text.as_slice() {
		hash = fly_string_hash_code_unit(hash, code_unit)
	}
	return hash
}

// Ordinary short strings can check ASCII storage and compute the same
// cache slot together. Explicit IPC and unchecked byte storage keep their
// own eligibility rules, including ASCII bytes with non-ASCII projections.
@[inline]
fn short_ascii_fly_slot(text Utf16String) int {
	mut hash := u32(2166136261)
	for index in 0 .. text.count {
		unit := unsafe { text.units[index] }
		if unit >= 0x80 { return -1 }
		hash = fly_string_hash_code_unit(hash, unit)
	}
	return int(hash & u32(fly_string_cache_size - 1))
}

fn (mut vm VM) create_single_code_unit_string(unit u16) &PrimitiveString {
	if unit < 0x80 { return vm.single_ascii_character_string(u8(unit)) }
	if unit > 0xff { return new_single_code_unit_string(unit) }
	// Reuse the bounded fly string table for Latin-1 bytes. Other UTF-16
	// units can be created without filling the table with uncommon values.
	index := int(fly_string_hash_code_unit(2166136261, unit) & u32(fly_string_cache_size - 1))
	if cached := vm.fly_string_cache[index] {
		if cached.utf16.len() == 1 && cached.utf16.as_slice()[0] == unit { return cached }
	}
	result := new_single_code_unit_string(unit)
	vm.fly_string_cache[index] = result
	return result
}

fn new_single_code_unit_string(unit u16) &PrimitiveString {
	// The code-unit pointer is interior to the cell, as for long concatenations.
	header := int(sizeof(PrimitiveString))
	return unsafe {
		cell := &PrimitiveString(malloc_noscan(header + int(sizeof(u16))))
		units := &u16(&u8(cell) + header)
		*units = unit
		*cell = PrimitiveString{utf16: Utf16String{units: units, count: 1}}
		cell
	}
}

// PrimitiveString::create(VM&, Utf16String const&)
pub fn (mut vm VM) create_string(text Utf16String) &PrimitiveString {
	if text.is_empty() {
		return vm.empty_string()
	}
	if text.len() == 1 {
		code_unit := text.as_slice()[0]
		if code_unit < 0x80 {
			return vm.single_ascii_character_string(u8(code_unit))
		}
	}
	if fuse_short_ascii_fly_scan && text.storage_ == unsafe { nil } {
		if text.count <= max_short_primitive_string_units {
			slot := short_ascii_fly_slot(text)
			if slot >= 0 { return vm.cache_short_ascii_fly_string(text, slot, false) }
		}
	} else if has_short_ascii_storage(text) {
		return vm.create_fly_string(text)
	}
	return &PrimitiveString{
		utf16: text.clone()
	}
}

// The string-concatenation step of ApplyStringOrNumericBinaryOperator. An
// empty side leaves the other string's value; otherwise the code units are
// copied once into exactly sized storage that the new string owns.
fn (mut vm VM) concatenate_strings(left &PrimitiveString, right &PrimitiveString) &PrimitiveString {
	if right.is_empty() && left.utf16.has_plain_code_units() { return left }
	if left.is_empty() && right.utf16.has_plain_code_units() { return right }
	return vm.concatenate_string_units(left, right)
}

fn (mut vm VM) concatenate_string_units(prefix &PrimitiveString, suffix &PrimitiveString) &PrimitiveString {
	left, right := prefix.utf16, suffix.utf16
	right_length := right.len()
	count := left.len() + right_length
	if count == 0 { return vm.empty_string() }
	if left.len() >= string_append_min_length && (right_length == 1 || (append_short_string_tails
		&& right_length > 1 && (right_length <= string_append_max_tail_length
		|| (prefix.has_append_tail() && right_length <= left.len())) && prefix.claim_short_tail())) {
		if result := append_string_tail(left, right) {
			if right_length > 1 {
				if mut tier := vm.native_tier {
					if tier.diagnostics {
						tier.activity.short_string_appends++
						if voidptr(left.units) == voidptr(result.utf16.units) {
							tier.activity.reused_short_string_appends++
						}
					}
				}
			}
			return result
		}
	}
	mut cell := unsafe { &PrimitiveString(nil) }
	units := if count > max_short_primitive_string_units {
		// The cell has no external references. Its interior pointer also keeps
		// the allocation alive when a caller keeps only the UTF-16 span.
		header := int(sizeof(PrimitiveString))
		cell = unsafe { &PrimitiveString(malloc_noscan(header + count * int(sizeof(u16)))) }
		unsafe { &u16(&u8(cell) + header) }
	} else {
		alloc_utf16_units(count)
	}
	unsafe {
		if !left.is_empty() { vmemcpy(units, left.units, left.len() * int(sizeof(u16))) }
		if !right.is_empty() { vmemcpy(units + left.len(), right.units, right.len() * int(sizeof(u16))) }
	}
	text := Utf16String{units: units, count: count}
	if cell == unsafe { nil } { return vm.adopt_string(text) }
	unsafe { *cell = PrimitiveString{utf16: text, may_grow_tail: append_short_string_tails} }
	return cell
}

pub fn (mut vm VM) create_string_from_str(text string) &PrimitiveString {
	return vm.create_cached_utf8_string(text)
}

// PrimitiveString::create(VM&, Utf16FlyString const&)
pub fn (mut vm VM) create_fly_string(text Utf16String) &PrimitiveString {
	if text.is_empty() {
		return vm.empty_string()
	}
	if text.len() == 1 {
		code_unit := text.as_slice()[0]
		if code_unit < 0x80 {
			return vm.single_ascii_character_string(u8(code_unit))
		}
	}
	return vm.cache_fly_string(text, int(fly_string_cache_hash(text) & u32(fly_string_cache_size - 1)), false)
}

// Decimal digits of an integer, written back to front into exactly sized
// storage that the string adopts. (V moves a fixed array whose element
// address is taken to the heap, so a stack buffer would cost more.)
fn (mut vm VM) create_decimal_integer_string(magnitude u64, negative bool) &PrimitiveString {
	mut count := if negative { 2 } else { 1 }
	for rest := magnitude / 10; rest > 0; rest /= 10 { count++ }
	units := alloc_utf16_units(count)
	mut position := count
	mut rest := magnitude
	for {
		position--
		unsafe { units[position] = u16(`0`) + u16(rest % 10) }
		rest /= 10
		if rest == 0 { break }
	}
	if negative { unsafe { units[0] = u16(`-`) } }
	return vm.adopt_fly_string(Utf16String{units: units, count: count})
}

// create_string() and create_fly_string() for code units that the caller
// allocated for this string alone: a new string keeps them instead of a copy.
fn (mut vm VM) adopt_string(text Utf16String) &PrimitiveString {
	if text.is_empty() { return vm.empty_string() }
	if text.len() == 1 && text.as_slice()[0] < 0x80 { return vm.single_ascii_character_string(u8(text.as_slice()[0])) }
	if fuse_short_ascii_fly_scan && text.storage_ == unsafe { nil } {
		if text.count <= max_short_primitive_string_units {
			slot := short_ascii_fly_slot(text)
			if slot >= 0 { return vm.cache_short_ascii_fly_string(text, slot, true) }
		}
	} else if has_short_ascii_storage(text) {
		return vm.adopt_fly_string(text)
	}
	return &PrimitiveString{utf16: text}
}

fn (mut vm VM) adopt_fly_string(text Utf16String) &PrimitiveString {
	if text.is_empty() { return vm.empty_string() }
	if text.len() == 1 && text.as_slice()[0] < 0x80 { return vm.single_ascii_character_string(u8(text.as_slice()[0])) }
	return vm.cache_fly_string(text, int(fly_string_cache_hash(text) & u32(fly_string_cache_size - 1)), true)
}

@[inline]
fn (mut vm VM) cache_short_ascii_fly_string(text Utf16String, cache_index int, adopt bool) &PrimitiveString {
	if mut tier := vm.native_tier {
		if tier.diagnostics { tier.activity.fused_short_ascii_fly_scans++ }
	}
	return vm.cache_fly_string(text, cache_index, adopt)
}

@[inline]
fn (mut vm VM) cache_fly_string(text Utf16String, cache_index int, adopt bool) &PrimitiveString {
	if cached := vm.fly_string_cache[cache_index] {
		if cached.utf16 == text { return cached }
	}
	new_string := &PrimitiveString{utf16: if adopt { text } else { text.clone() }}
	vm.fly_string_cache[cache_index] = new_string
	return new_string
}

// Number::toString for integral values below 2^53 in magnitude. -0 is "0".
fn (mut vm VM) create_integral_number_string(number f64) ?&PrimitiveString {
	if number != math.trunc(number) || math.abs(number) >= 9007199254740992.0 { return none }
	if number >= 0 { return vm.create_string_from_unsigned_integer(u64(number)) }
	return vm.create_decimal_integer_string(u64(-number), true)
}

// PrimitiveString::create_from_unsigned_integer(VM&, u64)
pub fn (mut vm VM) create_string_from_unsigned_integer(number u64) &PrimitiveString {
	if number < u64(numeric_string_cache_size) {
		if cached := vm.numeric_string_cache[int(number)] {
			return cached
		}
		new_string := vm.create_decimal_integer_string(number, false)
		vm.numeric_string_cache[int(number)] = new_string
		return new_string
	}
	cache_index := int(number & u64(large_numeric_string_cache_size - 1))
	entry := vm.large_numeric_string_cache[cache_index]
	if cached := entry.string {
		if entry.number == number {
			return cached
		}
	}
	new_string := vm.create_decimal_integer_string(number, false)
	vm.large_numeric_string_cache[cache_index] = NumericStringCacheEntry{
		number: number
		string: new_string
	}
	return new_string
}
