module libjs

import math

fn test_strict_equality_identity_fast_path_preserves_numeric_semantics() {
	mut vm := VM.create()
	text := Value.from_string(vm.create_string_from_str('identity'))
	assert is_strictly_equal(text,text)
	assert is_strictly_equal(text,Value.from_string(vm.create_string_from_str('identity')))
	assert is_strictly_equal(js_undefined(),js_undefined())
	assert is_strictly_equal(Value.from_i32(-17),Value.from_i32(-17))
	assert is_strictly_equal(Value.from_f64(-0.0),Value.from_i32(0))
	assert !is_strictly_equal(Value.from_f64(math.nan()),Value.from_f64(math.nan()))
	assert !is_strictly_equal(Value.from_i32(17),Value.from_i32(-17))
	assert !is_strictly_equal(js_special_empty_value(),js_special_empty_value())
}
