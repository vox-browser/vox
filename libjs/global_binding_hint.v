module libjs

import os

// VOX_LIBJS_KEEP_GLOBAL_HINT_LOOKUP_KEYS=1 stores the lookup key in global
// binding hints instead of the object's own key.
const keep_global_hint_lookup_keys = os.getenv('VOX_LIBJS_KEEP_GLOBAL_HINT_LOOKUP_KEYS') == '1'

// Successful own-data reads only. The ordered live property array remains
// authoritative; neither a value nor absence is cached. A borrowed name address
// selects a slot but is never dereferenced after the call: owned UTF-16 content
// is checked as well, so reused/mutated input storage cannot create a false hit.
const global_binding_hint_slots = 256

struct GlobalBindingHint {
	object &Object = unsafe { nil }
	owner &PrimitiveString = unsafe { nil }
	key PropertyName
	index int
}

$if test {
	__global global_binding_hints_disabled bool
	pub fn set_global_binding_hints_for_testing(enabled bool) { global_binding_hints_disabled = !enabled }
}

@[inline]
fn use_global_binding_hints() bool {
	$if test { if global_binding_hints_disabled { return false } }
	return true
}

fn global_binding_hint_slot(object &Object, name Utf16String) int {
	return int(((u64(uint(object)) >> 4) ^ (u64(uint(name.as_slice().data)) >> 4)) & (global_binding_hint_slots - 1))
}

// Called only after the lexical shadowing and exotic-object guards. A cache
// hit still checks the current key and value, including accessor replacements.
fn (mut vm VM) live_global_data_binding(object &Object, name Utf16String) ?Value {
	eligible := use_global_binding_hints() && name.len() <= 64
	mut slot := 0
	if eligible {
		slot = global_binding_hint_slot(object, name)
		if vm.global_binding_hints.len != 0 {
			hint := vm.global_binding_hints[slot]
			if voidptr(hint.object) == voidptr(object) && hint.owner != unsafe { nil }
				&& utf16_equals(hint.owner.utf16.as_slice(), name.as_slice())
				&& hint.index >= 0 && hint.index < object.properties.len
				&& object.own_key_at(hint.index).equals(hint.key) {
				value := object.own_property_value(hint.index)
				if value.is_accessor() { return none }
				if mut tier := vm.native_tier { if tier.diagnostics { tier.activity.global_binding_hint_hits++ } }
				return value
			}
		}
	}
	key := vm.binding_property_key(name)
	index := object.find_own_property(key)
	if index < 0 { return none }
	value := object.own_property_value(index)
	if value.is_accessor() { return none }
	if eligible {
		if vm.global_binding_hints.len == 0 {
			vm.global_binding_hints = []GlobalBindingHint{len: global_binding_hint_slots}
		}
		owner := vm.create_fly_string(name)
		// Keep the object's own key: a later hit then compares it with
		// itself by identity instead of by content.
		stored := if keep_global_hint_lookup_keys { key } else { object.own_key_at(index) }
		vm.global_binding_hints[slot] = GlobalBindingHint{object: object, owner: owner, key: stored, index: index}
	}
	return value
}
