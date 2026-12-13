module libjs

import os

const native_tagged_integer_addition = os.getenv('VOX_LIBJS_NATIVE_TAGGED_INTEGER_ADDITION') != '0'
// Compiled `%` on integral int32 operands uses the integer remainder
// (number_mod); =0 always calls fmod.
const native_integer_remainder = os.getenv('VOX_LIBJS_NATIVE_INTEGER_REMAINDER') != '0'

// ECMAScript discards the fraction and wraps the remaining bits. Keep shifts
// unsigned and reconstruct signed results without implementation-defined casts.
const native_number_helpers = '
static uint32_t uint32_bits(double n) {
 if(n > -2147483649.0 && n < 2147483648.0) return (uint32_t)(int32_t)n;
 if(!isfinite(n)) return 0;
 double bits=fmod(trunc(n),4294967296.0);
 return (uint32_t)(bits<0 ? bits+4294967296.0 : bits);
}
static int32_t signed_bits(uint32_t bits) {
 return bits<=INT32_MAX ? (int32_t)bits : -1-(int32_t)~bits;
}
static inline int numeric_add(NV lhs,NV rhs,NV *out,int tagged) {
 if(tagged && (((uintptr_t)lhs.bits & (uintptr_t)rhs.bits)>=NV_I32_TAG)) {
  int64_t sum=(int64_t)signed_bits((uint32_t)(uintptr_t)lhs.bits)
              +signed_bits((uint32_t)(uintptr_t)rhs.bits);
  *out=sum>=INT32_MIN && sum<=INT32_MAX ? immediate(NV_I32_TAG | (uint32_t)sum) : num((double)sum);
  return 2;
 }
 if(!number(lhs) || !number(rhs)) return 0;
 *out=num(decoded_number(lhs)+decoded_number(rhs));
 return 1;
}
static int32_t arithmetic_shift(uint32_t bits,uint32_t count) {
 return signed_bits(bits<=INT32_MAX ? bits>>count : ~(~bits>>count));
}
// Number::remainder. Integral int32 operands with a non-negative dividend
// (not -0, whose remainder keeps the sign) and a positive divisor take the
// integer remainder, which equals fmod there; every other case uses fmod.
static inline double number_mod(double dividend,double divisor) {
 if(dividend>=0 && divisor>0 && dividend<=2147483647.0 && divisor<=2147483647.0) {
  int32_t a=(int32_t)dividend, b=(int32_t)divisor;
  if((double)a==dividend && (double)b==divisor && !signbit(dividend)) return (double)(a%b);
 }
 return fmod(dividend,divisor);
}
// libm pow covers the Number cases apart from these ECMAScript NaNs.
static double number_pow(double base,double exponent) {
 if(isnan(exponent) || (isinf(exponent) && fabs(base)==1)) return NAN;
 return pow(base,exponent);
}
'

fn native_tagged_addition_layout() (u64, u64) {
	invocation := NativeInvocation{vm: unsafe { nil }, executable: unsafe { nil }}
	activity := NativeCodeActivity{}
	return u64(&invocation.activity) - u64(&invocation),
		u64(&activity.native_tagged_integer_additions) - u64(&activity)
}

fn native_tagged_addition_counters() string {
	activity_offset, counter_offset := native_tagged_addition_layout()
	// Only VM-owned budgeted diagnostic invocations supply this mode and
	// callback state. The generated entry also supports raw caller state.
	return 'static inline void count_tagged_addition(void *state,uint8_t limited,int kind) {
 if(kind!=2 || limited!=${native_limited_with_diagnostics}) return;
 char *activity;
 memcpy(&activity,(const char*)state+${activity_offset},sizeof(activity));
 if(activity) ++*(uint64_t*)(activity+${counter_offset});
}'
}

fn native_number_binary(op OpCode, left string, right string) string {
	if op in [.bitwise_and, .bitwise_or, .bitwise_xor, .left_shift, .right_shift, .unsigned_right_shift] {
		a := 'uint32_bits(${left})'
		b := 'uint32_bits(${right})'
		return match op {
			.bitwise_and { 'num(signed_bits(${a}&${b}))' }
			.bitwise_or { 'num(signed_bits(${a}|${b}))' }
			.bitwise_xor { 'num(signed_bits(${a}^${b}))' }
			.left_shift { 'num(signed_bits(${a}<<(${b}&31)))' }
			.right_shift { 'num(arithmetic_shift(${a},${b}&31))' }
			else { 'num(${a}>>(${b}&31))' }
		}
	}
	return match op {
		.mod_ { if native_integer_remainder { 'num(number_mod(${left},${right}))' } else { 'num(fmod(${left},${right}))' } }
		.exp { 'num(number_pow(${left},${right}))' }
		.add, .sub, .mul, .div { 'num(${left} ${native_number_operator(op)} ${right})' }
		else { 'boolean(${left} ${native_number_operator(op)} ${right})' }
	}
}
