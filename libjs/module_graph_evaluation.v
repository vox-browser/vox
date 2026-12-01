// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const keep_evaluated_module_pages = os.getenv('VOX_LIBJS_KEEP_EVALUATED_MODULE_PAGES') != ''

struct ModuleEvaluationState {
mut:
	index int
	stack []&SourceTextModule
}

fn (mut module_record SourceTextModule) release_evaluated_bytecode(vm &VM) {
	mut body := module_record.module_executable or { return }
	if mut tier := vm.native_tier {
		// A manual native tier can compile observed bodies on demand.
		mut cache := tier.persistent or { return }
		if key := cache.keys[voidptr(body)] {
			if key in cache.pending {
				body.release_module_execution_tables()
				mut completed := cache.completed_module_bodies[key] or { []&Executable{} }
				completed << body
				cache.completed_module_bodies[key] = completed
				return
			}
		}
	}
	body.release_module_bytecode()
}

@[inline]
fn discard_module_buffer_pages[T](buffer []T) {
	$if prealloc {
		if !keep_evaluated_module_pages {
			unsafe { prealloc_discard_pages(buffer.data, uint(buffer.cap) * uint(sizeof(T))) }
		}
	}
}

// Neither cache key generation nor native compilation uses the interpreter's
// operand slots or lookup hints. Retire them as soon as the last frame exits.
fn (mut body Executable) release_module_execution_tables() {
	if !body.mapped { discard_module_buffer_pages(body.operand_slots) }
	discard_module_buffer_pages(body.property_hints)
	discard_module_buffer_pages(body.binding_hints)
	body.operand_slots = []
	body.operand_slot_instructions = unsafe { nil }
	body.property_hints = []
	body.binding_hints = []
}

fn (mut body Executable) release_module_bytecode() {
	// Exported functions still use this record as their defining source.
	// Later links use the declared bindings, and native template preparation
	// still reads the field initializer syntax.
	retained := Executable{
		name: body.name
		source_code: body.source_code
		parsed_source: body.parsed_source
		starting_line: body.starting_line
		native_cache_scope: body.native_cache_scope
		global_bindings: body.global_bindings
		class_field_initializers: body.class_field_initializers
	}
	// The module's compiler owns these buffers. Exports retain the source
	// record and their values, and a pending native batch keeps the buffers
	// until it has finished compiling.
	body.release_module_execution_tables()
	if !body.mapped {
		discard_module_buffer_pages(body.instructions)
		discard_module_buffer_pages(body.bytecode_source_positions)
		discard_module_buffer_pages(body.argument_operands)
	}
	discard_module_buffer_pages(body.constants)
	unsafe { *body = retained }
}

// CyclicModule.cpp::InnerModuleEvaluation. Use the cycle root for edges
// into a completed DFS component and track individual dependencies within it.
fn (mut module_record SourceTextModule) inner_module_evaluate(mut vm VM, mut state ModuleEvaluationState, limits ExecutionLimits) ! {
	if module_record.module_status in [.evaluated, .evaluating_async] {
		root := module_record.module_cycle_root or { &module_record }
		capability := root.module_evaluation or { return error('Evaluated module has no result') }
		if capability.promise.state == .rejected { return throw_completion(capability.promise.result) }
		return
	}
	if module_record.module_status == .evaluating { return }
	if module_record.module_status != .linked {
		return vm.throw_error(.internal_error, 'Module must be linked before evaluation')
	}
	if vm.stack_info_.size_free() < 512 * 1024 || state.index >= 4096 {
		return vm.throw_error(.internal_error, 'LibJS module evaluation graph budget exceeded')
	}
	module_record.module_evaluation = PromiseCapability.create(Promise.create(module_record.module_realm), none, none)
	module_record.module_execution_limits = limits
	module_record.module_status = .evaluating
	module_record.module_dfs_index = state.index
	module_record.module_dfs_ancestor = state.index
	state.index++
	state.stack << &module_record
	for request in module_record.requested_module_requests() {
		vm.consume_execution_budget()!
		mut target := module_record.imported_source_module(mut vm, request)!
		target.inner_module_evaluate(mut vm, mut state, limits)!
		if target.module_status == .evaluating {
			if target.module_dfs_ancestor < module_record.module_dfs_ancestor {
				module_record.module_dfs_ancestor = target.module_dfs_ancestor
			}
		} else {
			target = target.module_cycle_root or { target }
		}
		if target.module_async_order != none {
			module_record.module_pending_async_dependencies++
			target.module_async_parents << &module_record
		}
	}
	if module_record.module_pending_async_dependencies > 0 || module_record.has_top_level_await() {
		module_record.module_async_order = vm.increment_module_async_evaluation_count()
		if module_record.module_pending_async_dependencies == 0 {
			module_record.start_async_module(mut vm)!
		}
	} else {
		module_record.execute_module_body(mut vm, none)!
	}
	if module_record.module_dfs_ancestor == module_record.module_dfs_index {
		for state.stack.len > 0 {
			mut target := state.stack.pop()
			target.module_cycle_root = &module_record
			if target.module_async_order == none {
				target.fulfill_module_evaluation(vm)
			} else {
				target.module_status = .evaluating_async
			}
			if voidptr(target) == voidptr(&module_record) { break }
		}
	}
}

fn (mut module_record SourceTextModule) execute_module_body(mut vm VM, execution ?&AsyncExecution) !bool {
	executable := module_record.module_executable or { return error('Module has no executable') }
	return module_record.run_module_frame(mut vm, executable, module_record.module_body_start,
		module_record.module_execution_limits, execution)
}

fn (mut module_record SourceTextModule) fulfill_module_evaluation(vm &VM) {
	module_record.module_status = .evaluated
	module_record.module_async_order = none
	module_record.release_evaluated_bytecode(vm)
	if capability := module_record.module_evaluation {
		mut promise := capability.promise
		promise.fulfill(js_undefined())
	}
}

fn (mut module_record SourceTextModule) reject_module_evaluation(mut vm VM, reason Value) {
	mut pending := [&module_record]
	for pending.len > 0 {
		mut target := pending.pop()
		if target.module_status == .evaluated { continue }
		target.module_status = .evaluated
		target.module_async_order = none
		// A sibling can reject while this body is still suspended. Keep its
		// bytecode until its own execution has returned.
		if !target.module_async_body_started { target.release_evaluated_bytecode(vm) }
		if capability := target.module_evaluation {
			mut promise := capability.promise
			promise.reject(mut vm, reason)
		}
		pending << target.module_async_parents
		target.module_async_parents = []
	}
}

fn (mut module_record SourceTextModule) start_async_module(mut vm VM) ! {
	realm := module_record.module_realm
	capability := new_promise_capability(mut vm, Value.from_object(realm.promise_constructor_record()))!
	mut execution := &AsyncExecution{capability: capability, realm: realm, limits: module_record.module_execution_limits}
	owner := &module_record
	fulfilled := NativeFunction.create(mut vm, realm, realm.function_prototype, fn [owner] (mut vm VM) !Value {
		mut target := unsafe { &SourceTextModule(owner) }
		target.module_async_body_started = false
		if target.module_status == .evaluated {
			target.release_evaluated_bytecode(vm)
		} else {
			target.fulfill_module_evaluation(vm)
			target.resume_async_module_parents(mut vm)
		}
		return js_undefined()
	}, 0, PropertyName.from_str(''), none).object
	rejected := NativeFunction.create(mut vm, realm, realm.function_prototype, fn [owner] (mut vm VM) !Value {
		mut target := unsafe { &SourceTextModule(owner) }
		target.module_async_body_started = false
		if target.module_status == .evaluated {
			target.release_evaluated_bytecode(vm)
		} else {
			target.reject_module_evaluation(mut vm, vm.argument(0))
		}
		return js_undefined()
	}, 1, PropertyName.from_str(''), none).object
	observe_promise_settlement(mut vm, capability.promise, Value.from_object(fulfilled), Value.from_object(rejected))!
	module_record.module_async_body_started = true
	suspended := module_record.execute_module_body(mut vm, execution) or {
		execution.complete(mut vm, execution_error_value(mut vm, realm, err), true)!
		return
	}
	if !suspended { execution.complete(mut vm, js_undefined(), false)! }
}

struct ReadyAsyncModule {
	order u64
	target &SourceTextModule
}

// CyclicModule.cpp::GatherAvailableAncestors. Synchronous ancestors unblocked
// by the same completion execute in DFS evaluation order in this job.
fn (mut module_record SourceTextModule) resume_async_module_parents(mut vm VM) {
	mut pending := [&module_record]
	mut ready := []ReadyAsyncModule{}
	for pending.len > 0 {
		mut completed := pending.pop()
		for mut parent in completed.module_async_parents {
			order := parent.module_async_order or { continue }
			parent.module_pending_async_dependencies--
			if parent.module_pending_async_dependencies != 0 { continue }
			ready << ReadyAsyncModule{order: order, target: parent}
			if !parent.has_top_level_await() { pending << parent }
		}
	}
	module_record.module_async_parents = []
	ready.sort(a.order < b.order)
	for entry in ready {
		mut target := entry.target
		if target.module_status == .evaluated { continue }
		if target.has_top_level_await() {
			target.start_async_module(mut vm) or {
				target.reject_module_evaluation(mut vm, execution_error_value(mut vm, target.module_realm, err))
			}
		} else {
			target.execute_module_body(mut vm, none) or {
				target.reject_module_evaluation(mut vm, execution_error_value(mut vm, target.module_realm, err))
				continue
			}
			target.fulfill_module_evaluation(vm)
			target.module_async_parents = []
		}
	}
}

fn (mut module_record SourceTextModule) evaluate_module_graph(mut vm VM,limits ExecutionLimits) !&PromiseCapability {
	root := module_record.module_cycle_root or { &module_record }
	if capability := root.module_evaluation { return capability }
	if module_record.module_status!=.linked { return vm.throw_error(.internal_error,'Module must be linked before evaluation') }
	outer := vm.run_executable_depth==0 && vm.external_budget_depth==0
	previous_budget,previous_active := vm.instruction_budget,vm.instruction_budget_active
	previous_error := vm.instruction_budget_error
	if outer { vm.instruction_budget=limits.max_instructions;vm.instruction_budget_active=limits.max_instructions!=0;vm.instruction_budget_error=none }
	vm.external_budget_depth++
	defer {
		vm.external_budget_depth--
		if outer { vm.instruction_budget=previous_budget;vm.instruction_budget_active=previous_active;vm.instruction_budget_error=previous_error }
	}
	mut state := ModuleEvaluationState{}
	module_record.inner_module_evaluate(mut vm, mut state, limits) or {
		reason := execution_error_value(mut vm, module_record.module_realm, err)
		if module_record.module_evaluation==none {
			module_record.module_evaluation=PromiseCapability.create(Promise.create(module_record.module_realm),none,none)
			state.stack << &module_record
		}
		for mut target in state.stack {
			target.reject_module_evaluation(mut vm, reason)
		}
	}
	return module_record.module_evaluation or { return error('Module evaluation did not produce a result') }
}
