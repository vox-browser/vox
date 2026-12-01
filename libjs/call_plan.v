module libjs

import os
import platform

const keep_call_binding_allocations = os.getenv('VOX_LIBJS_KEEP_CALL_BINDING_ALLOCATIONS') == '1'

// Where call_body() stores each register parameter and which function-scope
// var names still need environment bindings. Complex lists also keep their
// bound names in declaration order for the TDZ setup. Closure instances share
// the plan with their compiled body. Reloading its register metadata rebuilds it.
@[heap]
struct FunctionCallPlan {
	bindings         voidptr
	count            int
	parameter_slots  []i64
	parameter_names  []Utf16String
	environment_vars []Utf16String
	// JsFunctionData.simple_parameters() of the shared function data.
	simple_parameters bool
}

@[inline]
fn (function &ECMAScriptFunction) call_plan(executable &Executable) &FunctionCallPlan {
	if plan := executable.call_plan {
		if plan.bindings == executable.function_register_bindings.data
			&& plan.count == executable.function_register_bindings.len
			&& plan.parameter_slots.len == function.data.parameter_list().len {
			return plan
		}
	}
	return function.build_call_plan(executable)
}

fn (function &ECMAScriptFunction) build_call_plan(executable &Executable) &FunctionCallPlan {
	persistent := platform.enter_persistent()
	simple := function.data.simple_parameters()
	mut slots := []i64{len: function.data.parameter_list().len, init: -1}
	// parameter_register(): the first binding for each parameter index.
	for binding in executable.function_register_bindings {
		index := binding.parameter_index
		if index >= 0 && index < slots.len && slots[index] < 0 { slots[index] = i64(binding.slot) }
	}
	mut variables := []Utf16String{}
	for binding in executable.global_bindings {
		if !executable.variable_in_register(binding.name) { variables << binding.name }
	}
	mut parameter_names := []Utf16String{}
	if !simple && function.data.released {
		parameter_names = function.data.released_bound_names.clone()
	} else if !simple && !keep_call_binding_allocations {
		for parameter in function.data.parameter_list() {
			if parameter.binding is IdentifierBinding {
				parameter_names << *parameter.binding.identifier.name
			} else {
				collect_pattern_names((parameter.binding as BindingPatternBinding).pattern, mut parameter_names)
			}
		}
		// The compiled body can reuse this plan after the syntax arena is released.
		for mut name in parameter_names {
			name = name.clone()
		}
	}
	plan := &FunctionCallPlan{
		bindings:         executable.function_register_bindings.data
		count:            executable.function_register_bindings.len
		parameter_slots:  slots
		parameter_names:  parameter_names
		environment_vars: variables
		simple_parameters: simple
	}
	platform.leave_persistent(persistent)
	mut owner := unsafe { &Executable(executable) }
	owner.call_plan = plan
	return plan
}

// FunctionDeclarationInstantiation step 27's var bindings for a simple
// parameter list, initialized to undefined unless a parameter already bound it.
fn initialize_function_var(mut vm VM, mut environment FunctionEnvironment, name Utf16String) ! {
	if use_direct_call_bindings() {
		environment.initialize_call_var(mut vm, name)!
		return
	}
	if !environment.has_binding_named(name) {
		environment.create_mutable_binding(mut vm, name, false)!
		environment.initialize_binding(mut vm, name, js_undefined(), .normal)!
	}
}
