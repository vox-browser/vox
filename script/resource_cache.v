module main

import adblock
import cachepolicy
import fetch
import http
import platform
import requestserver
import time

fn install_browser_script_resource_cache() {
	requestserver.install_native_response_cache_provider(browser_cached_script_response)
	requestserver.install_native_response_cache_writer(requestserver.NativeResponseCacheWriter{
		key:   browser_script_response_cache_key
		store: store_browser_script_response
	})
}

fn browser_fetch_response_headers(headers &http.HeaderList) []adblock.ResponseHeader {
	return headers.headers().map(adblock.ResponseHeader{name: it.name, value: it.value})
}

// The disk key for a Fetch response that browser_cached_script_response would
// reuse immediately after it is stored, or none. Responses outside that policy
// (private, stale, mutable scripts, Set-Cookie, Vary other than Accept, other
// destinations or cache modes) never enter the disk cache from Fetch.
fn browser_script_response_cache_key(request &fetch.Request, status u16, headers &http.HeaderList,
	request_time i64, response_time i64) ?string {
	if status != 200 || request.method != 'GET' { return none }
	script := request.destination_is_script_like()
	if (!script && request.destination != none)
		|| request.current_url().scheme() !in ['http', 'https'] { return none }
	accept_key := browser_script_response_admission(request, script, status, headers, request_time,
		response_time)?
	address := request.current_url().serialize()
	if accept_key {
		return resource_accept_cache_key_for_header(address, request.header_list.get('Accept') or { '*/*' })
	}
	return address
}

// Whether the response is reusable from disk, and then whether its key must
// include the request's Accept field. Policy work stays in scratch storage.
fn browser_script_response_admission(request &fetch.Request, script bool, status u16, headers &http.HeaderList,
	request_time i64, response_time i64) ?bool {
	scratch := platform.begin_thread_scratch('script resource cache admission')
	defer { scratch.finish() }
	fields := browser_fetch_response_headers(headers)
	decision := cachepolicy.evaluate(request.cache_policy_request(), cachepolicy.Response{
		status:  u32(status)
		headers: browser_resource_policy_headers(fields)
		timing:  cachepolicy.Timing{request_time: request_time, response_time: response_time}
	}, cachepolicy.ReuseOptions{storage: .disk, require_immutable: !script && request.credentials_mode != .omit},
		time.now().unix_milli())
	if !decision.can_reuse() { return none }
	if !resource_response_varies_on_accept(fields) { return false }
	// Only script lookups try an Accept-specific key.
	return if script { true } else { none }
}

fn store_browser_script_response(key string, request &fetch.Request, status u16, headers &http.HeaderList,
	body []u8, request_time i64, response_time i64) {
	scratch := platform.begin_thread_scratch('script resource cache store')
	defer { scratch.finish() }
	text := unsafe { tos(body.data, body.len) }
	cache_resource_response_headers_with_timing(key, request.current_url().serialize(), text,
		browser_fetch_response_headers(headers), int(status), request_time, response_time)
}

// Reuse explicitly public, fresh responses. Scripts follow HTTP freshness as
// the classic script loader does; credentialed ordinary Fetch entries also
// require an immutable declaration. Credential-specific variants and
// revalidation modes keep their network path.
fn browser_cached_script_response(request &fetch.Request) ?&fetch.Response {
	script := request.destination_is_script_like()
	ordinary_fetch := request.destination == none
	require_immutable := !script && request.credentials_mode != .omit
	if (!script && !ordinary_fetch)
		|| request.current_url().scheme() !in ['http', 'https'] { return none }
	address := request.current_url().serialize()
	accept := request.header_list.get('Accept') or { '*/*' }
	keys := if script { [resource_accept_cache_key_for_header(address, accept), address] } else { [address] }
	lookup := platform.begin_thread_scratch('script resource cache lookup')
	defer { lookup.finish() }
	for key in keys {
		path := browser_cache_entry_path(browser_cache_root(), 'resources', key)
		entry := browser_resource_cache_entry(path) or { continue }
		if entry.final_url != address { continue }
		headers := entry.headers
		if key == address && resource_response_varies_on_accept(headers) { continue }
		decision := cachepolicy.evaluate(request.cache_policy_request(), entry.metadata,
			cachepolicy.ReuseOptions{storage: .disk, require_immutable: require_immutable}, time.now().unix_milli())
		if !decision.can_reuse() { continue }
		// The disk entry, including its verified body text and the rejected
		// variants, has no consumers once the owned Fetch response is built.
		lookup.leave()
		mut fields := http.HeaderList.create()
		for header in headers {
			if header.name.to_lower() == 'age' { continue }
			$if prealloc {
				fields.append(http.Header{name: header.name.clone(), value: header.value.clone()})
			} $else {
				fields.append(http.Header{name: header.name, value: header.value})
			}
		}
		fields.append(http.Header{name: 'Age', value: decision.age_header_value()})
		mut response := fetch.Response.create()
		response.status = 200
		response.url_list = request.url_list.clone()
		response.header_list = fields
		response.set_body_bytes(entry.body.bytes())
		return response
	}
	return none
}
