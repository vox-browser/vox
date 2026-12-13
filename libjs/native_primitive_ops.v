module libjs

import os

const native_nullish_literal_equality = os.getenv('VOX_LIBJS_NATIVE_NULLISH_LITERAL_EQUALITY') == '1'
const native_dynamic_nullish_equality = os.getenv('VOX_LIBJS_NATIVE_DYNAMIC_NULLISH_EQUALITY') != '0'
const native_object_typeof = os.getenv('VOX_LIBJS_NATIVE_OBJECT_TYPEOF') != '0'
const native_type_name_count = 8

$if test {
	__global native_primitive_ops_disabled bool
	pub fn set_native_primitive_ops_for_testing(enabled bool) { native_primitive_ops_disabled = !enabled }
}

fn use_native_primitive_ops() bool {
	$if test { if native_primitive_ops_disabled { return false } }
	return true
}

// Disk entries may be shared by builds made with different V integer/array
// layouts. Source identity alone does not capture compiler layout decisions.
fn native_primitive_layout_identity() string {
	sample := PrimitiveString{}
	invocation := NativeInvocation{vm: unsafe { nil }, executable: unsafe { nil }}
	object := Object{}
	activity_offset, tagged_addition_offset := native_tagged_addition_layout()
	return '${sizeof(int)}:${uint(&sample.utf16.count) - uint(&sample)}:${uint(&sample.utf16.units) - uint(&sample)}:${uint(&invocation.primitive_type_names) - uint(&invocation)}:${uint(&invocation.property_read_step) - uint(&invocation)}:${sizeof(voidptr)}:${uint(&invocation.property_length_step) - uint(&invocation)}:${uint(&invocation.property_index_step) - uint(&invocation)}:${uint(&object.has_call) - uint(&object)}:${native_packed_index_layout()}:${native_packed_named_layout()}:${activity_offset}:${tagged_addition_offset}'
}

// Identify the literal side without treating a binding named `undefined` as
// a constant. Cache keys describe the slots rather than their contents, so
// generated code must check that the live literal side is still nullish.
@[inline]
fn native_nullish_literal(operand Operand, executable &Executable) bool {
	if operand.raw >> 29 != u32(OperandType.constant) { return false }
	index := operand.index()
	return index < u32(executable.constants.len) && executable.constants[index].is_nullish()
}

@[inline]
fn native_nullish_literal_operands(instruction Instruction, executable &Executable) ?[2]Operand {
	if !native_nullish_literal_equality || instruction.op !in [.loose_equals, .loose_inequals] {
		return none
	}
	if native_nullish_literal(instruction.rhs, executable) { return [instruction.lhs, instruction.rhs]! }
	if native_nullish_literal(instruction.lhs, executable) { return [instruction.rhs, instruction.lhs]! }
	return none
}

// Generated code reads immutable UTF-16 storage using offsets from this exact
// compiler layout. memcpy avoids alignment/aliasing assumptions. No realm cell
// address is embedded in the library; every string comes from its current frame.
fn native_primitive_helpers() string {
	sample := PrimitiveString{}
	length_offset := uint(&sample.utf16.count) - uint(&sample)
	data_offset := uint(&sample.utf16.units) - uint(&sample)
	invocation := NativeInvocation{vm: unsafe { nil }, executable: unsafe { nil }}
	types_offset := uint(&invocation.primitive_type_names) - uint(&invocation)
	object := Object{}
	call_offset := uint(&object.has_call) - uint(&object)
	return '
#include <string.h>
static int${sizeof(int) * 8}_t string_length(NV v) {
 int${sizeof(int) * 8}_t n; memcpy(&n,(char*)v.bits+${length_offset},sizeof(n)); return n;
}
static const uint16_t *string_data(NV v) {
 const uint16_t *data; memcpy(&data,(char*)v.bits+${data_offset},sizeof(data)); return data;
}
static int primitive_truth(NV v) {
 uintptr_t bits=(uintptr_t)v.bits;
 if(bits<NV_CELL_MIN) return bits==${value_true_bits};
 if(bits>=NV_I32_TAG) return (uint32_t)bits!=0;
 if(bits>=NV_DOUBLE_BIAS) {
  uint64_t magnitude=(bits-NV_DOUBLE_BIAS)&UINT64_C(${value_f64_magnitude_mask});
  return magnitude!=0 && magnitude<=UINT64_C(${value_f64_infinity_bits});
 }
 switch(*(const uint8_t*)v.bits) {
 case ${int(ValueTag.string)}: return string_length(v)!=0;
 case ${int(ValueTag.symbol)}: case ${int(ValueTag.object)}: case ${int(ValueTag.accessor)}: return 1;
 case ${int(ValueTag.bigint)}: return -1;
 default: return 0;
 }
}
static int string_equal(NV a,NV b) {
 if(a.bits==b.bits) return 1;
 int${sizeof(int) * 8}_t n=string_length(a);
 if(n!=string_length(b)) return 0;
 if(!n) return 1;
 return memcmp(string_data(a),string_data(b),(size_t)n*sizeof(uint16_t))==0;
}
static int string_order(NV a,NV b) {
 if(a.bits==b.bits) return 0;
 size_t m=string_length(a),n=string_length(b),common=m<n?m:n;
 const uint16_t *x=string_data(a),*y=string_data(b);
 for(size_t i=0;i<common;i++) if(x[i]!=y[i]) return x[i]<y[i]?-1:1;
 return (m>n)-(m<n);
}
static void *primitive_typeof(void *state,NV v) {
 void *const *names; memcpy(&names,(char*)state+${types_offset},sizeof(names));
 if(!names) return 0;
 switch(tag(v)) {
 case ${int(ValueTag.undefined)}: return names[0];
 case ${int(ValueTag.null)}: return names[1];
 case ${int(ValueTag.boolean)}: return names[2];
 case ${int(ValueTag.int32)}: case ${int(ValueTag.double)}: return names[3];
 case ${int(ValueTag.string)}: return names[4];
 case ${int(ValueTag.symbol)}: return names[5];
 case ${int(ValueTag.bigint)}: return names[6];
 case ${int(ValueTag.object)}:
  if(!names[7]) return 0;
  return *((const uint8_t*)v.bits+${call_offset}) ? names[7] : names[1];
 default: return 0;
 }
}
static int primitive_equal(NV a,NV b) {
 if(number(a)&&number(b)) return decoded_number(a)==decoded_number(b);
 if(tag(a)!=tag(b)) return 0;
 switch(tag(a)) {
 case ${int(ValueTag.undefined)}: case ${int(ValueTag.null)}: return 1;
 case ${int(ValueTag.boolean)}: return a.bits==b.bits;
 case ${int(ValueTag.string)}: return string_equal(a,b);
 case ${int(ValueTag.symbol)}: case ${int(ValueTag.object)}: return a.bits==b.bits;
 default: return 0;
 }
}
static inline int primitive_loose_equal(NV a,NV b,int allow_dynamic_nullish) {
 int a_nullish=NV_IS_NULLISH(a), b_nullish=NV_IS_NULLISH(b);
 /* The VM resolves a nullish operand before object or BigInt coercion. */
 if(a_nullish || b_nullish) {
  if(a_nullish && b_nullish) return 1;
  return allow_dynamic_nullish ? 0 : -1;
 }
 uint8_t a_tag=tag(a), b_tag=tag(b);
 if(a_tag==${int(ValueTag.bigint)} || b_tag==${int(ValueTag.bigint)}) return -1;
 if(a_tag!=b_tag && !(number(a)&&number(b))) return -1;
 return primitive_equal(a,b);
}
static inline int primitive_strict_equal(NV a,NV b) {
 uintptr_t x=(uintptr_t)a.bits, y=(uintptr_t)b.bits;
 if((x&y)>=NV_I32_TAG || x<NV_CELL_MIN || y<NV_CELL_MIN) return x==y;
 if(x>=NV_DOUBLE_BIAS || y>=NV_DOUBLE_BIAS)
  return x>=NV_DOUBLE_BIAS && y>=NV_DOUBLE_BIAS && decoded_number(a)==decoded_number(b);
 uint8_t kind=*(const uint8_t*)a.bits;
 if(kind!=*(const uint8_t*)b.bits) return 0;
 switch(kind) {
 case ${int(ValueTag.bigint)}: return -1;
 case ${int(ValueTag.string)}: return string_equal(a,b);
 case ${int(ValueTag.symbol)}: case ${int(ValueTag.object)}: return x==y;
 default: return 0;
 }
}
'
}

fn native_primitive_equality(op OpCode, left string, right string, destination string, dynamic_nullish string) string {
	if op in [.strict_equals, .strict_inequals] {
		negate := if op == .strict_inequals { '!' } else { '' }
		// The VM compares equal-tag BigInt operands and handles empty slots.
		return 'if(NV_IS_EMPTY(${right})) goto SLOW;\n{ int equal=primitive_strict_equal(${left},${right}); if(equal<0) goto SLOW; BUDGET ${destination}=boolean(${negate}equal); }'
	}
	negate := if op == .loose_inequals { '!' } else { '' }
	// Cross-type coercion (including author hooks) remains in the VM.
	return 'if(NV_IS_EMPTY(${right})) goto SLOW;\n{ int equal=primitive_loose_equal(${left},${right},${dynamic_nullish}); if(equal<0) goto SLOW; BUDGET ${destination}=boolean(${negate}equal); }'
}

// Created outside execution, then kept fixed and rooted for the VM lifetime.
// Native libraries obtain current-VM cells through invocation state, never
// through addresses retained from compilation or another realm/process.
fn (mut vm VM) ensure_native_type_names() {
	if vm.native_type_names.len == native_type_name_count { return }
	mut names := []&PrimitiveString{cap: native_type_name_count}
	for spelling in ['undefined', 'object', 'boolean', 'number', 'string', 'symbol', 'bigint'] {
		names << vm.create_string_from_str(spelling)
	}
	// A null function entry keeps object operands in the VM while the
	// same compiled body continues to handle the primitive types.
	names << if native_object_typeof { vm.cached_strings.function } else { unsafe { nil } }
	vm.native_type_names = names
}
