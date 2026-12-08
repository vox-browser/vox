module main

import browsercookies
import browserjs
import browsernet
import dom
import html
import libjs
import os
import platform
import sync
import time

const max_initial_classic_script_preloads = 6
const classic_preparse_handoff_timeout = 2 * time.second

struct PreloadedClassicSyntax {
	parsed &libjs.ParsedSource
	defers_old_reddit_dash bool
}

@[heap]
struct NavigationClassicScriptPreloads {
	urls []string
	results chan PreloadedResource
	preparse_libjs bool
	scope &browsernet.RequestScope
mut:
	syntax_mutex sync.Mutex
	parsed_scripts map[string]PreloadedClassicSyntax
}

fn initial_classic_script_preloads_allowed(loaded LoadedPage) bool {
	preference := os.getenv('VOX_PRELOAD_INITIAL_CLASSIC_SCRIPTS')
	if preference == '0' { return false }
	if preference != '1' {
		source := dom.URL{value: loaded.url}
		if source.scheme() != 'https' || source.serialized_host() != 'old.reddit.com'
			|| source.port() != none || source.username() != '' || source.password() != '' {
			return false
		}
	}
	for header in loaded.response_headers {
		name := header.name.to_lower()
		if name.starts_with('content-security-policy')
			|| name in ['cross-origin-embedder-policy', 'referrer-policy'] {
			return false
		}
	}
	return true
}

fn plain_classic_script_type(value string) bool {
	return value.trim_space().to_lower() in ['', 'text/javascript', 'application/javascript']
}

fn simple_classic_script_attribute(name string) bool {
	return name in ['src', 'type', 'id', 'class']
}

fn classic_script_preload_url(address string, document_url string) bool {
	source := dom.URL{value: document_url}
	target := dom.URL{value: address}
	if os.getenv('VOX_PRELOAD_INITIAL_CLASSIC_SCRIPTS') != '1'
		&& (target.serialized_host() != 'www.redditstatic.com' || target.port() != none) {
		return false
	}
	// Same-site bundles can depend on the preceding script setting a cookie.
	// Avoid mixed content and URLs with explicit credentials as well.
	return target.scheme() in ['http', 'https'] && target.scheme() == source.scheme()
		&& target.username() == '' && target.password() == '' && !target.origin().is_same_site(source.origin())
}

fn start_initial_classic_script_preloads(urls []string, document_url string,
	scope &browsernet.RequestScope, preparse_libjs bool) ?&NavigationClassicScriptPreloads {
	if urls.len == 0 || scope.is_cancelled() { return none }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	source := document_url.clone()
	preloads := &NavigationClassicScriptPreloads{
		urls: urls.map(it.clone())
		results: chan PreloadedResource{cap: urls.len}
		preparse_libjs: preparse_libjs
		scope: scope
	}
	for address in preloads.urls {
		scope.retain()
		spawn fetch_initial_classic_script_preload(address, source, preloads)
	}
	return preloads
}

fn fetch_initial_classic_script_preload(address string, source string, preloads &NavigationClassicScriptPreloads) {
	scope := preloads.scope
	defer { scope.release() }
	platform.retain_thread_allocations()
	scope.check() or { return }
	work := platform.begin_thread_scratch('initial classic script fetch')
	defer { work.finish() }
	resource, fetched := fetch_uncredentialed_classic_script(address, source, scope) or {
		PreloadedResource{url: address, error: err.msg()}, false
	}
	work.leave()
	retained := persistent_preloaded_resource(resource)
	if !publish_resource_result(retained, preloads.results, scope) { return }
	$if macos { C.native_wake_browser() }
	// Keep the bytes immediately available. If the parser reaches this script
	// before the worker finishes, the normal frontend runs on the main thread.
	if !preloads.preparse_libjs || !fetched || scope.is_cancelled() { return }
	deferred := prepare_old_reddit_lazy_dash(source, address, retained.body)
	if parsed := browserjs.preparse_retained_classic_script(deferred or { retained.body }) {
		mut owner := unsafe { &NavigationClassicScriptPreloads(preloads) }
		owner.offer_preparsed_classic_script(address, PreloadedClassicSyntax{parsed, deferred != none})
	}
}

fn (mut preloads NavigationClassicScriptPreloads) offer_preparsed_classic_script(address string,
	syntax PreloadedClassicSyntax) {
	preloads.syntax_mutex.lock()
	preloads.parsed_scripts[address] = syntax
	preloads.syntax_mutex.unlock()
	// The worker owns unclaimed syntax even if navigation is abandoned before
	// a script loader is installed. A claim transfers ownership to the parser.
	preloads.scope.wait_for_cancellation(classic_preparse_handoff_timeout)
	if unclaimed := preloads.take_preparsed_classic_script(address) { unclaimed.parsed.release_syntax() }
}

fn (mut preloads NavigationClassicScriptPreloads) take_preparsed_classic_script(address string) ?PreloadedClassicSyntax {
	preloads.syntax_mutex.lock()
	defer { preloads.syntax_mutex.unlock() }
	parsed := preloads.parsed_scripts[address] or { return none }
	preloads.parsed_scripts.delete(address)
	return parsed
}

fn fetch_uncredentialed_classic_script(address string, source string,
	scope &browsernet.RequestScope) !(PreloadedResource, bool) {
	if browsercookies.request_header(address, source, false, 'GET') != '' {
		return error('Speculative script request has credentials')
	}
	// A resource cache hit is also likely to have bytecode on disk. Leave its
	// frontend to the normal lookup without starting an extra parse.
	if resource := disk_cached_browser_resource(address, source, 'script') { return resource, false }
	result := browsernet.speculate_classic_script(address, source, tls_ca_bundle(), scope)!
	resource := PreloadedResource{
		url: address
		body: result.response.body
		source_url: source
		final_url: result.url
		request_type: 'script'
		response_headers: browsernet.response_headers(result.response)
		status_code: result.response.status_code
		request_time: result.request_time
		response_time: result.response_time
	}
	if reusable_browser_resource(resource, 'script') {
		key := if resource_response_varies_on_accept(resource.response_headers) {
			resource_accept_cache_key(address, 'script')
		} else { address }
		cache_scoped_resource_response(key, resource.final_url, resource.body, resource.response_headers,
			resource.status_code, resource.request_time, resource.response_time, scope)!
	}
	return resource, true
}

fn (mut loader BrowserScriptRequestLoader) adopt_classic_script_preloads(preloads &NavigationClassicScriptPreloads) {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	preloads.scope.retain()
	loader.classic_script_preloads = preloads
	for address in preloads.urls { loader.classic_scripts_pending[address] = true }
	// The preload scanner can finish requests before the live parser exists.
	// Make those results available to the parser's synchronous completion path.
	for _ in 0 .. preloads.urls.len {
		loader.receive_classic_script_preload(preloads) or { break }
	}
}

fn (mut loader BrowserScriptRequestLoader) cancel_classic_script_preloads() {
	preloads := loader.classic_script_preloads or { return }
	loader.classic_script_preloads = none
	preloads.scope.cancel()
	preloads.scope.release()
	loader.classic_scripts_pending.clear()
	loader.classic_scripts_received.clear()
	for mut request in loader.requests {
		if !request.waits_for_preload { continue }
		if mut model := request.parser_model { model.cancel_external_fetch() }
		request.completed = true
		request.waits_for_preload = false
	}
}

fn (loader &BrowserScriptRequestLoader) take_preloaded_classic_syntax(address string) ?PreloadedClassicSyntax {
	mut preloads := loader.classic_script_preloads or { return none }
	if !preloads.preparse_libjs { return none }
	return preloads.take_preparsed_classic_script(address)
}

fn (loader &BrowserScriptRequestLoader) may_use_classic_script_preload(address string,
	element &dom.Element, model &html.HTMLScriptElementModel) bool {
	return model.is_parser_inserted() && model.script_type() == .classic
		&& element.get_attribute_names().all(simple_classic_script_attribute(it))
		&& loader.document.policy_container().csp_list.len == 0
		&& browsercookies.request_header(address, loader.document.url.serialize(), false, 'GET') == ''
}

// An already buffered response can take the normal synchronous cache path.
// This lets the parser continue without a pause and UI poll for each script.
fn (mut loader BrowserScriptRequestLoader) take_ready_classic_script_preload(address string,
	element &dom.Element, model &html.HTMLScriptElementModel) ?PreloadedResource {
	resource := loader.classic_scripts_received[address] or { return none }
	if !loader.may_use_classic_script_preload(address, element, model) { return none }
	loader.classic_scripts_received.delete(address)
	return resource
}

fn (mut loader BrowserScriptRequestLoader) use_classic_script_preload(mut request BrowserScriptRequest) bool {
	model := request.parser_model or { return false }
	if request.url in loader.classic_scripts_pending {
		request.waits_for_preload = loader.may_use_classic_script_preload(request.url, request.element, model)
		return request.waits_for_preload
	}
	resource := loader.take_ready_classic_script_preload(request.url, request.element, model) or { return false }
	request.resource = resource
	request.ready = true
	return true
}

fn (loader &BrowserScriptRequestLoader) has_classic_script_preload_results() bool {
	preloads := loader.classic_script_preloads or { return false }
	return preloads.results.len > 0
}

fn (mut loader BrowserScriptRequestLoader) poll_classic_script_preloads(runtime &browserjs.Runtime,
	mut messages []string) {
	preloads := loader.classic_script_preloads or { return }
	for !loader.cancelled && loader.classic_script_preloads != none && preloads.results.len > 0 {
		address := loader.receive_classic_script_preload(preloads) or { break }
		for mut request in loader.requests {
			if !request.waits_for_preload || request.url != address { continue }
			request.waits_for_preload = false
			if !loader.use_classic_script_preload(mut request) {
				loader.enqueue_script_fetch(request.url)
			}
		}
		loader.execute_ready(runtime, mut messages)
	}
}

fn (mut loader BrowserScriptRequestLoader) receive_classic_script_preload(preloads &NavigationClassicScriptPreloads) ?string {
	select {
		resource := <-preloads.results {
			loader.classic_scripts_pending.delete(resource.url)
			if resource.error == '' { loader.classic_scripts_received[resource.url] = resource }
			return resource.url
		}
		else { return none }
	}
	return none
}
