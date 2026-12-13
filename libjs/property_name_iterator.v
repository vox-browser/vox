// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const direct_for_in_own_keys = os.getenv('VOX_LIBJS_DIRECT_FOR_IN_OWN_KEYS') != '0'
const borrow_for_in_shape_keys = os.getenv('VOX_LIBJS_BORROW_FOR_IN_SHAPE_KEYS') != '0'

// Ordinary string-only shapes already have the required creation order.
// The iterator owns the old shape even after the object changes layout.
struct ForInKeySnapshot {
	shape &PropertyShape = unsafe { nil }
	keys []PropertyName
}

@[inline]
fn (snapshot &ForInKeySnapshot) len() int {
	return if snapshot.shape != unsafe { nil } { snapshot.shape.metadata.len } else { snapshot.keys.len }
}

@[inline]
fn (snapshot &ForInKeySnapshot) key_at(index int) PropertyName {
	if snapshot.shape == unsafe { nil } { return snapshot.keys[index] }
	return unsafe { (&PropertyMetadata(snapshot.shape.metadata.data))[index].key }
}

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
	properties ForInKeySnapshot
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
	deferred_keys  ForInKeySnapshot
	deferred_mask  u64
}

// Ordinary prototypes cannot form a cycle; only exotic chains can.
fn for_in_chain_is_exhausted(start ?&Object) bool {
	mut current := start
	for {
		holder := current or { return true }
		if !holder.is_plain_ordinary_storage() { return false }
		shape := holder.property_shape
		if borrow_for_in_shape_keys && shape != unsafe { nil } && !shape.dense_array {
			if shape.has_enumerable_names { return false }
		} else {
			for index in 0 .. holder.properties.len {
				property := holder.own_property_at(index)
				if property.enumerable && !property.key.is_symbol() { return false }
			}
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

fn (holder &Object) snapshot_for_in_keys(mut vm VM) !ForInKeySnapshot {
	shape := holder.property_shape
	if borrow_for_in_shape_keys && shape != unsafe { nil } && !shape.dense_array
		&& !shape.has_non_string_keys && holder.is_plain_ordinary_storage() {
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.borrowed_for_in_shape_snapshots++ }
		}
		return ForInKeySnapshot{shape: shape}
	}
	return ForInKeySnapshot{keys: holder.own_property_keys_checked(mut vm)!}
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
				for index in 0 .. iterator.deferred_keys.len() {
					if index < 64 && iterator.deferred_mask & (u64(1) << index) != 0 {
						iterator.record_visited(iterator.deferred_keys.key_at(index))
					}
				}
				iterator.deferred = false
				iterator.deferred_keys = ForInKeySnapshot{}
			}
			if !holder.is_plain_ordinary_storage() {
				if voidptr(holder) in iterator.visited_objects { iterator.current = none; break }
				iterator.visited_objects << voidptr(holder)
			}
			iterator.properties = holder.snapshot_for_in_keys(mut vm)!
			iterator.next_property = 0
			iterator.keys_loaded = true
			iterator.defer_names = holder.is_plain_ordinary_storage() && iterator.properties.len() <= 64
				&& for_in_chain_is_exhausted(holder.prototype)
			iterator.processed_mask = 0
			if !iterator.defer_names && iterator.large == none && iterator.visited.cap == 0 {
				iterator.visited = []PropertyName{cap: if iterator.properties.len() + 16 < property_name_iterator_linear_limit { iterator.properties.len() + 16 } else { property_name_iterator_linear_limit }}
			}
		}
		// Ordinary storage needs only presence and the live enumerable bit.
		// Exotic holders must still run their checked GetOwnProperty.
		direct := direct_for_in_own_keys && holder.array_object == none
			&& voidptr(holder.exotic_slots) == voidptr(empty_exotic_object_slots)
		key_count := iterator.properties.len()
		for iterator.next_property < key_count {
			vm.consume_execution_budget()!
			position := iterator.next_property
			key := iterator.properties.key_at(position)
			iterator.next_property = position + 1
			if key.is_symbol() || iterator.was_visited(key) { continue }
			enumerable := if direct {
				snapshot_shape := iterator.properties.shape
				index := if snapshot_shape != unsafe { nil } && voidptr(snapshot_shape) == voidptr(holder.property_shape) {
					position
				} else { holder.for_in_own_property_index(key, position) }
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
		iterator.properties = ForInKeySnapshot{}
	}
	return IteratorStepValue{done: true, value: js_undefined()}
}

// PropertyNameIteratorNext for a native slow step, as execute_instruction
// performs it: an exhausted iterator jumps to the loop exit, otherwise the
// key reaches the destination register.
fn (mut vm VM) execute_property_name_iterator_next(mut frame ExecutionContext, instruction &Instruction, input u32, destination u32) !u32 {
	value := frame.checked_dispatch_value(input)!
	if value.is_special_empty_value() {
		return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand')
	}
	if value.tag() != .property_name_iterator { return vm.throw_error(.internal_error, 'Invalid property-name iterator') }
	next := frame.program_counter + 1
	mut iterator := unsafe { &PropertyNameIterator(value.cell()) }
	step := iterator.next(mut vm)!
	if step.done { return instruction.target }
	frame.store_dispatch_value(destination, step.value)!
	return next
}
