module main

import adblock
import cachepolicy
import fetch
import http
import os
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

// Same-binary control: refuse Fetch responses that set cookies, as before.
const retain_fetch_cookie_cache_rejection = os.getenv('VOX_RETAIN_FETCH_COOKIE_CACHE_REJECTION') != ''

// The headers a Fetch disk entry keeps. Like Chromium's HTTP cache, the entry
// omits Set-Cookie: the live response already delivered its cookies to the
// jar (or ignored them for an uncredentialed request), and a reused response
// must not set them again. CDNs attach a bot-management cookie to every
// uncredentialed response, which otherwise kept such assets out of the cache.
fn browser_fetch_storable_headers(headers &http.HeaderList) []adblock.ResponseHeader {
	if retain_fetch_cookie_cache_rejection { return browser_fetch_response_headers(headers) }
	mut fields := []adblock.ResponseHeader{cap: headers.headers().len}
	for header in headers.headers() {
		name := header.name.to_lower()
		if name == 'set-cookie' || name == 'set-cookie2' { continue }
		fields << adblock.ResponseHeader{name: header.name, value: header.value}
	}
	return fields
}

// The disk key for a Fetch response that browser_cached_script_response would
// reuse immediately after it is stored, or none. Responses outside that policy
// (private, stale, mutable scripts, Vary other than Accept, other destinations
// or cache modes) never enter the disk cache from Fetch. Set-Cookie fields are
// dropped from the entry (browser_fetch_storable_headers).
fn browser_script_response_cache_key(request &fetch.Request, status u16, headers &http.HeaderList,
	request_time i64, response_time i64) ?string {
	if status != 200 || request.method != 'GET' { return none }
	script := request.destination_is_script_like()
	require_immutable := fetch_disk_cache_requires_immutable(request)?
	if request.current_url().scheme() !in ['http', 'https'] { return none }
	accept_key := browser_script_response_admission(request, script, require_immutable, status, headers,
		request_time, response_time)?
	address := request.current_url().serialize()
	if accept_key {
		return resource_accept_cache_key_for_header(address, request.header_list.get('Accept') or { '*/*' })
	}
	return address
}

// Whether the response is reusable from disk, and then whether its key must
// include the request's Accept field. Policy work stays in scratch storage.
fn browser_script_response_admission(request &fetch.Request, script bool, require_immutable bool, status u16,
	headers &http.HeaderList, request_time i64, response_time i64) ?bool {
	scratch := platform.begin_thread_scratch('script resource cache admission')
	defer { scratch.finish() }
	fields := browser_fetch_storable_headers(headers)
	decision := cachepolicy.evaluate(request.cache_policy_request(), cachepolicy.Response{
		status:  u32(status)
		headers: browser_resource_policy_headers(fields)
		timing:  cachepolicy.Timing{request_time: request_time, response_time: response_time}
	}, cachepolicy.ReuseOptions{storage: .disk, require_immutable: require_immutable},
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
		browser_fetch_storable_headers(headers), int(status), request_time, response_time)
}

// Same-binary control: Fetch does not store web fonts in the disk cache.
const retain_uncached_fetch_fonts = os.getenv('VOX_RETAIN_UNCACHED_FETCH_FONTS') != ''

// Whether a disk entry for this Fetch request needs an immutable declaration,
// or none when Fetch never stores its destination. Scripts and web fonts
// follow HTTP freshness, as the classic resource loader does; credentialed
// ordinary Fetch entries also require an immutable declaration.
fn fetch_disk_cache_requires_immutable(request &fetch.Request) ?bool {
	if request.destination_is_script_like() { return false }
	if destination := request.destination {
		// browser_cached_font_response reads font entries, but Fetch stored
		// none: YouTube's web fonts were fetched again on every visit, 100-200
		// ms after layout first needed them, holding its load event.
		if destination == .font && !retain_uncached_fetch_fonts { return false }
		return none
	}
	return request.credentials_mode != .omit
}

// Reuse explicitly public, fresh responses. Credential-specific variants and
// revalidation modes keep their network path. Fonts have their own reader
// (browser_cached_font_response).
fn browser_cached_script_response(request &fetch.Request) ?&fetch.Response {
	script := request.destination_is_script_like()
	if !script && request.destination != none { return none }
	require_immutable := fetch_disk_cache_requires_immutable(request) or { return none }
	if request.current_url().scheme() !in ['http', 'https'] { return none }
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
