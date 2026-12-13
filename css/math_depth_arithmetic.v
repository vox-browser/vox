module css

// math-depth is stored in Vox's native 64-bit integer representation. Clamp
// inherited additions before evaluating them so extreme authored values cannot
// wrap either auto-add or add(<integer>).
fn saturating_math_depth_add(left i64, right i64) i64 {
	maximum := i64(9223372036854775807)
	minimum := i64(-9223372036854775807 - 1)
	if right > 0 && left > maximum - right {
		return maximum
	}
	if right < 0 && left < minimum - right {
		return minimum
	}
	return left + right
}
