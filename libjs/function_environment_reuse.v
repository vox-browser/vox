module libjs

import os

const retain_bound_call_environments = os.getenv('VOX_LIBJS_RETAIN_BOUND_CALL_ENVIRONMENTS') == '1'
const reuse_call_environment_recycle_decision = os.getenv('VOX_LIBJS_REUSE_CALL_ENVIRONMENT_RECYCLE_DECISION') != '0'
const reusable_call_binding_capacity = binding_lookup_hint_minimum

$if test {
	__global function_environment_reuse_disabled bool
	pub fn set_function_environment_reuse_for_testing(enabled bool) {
		function_environment_reuse_disabled = !enabled
	}
}

fn use_function_environment_reuse() bool {
	$if test { if function_environment_reuse_disabled { return false } }
	return true
}

// Native frames inherit this marker independently of their own cached record.
// Exposing a native frame therefore also protects its caller's environment.
fn expose_function_environment(environment &FunctionEnvironment) {
	mut owner := unsafe { &FunctionEnvironment(environment) }
	owner.call_reuse_exposed = true
}

fn expose_call_environment(context &ExecutionContext) {
	if environment := context.call_environment { expose_function_environment(environment) }
}

fn (vm &VM) expose_current_call_environment() {
	if context := vm.running_execution_context_ { expose_call_environment(context) }
}

fn (vm &VM) inherit_call_environment(mut context ExecutionContext) {
	if context.call_environment != none { return }
	if caller := vm.running_execution_context_ {
		if environment := caller.call_environment {
			if caller_lexical := caller.lexical_environment {
				if callee_lexical := context.lexical_environment {
					if same_environment(caller_lexical, callee_lexical) { context.call_environment = environment; return }
				}
			}
			// A child/replaced/custom lexical scope may retain this environment.
			// Protect it without invoking additional virtual outer-scope hooks.
			expose_function_environment(environment)
		}
	}
}

fn (mut vm VM) obtain_call_environment(mut context ExecutionContext, outer ?Environment) &FunctionEnvironment {
	if use_function_environment_reuse() {
		if cached := context.cached_call_environment {
			if !cached.call_reuse_exposed && cached.bindings.len == 0 {
				mut environment := unsafe { &FunctionEnvironment(cached) }
				environment.outer = outer
				context.call_environment = environment
				if mut tier := vm.native_tier { if tier.diagnostics { tier.activity.function_environments_reused++ } }
				return environment
			}
		}
	}
	environment := FunctionEnvironment.create(outer)
	context.cached_call_environment = environment
	context.call_environment = environment
	if mut tier := vm.native_tier { if tier.diagnostics { tier.activity.function_environments_allocated++ } }
	return environment
}

fn (environment &FunctionEnvironment) call_environment_bytes() uint {
	return uint(sizeof(FunctionEnvironment)) + uint(environment.bindings.cap) * uint(sizeof(DeclarativeBinding))
}

fn (environment &FunctionEnvironment) can_recycle_call_environment() bool {
	if environment.call_reuse_exposed { return false }
	if retain_bound_call_environments { return environment.bindings.len == 0 }
	return environment.bindings.cap <= reusable_call_binding_capacity
}

fn (context &ExecutionContext) recyclable_call_environment() ?&FunctionEnvironment {
	if use_function_environment_reuse() {
		if cached := context.cached_call_environment {
			if cached.can_recycle_call_environment() { return cached }
		}
	}
	return none
}

fn (context &ExecutionContext) recycled_context_bytes() uint {
	size := frame_size_in_bytes(u64(context.values.cap))
	if cached := context.cached_call_environment { return size + cached.call_environment_bytes() }
	return size
}

fn recycle_call_environment(cached ?&FunctionEnvironment) ?&FunctionEnvironment {
	if cache := cached {
		mut environment := unsafe { &FunctionEnvironment(cache) }
		// Park an empty vector, clearing live pointers even though the
		// collector can scan the backing capacity beyond its logical length.
		if reuse_call_environment_recycle_decision && environment.bindings.len == 0 {
			// The ordinary empty array has no storage or views to detach.
			if environment.bindings.data != unsafe { nil } || environment.bindings.flags != .managed {
				environment.bindings.clear()
			}
		} else {
			unsafe { environment.bindings.reset() }
			environment.bindings.clear()
		}
		bindings := environment.bindings
		unsafe { *environment = FunctionEnvironment{kind: .function, declarative: true, bindings: bindings} }
		return environment
	}
	return none
}
