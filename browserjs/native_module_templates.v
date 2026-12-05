// SPDX-License-Identifier: BSD-2-Clause
module browserjs

import libjs
import os
import time

const prioritize_held_native_templates = os.getenv('VOX_LIBJS_NATIVE_PRIORITIZE_HELD_TEMPLATES') == '1'
const report_native_template_order = os.getenv('VOX_LIBJS_SYNTAX_DIAGNOSTICS') == '1'
const native_template_priority_burst = 4

@[heap]
struct NativeModulePreparationJob {
	module_record &libjs.SourceTextModule
mut:
	index int
	priority_batches_passed int
}

pub struct NativeModulePreparationAudit {
pub mut:
	requested_modules     int
	completed_modules     int
	pending_modules       int
	prepared_functions    int
	queued_functions      int
	reused_batch_receipts int
	unsupported_functions int
	diagnostics           []string
}

fn (mut runtime Runtime) queue_native_module_templates(module_record &libjs.SourceTextModule) {
	if !runtime.libjs_native_cache_enabled_ || runtime.libjs_native_cache_failed_ || runtime.closed {
		return
	}
	// Preparing templates compiles uncalled functions from syntax; a module
	// loaded from the compiled-code cache has none and would parse again.
	if module_record.parsed.is_from_code_cache() { return }
	key := voidptr(module_record)
	if runtime.libjs_native_template_seen_[key] { return }
	runtime.libjs_native_template_seen_[key] = true
	runtime.libjs_native_template_jobs_ << &NativeModulePreparationJob{ module_record: module_record }
	if runtime.scripting_settings_ != none {
		runtime.agent_vm.reserve_native_template_bytecode(module_record.parsed)
	}
	runtime.libjs_native_template_audit_.requested_modules++
}

fn (runtime &Runtime) has_pending_native_module_templates() bool {
	// Fully cached revisits need no speculative bytecode preparation. If a
	// real miss occurs, include the newly requested lazy modules in this visit.
	return runtime.native_code_cache_stats().cache_misses > 0 && runtime.libjs_native_template_jobs_.len > 0
}

// Spend the remaining grace period on larger sources with retained syntax.
// Keep serving the queue head between bursts even when new modules keep arriving.
fn (mut runtime Runtime) next_native_module_template_job(now_ns i64) int {
	mut front := runtime.libjs_native_template_jobs_[0]
	if front.priority_batches_passed == native_template_priority_burst {
		front.priority_batches_passed = 0
		return 0
	}
	mut selected := 0
	mut largest := 0
	for index, job in runtime.libjs_native_template_jobs_ {
		parsed := job.module_record.parsed
		if parsed.source_text.len > largest
			&& runtime.agent_vm.native_template_syntax_is_held(parsed, now_ns) {
			selected = index
			largest = parsed.source_text.len
		}
	}
	if selected == 0 {
		front.priority_batches_passed = 0
	} else {
		front.priority_batches_passed++
	}
	return selected
}

fn (mut runtime Runtime) prepare_native_module_templates_batch() {
	if !runtime.has_pending_native_module_templates() { return }
	selected := if prioritize_held_native_templates && runtime.scripting_settings_ != none
		&& runtime.libjs_native_template_jobs_.len > 1 {
		runtime.next_native_module_template_job(time.sys_mono_now())
	} else { 0 }
	mut job := runtime.libjs_native_template_jobs_[selected]
	mut module_record := unsafe { &libjs.SourceTextModule(job.module_record) }
	if report_native_template_order && selected != 0 {
		eprintln('LibJS template queue: prioritized ${module_record.parsed.source_text.len} source bytes at function ${job.index}')
	}
	result := module_record.prepare_native_function_templates(mut runtime.agent_vm, job.index, 128) or {
		if runtime.libjs_native_template_audit_.diagnostics.len < 16 {
			runtime.libjs_native_template_audit_.diagnostics << '${module_record.filename()}: ${err.msg()}'
		}
		runtime.libjs_native_template_audit_.unsupported_functions++
		runtime.libjs_native_template_jobs_.delete(selected)
		runtime.libjs_native_template_audit_.completed_modules++
		runtime.agent_vm.finish_native_template_bytecode(module_record.parsed)
		return
	}
	job.index = result.next_index
	runtime.libjs_native_template_audit_.prepared_functions += result.prepared
	runtime.libjs_native_template_audit_.queued_functions += result.queued
	runtime.libjs_native_template_audit_.reused_batch_receipts += result.reused_batch_receipts
	runtime.libjs_native_template_audit_.unsupported_functions += result.unsupported
	for message in result.diagnostics {
		if runtime.libjs_native_template_audit_.diagnostics.len < 16 {
			runtime.libjs_native_template_audit_.diagnostics << message
		}
	}
	if result.done {
		runtime.libjs_native_template_jobs_.delete(selected)
		runtime.libjs_native_template_audit_.completed_modules++
		runtime.agent_vm.finish_native_template_bytecode(module_record.parsed)
	}
}
