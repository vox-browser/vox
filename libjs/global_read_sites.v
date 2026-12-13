module libjs

import os

// A native read of a global names the same binding at every execution of
// its site. Remember where the global object held it: a later read checks
// that the global object, its lexical declarations and the stored key (by
// identity and content) are unchanged, then loads the live value. Anything
// else takes the full lookup.
// VOX_LIBJS_GLOBAL_READ_SITES=0 disables the table.
const global_read_sites_enabled = os.getenv('VOX_LIBJS_GLOBAL_READ_SITES') != '0'
const global_read_site_slots = 512

struct GlobalReadSite {
	plan       voidptr
	executable voidptr
	name       voidptr
	object     voidptr
	// Global lexical declarations only grow; a new one can shadow the name.
	lexicals   int
	index      int
	key        voidptr
}

$if test {
	__global global_read_sites_disabled_for_test bool
	__global global_read_site_hits_for_test u64
}

@[inline]
fn uses_global_read_sites() bool {
	$if test { if global_read_sites_disabled_for_test { return false } }
	return global_read_sites_enabled
}

@[inline]
fn global_read_site_slot(plan voidptr) int {
	address := u64(plan)
	return int(((address >> 3) ^ (address >> 12)) & u64(global_read_site_slots - 1))
}

@[direct_array_access]
fn (vm &VM) cached_global_read(plan voidptr, executable &Executable, name &Utf16String, global &GlobalEnvironment) ?Value {
	if vm.global_read_sites.len == 0 { return none }
	site := unsafe { &vm.global_read_sites[global_read_site_slot(plan)] }
	if site.plan != plan || site.executable != voidptr(executable) || site.name != voidptr(name) { return none }
	object := global.object_record.binding_object
	if site.object != voidptr(object) || global.object_record.with_environment
		|| site.lexicals != global.declarative_record.bindings.len
		|| site.index >= object.properties.len { return none }
	key := object.own_key_at(site.index)
	if !key.is_string() || voidptr(key.string_value) != site.key { return none }
	// The table does not root the key. Its content still names this read,
	// so a reused address cannot answer for another binding.
	if key.string_value.count != name.count
		|| !utf16_spans_equal(key.string_value.units, name.units, name.count) { return none }
	value := object.own_property_value(site.index)
	if value.is_accessor() || value.is_special_empty_value() { return none }
	$if test { global_read_site_hits_for_test++ }
	return value
}

// Called after the full lookup found an own data property of the global object.
fn (mut vm VM) remember_global_read(plan voidptr, executable &Executable, name &Utf16String, global &GlobalEnvironment) {
	object := global.object_record.binding_object
	index := object.find_own_property(vm.binding_property_key(*name))
	if index < 0 { return }
	key := object.own_key_at(index)
	if !key.is_string() { return }
	if vm.global_read_sites.len == 0 {
		vm.global_read_sites = []GlobalReadSite{len: global_read_site_slots}
	}
	vm.global_read_sites[global_read_site_slot(plan)] = GlobalReadSite{
		plan:       plan
		executable: voidptr(executable)
		name:       voidptr(name)
		object:     voidptr(object)
		lexicals:   global.declarative_record.bindings.len
		index:      index
		key:        voidptr(key.string_value)
	}
}
