module libjs

// A product of two signed 32-bit values fits in i64. Converting the exact
// result once gives the same rounding as the JavaScript Number operation.
// Multiplication also observes the sign of zero.
@[inline]
fn tagged_integer_binary(left i32, right i32, op OpCode) Value {
	return match op {
		.add { value_from_exact_integer(i64(left) + i64(right)) }
		.sub { value_from_exact_integer(i64(left) - i64(right)) }
		.mul {
			product := i64(left) * i64(right)
			if product == 0 && (left < 0) != (right < 0) {
				value_from_double(-0.0)
			} else {
				value_from_exact_integer(product)
			}
		}
		.less_than { Value.from_bool(left < right) }
		.less_than_equals { Value.from_bool(left <= right) }
		.greater_than { Value.from_bool(left > right) }
		else { Value.from_bool(left >= right) }
	}
}

@[inline]
fn value_from_exact_integer(result i64) Value {
	small := i32(result)
	return if i64(small) == result { Value.from_i32(small) } else { value_from_double(f64(result)) }
}

@[inline]
fn record_interpreted_tagged_integer(mut vm VM) {
	if mut tier := vm.native_tier {
		if tier.diagnostics { tier.activity.interpreted_tagged_integer_steps++ }
	}
}
