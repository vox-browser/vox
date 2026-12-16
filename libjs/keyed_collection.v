// SPDX-License-Identifier: BSD-2-Clause
module libjs

import math
import os
import platform

const keyed_string_hint_slots = 16
const use_keyed_string_hints = os.getenv('VOX_LIBJS_KEYED_STRING_HINTS') != '0'
const use_keyed_string_query_cache = os.getenv('VOX_LIBJS_KEYED_STRING_QUERY_CACHE') != '0'
const keyed_collection_index_threshold = 8
const defer_keyed_collection_index = os.getenv('VOX_LIBJS_DEFER_KEYED_COLLECTION_INDEX') == '1'
const use_compact_keyed_collection_index = os.getenv('VOX_LIBJS_COMPACT_KEYED_COLLECTION_INDEX') != '0'

struct KeyedStringHints {
mut:
	links [keyed_string_hint_slots]int
	last_query &PrimitiveString = unsafe { nil }
	last_query_link int
}

// Runtime/Set.cpp and Map.cpp. Deleted entries retain their positions so a
// suspended iterator observes later insertions, including after clear(). The
// hash index is private: equality never invokes user conversion hooks.
struct KeyedCollectionEntry {
mut:
	key Value
	value Value
	active bool = true
	next int
}

@[heap]
pub struct KeyedCollection {
pub:
	object &Object
	is_map bool
mut:
	entries []KeyedCollectionEntry
	// Heads and links are entry indices plus one. Zero ends the chain.
	buckets map[u64]int
	compact_index KeyedCollectionIndex
	string_hints &KeyedStringHints = unsafe { nil }
	size u64
}

@[heap]
pub struct KeyedCollectionIterator {
pub:
	object &Object
	collection &KeyedCollection
	kind PropertyKind
mut:
	index int
	done bool
}

fn keyed_collection_hash(value Value) u64 {
	return match value.tag() {
		.int32, .double {
			if value.as_double() == 0 {
				u64(0)
			} else if math.is_nan(value.as_double()) {
				u64(0x7ff8000000000000)
			} else {
				math.f64_bits(value.as_double())
			}
		}
		.string { binding_lookup_hash(value.as_string().utf16) }
		.bigint {
			magnitude, sign := value.as_bigint().big_integer.bytes()
			mut hash := u64(14695981039346656037) ^ u64(sign)
			for byte in magnitude {
				hash = (hash ^ u64(byte)) * 1099511628211
			}
			hash
		}
		.boolean { u64(value.tag()) + if value.as_bool() { u64(1) } else { u64(0) } }
		.object, .symbol, .accessor { u64(value.cell()) ^ u64(value.tag()) }
		else { u64(value.tag()) }
	}
}

fn (collection &KeyedCollection) find_link(key Value, head int) (int, int) {
	mut previous := 0
	mut link := head
	for link != 0 {
		entry := &collection.entries[link - 1]
		if same_value_zero(entry.key, key) { return link, previous }
		previous = link
		link = entry.next
	}
	return 0, 0
}

@[inline]
fn (collection &KeyedCollection) uses_linear_lookup() bool {
	return defer_keyed_collection_index && collection.entries.len < keyed_collection_index_threshold
}

@[direct_array_access]
fn (collection &KeyedCollection) find_linear(key Value) int {
	for index in 0 .. collection.entries.len {
		entry := &collection.entries[index]
		if entry.active && (entry.key.bits == key.bits || same_value_zero(entry.key, key)) {
			return index + 1
		}
	}
	return 0
}

@[inline]
fn (collection &KeyedCollection) bucket_head(hash u64) int {
	return if use_compact_keyed_collection_index { collection.compact_index.get(hash) } else { collection.buckets[hash] }
}

@[inline]
fn (mut collection KeyedCollection) set_bucket_head(hash u64, head int) {
	if use_compact_keyed_collection_index {
		collection.compact_index.set(hash, head)
	} else {
		collection.buckets[hash] = head
	}
}

fn (mut collection KeyedCollection) record_index_allocation(mut vm VM) {
	if use_compact_keyed_collection_index && collection.compact_index.buckets.len == 0 {
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.compact_keyed_collection_indexes++ }
		}
	}
}

// Entry positions only grow, including across clear(). Build the index once
// at the threshold and keep it thereafter, so tombstones cannot lengthen the scan.
@[direct_array_access]
fn (mut collection KeyedCollection) index_live_entries(mut vm VM) {
	for index in 0 .. collection.entries.len {
		mut entry := &collection.entries[index]
		if !entry.active { continue }
		hash := keyed_collection_hash(entry.key)
		entry.next = collection.bucket_head(hash)
		collection.record_index_allocation(mut vm)
		collection.set_bucket_head(hash, index + 1)
	}
}

fn (collection &KeyedCollection) find(key Value) int {
	mut query := unsafe { &PrimitiveString(nil) }
	if collection.string_hints != unsafe { nil } && key.is_string() {
		// Validate the live entry, so a deleted or colliding position cannot
		// hide an equal string that reaches the usual hash lookup.
		link := collection.string_hints.links[keyed_string_hint_slot(key)]
		if link > 0 && link <= collection.entries.len {
			entry := unsafe { &KeyedCollectionEntry(collection.entries.data) + (link - 1) }
			if entry.active && entry.key.bits == key.bits { return link - 1 }
		}
		if use_keyed_string_query_cache {
			query = key.as_string()
			if voidptr(collection.string_hints.last_query) == voidptr(query) {
				return collection.string_hints.last_query_link - 1
			}
		}
	}
	if collection.uses_linear_lookup() { return collection.find_linear(key) - 1 }
	link, _ := collection.find_link(key, collection.bucket_head(keyed_collection_hash(key)))
	if link != 0 && query != unsafe { nil } {
		// Retain the matching query cell. A live entry's key and position are
		// stable until remove or clear, even if its value is replaced.
		mut hints := unsafe { &KeyedStringHints(collection.string_hints) }
		hints.last_query = query
		hints.last_query_link = link
	}
	return link - 1
}

@[inline]
fn keyed_string_hint_slot(key Value) int {
	address := u64(uint(key.cell()))
	return int(((address >> 4) ^ (address >> 12)) & (keyed_string_hint_slots - 1))
}

fn (mut collection KeyedCollection) put(mut vm VM, key Value, value Value) {
	linear := collection.uses_linear_lookup()
	mut hash := u64(0)
	mut head := 0
	mut link := 0
	if linear {
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.linear_keyed_collection_puts++ }
		}
		link = collection.find_linear(key)
	} else {
		hash = keyed_collection_hash(key)
		head = collection.bucket_head(hash)
		link, _ = collection.find_link(key, head)
	}
	if link != 0 {
		collection.entries[link - 1].value = value
		return
	}
	canonical_key := if key.is_number() && key.as_double() == 0 { Value.from_i32(0) } else { key }
	collection.entries << KeyedCollectionEntry{key: canonical_key, value: value, next: head}
	if linear {
		if collection.entries.len == keyed_collection_index_threshold {
			collection.index_live_entries(mut vm)
			if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.keyed_collection_index_builds++ }
			}
		}
	} else {
		collection.record_index_allocation(mut vm)
		collection.set_bucket_head(hash, collection.entries.len)
	}
	if use_keyed_string_hints && key.is_string() && key.as_string().length_in_utf16_code_units() >= 16 {
		if collection.string_hints == unsafe { nil } {
			persistent := platform.enter_persistent()
			collection.string_hints = &KeyedStringHints{}
			platform.leave_persistent(persistent)
		}
		collection.string_hints.links[keyed_string_hint_slot(key)] = collection.entries.len
	}
	collection.size++
}

fn (mut collection KeyedCollection) remove(key Value) bool {
	if collection.uses_linear_lookup() {
		link := collection.find_linear(key)
		if link == 0 { return false }
		collection.entries[link - 1] = KeyedCollectionEntry{active: false}
		collection.size--
		return true
	}
	hash := keyed_collection_hash(key)
	link, previous := collection.find_link(key, collection.bucket_head(hash))
	if link == 0 { return false }
	next := collection.entries[link - 1].next
	if previous != 0 {
		collection.entries[previous - 1].next = next
	} else if next != 0 {
		collection.set_bucket_head(hash, next)
	} else if use_compact_keyed_collection_index {
		collection.compact_index.delete(hash)
	} else {
		collection.buckets.delete(hash)
	}
	if collection.string_hints != unsafe { nil } && collection.string_hints.last_query_link == link {
		collection.string_hints.last_query = unsafe { nil }
		collection.string_hints.last_query_link = 0
	}
	collection.entries[link - 1] = KeyedCollectionEntry{active: false}
	collection.size--
	return true
}

fn (mut collection KeyedCollection) clear() {
	for index in 0 .. collection.entries.len { collection.entries[index] = KeyedCollectionEntry{ active: false } }
	if use_compact_keyed_collection_index {
		collection.compact_index.clear()
	} else {
		collection.buckets.clear()
	}
	if collection.string_hints != unsafe { nil } {
		collection.string_hints.last_query = unsafe { nil }
		collection.string_hints.last_query_link = 0
	}
	collection.size = 0
}

fn keyed_collection_receiver(mut vm VM, is_map bool) !&KeyedCollection {
	value := vm.this_value()
	if value.is_object() {
		if collection := value.as_object().slots.keyed_collection {
			if collection.is_map == is_map { return collection }
		}
	}
	return vm.throw_error(.type_error, 'Incompatible keyed collection receiver')
}

fn keyed_collection_for_each(mut vm VM, is_map bool) !Value {
	collection := keyed_collection_receiver(mut vm, is_map)!
	callback, this_argument := vm.argument(0), vm.argument(1)
	if !callback.is_function() { return vm.throw_error_type(.type_error, .not_a_function, callback.str()) }
	mut index := 0
	for index < collection.entries.len {
		vm.consume_execution_budget()!
		entry := collection.entries[index]
		index++
		if !entry.active { continue }
		call(mut vm, callback, this_argument, [if is_map { entry.value } else { entry.key }, entry.key, Value.from_object(collection.object)])!
	}
	return js_undefined()
}

fn create_keyed_iterator(mut vm VM, is_map bool, kind PropertyKind, prototype &Object) !Value {
	collection := keyed_collection_receiver(mut vm, is_map)!
	mut object := Object.create(vm.realm(), prototype)
	object.mut_slots().keyed_iterator = &KeyedCollectionIterator{ object: object, collection: collection, kind: kind }
	return Value.from_object(object)
}

fn install_keyed_iterator_next(mut vm VM, realm &Realm, mut prototype Object, is_map bool) {
	step := fn [is_map] (mut vm VM) !IteratorStepValue {
		return keyed_iterator_step(mut vm, is_map)
	}
	mut next := NativeFunction.create(mut vm, realm, realm.function_prototype,
		fn [step] (mut vm VM) !Value {
		result := step(mut vm)!
		return Value.from_object(create_iterator_result_object(vm.realm(), result.value,
			result.done, vm.realm().object_prototype))
	}, 0, iterator_next_key, none)
	next.iterator_step = step
	next.intrinsic_keyed_next = true
	next.keyed_next_is_map = is_map
	prototype.define_direct_property(iterator_next_key, Value.from_object(next.object),
		attribute_writable | attribute_configurable)
}

fn keyed_iterator_step(mut vm VM, is_map bool) !IteratorStepValue {
	value := vm.this_value()
	if !value.is_object() { return vm.throw_error(.type_error, 'Incompatible collection iterator receiver') }
	mut iterator := value.as_object().slots.keyed_iterator or { return vm.throw_error(.type_error, 'Incompatible collection iterator receiver') }
	if iterator.collection.is_map != is_map { return vm.throw_error(.type_error, 'Incompatible collection iterator receiver') }
	if !iterator.done {
		for iterator.index < iterator.collection.entries.len {
			vm.consume_execution_budget()!
			entry := iterator.collection.entries[iterator.index]
			iterator.index++
			if !entry.active { continue }
			mut yielded := if iterator.kind == .key || !is_map { entry.key } else { entry.value }
			if iterator.kind == .key_and_value {
				yielded = Value.from_object(ArrayObject.create_from(mut vm, vm.realm(), [entry.key, if is_map { entry.value } else { entry.key }], vm.realm().array_prototype_record())!.object)
			}
			return IteratorStepValue{value: yielded}
		}
		iterator.done = true
	}
	return IteratorStepValue{done: true, value: js_undefined()}
}

const keyed_iterator_without_frame = os.getenv('VOX_LIBJS_KEYED_ITERATOR_WITHOUT_FRAME') != '0'

// Only the intrinsic selected by GetIterator can take this path. A live key
// or value needs no realm-specific allocation. Leave pairs, deleted slots
// and potential exceptions to the framed step without moving the cursor.
fn (mut record IteratorRecord) step_keyed_without_frame(mut vm VM, is_map bool) ?IteratorStepValue {
	mut iterator := record.iterator.slots.keyed_iterator or { return none }
	if iterator.collection.is_map != is_map || iterator.kind == .key_and_value
		|| !vm.has_space_for_iterator_frame() { return none }
	if iterator.done || iterator.index >= iterator.collection.entries.len {
		iterator.done = true
		return IteratorStepValue{done: true, value: js_undefined()}
	}
	entry := iterator.collection.entries[iterator.index]
	if !entry.active || (vm.instruction_budget_active && vm.instruction_budget == 0) { return none }
	vm.consume_execution_budget() or { return none }
	iterator.index++
	return IteratorStepValue{value: if is_map && iterator.kind == .value { entry.value } else { entry.key }}
}
