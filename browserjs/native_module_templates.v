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
	yielded_to_executed_keys int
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
	runtime.agent_vm.register_native_module_template_source(module_record)
	if runtime.scripting_settings_ != none {
		runtime.agent_vm.reserve_native_template_bytecode(module_record.parsed)
	}
	runtime.libjs_native_template_audit_.requested_modules++
}

fn (runtime &Runtime) has_pending_native_module_templates() bool {
	return runtime.pending_native_module_template_count() > 0
}

fn (runtime &Runtime) pending_native_module_template_count() int {
	return runtime.agent_vm.ready_native_module_template_sources(runtime.libjs_native_template_jobs_.len)
}

// Spend the remaining grace period on larger sources with retained syntax.
// Keep serving the queue head between bursts even when new modules keep arriving.
fn (mut runtime Runtime) next_native_module_template_job(now_ns i64, prefer_held bool) ?int {
	mut first := -1
	mut selected := -1
	mut largest := 0
	for index, mut job in runtime.libjs_native_template_jobs_ {
		parsed := job.module_record.parsed
		if !runtime.agent_vm.native_module_template_is_ready(job.module_record) { continue }
		if first < 0 {
			if !prefer_held || job.priority_batches_passed == native_template_priority_burst {
				job.priority_batches_passed = 0
				return index
			}
			first = index
			selected = index
		}
		if parsed.source_text.len > largest
			&& runtime.agent_vm.native_template_syntax_is_held(parsed, now_ns) {
			selected = index
			largest = parsed.source_text.len
		}
	}
	if first < 0 { return none }
	mut front := runtime.libjs_native_template_jobs_[first]
	if selected == first {
		front.priority_batches_passed = 0
	} else {
		front.priority_batches_passed++
	}
	return selected
}

fn (mut runtime Runtime) prepare_native_module_templates_batch() {
	if !runtime.has_pending_native_module_templates() { return }
	prefer_held := prioritize_held_native_templates && runtime.scripting_settings_ != none
		&& runtime.libjs_native_template_jobs_.len > 1
	now := if prefer_held { time.sys_mono_now() } else { u64(0) }
	selected := runtime.next_native_module_template_job(i64(now), prefer_held) or { return }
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
		runtime.agent_vm.finish_native_module_template_source(module_record)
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
		runtime.agent_vm.finish_native_module_template_source(module_record)
	}
}
