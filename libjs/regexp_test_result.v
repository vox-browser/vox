module libjs

enum RegExpExecResultMode {
	full
	test_result
	match_text
}

$if test {
	__global regexp_test_results_disabled bool
	__global regexp_test_results_diagnostics bool
	__global regexp_test_results u64
	pub fn set_regexp_test_results_for_testing(enabled bool) {
		regexp_test_results_disabled = !enabled
	}
	pub fn diagnose_regexp_test_results_for_testing(enabled bool) u64 {
		previous := regexp_test_results
		regexp_test_results = 0
		regexp_test_results_diagnostics = enabled
		return previous
	}
}

fn use_partial_regexp_results() bool {
	$if test {
		if regexp_test_results_disabled { return false }
	}
	return true
}

fn regexp_prototype_exec_test(mut vm VM) !Value {
	regex := regexp_receiver(mut vm)!
	text := vm.argument(0).to_primitive_string(mut vm)!
	return regex.builtin_exec_partial(mut vm, text, .test_result)
}

fn regexp_prototype_exec_match_text(mut vm VM) !Value {
	regex := regexp_receiver(mut vm)!
	text := vm.argument(0).to_primitive_string(mut vm)!
	return regex.builtin_exec_partial(mut vm, text, .match_text)
}

fn (regex &RegExpObject) builtin_exec_partial(mut vm VM, text &PrimitiveString, mode RegExpExecResultMode) !Value {
	mut bounds := [i32(-1), -1]
	if !regex.match_into_slots(mut vm, text, mut bounds)! { return js_null() }
	if mode == .test_result { return Value.from_object(regex.object) }
	units := text.utf16.as_slice()[int(bounds[0])..int(bounds[1])]
	return Value.from_string(vm.create_string(Utf16String.from_units(units)))
}

fn regexp_exec_for_test(mut vm VM, object &Object, text &PrimitiveString) !Value {
	return regexp_exec_with_result(mut vm, object, text, .test_result)
}

// Lookup still precedes dispatch on every invocation, so overrides, getters,
// proxies and reentrant lastIndex conversions retain their ordinary behavior.
// A global match only observes the intrinsic result's first string.
fn regexp_exec_with_result(mut vm VM, object &Object, text &PrimitiveString, mode RegExpExecResultMode) !Value {
	partial := mode != .full && use_partial_regexp_results()
	exec := object.get(mut vm, regexp_exec_key)!
	mut result := js_null()
	if exec.is_function() {
		if partial {
			mut function := exec.as_function()
			if mut function is NativeFunction {
				if function.intrinsic_regexp_exec {
					$if test {
						if mode == .test_result && regexp_test_results_diagnostics { regexp_test_results++ }
					}
					behaviour := if mode == .test_result { regexp_prototype_exec_test } else { regexp_prototype_exec_match_text }
					return function.call_in_frame(mut vm, Value.from_object(object), [Value.from_string(text)], behaviour)
				}
			}
		}
		result = call(mut vm, exec, Value.from_object(object), [Value.from_string(text)])!
		if !result.is_object() && !result.is_null() {
			return vm.throw_error(.type_error, 'RegExp exec must return an object or null')
		}
	} else {
		mut regex := object.regexp_object() or { return vm.throw_error(.type_error, 'RegExp exec requires RegExp internal slots') }
		if partial {
			$if test {
				if mode == .test_result && regexp_test_results_diagnostics { regexp_test_results++ }
			}
			return regex.builtin_exec_partial(mut vm, text, mode)
		}
		result = regex.builtin_exec(mut vm, text)!
	}
	if mode == .match_text && !result.is_null() {
		return Value.from_string(result.as_object().get(mut vm, PropertyName.from_number(0))!.to_primitive_string(mut vm)!)
	}
	return result
}
