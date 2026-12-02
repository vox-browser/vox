module libjs

// Native frames alias the interpreter's Value slots. Share the encoding
// constants with V and keep cell addresses unchanged across the boundary.
fn native_value_helpers() string {
	return '
#define NV_CELL_MIN UINT64_C(${value_cell_min})
#define NV_DOUBLE_BIAS UINT64_C(${value_double_bias})
#define NV_I32_TAG UINT64_C(${value_i32_tag})
#define NV_NAN_BITS UINT64_C(${value_nan_bits})
#define NV_IS_EMPTY(v) ((uintptr_t)(v).bits==UINT64_C(${value_empty_bits}))
#define NV_IS_NULLISH(v) (((uintptr_t)(v).bits & ~UINT64_C(${value_null_bits}))==0)
static inline NV immediate(uint64_t bits) { return (NV){ (void*)(uintptr_t)bits }; }
static inline int number(NV v) { return (uintptr_t)v.bits>=NV_DOUBLE_BIAS; }
static inline uint8_t tag(NV v) {
 uintptr_t bits=(uintptr_t)v.bits;
 if(bits>=NV_DOUBLE_BIAS) return bits>=NV_I32_TAG ? ${int(ValueTag.int32)} : ${int(ValueTag.double)};
 if(bits>=NV_CELL_MIN) return *(const uint8_t*)v.bits;
 if(bits==0) return ${int(ValueTag.undefined)};
 if(bits==${value_empty_bits}) return ${int(ValueTag.empty)};
 if(bits==${value_null_bits}) return ${int(ValueTag.null)};
 return ${int(ValueTag.boolean)};
}
static inline double decoded_number(NV v) {
 uint64_t bits=(uintptr_t)v.bits;
 if(bits>=NV_I32_TAG) return (int32_t)(uint32_t)bits;
 double result;
 bits-=NV_DOUBLE_BIAS;
 memcpy(&result,&bits,sizeof(result));
 return result;
}
static inline NV num(double x) {
 if(x>=-2147483648.0 && x<=2147483647.0 && x==(int32_t)x && !(x==0 && signbit(x)))
  return immediate(NV_I32_TAG | (uint32_t)(int32_t)x);
 uint64_t bits;
 memcpy(&bits,&x,sizeof(bits));
 return immediate((isnan(x) ? NV_NAN_BITS : bits)+NV_DOUBLE_BIAS);
}
static inline NV boolean(int x) { return immediate(x ? ${value_true_bits} : ${value_false_bits}); }
'
}
