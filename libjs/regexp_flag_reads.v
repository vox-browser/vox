module libjs

import os

const direct_regexp_flag_slots = os.getenv('VOX_LIBJS_DIRECT_FLAG_SLOTS') != '0'
const trace_regexp_flag_slots = os.getenv('VOX_LIBJS_TRACE_FLAG_SLOTS') == '1'

$if test {
	__global intrinsic_regexp_flags_disabled bool
	pub fn set_intrinsic_regexp_flags_for_testing(enabled bool) {
		intrinsic_regexp_flags_disabled = !enabled
	}
}

fn use_intrinsic_regexp_flags() bool {
	$if test {
		if intrinsic_regexp_flags_disabled { return false }
	}
	return true
}

// Share only the immutable spelling. Observable Get operations still run
// in order whenever a flag can be supplied by author code.
const regexp_flag_spellings = make_regexp_flag_spellings()

fn make_regexp_flag_spellings() [256]string {
	mut result := [256]string{}
	for bits in 0 .. 256 {
		mut spelling := ''
		for index, character in 'dgimsuvy' {
			if bits & (1 << index) != 0 { spelling += character.ascii_str() }
		}
		result[bits] = spelling
	}
	return result
}

// The ordinary lookup has already selected this exact getter, including any
// proxy/host lookup hooks. A branded intrinsic flag getter on a real RegExp
// reads one immutable internal slot and cannot invoke author code. Keep the
// ordinary call for incompatible receivers, prototype special cases and stack
// exhaustion, so those errors retain their native frame and realm.
fn (mut vm VM) intrinsic_regexp_flag_value(getter Value, receiver Value) ?Value {
	if !use_intrinsic_regexp_flags() || !receiver.is_object() { return none }
	object := receiver.as_object()
	regex := object.regexp_object() or { return none }
	if !getter.is_function() { return none }
	function := getter.as_function()
	if function is NativeFunction {
		flag := function.intrinsic_regexp_flag or { return none }
		if prototype := function.realm_.regexp_prototype {
			if voidptr(prototype) == voidptr(object) { return none }
		}
		if vm.did_reach_stack_space_limit() { return none }
		stack := vm.interpreter_stack()
		if stack.top_ + frame_size_in_bytes(0) > stack.limit { return none }
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.regexp_flag_getter_reads++ }
		}
		return Value.from_bool(regex.flags.has(flag))
	}
	return none
}

// Cache only where the realm installed its getters. A descriptor can be
// replaced without changing its key or position, so check both on every read.
struct RegExpFlagSlot {
	index int
	key PropertyName
	getter &Object
	accessor &Accessor
	flag RegExpFlags
}

@[heap]
struct RegExpFlagLayout {
mut:
	slots []RegExpFlagSlot
}

fn (mut layout RegExpFlagLayout) capture(prototype &Object, keys []PropertyName) {
	for i, key in keys {
		index := prototype.find_own_property(key)
		if index < 0 { return }
		value := prototype.stored_own_value(index)
		if !value.is_accessor() { return }
		accessor := value.as_accessor()
		getter := accessor.getter or { return }
		flag := regexp_flag_for_code_unit(u16('dgimsuvy'[i])) or { return }
		layout.slots << RegExpFlagSlot{index, prototype.own_key_at(index), getter, accessor, flag}
	}
}

fn (layout &RegExpFlagLayout) read(mut vm VM, object &Object) ?u8 {
	regex := object.regexp_object() or { return none }
	if object.properties.len != 1 || !object.own_key_at(0).equals(regexp_last_index_key)
		|| !object.reads_directly() || layout.slots.len != 8 { return none }
	prototype := vm.realm().regexp_prototype or { return none }
	parent := object.prototype or { return none }
	if voidptr(parent) != voidptr(prototype) || !prototype.reads_directly() { return none }
	if vm.did_reach_stack_space_limit() { return none }
	stack := vm.interpreter_stack()
	if stack.top_ + frame_size_in_bytes(0) > stack.limit { return none }
	mut bits := u8(0)
	if direct_regexp_flag_slots {
		for i, slot in layout.slots {
			if slot.index >= prototype.properties.len { return none }
			key := prototype.own_key_at(slot.index)
			// Matching the captured cell proves its type. A host can change
			// the getter or caching policy inside that same cell, so still
			// validate both before reading the internal flag.
			if key.kind != .string_key || voidptr(key.string_value) != voidptr(slot.key.string_value)
				|| prototype.stored_own_value(slot.index).bits != voidptr(slot.accessor)
				|| slot.accessor.cached_value_key != none { return none }
			getter := slot.accessor.getter or { return none }
			if voidptr(getter) != voidptr(slot.getter) { return none }
			if regex.flags.has(slot.flag) { bits |= u8(1 << i) }
		}
		if trace_regexp_flag_slots { eprintln('VOX_FLAG_SLOTS direct') }
	} else {
		for i, slot in layout.slots {
			if slot.index >= prototype.properties.len || !prototype.own_key_at(slot.index).equals(slot.key) {
				return none
			}
			value := prototype.stored_own_value(slot.index)
			if !value.is_accessor() { return none }
			accessor := value.as_accessor()
			getter := accessor.getter or { return none }
			if voidptr(getter) != voidptr(slot.getter) || accessor.cached_value_key != none { return none }
			// Getter order is dgimsuvy, while the internal bitset places v before u.
			if regex.flags.has(slot.flag) { bits |= u8(1 << i) }
		}
	}
	if mut tier := vm.native_tier {
		if tier.diagnostics { tier.activity.regexp_flag_layout_reads++ }
	}
	return bits
}
