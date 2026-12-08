// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import platform
import processmetrics

const reuse_module_graph_requests = os.getenv('VOX_LIBJS_REUSE_MODULE_REQUEST_LIST') != '0'
const skip_loaded_module_graphs = os.getenv('VOX_LIBJS_SKIP_LOADED_MODULE_GRAPHS') != '0'

// CyclicModule.cpp::InnerModuleLoading / ContinueModuleLoading. The embedding
// loader owns I/O; completion may be immediate or arrive on its event loop.
pub fn (module_record &SourceTextModule) requested_module_requests() []ModuleRequest {
	return module_record.graph_module_requests().map(own_module_request(it))
}

fn collect_module_graph_requests(summary &ModuleSummary) []ModuleRequest {
	stage := processmetrics.begin_thread_instruction_substage('libjs_module_request_collection')
	defer { stage.finish() }
	mut requests := []ModuleRequest{}
	for statement in summary.statements {
		request := statement.module_request or { continue }
		if !requests.any(module_request_matches(it.module_specifier, it.attributes, request)) {
			requests << request
		}
	}
	return requests
}

// The summary owns the request data after syntax release. Internal graph
// traversals read this list, and the public API returns independent copies.
fn (module_record &SourceTextModule) graph_module_requests() []ModuleRequest {
	if requests := module_record.graph_requests_ { return requests }
	summary := module_record.module_summary() or { return [] }
	if !reuse_module_graph_requests { return collect_module_graph_requests(summary) }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	requests := collect_module_graph_requests(summary)
	mut owner := unsafe { &SourceTextModule(module_record) }
	owner.graph_requests_ = requests
	return requests
}

fn (module_record &SourceTextModule) imported_source_module(mut vm VM,request ModuleRequest) !&SourceTextModule {
	for loaded in module_record.loaded {
		if !module_requests_equal(loaded,request) { continue }
		if loaded.module_record is SourceTextModule { return loaded.module_record }
		return vm.throw_error(.internal_error,'Non-JavaScript imported modules are not translated yet')
	}
	return vm.throw_error(.internal_error,'LibJS module dependency is not loaded: ${request.module_specifier.str()}')
}

fn continue_source_module_loading(mut vm VM,state &GraphLoadingState,result ModuleLoadResult) {
	mut loading := unsafe { &GraphLoadingState(state) }
	if !loading.is_loading { return }
	mut capability := loading.promise_capability or { return }
	stage := processmetrics.begin_thread_instruction_substage('libjs_module_graph_loading')
	defer { stage.finish() }
	if reason := result.thrown {
		loading.is_loading=false
		capability.promise.reject(mut vm,reason)
		return
	}
	module_record := result.module_record or { return }
	already_loaded := if module_record is SourceTextModule {
		skip_loaded_module_graphs && module_record.graph_load_complete
	} else {
		false
	}
	if !already_loaded && !loading.visited.any(same_module(it,module_record)) {
		if loading.visited.len>=4096 || vm.stack_info_.size_free()<512*1024 {
			continue_source_module_loading(mut vm,state,ModuleLoadResult.from_error(vm.throw_error(.internal_error,'LibJS module graph loading budget exceeded')))
			return
		}
		loading.visited << module_record
		if module_record is SourceTextModule {
			referrer := ImportedModuleReferrer.from_module(module_record)
			for request in module_record.graph_module_requests() {
				if !loading.is_loading { return }
				loading.requested_module_count++
				if loading.requested_module_count>16384 {
					continue_source_module_loading(mut vm,state,ModuleLoadResult.from_error(vm.throw_error(.internal_error,'LibJS module graph request budget exceeded')))
					return
				}
				loading.pending_module_count++
				mut cached := ?Module(none)
				for entry in module_record.loaded { if module_requests_equal(entry,request) { cached=entry.module_record;break } }
				if loaded := cached {
					continue_source_module_loading(mut vm,state,ModuleLoadResult.from_module(loaded))
				} else {
					owner := &vm
					payload := ImportedModulePayload.for_graph_loading_state(state,fn [owner,state] (loaded ModuleLoadResult) {
						mut agent := unsafe { &VM(owner) }
						continue_source_module_loading(mut agent,state,loaded)
					})
					// The host can retain or edit the request and its attributes.
					vm.host_load_imported_module(referrer,own_module_request(request),loading.host_defined,payload)
				}
			}
		}
	}
	if !loading.is_loading { return }
	loading.pending_module_count--
	if loading.pending_module_count==0 {
		loading.is_loading=false
		if skip_loaded_module_graphs {
			// Only a successful graph load can make the visited dependency
			// lists complete. Deferred requests can still fail until then.
			for visited in loading.visited {
				if visited is SourceTextModule {
					mut loaded := unsafe { &SourceTextModule(visited) }
					loaded.graph_load_complete = true
				}
			}
		}
		capability.promise.fulfill(js_undefined())
	}
}
