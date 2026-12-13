module libjs

import math.bits
import os
import platform

const keep_call_binding_allocations = os.getenv('VOX_LIBJS_KEEP_CALL_BINDING_ALLOCATIONS') == '1'
const use_simple_parameter_plan = os.getenv('VOX_LIBJS_SIMPLE_PARAMETER_PLAN') != '0'
const look_up_call_parameters = os.getenv('VOX_LIBJS_LOOK_UP_CALL_PARAMETERS') == '1'
const look_up_call_vars = os.getenv('VOX_LIBJS_LOOK_UP_CALL_VARS') == '1'
const cache_arguments_binding = os.getenv('VOX_LIBJS_CACHE_ARGUMENTS_BINDING') != '0'
const compact_dense_parameter_plans = os.getenv('VOX_LIBJS_COMPACT_DENSE_PARAMETER_PLANS') != '0'
const skip_empty_parameter_initialization = os.getenv('VOX_LIBJS_SKIP_EMPTY_PARAMETER_INITIALIZATION') != '0'

enum PlannedArgumentsBinding {
	unknown
	needed
	omitted
}

struct SimpleCallParameter {
	slot i64 = -1
	name Utf16String
	environment_index int = -1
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
	first_dense_parameter_slot i64 = -1
	parameter_names  []Utf16String
	environment_vars []Utf16String
	new_environment_var_mask u64
	arguments_var_mask u64
	// JsFunctionData.simple_parameters() of the shared function data.
	simple_parameters bool
	arguments_binding PlannedArgumentsBinding
}

@[inline]
fn (function &ECMAScriptFunction) call_plan(mut vm VM, executable &Executable) &FunctionCallPlan {
	if plan := executable.call_plan {
		if plan.bindings == executable.function_register_bindings.data
			&& plan.count == executable.function_register_bindings.len
			&& (if use_simple_parameter_plan {
				voidptr(plan.function_data) == voidptr(function.data)
			} else { plan.parameter_slots.len == function.data.parameter_list().len }) {
			return plan
		}
	}
	return function.build_call_plan(mut vm, executable)
}

@[direct_array_access]
fn dense_parameter_range_start(slots []i64) i64 {
	if slots.len == 0 || slots[0] < 0 { return -1 }
	first := slots[0]
	for index in 1 .. slots.len {
		if slots[index] != first + i64(index) { return -1 }
	}
	return first
}

fn (function &ECMAScriptFunction) build_call_plan(mut vm VM, executable &Executable) &FunctionCallPlan {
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
	mut first_dense_parameter_slot := i64(-1)
	if use_simple_parameter_plan && simple {
		if compact_dense_parameter_plans && !look_up_call_parameters {
			first_dense_parameter_slot = dense_parameter_range_start(slots)
		}
		if first_dense_parameter_slot < 0 {
			// Sparse layouts and environment parameters need one record per
			// formal. A dense layout only uses the first slot and parameter count.
			simple_bindings, first_dense_parameter_slot = build_simple_call_bindings(parameters, slots)
		} else if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.compact_dense_parameter_plans++ }
		}
	}
	mut variables := []Utf16String{}
	for binding in executable.global_bindings {
		if !executable.variable_in_register(binding.name) { variables << binding.name }
	}
	mut new_vars := u64(0)
	mut arguments_var := u64(0)
	if simple && use_simple_parameter_plan && !look_up_call_vars && variables.len <= 64 {
		for index, name in variables {
			if simple_bindings.any(it.slot < 0 && it.name == name) || name in variables[..index] {
				continue
			}
			bit := u64(1) << index
			new_vars |= bit
			if name == arguments_binding_name { arguments_var = bit }
		}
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
		first_dense_parameter_slot: first_dense_parameter_slot
		parameter_names:  parameter_names
		environment_vars: variables
		new_environment_var_mask: new_vars
		arguments_var_mask: arguments_var
		simple_parameters: simple
		arguments_binding: function.plan_arguments_binding()
	}
	platform.leave_persistent(persistent)
	mut owner := unsafe { &Executable(executable) }
	owner.call_plan = plan
	return plan
}

fn build_simple_call_bindings(parameters []FunctionParameter, slots []i64) ([]SimpleCallParameter, i64) {
	mut first_dense_parameter_slot := i64(-1)
	mut simple_bindings := []SimpleCallParameter{cap: parameters.len}
	mut next_environment_index := 0
	// The comparison policy retains the original dense detection while it
	// builds the per-parameter records. The new policy already checked it.
	if !compact_dense_parameter_plans && !look_up_call_parameters && slots.len > 1 {
		first_dense_parameter_slot = slots[0]
	}
	for index, parameter in parameters {
		slot := slots[index]
		if first_dense_parameter_slot >= 0 && slot != first_dense_parameter_slot + i64(index) {
			first_dense_parameter_slot = -1
		}
		if slot >= 0 {
			simple_bindings << SimpleCallParameter{slot: slot}
			continue
		}
		name := (parameter.binding as IdentifierBinding).identifier.name
		mut previous_index := -1
		if !look_up_call_parameters {
			for i, previous in simple_bindings {
				if previous.slot < 0 && previous.name == *name {
					previous_index = i
					break
				}
			}
		}
		if previous_index >= 0 {
			simple_bindings << simple_bindings[previous_index]
			continue
		}
		simple_bindings << SimpleCallParameter{
			// Environment names must outlive the optional syntax arena.
			name: name.clone()
			environment_index: next_environment_index
		}
		next_environment_index++
	}
	return simple_bindings, first_dense_parameter_slot
}

fn (function &ECMAScriptFunction) plan_arguments_binding() PlannedArgumentsBinding {
	if !cache_arguments_binding || !use_simple_parameter_plan || function.data.released
		|| function.source == unsafe { nil } || function.source.parsed_source == unsafe { nil } {
		return .unknown
	}
	$if test {
		if argument_elision_disabled_for_test { return .unknown }
	}
	return if function.compute_arguments_binding(false) { .needed } else { .omitted }
}

// Released and decoded records carry their own decision. A plan made with
// attached syntax contains only the decision, so it can survive a later
// reparse of the same source without retaining any syntax pointers.
@[inline]
fn (plan &FunctionCallPlan) needs_arguments_binding(mut vm VM, function &ECMAScriptFunction) bool {
	if !cache_arguments_binding { return function.needs_arguments_binding() }
	if function.data.released { return function.data.released_needs_arguments }
	$if test {
		if argument_elision_disabled_for_test || argument_allocation_diagnostic_for_test {
			return function.needs_arguments_binding()
		}
	}
	if plan.arguments_binding != .unknown && function.source.parsed_source != unsafe { nil } {
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.arguments_binding_plan_hits++ }
		}
		return plan.arguments_binding == .needed
	}
	return function.needs_arguments_binding()
}

fn (plan &FunctionCallPlan) initialize_simple_parameters(mut vm VM, mut frame ExecutionContext,
	mut environment FunctionEnvironment, local_index_base u32, arguments []Value) ! {
	mut values := unsafe { &Value(frame.values.data) }
	if !look_up_call_parameters && plan.first_dense_parameter_slot >= 0 {
		count := plan.parameter_slots.len
		start := u64(local_index_base) + u64(plan.first_dense_parameter_slot)
		if start + u64(count) > u64(frame.values.len) { panic('Parameter register is outside its frame') }
		present := if arguments.len < count { arguments.len } else { count }
		unsafe {
			mut target := values + int(start)
			source := &Value(arguments.data)
			for i in 0 .. present { target[i] = source[i] }
			for i in present .. count { target[i] = js_undefined() }
		}
		$if test {
			if register_call_metadata_diagnostics { register_call_metadata_reads += u64(count) }
		}
		return
	}
	// New call environments start empty. Their parameter slots are fixed by
	// first occurrence, and later duplicate parameters overwrite that index.
	use_environment_indices := !look_up_call_parameters && environment.bindings.len == 0
	source := unsafe { &Value(arguments.data) }
	for index, binding in plan.simple_bindings {
		value := if index >= arguments.len { js_undefined() } else if fast_call_argument_access {
			unsafe { source[index] }
		} else { arguments[index] }
		if binding.slot < 0 {
			if use_environment_indices {
				environment.initialize_call_parameter_at(mut vm, binding.name, value, binding.environment_index)!
			} else {
				environment.initialize_call_parameter(mut vm, binding.name, value)!
			}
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

// The fresh environment already holds the simple parameters. It may also
// hold the implicit arguments object before FunctionDeclarationInstantiation
// adds its var bindings. The plan keeps the remaining names in declaration order.
fn (plan &FunctionCallPlan) initialize_planned_call_vars(mut environment FunctionEnvironment, has_arguments bool) {
	mut pending := plan.new_environment_var_mask
	if has_arguments { pending &= ~plan.arguments_var_mask }
	for pending != 0 {
		index := bits.trailing_zeros_64(pending)
		environment.append_initialized_call_var(plan.environment_vars[index])
		pending &= pending - 1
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
