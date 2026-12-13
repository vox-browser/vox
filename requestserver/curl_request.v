// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause
// Request.cpp: uncached Fetch easy handle, header/data callbacks, completion,
// timing and detach/free; Fetching.cpp: ResourceLoader callback projection.
// This in-process adapter is not the unported RequestServer IPC/cache/DNS state
// machine. It uses the OS/libcurl resolver and system certificate verification.
@[has_globals]
module requestserver

import browsersettings
import browsercookies
import fetch
import http
import os
import platform
import sync.stdatomic
import time

// Transfers registered with any connection, on the main thread and on
// workers, from their start until their curl handle is freed.
__global curl_transfers_in_flight_ u64

// transfers_in_flight counts the Fetch transfers of every document that have
// started and have not completed, failed or been stopped.
pub fn transfers_in_flight() int {
	return int(stdatomic.load_u64(&curl_transfers_in_flight_))
}

// Diagnostic JSON lines for completed transfers: new connections, handshake
// and first-byte times, and wall-clock start/header/finish timestamps.
const curl_transfer_log_path = os.getenv('VOX_CURL_TRANSFER_LOG')
// POST lifecycle receipts include curl admission and explicit stops. Keep the
// completion-only timing log unchanged for existing consumers.
const curl_post_lifecycle_log_path = os.getenv('VOX_CURL_POST_LIFECYCLE_LOG')
__global curl_post_lifecycle_id_ u64
__global curl_post_lifecycle_enabled_ u64

enum CurlPostLifecycleEvent {
	queued
	started
	completed
	cancelled
}

fn initialize_post_lifecycle_trace() {
	if curl_post_lifecycle_log_path == '' || !stdatomic.compare_and_swap_u64(&curl_post_lifecycle_enabled_, 0, 1) {
		return
	}
	mut file := os.open_append(curl_post_lifecycle_log_path) or { return }
	defer { file.close() }
	file.write_string('{"event":"enabled"}\n') or {}
}

const disable_curl_pipewait = os.getenv('VOX_DISABLE_CURL_PIPEWAIT') != ''
// Persist eligible completed Fetch responses through the embedder's writer.
// VOX_FETCH_DISK_CACHE_WRITES=0 keeps Fetch responses out of the disk cache.
const fetch_disk_cache_writes = os.getenv('VOX_FETCH_DISK_CACHE_WRITES') != '0'
const fetch_disk_cache_body_limit = 16 * 1024 * 1024
const trace_skipped_response_cookies = os.getenv('VOX_RESPONSE_COOKIE_DIAGNOSTICS') == '1'

@[heap]
pub struct CurlRequest {
	connection_ &CurlConnection
	// The client that started this transfer; a shared pool's transfers belong
	// to several clients.
	owner_ voidptr
	request_ &fetch.Request
	params_ &fetch.FetchParams
	pending_ &fetch.PendingResponse
	body_ &fetch.Body
	receiver_ &fetch.FetchedDataReceiver
mut:
	id_ u64
	easy_ voidptr
	headers_ voidptr
	// The network thread's transfer (curl_net_thread.h), which owns easy_
	// and headers_, and the response status it recorded with each event.
	net_ voidptr
	status_ i64
	in_multi_ bool
	sent_headers_ bool
	adblock_blocked_ bool
	finished_ bool
	stop_requested_ bool
	response_headers_ &http.HeaderList = http.HeaderList.create()
	reason_phrase_ ?string
	request_body_ []u8
	started_us_ i64
	headers_us_ i64
	lifecycle_id_ u64
	lifecycle_url_ string
	lifecycle_completed_ bool
	// Lease on the native storage holding request_, params_ and their
	// policy records; released when the transfer stops or finishes.
	storage_lease_ voidptr
	request_time_ms_ i64
	response_time_ms_ i64
	// A response the embedder may persist: its key and the body received so
	// far, in malloc storage so no arena retains it after the transfer.
	cache_key_ string
	cache_body_ &u8 = unsafe { nil }
	cache_body_len_ int
	cache_body_cap_ int
}

pub fn (mut connection CurlConnection) fetch_host() &fetch.FetchHost {
	return &fetch.FetchHost{
		perform: fn (_ &fetch.Request) !&fetch.Response { return error('Native RequestServer transport requires asynchronous Fetch') }
		perform_async_with_params: fn [mut connection] (params &fetch.FetchParams, request &fetch.Request) &fetch.PendingResponse {
			return connection.start_fetch(params, request)
		}
		preferred_languages: preferred_fetch_languages()
	}
}

// preferred_fetch_languages reports the user's configured languages for
// outbound requests. Browsers send the user's preference list; with no
// configured list the FetchHost default ('en-US') is kept so existing
// behavior is unchanged.
fn preferred_fetch_languages() []string {
	languages := browsersettings.current().languages
	if languages == '' {
		return ['en-US']
	}
	mut out := []string{}
	for entry in languages.split(',') {
		tag := entry.trim_space()
		if tag == '' || tag in out {
			continue
		}
		out << tag
	}
	if out.len == 0 {
		return ['en-US']
	}
	return out
}

pub fn (mut connection CurlConnection) start_fetch(params &fetch.FetchParams, input &fetch.Request) &fetch.PendingResponse {
	// Font and image requests can start during a temporary style/layout pass.
	// Curl retains these requests, map entries and callbacks until completion.
	entry := platform.enter_persistent()
	defer { platform.leave_persistent(entry) }
	mut request := unsafe { &fetch.Request(input) }
	pending := fetch.PendingResponse.create(mut request, none)
	// Validate at the boundary that grants network access, including callers
	// that construct a Fetch request without going through Request's bindings.
	if !http.is_method(request.method) || http.is_forbidden_method(request.method) {
		mut output := unsafe { pending }
		output.resolve(fetch.Response.network_error('Invalid or forbidden request method'))
		return pending
	}
	for header in request.header_list.headers() {
		if !http.is_header_name(header.name) || !http.is_header_value(header.value) {
			mut output := unsafe { pending }
			output.resolve(fetch.Response.network_error('Invalid request header'))
			return pending
		}
	}
	if request.current_url().scheme() !in ['http', 'https']
		|| fetch.block_bad_port(request) == .blocked {
		mut output := unsafe { pending }
		output.resolve(fetch.Response.network_error('Unsupported URL scheme or blocked port'))
		return pending
	}
	if filtered_response := request.apply_adblock() {
		mut output := unsafe { pending }
		output.resolve(filtered_response)
		return pending
	}
	if connection.closed_ {
		mut output := unsafe { pending }
		output.resolve(fetch.Response.network_error('RequestServer is currently unavailable'))
		return pending
	}
	if provider := native_response_cache_provider_ {
		if response := provider(request) {
			connection.deferred_.deferred_invoke(fn [connection, pending, request, response] () {
				mut output := unsafe { &fetch.PendingResponse(pending) }
				output.resolve(if connection.closed_ {
					fetch.Response.network_error('RequestServer is currently unavailable')
				} else { request.apply_adblock_response(response) })
			})
			return pending
		}
	}
	if connection.pooled_ {
		if mut pool := shared_curl_connection(request) {
			return pool.start_transfer(params, request, pending, voidptr(&connection))
		}
	}
	return connection.start_transfer(params, request, pending, voidptr(&connection))
}

fn (mut connection CurlConnection) start_transfer(params &fetch.FetchParams, request &fetch.Request, pending &fetch.PendingResponse, owner voidptr) &fetch.PendingResponse {
	connection.ensure_multi() or {
		mut output := unsafe { pending }
		output.resolve(fetch.Response.network_error('RequestServer is currently unavailable: ${err.msg()}'))
		return pending
	}
	body := fetch.Body.streaming()
	mut native := &CurlRequest{
		connection_: &connection
		owner_: owner
		request_: request
		params_: params
		pending_: pending
		body_: body
		receiver_: fetch.FetchedDataReceiver.create(params, body.stream())
		id_: connection.next_id_
		easy_: C.vox_curl_easy_init()
		started_us_: if curl_transfer_log_path != '' { time.now().unix_micro() } else { 0 }
		request_time_ms_: time.now().unix_milli()
	}
	connection.next_id_++
	if native.easy_ == unsafe { nil } {
		mut output := unsafe { pending }
		output.resolve(fetch.Response.network_error('Failed to initialize curl easy handle'))
		return pending
	}
	native.lease_request_storage()
	if object := request.body.body_object { native.request_body_ = object.bytes() }
	else if request.body.kind == .bytes { native.request_body_ = request.body.bytes.clone() }
	check_curl_result(C.vox_curl_setopt_pointer(native.easy_, C.CURLOPT_PRIVATE, native), C.CURLE_OK)
	check_curl_result(C.vox_curl_setopt_long(native.easy_, C.CURLOPT_NOSIGNAL, 1), C.CURLE_OK)
	check_curl_result(C.vox_curl_setopt_pointer(native.easy_, C.CURLOPT_ACCEPT_ENCODING, c''), C.CURLE_OK)
	// Fetch authorizes credentials explicitly. curl must not synthesize an
	// Authorization header from the URL regardless of the credentials mode.
	transport_url := request.current_url().serialize_without_credentials()
	if curl_post_lifecycle_log_path != '' && request.method == 'POST' {
		native.lifecycle_id_ = stdatomic.add_u64(&curl_post_lifecycle_id_, 1)
		native.lifecycle_url_ = transport_url.all_before('?').all_before('#').clone()
	}
	check_curl_result(C.vox_curl_setopt_pointer(native.easy_, C.CURLOPT_URL, transport_url.str), C.CURLE_OK)
	check_curl_result(C.vox_curl_setopt_long(native.easy_, C.CURLOPT_DISALLOW_USERNAME_IN_URL, 1), C.CURLE_OK)
	check_curl_result(C.vox_curl_setopt_long(native.easy_, C.CURLOPT_PROTOCOLS, i64(C.CURLPROTO_HTTP | C.CURLPROTO_HTTPS)), C.CURLE_OK)
	check_curl_result(C.vox_curl_setopt_long(native.easy_, C.CURLOPT_REDIR_PROTOCOLS, i64(C.CURLPROTO_HTTP | C.CURLPROTO_HTTPS)), C.CURLE_OK)
	// Match document navigation's process-local trust configuration. libcurl's
	// API does not read the curl command-line tool's CA environment variables.
	// Keep its certificate and hostname verification enabled.
	certificate_file := os.getenv('SSL_CERT_FILE')
	check_curl_result(C.vox_curl_server_trust(native.easy_, certificate_file.str), C.CURLE_OK)
	if proxy := browsersettings.proxy_override(request.current_url().serialize()) {
		check_curl_result(C.vox_curl_setopt_pointer(native.easy_, C.CURLOPT_PROXY, proxy.str), C.CURLE_OK)
		check_curl_result(C.vox_curl_setopt_pointer(native.easy_, C.CURLOPT_NOPROXY, c''), C.CURLE_OK)
	} else if proxy := os.getenv_opt('VOX_PROXY') {
		// libcurl keeps the scheme, including socks5h's remote DNS, and
		// copies this string: https://curl.se/libcurl/c/CURLOPT_PROXY.html
		check_curl_result(C.vox_curl_setopt_pointer(native.easy_, C.CURLOPT_PROXY,
			proxy.trim_space().str), C.CURLE_OK)
	}
	check_curl_result(C.vox_curl_setopt_long(native.easy_, C.CURLOPT_CONNECTTIMEOUT, 90), C.CURLE_OK)
	// Requests started together (a page's first API calls) would each open and
	// handshake a connection. Wait for one that is still connecting and
	// multiplex on it, as Chromium waits for an in-progress HTTP/2 session.
	if !disable_curl_pipewait {
		check_curl_result(C.vox_curl_setopt_long(native.easy_, C.CURLOPT_PIPEWAIT, 1), C.CURLE_OK)
	}
	check_curl_result(C.vox_curl_setopt_pointer(native.easy_, C.CURLOPT_CUSTOMREQUEST, request.method.str), C.CURLE_OK)
	check_curl_result(C.vox_curl_setopt_long(native.easy_, C.CURLOPT_FOLLOWLOCATION, 0), C.CURLE_OK)
	if request.method in ['POST', 'PUT', 'PATCH', 'DELETE'] {
		check_curl_result(C.vox_curl_setopt_long(native.easy_, C.CURLOPT_POSTFIELDSIZE, native.request_body_.len), C.CURLE_OK)
		// The network thread may still send the body after this request stops.
		body_option := if connection.net_ != unsafe { nil } { C.CURLOPT_COPYPOSTFIELDS } else { C.CURLOPT_POSTFIELDS }
		check_curl_result(C.vox_curl_setopt_pointer(native.easy_, body_option, native.request_body_.data), C.CURLE_OK)
		if !request.header_list.contains('Content-Type') { native.append_curl_header('Content-Type:') }
	} else if request.method == 'HEAD' {
		check_curl_result(C.vox_curl_setopt_long(native.easy_, C.CURLOPT_NOBODY, 1), C.CURLE_OK)
	}
	for header in request.header_list.headers() {
		native.append_curl_header(if header.value == '' { '${header.name};' } else { '${header.name}: ${header.value}' })
	}
	if request.includes_credentials() {
		cookie := browsercookies.request_header(request.current_url().serialize(), request.serialize_origin(),
			request.mode == .navigate && !request.target_is_nested_navigable, request.method)
		if cookie != '' { native.append_curl_header('Cookie: ${cookie}') }
	}
	if native.headers_ != unsafe { nil } {
		check_curl_result(C.vox_curl_setopt_pointer(native.easy_, C.CURLOPT_HTTPHEADER, native.headers_), C.CURLE_OK)
	}
	// A proxy's CONNECT response describes the tunnel, not the origin.
	check_curl_result(C.vox_curl_setopt_long(native.easy_, C.CURLOPT_SUPPRESS_CONNECT_HEADERS, 1), C.CURLE_OK)
	check_curl_result(C.vox_curl_setopt_write(native.easy_, C.CURLOPT_HEADERFUNCTION, curl_header_received), C.CURLE_OK)
	check_curl_result(C.vox_curl_setopt_pointer(native.easy_, C.CURLOPT_HEADERDATA, native), C.CURLE_OK)
	check_curl_result(C.vox_curl_setopt_write(native.easy_, C.CURLOPT_WRITEFUNCTION, curl_data_received), C.CURLE_OK)
	check_curl_result(C.vox_curl_setopt_pointer(native.easy_, C.CURLOPT_WRITEDATA, native), C.CURLE_OK)
	$if macos {
		if connection.net_ != unsafe { nil } {
			native.net_ = C.vox_net_transfer_create(connection.net_, native.easy_, native.headers_, native)
			native.headers_ = unsafe { nil }
		}
	}
	connection.requests_[native.id_] = native
	stdatomic.add_u64(&curl_transfers_in_flight_, 1)
	if native.lifecycle_id_ != 0 { native.log_post_lifecycle(.queued, -1) }
	handle := native.request_handle()
	native.receiver_.set_network_request(handle)
	mut controller := params.controller
	controller.set_pending_network_request(handle)
	// RequestClient::start_request crosses IPC before RequestServer adds the
	// handle. Preserve that asynchronous boundary in this in-process adapter,
	// including redirects started from a curl header callback.
	mut plugin := connection.deferred_
	plugin.deferred_invoke(fn [mut native] () {
		if native.finished_ || native.stop_requested_ { return }
		if native.net_ != unsafe { nil } {
			$if macos { C.vox_net_transfer_add(native.net_) }
		} else {
			check_curl_result(C.vox_curl_multi_add_handle(native.connection_.multi_, native.easy_), C.CURLM_OK)
		}
		native.in_multi_ = true
		if native.lifecycle_id_ != 0 { native.log_post_lifecycle(.started, -1) }
	})
	return pending
}

fn (mut request CurlRequest) append_curl_header(value string) {
	request.headers_ = C.vox_curl_slist_append(request.headers_, value.str)
	assert request.headers_ != unsafe { nil }
}

fn (request &CurlRequest) request_handle() fetch.RequestServerRequest {
	return fetch.RequestServerRequest{
		request_id: request.id_
		stop: fn [request] () { mut native := unsafe { &CurlRequest(request) }; native.stop() }
		set_body_delivery_paused: fn [request] (paused bool) {
			if request.finished_ { return }
			if request.net_ != unsafe { nil } {
				$if macos { C.vox_net_transfer_pause(request.net_, if paused { 1 } else { 0 }) }
				return
			}
			check_curl_result(C.vox_curl_easy_pause(request.easy_, if paused { C.CURLPAUSE_RECV } else { C.CURLPAUSE_CONT }), C.CURLE_OK)
		}
		resume_body_delivery: fn [request] () {
			if request.finished_ { return }
			if request.net_ != unsafe { nil } {
				$if macos { C.vox_net_transfer_pause(request.net_, 0) }
				return
			}
			check_curl_result(C.vox_curl_easy_pause(request.easy_, C.CURLPAUSE_CONT), C.CURLE_OK)
		}
	}
}

fn curl_header_received(buffer voidptr, size uint, count uint, owner voidptr) uint {
	entry := platform.enter_persistent()
	defer { platform.leave_persistent(entry) }
	mut request := unsafe { &CurlRequest(owner) }
	length := size * count
	// Libcurl owns the length-delimited line until the callback returns.
	line := if length == 0 { '' } else { unsafe { tos(&u8(buffer), int(length)) } }
	if !request.handle_header_line(line) { return 0 }
	return length
}

// One response header line; false aborts the transfer. The line is borrowed.
fn (mut request CurlRequest) handle_header_line(line string) bool {
	if line.starts_with('HTTP/') {
		// An informational response has its own header block. Its fields must
		// not become response-header conditions on the final response.
		request.response_headers_ = http.HeaderList.create()
		request.reason_phrase_ = none
		first := line.index(' ') or { return true }
		if second := line.index_after(' ', first + 1) {
			reason := copy_curl_header_field(line, second + 1, line.len)
			if reason != '' {
				// TextCodec's exact ISO-8859-1 decoder maps every byte to that
				// code point; Encoding's web label would instead select CP1252.
				request.reason_phrase_ = reason.bytes().map(rune(it)).string()
				return true
			}
		}
		return true
	}
	if line.trim_space() == '' && request.curl_status() >= 200 {
		if !request.transfer_headers_to_client_if_needed() { return false }
	}
	if colon := line.index(':') {
		request.response_headers_.append(http.Header{
			name: copy_curl_header_field(line, 0, colon)
			value: copy_curl_header_field(line, colon + 1, line.len)
		})
	}
	return true
}

fn copy_curl_header_field(line string, start int, end int) string {
	field := unsafe { tos(line.str + start, end - start) }
	left, right := field.trim_indexes('\n\r\t ')
	if left == right { return '' }
	return unsafe { tos(field.str + left, right - left) }.clone()
}

fn curl_data_received(buffer voidptr, size uint, count uint, owner voidptr) uint {
	entry := platform.enter_persistent()
	defer { platform.leave_persistent(entry) }
	mut request := unsafe { &CurlRequest(owner) }
	length := size * count
	if !request.handle_body_bytes(unsafe { &u8(buffer) }, int(length)) { return 0 }
	return length
}

// Borrowed response body bytes; false aborts the transfer.
fn (mut request CurlRequest) handle_body_bytes(buffer &u8, length int) bool {
	if !request.transfer_headers_to_client_if_needed() { return false }
	// The receiver copies the borrowed buffer into pending delivery storage
	// and any sniff/cache buffers before returning.
	bytes := unsafe { buffer.vbytes(length) }
	if request.cache_key_ != '' { request.retain_cache_body(buffer, length) }
	request.receiver_.handle_network_data(fetch.NetworkResponseData{bytes: bytes}, .ongoing)
	return true
}

// The response status: the network thread records it with each event.
fn (request &CurlRequest) curl_status() i64 {
	if request.net_ != unsafe { nil } { return request.status_ }
	return C.vox_curl_status(request.easy_)
}

fn (mut request CurlRequest) retain_cache_body(data &u8, length int) {
	needed := request.cache_body_len_ + length
	if needed > fetch_disk_cache_body_limit {
		request.drop_cache_body()
		return
	}
	if needed > request.cache_body_cap_ {
		mut capacity := if request.cache_body_cap_ == 0 { 64 * 1024 } else { request.cache_body_cap_ * 2 }
		for capacity < needed { capacity *= 2 }
		grown := unsafe { &u8(C.realloc(request.cache_body_, uint(capacity))) }
		if grown == unsafe { nil } {
			request.drop_cache_body()
			return
		}
		request.cache_body_ = grown
		request.cache_body_cap_ = capacity
	}
	unsafe { vmemcpy(request.cache_body_ + request.cache_body_len_, data, length) }
	request.cache_body_len_ = needed
}

fn (mut request CurlRequest) drop_cache_body() {
	request.cache_key_ = ''
	if request.cache_body_ != unsafe { nil } { unsafe { C.free(request.cache_body_) } }
	request.cache_body_ = unsafe { nil }
	request.cache_body_len_ = 0
	request.cache_body_cap_ = 0
}

// Hand a complete body to the embedder's writer, then release it.
fn (mut request CurlRequest) store_cached_response() {
	key := request.cache_key_
	if key == '' { return }
	if writer := native_response_cache_writer_ {
		if request.cache_body_len_ > 0 {
			body := unsafe { request.cache_body_.vbytes(request.cache_body_len_) }
			writer.store(key, request.request_, u16(request.curl_status()),
				request.response_headers_, body, request.request_time_ms_, request.response_time_ms_)
		}
	}
	request.drop_cache_body()
}

fn (mut request CurlRequest) transfer_headers_to_client_if_needed() bool {
	if request.sent_headers_ { return !request.adblock_blocked_ }
	request.sent_headers_ = true
	if curl_transfer_log_path != '' { request.headers_us_ = time.now().unix_micro() }
	request.response_time_ms_ = time.now().unix_milli()
	mut response := fetch.Response.create()
	response.status = u16(request.curl_status())
	response.status_message = request.reason_phrase_ or { '' }
	response.header_list = request.response_headers_
	response.url_list = request.request_.url_list.clone()
	response.body = request.body_
	filtered := request.request_.apply_adblock_response(response)
	if filtered.is_network_error() {
		request.adblock_blocked_ = true
		request.pending_.resolve(filtered)
		return false
	}
	if request.request_.includes_credentials() {
		// HeaderList retains repeated Set-Cookie fields, including redirects.
		values := if browsercookies.direct_response_cookie_work {
			request.response_headers_.response_cookie_values()
		} else {
			request.response_headers_.headers().filter(it.name.to_lower() == 'set-cookie').map(it.value)
		}
		if values.len != 0 || !browsercookies.direct_response_cookie_work {
			browsercookies.store_response_cookies(request.request_.current_url().serialize(),
				request.request_.serialize_origin(), request.request_.mode == .navigate
					&& !request.request_.target_is_nested_navigable, request.request_.method, values)
		} else if trace_skipped_response_cookies {
			eprintln('Vox response cookies: no fields')
		}
	}
	if fetch_disk_cache_writes && request.request_.method == 'GET' {
		if writer := native_response_cache_writer_ {
			if key := writer.key(request.request_, response.status, request.response_headers_,
				request.request_time_ms_, request.response_time_ms_) {
				request.cache_key_ = key
			}
		}
	}
	response.set_request_server_request(request.request_handle())
	request.receiver_.set_response(response)
	request.receiver_.set_body(request.body_)
	request.pending_.resolve(response)
	return true
}

// The completed transfer's status, protocol and phase times in microseconds.
fn (request &CurlRequest) transfer_times() C.VoxNetTimes {
	if request.net_ != unsafe { nil } {
		$if macos { return *C.vox_net_transfer_times(request.net_) }
	}
	easy := request.easy_
	return C.VoxNetTimes{
		status:        C.vox_curl_status(easy)
		version:       C.vox_curl_version(easy)
		connects:      C.vox_curl_num_connects(easy)
		queue:         C.vox_curl_queue_time(easy)
		lookup:        C.vox_curl_time(easy, C.CURLINFO_NAMELOOKUP_TIME_T)
		connect:       C.vox_curl_time(easy, C.CURLINFO_CONNECT_TIME_T)
		secure:        C.vox_curl_time(easy, C.CURLINFO_APPCONNECT_TIME_T)
		pretransfer:   C.vox_curl_time(easy, C.CURLINFO_PRETRANSFER_TIME_T)
		starttransfer: C.vox_curl_time(easy, C.CURLINFO_STARTTRANSFER_TIME_T)
		total:         C.vox_curl_time(easy, C.CURLINFO_TOTAL_TIME_T)
	}
}

fn (request &CurlRequest) acquire_timing_info() fetch.RequestTimingInfo {
	times := request.transfer_times()
	return fetch.RequestTimingInfo{
		domain_lookup_start_microseconds: times.queue
		domain_lookup_end_microseconds: times.lookup
		connect_start_microseconds: times.lookup
		connect_end_microseconds: if times.secure != 0 { times.secure } else { times.connect }
		secure_connect_start_microseconds: if times.secure != 0 { times.connect } else { 0 }
		request_start_microseconds: times.pretransfer
		response_start_microseconds: times.starttransfer
		http_version_alpn_identifier: match times.version {
			C.CURL_HTTP_VERSION_1_0 { 'http/1.0' }
			C.CURL_HTTP_VERSION_1_1 { 'http/1.1' }
			C.CURL_HTTP_VERSION_2_0 { 'h2' }
			C.CURL_HTTP_VERSION_3 { 'h3' }
			else { '' }
		}
	}
}

fn (request &CurlRequest) log_transfer(result int) {
	mut file := os.open_append(curl_transfer_log_path) or { return }
	defer { file.close() }
	address := request.request_.current_url().serialize().replace('\\', '\\\\').replace('"', '\\"')
	times := request.transfer_times()
	transfer_thread := if request.net_ != unsafe { nil } { 'network' } else { 'main' }
	file.writeln('{"url":"${address}","method":"${request.request_.method}","pool":"${ptr_str(request.connection_)}","owner":"${ptr_str(request.owner_)}","thread":"${transfer_thread}","result":${result},"status":${times.status},"version":${times.version},"connects":${times.connects},"started_us":${request.started_us_},"headers_us":${request.headers_us_},"finished_us":${time.now().unix_micro()},"queue_us":${times.queue},"connect_us":${times.connect},"tls_us":${times.secure},"pretransfer_us":${times.pretransfer},"first_byte_us":${times.starttransfer},"total_us":${times.total}}') or {}
}

fn (request &CurlRequest) log_post_lifecycle(event CurlPostLifecycleEvent, result int) {
	scratch := platform.begin_thread_scratch('curl POST lifecycle receipt')
	defer { scratch.finish() }
	mut file := os.open_append(curl_post_lifecycle_log_path) or { return }
	defer { file.close() }
	address := request.lifecycle_url_.replace('\\', '\\\\').replace('"', '\\"')
	at_us := time.now().unix_micro()
	status := int(request.curl_status())
	file.write_string('{"id":${request.lifecycle_id_},"url":"${address}","event":"${event}","at_us":${at_us},"status":${status},"curl_result":${result}}\n') or {}
}

fn (mut request CurlRequest) notify_fetch_complete(result int) {
	if request.finished_ { return }
	if curl_transfer_log_path != '' { request.log_transfer(result) }
	if request.lifecycle_id_ != 0 && !request.stop_requested_ && !request.lifecycle_completed_ {
		request.lifecycle_completed_ = true
		request.log_post_lifecycle(.completed, result)
	}
	if request.adblock_blocked_ { request.stop(); return }
	if result == C.CURLE_OK {
		if !request.transfer_headers_to_client_if_needed() { request.stop(); return }
		mut timing := request.params_.timing_info
		timing.update_final_timings(request.acquire_timing_info(), request.params_.cross_origin_isolated)
		request.receiver_.handle_network_data(fetch.NetworkResponseData.from_bytes([]), .complete)
		request.store_cached_response()
	} else {
		description := curl_network_error_description(result)
		mut stream := request.body_.stream()
		if stream.is_readable() { stream.error('TypeError: Load failed: ${description}') }
		if !request.pending_.is_resolved() { request.pending_.resolve(fetch.Response.network_error('Load failed: ${description}')) }
	}
	request.stop()
}

pub fn (mut request CurlRequest) stop() {
	entry := platform.enter_persistent()
	defer { platform.leave_persistent(entry) }
	if request.finished_ || request.stop_requested_ { return }
	request.stop_requested_ = true
	// LibRequests::stop sends IPC; the server never removes its easy handle
	// recursively from a libcurl body callback. Defer the same server boundary.
	if request.connection_.in_curl_call_ {
		mut plugin := request.connection_.deferred_
		plugin.deferred_invoke(fn [mut request] () { request.free_curl_structs() })
		return
	}
	request.free_curl_structs()
}

// Only the arena's originating (main) thread may take or drop leases.
fn (mut request CurlRequest) lease_request_storage() {
	if !platform.is_main_thread() { return }
	storage := fetch.request_client_storage(request.request_)
	if storage == unsafe { nil } { return }
	mut owner := unsafe { &platform.RetainedArena(storage) }
	owner.retain()
	request.storage_lease_ = storage
}

fn (mut request CurlRequest) release_request_storage() {
	storage := request.storage_lease_
	if storage == unsafe { nil } { return }
	request.storage_lease_ = unsafe { nil }
	mut owner := unsafe { &platform.RetainedArena(storage) }
	owner.release()
}

fn (mut request CurlRequest) free_curl_structs() {
	if request.finished_ { return }
	request.finished_ = true
	if request.lifecycle_id_ != 0 && !request.lifecycle_completed_ {
		request.log_post_lifecycle(.cancelled, -1)
	}
	request.receiver_.stop_caching_incomplete_response()
	request.drop_cache_body()
	if request.net_ != unsafe { nil } {
		// The network thread removes and frees the handle and header list.
		$if macos { C.vox_net_transfer_remove(request.net_) }
		request.net_ = unsafe { nil }
		request.easy_ = unsafe { nil }
		request.in_multi_ = false
	} else if request.in_multi_ {
		check_curl_result(C.vox_curl_multi_remove_handle(request.connection_.multi_, request.easy_), C.CURLM_OK)
		request.in_multi_ = false
	}
	if request.easy_ != unsafe { nil } { C.vox_curl_easy_cleanup(request.easy_) }
	request.easy_ = unsafe { nil }
	if request.headers_ != unsafe { nil } { C.vox_curl_slist_free_all(request.headers_); request.headers_ = unsafe { nil } }
	mut owner := unsafe { &CurlConnection(request.connection_) }
	if request.id_ in owner.requests_ {
		owner.requests_.delete(request.id_)
		stdatomic.sub_u64(&curl_transfers_in_flight_, 1)
	}
	// Drop the storage lease last: releasing it can free the request records.
	request.release_request_storage()
}

// CURL.cpp: curl_code_to_network_error; LibRequests/NetworkError.h text.
fn curl_network_error_description(code int) string {
	return match code {
		C.CURLE_COULDNT_RESOLVE_PROXY { 'Unable to resolve proxy' }
		C.CURLE_COULDNT_RESOLVE_HOST { 'Unable to resolve host' }
		C.CURLE_COULDNT_CONNECT { 'Unable to connect' }
		C.CURLE_OPERATION_TIMEDOUT { 'Timeout reached' }
		C.CURLE_TOO_MANY_REDIRECTS { 'Too many redirects' }
		C.CURLE_SSL_CONNECT_ERROR { 'SSL handshake failed' }
		C.CURLE_PEER_FAILED_VERIFICATION { 'SSL verification failed' }
		C.CURLE_URL_MALFORMAT { 'The URL is not formatted properly' }
		C.CURLE_PARTIAL_FILE { 'Connection was closed before entire response was received' }
		C.CURLE_BAD_CONTENT_ENCODING { 'Response could not be decoded with its Content-Encoding' }
		else { 'An unexpected network error occurred' }
	}
}
