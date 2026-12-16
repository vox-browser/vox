// SPDX-License-Identifier: BSD-2-Clause
module browserjs

import dom
import fetch
import html
import libjs
import os
import platform
import processmetrics

struct LibJSModuleImport {
	referrer libjs.ImportedModuleReferrer
	request libjs.ModuleRequest
	payload libjs.ImportedModulePayload
}

fn (mut host ModuleHost) install_libjs(mut runtime Runtime) ! {
	if runtime.module_host_ != none { return error('A module loader is already installed') }
	host.runtime=&runtime
	if mut document_host := runtime.libjs_document_host_ {
		document_host.install_fetch(fetch.RequestClient(host.settings), host.transport)!
	}
	owner := &host
	mut vm := runtime.agent_vm
	vm.host_load_imported_module=fn [owner] (referrer libjs.ImportedModuleReferrer,request libjs.ModuleRequest,_ voidptr,payload libjs.ImportedModulePayload) {
		mut host := unsafe { &ModuleHost(owner) }
		if host.closed { return }
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		operation := LibJSModuleImport{referrer,request,payload}
		host.load_libjs_import(operation) or {
			mut vm := unsafe { &libjs.VM(host.runtime.agent_vm) }
			libjs.finish_loading_imported_module(referrer,request,payload,
				libjs.ModuleLoadResult.from_error(vm.throw_error(.type_error,err.msg())))
			host.drain_libjs_modules()
		}
	}
	vm.host_get_import_meta_properties=fn [owner] (module_record libjs.Module) []libjs.ImportMetaProperty {
		mut host := unsafe { &ModuleHost(owner) }
		mut vm := unsafe { &libjs.VM(host.runtime.agent_vm) }
		key := module_record.filename()
		base := if source := host.sources[key] { source.base } else { key }
		resolve := libjs.NativeFunction.create(mut vm,module_record.realm(),module_record.realm().function_prototype,
			fn [owner,key,base] (mut vm libjs.VM) !libjs.Value {
				mut host := unsafe { &ModuleHost(owner) }
				if host.closed { return vm.throw_error(.type_error,'Module loader is closed') }
				specifier := vm.argument(0).to_primitive_string(mut vm)!.str()
				resolved := host.resolve(specifier,base,key) or { return vm.throw_error(.type_error,err.msg()) }
				return libjs.Value.from_string(vm.create_string_from_str(resolved))
			},1,libjs.PropertyName.from_str('resolve'),none)
		return [
			libjs.ImportMetaProperty{libjs.PropertyName.from_str('url'),libjs.Value.from_string(vm.create_string_from_str(base))},
			libjs.ImportMetaProperty{libjs.PropertyName.from_str('resolve'),libjs.Value.from_object(resolve.object)},
		]
	}
	runtime.module_host_=host
	runtime.add_close_handler(fn [owner] () {
		mut host := unsafe { &ModuleHost(owner) }
		host.close()
	})
}

fn (mut host ModuleHost) load_libjs_import(imported LibJSModuleImport) ! {
	// This runtime executes JavaScript modules. Other module types must fail
	// before fetching rather than treating their response body as JavaScript.
	if imported.request.attributes.len>0 { return error('LibJS import attributes are not supported by the JavaScript module host') }
	parent := if imported.referrer.kind == .realm { host.settings.api_base_url().serialize() } else { imported.referrer.filename() }
	base := if source := host.sources[parent] { source.base } else {
		if parent == '' || parent == '<script>' { host.settings.api_base_url().serialize() } else { parent }
	}
	// https://html.spec.whatwg.org/multipage/webappapis.html#hostloadimportedmodule
	// A classic referencing script supplies its own fetch options; a module
	// referrer's options are found by its key.
	mut referrer_options := ?html.ScriptFetchOptions(none)
	if imported.referrer.kind == .script {
		if script := imported.referrer.script {
			if options := host.classic_script_options[voidptr(script)] { referrer_options = options }
			module_host_trace('classic-referrer', ptr_str(voidptr(script)), 'options=${referrer_options != none}')
		}
	}
	key := host.resolve_for_referrer(imported.request.module_specifier.str(),base,parent,referrer_options) or {
		module_host_trace('resolve-failed', imported.request.module_specifier.str(), '${parent}: ${err.msg()}')
		return err
	}
	mut runtime := unsafe { &Runtime(host.runtime) }
	if module_host_trace_path != '' {
		module_host_trace('import', key, '${imported.request.module_specifier.str()} from ${parent} cached=${key in runtime.libjs_modules_} in_flight=${key in host.in_flight}')
	}
	if cached := runtime.libjs_modules_[key] {
		if imported.payload.kind==.promise_capability { runtime.queue_native_module_templates(cached) }
		libjs.finish_loading_imported_module(imported.referrer,imported.request,imported.payload,
			libjs.ModuleLoadResult.from_module(libjs.Module(cached)))
		return
	}
	mut operation := &BrowserModuleOperation{key:key,source:host.sources[key]!,libjs_import:imported}
	host.operations << operation
	if pending := host.in_flight[key] {
		mut waiters := pending.clone();waiters << operation;host.in_flight[key]=waiters
		return
	}
	host.in_flight[key]=[operation]
	host.fetch_module(mut operation)
}

fn (mut host ModuleHost) reject_libjs_import(operation &BrowserModuleOperation,message string) {
	host.runtime.prepare_html_script()
	defer { host.runtime.clean_up_html_script() }
	if imported := operation.libjs_import {
		mut vm := unsafe { &libjs.VM(host.runtime.agent_vm) }
		libjs.finish_loading_imported_module(imported.referrer,imported.request,imported.payload,
			libjs.ModuleLoadResult.from_error(vm.throw_error(.type_error,message)))
	}
	host.drain_libjs_modules()
}

fn (mut host ModuleHost) consume_libjs_script(operation &BrowserModuleOperation,script ?&html.Script) {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	host.runtime.prepare_html_script()
	defer { host.runtime.clean_up_html_script() }
	mut waiters := host.in_flight[operation.key] or { []&BrowserModuleOperation{} }
	host.in_flight.delete(operation.key)
	if module_host_trace_path != '' {
		module_host_trace('fetched', operation.key, 'script=${script != none} waiters=${waiters.len} preload=${operation.preload}')
	}
	// A preload only populates HTML's module map. It need not retain an AST
	// until an import actually requests the module.
	if waiters.len==0 { return }
	mut runtime := unsafe { &Runtime(host.runtime) }
	mut vm := runtime.agent_vm
	mut result := libjs.ModuleLoadResult{}
	if source := script {
		mut module_script := unsafe { &html.JavaScriptModuleScript(source) }
		if module_script.kind==.javascript {
			base := (module_script.base_url or { dom.URL{value:operation.key} }).serialize()
			host.sources[operation.key]=BrowserModuleSource{...operation.source,base:base}
			module_record := host.parse_libjs_module(operation.key,module_script.source,1) or {
				module_host_trace('parse-failed', operation.key, err.msg())
				for mut waiter in waiters { host.reject(mut waiter,'${operation.key}: ${err.msg()}') }
				return
			}
			module_script.share_source(module_record.parsed.source_text)
			result=libjs.ModuleLoadResult.from_module(libjs.Module(module_record))
		}
	}
	if result.module_record == none {
		result = libjs.ModuleLoadResult.from_error(vm.throw_error(.type_error,
			'Failed to fetch JavaScript module ${operation.key}'))
	}
	for mut waiter in waiters {
		if waiter.finished { continue }
		waiter.finished=true
		if imported := waiter.libjs_import {
			if imported.payload.kind==.promise_capability {
				if loaded := result.module_record {
					if loaded is libjs.SourceTextModule { runtime.queue_native_module_templates(loaded) }
				}
			}
			libjs.finish_loading_imported_module(imported.referrer,imported.request,imported.payload,result)
		}
	}
	host.drain_libjs_modules()
}

fn (mut host ModuleHost) parse_libjs_module(key string,code string,starting_line int) !&libjs.SourceTextModule {
	mut runtime := unsafe { &Runtime(host.runtime) }
	if cached := runtime.libjs_modules_[key] { return cached }
	frontend_stage := processmetrics.begin_thread_instruction_substage('libjs_module_frontend')
	defer { frontend_stage.finish() }
	preparsed := host.libjs_preparsed[key] or { unsafe { &libjs.ParsedSource(nil) } }
	if preparsed != unsafe { nil } { host.libjs_preparsed.delete(key) }
	parsed := runtime.prepare_libjs_frontend_with(code, .module, libjs_module_parse_options, preparsed)
	if parsed.has_errors() { return libjs.ModuleParseError{diagnostics: parsed.diagnostics} }
	mut created := &libjs.SourceTextModule{module_realm:runtime.realm, module_filename:key,
		host_defined:voidptr(runtime), parsed:parsed}
	created.module_starting_line=u32(starting_line)
	runtime.libjs_modules_[key.clone()]=created
	// Initial and statically imported modules also contain uncalled event
	// handlers needed on later visits. Queue their syntax without running it.
	runtime.queue_native_module_templates(created)
	return created
}

const sync_map_parse = os.getenv('VOX_LIBJS_SYNC_MAP_PARSE') == '1'
const trace_map_parse = os.getenv('VOX_LIBJS_TRACE_MAP_PARSE') == '1'

// A completed modulepreload already owns its decoded source. Only schedule
// syntax when an import arrives, keeping its waiters together until delivery.
// Small sources stay synchronous to avoid a run-loop round trip.
fn (mut host ModuleHost) parse_mapped_libjs_module(operation &BrowserModuleOperation, script &html.Script) bool {
	if sync_map_parse || operation.preload || !libjs_background_parse_available() { return false }
	module_script := unsafe { &html.JavaScriptModuleScript(script) }
	if module_script.kind != .javascript || module_script.source.len < 4096 { return false }
	if operation.key in host.runtime.libjs_modules_ || operation.key in host.libjs_preparsing { return false }
	if !host.needs_libjs_module_parse(operation.key, module_script.source) { return false }
	if !host.queue_libjs_import_parse(operation, module_script.source, LibJSParseDelivery{mapped: script}) {
		return false
	}
	if trace_map_parse { eprintln('VOX_MAP_PARSE bytes=${module_script.source.len}') }
	return true
}

struct LibJSParseDelivery {
	mapped ?&html.Script
	response ?&fetch.Response
	callback html.OnFetchScriptComplete = unsafe { nil }
}

fn (host &ModuleHost) needs_libjs_module_parse(key string, source string) bool {
	if parsed := host.libjs_preparsed[key] {
		if libjs_preparsed_matches(parsed, source) { return false }
	}
	return !host.runtime.has_cached_libjs_frontend(source, .module, libjs_module_parse_options)
		&& !host.runtime.agent_vm.has_code_cache(source, .module, libjs_module_parse_options)
}

// Parse a fetched JavaScript module on a worker, then resume its fetch from an
// ordinary networking task on this thread. Returns false when the module is
// handled synchronously by the regular fetch completion.
fn (mut host ModuleHost) parse_libjs_module_in_background(mut operation BrowserModuleOperation, fetched html.FetchedModuleResponse, callback html.OnFetchScriptComplete) bool {
	if host.runtime.engine != .libjs || host.closed || !libjs_background_parse_available() { return false }
	runtime := unsafe { &Runtime(host.runtime) }
	if _ := runtime.libjs_modules_[operation.key] { return false }
	// A preload fills HTML's module map. Parse when an import needs the bytes.
	waiters := host.in_flight[operation.key] or { return false }
	if waiters.len == 0 { return false }
	if !fetch.is_ok_status(fetched.response.status) { return false }
	mime := fetch.extract_mime_type(fetched.response.header_list) or { return false }
	if !mime.is_javascript() { return false }
	scratch := platform.begin_thread_scratch('LibJS module source lookup')
	defer { scratch.finish() }
	source := html.decode_module_script_source(fetched.body) or { return false }
	if !host.needs_libjs_module_parse(operation.key, source) { return false }
	scratch.leave()
	return host.queue_libjs_import_parse(operation, source, LibJSParseDelivery{
		response: fetched.response
		callback: callback
	})
}

fn (mut host ModuleHost) queue_libjs_import_parse(operation &BrowserModuleOperation, source string, delivery LibJSParseDelivery) bool {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	owner := voidptr(host)
	op := voidptr(operation)
	key := operation.key.clone()
	// Called once on this thread's run loop; it releases itself afterwards. The
	// runtime does not own it, because a worker may still hold it at close.
	done := fn [owner, op, key, delivery] (parsed &libjs.ParsedSource) {
		mut host := unsafe { &ModuleHost(owner) }
		if host.closed {
			parsed.release_syntax()
			return
		}
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		html.queue_a_task(.networking, host.settings.responsible_event_loop(), host.settings.responsible_document(), fn [owner, op, key, parsed, delivery] () {
			mut host := unsafe { &ModuleHost(owner) }
			if host.closed {
				parsed.release_syntax()
				return
			}
			persistent := platform.enter_persistent()
			defer { platform.leave_persistent(persistent) }
			mut operation := unsafe { &BrowserModuleOperation(op) }
			host.keep_libjs_preparsed(key, parsed)
			if mapped := delivery.mapped {
				host.consume_libjs_script(operation, mapped)
				return
			}
			// The worker keeps the original decoded text, even when its
			// syntax diagnostics require another parse on this thread.
			host.complete_module_fetch(operation, html.FetchedModuleResponse{
				response: delivery.response or { panic('Missing module response') }
				decoded_source: parsed.source_text
			}, delivery.callback)
		})
	}
	// The worker can outlive the temporary decoder and the fetch callback.
	worker_source := $if prealloc { source.clone() } $else { source }
	if !submit_libjs_module_parse(worker_source, libjs_module_parse_options, done) {
		platform.release_closure(voidptr(done))
		return false
	}
	host.libjs_background_parses++
	return true
}

// Record the fetch options of a classic script about to run, as HTML's script
// element preparation does for its script record. Every execution replaces or
// clears the entry, so a reused record address never inherits options.
pub fn (mut host ModuleHost) remember_classic_script(record &libjs.Script, element ?&dom.Element) {
	key := voidptr(record)
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	options := classic_script_fetch_options(element) or {
		host.classic_script_options.delete(key)
		return
	}
	module_host_trace('classic-script', ptr_str(key), 'nonce=${options.cryptographic_nonce != ''}')
	host.classic_script_options[key] = options
}

// The fetch options HTML gives a classic script element (nonce, credentials,
// referrer policy), or none when they equal the defaults.
fn classic_script_fetch_options(element ?&dom.Element) ?html.ScriptFetchOptions {
	el := element or { return none }
	nonce := el.cryptographic_nonce()
	referrer_policy := el.get_attribute_ns(none, 'referrerpolicy') or { '' }
	credentials := if (el.get_attribute_ns(none, 'crossorigin') or { '' }).to_lower() == 'use-credentials' {
		fetch.CredentialsMode.include
	} else {
		fetch.CredentialsMode.same_origin
	}
	if nonce == '' && referrer_policy == '' && credentials == .same_origin { return none }
	return html.ScriptFetchOptions{
		cryptographic_nonce: nonce.clone()
		referrer_policy:     referrer_policy.clone()
		credentials_mode:    credentials
	}
}

fn (mut host ModuleHost) execute_libjs(source ScriptSource,stringify_result bool) !string {
	if host.closed { return error('Module loader is closed') }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	host.runtime.prepare_html_script()
	defer { host.runtime.clean_up_html_script() }
	mut key := source.url
	mut base := if key=='' { host.settings.api_base_url().serialize() } else { key }
	mut options := html.default_script_fetch_options()
	mut inline := false
	if element := source.element {
		inline = !element.has_attribute_ns(none, 'src')
		if inline {
			base=element.document().base_url().serialize()
			key=base.all_before('#')+'#vox-libjs-inline-${element.as_node().unique_id()}'
		}
		options.cryptographic_nonce=element.cryptographic_nonce()
		options.integrity_metadata=(element.get_attribute_ns(none, 'integrity') or { '' })
		options.referrer_policy=(element.get_attribute_ns(none, 'referrerpolicy') or { '' })
		options.credentials_mode=if (element.get_attribute_ns(none, 'crossorigin') or { '' }).to_lower()=='use-credentials' { .include } else { .same_origin }
	}
	if key=='' { host.next_inline++;key=base.all_before('#')+'#vox-libjs-inline-${host.next_inline}';inline=true }
	host.sources[key]=BrowserModuleSource{base:base,options:options,top_level:.yes,code:if inline { source.code } else { none }}
	mut module_record := host.parse_libjs_module(key,source.code,source.starting_line)!
	mut execution := &BrowserModuleExecution{
		key:key
		element:source.external_element
		libjs_module:module_record
		blocks_readiness:if element := source.element {
			if element.is_html_element() && element.local_name()=='script' && !element.has_attribute('async') {
				html.html_script_element_model_for_dom_element(unsafe { &dom.HTMLScriptElement(element) }).is_parser_inserted()
			} else { false }
		} else { false }
	}
	if mut document := host.settings.responsible_document() {
		execution.delayer=dom.DocumentLoadEventDelayer.new(mut document)
		if execution.blocks_readiness { document.begin_module_readiness_delay() }
	}
	host.executions << execution;host.pending_scripts++
	mut vm := unsafe { &libjs.VM(host.runtime.agent_vm) }
	execution.libjs_loading=module_record.load_requested_modules(mut vm,voidptr(host))
	host.drain_libjs_modules()
	return if stringify_result { 'undefined' } else { '' }
}

fn (mut host ModuleHost) drain_libjs_modules() {
	if host.closed || host.libjs_draining { return }
	host.libjs_draining=true
	defer { host.libjs_draining=false }
	for mut execution in host.executions {
		if execution.finished || execution.evaluated { continue }
		loading := execution.libjs_loading or { continue }
		if loading.promise.state==.pending { continue }
		if loading.promise.state==.rejected {
			host.finish_script(mut execution,libjs_exception_message(libjs.throw_completion(loading.promise.result)))
			continue
		}
		if html.can_run_script_for_settings(host.settings)!=.run {
			host.finish_script(mut execution,'Module execution is disabled for its document');continue
		}
		host.evaluate_libjs_execution(mut execution)
	}
}

fn (mut host ModuleHost) evaluate_libjs_execution(mut execution BrowserModuleExecution) {
	mut module_record := execution.libjs_module or { return }
	// Linking compiles module bodies, like the JavaScript that evaluation
	// runs, in the collected heap: the UTF-16 copies that ASCII sources drop
	// after compilation (SourceCode.release_ascii_units()) are then freed.
	js_heap := platform.js_heap_enter()
	defer { platform.js_heap_leave(js_heap) }
	javascript_stage := processmetrics.begin_javascript_instruction_stage()
	defer { javascript_stage.finish() }
	mut vm := unsafe { &libjs.VM(host.runtime.agent_vm) }
	host.runtime.prepare_html_script()
	previous := if document := host.settings.responsible_document() { document.current_script() } else { none }
	if mut document := host.settings.responsible_document() { document.set_current_script(none) }
	defer {
		if mut document := host.settings.responsible_document() { document.set_current_script(previous) }
		host.runtime.clean_up_html_script()
	}
	link_stage := processmetrics.begin_thread_instruction_substage('libjs_module_link')
	module_record.link(mut vm) or {
		link_stage.finish()
		host.finish_script(mut execution,libjs_exception_message(err))
		return
	}
	link_stage.finish()
	execution.evaluated=true
	result := module_record.evaluate_with_limits(mut vm, host.runtime.libjs_execution_limits()) or { host.finish_script(mut execution,libjs_exception_message(err));return }
	if result.promise.state == .pending {
		owner := &host
		entry := &execution
		realm := host.runtime.realm
		rejected := libjs.NativeFunction.create(mut vm, realm, realm.function_prototype, fn [owner, entry] (mut vm libjs.VM) !libjs.Value {
			mut host := unsafe { &ModuleHost(owner) }
			mut execution := unsafe { &BrowserModuleExecution(entry) }
			host.finish_script(mut execution, libjs_exception_message(libjs.throw_completion(vm.argument(0))))
			return libjs.js_undefined()
		}, 1, libjs.PropertyName.from_str(''), none).object
		libjs.observe_module_promise(mut vm, result.promise, libjs.js_undefined(), libjs.Value.from_object(rejected))
		// HTML readiness waits for module evaluation to start. A suspended
		// body can depend on a later document event to finish.
	}
	message := if result.promise.state==.rejected { libjs_exception_message(libjs.throw_completion(result.promise.result)) } else { '' }
	host.finish_script(mut execution,message)
}

// A replaced or never-consumed background parse is registered with no VM, so
// idle cleanup cannot release its syntax; release it when it is dropped.
fn (mut host ModuleHost) keep_libjs_preparsed(key string, parsed &libjs.ParsedSource) {
	if previous := host.libjs_preparsed[key] {
		if voidptr(previous) != voidptr(parsed) { previous.release_syntax() }
	}
	host.libjs_preparsed[key] = parsed
}
