// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import rand

fn test_native_template_stack_bounds_are_lazy_and_keep_the_frame_reserve() {
	directory := os.join_path(os.temp_dir(), 'vox-template-stack-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_native_code_cache(directory, '/usr/bin/false')!
	defer { vm.close_native_code() or {} }
	mut record := SourceTextModule.parse('export function first(){ return 41 }
		export function second(){ return 42 }', vm.realm(), 'stack.mjs', unsafe { nil })!
	source := record.compile_module(mut vm)!
	tier := vm.native_tier or { panic('native tier') }
	mut cache := tier.persistent or { panic('disk cache') }
	first := record.parsed.function_table.record(0) or { panic('first template') }
	second := record.parsed.function_table.record(1) or { panic('second template') }

	mut cold := NativeTemplatePreparation{}
	cold.prepare_function(mut vm, mut cache, source, first, 'stack.mjs', none)!
	assert cold.prepared == 1 && cold.unsupported == 0
	expected := if reuse_native_template_stack_bounds {
		StackInfo.new().base + compiler_stack_reserve
	} else {
		uint(0)
	}
	assert cold.compiler_stack_minimum == expected

	mut cached := NativeTemplatePreparation{}
	cached.prepare_function(mut vm, mut cache, source, first, 'stack.mjs', none)!
	assert cached.prepared == 1
	assert cached.compiler_stack_minimum == 0

	// A snapshot never exempts a later body from checking its live frame.
	cold.compiler_stack_minimum = C.vox_ak_current_frame_address() + 128 * 1024
	cold.prepare_function(mut vm, mut cache, source, second, 'stack.mjs', none)!
	if reuse_native_template_stack_bounds {
		assert cold.prepared == 1 && cold.unsupported == 1
		assert cold.diagnostics[0].contains('bytecode compilation stack budget exceeded')
	} else {
		assert cold.prepared == 2 && cold.unsupported == 0
	}
}

fn test_native_templates_restore_syntax_only_when_a_body_needs_it() {
	if keep_parse_syntax { return }
	directory := os.join_path(os.temp_dir(), 'vox-templates-released-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	source := 'globalThis.effects=0;export function warm(){return 42}
		export function late(){effects++;return 9}/*' + 'x'.repeat(syntax_arena_minimum_bytes) + '*/'
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_native_code_cache(directory, '/usr/bin/false')!
	defer { vm.close_native_code() or {} }
	mut record := SourceTextModule.parse(source, vm.realm(), 'released.mjs', unsafe { nil })!
	record.link(mut vm)!
	assert record.evaluate(mut vm)!.promise.state == .fulfilled
	warm := record.export_value(mut vm, utf16_string('warm'))!
	assert call(mut vm, warm, js_undefined(), [])!.as_i32() == 42
	record.parsed.release_syntax()
	assert record.parsed.syntax_is_released()
	before := vm.realm().function_compilation_stats()
	first := record.prepare_native_function_templates(mut vm, 0, 1)!
	assert !first.done && first.prepared == 1 && first.unsupported == 0
	assert vm.realm().function_compilation_stats().compiled == before.compiled
	assert record.parsed.syntax_is_released() == native_template_syntax_on_demand

	// An inconsistent released record should stop the batch at the first
	// failed restoration rather than treating all remaining bodies as bad.
	record.parsed.release_syntax()
	mut late := record.parsed.function_table.record(first.next_index) or { panic('missing late template') }
	end := late.source_text_end
	late.source_text_end--
	if _ := record.prepare_native_function_templates(mut vm, first.next_index, 1) {
		assert false, 'an inconsistent released record entered the native template batch'
	} else {
		assert err.msg() == 'LibJS function ranges changed when parsing a released source'
	}
	assert record.parsed.syntax_is_released()
	late.source_text_end = end
	second := record.prepare_native_function_templates(mut vm, first.next_index, 1)!
	assert second.done && second.prepared == 1 && second.unsupported == 0
	assert !record.parsed.syntax_is_released()
	assert vm.global_object().get(mut vm, PropertyName.from_str('effects'))!.as_i32() == 0
}

fn test_native_templates_visit_unmaterialized_records_in_a_complete_bytecode_cache() {
	if keep_parse_syntax || code_cache_disabled { return }
	directory := os.join_path(os.temp_dir(), 'vox-templates-stored-records-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	bytecode := os.join_path(directory, 'bytecode')
	source := 'export function outer(){return function nested(){return 42}}/*'
		+ 'x'.repeat(syntax_arena_minimum_bytes) + '*/'
	mut seed := VM.create()
	create_simple_execution_context(mut seed)
	seed.enable_code_cache(bytecode)!
	seed.enable_native_code_cache(os.join_path(directory, 'seed-native'), '/usr/bin/false')!
	mut original := SourceTextModule.parse(source, seed.realm(), 'stored.mjs', unsafe { nil })!
	original.link(mut seed)!
	assert original.prepare_native_function_templates(mut seed, 0, 8)!.prepared == 2
	assert seed.release_idle_syntax(i64(1) << 62) >= 1
	seed.close_native_code()!

	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_code_cache(bytecode)!
	vm.enable_native_code_cache(os.join_path(directory, 'reopen-native'), '/usr/bin/false')!
	defer { vm.close_native_code() or {} }
	parsed := vm.load_code_cache(source, .module, ParseOptions{}) or {
		panic('missing compiled module cache')
	}
	mut loaded := &SourceTextModule{module_realm: vm.realm(), module_filename: 'stored.mjs', parsed: parsed}
	loaded.link(mut vm)!
	assert parsed.syntax_is_released()
	assert parsed.function_table.entries.any(it == none)
	batch := loaded.prepare_native_function_templates(mut vm, 0, 8)!
	assert batch.done && batch.prepared == 2 && batch.unsupported == 0
	assert parsed.syntax_is_released() == native_template_syntax_on_demand
	assert parsed.function_table.entries.all(it != none)
}

fn test_template_syntax_priority_reclaims_only_less_expensive_unheld_reservations() {
	quarter := native_template_syntax_limit / 4
	small := &ParsedSource{source_text: 'a'.repeat(1000)}
	medium := &ParsedSource{source_text: 'b'.repeat(3000)}
	held := &ParsedSource{source_text: 'c'.repeat(1000)}
	large := &ParsedSource{source_text: 'd'.repeat(10000)}
	mut cache := NativeCodeCache{template_syntax_reserved: native_template_syntax_limit}
	cache.module_bytecode_jobs[voidptr(small)] = NativeTemplateBytecodeJob{parsed: small, syntax_capacity: quarter}
	cache.module_bytecode_jobs[voidptr(medium)] = NativeTemplateBytecodeJob{parsed: medium, syntax_capacity: quarter}
	cache.module_bytecode_jobs[voidptr(held)] = NativeTemplateBytecodeJob{
		parsed: held
		syntax_capacity: quarter
		syntax_held_until_ns: 1
	}
	cache.module_bytecode_jobs[voidptr(large)] = NativeTemplateBytecodeJob{parsed: large, syntax_capacity: quarter}
	assert !cache.reclaim_template_syntax_capacity(3500, 2 * quarter)
	assert !cache.reclaim_template_syntax_capacity(5000, 3 * quarter)
	assert cache.template_syntax_reserved == native_template_syntax_limit
	for _, job in cache.module_bytecode_jobs {
		assert job.syntax_capacity == quarter
	}

	assert cache.reclaim_template_syntax_capacity(5000, 2 * quarter)
	assert cache.module_bytecode_jobs.len == 4
	for key, job in cache.module_bytecode_jobs {
		assert job.syntax_capacity == if key == voidptr(held) || key == voidptr(large) {
			quarter
		} else {
			0
		}
	}
	assert cache.template_syntax_reserved == 2 * quarter
}

fn test_template_syntax_reservations_survive_reclaim_scratch_at_map_growth_boundaries() {
	for count in 2 .. 48 {
		mut cache := NativeCodeCache{template_syntax_reserved: i64(count)}
		for _ in 0 .. count {
			parsed := &ParsedSource{source_text: 'x'}
			cache.module_bytecode_jobs[voidptr(parsed)] = NativeTemplateBytecodeJob{
				parsed: parsed
				syntax_capacity: 1
			}
		}
		assert cache.reclaim_template_syntax_capacity(2, 1)
		assert cache.module_bytecode_jobs.len == count
		for key, job in cache.module_bytecode_jobs {
			assert key == voidptr(job.parsed)
			stored := cache.module_bytecode_jobs[key] or { panic('missing retained reservation') }
			assert stored.syntax_capacity == job.syntax_capacity
		}
		assert cache.template_syntax_reserved == count - 1
	}
}

fn test_template_syntax_priority_frees_space_with_less_source_to_reparse() {
	small := &ParsedSource{source_text: 'x'.repeat(2000)}
	medium := &ParsedSource{source_text: 'y'.repeat(3000)}
	large_arena := &ParsedSource{source_text: 'z'.repeat(4500)}
	mut cache := NativeCodeCache{template_syntax_reserved: 3 << 20}
	for parsed in [small, medium, large_arena] {
		capacity := if voidptr(parsed) == voidptr(large_arena) { i64(2 << 20) } else { i64(512 << 10) }
		cache.module_bytecode_jobs[voidptr(parsed)] = NativeTemplateBytecodeJob{
			parsed: parsed
			syntax_capacity: capacity
		}
	}
	assert cache.reclaim_template_syntax_capacity(4800, 2 << 20)
	assert cache.template_syntax_reserved == 1 << 20
	for key, job in cache.module_bytecode_jobs {
		assert job.syntax_capacity == if key == voidptr(large_arena) { 0 } else { 512 << 10 }
	}
}

fn test_template_syntax_grace_publishes_bytecode_after_finish_cancel_or_expiry() {
	if keep_parse_syntax || !share_native_template_bytecode || code_cache_completion_disabled
		|| !retain_native_template_syntax {
		return
	}
	for action in ['finish', 'cancel', 'expire'] {
		check_template_syntax_grace(action)!
	}
}

fn check_template_syntax_grace(action string) ! {
	directory := os.join_path(os.temp_dir(), 'vox-template-syntax-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	bytecode := os.join_path(directory, 'bytecode')
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_code_cache(bytecode)!
	vm.enable_native_code_cache_with_options(os.join_path(directory, 'native'), '/usr/bin/false',
		NativeCodeCacheOptions{defer_keys_for_new_cache: true})!
	vm.host_wants_code_cache_completion = fn () {}
	source := 'export function parked(){return 42}\n/*' + 'x'.repeat(syntax_arena_minimum_bytes) + '*/'
	mut record := SourceTextModule.parse(source, vm.realm(), 'parked.mjs', unsafe { nil })!
	vm.reserve_native_template_bytecode(record.parsed)
	tier := vm.native_tier or { return error('missing native tier') }
	cache := tier.persistent or { return error('missing native cache') }
	reserved := cache.template_syntax_reserved
	vm.reserve_native_template_bytecode(record.parsed)
	assert reserved > 0 && reserved == cache.template_syntax_reserved
	record.link(mut vm)!
	assert record.evaluate(mut vm)!.promise.state == .fulfilled
	entry := code_cache_entry(record.parsed) or { return error('missing bytecode cache entry') }
	path := vm.code_cache_path(entry.key)
	due := vm.next_idle_syntax_release_ns() or { return error('missing idle deadline') }
	assert due == record.parsed.syntax_last_use + vm.syntax_idle_ns
	assert !vm.native_template_syntax_is_held(record.parsed, due)
	assert vm.release_idle_syntax(due) == 0
	assert record.parsed.syntax_attached && !os.is_file(path)
	grace := vm.next_idle_syntax_release_ns() or { return error('missing grace deadline') }
	assert grace == due + native_template_syntax_grace_ns
	assert vm.native_template_syntax_is_held(record.parsed, grace - 1)
	assert !vm.native_template_syntax_is_held(record.parsed, grace)
	assert vm.release_idle_syntax(grace - 1) == 0

	if action == 'finish' {
		batch := record.prepare_native_function_templates(mut vm, 0, 8)!
		assert batch.done && batch.prepared == 1
		vm.finish_native_template_bytecode(record.parsed)
		assert code_cache_file_is_complete(path) && !code_cache_completion_has_jobs(bytecode)
	} else {
		if action == 'expire' {
			assert vm.release_idle_syntax(grace) == 1
			assert cache.template_syntax_reserved == 0
			assert !code_cache_completion_has_jobs(bytecode)
		}
		vm.cancel_native_template_bytecode()
		assert os.is_file(path) && !code_cache_file_is_complete(path)
		assert code_cache_completion_has_jobs(bytecode)
		assert complete_next_code_cache_job(bytecode)!
		assert code_cache_file_is_complete(path)
	}
	assert record.parsed.syntax_is_released() && cache.template_syntax_reserved == 0
	assert !vm.native_template_syntax_is_held(record.parsed, due)
	vm.close_native_code()!
}

fn test_module_templates_reuse_work_from_observed_executables() {
	for defer_keys in [false, true] {
		directory := os.join_path(os.temp_dir(), 'vox-observed-template-' + rand.uuid_v4())
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.enable_native_code_cache_with_options(directory, '/usr/bin/clang', NativeCodeCacheOptions{
			defer_keys_for_new_cache: defer_keys
		})!
		mut record := SourceTextModule.parse('globalThis.effects=0; export function called(x){return x+1}
			export function later(){effects++;return 42}', vm.realm(), 'observed.mjs', unsafe { nil })!
		record.link(mut vm)!
		assert record.evaluate(mut vm)!.promise.state == .fulfilled
		called := record.export_value(mut vm, utf16_string('called'))!
		later := record.export_value(mut vm, utf16_string('later'))!
		assert call(mut vm, called, js_undefined(), [Value.from_i32(40)])!.as_i32() == 41
		assert vm.native_code_cache_stats().deferred_key_executables == if defer_keys { 1 } else { 0 }

		before := vm.native_code_cache_stats()
		batch := record.prepare_native_function_templates(mut vm, 0, 8)!
		assert batch.done && batch.prepared == 2 && batch.unsupported == 0
		assert batch.queued == if defer_keys && !reuse_observed_native_templates { 2 } else { 1 }
		assert vm.native_code_cache_stats().observed_template_reuses == if reuse_observed_native_templates { u64(1) } else { u64(0) }
		assert vm.global_object().get(mut vm, PropertyName.from_str('effects'))!.as_i32() == 0
		vm.diagnose_native_code(true)!
		stats := vm.flush_native_code_cache()!
		assert stats.pending_executables == 0 && stats.compiled_executables == 3
		expected_reuse := native_update_deferred_cache_keys && defer_keys && !reuse_observed_native_templates
		assert stats.pending_identity_reuses == u64(expected_reuse)
		enabled := share_native_template_disk_keys && !reuse_observed_native_templates
		assert stats.reused_template_disk_keys == if enabled { u64(1) } else { u64(0) }
		mut expected_encodings := u64(1) // The uncalled function.
		if defer_keys { expected_encodings++ }
		if !share_native_template_disk_keys && !reuse_observed_native_templates {
			expected_encodings++
		}
		assert stats.encoded_disk_keys - before.encoded_disk_keys == expected_encodings
		tier := vm.native_tier or { panic('missing tier') }
		cache := tier.persistent or { panic('missing cache') }
		assert cache.deferred_template_keys.len == 0

		prepared_again := record.prepare_native_function_templates(mut vm, 0, 8)!
		assert prepared_again.done && prepared_again.queued == 0
		vm.diagnose_native_code(true)!
		assert call(mut vm, called, js_undefined(), [Value.from_i32(41)])!.as_i32() == 42
		assert call(mut vm, later, js_undefined(), [])!.as_i32() == 42
		assert vm.diagnose_native_code(false)!.entries == 2
		assert vm.global_object().get(mut vm, PropertyName.from_str('effects'))!.as_i32() == 1
		vm.close_native_code()!
		os.rmdir_all(directory)!
	}
}

fn test_discarded_template_key_is_removed_with_its_deferred_executable() {
	if !share_native_template_disk_keys || reuse_observed_native_templates { return }
	directory := os.join_path(os.temp_dir(), 'vox-discarded-template-key-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_native_code_cache_with_options(directory, '/usr/bin/false', NativeCodeCacheOptions{
		defer_keys_for_new_cache: true
	})!
	defer { vm.close_native_code() or { panic(err) } }
	mut record := SourceTextModule.parse('export function called(x){return x+1}', vm.realm(),
		'discard-template.mjs', unsafe { nil })!
	record.link(mut vm)!
	assert record.evaluate(mut vm)!.promise.state == .fulfilled
	called := record.export_value(mut vm, utf16_string('called'))!
	assert call(mut vm, called, js_undefined(), [Value.from_i32(40)])!.as_i32() == 41
	assert record.prepare_native_function_templates(mut vm, 0, 1)!.queued == 1
	tier := vm.native_tier or { panic('missing tier') }
	cache := tier.persistent or { panic('missing cache') }
	assert cache.deferred_template_keys.len == 1
	vm.discard_pending_native_cache_work()
	assert cache.cold_executables.len == 0 && cache.deferred_template_keys.len == 0
	before := vm.native_code_cache_stats()
	assert record.prepare_native_function_templates(mut vm, 0, 1)!.queued == 1
	assert call(mut vm, called, js_undefined(), [Value.from_i32(41)])!.as_i32() == 42
	after := vm.native_code_cache_stats()
	assert after.encoded_disk_keys == before.encoded_disk_keys + 1
	assert after.reused_template_disk_keys == before.reused_template_disk_keys
}

fn test_native_templates_complete_the_released_bytecode_cache() {
	if keep_parse_syntax || !share_native_template_bytecode || code_cache_completion_disabled || !code_cache_covered_write { return }
	directory := os.join_path(os.temp_dir(), 'vox-shared-template-bytecode-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	bytecode := os.join_path(directory, 'bytecode')
	native := os.join_path(directory, 'native')
	source := 'globalThis.effects=0;export function early(x){return x+1}\n'
		+ 'export function late(){effects++;return 42}\n/*' + 'x'.repeat(syntax_arena_minimum_bytes) + '*/'
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_code_cache(bytecode)!
	vm.enable_native_code_cache_with_options(native, '/usr/bin/clang', NativeCodeCacheOptions{
		defer_keys_for_new_cache: true
	})!
	vm.host_wants_code_cache_completion = fn () { panic('the native templates own this work') }
	mut record := SourceTextModule.parse(source, vm.realm(), 'shared-template.mjs', unsafe { nil })!
	vm.reserve_native_template_bytecode(record.parsed)
	record.link(mut vm)!
	evaluation := record.evaluate(mut vm)!
	released := vm.release_idle_syntax(i64(1) << 62)
	path := vm.code_cache_path(code_cache_entry(record.parsed)?.key)
	if evaluation.promise.state != .fulfilled || released == 0 || code_cache_file_is_complete(path)
		|| code_cache_completion_has_jobs(bytecode) {
		panic('expected an incomplete cache file reserved by native templates')
	}
	first := record.prepare_native_function_templates(mut vm, 0, 1)!
	assert !first.done && first.prepared == 1
	released_again := vm.release_idle_syntax(i64(1) << 62)
	assert released_again >= 1
	assert !code_cache_completion_has_jobs(bytecode)
	last := record.prepare_native_function_templates(mut vm, first.next_index, 8)!
	assert last.done && last.prepared == 1
	vm.finish_native_template_bytecode(record.parsed)
	effects := vm.global_object().get(mut vm, PropertyName.from_str('effects'))!
	if !code_cache_file_is_complete(path) || code_cache_completion_has_jobs(bytecode) || effects.as_i32() != 0 {
		panic('native templates did not complete the file without running author code')
	}
	compiled := vm.flush_native_code_cache()!
	assert compiled.compiled_executables >= 2
	vm.close_native_code()!

	mut revisit := VM.create()
	create_simple_execution_context(mut revisit)
	revisit.enable_code_cache(bytecode)!
	revisit.enable_native_code_cache(native, '/usr/bin/false')!
	parsed := revisit.load_code_cache(source, .module, ParseOptions{}) or { panic('missing shared bytecode') }
	mut loaded := &SourceTextModule{module_realm: revisit.realm(), module_filename: 'shared-template.mjs', parsed: parsed}
	loaded.link(mut revisit)!
	later_evaluation := loaded.evaluate(mut revisit)!
	assert later_evaluation.promise.state == .fulfilled
	revisit.diagnose_native_code(true)!
	late := loaded.export_value(mut revisit, utf16_string('late'))!
	value := call(mut revisit, late, js_undefined(), [])!
	activity := revisit.diagnose_native_code(false)!
	if value.as_i32() != 42 || !parsed.syntax_is_released() || activity.entries == 0
		|| revisit.native_code_cache_stats().compiler_invocations != 0 {
		panic('revisit did not execute cached native code with its syntax released')
	}
	revisit.close_native_code()!
}

fn test_cancelled_native_templates_return_incomplete_bytecode_to_the_helper() {
	if keep_parse_syntax || !share_native_template_bytecode || code_cache_completion_disabled { return }
	verify_native_template_bytecode_handoff(false)!
	verify_native_template_bytecode_handoff(true)!
}

fn verify_native_template_bytecode_handoff(fail_write bool) ! {
	directory := os.join_path(os.temp_dir(), 'vox-cancelled-template-bytecode-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	bytecode := os.join_path(directory, 'bytecode')
	source := 'export function late(){return 42}\n/*' + 'x'.repeat(syntax_arena_minimum_bytes) + '*/'
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_code_cache(bytecode)!
	vm.enable_native_code_cache_with_options(os.join_path(directory, 'native'), '/usr/bin/false', NativeCodeCacheOptions{
		defer_keys_for_new_cache: true
	})!
	vm.host_wants_code_cache_completion = fn () {}
	mut record := SourceTextModule.parse(source, vm.realm(), 'cancelled-template.mjs', unsafe { nil })!
	vm.reserve_native_template_bytecode(record.parsed)
	record.link(mut vm)!
	evaluation := record.evaluate(mut vm)!
	assert evaluation.promise.state == .fulfilled
	other_source := 'export function other(){return 17}\n/*' + 'y'.repeat(syntax_arena_minimum_bytes) + '*/'
	mut other := SourceTextModule.parse(other_source, vm.realm(), 'unreserved.mjs', unsafe { nil })!
	other.link(mut vm)!
	other_evaluation := other.evaluate(mut vm)!
	assert other_evaluation.promise.state == .fulfilled
	released := vm.release_idle_syntax(i64(1) << 62)
	assert released >= 1
	entry := code_cache_entry(record.parsed) or { return error('missing reserved bytecode cache entry') }
	other_entry := code_cache_entry(other.parsed) or { return error('missing unrelated bytecode cache entry') }
	path := vm.code_cache_path(entry.key)
	other_path := vm.code_cache_path(other_entry.key)
	assert code_cache_completion_has_jobs(bytecode)
	other_completed := complete_next_code_cache_job(bytecode)!
	if !other_completed || !code_cache_file_is_complete(other_path) || code_cache_file_is_complete(path)
		|| code_cache_completion_has_jobs(bytecode) {
		panic('the unrelated module should complete while the reserved module waits')
	}
	if fail_write {
		batch := record.prepare_native_function_templates(mut vm, 0, 1)!
		assert batch.done && batch.prepared == 1
		// Keep the earlier partial file available to the helper, but
		// make it impossible to publish the completed file here.
		prefix := os.dir(path)
		partial := prefix + '.partial-test'
		os.rename(prefix, partial)!
		os.write_file(prefix, 'blocked cache directory')!
		vm.finish_native_template_bytecode(record.parsed)
		os.rm(prefix)!
		os.rename(partial, prefix)!
	} else {
		vm.close_native_code()!
	}
	assert code_cache_completion_has_jobs(bytecode)
	handoff_completed := complete_next_code_cache_job(bytecode)!
	if !handoff_completed || !code_cache_file_is_complete(path) || code_cache_completion_has_jobs(bytecode) {
		return error('unfinished native templates did not hand the module back to the helper')
	}
	vm.close_native_code()!
}

fn test_lazy_module_templates_compile_without_author_side_effects_and_cover_later_nested_calls() {
	directory := os.join_path(os.temp_dir(), 'vox-module-templates-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	for visit in 0 .. 2 {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.enable_native_code_cache(directory, if visit == 0 {
			'/usr/bin/clang'
		} else {
			'/usr/bin/false'
		})!
		mut module_record := SourceTextModule.parse('globalThis.effects=0;export function factory(){effects++;return function nested(){return 42}}', vm.realm(), 'lazy-templates.mjs', unsafe { nil })!
		module_record.link(mut vm)!
		assert module_record.evaluate(mut vm)!.promise.state == .fulfilled
		if visit == 0 {
			assert module_record.module_executable?.instructions.len > 0
			assert module_record.module_executable?.operand_slots.cap == 0
			first := module_record.prepare_native_function_templates(mut vm, 0, 1)!
			assert !first.done && first.prepared == 1 && first.unsupported == 0
			last := module_record.prepare_native_function_templates(mut vm, first.next_index, 128)!
			assert last.done && last.prepared == 1 && last.unsupported == 0
			assert vm.global_object().get(mut vm, PropertyName.from_str('effects'))!.as_double() == 0
			vm.flush_native_code_cache()!
		} else {
			assert module_record.module_executable?.instructions.cap == 0
			if reuse_native_template_receipts && use_native_batch_receipts() {
				before := vm.native_code_cache_stats()
				prepared := module_record.prepare_native_function_templates(mut vm, 0, 128)!
				assert prepared.done && prepared.prepared == 2 && prepared.queued == 0
				assert prepared.reused_batch_receipts == 2
				after := vm.native_code_cache_stats()
				assert after.cache_hits == before.cache_hits && after.cache_misses == before.cache_misses
				assert vm.global_object().get(mut vm, PropertyName.from_str('effects'))!.as_i32() == 0
			}
			factory := module_record.export_value(mut vm, utf16_string('factory'))!
			nested := call(mut vm, factory, js_undefined(), [])!
			assert call(mut vm, nested, js_undefined(), [])!.as_double() == 42
			assert vm.global_object().get(mut vm, PropertyName.from_str('effects'))!.as_double() == 1
			stats := vm.flush_native_code_cache()!
			assert stats.cache_hits >= 3 && stats.cache_misses == 0 && stats.compiler_invocations == 0 && stats.last_error == ''
		}
		assert module_record.module_executable?.instructions.cap == 0
		vm.close_native_code()!
	}
}

fn test_template_batch_receipts_queue_a_missing_library_and_reuse_an_intact_one() {
	if !use_native_batch_receipts() { return }
	directory := os.join_path(os.temp_dir(), 'vox-module-template-partial-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	source := 'export function first(){return 20} export function second(n){return n*11}'
	mut seed := VM.create()
	create_simple_execution_context(mut seed)
	seed.enable_native_code_cache(directory, '/usr/bin/clang')!
	mut original := SourceTextModule.parse(source, seed.realm(), 'partial.mjs', unsafe { nil })!
	original.link(mut seed)!
	baseline := seed.flush_native_code_cache()!.compiled_executables
	tier := seed.native_tier or { panic('missing seed cache') }
	cache := tier.persistent or { panic('missing seed cache') }
	assert original.prepare_native_function_templates(mut seed, 0, 1)!.queued == 1
	intact_key := cache.pending.keys()[0]
	assert seed.flush_native_code_cache()!.compiled_executables == baseline + 1
	assert original.prepare_native_function_templates(mut seed, 1, 1)!.queued == 1
	missing_key := cache.pending.keys()[0]
	assert seed.flush_native_code_cache()!.compiled_executables == baseline + 2
	assert cache.entries[missing_key].library != cache.entries[intact_key].library
	missing_library := os.join_path(cache.directory, cache.entries[missing_key].library)
	seed.close_native_code()!
	os.rm(missing_library)!

	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_native_code_cache(directory, '/usr/bin/clang')!
	defer { vm.close_native_code() or {} }
	mut record := SourceTextModule.parse(source, vm.realm(), 'partial.mjs', unsafe { nil })!
	record.link(mut vm)!
	result := record.prepare_native_function_templates(mut vm, 0, 2)!
	assert result.done && result.prepared == 2 && result.unsupported == 0
	expected_queued := if reuse_native_template_receipts { 1 } else { 2 }
	assert result.queued == expected_queued
	assert result.reused_batch_receipts == 2 - expected_queued
	assert result.reused_loaded_batch_receipts == 0
	if reuse_native_template_receipts {
		revisit_tier := vm.native_tier or { panic('missing revisit cache') }
		mut revisit_cache := revisit_tier.persistent or { panic('missing revisit disk cache') }
		intact := revisit_cache.batch_receipt(intact_key) or { panic('missing intact receipt') }
		assert intact.library in revisit_cache.libraries
		libraries_before := revisit_cache.libraries.len
		entries_before := revisit_cache.entries.len
		mut validation := NativeTemplatePreparation{}
		assert !validation.validate_template_receipt(NativeCacheRecord{
			...intact
			library_sha256: '0'.repeat(64)
		}, mut revisit_cache)
		assert !validation.validate_template_receipt(NativeCacheRecord{
			...intact
			symbol: 1000000
		}, mut revisit_cache)
		assert validation.validate_template_receipt(intact, mut revisit_cache)
		assert validation.reused_loaded_batch_receipts == if validate_loaded_native_template_receipts { 1 } else { 0 }
		assert revisit_cache.libraries.len == libraries_before
		assert revisit_cache.entries.len == entries_before
	}
	assert vm.flush_native_code_cache()!.compiled_executables == u64(expected_queued)
	assert record.evaluate(mut vm)!.promise.state == .fulfilled
	first := record.export_value(mut vm, utf16_string('first'))!
	second := record.export_value(mut vm, utf16_string('second'))!
	vm.diagnose_native_code(true)!
	assert call(mut vm, first, js_undefined(), [])!.as_i32() == 20
	assert call(mut vm, second, js_undefined(), [Value.from_i32(2)])!.as_i32() == 22
	assert vm.diagnose_native_code(false)!.entries == 2
}

fn test_generated_module_templates_keep_live_closure_arguments_and_metadata() {
	directory := os.join_path(os.temp_dir(), 'vox-generated-templates-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	for visit in 0 .. 2 {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.enable_native_code_cache_with_options(directory, if visit == 0 {
			'/usr/bin/clang'
		} else {
			'/usr/bin/false'
		}, NativeCodeCacheOptions{generated_code_identity: true})!
		mut module_record := SourceTextModule.parse('export function factory(x){return (y=x)=>x+y}',
			vm.realm(), 'generated-templates.mjs', unsafe { nil })!
		module_record.link(mut vm)!
		assert module_record.evaluate(mut vm)!.promise.state == .fulfilled
		if visit == 0 {
			batch := module_record.prepare_native_function_templates(mut vm, 0, 8)!
			assert batch.done && batch.prepared == 2 && batch.unsupported == 0
		} else {
			vm.diagnose_native_code(true)!
			factory := module_record.export_value(mut vm, utf16_string('factory'))!
			closure := call(mut vm, factory, js_undefined(), [Value.from_i32(21)])!
			assert closure.as_object().get(mut vm, function_length_key)!.as_double() == 0
			assert call(mut vm, closure, js_undefined(), [])!.as_double() == 42
			assert call(mut vm, closure, js_undefined(), [Value.from_i32(0)])!.as_double() == 21
			activity := vm.diagnose_native_code(false)!
			assert activity.entries >= 3
		}
		stats := vm.flush_native_code_cache()!
		if visit == 1 { assert stats.cache_misses == 0 && stats.compiler_invocations == 0 }
		vm.close_native_code()!
	}
}

fn test_native_template_revisit_prepares_sources_that_missed() {
	directory := os.join_path(os.temp_dir(), 'vox-native-template-revisit-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	source := 'export const base = 40; export function answer() { return base + 2; }'
	mut seed := VM.create()
	create_simple_execution_context(mut seed)
	seed.enable_native_code_cache(directory, '/usr/bin/clang')!
	mut cached := SourceTextModule.parse(source, seed.realm(), 'cached.mjs', unsafe { nil })!
	cached.link(mut seed)!
	assert cached.evaluate(mut seed)!.promise.state == .fulfilled
	assert seed.flush_native_code_cache()!.compiled_executables > 0
	seed.close_native_code()!

	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_native_code_cache_with_options(directory, '/usr/bin/false',
		NativeCodeCacheOptions{defer_keys_for_new_cache: true})!
	defer { vm.close_native_code() or {} }
	mut covered := SourceTextModule.parse(source, vm.realm(), 'cached.mjs', unsafe { nil })!
	vm.register_native_module_template_source(covered)
	covered.link(mut vm)!
	assert covered.evaluate(mut vm)!.promise.state == .fulfilled
	assert vm.native_code_cache_stats().cache_hits > 0
	assert vm.ready_native_module_template_sources(1) == 0

	// The module host can share syntax across distinct URLs with identical bytes.
	mut different := &SourceTextModule{
		module_realm: vm.realm()
		module_filename: 'new.mjs'
		parsed: covered.parsed
	}
	different.link(mut vm)!
	assert different.evaluate(mut vm)!.promise.state == .fulfilled
	assert vm.native_code_cache_stats().cache_misses > 0
	vm.register_native_module_template_source(different)
	scoped := scope_revisit_native_templates
	assert vm.ready_native_module_template_sources(2) == (if scoped { 1 } else { 2 })
	assert vm.native_module_template_is_ready(different)
	assert vm.native_module_template_is_ready(covered) == !scoped
	prepared := different.prepare_native_function_templates(mut vm, 0, 128)!
	assert prepared.done && prepared.prepared == 1
	vm.finish_native_module_template_source(different)
	assert vm.ready_native_module_template_sources(1) == (if scoped { 0 } else { 1 })

	// A later call into the remaining module can wake its deferred templates.
	answer := covered.export_value(mut vm, utf16_string('answer'))!
	assert call(mut vm, answer, js_undefined(), [])!.as_i32() == 42
	assert vm.native_module_template_is_ready(covered)
	assert vm.ready_native_module_template_sources(1) == 1
	covered.prepare_native_function_templates(mut vm, 0, 128)!
	vm.finish_native_module_template_source(covered)
	assert vm.ready_native_module_template_sources(0) == 0
}
