// SPDX-License-Identifier: BSD-2-Clause
module browserjs

import libjs
import os

const prepare_native_classic_templates = os.getenv('VOX_LIBJS_NATIVE_CLASSIC_TEMPLATES') != '0'

@[heap]
struct NativeScriptPreparationJob {
	record &libjs.Script
mut:
	index int
}

pub struct NativeScriptPreparationAudit {
pub mut:
	completed_scripts     int
	pending_scripts       int
	prepared_functions    int
	queued_functions      int
	unsupported_functions int
	diagnostics           []string
}

fn (mut runtime Runtime) queue_native_script_templates(record &libjs.Script) {
	if !prepare_native_classic_templates || !runtime.libjs_native_cache_enabled_
		|| runtime.libjs_native_cache_failed_ || !runtime.agent_vm.can_prepare_native_script_templates(record) {
		return
	}
	// The same parsed text can run under distinct source URLs. Keep the
	// source rooted for as long as its address is part of the identity.
	key := '${u64(voidptr(record.parsed))}:${record.filename}'
	if key in runtime.libjs_native_script_seen_ { return }
	runtime.libjs_native_script_seen_[key] = record.parsed
	runtime.libjs_native_script_jobs_ << &NativeScriptPreparationJob{record: record}
	runtime.agent_vm.reserve_native_template_bytecode(record.parsed)
}

fn (mut runtime Runtime) prepare_native_script_templates_batch() {
	mut job := runtime.libjs_native_script_jobs_[0]
	mut record := unsafe { &libjs.Script(job.record) }
	result := record.prepare_native_function_templates(mut runtime.agent_vm, job.index, 128) or {
		if runtime.libjs_native_script_audit_.diagnostics.len < 16 {
			runtime.libjs_native_script_audit_.diagnostics << '${record.filename}: ${err.msg()}'
		}
		runtime.libjs_native_script_audit_.unsupported_functions++
		runtime.finish_native_script_templates(record)
		return
	}
	job.index = result.next_index
	runtime.libjs_native_script_audit_.prepared_functions += result.prepared
	runtime.libjs_native_script_audit_.queued_functions += result.queued
	runtime.libjs_native_script_audit_.unsupported_functions += result.unsupported
	for message in result.diagnostics {
		if runtime.libjs_native_script_audit_.diagnostics.len >= 16 { break }
		runtime.libjs_native_script_audit_.diagnostics << message
	}
	if result.done { runtime.finish_native_script_templates(record) }
}

fn (mut runtime Runtime) finish_native_script_templates(record &libjs.Script) {
	runtime.libjs_native_script_jobs_.delete(0)
	runtime.libjs_native_script_audit_.completed_scripts++
	runtime.agent_vm.finish_native_template_bytecode(record.parsed)
}
