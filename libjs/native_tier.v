module libjs

import dl
import os
import strings

// An experimental baseline compiler, explicitly driven by the embedder after
// warmup. Cache entries contain code/layout only, never realm pointers or values.
// Dynamic operations retain the interpreter's semantics and exception machinery.
// Entries return the destination of a nonsequential VM step. All terminal
// paths return UINT32_MAX and leave completion state in the invocation.
type NativeEntry = fn (voidptr, voidptr, &u64, u8, &u32, fn (voidptr, u32) u32, &u64, u32) u32

@[heap]
struct NativeTier {
mut:
	// Unique across tiers; renewed whenever an entry, the entry table or the
	// enabled state changes, invalidating every executable's memoized entry.
	memo_epoch  u64 = next_native_memo_epoch()
	profiling   bool = true
	enabled     bool
	observed    []&Executable
	indices     map[voidptr]int
	calls       []u64
	entries     map[voidptr]NativeEntry
	entry_cache []NativeEntryCacheSlot
	entry_cache_shift u8 = native_entry_cache_large_shift
	entry_cache_displacements int
	startup_accounted_work u64
	handle      voidptr
	stats       NativeCodeStats
	diagnostics bool
	activity    NativeCodeActivity
	generic_fallbacks [opcode_count]u64
	persistent ?&NativeCodeCache
	invocation_policies [3]NativeInvocationPolicy
	invocation_policies_ready bool
}

struct NativeCompiledLibrary {
	handle voidptr
	mapping voidptr
	entries []NativeEntry
	stats NativeCodeStats
}

fn (compiled &NativeCompiledLibrary) close() {
	close_native_image(compiled.handle, compiled.mapping)
}

pub struct NativeCodeActivity {
pub mut:
	entries    u64
	fast_steps u64
	slow_steps u64
	function_environments_reused u64
	generated_string_hits u64
	short_utf8_slot_hits u64
	short_utf8_slot_misses u64
	argument_workspace_calls u64
	stack_argument_snapshots u64
	single_call_arguments_borrowed u64
	direct_two_call_arguments u64
	function_environments_allocated u64
	ecmascript_functions_created u64
	forwarded_call_slices u64
	direct_array_search_reads u64
	packed_arrays_created u64
	packed_array_elements_initialized u64
	empty_binding_environments_skipped u64
	direct_accessor_gets u64
	hinted_accessor_gets u64
	direct_accessor_sets u64
	own_global_binding_reads u64
	compact_reference_reads u64
	direct_slow_steps u64
	generic_fallbacks []NativeFallbackActivity
	primitive_string_additions u64
	native_addition_steps u64
	native_tagged_integer_additions u64
	native_property_write_fallback_steps u64
	interpreted_addition_steps u64
	interpreted_tagged_integer_steps u64
	interpreted_tagged_bitwise_steps u64
	fused_short_ascii_fly_scans u64
	reused_string_constant_operands u64
	planned_call_steps u64
	global_binding_hint_hits u64
	entry_cache_hits u64
	entry_cache_misses_reused u64
	entry_cache_collisions u64
	entry_cache_growths u64
	specialized_property_steps u64
	specialized_object_property_steps u64
	native_length_steps u64
	native_index_steps u64
	binding_lookup_cache_hits u64
	binding_lookup_cache_misses u64
	regexp_flag_getter_reads u64
	regexp_flag_layout_reads u64
	direct_string_includes_calls u64
	direct_declarative_binding_reads u64
	indexed_binding_writes u64
	native_binding_write_steps u64
	native_binding_reference_steps u64
	interpreted_binding_reference_steps u64
	native_binding_creation_steps u64
	interpreted_binding_creation_steps u64
	direct_variable_write_steps u64
	variable_write_hint_hits u64
	native_this_read_steps u64
	interpreted_this_read_steps u64
	native_in_steps u64
	interpreted_in_steps u64
	interpreted_typeof_steps u64
	typeof_binding_hint_hits u64
	native_iterator_advance_steps u64
	interpreted_iterator_advance_steps u64
	native_function_body_entries u64
	interpreted_function_body_entries u64
	fused_function_body_bindings u64
	direct_this_binding_reads u64
	compact_binding_references u64
	retained_binding_slot_reads u64
	retained_binding_slot_writes u64
	regex_suffix_searches u64
	regex_suffix_skipped_positions u64
	regex_suffix_rejections u64
	small_property_hint_hits u64
	indexed_property_hits u64
	indexed_property_misses u64
	string_key_scans u64
	direct_frame_clears u64
	direct_call_bindings u64
	regexp_test_results u64
	empty_regexp_replacements u64
	validation_arity_hits u64
	compiler_validation_hits u64
	indexed_prototype_lookup_hits u64
	register_call_metadata_reads u64
	native_binding_steps u64
	native_binding_hint_hits u64
	native_global_binding_steps u64
	native_module_binding_steps u64
	native_direct_hinted_import_steps u64
	regexp_replace_results u64
	regexp_replace_native_frames u64
	reused_frame_records u64
	direct_body_frame_releases u64
	bulk_cleared_native_arguments u64
	// Capacity of retired prealloc buffers. Only eligible full pages
	// inside these buffers can lose their physical backing.
	retired_frame_buffer_bytes u64
	native_shaped_string_steps u64
	arguments_binding_plan_hits u64
	native_owned_binding_steps u64
	native_direct_binding_hops u64
	interpreted_binding_hint_hits u64
	interpreted_shaped_string_hits u64
	interpreted_packed_index_hits u64
	native_packed_index_hits u64
	function_var_walks_skipped u64
	function_hoist_plans u64
	function_hoist_walks_skipped u64
	interpreted_tagged_strict_equality_steps u64
	native_call_argument_spans u64
	native_call_argument_pairs u64
	native_owned_length_steps u64
	native_direct_shaped_steps u64
	fused_call_parameter_bindings u64
	native_shaped_property_stores u64
	interpreted_shaped_property_stores u64
	reserved_literal_indices u64
	reserved_literal_properties u64
	native_literal_definition_steps u64
	native_literal_allocation_steps u64
	interpreted_literal_allocation_steps u64
	interpreted_literal_definition_steps u64
	native_function_allocation_steps u64
	interpreted_function_allocation_steps u64
	direct_iterator_value_steps u64
	packed_array_iterator_steps u64
	packed_array_iterator_frame_elisions u64
	keyed_iterator_frame_elisions u64
	direct_array_iterator_acquisitions u64
	native_packed_named_hits u64
	native_packed_computed_name_hits u64
	linear_keyed_collection_puts u64
	keyed_collection_index_builds u64
	compact_keyed_collection_indexes u64
	inline_promise_reaction_pairs u64
	inline_promise_resolution_states u64
	packed_promise_records u64
	reused_promise_prototype_reads u64
	direct_promise_species_reads u64
	prepared_call_context_pushes u64
	array_like_apply_calls u64
	arguments_object_apply_calls u64
	packed_apply_calls u64
	metered_startup_calls u64
	metered_startup_work u64
	shared_code_cache_operand_rows u64
	direct_virtual_lengths u64
	bulk_async_snapshots u64
	bulk_async_snapshot_values u64
	inline_interpreted_binding_hint_hits u64
	direct_property_membership_checks u64
	direct_for_in_own_keys u64
	reserved_compiler_outputs u64
	interpreted_call_argument_plans u64
	native_shaped_inherited_hits u64
	interpreted_shaped_inherited_hits u64
	inline_interpreted_shaped_hits u64
	json_plain_string_units u64
	json_values_without_source_records u64
	json_direct_data_properties u64
	borrowed_bound_call_arguments u64
	interpreted_direct_strict_equality_steps u64
	interpreted_loose_nullish_steps u64
	compact_dense_parameter_plans u64
	rest_argument_spans u64
	rest_argument_span_values u64
	map_stack_argument_calls u64
	interpreted_cached_value_frames u64
	direct_call_this_initializations u64
	ordinary_function_body_entries u64
	ordinary_interface_body_entries u64
	empty_parameter_initializations_skipped u64
	cached_native_invocation_policies u64
	direct_short_call_targets u64
	native_binding_call_pairs u64
	interpreted_move_pairs u64
	interpreted_equality_branches u64
	short_string_appends u64
	reused_short_string_appends u64
	borrowed_for_in_shape_snapshots u64
	compiler_unused_assignment_scans_skipped u64
	primitive_await_direct_jobs u64
}

pub struct NativeCodeStats {
pub mut:
	observed_executables  int
	compiled_executables  int
	compiled_instructions int
	fast_instructions     int
	cache_hit             bool
	compile_ms            f64
	load_ms               f64
	library               string
	library_sha256        string
}

struct NativeInvocation {
	vm         &VM
	executable &Executable
	primitive_type_names voidptr
	property_read_step voidptr
	property_length_step voidptr
	property_index_step voidptr
	binding_read_step voidptr
	call_step voidptr
	operand_slots &OperandSlots = unsafe { nil }
	packed_index_exotic_slots &ObjectExoticSlots = unsafe { nil }
	activity &NativeCodeActivity = unsafe { nil }
	packed_named_exotic_slots &ObjectExoticSlots = unsafe { nil }
	packed_computed_names bool
	// The running realm's String.prototype for packed reads on primitive
	// strings (packed_named_step), or nil.
	packed_string_prototype voidptr
mut:
	failure ?IError
	ended   bool
}

// Enable counters only in a separate eligibility diagnostic, outside timing.
pub fn (mut vm VM) diagnose_native_code(enabled bool) !NativeCodeActivity {
	if vm.run_executable_depth != 0 || vm.external_budget_depth != 0 {
		return error('Cannot change native diagnostics during JavaScript execution')
	}
	mut tier := vm.native_tier or { return error('Native tier is not initialized') }
	tier.diagnostics = enabled
	mut previous := tier.activity_snapshot()
	$if test {
		bindings := diagnose_binding_lookup_for_testing(enabled)
		previous.binding_lookup_cache_hits = bindings.hits
		previous.binding_lookup_cache_misses = bindings.misses
		suffix := diagnose_regex_suffix_starts_for_testing(enabled)
		previous.regex_suffix_searches = suffix.searches
		previous.regex_suffix_skipped_positions = suffix.skipped_positions
		previous.regex_suffix_rejections = suffix.rejections
		previous.small_property_hint_hits = diagnose_small_property_hints_for_testing(enabled)
		indexed := diagnose_indexed_properties_for_testing(enabled)
		previous.indexed_property_hits = indexed.hits
		previous.indexed_property_misses = indexed.misses
		previous.string_key_scans = diagnose_string_key_scans_for_testing(enabled)
		previous.direct_frame_clears = diagnose_direct_frame_clears_for_testing(enabled)
		previous.direct_call_bindings = diagnose_direct_call_bindings_for_testing(enabled)
		previous.regexp_test_results = diagnose_regexp_test_results_for_testing(enabled)
		previous.empty_regexp_replacements = diagnose_empty_regexp_replacements_for_testing(enabled)
		previous.validation_arity_hits = diagnose_validation_arity_for_testing(enabled)
		previous.register_call_metadata_reads = diagnose_register_call_metadata_for_testing(enabled)
	}
	tier.activity = NativeCodeActivity{}
	tier.generic_fallbacks = [opcode_count]u64{}
	return previous
}

// Start counting cached executable entries. No code is compiled during warmup.
pub fn (mut vm VM) profile_native_code() ! {
	if vm.run_executable_depth != 0 || vm.external_budget_depth != 0 {
		return error('Native profiling must begin outside JavaScript execution')
	}
	if vm.native_tier != none { return error('Native tier already initialized') }
	vm.ensure_native_type_names()
	vm.native_tier = &NativeTier{}
}

fn (mut tier NativeTier) observe(executable &Executable) {
	key := voidptr(executable)
	if index := tier.indices[key] {
		tier.calls[index]++
	} else {
		tier.indices[key] = tier.observed.len
		tier.observed << executable
		tier.calls << u64(1)
	}
}

// Explicitly load/compile a single native library for the warmup cohort. The
// directory is caller-owned executable storage, not a network/HTTP script cache.
// A failed compilation leaves ordinary interpreted execution available.
pub fn (mut vm VM) compile_native_code(directory string, compiler string, minimum_calls u64) !NativeCodeStats {
	if vm.run_executable_depth != 0 || vm.external_budget_depth != 0 {
		return error('Native compilation must run outside JavaScript execution')
	}
	mut tier := vm.native_tier or { return error('Profile native code before compiling') }
	if tier.handle != unsafe { nil } { return error('Native code is already loaded') }
	tier.profiling = false
	mut selected := []&Executable{}
	for index, executable in tier.observed {
		if tier.calls[index] >= minimum_calls {
			vm.validate_native_candidate(executable)!
			selected << executable
		}
	}
	if selected.len == 0 { return error('No warmed executables meet the native threshold') }
	compiled := native_compile_library(selected, directory, compiler)!
	mut entries := map[voidptr]NativeEntry{}
	for index, executable in selected { entries[voidptr(executable)] = compiled.entries[index] }
	tier.entries = entries.move()
	tier.entry_cache = []NativeEntryCacheSlot{}
	tier.handle = compiled.handle
	tier.stats = NativeCodeStats{...compiled.stats, observed_executables: tier.observed.len}
	tier.enabled = true
	tier.renew_memo_epoch()
	return tier.stats
}

fn native_compile_library(selected []&Executable, directory string, compiler string) !NativeCompiledLibrary {
	$if prealloc {
		// Source builders, compiler diagnostics and library-hash input are batch
		// work, not VM state. Nothing in this synchronous operation mutates an
		// executable or retains V data outside its returned library record.
		scope := unsafe { prealloc_scope_begin() }
		defer { unsafe { prealloc_scope_free_after(scope) } }
		compiled := native_compile_library_in_workspace(selected, directory, compiler) or {
			unsafe { prealloc_scope_leave(scope) }
			message := err.msg().clone()
			return error_with_code(message, err.code())
		}
		// Keep the workspace alive while copying the small retained result into
		// the caller's arena. dlopen owns the machine code independently.
		unsafe { prealloc_scope_leave(scope) }
		return NativeCompiledLibrary{
			handle: compiled.handle
			entries: compiled.entries.clone()
			stats: NativeCodeStats{...compiled.stats,
				library: compiled.stats.library.clone()
				library_sha256: compiled.stats.library_sha256.clone()
			}
		}
	}
	return native_compile_library_in_workspace(selected, directory, compiler)
}

fn native_compile_library_in_workspace(selected []&Executable, directory string, compiler string) !NativeCompiledLibrary {
	build := prepare_native_library(selected, directory, compiler, false)!
	compile_ms := build.compile()!
	return build.load(compile_ms)
}

// Switch the same warmed VM between control and candidate without profiling or
// recompilation in the measured region. Code can only be unloaded while idle.
pub fn (mut vm VM) use_native_code(enabled bool) ! {
	if vm.run_executable_depth != 0 || vm.external_budget_depth != 0 {
		return error('Cannot switch native code during JavaScript execution')
	}
	mut tier := vm.native_tier or { return error('Native tier is not initialized') }
	if enabled && tier.handle == unsafe { nil } && tier.persistent == none { return error('No native code loaded') }
	tier.enabled = enabled
	tier.renew_memo_epoch()
}

pub fn (mut vm VM) close_native_code() ! {
	if vm.run_executable_depth != 0 || vm.external_budget_depth != 0 {
		return error('Cannot unload native code during JavaScript execution')
	}
	vm.cancel_native_template_bytecode()
	if mut tier := vm.native_tier {
		tier.enabled = false
		tier.renew_memo_epoch()
		if tier.handle != unsafe { nil } { dl.close(tier.handle) }
		if mut cache := tier.persistent {
			cache.release_background_batch()
			for _, library in cache.libraries { library.close() }
		}
	}
	vm.native_tier = none
}

enum NativeSlowHandler as u8 {
	generic
	property_write
	literal
	binding_write
	this_read
	property_membership
	dynamic
	addition
	literal_allocation
	sync_iterator_advance
	function_body_entry
	binding_creation
	binding_reference
	property_name_iteration
}

const use_native_slow_handler_table = os.getenv('VOX_LIBJS_NATIVE_SLOW_HANDLER_TABLE') != '0'
// VOX_LIBJS_DIRECT_PROPERTY_NAME_ITERATION=0 sends for-in steps from native
// code through execute_instruction.
const direct_property_name_iteration = os.getenv('VOX_LIBJS_DIRECT_PROPERTY_NAME_ITERATION') != '0'
// Only compact compiler-owned invocations can use shaped stores, literal
// definitions and membership checks. Checked operands keep generic dispatch.
const native_slow_handlers_with_slots = build_native_slow_handlers(true)
const native_slow_handlers_without_slots = build_native_slow_handlers(false)

@[inline]
fn classify_native_slow_handler(op OpCode, has_slots bool) NativeSlowHandler {
	return match op {
		.put_property {
			if direct_native_property_write_dispatch || (has_slots && native_shaped_property_writes) {
				NativeSlowHandler.property_write
			} else { .generic }
		}
		.define_property {
			if has_slots && fast_literal_data_definitions { NativeSlowHandler.literal } else { .generic }
		}
		.new_object, .new_array {
			if direct_literal_allocations && !checked_interpreter_operands { NativeSlowHandler.literal_allocation } else { .generic }
		}
		.new_function, .new_function_with_name {
			if direct_function_allocations && !checked_interpreter_operands { NativeSlowHandler.literal_allocation } else { .generic }
		}
		.set_binding, .initialize_binding {
			if !checked_interpreter_operands && direct_binding_write_dispatch { NativeSlowHandler.binding_write } else { .generic }
		}
		.set_variable {
			if !checked_interpreter_operands && direct_variable_write_dispatch { NativeSlowHandler.binding_write } else { .generic }
		}
		.get_binding_reference, .read_binding_reference, .put_binding_reference {
			if !checked_interpreter_operands && direct_binding_reference_dispatch { NativeSlowHandler.binding_reference } else { .generic }
		}
		.create_mutable_binding, .create_immutable_binding {
			if !checked_interpreter_operands && direct_binding_creation_dispatch { NativeSlowHandler.binding_creation } else { .generic }
		}
		.resolve_this_binding {
			if !checked_interpreter_operands && direct_this_dispatch { NativeSlowHandler.this_read } else { .generic }
		}
		.in_op {
			if !checked_interpreter_operands && has_slots && direct_in_dispatch { NativeSlowHandler.property_membership } else { .generic }
		}
		.add {
			if !checked_interpreter_operands && direct_addition_dispatch { NativeSlowHandler.addition } else { .generic }
		}
		.sync_iterator_next, .sync_iterator_step_value {
			if !checked_interpreter_operands && direct_sync_iterator_dispatch { NativeSlowHandler.sync_iterator_advance } else { .generic }
		}
		.enter_function_body {
			if !checked_interpreter_operands && direct_function_body_entry { NativeSlowHandler.function_body_entry } else { .generic }
		}
		.property_name_iterator_next {
			if !checked_interpreter_operands && direct_property_name_iteration { NativeSlowHandler.property_name_iteration } else { .generic }
		}
		.call, .construct, .super_construct, .get_property, .get_binding,
		.typeof_binding, .get_callee_and_this {
			if !checked_interpreter_operands { NativeSlowHandler.dynamic } else { .generic }
		}
		else { NativeSlowHandler.generic }
	}
}

fn build_native_slow_handlers(has_slots bool) [opcode_count]u8 {
	mut handlers := [opcode_count]u8{}
	for index in 0 .. opcode_count {
		handlers[index] = u8(classify_native_slow_handler(unsafe { OpCode(index) }, has_slots))
	}
	return handlers
}

fn native_slow_step(opaque voidptr, pc u32) u32 {
	mut invocation := unsafe { &NativeInvocation(opaque) }
	mut vm := invocation.vm
	mut diagnostic_tier := unsafe { &NativeTier(nil) }
	if mut tier := vm.native_tier {
		if tier.diagnostics {
			diagnostic_tier = tier
			tier.activity.slow_steps++
		}
	}
	mut frame := vm.current_context()
	frame.program_counter = pc
	vm.consume_execution_budget() or {
		invocation.failure = err
		return 0xffffffff
	}
	instructions := invocation.executable.instructions
	if u64(pc) >= u64(instructions.len) { panic('Native fallback PC is outside the instruction stream') }
	instruction := unsafe { &(&Instruction(instructions.data))[pc] }
	has_slots := invocation.operand_slots != unsafe { nil }
	mut handler := if use_native_slow_handler_table {
		entries := if has_slots { &native_slow_handlers_with_slots[0] } else { &native_slow_handlers_without_slots[0] }
		unsafe { NativeSlowHandler(entries[int(instruction.op)]) }
	} else {
		classify_native_slow_handler(instruction.op, has_slots)
	}
	$if test {
		if !use_native_dynamic_dispatch() { handler = .generic }
	}
	if handler == .property_write {
		if has_slots && native_shaped_property_writes && use_direct_accessor_dispatch()
			&& native_write_shaped_property(mut vm, frame, invocation.executable, pc,
				unsafe { &invocation.operand_slots[pc] }) {
			if diagnostic_tier != unsafe { nil } {
				diagnostic_tier.activity.direct_slow_steps++
				diagnostic_tier.activity.native_shaped_property_stores++
			}
			frame.program_counter = pc + 1
			return pc + 1
		}
		if !direct_native_property_write_dispatch { handler = .generic }
	}
	if diagnostic_tier != unsafe { nil } {
		if handler == .generic {
			diagnostic_tier.generic_fallbacks[int(instruction.op)]++
		} else {
			diagnostic_tier.activity.direct_slow_steps++
		}
	}
	next := (if handler == .literal {
			if diagnostic_tier != unsafe { nil } { diagnostic_tier.activity.native_literal_definition_steps++ }
			vm.define_literal_from_compact_slots(frame, instruction, unsafe { &invocation.operand_slots[pc] })
		}
		else if handler == .binding_write {
			if diagnostic_tier != unsafe { nil } && instruction.op != .set_variable {
				diagnostic_tier.activity.native_binding_write_steps++
			}
			argument_slot := if has_slots {
				unsafe { u32(invocation.operand_slots[pc].lhs) }
			} else {
				instruction.lhs.validated_slot(invocation.executable)
			}
			vm.execute_native_binding_write(frame, instruction, invocation.executable, argument_slot, pc)
		}
		else if handler == .this_read {
			if diagnostic_tier != unsafe { nil } { diagnostic_tier.activity.native_this_read_steps++ }
			destination := if has_slots {
				unsafe { u32(invocation.operand_slots[pc].dst) }
			} else {
				instruction.dst.validated_slot(invocation.executable)
			}
			vm.execute_native_this_read(mut frame, destination, pc)
		}
		else if handler == .property_membership {
			if diagnostic_tier != unsafe { nil } { diagnostic_tier.activity.native_in_steps++ }
			vm.execute_native_in(mut frame, unsafe { &invocation.operand_slots[pc] }, pc)
		}
		else if handler == .dynamic { vm.execute_native_dynamic(instruction, invocation.executable) }
		else if handler == .addition {
			if diagnostic_tier != unsafe { nil } { diagnostic_tier.activity.native_addition_steps++ }
			slots := if has_slots { unsafe { &invocation.operand_slots[pc] } } else { unsafe { &OperandSlots(nil) } }
			vm.execute_native_addition(mut frame, instruction, invocation.executable, slots, pc)
		}
		else if handler == .property_write {
			if diagnostic_tier != unsafe { nil } { diagnostic_tier.activity.native_property_write_fallback_steps++ }
			slots := if has_slots { unsafe { &invocation.operand_slots[pc] } } else { unsafe { &OperandSlots(nil) } }
			vm.execute_native_property_write(frame, instruction, invocation.executable, slots, pc)
		}
		else if handler == .literal_allocation {
			if diagnostic_tier != unsafe { nil } {
				if instruction.op in [.new_function, .new_function_with_name] {
					diagnostic_tier.activity.native_function_allocation_steps++
				} else {
					diagnostic_tier.activity.native_literal_allocation_steps++
				}
			}
			slots := if has_slots { unsafe { &invocation.operand_slots[pc] } } else { unsafe { &OperandSlots(nil) } }
			vm.execute_literal_allocation(mut frame, instruction, invocation.executable, slots)
		}
		else if handler == .sync_iterator_advance {
			if diagnostic_tier != unsafe { nil } { diagnostic_tier.activity.native_iterator_advance_steps++ }
			input, destination := if has_slots {
				slots := unsafe { &invocation.operand_slots[pc] }
				u32(slots.lhs), u32(slots.dst)
			} else {
				instruction.lhs.validated_slot(invocation.executable), instruction.dst.validated_slot(invocation.executable)
			}
			vm.execute_sync_iterator_advance(mut frame, instruction, input, destination)
		}
		else if handler == .function_body_entry {
			if diagnostic_tier != unsafe { nil } { diagnostic_tier.activity.native_function_body_entries++ }
			vm.execute_native_function_body_entry(mut frame, invocation.executable, pc)
		}
		else if handler == .binding_creation {
			if diagnostic_tier != unsafe { nil } { diagnostic_tier.activity.native_binding_creation_steps++ }
			vm.execute_binding_creation(frame, instruction, invocation.executable)
		}
		else if handler == .property_name_iteration {
			if diagnostic_tier != unsafe { nil } { diagnostic_tier.activity.native_iterator_advance_steps++ }
			input, destination := if has_slots {
				slots := unsafe { &invocation.operand_slots[pc] }
				u32(slots.lhs), u32(slots.dst)
			} else {
				instruction.lhs.validated_slot(invocation.executable), instruction.dst.validated_slot(invocation.executable)
			}
			vm.execute_property_name_iterator_next(mut frame, instruction, input, destination)
		}
		else if handler == .binding_reference {
			if diagnostic_tier != unsafe { nil } { diagnostic_tier.activity.native_binding_reference_steps++ }
			slots := if has_slots { unsafe { &invocation.operand_slots[pc] } } else { unsafe { &OperandSlots(nil) } }
			vm.execute_bytecode_binding_reference(mut frame, instruction, invocation.executable, slots)
		}
		else {
			slots := if has_slots {
				unsafe { &invocation.operand_slots[pc] }
			} else { unsafe { &OperandSlots(nil) } }
			vm.execute_instruction(instruction, invocation.executable, slots)
		}) or {
		if is_throw_completion(err) && vm.handle_exception(pc, thrown_value(err)) == .continue_in_this_executable {
			return frame.program_counter
		}
		invocation.failure = err
		return 0xffffffff
	}
	frame.program_counter = next
	if (!filter_bytecode_completion_checks || next == invocation.executable.bytecode_length)
		&& instruction.op.completes_bytecode_frame() {
		// These instructions return control to the caller even when their saved
		// resume PC is inside the executable. Returning that PC to generated C
		// would continue past await/yield before the VM has resumed the frame.
		invocation.ended = true
		return 0xffffffff
	}
	return next
}

const direct_native_operand_slots = os.getenv('VOX_LIBJS_DIRECT_NATIVE_OPERAND_SLOTS') != '0'

@[inline]
fn native_slot(operand Operand, executable &Executable) !u32 {
	if direct_native_operand_slots {
		raw := operand.raw
		tag := raw >> 29
		if tag == u32(OperandType.register) && raw < executable.registers_and_locals_count {
			return raw
		}
		if tag == u32(OperandType.constant) {
			index := raw & 0x1fffffff
			if index < u32(executable.constants.len) {
				return executable.registers_and_locals_count + index
			}
		}
	}
	// Only GetArgument has a runtime check for the argument area. Use the
	// general resolver for locals and to preserve the exact operand errors.
	return operand.slot(executable, 0, false)
}

const native_fast_budget_check = 'if(limited) --*budget; if(fast_steps) ++*fast_steps;'

// In unoptimized batches, share the budget checks and accounting performed
// by every directly lowered operation.
const native_bulk_budget_helpers = 'static int budget_empty(uint64_t *budget,uint8_t limited) { return limited && !*budget; }
static void budget_step(uint64_t *budget,uint8_t limited,uint64_t *fast_steps) { ${native_fast_budget_check} }'

// The bulk compiler sees one implementation of each frequently emitted
// operation. Returning zero leaves both the budget and frame untouched so
// the normal VM step can report exhaustion or an uninitialized operand.
const native_bulk_step_helpers = 'static int count_step(uint64_t *budget,uint8_t limited,uint64_t *fast_steps) {
 if(limited) { if(!*budget) return 0; --*budget; }
 if(fast_steps) ++*fast_steps;
 return 1;
}
static int move_value(NV *v,uint32_t dst,uint32_t src,uint64_t *budget,uint8_t limited,uint64_t *fast_steps) {
 if(limited && !*budget) return 0;
 NV value=v[src];
 if(NV_IS_EMPTY(value)) return 0;
 ${native_fast_budget_check}
 v[dst]=value;
 return 1;
}
static int finish_value(NV *v,uint32_t src,uint64_t *budget,uint8_t limited,uint64_t *fast_steps) {
 if(limited && !*budget) return 0;
 NV value=v[src];
 if(NV_IS_EMPTY(value)) return 0;
 ${native_fast_budget_check}
 v[${register_return_value}]=value;
 v[${register_exception}]=immediate(${value_empty_bits});
 return 1;
}
static int read_arg(NV *v,uint32_t dst,uint64_t src,uint32_t argc,uint32_t index,uint64_t *budget,uint8_t limited,uint64_t *fast_steps) {
 if(limited) { if(!*budget) return 0; --*budget; }
 if(fast_steps) ++*fast_steps;
 v[dst]=argc>index ? v[src] : (NV){0};
 return 1;
}
static int branch_truth(NV value,uint64_t *budget,uint8_t limited,uint64_t *fast_steps) {
 if((limited && !*budget) || NV_IS_EMPTY(value)) return -1;
 int truth=primitive_truth(value);
 if(truth<0) return -1;
 ${native_fast_budget_check}
 return truth;
}
static inline int add_number_pair(NV *v,uint32_t dst,uint32_t left,uint32_t right,uint64_t *budget,uint8_t limited,uint64_t *fast_steps,int tagged,void *state) {
 if(limited && !*budget) return 0;
 NV result;
 int kind=numeric_add(v[left],v[right],&result,tagged);
 if(!kind) return 0;
 ${native_fast_budget_check}
 v[dst]=result;
 if(tagged) count_tagged_addition(state,limited,kind);
 return 1;
}'

// Copy template spans directly into the translation unit. Both substitutions
// used to allocate intermediate copies of the entire instruction.
fn write_native_fast_step(mut output strings.Builder, template string, offset int, budget_step string) {
	mut cursor := 0
	mut slow := template.index_('SLOW')
	mut budget := template.index_('BUDGET')
	for slow >= 0 || budget >= 0 {
		replace_slow := slow >= 0 && (budget < 0 || slow < budget)
		marker := if replace_slow { slow } else { budget }
		unsafe { output.write_ptr(template.str + cursor, marker - cursor) }
		if replace_slow {
			output.write_byte(`S`)
			output.write_decimal(offset)
			cursor = slow + 'SLOW'.len
			slow = template.index_after_('SLOW', cursor)
		} else {
			output.write_string(budget_step)
			cursor = budget + 'BUDGET'.len
			budget = template.index_after_('BUDGET', cursor)
		}
	}
	unsafe { output.write_ptr(template.str + cursor, template.len - cursor) }
	output.write_byte(`\n`)
}

fn native_source(executables []&Executable, fast_compile bool) !(string, int) {
	mut tables := NativeBulkTables{}
	source, fast_count, _ := native_source_with_tables(executables, fast_compile, mut tables)!
	return source, fast_count
}

fn write_native_preamble(mut source strings.Builder, fast_compile bool, whole_functions bool) {
	source.writeln('#include <stdint.h>\n#include <stddef.h>\n#include <math.h>\n#include <string.h>')
	source.writeln('typedef struct { void *bits; } NV;')
	source.writeln('_Static_assert(sizeof(NV)==${sizeof(Value)}, "Value size");')
	source.writeln('typedef uint32_t (*Slow)(void*,uint32_t);')
	source.writeln(native_value_helpers())
	source.writeln(native_number_helpers)
	source.writeln(native_tagged_addition_counters())
	source.writeln(native_primitive_helpers())
	source.writeln(native_property_helpers())
	source.writeln(native_length_helpers())
	source.writeln(native_index_helpers())
	source.writeln(native_binding_helpers())
	if fast_compile {
		source.writeln(native_bulk_budget_helpers)
		source.writeln(native_bulk_step_helpers)
		source.writeln(native_bulk_binding_helpers)
		source.writeln(native_bulk_move_helper)
		source.writeln(native_bulk_planned_steps)
		if use_native_combined_helpers { source.writeln(native_combined_helper_steps) }
		if whole_functions {
			source.writeln(native_packed_named_helpers())
			write_native_bulk_function_runner(mut source)
		}
	}
}

fn native_source_with_tables(executables []&Executable, fast_compile bool, mut tables NativeBulkTables) !(string, int, int) {
	mut source := strings.new_builder(16384)
	whole_functions := fast_compile && use_native_bulk_functions()
	write_native_preamble(mut source, fast_compile, whole_functions)
	preamble_length := source.len
	budget_empty := if fast_compile { 'budget_empty(budget,limited)' } else { 'limited && !*budget' }
	budget_step := if fast_compile { 'budget_step(budget,limited,fast_steps);' } else { native_fast_budget_check }
	bulk_primitive_truth := fast_compile && use_native_primitive_ops()
	word_literals := fast_compile && use_native_word_literals()
	mut fast_count := 0
	mut dispatch := strings.new_builder(256)
	mut fallbacks := strings.new_builder(256)
	mut helper_dispatch := strings.new_builder(256)
	mut helper_mask := strings.new_builder(256)
	mut move_dispatch := strings.new_builder(256)
	mut planned_dispatch := strings.new_builder(256)
	for index, executable in executables {
		if whole_functions {
			plan := native_bulk_function(executable, native_bulk_function_minimum)!
			if plan.steps.len > 0 {
				plan.write_source(mut source, mut tables, index)
				fast_count += plan.fast_count
				continue
			}
		}
		moves := if fast_compile { native_bulk_move_table(executable)! } else { NativeBulkMoveTable{} }
		steps := if fast_compile {
			native_bulk_step_table(executable, bulk_primitive_truth && !keep_inline_bulk_branches)!
		} else { NativeBulkStepTable{} }
		mut has_properties := false
		mut has_bulk_truth_branch := false
		mut property_plans := [][native_property_plan_words]u32{}
		mut property_sites := []bool{len: if fast_compile { executable.instructions.len } else { 0 }}
		mut branch_targets := []bool{len: executable.instructions.len}
		for offset, instruction in executable.instructions {
			if instruction.op in [.jump, .jump_if_true, .jump_if_false, .jump_if_nullish] {
				if instruction.target >= u32(branch_targets.len) { return error('Jump target out of range') }
				branch_targets[instruction.target] = true
			}
			if bulk_primitive_truth && !steps.has(offset) && instruction.op in [.jump_if_true, .jump_if_false, .not_op] {
				has_bulk_truth_branch = true
			}
			if fast_compile || !has_properties {
				if plan := native_property_words(instruction, executable, u32(offset)) {
					has_properties = true
					if fast_compile {
						property_sites[offset] = true
						property_plans << plan
					}
				}
			}
		}
		property_reader := if has_properties { 'PropertyRead property=property_reader(state);' } else { '' }
		branch_state := if has_bulk_truth_branch { 'int branch; ' } else { '' }
		source.write_string('uint32_t vox_native_${index}(void *state,NV *v,uint64_t *budget,uint8_t limited,uint32_t *pc,Slow slow,uint64_t *fast_steps,uint32_t argc) { uint32_t next=*pc; ${branch_state}${property_reader} ')
		property_table := if fast_compile && has_properties {
			write_native_property_table(mut source, mut tables, property_plans, word_literals)
		} else { '' }
		combined_helpers := fast_compile && use_native_combined_helpers && has_properties
			&& property_plans.len <= native_combined_max_properties
		source.writeln('goto dispatch;')
		mut slow_start := -1
		mut property_row := 0
		mut separate_properties := false
		for offset, instruction in executable.instructions {
			move := fast_compile && moves.has(offset)
			planned := fast_compile && steps.has(offset)
			length_fast := native_length_instruction(instruction, executable, u32(offset))
			index_fast := native_index_instruction(instruction, executable, u32(offset))
			binding_fast := if fast_compile { '' } else { native_binding_instruction(instruction, executable, u32(offset), false) }
			bulk_step := if fast_compile && !move && !planned { native_bulk_instruction(instruction, executable, u32(offset), has_bulk_truth_branch)! } else { '' }
			fast := if move || planned { '' } else if bulk_step != '' { bulk_step } else if length_fast != '' { length_fast } else if index_fast != '' { index_fast } else if binding_fast != '' { binding_fast } else { native_fast_instruction(instruction, executable)! }
			bulk_property := fast_compile && property_sites[offset]
			plan := if fast_compile { ?string(none) } else { native_property_plan(instruction, executable, u32(offset)) }
			has_plan := bulk_property || plan != none
			shared_property := combined_helpers && bulk_property && fast == ''
			generic := !move && !planned && fast == '' && !has_plan
			shared_helper := generic || shared_property
			row := property_row
			if bulk_property { property_row++ }
			if combined_helpers {
				route := if shared_property { row + native_combined_first_property } else { int(generic) }
				helper_mask.write_byte(u8(route))
			} else if fast_compile {
				helper_mask.write_byte(if generic { `1` } else { `0` })
			}
			if slow_start >= 0 && (!shared_helper || branch_targets[offset]) {
				if fast_compile {
					write_native_bulk_helper_labels(mut source, mut helper_dispatch, slow_start, offset, combined_helpers)
				} else {
					write_native_slow_span(mut source, mut dispatch, slow_start, offset)
				}
				slow_start = -1
			}
			if move {
				if !moves.has(offset - 1) || branch_targets[offset] {
					source.writeln('L${offset}: next=${offset}; goto moves;')
				}
				move_dispatch.writeln('case ${offset}:')
				fast_count++
				continue
			}
			if planned {
				if !steps.has(offset - 1) || branch_targets[offset] {
					source.writeln('L${offset}: next=${offset}; goto planned;')
				}
				planned_dispatch.writeln('case ${offset}:')
				fast_count++
				continue
			}
			if shared_helper {
				if slow_start < 0 { slow_start = offset }
				continue
			}
			dispatch.writeln('case ${offset}: goto L${offset};')
			source.writeln('L${offset}:;')
			if fast != '' {
				fast_count++
				// Budget is shared with all nested calls. An exhausted budget is
				// reported by the ordinary VM path at precisely this instruction.
				if bulk_step == '' { source.writeln('if(${budget_empty}) goto S${offset};') }
				// Guards precede decrement so a slow exit consumes exactly once.
				write_native_fast_step(mut source, fast, offset, budget_step)
				if instruction.op == .jump {
					source.writeln('goto L${instruction.target};')
				} else if instruction.op == .end {
					source.writeln('*pc=0xfffffffe; return UINT32_MAX;')
				} else if !fast_compile || has_plan {
					source.writeln('goto L${offset + 1};')
				}
				if fast_compile && !has_plan {
					fallbacks.writeln('S${offset}: next=${offset}; goto fallback;')
					continue
				}
			}
			source.writeln('S${offset}:;')
			// The VM callbacks install the throwing PC before they run the
			// operation. Native code only writes the PC on its own exits.
			// Every invocation binds the callback. It can use the generic
			// step if the plan does not match the live executable.
			if bulk_property {
				source.writeln('selected_plan=${property_table}[${row}]; goto property_dispatch;')
				separate_properties = true
				continue
			}
			if property_plan := plan {
				source.writeln('{ static const uint32_t plan[]={${property_plan}}; next=property(state,(void*)plan); }')
			} else {
				source.writeln('next=slow(state,${offset});')
			}
			source.writeln('if(next==${offset + 1}) goto L${offset + 1}; return next;')
		}
		if slow_start >= 0 {
			if fast_compile {
				write_native_bulk_helper_labels(mut source, mut helper_dispatch, slow_start, executable.instructions.len, combined_helpers)
			} else {
				write_native_slow_span(mut source, mut dispatch, slow_start, executable.instructions.len)
			}
		}
		source.writeln('L${executable.bytecode_length}: *pc=${executable.bytecode_length}; return UINT32_MAX;')
		if combined_helpers || fallbacks.len != 0 || helper_dispatch.len != 0 || move_dispatch.len != 0 || planned_dispatch.len != 0 {
			// Only the bulk -O0 variant shares this backward dispatch edge.
			// A nonsequential fallback still returns to the VM for reentry.
			unsafe { source.write_ptr(fallbacks.data, fallbacks.len) }
			fallbacks.clear()
			if combined_helpers {
				write_native_combined_routes(mut source, &helper_mask, property_table)
			} else if helper_dispatch.len == 0 {
				source.writeln('fallback: { uint32_t current=next; next=slow(state,current); if(next==current+1) goto dispatch; return next; }')
			} else {
				// Entry is a valid bytecode PC and each iteration tests only its
				// successor. The string terminator ends a final helper span.
				source.write_string('fallback: { static const char helper_pc[]="')
				unsafe { source.write_ptr(helper_mask.data, helper_mask.len) }
				source.writeln('"; do { uint32_t current=next; next=slow(state,current); if(next!=current+1) return next; } while(helper_pc[next]==\'1\'); goto dispatch; }')
			}
		}
		helper_mask.clear()
		if separate_properties {
			// The first word is the original bytecode PC. The callback still
			// handles accounting, live operand checks and exception targets.
			source.writeln('property_dispatch: { uint32_t current=selected_plan[0]; next=property(state,(void*)selected_plan); if(next==current+1) goto dispatch; return next; }')
		}
		if move_dispatch.len != 0 { moves.write_dispatch(mut source, mut tables, word_literals) }
		if planned_dispatch.len != 0 { steps.write_dispatch(mut source, mut tables, word_literals) }
		if combined_helpers {
			source.writeln('dispatch: if(next<${executable.instructions.len}u && helper_routes[next]) goto fallback; switch(next) {')
		} else {
			source.writeln('dispatch: switch(next) {')
		}
		unsafe { source.write_ptr(dispatch.data, dispatch.len) }
		dispatch.clear()
		if helper_dispatch.len != 0 {
			unsafe { source.write_ptr(helper_dispatch.data, helper_dispatch.len) }
			source.writeln('goto fallback;')
			helper_dispatch.clear()
		}
		if move_dispatch.len != 0 {
			unsafe { source.write_ptr(move_dispatch.data, move_dispatch.len) }
			source.writeln('goto moves;')
			move_dispatch.clear()
		}
		if planned_dispatch.len != 0 {
			unsafe { source.write_ptr(planned_dispatch.data, planned_dispatch.len) }
			source.writeln('goto planned;')
			planned_dispatch.clear()
		}
		// The slow callback leaves the throwing PC installed for source maps
		// and the queued jobs run while unwinding. Its exit marker is not a PC.
		source.writeln('case UINT32_MAX: return UINT32_MAX; default: *pc=next; return UINT32_MAX; } }')
	}
	return source.str(), fast_count, preamble_length
}

fn write_native_property_table(mut source strings.Builder, mut tables NativeBulkTables, plans [][native_property_plan_words]u32, literals bool) string {
	if literals {
		source.writeln('const uint32_t *selected_plan;')
		return tables.write(mut source, 'plans', &plans[0][0], plans.len, native_property_plan_words, false)
	}
	source.writeln('const uint32_t *selected_plan; static const uint32_t plans[][${native_property_plan_words}]={')
	for plan in plans {
		source.writeln('{${native_property_plan_text(plan)}},')
	}
	source.writeln('};')
	return 'plans'
}

// Consecutive instructions that only invoke the VM helper share one C loop.
// An explicit native branch enters at L; a resumed bytecode PC enters at R
// and keeps its own starting index. The callback still owns each instruction's
// budget, exceptions and suspension, and a nonsequential result returns to V.
fn write_native_slow_span(mut source strings.Builder, mut dispatch strings.Builder, start int, end int) {
	if end == start + 1 {
		dispatch.writeln('case ${start}: goto L${start};')
		source.writeln('L${start}: next=slow(state,${start}); if(next==${end}) goto L${end}; return next;')
		return
	}
	source.writeln('L${start}: next=${start};')
	source.writeln('R${start}: do { uint32_t current=next; next=slow(state,current); if(next!=current+1) return next; } while(next<${end}); goto L${end};')
	for offset in start .. end {
		dispatch.writeln('case ${offset}:')
	}
	dispatch.writeln('goto R${start};')
}

// Static branches and native fallthrough enter at L. Resume dispatch already
// has the actual bytecode PC, including positions inside a helper span.
fn write_native_bulk_helper_labels(mut source strings.Builder, mut dispatch strings.Builder, start int, end int, combined_helpers bool) {
	source.writeln('L${start}: next=${start}; goto fallback;')
	if !combined_helpers {
		for offset in start .. end {
			dispatch.writeln('case ${offset}:')
		}
	}
}

fn native_bulk_instruction(instruction Instruction, executable &Executable, pc u32, truth_branch bool) !string {
	budget := 'budget,limited,fast_steps'
	return match instruction.op {
		.jump, .nop { 'if(!count_step(${budget})) goto SLOW;' }
		.end {
			src := native_slot(instruction.lhs, executable)!
			'if(!finish_value(v,${src},${budget})) goto SLOW;'
		}
		.mov {
			dst := native_slot(instruction.dst, executable)!
			src := native_slot(instruction.lhs, executable)!
			'if(!move_value(v,${dst},${src},${budget})) goto SLOW;'
		}
		.get_argument {
			dst := native_slot(instruction.dst, executable)!
			argument := u64(executable.registers_and_locals_count) + u64(executable.constants.len) + instruction.identifier
			'if(!read_arg(v,${dst},${argument}u,argc,${instruction.identifier}u,${budget})) goto SLOW;'
		}
		.get_binding, .get_callee_and_this { native_binding_instruction(instruction, executable, pc, true) }
		.add {
			dst := native_slot(instruction.dst, executable)!
			left := native_slot(instruction.lhs, executable)!
			right := native_slot(instruction.rhs, executable)!
			'if(!add_number_pair(v,${dst},${left},${right},${budget},${int(native_tagged_integer_addition)},state)) goto SLOW;'
		}
		.jump_if_true, .jump_if_false, .not_op {
			if !truth_branch { return '' }
			src := native_slot(instruction.lhs, executable)!
			truth := 'branch=branch_truth(v[${src}],${budget}); if(branch<0) goto SLOW; '
			if instruction.op == .not_op {
				dst := native_slot(instruction.dst, executable)!
				return truth + 'v[${dst}]=boolean(!branch);'
			}
			condition := if instruction.op == .jump_if_false { '!branch' } else { 'branch' }
			truth + 'if(${condition}) goto L${instruction.target};'
		}
		else { '' }
	}
}

// These operations can share the same lowering with a bulk function plan.
const native_primitive_unary_ops = [OpCode.increment, .decrement, .to_numeric, .unary_plus,
	.unary_minus, .typeof_op, .bitwise_not, .to_string, .to_property_key]
const native_primitive_binary_ops = [OpCode.add, .sub, .mul, .div, .mod_, .exp, .less_than,
	.less_than_equals, .greater_than, .greater_than_equals, .strict_equals, .strict_inequals,
	.loose_equals, .loose_inequals, .bitwise_and, .bitwise_or, .bitwise_xor, .left_shift,
	.right_shift, .unsigned_right_shift]

fn native_fast_instruction(instruction Instruction, executable &Executable) !string {
	op := instruction.op
	if op in [.jump, .nop] { return 'BUDGET' }
	if op == .get_argument {
		dst := native_slot(instruction.dst, executable)!
		argument := u64(executable.registers_and_locals_count) + u64(executable.constants.len) + instruction.identifier
		return 'BUDGET v[${dst}]=argc>${instruction.identifier}u ? v[${argument}] : (NV){0};'
	}
	binary := op in native_primitive_binary_ops
	if binary || op in native_primitive_unary_ops {
		if !use_native_primitive_ops() && op in [.typeof_op, .loose_equals, .loose_inequals] { return '' }
		left := 'v[${native_slot(instruction.lhs, executable)!}]'
		right := if binary { 'v[${native_slot(instruction.rhs, executable)!}]' } else { '' }
		dst := 'v[${native_slot(instruction.dst, executable)!}]'
		if slots := native_nullish_literal_operands(instruction, executable) {
			value := 'v[${native_slot(slots[0], executable)!}]'
			literal := 'v[${native_slot(slots[1], executable)!}]'
			negate := if op == .loose_inequals { '!' } else { '' }
			return 'if(NV_IS_EMPTY(${value}) || !NV_IS_NULLISH(${literal})) goto SLOW;\nBUDGET ${dst}=boolean(${negate}NV_IS_NULLISH(${value}));'
		}
		if op == .add && native_tagged_integer_addition {
			return '{ NV result; int kind=numeric_add(${left},${right},&result,1); if(!kind) goto SLOW; BUDGET ${dst}=result; count_tagged_addition(state,limited,kind); }'
		}
		dynamic_nullish := if native_dynamic_nullish_equality { '1' } else { '0' }
		return native_primitive_step_source(op, left, right, dst, dynamic_nullish)
	}
	if op !in [.mov, .end, .jump_if_true, .jump_if_false, .jump_if_nullish, .not_op, .require_object_coercible] {
		return ''
	}
	left := 'v[${native_slot(instruction.lhs, executable)!}]'
	mut code := 'if(NV_IS_EMPTY(${left})) goto SLOW;\n'
	if op == .end {
		return code + 'BUDGET v[${register_return_value}]=${left}; v[${register_exception}]=immediate(${value_empty_bits});'
	}
	if op == .mov {
		return code + 'BUDGET v[${native_slot(instruction.dst, executable)!}]=${left};'
	}
	if op in [.jump_if_nullish, .require_object_coercible] {
		nullish := '(NV_IS_NULLISH(${left}))'
		return if op == .jump_if_nullish { code + 'BUDGET if${nullish} goto L${instruction.target};' }
			else { code + 'if${nullish} goto SLOW; BUDGET' }
	}
	if !use_native_primitive_ops() {
		code += 'if(tag(${left})==${int(ValueTag.string)}) goto SLOW;\n'
	}
	// BigInt goes through the VM before the instruction is charged.
	code += '{ int truth=primitive_truth(${left}); if(truth<0) goto SLOW; BUDGET '
	if op == .not_op {
		return code + 'v[${native_slot(instruction.dst, executable)!}]=boolean(!truth); }'
	}
	return code + 'if(${if op == .jump_if_false { '!' } else { '' }}truth) goto L${instruction.target}; }'
}

fn native_primitive_step_source(op OpCode, left string, right string, destination string, dynamic_nullish string) string {
	mut code := 'if(NV_IS_EMPTY(${left})) goto SLOW;\n'
	if op == .typeof_op {
		return code + '{ void *type_name=primitive_typeof(state,${left}); if(!type_name) goto SLOW; BUDGET ${destination}=(NV){type_name}; }'
	}
	if op in [.to_string, .to_property_key, .to_numeric] {
		guard := match op {
			.to_string { 'tag(${left})==${int(ValueTag.string)}' }
			.to_property_key { 'tag(${left})==${int(ValueTag.string)} || tag(${left})==${int(ValueTag.symbol)}' }
			else { 'number(${left}) || tag(${left})==${int(ValueTag.bigint)}' }
		}
		return code + 'if(!(${guard})) goto SLOW; BUDGET ${destination}=${left};'
	}
	if use_native_primitive_ops() && op in [.strict_equals, .strict_inequals, .loose_equals, .loose_inequals] {
		return code + native_primitive_equality(op, left, right, destination, dynamic_nullish)
	}
	if op in [.increment, .decrement, .unary_plus, .unary_minus, .bitwise_not] {
		code += 'if(!number(${left})) goto SLOW;\n'
		value := match op {
			.increment { 'decoded_number(${left})+1' }
			.decrement { 'decoded_number(${left})-1' }
			.unary_minus { '-decoded_number(${left})' }
			.bitwise_not { 'signed_bits(~uint32_bits(decoded_number(${left})))' }
			else { 'decoded_number(${left})' }
		}
		return code + 'BUDGET ${destination}=num(${value});'
	}
	if use_native_primitive_ops() && op in [.less_than, .less_than_equals, .greater_than, .greater_than_equals] {
		operator := native_number_operator(op)
		return code + '{ int strings=tag(${left})==${int(ValueTag.string)} && tag(${right})==${int(ValueTag.string)}; if(!strings && (!number(${left}) || !number(${right}))) goto SLOW; BUDGET ${destination}=boolean(strings ? string_order(${left},${right}) ${operator} 0 : decoded_number(${left}) ${operator} decoded_number(${right})); }'
	}
	code += 'if(!number(${left}) || !number(${right})) goto SLOW;\n'
	return code + 'BUDGET ${destination}=${native_number_binary(op, 'decoded_number(${left})', 'decoded_number(${right})')};'
}

fn native_number_operator(op OpCode) string {
	return match op {
		.add { '+' }
		.sub { '-' }
		.mul { '*' }
		.div { '/' }
		.less_than { '<' }
		.less_than_equals { '<=' }
		.greater_than { '>' }
		.greater_than_equals { '>=' }
		.strict_equals { '==' }
		else { '!=' }
	}
}
