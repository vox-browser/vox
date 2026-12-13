module libjs

import os

const native_packed_named_reads = os.getenv('VOX_LIBJS_NATIVE_PACKED_NAMED_READS') != '0'
const native_packed_computed_names = os.getenv('VOX_LIBJS_NATIVE_PACKED_COMPUTED_NAMES') != '0'

struct NativePackedNamedLayout {
	executable u64
	property_hints_data u64
	property_hints_length u64
	expected_exotic_slots u64
	computed_names u64
	activity u64
	exotic_slots u64
	shape u64
	dense_array u64
	values_data u64
	values_length u64
	metadata_data u64
	metadata_length u64
	metadata_size u64
	key_kind u64
	key_string u64
	string_length u64
	string_units u64
	hits u64
	computed_hits u64
	string_prototype u64
	metadata_key u64
	name_kind u64
	name_string u64
	own_size u64
	own_key u64
	own_value u64
	own_lazy u64
}

fn native_packed_named_layout() NativePackedNamedLayout {
	invocation := NativeInvocation{vm: unsafe { nil }, executable: unsafe { nil }}
	executable := Executable{}
	object := Object{}
	shape := PropertyShape{cache: unsafe { nil }}
	metadata := PropertyMetadata{}
	name := Utf16String{}
	activity := NativeCodeActivity{}
	property_name := PropertyName{}
	own := OwnProperty{}
	return NativePackedNamedLayout{
		executable: u64(&invocation.executable) - u64(&invocation)
		property_hints_data: u64(&executable.property_hints.data) - u64(&executable)
		property_hints_length: u64(&executable.property_hints.len) - u64(&executable)
		expected_exotic_slots: u64(&invocation.packed_named_exotic_slots) - u64(&invocation)
		computed_names: u64(&invocation.packed_computed_names) - u64(&invocation)
		activity: u64(&invocation.activity) - u64(&invocation)
		exotic_slots: u64(&object.exotic_slots) - u64(&object)
		shape: u64(&object.property_shape) - u64(&object)
		dense_array: u64(&shape.dense_array) - u64(&shape)
		values_data: u64(&object.properties.data) - u64(&object)
		values_length: u64(&object.properties.len) - u64(&object)
		metadata_data: u64(&shape.metadata.data) - u64(&shape)
		metadata_length: u64(&shape.metadata.len) - u64(&shape)
		metadata_size: sizeof(PropertyMetadata)
		key_kind: u64(&metadata.key.kind) - u64(&metadata)
		key_string: u64(&metadata.key.string_value) - u64(&metadata)
		string_length: u64(&name.count) - u64(&name)
		string_units: u64(&name.units) - u64(&name)
		hits: u64(&activity.native_packed_named_hits) - u64(&activity)
		computed_hits: u64(&activity.native_packed_computed_name_hits) - u64(&activity)
		string_prototype: u64(&invocation.packed_string_prototype) - u64(&invocation)
		metadata_key: u64(&metadata.key) - u64(&metadata)
		name_kind: u64(&property_name.kind) - u64(&property_name)
		name_string: u64(&property_name.string_value) - u64(&property_name)
		own_size: sizeof(OwnProperty)
		own_key: u64(&own.key) - u64(&own)
		own_value: u64(&own.value) - u64(&own)
		own_lazy: u64(&own.lazy_function_prototype) - u64(&own)
	}
}

fn native_packed_named_helpers() string {
	layout := native_packed_named_layout()
	// Check the current executable's hint, key and receiver on every read.
	// The fallback owns the original budget slot and may run JavaScript.
	return 'static inline const void *named_pointer(const void *base,size_t offset) {
 const void *p; memcpy(&p,(const char*)base+offset,sizeof(p)); return p;
}
static inline int${sizeof(int) * 8}_t named_length(const void *base,size_t offset) {
 int${sizeof(int) * 8}_t n; memcpy(&n,(const char*)base+offset,sizeof(n)); return n;
}
static inline int packed_named_step(void *state,const uint32_t *plan,NV *values,
 uint64_t *budget,uint8_t limited,uint64_t *fast_steps,int computed) {
 if(computed && !*((const uint8_t*)state+${layout.computed_names})) return 0;
 const void *expected=named_pointer(state,${layout.expected_exotic_slots});
 if(!expected || budget_empty(budget,limited)) return 0;
 NV key=values[plan[2]];
 if(computed && tag(key)!=${int(ValueTag.string)}) return 0;
 NV object=values[plan[1]];
 /* A primitive string reads String.prototype: its own properties are length
    and indices, which the key checks below leave to the VM. The exotic record
    of the prototype is that of its own empty string. */
 int string_receiver=tag(object)==${int(ValueTag.string)};
 if(string_receiver) {
  const void *prototype=named_pointer(state,${layout.string_prototype});
  if(!prototype) return 0;
  object=(NV){ (void*)prototype };
 } else if(tag(object)!=${int(ValueTag.object)}) return 0;
 const void *shape=named_pointer(object.bits,${layout.shape});
 /* String.prototype may keep own-property records instead of a shape. */
 if((!shape && !string_receiver) || (shape && *((const uint8_t*)shape+${layout.dense_array})) ||
    (!string_receiver && named_pointer(object.bits,${layout.exotic_slots})!=expected)) return 0;
 const void *executable=named_pointer(state,${layout.executable});
 uint32_t pc=plan[0];
 if(pc>=(uint64_t)named_length(executable,${layout.property_hints_length})) return 0;
 const uint32_t *hints=named_pointer(executable,${layout.property_hints_data});
 uint32_t position=hints[pc];
 if(position>=${inherited_property_hint}u ||
    position>=(uint64_t)named_length(object.bits,${layout.values_length}) ||
    (shape && position>=(uint64_t)named_length(shape,${layout.metadata_length}))) return 0;
 NV value;
 const char *key_name;
 if(shape) {
  const NV *stored=named_pointer(object.bits,${layout.values_data});
  value=stored[position];
  key_name=(const char*)named_pointer(shape,${layout.metadata_data})+(size_t)position*${layout.metadata_size}+${layout.metadata_key};
 } else {
  const char *record=(const char*)named_pointer(object.bits,${layout.values_data})+(size_t)position*${layout.own_size};
  if(record[${layout.own_lazy}]) return 0;
  memcpy(&value,record+${layout.own_value},sizeof(value));
  key_name=record+${layout.own_key};
 }
 if(NV_IS_EMPTY(value) || (uintptr_t)value.bits==${lazy_function_prototype_bits} || tag(value)==${int(ValueTag.accessor)}) return 0;
 if(!computed && tag(key)!=${int(ValueTag.string)}) return 0;
 if((uint8_t)key_name[${layout.name_kind}]!=${int(PropertyNameKind.string_key)}) return 0;
 const void *name=named_pointer(key_name,${layout.name_string});
 if(!name) return 0;
 int${sizeof(int) * 8}_t n=string_length(key);
 if(n!=named_length(name,${layout.string_length})) return 0;
 const uint16_t *key_units=string_data(key);
 const uint16_t *name_units=named_pointer(name,${layout.string_units});
 /* Leave numeric-name normalization and virtual array properties to the VM. */
 static const uint16_t length_name[]={108,101,110,103,116,104};
 if(n && ((unsigned)(key_units[0]-48)<=9 || (n==6 && key_units[0]==108 &&
    !memcmp(key_units,length_name,sizeof(length_name))))) return 0;
 if(n && key_units!=name_units && memcmp(key_units,name_units,(size_t)n*sizeof(uint16_t))) return 0;
 budget_step(budget,limited,fast_steps);
 values[plan[3]]=value;
 if(fast_steps) {
  char *activity=(char*)named_pointer(state,${layout.activity});
  if(activity) {
   ++*(uint64_t*)(activity+${layout.hits});
   if(computed) ++*(uint64_t*)(activity+${layout.computed_hits});
  }
 }
 return 1;
}'
}
