module main

import adblock
import browsernet
import cachepolicy
import os
import platform
import time

const retain_rejected_cache_bodies = os.getenv('VOX_RETAIN_REJECTED_CACHE_BODIES') != ''
const cached_resource_copy_diagnostics = os.getenv('VOX_CACHED_RESOURCE_COPY_DIAGNOSTICS') != ''
const serial_resource_cache_publication = os.getenv('VOX_SERIAL_RESOURCE_CACHE_PUBLICATION') == '1'
const resource_cache_publication_diagnostics = os.getenv('VOX_CACHE_PUBLICATION_DIAGNOSTICS') == '1'

struct BrowserResourceCacheEntry {
	final_url string
	body string
	headers []adblock.ResponseHeader
	metadata cachepolicy.Response
}

fn browser_resource_policy_headers(headers []adblock.ResponseHeader) []cachepolicy.Header {
	return headers.map(cachepolicy.Header{name: it.name, value: it.value})
}

fn prepare_browser_resource_response(resource_url string, final_url string, body string,
	headers []adblock.ResponseHeader, status_code int, request_time i64, response_time i64) cachepolicy.PreparedDiskResponse {
	path := browser_cache_entry_path(browser_cache_root(), 'resources', resource_url)
	return cachepolicy.prepare_disk_response(path, final_url, body, cachepolicy.Response{
		status: u32(status_code)
		headers: browser_resource_policy_headers(headers)
		timing: cachepolicy.Timing{request_time: request_time, response_time: response_time}
	}, max_disk_cache_entry_size)
}

fn cache_resource_response_headers_with_timing(resource_url string, final_url string, body string,
	headers []adblock.ResponseHeader, status_code int, request_time i64, response_time i64) {
	$if prealloc {
		scratch := platform.begin_thread_scratch('resource cache publication')
		defer { scratch.finish() }
	}
	mut prepared := prepare_browser_resource_response(resource_url, final_url, body, headers,
		status_code, request_time, response_time)
	defer { prepared.dispose() }
	_ = prepared.publish()
}

fn resource_cache_publication_timestamp() i64 {
	return if resource_cache_publication_diagnostics { i64(time.sys_mono_now()) } else { i64(0) }
}

fn cache_scoped_resource_response(resource_url string, final_url string, body string,
	headers []adblock.ResponseHeader, status_code int, request_time i64, response_time i64, scope &browsernet.RequestScope) ! {
	scope.check()!
	$if prealloc {
		scratch := platform.begin_thread_scratch('resource cache publication')
		defer { scratch.finish() }
	}
	mut waiting_at := resource_cache_publication_timestamp()
	mut locked_at := i64(0)
	if serial_resource_cache_publication {
		scope.begin_publication()!
		locked_at = resource_cache_publication_timestamp()
	}
	prepare_at := resource_cache_publication_timestamp()
	mut prepared := prepare_browser_resource_response(resource_url, final_url, body, headers,
		status_code, request_time, response_time)
	defer { prepared.dispose() }
	prepared_at := resource_cache_publication_timestamp()
	// Once cancellation returns, this request cannot commit the prepared files.
	if !serial_resource_cache_publication {
		waiting_at = prepared_at
		scope.begin_publication()!
		locked_at = resource_cache_publication_timestamp()
	}
	published := prepared.publish()
	finished_at := resource_cache_publication_timestamp()
	scope.end_publication()
	if resource_cache_publication_diagnostics {
		eprintln('Vox resource cache: published=${published} prepare_ns=${prepared_at - prepare_at} wait_ns=${locked_at - waiting_at} locked_ns=${finished_at - locked_at}')
	}
}

fn browser_resource_cache_entry(path string) ?BrowserResourceCacheEntry {
	$if prealloc {
		// Parse receipts and hash potentially large bytes in bounded storage.
		// Only the verified response snapshot escapes to the caller's arena.
		scratch := platform.begin_thread_scratch('cached resource response')
		entry := cachepolicy.read_disk_entry(path, max_disk_cache_entry_size) or {
			scratch.finish()
			return none
		}
		scratch.leave()
		owned := adapt_browser_resource_cache_entry(entry, true)
		scratch.finish()
		return owned
	}
	entry := cachepolicy.read_disk_entry(path, max_disk_cache_entry_size) or { return none }
	return adapt_browser_resource_cache_entry(entry, false)
}

fn adapt_browser_resource_cache_entry(entry cachepolicy.DiskEntry, own bool) BrowserResourceCacheEntry {
	mut headers := []adblock.ResponseHeader{cap: entry.response.headers.len}
	for header in entry.response.headers {
		headers << adblock.ResponseHeader{
			name: if own { header.name.clone() } else { header.name }
			value: if own { header.value.clone() } else { header.value }
		}
	}
	return BrowserResourceCacheEntry{
		final_url: if own { entry.final_url.clone() } else { entry.final_url }
		body: if own { entry.body.clone() } else { entry.body }
		headers: headers
		metadata: cachepolicy.Response{
			...entry.response
			headers: browser_resource_policy_headers(headers)
		}
	}
}

// Classic scripts follow the same freshness rules as other subresources: a
// public, fresh response is reused without `immutable`, as HTTP caching and
// Chromium do. Requiring `immutable` made every visit download YouTube's
// 11 MB application script again, although it is public for a year.
fn cached_browser_resource_candidate(path string, resolved string, filtered_url string,
	owner_url string, request_type string, generic_key bool) !PreloadedResource {
	// Keep the verified body in this lookup until it can satisfy the request.
	// Leave the arena before invoking filter callbacks or returning an error.
	lookup := platform.begin_thread_scratch('cached resource response')
	defer { lookup.finish() }
	disk := cachepolicy.read_disk_entry(path, max_disk_cache_entry_size) or { return PreloadedResource{} }
	if retain_rejected_cache_bodies { lookup.leave() }
	mut entry := adapt_browser_resource_cache_entry(disk, retain_rejected_cache_bodies)
	lookup.leave()
	mut accepted := false
	defer {
		if cached_resource_copy_diagnostics {
			eprintln('VOX_CACHED_RESOURCE_CANDIDATE type=${request_type} bytes=${disk.body.len} reused=${accepted}')
		}
	}
	final_request := adblock.Request{url: entry.final_url, source_url: owner_url, request_type: request_type}
	final_filter := if entry.final_url == resolved && filtered_url == resolved {
		browsernet.FilteredRequest{url: entry.final_url}
	} else {
		browsernet.filter(final_request)!
	}
	if replacement := final_filter.replacement {
		return PreloadedResource{url: resolved, body: replacement.body, source_url: owner_url,
			final_url: entry.final_url.clone(), request_type: request_type, adblock_replacement: true}
	}
	// Redirects require the intermediate responses and their filter provenance.
	if final_filter.url != entry.final_url || entry.final_url != filtered_url { return PreloadedResource{} }
	filter_browser_response_headers(final_request, entry.headers)!
	if generic_key && resource_response_varies_on_accept(entry.headers) { return PreloadedResource{} }
	decision := cachepolicy.evaluate(cachepolicy.Request{}, entry.metadata,
		cachepolicy.ReuseOptions{storage: .disk},
		time.now().unix_milli())
	if !decision.can_reuse() { return PreloadedResource{} }
	timing := entry.metadata.timing or { return PreloadedResource{} }
	$if prealloc {
		if !retain_rejected_cache_bodies { entry = adapt_browser_resource_cache_entry(disk, true) }
	}
	accepted = true
	return PreloadedResource{
		url: resolved
		body: entry.body
		source_url: owner_url
		final_url: entry.final_url
		request_type: request_type
		response_headers: entry.headers
		status_code: int(entry.metadata.status)
		request_time: timing.request_time
		response_time: timing.response_time
	}
}

// A response retained for painting is not automatically reusable by the next
// navigation. Consuming a preload during its own installation remains a
// separate operation; no-cache responses can still satisfy that one request.
fn reusable_browser_resource(resource PreloadedResource, request_type string) bool {
	if resource.error != '' || resource.adblock_replacement
		|| resource.final_url != resource.url { return false }
	return cachepolicy.evaluate(cachepolicy.Request{}, cachepolicy.Response{
		status: u32(resource.status_code)
		headers: browser_resource_policy_headers(resource.response_headers)
		timing: cachepolicy.Timing{request_time: resource.request_time, response_time: resource.response_time}
	}, cachepolicy.ReuseOptions{storage: .disk},
		time.now().unix_milli()).can_reuse()
}

// RFC 9111 section 3: a cache must not store a response whose Cache-Control
// carries no-store. The disk resource cache answers later requests from stored
// bodies without revalidation, so storing one would also replay it.
fn browser_response_forbids_storage(headers []adblock.ResponseHeader) bool {
	return cachepolicy.forbids_storage(browser_resource_policy_headers(headers))
}

// A no-store response replaces any response stored earlier for its key; the
// older one must not answer requests in its place. Readers require the final
// URL record (and status provenance, which the writer already removed).
fn discard_browser_cache_resource(path string) {
	cachepolicy.discard_disk_entry(path)
}
