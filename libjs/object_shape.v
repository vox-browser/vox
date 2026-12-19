module libjs

import os
import platform

// Compact ordinary objects share their insertion-ordered keys and attributes.
// The offset in the shape is the offset in the object's packed value array.
struct PropertyMetadata {
	key PropertyName
	attributes u8
}

const shape_property_limit = 16
const shape_key_length_limit = 128
// Without a collector the transitions never die and the cache never sweeps,
// so a page that has reached the limit keeps every later layout in
// dictionary storage (an OwnProperty per property instead of a Value).
const shape_transition_limit = if os.getenv('VOX_LIBJS_SMALL_SHAPE_CACHE') == '1' { 2048 } else { 16384 }
const copy_shape_metadata = os.getenv('VOX_LIBJS_SMALL_SHAPE_CACHE') == '1'
const reuse_shape_append = os.getenv('VOX_LIBJS_REUSE_SHAPE_APPEND') != '0'
const reuse_two_shape_appends = os.getenv('VOX_LIBJS_REUSE_TWO_SHAPE_APPENDS') == '1'
const pack_shape_attributes = os.getenv('VOX_SHAPE_PACKED_ATTRIBUTES') != '0'
const trace_packed_shape_attributes = os.getenv('VOX_SHAPE_ATTRIBUTE_DIAGNOSTICS') == '1'
const shape_diagnostics = os.getenv('VOX_LIBJS_NATIVE_DIAGNOSTICS') == '1'
const shape_accessor = u8(8)
const shape_hash_seed = u64(14695981039346656037)
const shape_hash_prime = u64(1099511628211)

@[heap]
struct PropertyShape {
	cache &PropertyShapeCache
	metadata []PropertyMetadata
	// When attributes are packed separately, the rolling hash covers only keys.
	hash u64 = shape_hash_seed
	dense_array bool
	has_non_string_keys bool
	has_enumerable_names bool
	string_key_filter u64
	// Sixteen four-bit property offsets, indexed by the low bits of the bucket.
	string_key_positions u64
	string_key_collisions u16
	packed_attributes u64
mut:
	// A child appended its key in this shape's metadata buffer.
	extended bool
	many_appends bool
	last_append WeakCellReference
	previous_append WeakCellReference
}

@[heap]
struct PropertyShapeCache {
	arena voidptr
mut:
	transitions map[u64]WeakCellReference
	swept_epoch u64
	append_hits u64
	previous_append_hits u64
	filtered_string_lookups u64
	indexed_string_lookups u64
}

fn new_empty_property_shape() &PropertyShape {
	return &PropertyShape{
		cache: &PropertyShapeCache{arena: voidptr(platform.current_retained_allocation_owner())}
	}
}

@[inline]
fn (shape &PropertyShape) uses_current_allocation_owner() bool {
	return !platform.transient_arena_entered()
		&& shape.cache.arena == voidptr(platform.current_retained_allocation_owner())
}

pub fn (realm &Realm) shape_append_hits() u64 {
	if realm.empty_property_shape == unsafe { nil } { return 0 }
	return realm.empty_property_shape.cache.append_hits
}

pub fn (realm &Realm) shape_previous_append_hits() u64 {
	if realm.empty_property_shape == unsafe { nil } { return 0 }
	return realm.empty_property_shape.cache.previous_append_hits
}

pub fn (realm &Realm) shape_filtered_string_lookups() u64 {
	if realm.empty_property_shape == unsafe { nil } { return 0 }
	return realm.empty_property_shape.cache.filtered_string_lookups
}

pub fn (realm &Realm) shape_indexed_string_lookups() u64 {
	if realm.empty_property_shape == unsafe { nil } { return 0 }
	return realm.empty_property_shape.cache.indexed_string_lookups
}

// The cache owns no live shapes or symbol keys. A live object owns its
// metadata, while a non-collecting build reuses the same bounded cache.
// A collision simply leaves the new object in dictionary storage.
fn (shape &PropertyShape) transition(offset int, metadata PropertyMetadata) ?&PropertyShape {
	adding := offset == shape.metadata.len
	if (adding && shape.metadata.len >= shape_property_limit) || !shape.uses_current_allocation_owner() {
		return none
	}
	key := metadata.key
	if adding && key.is_string() && key.as_string().len() > shape_key_length_limit { return none }
	mut cache := shape.cache
	if adding && reuse_shape_append {
		candidate := matching_shape_append(shape.last_append.cell(), offset, metadata)
		if candidate != unsafe { nil } {
			if shape_diagnostics { cache.append_hits++ }
			return candidate
		}
		if reuse_two_shape_appends && !shape.many_appends {
			previous := shape.previous_append
			cell := previous.cell()
			alternate := matching_shape_append(cell, offset, metadata)
			if alternate != unsafe { nil } {
				shape.remember_append(previous)
				if shape_diagnostics {
					cache.append_hits++
					cache.previous_append_hits++
				}
				return alternate
			}
			if cell != unsafe { nil } {
				// A third layout would keep evicting an append hint. Keep
				// the ordinary single hint and use the full cache on misses.
				mut parent := unsafe { &PropertyShape(shape) }
				parent.many_appends = true
				parent.previous_append = WeakCellReference{}
			}
		}
	}
	// Hash the full layout rather than a parent pointer. A prefix can be
	// collected, and different descriptor changes can reach the same layout.
	mut count := shape.metadata.len
	mut hash := shape.hash
	mut stored_hash := shape.hash
	mut packed_attributes := shape.packed_attributes
	mut has_enumerable_names := false
	if pack_shape_attributes {
		if adding {
			count++
			stored_hash = (stored_hash ^ property_lookup_hash(key)) * shape_hash_prime
		} else if trace_packed_shape_attributes {
			eprintln('Vox LibJS shape: packed attribute update')
		}
		// Shapes hold at most sixteen keys and only the three descriptor
		// bits and the accessor bit. A replacement keeps its original key.
		shift := offset * 4
		packed_attributes = (packed_attributes & ~(u64(15) << shift))
			| (u64(metadata.attributes) << shift)
		hash = (stored_hash ^ packed_attributes) * shape_hash_prime
		if borrow_for_in_shape_keys {
			named_enumerable := metadata.has_enumerable_name()
			has_enumerable_names = shape.has_enumerable_names || named_enumerable
			if !adding && !named_enumerable && shape.metadata[offset].has_enumerable_name() {
				has_enumerable_names = false
				for index, entry in shape.metadata {
					if index != offset && entry.has_enumerable_name() {
						has_enumerable_names = true
						break
					}
				}
			}
		}
	} else if adding {
		count++
		hash = property_metadata_hash(hash, metadata)
		stored_hash = hash
		has_enumerable_names = borrow_for_in_shape_keys
			&& (shape.has_enumerable_names || metadata.has_enumerable_name())
	} else {
		hash = shape_hash_seed
		for index, entry in shape.metadata {
			updated := if index == offset { metadata } else { entry }
			hash = property_metadata_hash(hash, updated)
			if borrow_for_in_shape_keys && updated.has_enumerable_name() {
				has_enumerable_names = true
			}
		}
		stored_hash = hash
	}
	if weak := cache.transitions[hash] {
		cell := weak.cell()
		if cell != unsafe { nil } {
			candidate := unsafe { &PropertyShape(cell) }
			if candidate.metadata.len != count || !property_metadata_equal(candidate.metadata[offset], metadata) {
				return none
			}
			for index, entry in shape.metadata {
				if index != offset && !property_metadata_equal(candidate.metadata[index], entry) { return none }
			}
			if adding && reuse_shape_append { shape.remember_append(weak) }
			return candidate
		}
	} else if cache.transitions.len >= shape_transition_limit {
		cache.sweep_dead_transitions()
		if cache.transitions.len >= shape_transition_limit { return none }
	}
	// A chain of additions shares one metadata buffer: the first child of a
	// shape writes its key into the spare slot after the shape's own keys.
	// Copying the whole prefix at every step cost quadratic memory per layout.
	shares_buffer := adding && !copy_shape_metadata && !shape.extended
		&& shape.metadata.len < shape.metadata.cap
	mut descriptors := if shares_buffer {
		unsafe { shape.metadata }
	} else {
		[]PropertyMetadata{cap: if copy_shape_metadata { count } else { shape_metadata_capacity(count) }}
	}
	if shares_buffer {
		unsafe {
			mut owner := &PropertyShape(shape)
			owner.extended = true
		}
	} else {
		descriptors << shape.metadata
	}
	if adding {
		// Own the UTF-16 units, which may come from temporary lookup storage.
		owned_key := if key.is_string() { PropertyName.from_utf16(Utf16String.from_slice(key.as_string().as_slice())) } else { key }
		descriptors << PropertyMetadata{key: owned_key, attributes: metadata.attributes}
	} else {
		descriptors[offset] = PropertyMetadata{key: descriptors[offset].key, attributes: metadata.attributes}
	}
	// An attribute transition keeps the same keys. An append updates the
	// child's index even when both shapes share a metadata backing array.
	mut string_key_filter := shape.string_key_filter
	mut string_key_positions := shape.string_key_positions
	mut string_key_collisions := shape.string_key_collisions
	if filter_shaped_string_lookups && adding && key.is_string() {
		bucket := shaped_string_key_bucket(key.string_value)
		if index_shaped_string_lookups {
			lane := bucket & 15
			shift := lane * 4
			// The four filter bits with these low bits share one slot.
			if string_key_filter & (u64(0x0001000100010001) << lane) != 0 {
				string_key_collisions |= u16(1) << lane
			}
			string_key_positions = (string_key_positions & ~(u64(15) << shift)) | (u64(offset) << shift)
		}
		string_key_filter |= u64(1) << bucket
	}
	next := &PropertyShape{cache: cache, metadata: descriptors, hash: stored_hash,
		packed_attributes: packed_attributes,
		has_non_string_keys: borrow_for_in_shape_keys && (shape.has_non_string_keys || !key.is_string()),
		has_enumerable_names: has_enumerable_names,
		string_key_filter: string_key_filter,
		string_key_positions: string_key_positions,
		string_key_collisions: string_key_collisions}
	weak := WeakCellReference.create(voidptr(next)) or { return none }
	cache.transitions[hash] = weak
	if adding && reuse_shape_append { shape.remember_append(weak) }
	return next
}

@[inline]
fn matching_shape_append(cell voidptr, offset int, metadata PropertyMetadata) &PropertyShape {
	if cell == unsafe { nil } { return unsafe { platform.null_reference[PropertyShape]() } }
	candidate := unsafe { &PropertyShape(cell) }
	// The transition cache verified the immutable prefix before retaining
	// this weak reference. Only the appended key and attributes can differ.
	if property_metadata_equal(candidate.metadata[offset], metadata) { return candidate }
	return unsafe { platform.null_reference[PropertyShape]() }
}

@[inline]
fn (shape &PropertyShape) remember_append(weak WeakCellReference) {
	mut owner := unsafe { &PropertyShape(shape) }
	if reuse_two_shape_appends && !shape.many_appends { owner.previous_append = shape.last_append }
	owner.last_append = weak
}

fn shape_metadata_capacity(count int) int {
	return if count <= 4 { 4 } else if count <= 8 { 8 } else if count <= shape_property_limit { shape_property_limit } else { count }
}

@[inline]
fn (metadata PropertyMetadata) has_enumerable_name() bool {
	return metadata.attributes & attribute_enumerable != 0 && !metadata.key.is_symbol()
}

fn (mut cache PropertyShapeCache) sweep_dead_transitions() {
	epoch := weak_cell_epoch()
	if epoch == cache.swept_epoch { return }
	cache.swept_epoch = epoch
	for hash, weak in cache.transitions {
		if weak.cell() == unsafe { nil } { cache.transitions.delete(hash) }
	}
}

@[inline]
fn property_metadata_hash(hash u64, metadata PropertyMetadata) u64 {
	key_hash := (hash ^ property_lookup_hash(metadata.key)) * shape_hash_prime
	return (key_hash ^ u64(metadata.attributes)) * shape_hash_prime
}

@[inline]
fn property_metadata_equal(a PropertyMetadata, b PropertyMetadata) bool {
	return a.attributes == b.attributes && a.key.equals(b.key)
}

@[inline]
fn (property OwnProperty) metadata() PropertyMetadata {
	mut attributes := u8(0)
	if property.writable { attributes |= attribute_writable }
	if property.enumerable { attributes |= attribute_enumerable }
	if property.configurable { attributes |= attribute_configurable }
	if property.value.is_accessor() { attributes |= shape_accessor }
	return PropertyMetadata{key: property.key, attributes: attributes}
}

@[inline]
fn own_property_record(key PropertyName, value Value, attributes u8) OwnProperty {
	return OwnProperty{
		key: key
		value: value
		writable: attributes & attribute_writable != 0
		enumerable: attributes & attribute_enumerable != 0
		configurable: attributes & attribute_configurable != 0
	}
}

// A shape selects packed values, with explicit metadata or implicit dense
// array indices. Its array view uses the element size for Value.
@[inline]
fn (object &Object) shaped_values() []Value {
	return object.properties.view[Value]()
}

@[inline]
fn (mut object Object) set_shaped_values(values []Value) {
	object.properties = ObjectPropertyStorage.from_array(values)
}

@[inline]
fn (object &Object) own_key_at(index int) PropertyName {
	if object.property_shape != unsafe { nil } {
		if object.property_shape.dense_array { return PropertyName.from_number(u32(index)) }
		return object.property_shape.metadata[index].key
	}
	return object.properties.at[OwnProperty](index).key
}

@[inline]
fn (object &Object) stored_own_value(index int) Value {
	if object.property_shape != unsafe { nil } { return object.properties.at[Value](index) }
	return object.properties.at[OwnProperty](index).value
}

@[inline]
fn (object &Object) own_property_at(index int) OwnProperty {
	if object.property_shape == unsafe { nil } { return object.properties.at[OwnProperty](index) }
	value := object.properties.at[Value](index)
	if object.property_shape.dense_array {
		return own_property_record(PropertyName.from_number(u32(index)), value, dense_array_attributes)
	}
	metadata := object.property_shape.metadata[index]
	mut property := own_property_record(metadata.key, value, metadata.attributes)
	if u64(value.bits) == lazy_function_prototype_bits {
		property.value = js_undefined()
		property.lazy_function_prototype = true
	}
	return property
}

const lazy_function_prototype_bits = u64(3)

@[inline]
fn lazy_function_prototype_value() Value {
	return value_from_bits(lazy_function_prototype_bits)
}

@[inline]
fn (object &Object) has_lazy_function_prototype(index int) bool {
	if object.property_shape != unsafe { nil } {
		return u64(object.properties.at[Value](index).bits) == lazy_function_prototype_bits
	}
	return object.properties.at[OwnProperty](index).lazy_function_prototype
}

fn (mut object Object) mark_lazy_function_prototype(index int) {
	if object.property_shape != unsafe { nil } {
		unsafe { (&Value(object.properties.data))[index] = lazy_function_prototype_value() }
	} else {
		unsafe { (&OwnProperty(object.properties.data))[index].lazy_function_prototype = true }
	}
}

fn (mut object Object) use_dictionary_properties(minimum_capacity int) {
	if object.property_shape == unsafe { nil } { return }
	// Conversion can allocate even when the original buffer had spare room.
	// Keep that buffer replacement out of scratch when the object is durable.
	owner := object.property_shape.cache.arena
	current := voidptr(platform.current_retained_allocation_owner())
	retained_owner := owner != unsafe { nil } && owner == voidptr(platform.current_retained_arena())
	transient := platform.transient_arena_entered()
	mut retained := if retained_owner && current != owner { platform.enter_retained_allocations() } else { platform.RetainedAllocationScope{} }
	persistent := platform.enter_persistent_if(!retained_owner && (transient || owner != current))
	defer {
		platform.leave_persistent(persistent)
		retained.finish()
	}
	capacity := if minimum_capacity > object.properties.cap { minimum_capacity } else { object.properties.cap }
	mut properties := []OwnProperty{cap: capacity}
	for index in 0 .. object.properties.len {
		properties << object.own_property_at(index)
	}
	object.set_dictionary_properties(properties)
	object.property_shape = unsafe { nil }
}

fn (mut object Object) append_own_property(property OwnProperty) {
	if object.property_shape != unsafe { nil } {
		if object.property_shape.dense_array {
			if is_dense_array_property(property, object.properties.len)
				&& (object.properties.len < object.properties.cap || object.property_shape.uses_current_allocation_owner()) {
				mut values := object.shaped_values()
				push_within_capacity(mut values, property.value)
				object.set_shaped_values(values)
				return
			}
		} else if object.slots.indexed_properties == none && object.is_plain_ordinary_storage() {
			if next := object.property_shape.transition(object.properties.len, property.metadata()) {
				mut values := object.shaped_values()
				push_within_capacity(mut values, property.value)
				object.set_shaped_values(values)
				object.property_shape = next
				return
			}
		}
		object.use_dictionary_properties(object.properties.len + 1)
	}
	mut properties := object.dictionary_properties()
	push_within_capacity(mut properties, property)
	object.set_dictionary_properties(properties)
	object.index_appended_property()
	object.count_appended_array_property(property.key)
}

fn (mut object Object) replace_own_property(index int, property OwnProperty) {
	if object.property_shape != unsafe { nil } {
		if object.property_shape.dense_array {
			if is_dense_array_property(property, index) {
				object.set_own_property_value(index, property.value)
				return
			}
		} else {
			metadata := property.metadata()
			if property_metadata_equal(object.property_shape.metadata[index], metadata) {
				object.set_own_property_value(index, property.value)
				return
			}
			if next := object.property_shape.transition(index, metadata) {
				object.set_own_property_value(index, property.value)
				object.property_shape = next
				return
			}
		}
		object.use_dictionary_properties(0)
	}
	object.properties.set[OwnProperty](index, property)
}

fn (mut object Object) delete_own_property_at(index int) {
	if object.has_dense_array_properties() && index == object.properties.len - 1 {
		object.truncate_dense_array_properties(index)
		return
	}
	object.use_dictionary_properties(0)
	mut properties := object.dictionary_properties()
	properties.delete(index)
	object.set_dictionary_properties(properties)
	object.reindex_deleted_property()
}
