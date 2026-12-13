module browsernet

import net.http
import time

// The same lazy libcurl ABI used by RequestServer. Its worker adapter owns
// only transport; redirect, filter, cookie and cache decisions stay in V.
#flag linux -lcurl
#flag windows -lcurl
#include "cancellable_transport.h"

fn C.vox_enable_script_pool(scope voidptr)

// A document's script loader owns the pool until its last worker retires.
pub fn new_script_request_scope() &RequestScope {
	scope := new_request_scope()
	C.vox_enable_script_pool(scope.native)
	return scope
}

fn C.vox_resource_curl_fetch(url &char, proxy &char, ca_bundle &char, user_agent &char,
	headers voidptr, owner voidptr, scope voidptr,
	receive_header fn (voidptr, uint, uint, voidptr) uint,
	receive_body fn (voidptr, uint, uint, voidptr) uint, error_buffer &char,
	enable_http2 bool, protocol &i32, tls_connect_timed_out &bool) i32
fn C.vox_curl_slist_append(list voidptr, value &char) voidptr
fn C.vox_curl_slist_free_all(list voidptr)

@[typedef]
struct C.VoxResourceBody {
	data &u8
	len  uint
}

fn C.vox_resource_body_append(body &C.VoxResourceBody, bytes voidptr, length uint, limit uint) bool

@[heap]
struct CancellableResponse {
	scope    &RequestScope
	progress &ResponseBodyProgress
	body_limit uint
mut:
	response      http.Response
	body          C.VoxResourceBody
	response_time i64
	expected      u64
}

struct CancellableTransportResult {
	response      http.Response
	request_time  i64
	response_time i64
}

fn cancellable_response_header(buffer voidptr, size uint, count uint, owner voidptr) uint {
	mut state := unsafe { &CancellableResponse(owner) }
	if state.scope.is_cancelled() { return 0 }
	length := size * count
	line := unsafe { (&u8(buffer)).vbytes(int(length)).bytestr().clone() }.trim_right('\r\n')
	if line.starts_with('HTTP/') {
		parts := line.split_nth(' ', 3)
		if parts.len < 2 { return 0 }
		state.response = http.Response{
			http_version: parts[0].all_after('HTTP/')
			status_code:  parts[1].int()
			status_msg:   if parts.len > 2 { parts[2] } else { '' }
		}
		state.expected = 0
		state.response_time = 0
	} else if colon := line.index(':') {
		name := line[..colon].trim_space()
		value := line[colon + 1..].trim_space()
		state.response.header.add_custom(name, value) or { return 0 }
	} else if line == '' && state.response.status_code >= 200 && state.response_time == 0 {
		state.response_time = time.now().unix_milli()
		// libcurl delivers decoded bytes. A compressed Content-Length cannot
		// determine whether that decoded prefix was the final body delivery.
		if (state.response.header.get(.content_encoding) or { '' }) == '' {
			state.expected = (state.response.header.get(.content_length) or { '' }).u64()
		}
	}
	return length
}

fn cancellable_response_body(buffer voidptr, size uint, count uint, owner voidptr) uint {
	mut state := unsafe { &CancellableResponse(owner) }
	if state.scope.is_cancelled() { return 0 }
	length := size * count
	// Reserve space for the V string's trailing NUL.
	if !C.vox_resource_body_append(&state.body, buffer, length, state.body_limit) {
		return 0
	}
	chunk := unsafe { (&u8(buffer)).vbytes(int(length)) }
	state.progress.observe(chunk, u64(state.body.len), state.expected, state.response.status_code)
	return length
}

@[params]
struct CancellableFetchOptions {
	body_limit uint = uint(max_int - 1)
}

fn fetch_cancellable(config http.FetchConfig, scope &RequestScope, mut progress ResponseBodyProgress,
	options CancellableFetchOptions) !CancellableTransportResult {
	scope.check()!
	mut headers := voidptr(unsafe { nil })
	defer { if headers != unsafe { nil } { C.vox_curl_slist_free_all(headers) } }
	for name in config.header.keys() {
		// CURLOPT_ACCEPT_ENCODING advertises this libcurl's actual decoders.
		// V's HTTP client also supports Brotli, which macOS libcurl may lack.
		if name.to_lower() == 'accept-encoding' { continue }
		for value in config.header.custom_values(name) {
			appended := C.vox_curl_slist_append(headers, '${name}: ${value}'.str)
			if appended == unsafe { nil } {
				return error('Failed to allocate resource request headers')
			}
			headers = appended
		}
	}
	mut proxy := if config.proxy == unsafe { nil } { '' } else { config.proxy.str() }
	// V's SOCKS5 proxy resolves hostnames remotely; curl spells that socks5h.
	if proxy.starts_with('socks5://') { proxy = 'socks5h://' + proxy['socks5://'.len..] }
	mut enable_http2 := config.enable_http2
	for attempt in 0 .. 2 {
		scope.check()!
		mut state := &CancellableResponse{ scope: scope, progress: &progress, body_limit: options.body_limit }
		defer { unsafe { C.free(state.body.data) } }
		mut error_buffer := []u8{len: 256}
		mut protocol := i32(0)
		mut tls_connect_timed_out := false
		request_time := time.now().unix_milli()
		code := C.vox_resource_curl_fetch(config.url.str, proxy.str, config.verify.str,
			config.user_agent.str, headers, state, scope.native,
			cancellable_response_header, cancellable_response_body, &char(error_buffer.data),
			enable_http2, &protocol, &tls_connect_timed_out)
		// Cancellation is control flow, never a transport failure to retry.
		scope.check()!
		if code != 0 {
			if attempt == 0 && config.method == .get && enable_http2
				&& config.url.starts_with('https://')
				&& code == C.CURLE_OPERATION_TIMEDOUT
				&& (protocol == C.CURL_HTTP_VERSION_2_0 || (proxy == '' && tls_connect_timed_out)) {
				// Retry once with HTTP/1.1 if the HTTP/2 request stalled, or if
				// direct TLS stalled before ALPN could select the request protocol.
				// Progress from the abandoned attempt belongs to that attempt.
				progress.previous = 0
				progress.incomplete_prefix = 0
				progress.prefix.clear()
				enable_http2 = false
				continue
			}
			message := error_buffer.bytestr().all_before('\x00')
			return error('Resource transport failed (${code})${if message == '' {
				''
			} else {
				': ' + message
			}}')
		}
		if state.body.len != 0 {
			state.response.body = unsafe { state.body.data.vbytes(int(state.body.len)).bytestr() }
		}
		return CancellableTransportResult{
			response:      state.response
			request_time:  request_time
			response_time: if state.response_time > 0 {
				state.response_time
			} else {
				time.now().unix_milli()
			}
		}
	}
	return error('Resource transport recovery exhausted')
}
