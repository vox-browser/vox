module libjs

import os

const native_packed_index_reads = os.getenv('VOX_LIBJS_NATIVE_PACKED_INDEX_READS') != '0'

$if test {
	__global native_indices_disabled bool
	pub fn set_native_indices_for_testing(enabled bool) { native_indices_disabled = !enabled }
}

fn use_native_indices() bool {
	$if test { if native_indices_disabled { return false } }
	return true
}

struct NativePackedIndexLayout {
	expected_exotic_slots u64
	activity             u64
	exotic_slots         u64
	shape                u64
	dense_array          u64
	length               u64
	data                 u64
	index_steps          u64
	packed_hits          u64
}

fn native_packed_index_layout() NativePackedIndexLayout {
	invocation := NativeInvocation{vm: unsafe { nil }, executable: unsafe { nil }}
	object := Object{}
	shape := PropertyShape{cache: unsafe { nil }}
	activity := NativeCodeActivity{}
	return NativePackedIndexLayout{
		expected_exotic_slots: u64(&invocation.packed_index_exotic_slots) - u64(&invocation)
		activity: u64(&invocation.packed_property_activity) - u64(&invocation)
		exotic_slots: u64(&object.exotic_slots) - u64(&object)
		shape: u64(&object.property_shape) - u64(&object)
		dense_array: u64(&shape.dense_array) - u64(&shape)
		length: u64(&object.properties.len) - u64(&object)
		data: u64(&object.properties.data) - u64(&object)
		index_steps: u64(&activity.native_index_steps) - u64(&activity)
		packed_hits: u64(&activity.native_packed_index_hits) - u64(&activity)
	}
}

fn native_index_helpers() string {
	sample := NativeInvocation{vm: unsafe { nil }, executable: unsafe { nil }}
	offset := uint(&sample.property_index_step) - uint(&sample)
	layout := native_packed_index_layout()
	// Only a validated compiler-owned invocation supplies the live slot
	// identity used by this read. The ordinary callback validates other plans.
	return 'typedef uint8_t (*IndexRead)(void*,void*,void*,void*);
_Static_assert(sizeof(IndexRead)==${sizeof(voidptr)}, "Index callback size");
/* A negative result leaves the numeric callback responsible for the read. */
static inline int packed_property_index(void *state,const uint32_t *plan,const NV *values,NV *out) {
 const void *expected;
 memcpy(&expected,(char*)state+${layout.expected_exotic_slots},sizeof(expected));
 if(!expected) return -1;
 uintptr_t key=(uintptr_t)values[plan[2]].bits;
 if(key<NV_DOUBLE_BIAS) return 0;
 const void *object=values[plan[1]].bits;
 uintptr_t bits=(uintptr_t)object;
 if(bits<NV_CELL_MIN || bits>=NV_DOUBLE_BIAS || *(const uint8_t*)object!=${int(ValueTag.object)}) return 0;
 if(key<NV_I32_TAG) return -1;
 const void *shape;
 memcpy(&shape,(const char*)object+${layout.shape},sizeof(shape));
 if(!shape || !*((const uint8_t*)shape+${layout.dense_array})) return -1;
 const void *slots;
 memcpy(&slots,(const char*)object+${layout.exotic_slots},sizeof(slots));
 if(slots!=expected) return -1;
 int${sizeof(int) * 8}_t length;
 memcpy(&length,(const char*)object+${layout.length},sizeof(length));
 uint32_t index=(uint32_t)key;
 if(index>=(uint64_t)length) return 0;
 const char *elements;
 memcpy(&elements,(const char*)object+${layout.data},sizeof(elements));
 NV value;
 memcpy(&value,elements+(size_t)index*sizeof(value),sizeof(value));
 if(NV_IS_EMPTY(value)) return -1;
 *out=value;
 char *activity;
 memcpy(&activity,(char*)state+${layout.activity},sizeof(activity));
 if(activity) {
  ++*(uint64_t*)(activity+${layout.index_steps});
  ++*(uint64_t*)(activity+${layout.packed_hits});
 }
 return 1;
}
static int property_index(void *state,void *plan,void *values,NV *out) {
 int packed=packed_property_index(state,plan,values,out);
 if(packed>=0) return packed;
 IndexRead fn; memcpy(&fn,(char*)state+${offset},sizeof(fn));
 return fn && fn(state,plan,values,out);
}'
}

fn native_index_candidate(instruction Instruction, executable &Executable) bool {
	if !use_native_indices() || instruction.op != .get_property { return false }
	kind := instruction.rhs.operand_type() or { return false }
	if kind != .constant { return true }
	index := instruction.rhs.index()
	return index < u32(executable.constants.len) && executable.constants[index].is_number()
}

fn native_index_instruction(instruction Instruction, executable &Executable, pc u32) string {
	if !native_index_candidate(instruction, executable) { return '' }
	plan := native_property_plan(instruction, executable, pc) or { return '' }
	dst := instruction.dst.slot(executable, 0, true) or { return '' }
	return '{ static const uint32_t plan[]={${plan}}; NV result; if(!property_index(state,(void*)plan,v,&result)) goto SLOW; BUDGET v[${dst}]=result; }'
}

// Only live own data cells qualify. Holes, inherited values, accessors, proxies
// and every exotic provider go through the ordinary property machinery.
fn native_index_read(opaque voidptr, opaque_plan voidptr, values voidptr, output voidptr) u8 {
	if !use_native_indices() || !use_native_property_reads() || !use_direct_property_reads() { return 0 }
	invocation := unsafe { &NativeInvocation(opaque) }
	executable := invocation.executable
	plan := unsafe { &u32(opaque_plan) }
	pc := unsafe { plan[0] }
	if pc >= u32(executable.instructions.len) { return 0 }
	instruction := &executable.instructions[pc]
	if instruction.op != .get_property || !native_property_layout_matches(executable, plan)
		|| instruction.lhs.raw != unsafe { plan[4] }
		|| instruction.rhs.raw != unsafe { plan[5] }
		|| instruction.dst.raw != unsafe { plan[6] } { return 0 }
	mut vm := invocation.vm
	frame := vm.current_context()
	if frame.values.data != values { return 0 }
	if unsafe { plan[1] >= u32(frame.values.len) || plan[2] >= u32(frame.values.len) || plan[3] >= u32(frame.values.len) } { return 0 }
	left := unsafe { (&Value(values))[plan[1]] }
	right := unsafe { (&Value(values))[plan[2]] }
	if !right.is_number() || !left.is_object() { return 0 }
	number := right.as_double()
	if !(number >= 0 && number < f64(0xffffffff)) { return 0 }
	index := u32(number)
	if f64(index) != number { return 0 }
	object := left.as_object()
	if object.exotic_slots.proxy_object != none || object.exotic_object_slots().host_properties != none || object.exotic_object_slots().typed_array != none
		|| object.exotic_slots.string_object != none || object.exotic_slots.arguments_object != none || object.exotic_object_slots().legacy_platform_object != none { return 0 }
	key := PropertyName.from_number(index)
	position := native_index_position(object, key)
	if position < 0 { return 0 }
	value := object.stored_own_value(position)
	if value.is_accessor() { return 0 }
	unsafe { *(&Value(output)) = value }
	if mut tier := vm.native_tier {
		if tier.diagnostics { tier.activity.native_index_steps++ }
	}
	return 1
}

fn native_index_position(object &Object, key PropertyName) int {
	if object.has_dense_array_properties() { return object.dense_array_property_position(key) }
	if object.properties.len < property_lookup_minimum() { return object.find_own_property_linear(key) }
	// Reuse an existing hint, validating its live key. A miss falls back instead
	// of allocating a hint table in this nonthrowing native operation.
	$if test { if property_lookup_hints_disabled_for_test { return -1 } }
	if hints := object.property_lookup_hints() {
		if position := hints.positions.get(property_lookup_hash(key)) {
			if position >= 0 && position < object.properties.len && object.own_key_at(position).equals(key) {
				$if test { if property_lookup_hints_diagnostic_for_test { property_lookup_hint_hits_for_test++ } }
				return position
			}
		}
	}
	return -1
}
