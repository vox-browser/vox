// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const direct_for_in_own_keys = os.getenv('VOX_LIBJS_DIRECT_FOR_IN_OWN_KEYS') != '0'

// EnumerateObjectProperties / CreateForInIterator. Snapshot each level's keys
// when reaching it. Breaking a loop must not run later Proxy traps or getters.
// An interpreter-private register cell, like IteratorRecord; for-in never
// exposes the iterator to script.
@[heap]
pub struct PropertyNameIterator {
	value_tag ValueTag = .property_name_iterator
pub:
	target &Object
mut:
	current ?&Object
	properties []PropertyName
	next_property int
	keys_loaded bool
	// Names already reached on this or a nearer prototype, linear while small.
	visited []PropertyName
	large ?&PropertyNameVisitedMaps
	visited_objects []voidptr
	// While every later prototype is plain storage without enumerable string
	// keys, a level marks its processed positions instead of recording names.
	// A later non-empty level (a prototype changed mid-loop) backfills them.
	defer_names    bool
	processed_mask u64
	deferred       bool
	deferred_keys  []PropertyName
	deferred_mask  u64
}

// Ordinary prototypes cannot form a cycle; only exotic chains can.
fn for_in_chain_is_exhausted(start ?&Object) bool {
	mut current := start
	for {
		holder := current or { return true }
		if !holder.is_plain_ordinary_storage() { return false }
		for index in 0 .. holder.properties.len {
			property := holder.own_property_at(index)
			if property.enumerable && !property.key.is_symbol() { return false }
		}
		current = holder.prototype
	}
	return true
}

// Hashed visited names for long chains or wide objects.
struct PropertyNameVisitedMaps {
mut:
	names     map[u64]PropertyName
	colliding map[string]bool
}

const property_name_iterator_linear_limit = 32

fn (iterator &PropertyNameIterator) was_visited(key PropertyName) bool {
	if maps := iterator.large {
		if prior := maps.names[property_lookup_hash(key)] {
			if prior.equals(key) { return true }
			// Use the exact encoding only for distinct names with the same hash.
			return maps.colliding[property_name_identity(key)]
		}
		return false
	}
	for name in iterator.visited {
		if name.equals(key) { return true }
	}
	return false
}

fn (mut iterator PropertyNameIterator) record_visited(key PropertyName) {
	if iterator.large == none {
		if iterator.visited.len < property_name_iterator_linear_limit {
			iterator.visited << key
			return
		}
		mut created := &PropertyNameVisitedMaps{}
		for name in iterator.visited { created.add(name) }
		iterator.visited = []PropertyName{}
		iterator.large = created
	}
	mut maps := iterator.large or { return }
	maps.add(key)
}

fn (mut maps PropertyNameVisitedMaps) add(key PropertyName) {
	hash := property_lookup_hash(key)
	if prior := maps.names[hash] {
		if !prior.equals(key) { maps.colliding[property_name_identity(key)] = true }
		return
	}
	maps.names[hash] = key
}

fn create_property_name_iterator(mut vm VM, value Value) !&PropertyNameIterator {
	target := value.to_object_with_prototypes(mut vm, realm_primitive_prototypes())!
	return &PropertyNameIterator{target: target, current: target}
}

// The snapshot and live storage often have the same order. Numeric sorting,
// deleted keys and reinsertions can move the key, so check the live entry.
@[inline]
fn (holder &Object) for_in_own_property_index(key PropertyName, position int) int {
	if position < holder.properties.len && holder.own_key_at(position).equals(key) {
		return position
	}
	return holder.find_own_property(key)
}

@[inline]
fn (holder &Object) for_in_own_property_enumerable(index int) bool {
	shape := holder.property_shape
	if shape != unsafe { nil } {
		return shape.metadata[index].attributes & attribute_enumerable != 0
	}
	return holder.properties.at[OwnProperty](index).enumerable
}

fn (mut iterator PropertyNameIterator) next(mut vm VM) !IteratorStepValue {
	for {
		holder := iterator.current or { break }
		vm.consume_execution_budget()!
		if !iterator.keys_loaded {
			if for_in_chain_is_exhausted(holder) { iterator.current = none; break }
			if iterator.deferred {
				for index, key in iterator.deferred_keys {
					if index < 64 && iterator.deferred_mask & (u64(1) << index) != 0 { iterator.record_visited(key) }
				}
				iterator.deferred = false
				iterator.deferred_keys = []PropertyName{}
			}
			if !holder.is_plain_ordinary_storage() {
				if voidptr(holder) in iterator.visited_objects { iterator.current = none; break }
				iterator.visited_objects << voidptr(holder)
			}
			iterator.properties = holder.own_property_keys_checked(mut vm)!
			iterator.next_property = 0
			iterator.keys_loaded = true
			iterator.defer_names = holder.is_plain_ordinary_storage() && iterator.properties.len <= 64
				&& for_in_chain_is_exhausted(holder.prototype)
			iterator.processed_mask = 0
			if !iterator.defer_names && iterator.large == none && iterator.visited.cap == 0 {
				iterator.visited = []PropertyName{cap: if iterator.properties.len + 16 < property_name_iterator_linear_limit { iterator.properties.len + 16 } else { property_name_iterator_linear_limit }}
			}
		}
		// Ordinary storage needs only presence and the live enumerable bit.
		// Exotic holders must still run their checked GetOwnProperty.
		direct := direct_for_in_own_keys && holder.array_object == none
			&& voidptr(holder.exotic_slots) == voidptr(empty_exotic_object_slots)
		for iterator.next_property < iterator.properties.len {
			vm.consume_execution_budget()!
			position := iterator.next_property
			key := iterator.properties[position]
			iterator.next_property = position + 1
			if key.is_symbol() || iterator.was_visited(key) { continue }
			enumerable := if direct {
				index := holder.for_in_own_property_index(key, position)
				if index < 0 { continue }
				if mut tier := vm.native_tier {
					if tier.diagnostics { tier.activity.direct_for_in_own_keys++ }
				}
				holder.for_in_own_property_enumerable(index)
			} else {
				descriptor := holder.get_own_property_checked(mut vm, key)!.descriptor or { continue }
				descriptor.enumerable or { false }
			}
			if iterator.defer_names {
				iterator.processed_mask |= u64(1) << position
			} else {
				iterator.record_visited(key)
			}
			if enumerable { return IteratorStepValue{value: key.to_value(mut vm)} }
		}
		if iterator.defer_names {
			iterator.deferred = true
			iterator.deferred_keys = iterator.properties
			iterator.deferred_mask = iterator.processed_mask
		}
		iterator.current = holder.get_prototype_of_checked(mut vm)!.prototype
		iterator.keys_loaded = false
		if !iterator.deferred { iterator.properties = []PropertyName{} }
	}
	return IteratorStepValue{done: true, value: js_undefined()}
}
