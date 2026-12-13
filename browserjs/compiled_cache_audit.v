// SPDX-License-Identifier: BSD-2-Clause
module browserjs

import libjs

pub struct CompiledJavaScriptCacheAudit {
pub:
	engine                     string
	native_context_initialized bool
	libjs_execution_generation u32
	max_instructions_per_entry u64
	native                     libjs.NativeCacheStats
	native_lookup              libjs.NativeLookupStats
	frontend                   LibJSFrontendCacheStats
	function_bytecode          libjs.FunctionCompilationActivity
	pending_native             []libjs.NativePendingExecutableDiagnostic
	missed_native              []libjs.NativeCacheMissDiagnostic
	module_preparation         NativeModulePreparationAudit
	script_preparation         NativeScriptPreparationAudit
	native_execution           ?libjs.NativeCodeActivity
	frame_value_pool           ?libjs.FrameValuePoolActivity
	shape_append_hits          u64
	shape_previous_append_hits u64
	shape_filtered_string_lookups u64
	shape_indexed_string_lookups u64
	href_resolution_cache_hits u64
	date_clock_epoch_ms        ?f64
}

// Read counters without creating a context, running JavaScript or flushing
// pending compilation. This snapshot can accompany a document capture.
pub fn (runtime &Runtime) compiled_code_cache_audit() CompiledJavaScriptCacheAudit {
	return CompiledJavaScriptCacheAudit{
		engine:                     runtime.engine.str()
		native_context_initialized: runtime.native_context_initialized()
		libjs_execution_generation: runtime.agent_vm.execution_generation()
		max_instructions_per_entry: runtime.libjs_execution_limits().max_instructions
		native:                     runtime.native_code_cache_stats()
		native_lookup:              runtime.agent_vm.native_lookup_stats()
		frontend:                   runtime.frontend_code_cache_stats()
		function_bytecode:          runtime.realm.function_compilation_stats()
		pending_native:             runtime.agent_vm.pending_native_code_cache_diagnostics(16)
		missed_native:              runtime.agent_vm.native_code_cache_miss_diagnostics()
		native_execution:           runtime.agent_vm.native_code_activity()
		frame_value_pool:           runtime.agent_vm.frame_value_pool_activity()
		shape_append_hits:          runtime.realm.shape_append_hits()
		shape_previous_append_hits: runtime.realm.shape_previous_append_hits()
		shape_filtered_string_lookups: runtime.realm.shape_filtered_string_lookups()
		shape_indexed_string_lookups: runtime.realm.shape_indexed_string_lookups()
		href_resolution_cache_hits: if host := runtime.libjs_document_host_ { host.href_resolution_cache_hits() } else { u64(0) }
		date_clock_epoch_ms:        runtime.agent_vm.date_clock_epoch_milliseconds()
		module_preparation:         NativeModulePreparationAudit{
			...runtime.libjs_native_template_audit_
			pending_modules: runtime.pending_native_module_template_count()
		}
		script_preparation:         NativeScriptPreparationAudit{
			...runtime.libjs_native_script_audit_
			pending_scripts: runtime.libjs_native_script_jobs_.len
		}
	}
}
