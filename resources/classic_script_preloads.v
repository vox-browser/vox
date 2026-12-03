module main

import browsercookies
import browserjs
import browsernet
import dom
import os
import platform

const max_initial_classic_script_preloads = 6
const disable_initial_classic_script_preloads = os.getenv('VOX_DISABLE_INITIAL_CLASSIC_SCRIPT_PRELOADS') == '1'

@[heap]
struct NavigationClassicScriptPreloads {
	urls []string
	results chan PreloadedResource
	scope &browsernet.RequestScope
}

fn initial_classic_script_preloads_allowed(loaded LoadedPage) bool {
	if disable_initial_classic_script_preloads { return false }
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
	// Same-site bundles can depend on the preceding script setting a cookie.
	// Avoid mixed content and URLs with explicit credentials as well.
	return target.scheme() in ['http', 'https'] && target.scheme() == source.scheme()
		&& target.username() == '' && target.password() == '' && !target.origin().is_same_site(source.origin())
}

fn start_initial_classic_script_preloads(urls []string, document_url string,
	scope &browsernet.RequestScope) ?&NavigationClassicScriptPreloads {
	if urls.len == 0 || scope.is_cancelled() { return none }
	preloads := &NavigationClassicScriptPreloads{
		urls: urls
		results: chan PreloadedResource{cap: urls.len}
		scope: scope
	}
	for address in preloads.urls {
		scope.retain()
		spawn fetch_initial_classic_script_preload(address, document_url, preloads.results, scope)
	}
	return preloads
}

fn fetch_initial_classic_script_preload(address string, source string, results chan PreloadedResource,
	scope &browsernet.RequestScope) {
	defer { scope.release() }
	platform.retain_thread_allocations()
	scope.check() or { return }
	work := platform.begin_thread_scratch('initial classic script fetch')
	defer { work.finish() }
	resource := fetch_uncredentialed_classic_script(address, source, scope) or {
		PreloadedResource{url: address, error: err.msg()}
	}
	work.leave()
	if publish_resource_result(persistent_preloaded_resource(resource), results, scope) {
		$if macos { C.native_wake_browser() }
	}
}

fn fetch_uncredentialed_classic_script(address string, source string,
	scope &browsernet.RequestScope) !PreloadedResource {
	if browsercookies.request_header(address, source, false, 'GET') != '' {
		return error('Speculative script request has credentials')
	}
	if resource := disk_cached_browser_resource(address, source, 'script') { return resource }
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
		scope.begin_publication()!
		cache_resource_response_headers_with_timing(key, resource.final_url, resource.body,
			resource.response_headers, resource.status_code, resource.request_time, resource.response_time)
		scope.end_publication()
	}
	return resource
}

fn (mut loader BrowserScriptRequestLoader) adopt_classic_script_preloads(preloads &NavigationClassicScriptPreloads) {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	preloads.scope.retain()
	loader.classic_script_preloads = preloads
	for address in preloads.urls { loader.classic_scripts_pending[address] = true }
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

fn (loader &BrowserScriptRequestLoader) may_use_classic_script_preload(request &BrowserScriptRequest) bool {
	model := request.parser_model or { return false }
	return model.is_parser_inserted() && model.script_type() == .classic
		&& request.element.get_attribute_names().all(simple_classic_script_attribute(it))
		&& loader.document.policy_container().csp_list.len == 0
		&& browsercookies.request_header(request.url, loader.document.url.serialize(), false, 'GET') == ''
}

fn (mut loader BrowserScriptRequestLoader) use_classic_script_preload(mut request BrowserScriptRequest) bool {
	if request.url in loader.classic_scripts_pending {
		request.waits_for_preload = loader.may_use_classic_script_preload(request)
		return request.waits_for_preload
	}
	resource := loader.classic_scripts_received[request.url] or { return false }
	if !loader.may_use_classic_script_preload(request) { return false }
	loader.classic_scripts_received.delete(request.url)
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
		select {
			resource := <-preloads.results {
				loader.classic_scripts_pending.delete(resource.url)
				if resource.error == '' { loader.classic_scripts_received[resource.url] = resource }
				for mut request in loader.requests {
					if !request.waits_for_preload || request.url != resource.url { continue }
					request.waits_for_preload = false
					if !loader.use_classic_script_preload(mut request) {
						loader.enqueue_script_fetch(request.url)
					}
				}
				loader.execute_ready(runtime, mut messages)
			}
			else { break }
		}
	}
}
