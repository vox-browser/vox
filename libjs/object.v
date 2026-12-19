module libjs

import os
import platform

// Translated from the parts of LibJS/Runtime/Object.{h,cpp} and PropertyKey.h that
// the VM, environments, and error records depend on. Ordinary and array exotic
// properties plus String/Boolean/Symbol internal slots use the runtime
// storage below.
// The parser owns the name PropertyKey, so the runtime key is PropertyName.

pub enum PropertyNameKind as u8 {
	string_key
	symbol_key
	number_key
}

// Only the selected payload is live. Keep keys small enough for the register
// ABI; ordinary construction owns a string header, primitive-string conversion
// retains the immutable string cell's UTF-16 header.
pub union PropertyNamePayload {
pub:
	string_value &Utf16String = unsafe { nil }
	symbol       &Symbol      = unsafe { nil }
	number       u32
}

pub struct PropertyName {
	PropertyNamePayload
pub:
	kind PropertyNameKind = .string_key
}

@[inline]
fn property_name_array_index(name &Utf16String) u32 {
	length := name.count
	if length == 0 || length > 10 { return 0xffffffff }
	units := name.units
	first := u32(unsafe { units[0] }) - u32(`0`)
	if first > 9 || (first == 0 && length > 1) {
		return 0xffffffff
	}
	mut number := u64(first)
	for index in 1 .. length {
		digit := u32(unsafe { units[index] }) - u32(`0`)
		if digit > 9 { return 0xffffffff }
		number = number * 10 + u64(digit)
	}
	return if number < 0xffffffff { u32(number) } else { 0xffffffff }
}

pub fn PropertyName.from_utf16(name Utf16String) PropertyName {
	index := property_name_array_index(&name)
	if index != 0xffffffff { return PropertyName.from_number(index) }
	return PropertyName{ string_value: &Utf16String{ ...name } }
}

@[inline]
fn PropertyName.from_primitive_string(text &PrimitiveString) PropertyName {
	index := property_name_array_index(&text.utf16)
	if index != 0xffffffff { return PropertyName.from_number(index) }
	return PropertyName{ string_value: &text.utf16 }
}

pub fn PropertyName.from_str(name string) PropertyName {
	return PropertyName.from_utf16(utf16_string(name))
}

pub fn PropertyName.from_symbol(symbol &Symbol) PropertyName {
	return PropertyName{
		kind:   .symbol_key
		symbol: symbol
	}
}

pub fn PropertyName.from_number(number u32) PropertyName {
	if number == 0xffffffff { return PropertyName.from_utf16(utf16_string(number.str())) }
	return PropertyName{
		kind:   .number_key
		number: number
	}
}

pub fn (name PropertyName) is_string() bool {
	return name.kind == .string_key
}

pub fn (name PropertyName) is_symbol() bool {
	return name.kind == .symbol_key
}

pub fn (name PropertyName) is_number() bool {
	return name.kind == .number_key
}

pub fn (name PropertyName) as_string() Utf16String {
	if name.kind != .string_key {
		panic('PropertyName.as_string() called on a ${name.kind} key')
	}
	return if name.string_value == unsafe { nil } { Utf16String.new() } else { *name.string_value }
}

pub fn (name PropertyName) as_symbol() &Symbol {
	if name.kind != .symbol_key || name.symbol == unsafe { nil } {
		panic('PropertyName.as_symbol() called on a ${name.kind} key')
	}
	return name.symbol
}

pub fn (a PropertyName) == (b PropertyName) bool {
	return a.equals(b)
}

pub fn (a PropertyName) equals(b PropertyName) bool {
	if a.kind != b.kind {
		return false
	}
	return match a.kind {
		.string_key {
			if voidptr(a.string_value) == voidptr(b.string_value) {
				true
			} else if a.string_value == unsafe { nil } {
				b.string_value.len() == 0
			} else if b.string_value == unsafe { nil } {
				a.string_value.len() == 0
			} else {
				a.string_value.count == b.string_value.count
					&& utf16_spans_equal(a.string_value.units, b.string_value.units, a.string_value.count)
			}
		}
		.number_key { a.number == b.number }
		.symbol_key { voidptr(a.as_symbol()) == voidptr(b.as_symbol()) }
	}
}

pub fn (name PropertyName) str() string {
	return match name.kind {
		.string_key {
			if name.string_value == unsafe { nil } { '' } else { (*name.string_value).str() }
		}
		.number_key { name.number.str() }
		.symbol_key { name.as_symbol().descriptive_string().str() }
	}
}

pub const attribute_writable = u8(1)
pub const attribute_enumerable = u8(2)
pub const attribute_configurable = u8(4)

pub struct OwnProperty {
pub mut:
	key          PropertyName
	value        Value
	writable     bool
	enumerable   bool
	configurable bool
mut:
	lazy_function_prototype bool
}

pub enum ShouldThrowExceptions {
	no
	yes
}

pub enum IntegrityLevel {
	sealed
	frozen
}

// WebIDL legacy platform objects supply live indexed properties without
// copying their native collection into an ordinary JavaScript array.
pub interface HostProperties {
	get_own_property(key PropertyName) ?PropertyDescriptor
	own_property_keys() []PropertyName
}

// Internal slots that most objects never have. Each `?&T` is 16 bytes, so
// keeping them inline more than doubled every object record.
pub struct ObjectSlots {
pub mut:
	// Only global objects carry this host-supplied receiver (for example WindowProxy).
	global_this_value ?&Object
	// The complete key index of indexed prototypes and very large objects.
	indexed_properties        ?&IndexedProperties
	private_elements          []PrivateElement // [[PrivateElements]], separate from own properties
	error_data                ?&ErrorData
	intl_list_format          ?&IntlListFormat
	intl_number_format        ?&IntlNumberFormat
	intl_relative_time_format ?&IntlRelativeTimeFormat
	intl_collator             ?&IntlCollator
	intl_date_time_format     ?&IntlDateTimeFormat
	intl_locale               ?&IntlLocaleObject
	bound_function            ?&BoundFunction
	regexp_string_iterator    ?&RegExpStringIterator
	keyed_collection          ?&KeyedCollection
	keyed_iterator            ?&KeyedCollectionIterator
	weak_map                  ?&WeakMapObject
	weak_set                  ?&WeakSetObject
	weak_ref                  ?&WeakRefObject
	boolean_object            ?&BooleanObject // [[BooleanData]]
	date_object               ?&DateObject    // [[DateValue]]
	number_object             ?&NumberObject  // [[NumberData]]
	bigint_object             ?&BigIntObject  // [[BigIntData]]
	symbol_object             ?&SymbolObject  // [[SymbolData]]
	string_iterator           ?&StringIterator
	data_view                 ?&DataView
}

const empty_object_slots = &ObjectSlots{}

// Typed payloads installed with their object. Ordinary objects share the
// empty record, and each factory allocates a record in its object's arena.
// Kind-specific records of exotic and host objects, out of line so that
// ordinary objects, arrays and functions do not carry 88 B of empty options.
// Ordinary objects share the empty record; write through mut_exotic_slots().
pub struct ObjectExoticSlots {
pub mut:
	proxy_object        ?&ProxyObject
	arguments_object    ?&ArgumentsObject
	generator_execution ?&GeneratorExecution
	string_object       ?&StringObject
	array_iterator      ?&ArrayIterator
	// A RegExp needs only its typed payload; the other rare slots stay shared.
	regexp_data     &RegExpObject = unsafe { nil }
	host_properties ?HostProperties
	// Pointer options: a by-value LegacyPlatformObject would add 120 bytes.
	legacy_platform_object ?&LegacyPlatformObject
	promise_record         ?&Promise
	array_buffer           ?&ArrayBufferObject
	typed_array            ?&TypedArray
}

const empty_exotic_object_slots = &ObjectExoticSlots{}

// Ordinary objects share the empty record. Functions created with
// create_callable own their slots in the same allocation as the object.
struct ObjectFunctionSlots {
mut:
	callable            ?FunctionObject
	constructor         ?ConstructorFunction
	home_object         ?&Object
	native_initial_name ?&Utf16String
	// ECMAScript functions can read their original executable's source span.
	// Class constructors can supply their own [[SourceText]].
	source_text            ?&Utf16String
	native_callable        bool
	global_object_accessor bool
}

const empty_function_slots = &ObjectFunctionSlots{}

@[heap]
struct CallableObjectStorage {
mut:
	object Object
	slots  ObjectFunctionSlots
}

// A callable's [[SourceText]], when it has one.
fn (object &Object) source_text() ?Utf16String {
	if source := object.function_slots.source_text { return *source }
	if callable := object.function_slots.callable {
		if callable is ECMAScriptFunction { return callable.source_text() }
	}
	return none
}

// The object's own slots record, allocated on first write. A record created
// while a transient arena is entered must outlive it, like the object.
pub fn (mut object Object) mut_slots() &ObjectSlots {
	if voidptr(object.slots) == voidptr(empty_object_slots) {
		persistent := platform.enter_persistent_if(platform.transient_arena_entered())
		object.slots = &ObjectSlots{}
		platform.leave_persistent(persistent)
	}
	return object.slots
}

fn (mut object Object) mut_function_slots() &ObjectFunctionSlots {
	if voidptr(object.function_slots) == voidptr(empty_function_slots) {
		persistent := platform.enter_persistent_if(platform.transient_arena_entered())
		object.function_slots = &ObjectFunctionSlots{}
		platform.leave_persistent(persistent)
	}
	return object.function_slots
}

@[inline]
pub fn (object &Object) callable() ?FunctionObject {
	return object.function_slots.callable
}

@[inline]
pub fn (object &Object) constructor() ?ConstructorFunction {
	return object.function_slots.constructor
}

@[inline]
fn (object &Object) property_lookup_hints() ?&PropertyLookupHints {
	if object.lookup_hints == unsafe { nil } { return none }
	return object.lookup_hints
}

pub fn (object &Object) exotic_object_slots() &ObjectExoticSlots {
	return object.exotic_slots
}

pub fn (mut object Object) mut_exotic_slots() &ObjectExoticSlots {
	if voidptr(object.exotic_slots) == voidptr(empty_exotic_object_slots) {
		persistent := platform.enter_persistent_if(platform.transient_arena_entered())
		object.exotic_slots = &ObjectExoticSlots{}
		platform.leave_persistent(persistent)
	}
	return object.exotic_slots
}

// Host functions may use their own implementations of [[Call]].
pub fn (mut object Object) set_callable(callable FunctionObject) {
	object.mut_function_slots().callable = callable
	object.has_call = true
}

@[heap]
pub struct Object {
mut:
	value_tag ValueTag = .object
pub mut:
	// The flags share the tag's first word; between pointer fields each one
	// occupied 8 bytes of padding.
	extensible bool = true
	// ObjectPrototype's immutable-prototype exotic [[SetPrototypeOf]] override.
	// The intrinsic record that selects this override remains a separate slice.
	immutable_prototype bool
	is_arguments_object bool // Also brands ordinary strict/unmapped arguments.
	is_global_object    bool
	// slots.indexed_properties is set; every own-property lookup tests this.
	has_indexed_properties bool
mut:
	// Generated code can test [[Call]] without decoding a V interface option.
	has_call bool
pub mut:
	// Rare internal slots, shared read-only while empty; write them through mut_slots().
	slots        &ObjectSlots = empty_object_slots
	prototype    ?&Object
	class_name   string = 'Object'
	array_object ?&ArrayObject
mut:
	// Objects with property_lookup_hint_minimum (8) or more properties keep
	// lookup hints; a nullable pointer instead of a 16 B option.
	lookup_hints   &PropertyLookupHints = unsafe { nil }
	properties     ObjectPropertyStorage
	property_shape &PropertyShape       = unsafe { nil }
	function_slots &ObjectFunctionSlots = empty_function_slots
	exotic_slots   &ObjectExoticSlots   = empty_exotic_object_slots
}

// The same-executable memory control restores the old array header's size.
const keep_object_property_header_size = os.getenv('VOX_LIBJS_KEEP_OBJECT_PROPERTY_HEADER_SIZE') != ''

@[inline]
fn object_allocation_size(size int) int {
	if keep_object_property_header_size {
		return size + int(sizeof([]OwnProperty)) - int(sizeof(ObjectPropertyStorage))
	}
	return size
}

// 10.1.12 OrdinaryObjectCreate ( proto [ , additionalInternalSlotsList ] ), https://tc39.es/ecma262/#sec-ordinaryobjectcreate
// Allocate the record zeroed and set its non-zero defaults.
pub fn Object.create(realm &Realm, prototype ?&Object) &Object {
	mut object := unsafe { &Object(vcalloc(object_allocation_size(int(sizeof(Object))))) }
	object.initialize(realm, prototype)
	object.function_slots = empty_function_slots
	return object
}

// Embed function slots next to the object so closures and native functions
// keep a single allocation and share its lifetime.
pub fn Object.create_callable(realm &Realm, prototype ?&Object, native_callable bool) &Object {
	mut storage := unsafe { &CallableObjectStorage(vcalloc(object_allocation_size(int(sizeof(CallableObjectStorage))))) }
	return storage.initialize_callable(realm, prototype, native_callable)
}

@[inline]
fn (mut storage CallableObjectStorage) initialize_callable(realm &Realm, prototype ?&Object, native_callable bool) &Object {
	mut object := &storage.object
	object.initialize(realm, prototype)
	object.class_name = 'Function'
	object.function_slots = &storage.slots
	storage.slots.native_callable = native_callable
	return object
}

@[inline]
fn (mut object Object) initialize(realm &Realm, prototype ?&Object) {
	object.value_tag = .object
	object.prototype = prototype
	object.extensible = true
	object.has_indexed_properties = false
	object.class_name = 'Object'
	object.slots = empty_object_slots
	object.exotic_slots = empty_exotic_object_slots
	shape := realm.empty_property_shape
	if shape != unsafe { nil } && shape.uses_current_allocation_owner() {
		object.property_shape = shape
	}
}

// An object or array literal knows how many properties it defines. Growing
// the property list one definition at a time reallocates it repeatedly, and
// the arena keeps every outgrown buffer.
const literal_property_reservation_limit = u32(1024)

fn (mut object Object) reserve_properties(count u32) {
	if count == 0 || count > literal_property_reservation_limit || object.properties.len != 0
		|| object.properties.cap >= int(count) {
		return
	}
	if object.property_shape == unsafe { nil } {
		object.set_dictionary_properties([]OwnProperty{cap: int(count)})
	} else {
		object.set_shaped_values([]Value{cap: int(count)})
	}
}

fn (object &Object) find_own_property(key PropertyName) int {
	if object.has_dense_array_properties() {
		return object.dense_array_property_position(key)
	}
	if use_indexed_properties() && object.has_indexed_properties {
		return object.find_indexed_property(key)
	}
	$if test {
		if property_lookup_hints_disabled_for_test { return object.find_own_property_linear(key) }
	}
	if object.properties.len >= property_lookup_minimum() {
		if object.property_shape != unsafe { nil } && key.kind == .string_key
			&& index_shaped_string_lookups && filter_shaped_string_lookups && use_string_key_scans() {
			return object.find_own_string_property(key.string_value)
		}
		return object.find_own_property_with_hints(key)
	}
	return object.find_own_property_linear(key)
}

fn (object &Object) find_own_property_linear(key PropertyName) int {
	if key.kind == .string_key && use_string_key_scans() {
		return object.find_own_string_property(key.string_value)
	}
	for index in 0 .. object.properties.len {
		if object.own_key_at(index).equals(key) {
			return index
		}
	}
	return -1
}

// Concrete ordinary-object operations. Script-visible exotic dispatch lives in
// object_checked.v; these nonthrowing helpers are for known engine records.
pub fn (object &Object) internal_get_prototype_of() ?&Object {
	return object.prototype
}

pub fn (mut object Object) internal_set_prototype_of(new_prototype ?&Object) bool {
	if object.immutable_prototype { return object.set_immutable_prototype(new_prototype) }
	if current := object.prototype {
		if proposed := new_prototype {
			if voidptr(current) == voidptr(proposed) { return true }
		}
	} else if new_prototype == none {
		return true
	}
	if !object.extensible { return false }
	mut prototype := new_prototype
	for {
		current := prototype or { break }
		if voidptr(current) == voidptr(&object) { return false }
		// OrdinarySetPrototypeOf stops at an exotic [[GetPrototypeOf]].
		if current.exotic_slots.proxy_object != none { break }
		prototype = current.prototype
	}
	object.prototype = new_prototype
	return true
}

// 10.1.3 [[IsExtensible]] and 10.1.4 [[PreventExtensions]].
pub fn (object &Object) internal_is_extensible() bool {
	return object.extensible
}

pub fn (mut object Object) internal_prevent_extensions() bool {
	if object.exotic_object_slots().legacy_platform_object != none { return false }
	if array := object.exotic_object_slots().typed_array {
		if !is_typed_array_fixed_length(array) { return false }
	}
	object.extensible = false
	return true
}

// 7.3.16 SetIntegrityLevel ( O, level ).
pub fn (mut object Object) set_integrity_level(mut vm VM, level IntegrityLevel) !bool {
	if !object.prevent_extensions_checked(mut vm)! { return false }
	keys := object.own_property_keys_checked(mut vm)!
	if level == .sealed {
		for key in keys {
			object.define_property_or_throw(mut vm, key, PropertyDescriptor{ configurable: false })!
		}
	} else {
		for key in keys {
			if current := object.get_own_property_checked(mut vm, key)!.descriptor {
				if current.is_accessor_descriptor() {
					object.define_property_or_throw(mut vm, key, PropertyDescriptor{
						configurable: false
					})!
					continue
				}
				object.define_property_or_throw(mut vm, key, PropertyDescriptor{
					writable:     false
					configurable: false
				})!
			}
		}
	}
	return true
}

// 7.3.17 TestIntegrityLevel ( O, level ).
pub fn (object &Object) test_integrity_level(level IntegrityLevel) bool {
	if object.internal_is_extensible() { return false }
	for key in object.own_property_keys() {
		if descriptor := object.internal_get_own_property(key) {
			if descriptor.configurable or { false } { return false }
			if level == .frozen && descriptor.is_data_descriptor() && (descriptor.writable or {
				false
			}) {
				return false
			}
		}
	}
	return true
}

pub fn (object &Object) is_error_object() bool {
	return object.error_kind() != none
}

pub fn (object &Object) own_property_keys() []PropertyName {
	if host := object.exotic_object_slots().host_properties {
		mut keys := host.own_property_keys()
		for index in 0 .. object.properties.len {
			key := object.own_key_at(index)
			if !keys.any(it.equals(key)) { keys << key }
		}
		return keys
	}
	if array := object.exotic_object_slots().typed_array { return array.own_property_keys() }
	// Object.cpp::OrdinaryOwnPropertyKeys: indices in ascending order, followed
	// by strings and then symbols in their respective creation orders.
	string_length := if text := object.exotic_slots.string_object {
		text.value.utf16.len()
	} else {
		0
	}
	array_length := object.array_object != none
	mut index_count := string_length
	mut string_count := if array_length { 1 } else { 0 }
	mut symbol_count := 0
	for index in 0 .. object.properties.len {
		key := object.own_key_at(index)
		match key.kind {
			.number_key {
				if u64(key.number) >= u64(string_length) { index_count++ }
			}
			.string_key {
				string_count++
			}
			.symbol_key {
				if !key.as_symbol().is_private() { symbol_count++ }
			}
		}
	}
	mut keys := []PropertyName{len: index_count + string_count + symbol_count}
	for index in 0 .. string_length {
		keys[index] = PropertyName.from_number(u32(index))
	}
	mut numeric := string_length
	mut text := index_count
	mut symbol := index_count + string_count
	if array_length {
		keys[text] = PropertyName.from_str('length')
		text++
	}
	for index in 0 .. object.properties.len {
		key := object.own_key_at(index)
		match key.kind {
			.number_key {
				if u64(key.number) >= u64(string_length) {
					keys[numeric] = key
					numeric++
				}
			}
			.string_key {
				keys[text] = key
				text++
			}
			.symbol_key {
				if !key.as_symbol().is_private() {
					keys[symbol] = key
					symbol++
				}
			}
		}
	}
	mut indices := unsafe { keys[string_length..index_count] }
	indices.sort(a.number < b.number)
	return keys
}

// 10.1.5 [[GetOwnProperty]] ( P ), https://tc39.es/ecma262/#sec-ordinary-object-internal-methods-and-internal-slots-getownproperty-p
pub fn (object &Object) internal_get_own_property(key PropertyName) ?PropertyDescriptor {
	if host := object.exotic_object_slots().host_properties {
		if descriptor := host.get_own_property(key) {
			return object.legacy_indexed_descriptor(key, descriptor)
		}
	}
	if array := object.exotic_object_slots().typed_array {
		if index := typed_array_property_index(key) {
			value := typed_array_get_element(array, index)
			if value.is_undefined() { return none }
			return PropertyDescriptor{ value: value, writable: true, enumerable: true, configurable: true }
		}
	}
	if array := object.array_object {
		if key.is_length_property() { return array.length_descriptor() }
	}
	index := object.find_own_property(key)
	if index < 0 {
		if text := object.exotic_slots.string_object { return text.character_descriptor(key) }
		return none
	}
	property := object.own_property_at(index)
	value := object.own_property_value(index)
	if value.is_accessor() {
		accessor := value.as_accessor()
		return PropertyDescriptor{
			getter:       accessor_function_value(accessor.getter)
			setter:       accessor_function_value(accessor.setter)
			enumerable:   property.enumerable
			configurable: property.configurable
		}
	}
	return PropertyDescriptor{
		value:        if arguments := object.exotic_slots.arguments_object {
			arguments.mapped_value(key) or { value }
		} else {
			value
		}
		writable:     property.writable
		enumerable:   property.enumerable
		configurable: property.configurable
	}
}

// Intrinsic watchpoints (Phase 1). A watched object is an intrinsic record
// whose mutation invalidates assumptions compiled around prototype lookups.
// The list lives on the VM so the property-write path needs no realm lookup;
// empty by default, so an unwatched write pays two loads.
pub fn (mut vm VM) watch_intrinsic(object &Object) {
	pointer := voidptr(object)
	for watched in vm.intrinsic_watch {
		if watched == pointer { return }
	}
	vm.intrinsic_watch << pointer
}

@[inline]
fn (mut vm VM) note_intrinsic_mutation(object voidptr) {
	if vm.intrinsic_watch.len == 0 { return }
	for watched in vm.intrinsic_watch {
		if watched == object {
			vm.intrinsic_epoch++
			return
		}
	}
}

// 10.1.6 [[DefineOwnProperty]] ( P, Desc ), https://tc39.es/ecma262/#sec-ordinary-object-internal-methods-and-internal-slots-defineownproperty-p-desc
pub fn (mut object Object) internal_define_own_property(mut vm VM, key PropertyName, descriptor PropertyDescriptor) !bool {
	vm.note_intrinsic_mutation(voidptr(object))
	if proxy := object.exotic_slots.proxy_object {
		return proxy.define_own_property(mut vm, key, descriptor)
	}
	if key.is_number() {
		if legacy := object.exotic_object_slots().legacy_platform_object {
			if legacy.indexed_properties != none {
				return object.legacy_define_indexed_property(mut vm, key, descriptor)
			}
		}
	}
	named := object.legacy_define_named_property(mut vm, key, descriptor)!
	if named.handled { return named.success }
	if mut arguments := object.exotic_slots.arguments_object {
		return arguments.define_own_property(mut object, key, descriptor)
	}
	if mut array := object.exotic_object_slots().typed_array {
		return array.internal_define_own_property(mut vm, key, descriptor)
	}
	if mut array := object.array_object {
		return array.internal_define_own_property(mut vm, key, descriptor)
	}
	if text := object.exotic_slots.string_object {
		if character := text.character_descriptor(key) {
			return is_compatible_property_descriptor(object.extensible, descriptor, character)
		}
	}
	return object.ordinary_define_own_property(key, descriptor)
}

fn (mut object Object) ordinary_define_own_property(key PropertyName, descriptor PropertyDescriptor) bool {
	return validate_and_apply_property_descriptor(&object, key, object.extensible, descriptor,
		object.internal_get_own_property(key))
}

// 10.1.7 [[HasProperty]] ( P ), https://tc39.es/ecma262/#sec-ordinary-object-internal-methods-and-internal-slots-hasproperty-p
pub fn (object &Object) internal_has_property(key PropertyName) bool {
	mut current := ?&Object(object)
	for {
		holder := current or { return false }
		if array := holder.exotic_object_slots().typed_array {
			if index := typed_array_property_index(key) {
				return is_valid_integer_index(array, index)
			}
		}
		if holder.internal_get_own_property(key) != none { return true }
		current = holder.prototype
	}
	return false
}

@[inline]
fn (object &Object) reads_directly() bool {
	return use_direct_property_reads() && object.exotic_object_slots().host_properties == none
		&& object.exotic_object_slots().typed_array == none && object.exotic_slots.string_object == none
		&& object.exotic_slots.arguments_object == none && object.exotic_object_slots().legacy_platform_object == none
}

// reads_directly() for one key. A String object's virtual characters have
// array-index (number) keys; its length and every other key are ordinary own
// properties, so String.prototype's methods read directly.
@[inline]
fn (object &Object) reads_key_directly(key PropertyName) bool {
	if !use_wide_property_hints() { return object.reads_directly() }
	return use_direct_property_reads() && object.exotic_object_slots().host_properties == none
		&& object.exotic_object_slots().typed_array == none && object.exotic_slots.arguments_object == none
		&& object.exotic_object_slots().legacy_platform_object == none
		&& (object.exotic_slots.string_object == none || key.kind != .number_key)
}

// [[Get]]'s direct path after the own lookup found no property.
fn (object &Object) get_inherited(mut vm VM, key PropertyName, receiver Value) !Value {
	if parent := object.prototype {
		if vm.did_reach_stack_space_limit() {
			return vm.throw_error_type(.internal_error, .call_stack_size_exceeded)
		}
		if found := vm.indexed_prototype_property(parent, key) {
			if found.position == -1 { return found.holder.internal_get(mut vm, key, receiver) }
			if found.position == -2 { return js_undefined() }
			inherited := found.holder.own_property_value(found.position)
			if !inherited.is_accessor() {
				record_direct_property_read()
				return inherited
			}
			if use_direct_accessor_dispatch() {
				vm.record_direct_accessor_dispatch(false)
				return found.holder.get_accessor_value(mut vm, key, receiver, inherited.as_accessor())
			}
		}
		return parent.internal_get(mut vm, key, receiver)
	}
	return js_undefined()
}

// 10.1.8 [[Get]] ( P, Receiver ), https://tc39.es/ecma262/#sec-ordinary-object-internal-methods-and-internal-slots-get-p-receiver
pub fn (object &Object) internal_get(mut vm VM, key PropertyName, receiver Value) !Value {
	assert !receiver.is_special_empty_value()
	if proxy := object.exotic_slots.proxy_object { return proxy.get(mut vm, key, receiver) }
	if array := object.exotic_object_slots().typed_array {
		if index := typed_array_property_index(key) { return typed_array_get_element(array, index) }
	}
	// A legacy platform object's supported index is an own data property
	// whose value is the indexed getter's result.
	if key.is_number() && !reads_legacy_indices_generically() {
		if legacy := object.exotic_object_slots().legacy_platform_object {
			if values := legacy.indexed_values {
				if value := values.indexed_property_value(key.number) { return value }
			}
		}
	}
	// Ordinary reads need only a value. Avoid constructing a complete optional
	// descriptor on this path; exotic providers and accessor caching stay below.
	if object.reads_key_directly(key) {
		if array := object.array_object {
			if key.is_length_property() { return Value.from_f64(f64(array.length)) }
		}
		index := object.find_own_property(key)
		if index < 0 { return object.get_inherited(mut vm, key, receiver) }
		value := object.own_property_value(index)
		if !value.is_accessor() {
			record_direct_property_read()
			return value
		}
		if use_direct_accessor_dispatch() {
			vm.record_direct_accessor_dispatch(false)
			return object.get_accessor_value(mut vm, key, receiver, value.as_accessor())
		}
	} else if direct_namespace_getters && !key.is_symbol()
		&& object.exotic_slots.legacy_platform_object == none {
		// A namespace export has a fixed getter but a live binding. Keep the
		// normal call frame and leave owned accessor caches to the generic path.
		if host := object.exotic_slots.host_properties {
			if host is ModuleNamespaceProperties && object.find_own_property(key) < 0 {
				if property := host.find_export(key) {
					if trace_namespace_getters { eprintln('VOX_NAMESPACE_GETTER direct') }
					return call(mut vm, property.getter, accessor_this_value(property.getter, receiver), []Value{})
				}
			}
		}
	}
	descriptor := object.get_own_property_checked(mut vm, key)!.descriptor or {
		if parent := object.prototype {
			if vm.did_reach_stack_space_limit() {
				return vm.throw_error_type(.internal_error, .call_stack_size_exceeded)
			}
			return parent.internal_get(mut vm, key, receiver)
		}
		return js_undefined()
	}
	if descriptor.is_data_descriptor() { return descriptor.value or { js_undefined() } }
	assert descriptor.is_accessor_descriptor()
	getter := descriptor.getter or { js_undefined() }
	if getter.is_undefined() { return js_undefined() }
	// Object.cpp retains cached values on the holder, for that holder and
	// receivers whose direct prototype is the holder. Deeper/foreign receivers
	// call the getter without reading or populating that shared cache.
	index := object.find_own_property(key)
	// A host descriptor may have no ordinary property cell, or override a
	// data/accessor cell. Only the matching owned Accessor carries cache state.
	if index < 0 || !object.stored_own_value(index).is_accessor() {
		return call(mut vm, getter, accessor_this_value(getter, receiver), []Value{})
	}
	accessor := object.stored_own_value(index).as_accessor()
	if !same_value(getter, accessor_function_value(accessor.getter)) {
		return call(mut vm, getter, accessor_this_value(getter, receiver), []Value{})
	}
	return object.get_accessor_value(mut vm, key, receiver, accessor)
}

// The owned accessor has already been selected and checked. Keep cache
// eligibility and post-callback identity validation common to both paths.
fn (object &Object) get_accessor_value(mut vm VM, key PropertyName, receiver Value, accessor &Accessor) !Value {
	getter := accessor_function_value(accessor.getter)
	if getter.is_undefined() { return js_undefined() }
	mut receiver_uses_holder_cache := false
	if receiver.is_object() {
		receiver_object := receiver.as_object()
		receiver_uses_holder_cache = voidptr(receiver_object) == voidptr(object)
		if parent := receiver_object.prototype {
			receiver_uses_holder_cache = receiver_uses_holder_cache || voidptr(parent) == voidptr(object)
		}
	}
	if cached_key := accessor.cached_value_key {
		if receiver_uses_holder_cache {
			if cached := object.get_engine_private_property(cached_key) { return cached.value }
		}
	}
	result := vm.intrinsic_regexp_flag_value(getter, receiver) or {
		call(mut vm, getter, accessor_this_value(getter, receiver), []Value{})!
	}
	if receiver_uses_holder_cache {
		if cached_key := accessor.cached_value_key {
			current_index := object.find_own_property(key)
			if current_index >= 0 {
				value := object.stored_own_value(current_index)
				// A getter may delete or replace itself. Only the same Accessor
				// cell may publish the value under its private cache key.
				if value.is_accessor() && voidptr(value.as_accessor()) == voidptr(accessor) {
					mut holder := unsafe { &Object(object) }
					holder.set_engine_private_property(cached_key, result)
				}
			}
		}
	}
	return result
}

// 10.1.9 [[Set]] ( P, V, Receiver ), https://tc39.es/ecma262/#sec-ordinary-object-internal-methods-and-internal-slots-set-p-v-receiver
// 10.1.9.2 OrdinarySetWithOwnDescriptor.
pub fn (mut object Object) internal_set(mut vm VM, key PropertyName, value Value, receiver Value) !bool {
	assert !value.is_special_empty_value() && !receiver.is_special_empty_value()
	vm.note_intrinsic_mutation(voidptr(object))
	if proxy := object.exotic_slots.proxy_object { return proxy.set(mut vm, key, value, receiver) }
	if vm.did_reach_stack_space_limit() {
		return vm.throw_error_type(.internal_error, .call_stack_size_exceeded)
	}
	if receiver.is_object() && voidptr(receiver.as_object()) == voidptr(&object) {
		if legacy := object.exotic_object_slots().legacy_platform_object {
			if key.is_number() {
				if setter := legacy.indexed_setter {
					setter.set_indexed_property(mut vm, key.number, value)!
					return true
				}
			}
			if !key.is_symbol() {
				if setter := legacy.named_setter {
					setter.set_named_property(mut vm, legacy_property_name(key), value)!
					return true
				}
			}
		}
	}
	if mut array := object.exotic_object_slots().typed_array {
		if index := typed_array_property_index(key) {
			if same_value(Value.from_object(&object), receiver) {
				typed_array_set_element(mut vm, mut array, index, value)!
				return true
			}
			if !is_valid_integer_index(array, index) { return true }
		}
	}
	// Ordinary holders cannot run author code while selecting an own cell.
	// Read the live cell on every write and keep foreign/exotic receivers on
	// OrdinarySetWithOwnDescriptor's checked define-property path.
	if use_direct_accessor_dispatch() && object.exotic_object_slots().host_properties == none
		&& object.exotic_object_slots().legacy_platform_object == none && object.exotic_object_slots().typed_array == none
		&& object.array_object == none && object.exotic_slots.string_object == none
		&& object.exotic_slots.arguments_object == none {
		index := object.find_own_property(key)
		if index >= 0 {
			property := object.own_property_at(index)
			if property.value.is_accessor() {
				setter := accessor_function_value(property.value.as_accessor().setter)
				if setter.is_undefined() { return false }
				vm.record_direct_accessor_dispatch(true)
				call(mut vm, setter, accessor_this_value(setter, receiver), [value])!
				return true
			}
			if receiver.is_object() && voidptr(receiver.as_object()) == voidptr(&object) {
				if !property.writable { return false }
				object.set_own_property_value(index, value)
				return true
			}
		} else if parent := object.prototype {
			if receiver.is_object() && voidptr(receiver.as_object()) == voidptr(&object) {
				added := object.set_absent_own_data_property(key, value)
				if added != absent_own_set_unhandled { return added == absent_own_set_added }
			}
			mut parent_object := unsafe { &Object(parent) }
			return parent_object.internal_set(mut vm, key, value, receiver)
		}
	}
	descriptor := object.internal_get_own_property(key) or {
		if parent := object.prototype {
			mut parent_object := unsafe { &Object(parent) }
			return parent_object.internal_set(mut vm, key, value, receiver)
		}
		PropertyDescriptor{
			value:        js_undefined()
			writable:     true
			enumerable:   true
			configurable: true
		}
	}
	if descriptor.is_accessor_descriptor() {
		setter := descriptor.setter or { js_undefined() }
		if setter.is_undefined() { return false }
		call(mut vm, setter, accessor_this_value(setter, receiver), [value])!
		return true
	}
	if !(descriptor.writable or { false }) { return false }
	if !receiver.is_object() {
		return false
	}
	mut receiver_object := receiver.as_object()
	if existing := receiver_object.get_own_property_checked(mut vm, key)!.descriptor {
		if existing.is_accessor_descriptor() || !(existing.writable or { false }) {
			return false
		}
		return receiver_object.internal_define_own_property(mut vm, key, PropertyDescriptor{
			value: value
		})
	}
	return receiver_object.create_data_property(mut vm, key, value)
}

// 10.1.10 [[Delete]] ( P ), https://tc39.es/ecma262/#sec-ordinary-object-internal-methods-and-internal-slots-delete-p
pub fn (mut object Object) internal_delete(key PropertyName) bool {
	if key.is_number() {
		if legacy := object.exotic_object_slots().legacy_platform_object {
			if indexed := legacy.indexed_properties {
				return !indexed.is_supported_property_index(key.number)
			}
		}
	}
	if array := object.exotic_object_slots().typed_array {
		if index := typed_array_property_index(key) { return !is_valid_integer_index(array, index) }
	}
	if descriptor := object.internal_get_own_property(key) {
		if !(descriptor.configurable or { false }) { return false }
	}
	index := object.find_own_property(key)
	if index < 0 {
		return true
	}
	if !object.own_property_at(index).configurable {
		return false
	}
	object.delete_own_property_at(index)
	if mut arguments := object.exotic_slots.arguments_object {
		arguments.unmap(key)
	}
	return true
}

// 7.3.12 HasProperty ( O, P ), https://tc39.es/ecma262/#sec-hasproperty
pub fn (object &Object) has_property(key PropertyName) bool {
	return object.internal_has_property(key)
}

// 7.3.13 HasOwnProperty ( O, P ), https://tc39.es/ecma262/#sec-hasownproperty
pub fn (object &Object) has_own_property(key PropertyName) bool {
	// Objects that share the empty exotic record and are not arrays answer from
	// own-property storage. Host descriptors, virtual length/indexed properties
	// and every other exotic kind require the full lookup.
	if voidptr(object.exotic_slots) == voidptr(empty_exotic_object_slots)
		&& object.array_object == none {
		return object.find_own_property(key) >= 0
	}
	return object.internal_get_own_property(key) != none
}

// Object.cpp::get_without_side_effects: diagnostics inspect stored values,
// including internal Accessor cells, without invoking callable properties.
pub fn (object &Object) get_without_side_effects(key PropertyName) Value {
	mut current := ?&Object(object)
	for {
		holder := current or { return js_special_empty_value() }
		if array := holder.array_object {
			if key.is_length_property() {
				return Value.from_f64(f64(array.length))
			}
		}
		index := holder.find_own_property(key)
		if index >= 0 { return holder.own_property_value(index) }
		current = holder.prototype
	}
	return js_special_empty_value()
}

// 7.3.2 Get ( O, P ), https://tc39.es/ecma262/#sec-get-o-p
pub fn (object &Object) get(mut vm VM, key PropertyName) !Value {
	return object.internal_get(mut vm, key, Value.from_object(object))
}

// 7.3.4 Set ( O, P, V, Throw ), https://tc39.es/ecma262/#sec-set-o-p-v-throw
pub fn (mut object Object) set(mut vm VM, key PropertyName, value Value, throw_exceptions ShouldThrowExceptions) ! {
	success := object.internal_set(mut vm, key, value, Value.from_object(object))!
	if !success && throw_exceptions == .yes {
		return vm.throw_error_type(.type_error, .object_set_returned_false)
	}
}

// 7.3.5 CreateDataProperty ( O, P, V ), https://tc39.es/ecma262/#sec-createdataproperty
pub fn (mut object Object) create_data_property(mut vm VM, key PropertyName, value Value) !bool {
	return object.internal_define_own_property(mut vm, key, PropertyDescriptor{
		value:        value
		writable:     true
		enumerable:   true
		configurable: true
	})
}

// 7.3.7 CreateDataPropertyOrThrow ( O, P, V ), https://tc39.es/ecma262/#sec-createdatapropertyorthrow
pub fn (mut object Object) create_data_property_or_throw(mut vm VM, key PropertyName, value Value) !bool {
	success := object.create_data_property(mut vm, key, value)!
	if !success {
		return vm.throw_error_type(.type_error, .object_define_own_property_returned_false)
	}
	return success
}

// 7.3.9 DefinePropertyOrThrow ( O, P, desc ), https://tc39.es/ecma262/#sec-definepropertyorthrow
pub fn (mut object Object) define_property_or_throw(mut vm VM, key PropertyName, descriptor PropertyDescriptor) ! {
	success := object.internal_define_own_property(mut vm, key, descriptor)!
	if !success {
		return vm.throw_error_type(.type_error, .object_define_own_property_returned_false)
	}
}

// 7.3.10 DeletePropertyOrThrow ( O, P ), https://tc39.es/ecma262/#sec-deletepropertyorthrow
pub fn (mut object Object) delete_property_or_throw(mut vm VM, key PropertyName) ! {
	success := object.delete_checked(mut vm, key)!
	if !success {
		return vm.throw_error_type(.type_error, .object_delete_returned_false)
	}
}

@[inline]
fn (object &Object) own_property_value(index int) Value {
	if object.has_lazy_function_prototype(index) {
		mut holder := unsafe { &Object(object) }
		return holder.materialize_function_prototype(index)
	}
	return object.stored_own_value(index)
}

@[inline]
fn (mut object Object) set_own_property_value(index int, value Value) {
	if object.property_shape != unsafe { nil } {
		unsafe { (&Value(object.properties.data))[index] = value }
	} else {
		unsafe {
			property := &OwnProperty(object.properties.data) + index
			property.value = value
			property.lazy_function_prototype = false
		}
	}
}

// Object::define_direct_property: installs a data property without validation.
// define_direct_property() for a key the caller has just created the object
// without, such as a new function's length, name and prototype: skip the
// lookup that would only confirm it is absent.
fn (mut object Object) define_absent_property(key PropertyName, value Value, attributes u8) {
	$if test {
		assert object.find_own_property(key) < 0
	}
	if object.array_object != none || object.slots.indexed_properties != none {
		object.define_direct_property(key, value, attributes)
		return
	}
	object.append_own_property(own_property_record(key, value, attributes))
}

pub fn (mut object Object) define_direct_property(key PropertyName, value Value, attributes u8) {
	// Look the key up before growing an array's length: an index at or above
	// the length is known to be absent without scanning the property vector.
	index := object.find_own_property(key)
	if mut array := object.array_object {
		// Object.cpp::storage_set/indexed_put grows the magical array length
		// even when an engine-private caller bypasses descriptor validation.
		assert !key.is_length_property()
		if key.is_number() && key.number >= array.length { array.length = key.number + 1 }
	}
	property := own_property_record(key, value, attributes)
	if index >= 0 {
		object.replace_own_property(index, property)
		return
	}
	object.append_own_property(property)
}
