module libjs

import os
import platform

const keep_call_binding_allocations = os.getenv('VOX_LIBJS_KEEP_CALL_BINDING_ALLOCATIONS') == '1'
const use_simple_parameter_plan = os.getenv('VOX_LIBJS_SIMPLE_PARAMETER_PLAN') != '0'

struct SimpleCallParameter {
	slot i64 = -1
	name Utf16String
}

// Where call_body() stores each register parameter and which function-scope
// var names still need environment bindings. Complex lists also keep their
// bound names in declaration order for the TDZ setup. Closure instances share
// the plan with their compiled body. Reloading its register metadata rebuilds it.
@[heap]
struct FunctionCallPlan {
	// Releasing and restoring syntax leaves these declarations unchanged.
	function_data    &JsFunctionData
	bindings         voidptr
	count            int
	parameter_slots  []i64
	simple_bindings   []SimpleCallParameter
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
			&& (if use_simple_parameter_plan {
				voidptr(plan.function_data) == voidptr(function.data)
			} else { plan.parameter_slots.len == function.data.parameter_list().len }) {
			return plan
		}
	}
	return function.build_call_plan(executable)
}

fn (function &ECMAScriptFunction) build_call_plan(executable &Executable) &FunctionCallPlan {
	persistent := platform.enter_persistent()
	simple := function.data.simple_parameters()
	parameters := function.data.parameter_list()
	mut slots := []i64{len: parameters.len, init: -1}
	// parameter_register(): the first binding for each parameter index.
	for binding in executable.function_register_bindings {
		index := binding.parameter_index
		if index >= 0 && index < slots.len && slots[index] < 0 { slots[index] = i64(binding.slot) }
	}
	mut simple_bindings := []SimpleCallParameter{}
	if use_simple_parameter_plan && simple {
		simple_bindings = []SimpleCallParameter{cap: parameters.len}
		for index, parameter in parameters {
			slot := slots[index]
			simple_bindings << SimpleCallParameter{
				slot: slot
				// Environment names must outlive the optional syntax arena.
				name: if slot < 0 { (parameter.binding as IdentifierBinding).identifier.name.clone() } else { Utf16String.new() }
			}
		}
	}
	mut variables := []Utf16String{}
	for binding in executable.global_bindings {
		if !executable.variable_in_register(binding.name) { variables << binding.name }
	}
	mut parameter_names := []Utf16String{}
	if !simple && function.data.released {
		parameter_names = function.data.released_bound_names.clone()
	} else if !simple && !keep_call_binding_allocations {
		for parameter in parameters {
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
		function_data:    function.data
		bindings:         executable.function_register_bindings.data
		count:            executable.function_register_bindings.len
		parameter_slots:  slots
		simple_bindings:   simple_bindings
		parameter_names:  parameter_names
		environment_vars: variables
		simple_parameters: simple
	}
	platform.leave_persistent(persistent)
	mut owner := unsafe { &Executable(executable) }
	owner.call_plan = plan
	return plan
}

fn (plan &FunctionCallPlan) initialize_simple_parameters(mut vm VM, mut frame ExecutionContext,
	mut environment FunctionEnvironment, local_index_base u32, arguments []Value) ! {
	mut values := unsafe { &Value(frame.values.data) }
	for index, binding in plan.simple_bindings {
		value := if index < arguments.len { arguments[index] } else { js_undefined() }
		if binding.slot < 0 {
			environment.initialize_call_parameter(mut vm, binding.name, value)!
			continue
		}
		$if test {
			if register_call_metadata_diagnostics { register_call_metadata_reads++ }
		}
		destination := local_index_base + u32(binding.slot)
		if destination >= u32(frame.values.len) { panic('Parameter register is outside its frame') }
		unsafe { values[destination] = value }
	}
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
