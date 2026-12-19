module main

import browserjs
import css
import dom
import html
import mimesniff
import os
import platform
import browsernet
import time

const max_browser_script_fetches = 8
const defer_script_responses_until_rendering = os.getenv('VOX_DEFER_SCRIPT_RESPONSES_UNTIL_RENDERING') == '1'
const keep_full_dom_script_discovery = os.getenv('VOX_KEEP_FULL_DOM_SCRIPT_DISCOVERY') == '1'
const script_discovery_diagnostics = os.getenv('VOX_SCRIPT_DISCOVERY_DIAGNOSTICS') == '1'

type BrowserScriptFetch = fn (string, string, chan PreloadedResource, &browsernet.RequestScope)

@[heap]
struct BrowserScriptRequest {
	element &dom.Element
	url     string
	ordered bool
	// A script-inserted module script. The module host links its imports and
	// dispatches the element's load/error event once evaluation settles.
	module bool
	// Parser-created elements keep scheduling, execution and events in HTML.
	parser_model ?&html.HTMLScriptElementModel
mut:
	ready     bool
	completed bool
	resource  PreloadedResource
	delayer   dom.DocumentLoadEventDelayer
	waits_for_preload bool
	// A fetch worker is parsing this classic script for the main thread
	// (browserjs/javascript_core_preparse.h). Hold it back, as if still
	// downloading, until the parse ends or the deadline passes.
	preparse          ?browserjs.JavaScriptCorePreparseKey
	preparse_deadline u64
}

// Same-binary control: evaluate such a script at once and wait inside the
// evaluation, as before.
const disable_script_preparse_hold = os.getenv('VOX_DISABLE_SCRIPT_PREPARSE_HOLD') != ''

// Longer than a worker needs for the largest scripts on a loaded host.
const script_preparse_hold_ns = u64(1000) * 1000 * 1000

fn (mut request BrowserScriptRequest) hold_for_worker_parse(code string) {
	if disable_script_preparse_hold { return }
	if model := request.parser_model {
		if model.script_type() == .module { return }
	}
	key := browserjs.javascript_core_preparse_key_for(code, request.url) or { return }
	if !key.parsing() { return }
	request.preparse = key
	request.preparse_deadline = time.sys_mono_now() + script_preparse_hold_ns
}

// Whether the request still waits for its worker parse.
fn (mut request BrowserScriptRequest) waits_for_worker_parse() bool {
	key := request.preparse or { return false }
	if key.parsing() && time.sys_mono_now() < request.preparse_deadline { return true }
	request.preparse = none
	return false
}

// Own requests by element, rather than by URL: two elements fetching the same
// bundle still execute it twice and receive separate native completion events.
@[heap]
struct BrowserScriptRequestLoader {
	document &dom.Document
	results  chan PreloadedResource = chan PreloadedResource{cap: max_browser_script_fetches}
	request_scope &browsernet.RequestScope = script_request_scope()
mut:
	requests       []&BrowserScriptRequest
	candidates     []&dom.Element
	queued         []string
	fetching       map[string]bool
	active_fetches int
	scan_version   u64
	scanned        bool
	cancelled      bool
	polling        bool
	fetch          BrowserScriptFetch = fetch_script_in_background
	resources      map[string]PreloadedResource
	parser_host    ?&BrowserParserScriptHost
	classic_script_preloads ?&NavigationClassicScriptPreloads
	classic_scripts_pending map[string]bool
	classic_scripts_received map[string]PreloadedResource
}

fn script_request_scope() &browsernet.RequestScope {
	if os.getenv('VOX_RETAIN_PER_SCRIPT_CONNECTIONS') == '1' {
		return browsernet.new_request_scope()
	}
	return browsernet.new_script_request_scope()
}

fn new_browser_script_request_loader(document &dom.Document,
	resources map[string]PreloadedResource) &BrowserScriptRequestLoader {
	// A navigation can begin inside the outgoing document's task or frame arena.
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	return &BrowserScriptRequestLoader{document: document, resources: resources.clone()}
}

fn (loader &BrowserScriptRequestLoader) parser_fetch_hook() html.ScriptElementAsyncFetchHook {
	return fn [loader] (model &html.HTMLScriptElementModel, address dom.URL,
		kind html.ScriptElementType) ! {
		mut owner := unsafe { &BrowserScriptRequestLoader(loader) }
		owner.request_parser_script(model, address, kind)!
	}
}

// The parser has prepared the element and registered its execution order before
// calling this hook. This adapter supplies bytes only; HTML owns parser pauses,
// deferred/async execution, load-event delays and each element's load/error event.
fn (mut loader BrowserScriptRequestLoader) request_parser_script(model &html.HTMLScriptElementModel,
	address dom.URL, kind html.ScriptElementType) ! {
	if loader.cancelled { return error('Script loader is closed') }
	scope := loader.request_scope
	scope.retain()
	defer { scope.release() }
	script := model.element() or { return error('Parser script has no DOM element') }
	element := unsafe { &dom.Element(script) }
	if voidptr(element.document()) != voidptr(loader.document) {
		return error('Parser script belongs to another document')
	}
	resource_url := address.serialize()
	preloaded := if resource := loader.resources[resource_url] {
		?PreloadedResource(resource)
	} else {
		loader.take_ready_classic_script_preload(resource_url, element, model)
	}
	if resource := preloaded {
		filtered := filter_preloaded_resource_with_scope(resource, loader.document.url.serialize(), 'script', scope)!
		if kind != .module && !disable_script_preparse_hold {
			if key := browserjs.javascript_core_preparse_key_for(filtered.body, resource_url) {
				if key.parsing() {
					persistent := platform.enter_persistent()
					defer { platform.leave_persistent(persistent) }
					loader.requests << &BrowserScriptRequest{
						element: element
						url: resource_url.clone()
						parser_model: model
						ready: true
						resource: resource
						preparse: key
						preparse_deadline: time.sys_mono_now() + script_preparse_hold_ns
					}
					return
				}
			}
		}
		if kind == .module {
			if host := loader.parser_host {
				host.runtime.preparse_libjs_document_module(resource_url, filtered.body)
			}
		}
		mut prepared := unsafe { &html.HTMLScriptElementModel(model) }
		complete_browser_parser_script(mut prepared, filtered)
		return
	}
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut request := &BrowserScriptRequest{
		element: element
		url: resource_url.clone()
		parser_model: model
	}
	loader.requests << request
	if !loader.use_classic_script_preload(mut request) {
		loader.enqueue_script_fetch(request.url)
	}
	loader.start_fetches()
}

fn (mut loader BrowserScriptRequestLoader) enqueue_script_fetch(address string) {
	if address in loader.fetching { return }
	loader.fetching[address] = true
	loader.queued << address
}

fn complete_browser_parser_script(mut model html.HTMLScriptElementModel, resource PreloadedResource) {
	if resource.retained_for_process {
		model.complete_external_fetch_from_retained_source(resource.body)
	} else {
		model.complete_external_fetch(resource.body)
	}
}

// A paused parser may still encounter another element using an initial response.
// Keep those bytes until it reaches EOF, rather than dropping them at commit.
fn (mut loader BrowserScriptRequestLoader) finish_parsing() {
	loader.cancel_classic_script_preloads()
	loader.resources = map[string]PreloadedResource{}
}

fn fetch_script_in_background(address string, source string, results chan PreloadedResource,
	scope &browsernet.RequestScope) {
	fetch_resource_for_results_with_scope(address, source, 'script', results, scope)
	C.native_wake_browser()
}

fn (mut loader BrowserScriptRequestLoader) cancel() {
	if loader.cancelled { return }
	loader.cancelled = true
	loader.cancel_classic_script_preloads()
	loader.request_scope.cancel()
	loader.request_scope.release()
	if mut host := loader.parser_host { host.closed = true }
	// Releasing a blocking model can schedule a resume check. Retirement must
	// not let that check parse more markup or prepare requests on a closed host.
	if parser := loader.document.active_parser() { parser.abort() }
	loader.queued = []string{}
	for mut request in loader.requests {
		if mut model := request.parser_model { model.cancel_external_fetch() }
		request.delayer.finish()
	}
	loader.requests = []&BrowserScriptRequest{}
	loader.candidates = []&dom.Element{}
	loader.resources = map[string]PreloadedResource{}
}

fn (mut loader BrowserScriptRequestLoader) start_fetches() {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	for !loader.cancelled && loader.active_fetches < max_browser_script_fetches && loader.queued.len > 0 {
		address := loader.queued[0]
		loader.queued.delete(0)
		loader.active_fetches++
		// Workers never retain DOM/model pointers or document-owned strings.
		source_url := loader.document.url.serialize().clone()
		loader.request_scope.retain()
		spawn run_browser_script_fetch(loader.fetch, address, source_url,
			loader.results, loader.request_scope)
	}
}

// The wrapper owns the worker reference for both native transport and test
// hooks. Injected callbacks borrow the scope and never release that reference.
fn run_browser_script_fetch(fetch_resource BrowserScriptFetch, address string, source string,
	results chan PreloadedResource, scope &browsernet.RequestScope) {
	defer { scope.release() }
	scope.check() or { return }
	fetch_resource(address, source, results, scope)
}

fn (mut loader BrowserScriptRequestLoader) discover() {
	if loader.cancelled || !browser_document_can_load_scripts(loader.document) { return }
	version := if keep_full_dom_script_discovery {
		loader.document.dom_tree_version()
	} else {
		loader.document.script_element_tree_version()
	}
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	if !loader.scanned || version != loader.scan_version {
		loader.scanned = true
		loader.scan_version = version
		loader.candidates = css.query_selector_all(loader.document.as_node(), 'script')
		if script_discovery_diagnostics {
			eprintln('VOX_SCRIPT_DISCOVERY scan candidates=${loader.candidates.len}')
		}
	}
	mut pending_count := 0
	for element in loader.candidates {
		if !element.is_html_element() { continue }
		script := unsafe { &dom.HTMLScriptElement(element) }
		mut model := html.html_script_element_model_for_dom_element(script)
		if model.has_already_started() || model.is_parser_inserted() { continue }
		// Attribute changes do not advance the script tree version. Retain unprepared
		// candidates so a later src/type change can prepare the existing element.
		source := element.get_attribute('src') or {
			loader.candidates[pending_count] = element
			pending_count++
			continue
		}
		type_ := if value := element.get_attribute('type') {
			value.trim_space()
		} else if value := element.get_attribute('language') {
			if value == '' { '' } else { 'text/${value}' }
		} else {
			''
		}
		is_module := type_.to_lower() == 'module'
		if type_ != '' && !is_module && !mimesniff.is_javascript_mime_type_essence_match(type_) {
			loader.candidates[pending_count] = element
			pending_count++
			continue
		}
		model.set_already_started(true)
		if !is_module && element.has_attribute('nomodule') { continue }
		mut document := unsafe { &dom.Document(loader.document) }
		mut request := &BrowserScriptRequest{
			element: element
			url:     resolve_document_reference(source, document.base_url().serialize())
			// Script-inserted modules run when ready unless async was cleared.
			ordered: !html.html_script_element_async(script)
			module:  is_module
			delayer: dom.DocumentLoadEventDelayer.new(mut document)
		}
		loader.requests << request
		if source == '' {
			request.ready = true
			request.resource = PreloadedResource{ url: request.url, source_url: document.url.serialize(), request_type: 'script', error: 'Empty external script URL' }
		} else {
			loader.enqueue_script_fetch(request.url)
		}
	}
	if pending_count < loader.candidates.len {
		loader.candidates.delete_many(pending_count, loader.candidates.len - pending_count)
	}
	loader.start_fetches()
}

fn (mut loader BrowserScriptRequestLoader) poll(runtime &browserjs.Runtime, mut messages []string) {
	// Script callbacks can spin the event loop. Leave responses in the channel
	// for the outer poll so their completion order survives that reentrancy.
	if loader.cancelled || loader.polling { return }
	loader.polling = true
	defer { loader.polling = false }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	loader.discover()
	loader.execute_ready(runtime, mut messages)
	loader.poll_classic_script_preloads(runtime, mut messages)
	for !loader.cancelled && loader.results.len > 0 {
		select {
			resource := <-loader.results {
				loader.active_fetches--
				loader.fetching.delete(resource.url)
				for mut request in loader.requests {
					if request.url == resource.url && !request.ready && !request.waits_for_preload {
						request.resource = resource
						request.ready = true
						request.hold_for_worker_parse(resource.body)
					}
				}
				// Async scripts execute in completion order, even when several
				// fetches finish between two UI polls.
				loader.execute_ready(runtime, mut messages)
			}
			else {
				break
			}
		}
	}
	loader.start_fetches()
}

fn (mut loader BrowserScriptRequestLoader) execute_ready(runtime &browserjs.Runtime, mut messages []string) {
	if loader.cancelled { return }
	// Script callbacks may retire the loader reentrantly. Keep this invocation's
	// handle alive until it has observed that cancellation and returned.
	scope := loader.request_scope
	scope.retain()
	defer { scope.release() }
	mut ordered_waiting := false
	// A completion can enqueue another parser request. Retain each heap request
	// by value and read the current array again after reentrant preparation.
	request_count := loader.requests.len
	for index in 0 .. request_count {
		if loader.cancelled { return }
		mut request := loader.requests[index]
		if request.completed { continue }
		if request.ordered && ordered_waiting { continue }
		if !request.ready || request.waits_for_worker_parse() {
			if request.ordered { ordered_waiting = true }
			continue
		}
		if request.parser_model == none && runtime == unsafe { nil } { continue }
		request.completed = true
		// Removal alone does not cancel an already prepared script. Adoption
		// into another document, however, must not execute in the old realm.
		if voidptr(request.element.document()) != voidptr(loader.document)
			|| !compact_document_can_run_script(loader.document) {
			if mut model := request.parser_model { model.cancel_external_fetch() }
			request.delayer.finish()
			continue
		}
		if mut model := request.parser_model {
			if resource := filter_preloaded_resource_with_scope(request.resource, loader.document.url.serialize(), 'script', scope) {
				if model.script_type() == .module {
					runtime.preparse_libjs_document_module(request.url, resource.body)
				}
				complete_browser_parser_script(mut model, resource)
			} else {
				messages << 'Script ${request.url}: ${err.msg()}'
				model.complete_external_fetch(none)
			}
			continue
		}
		if request.module {
			loader.execute_dynamic_module(mut request, runtime, scope, mut messages)
			if loader.cancelled { return }
			continue
		}
		mut event_name := 'load'
		if resource := filter_preloaded_resource_with_scope(request.resource, loader.document.url.serialize(), 'script', scope) {
			run_compact_document_script(loader.document, browserjs.ScriptSource{
				code:             resource.body
				url:              request.url
				external_element: request.element
			}, runtime) or { messages << 'JavaScript dynamic script: ${err.msg()}' }
		} else {
			event_name = 'error'
			messages << 'Script ${request.url}: ${err.msg()}'
		}
		if loader.cancelled { break }
		runtime.dispatch_external_script_event(request.element, event_name) or {
			messages << 'JavaScript script completion: ${err.msg()}'
		}
		if loader.cancelled { return }
		request.delayer.finish()
		mut mutable_runtime := unsafe { &browserjs.Runtime(runtime) }
		mutable_runtime.mark_document_state_dirty()
	}
	// Callbacks may have appended requests since the loop began. Keep those
	// entries and compact the current buffer without allocating on idle polls.
	mut pending_count := 0
	for index, request in loader.requests {
		if request.completed { continue }
		if index != pending_count { loader.requests[pending_count] = request }
		pending_count++
	}
	if pending_count < loader.requests.len {
		loader.requests.delete_many(pending_count, loader.requests.len - pending_count)
	}
}

// Mirrors the parser's module path: the fetched bytes become the top-level
// module record and the host fetches and links its imports. Its completion
// dispatches load (or error) on the element; only a failure to start the
// evaluation is reported here.
fn (mut loader BrowserScriptRequestLoader) execute_dynamic_module(mut request BrowserScriptRequest,
	runtime &browserjs.Runtime, scope &browsernet.RequestScope, mut messages []string) {
	mut started := false
	if resource := filter_preloaded_resource_with_scope(request.resource, loader.document.url.serialize(), 'script', scope) {
		runtime.preparse_libjs_document_module(request.url, resource.body)
		started = true
		run_compact_document_script(loader.document, browserjs.ScriptSource{
			code:             resource.body
			url:              request.url
			source_type:      .module
			// Without `element`, the host keeps these fetched bytes instead of
			// fetching the src again; external_element receives load/error.
			external_element: request.element
		}, runtime) or {
			// The host releases a failed evaluation without an event.
			started = false
			messages << 'JavaScript dynamic module: ${err.msg()}'
		}
	} else {
		messages << 'Script ${request.url}: ${err.msg()}'
	}
	if loader.cancelled { return }
	if !started {
		runtime.dispatch_external_script_event(request.element, 'error') or {
			messages << 'JavaScript script completion: ${err.msg()}'
		}
	}
	request.delayer.finish()
	mut mutable_runtime := unsafe { &browserjs.Runtime(runtime) }
	mutable_runtime.mark_document_state_dirty()
}

fn run_compact_document_script(owner &dom.Document, source browserjs.ScriptSource, runtime &browserjs.Runtime) ! {
	mut document := unsafe { &dom.Document(owner) }
	previous := document.current_script()
	defer { document.set_current_script(previous) }
	document.set_current_script(none)
	if source.source_type == .script {
		mut candidate := source.element
		if candidate == none { candidate = source.external_element }
		if element := candidate {
			if (element.is_html_element() || element.is_svg_element()) && element.local_name() == 'script' && !element.as_node().root().is_shadow_root() {
				document.set_current_script(element)
			}
		}
	}
	runtime.run_document_scripts([source])!
}

fn (mut app BrowserApp) poll_browser_script_requests() {
	mut loader := app.script_request_loader or { return }
	if voidptr(app.document) != voidptr(loader.document) {
		return
	}
	loader.poll(app.js_runtime, mut app.js_messages)
	// Completion callbacks can insert another bundle before window.load.
	if app.js_runtime != unsafe { nil } { app.poll_javascript_tasks() }
	if voidptr(app.document) == voidptr(loader.document) { loader.discover() }
}

fn (app &BrowserApp) can_deliver_blocking_script_responses() bool {
	if defer_script_responses_until_rendering || app.document == unsafe { nil }
		|| !app.document.has_pending_parsing_blocking_script() {
		return false
	}
	loader := app.script_request_loader or { return false }
	if (loader.results.len == 0 && !loader.has_classic_script_preload_results()) || loader.cancelled || loader.polling
		|| voidptr(loader.document) != voidptr(app.document) {
		return false
	}
	// The regular frame gives a replacing navigation priority over script
	// completion on the outgoing document.
	return !app.has_navigation_fetch_in_flight() && app.pending_page_preload == none
		&& app.pending_navigation == none && app.pending_native_navigation == none
		&& app.deferred_navigation_input == none
}

// Buffered script responses reach HTML's task queue even when this frame
// skips drawing.
fn (mut app BrowserApp) poll_blocking_script_responses_on_deferred_frame() {
	if !app.can_deliver_blocking_script_responses() { return }
	mut navigation_work := app.begin_navigation_work()
	defer { navigation_work.finish() }
	mut heap_scope := platform.begin_browser_activity_heap_scope_for_scripting(app.document_scripting_enabled_for_heap())
	defer { heap_scope.finish() }
	if load_frame_throttle_diagnostics {
		eprintln('VOX_LOAD_RENDER_THROTTLE delivering script responses')
	}
	app.poll_browser_script_requests()
}

fn copy_compact_script_started_state(original &dom.Node, copy &dom.Node) {
	if element := original.as_element() {
		if element.is_html_element() && element.local_name() == 'script' {
			if copy_element := copy.as_element() {
				model := html.html_script_element_model_for_dom_element(unsafe { &dom.HTMLScriptElement(element) })
				mut copy_model := html.html_script_element_model_for_dom_element(unsafe { &dom.HTMLScriptElement(copy_element) })
				copy_model.set_already_started(model.has_already_started())
			}
		}
	}
	mut child := original.first_child()
	mut child_copy := copy.first_child()
	for {
		original_child := child or { break }
		copied_child := child_copy or { break }
		copy_compact_script_started_state(original_child, copied_child)
		child = original_child.next_sibling()
		child_copy = copied_child.next_sibling()
	}
}
