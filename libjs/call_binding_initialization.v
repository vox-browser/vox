module libjs

import os

const fuse_call_parameter_initialization = os.getenv('VOX_LIBJS_FUSE_CALL_PARAMETER_INITIALIZATION') != '0'

$if test {
	__global direct_call_bindings_disabled bool
	__global direct_call_bindings_diagnostics bool
	__global direct_call_bindings u64
	pub fn set_direct_call_bindings_for_testing(enabled bool) {
		direct_call_bindings_disabled = !enabled
	}
	pub fn diagnose_direct_call_bindings_for_testing(enabled bool) u64 {
		previous := direct_call_bindings
		direct_call_bindings = 0
		direct_call_bindings_diagnostics = enabled
		return previous
	}
}

fn use_direct_call_bindings() bool {
	$if test {
		if direct_call_bindings_disabled { return false }
	}
	return true
}

// Simple parameters have already been evaluated by the caller. Resolve the
// live binding once; duplicate parameter names still overwrite in list order.
fn (mut environment FunctionEnvironment) initialize_call_parameter(mut vm VM, name Utf16String, value Value) ! {
	existing := environment.find_binding_index(name)
	index := if existing < 0 { environment.bindings.len } else { existing }
	environment.initialize_call_parameter_at(mut vm, name, value, index)!
}

fn (mut environment FunctionEnvironment) initialize_call_parameter_at(mut vm VM, name Utf16String, value Value, index int) ! {
	if index < environment.bindings.len {
		if environment.bindings[index].initialized {
			environment.set_mutable_binding_direct(mut vm, index, value, false)!
		} else {
			environment.initialize_binding_direct(mut vm, index, value, .normal)!
		}
	} else if fuse_call_parameter_initialization && !value.is_special_empty_value() {
		// The concrete function environment runs no code between creating
		// this binding and initializing it with the caller's value.
		environment.append_initialized_call_binding(name, value)
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.fused_call_parameter_bindings++ }
		}
		return
	} else {
		environment.create_mutable_binding(mut vm, name, false)!
		environment.initialize_binding_direct(mut vm, environment.bindings.len - 1, value, .normal)!
	}
	$if test {
		if direct_call_bindings_diagnostics { direct_call_bindings++ }
	}
}

fn (mut environment FunctionEnvironment) initialize_call_var(mut vm VM, name Utf16String) ! {
	if environment.find_binding_index(name) >= 0 { return }
	// There is no callback between appending this binding and initializing it.
	environment.create_mutable_binding(mut vm, name, false)!
	environment.initialize_binding_direct(mut vm, environment.bindings.len - 1, js_undefined(), .normal)!
	$if test {
		if direct_call_bindings_diagnostics { direct_call_bindings++ }
	}
}

// The caller has proved absence in this fresh environment. No code can run
// between CreateMutableBinding and InitializeBinding during call setup.
fn (mut environment FunctionEnvironment) append_initialized_call_var(name Utf16String) {
	environment.append_initialized_call_binding(name, js_undefined())
}

@[inline]
fn (mut environment FunctionEnvironment) append_initialized_call_binding(name Utf16String, value Value) {
	push_within_capacity(mut environment.bindings, DeclarativeBinding{
		name: name
		value: value
		mutable_: true
		initialized: true
	})
	environment.serial_number++
	$if test {
		if direct_call_bindings_diagnostics { direct_call_bindings++ }
	}
}
