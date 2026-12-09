module libjs

import platform

// Opt-in index for native binding objects with large property dictionaries.
// The insertion-ordered dictionary stays authoritative.
@[heap]
struct IndexedProperties {
mut:
	positions PositionTable
	count     int
	data      voidptr
	revision  u64
	// revision + 1 when array_index_free records the current keys; 0 unknown.
	index_free_revision u64
	index_free          bool
}

// Whether no own key of `object` is an array index, remembered under the same
// revision, count and storage checks that protect cached prototype lookups.
fn (owner &IndexedProperties) keys_have_no_array_index(object &Object) bool {
	mut index := unsafe { &IndexedProperties(owner) }
	current := index.count == object.properties.len && index.data == object.properties.data
	if current && index.index_free_revision == index.revision + 1 { return index.index_free }
	mut free := true
	for position in 0 .. object.properties.len {
		if is_array_index_key(object.own_key_at(position)) {
			free = false
			break
		}
	}
	if current {
		index.index_free = free
		index.index_free_revision = index.revision + 1
	}
	return free
}

pub struct IndexedPropertyActivity {
pub:
	hits   u64
	misses u64
}

$if test {
	__global indexed_properties_disabled bool
	__global indexed_properties_diagnostics bool
	__global indexed_property_hits u64
	__global indexed_property_misses u64
	pub fn set_indexed_properties_for_testing(enabled bool) {
		indexed_properties_disabled = !enabled
	}
	pub fn diagnose_indexed_properties_for_testing(enabled bool) IndexedPropertyActivity {
		previous := IndexedPropertyActivity{indexed_property_hits, indexed_property_misses}
		indexed_property_hits = 0
		indexed_property_misses = 0
		indexed_properties_diagnostics = enabled
		return previous
	}
}

fn use_indexed_properties() bool {
	$if test {
		if indexed_properties_disabled { return false }
	}
	return true
}

// Native DOM binding owners use this before publishing methods/accessors.
// Script-visible additions, updates and deletions keep the index coherent.
pub fn (mut object Object) enable_indexed_properties() bool {
	if !use_indexed_properties() || object.exotic_slots.proxy_object != none || object.array_object != none
		|| object.exotic_object_slots().typed_array != none || object.exotic_slots.arguments_object != none
		|| object.exotic_slots.string_object != none || object.exotic_object_slots().legacy_platform_object != none {
		return false
	}
	if object.slots.indexed_properties != none { return true }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	object.use_dictionary_properties(0)
	mut index := &IndexedProperties{}
	index.rebuild(object)
	mut slots := object.mut_slots()
	slots.indexed_properties = index
	object.lookup_hints = unsafe { nil }
	object.has_indexed_properties = true
	return true
}

fn (mut index IndexedProperties) insert(object &Object, position int) {
	key := object.own_key_at(position)
	mut hash := property_lookup_hash(key)
	for {
		if previous := index.positions.get(hash) {
			if object.own_key_at(previous).equals(key) { return }
			hash++
			continue
		}
		index.positions.set(hash, position)
		return
	}
}

fn (mut index IndexedProperties) rebuild(object &Object) {
	index.revision++
	index.positions.reset_for_entries(object.properties.len)
	for position in 0 .. object.properties.len { index.insert(object, position) }
	index.count = object.properties.len
	index.data = object.properties.data
}

fn (object &Object) find_indexed_property(key PropertyName) int {
	owner := object.slots.indexed_properties or { return object.find_own_property_linear(key) }
	return object.find_indexed_property_with_hash(owner, key, property_lookup_hash(key))
}

fn (object &Object) find_indexed_property_with_hash(owner &IndexedProperties, key PropertyName, key_hash u64) int {
	mut index := unsafe { &IndexedProperties(owner) }
	// Detect whole-vector replacement or growth by an embedding caller too.
	if index.count != object.properties.len || index.data != object.properties.data {
		persistent := platform.enter_persistent()
		index.rebuild(object)
		platform.leave_persistent(persistent)
	}
	mut hash := key_hash
	for {
		position := index.positions.get(hash) or {
			$if test {
				if indexed_properties_diagnostics { indexed_property_misses++ }
			}
			return -1
		}
		if position >= 0 && position < object.properties.len && object.own_key_at(position).equals(key) {
			$if test {
				if indexed_properties_diagnostics { indexed_property_hits++ }
			}
			return position
		}
		hash++
	}
	return -1
}

fn (object &Object) index_appended_property() {
	owner := object.slots.indexed_properties or { return }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut index := unsafe { &IndexedProperties(owner) }
	index.insert(object, object.properties.len - 1)
	index.revision++
	index.count = object.properties.len
	index.data = object.properties.data
}

fn (object &Object) reindex_deleted_property() {
	owner := object.slots.indexed_properties or { return }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut index := unsafe { &IndexedProperties(owner) }
	index.rebuild(object)
}
