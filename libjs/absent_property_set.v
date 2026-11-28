module libjs

// OrdinarySet for a key the receiver itself lacks walks the prototype chain,
// then re-reads the receiver's own descriptor, and CreateDataProperty and
// define_direct_property look the key up twice more. Each of those misses
// scanned every own property, so a constructor adding k fields cost O(k^2)
// several times over. When the receiver is the ordinary object that just
// missed and every object on its chain is plain ordinary storage, one walk
// decides the result: a writable data property or no property allows a new
// own data property, a read-only one rejects the write, and an accessor or an
// exotic holder keeps the generic recursion (which calls setters and proxy
// traps in order).

const absent_own_set_unhandled = -1
const absent_own_set_rejected = 0
const absent_own_set_added = 1

$if test {
	__global absent_property_set_disabled bool
	pub fn set_absent_property_set_for_testing(enabled bool) {
		absent_property_set_disabled = !enabled
	}
}

@[inline]
fn (object &Object) is_plain_ordinary_storage() bool {
	return object.exotic_slots.proxy_object == none && object.exotic_object_slots().legacy_platform_object == none
		&& object.exotic_object_slots().typed_array == none && object.exotic_slots.string_object == none
		&& object.array_object == none && object.exotic_slots.arguments_object == none
		&& object.exotic_object_slots().host_properties == none
}

// The caller has checked that `object` is plain ordinary storage, is the
// receiver, and has no own `key`.
fn (mut object Object) set_absent_own_data_property(key PropertyName, value Value) int {
	$if test {
		if absent_property_set_disabled { return absent_own_set_unhandled }
	}
	mut holder := object.prototype
	for {
		current := holder or { break }
		if !current.is_plain_ordinary_storage() { return absent_own_set_unhandled }
		index := current.find_own_property(key)
		if index >= 0 {
			property := current.own_property_at(index)
			if property.value.is_accessor() { return absent_own_set_unhandled }
			if !property.writable { return absent_own_set_rejected }
			break
		}
		holder = current.prototype
	}
	if !object.extensible { return absent_own_set_rejected }
	// Objects built by adding properties usually get several. Start with
	// room for four instead of growing through two (with the prealloc arena,
	// which keeps outgrown buffers, this is also smaller from three on).
	if object.properties.cap == 0 && use_hinted_adds() { object.reserve_properties(4) }
	object.append_own_property(own_property_record(key, value, attribute_writable | attribute_enumerable | attribute_configurable))
	return absent_own_set_added
}
