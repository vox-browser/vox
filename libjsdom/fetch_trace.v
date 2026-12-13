// SPDX-License-Identifier: BSD-2-Clause
@[has_globals]
module libjsdom

import fetch
import libjs
import os
import platform
import sync.stdatomic
import time
import url

const document_fetch_trace_path = os.getenv('VOX_LIBJS_FETCH_TRACE')

__global document_fetch_trace_enabled_ u64
__global document_fetch_trace_id_ u64
__global document_fetch_promise_trace_id_ u64

enum DocumentFetchTraceEvent {
	called
	target
	request_rejected
	aborted
	dispatched
	network_error
	response
	body_called
	body_unusable
	body_stream_error
	body_conversion_error
	body_converted
}

fn initialize_document_fetch_trace() {
	if document_fetch_trace_path == '' || !stdatomic.compare_and_swap_u64(&document_fetch_trace_enabled_, 0, 1) {
		return
	}
	mut file := os.open_append(document_fetch_trace_path) or { return }
	defer { file.close() }
	file.write_string('{"event":"enabled"}\n') or {}
}

fn trace_document_fetch_target(id u64, address string, base_address string) {
	scratch := platform.begin_thread_scratch('LibJS Fetch trace URL')
	defer { scratch.finish() }
	base := url.parse(base_address) or { return }
	target := url.parse_with_base(address, &base) or { return }
	if target.scheme !in ['http', 'https'] { return }
	trace_document_fetch(id, .target, target.origin().serialize() + target.serialize_path(), 0)
}

fn trace_document_fetch(id u64, event DocumentFetchTraceEvent, address string, status u16) {
	write_document_fetch_trace(id, event, address, status, '', 0)
}

struct DocumentFetchBodyTrace {
	fetch_id u64
	method string
	promise_id u32
}

fn begin_document_fetch_body_trace(mut vm libjs.VM, capability &libjs.JSPromiseCapability, id u64, method string) DocumentFetchBodyTrace {
	if id == 0 { return DocumentFetchBodyTrace{} }
	mut promise_id := allocate_document_fetch_promise_id()
	if promise_id != 0 && capability.tag_promise_reactions(promise_id) {
		vm.host_trace_promise_reaction = trace_document_fetch_promise_reaction
		vm.host_trace_promise_rejection = trace_document_fetch_promise_rejection
		vm.host_link_traced_promise = trace_document_fetch_promise_link
	} else {
		promise_id = 0
	}
	return DocumentFetchBodyTrace{fetch_id: id, method: method, promise_id: promise_id}
}

fn allocate_document_fetch_promise_id() u32 {
	serial := stdatomic.add_u64(&document_fetch_promise_trace_id_, 1)
	return if serial <= u64(max_u32) { u32(serial) } else { u32(0) }
}

fn (trace DocumentFetchBodyTrace) emit(event DocumentFetchTraceEvent) {
	write_document_fetch_trace(trace.fetch_id, event, '', 0, trace.method, trace.promise_id)
}

fn trace_document_fetch_promise_reaction(promise_id u32, job_id u64, rejected bool, phase libjs.PromiseReactionTracePhase) {
	scratch := platform.begin_thread_scratch('LibJS Fetch reaction trace receipt')
	defer { scratch.finish() }
	mut file := os.open_append(document_fetch_trace_path) or { return }
	defer { file.close() }
	at_us := time.now().unix_micro()
	event := match phase {
		.settled { 'promise_settled' }
		.async_suspended, .async_resumed { phase.str() }
		else { 'reaction_${phase}' }
	}
	file.write_string('{"event":"${event}","promise_id":${promise_id},"job_id":${job_id},"rejected":${rejected},"at_us":${at_us}}\n') or {}
}

fn trace_document_fetch_promise_link(parent u32, kind libjs.PromiseTraceLink) u32 {
	id := allocate_document_fetch_promise_id()
	if id == 0 { return 0 }
	scratch := platform.begin_thread_scratch('LibJS Fetch promise link receipt')
	defer { scratch.finish() }
	mut file := os.open_append(document_fetch_trace_path) or { return 0 }
	defer { file.close() }
	at_us := time.now().unix_micro()
	file.write_string('{"event":"promise_link","promise_id":${id},"parent_promise_id":${parent},"link_kind":"${kind}","at_us":${at_us}}\n') or { return 0 }
	return id
}

fn trace_document_fetch_promise_rejection(promise_id u32, rejection libjs.PromiseTraceRejection) {
	scratch := platform.begin_thread_scratch('LibJS Fetch promise rejection receipt')
	defer { scratch.finish() }
	mut file := os.open_append(document_fetch_trace_path) or { return }
	defer { file.close() }
	at_us := time.now().unix_micro()
	error_site := promise_rejection_script_location(rejection.error_source)
	rejection_site := promise_rejection_script_location(rejection.rejection_source)
	file.write_string('{"event":"promise_rejection","promise_id":${promise_id},"reason_kind":"${rejection.kind}","error_site":${error_site},"rejection_site":${rejection_site},"at_us":${at_us}}\n') or {}
}

fn promise_rejection_script_location(source ?libjs.PromiseTraceSource) string {
	location := source or { return 'null' }
	address := url.parse(location.filename.str()) or { return 'null' }
	if address.scheme !in ['http', 'https'] { return 'null' }
	script := address.serialize_path().all_after_last('/')
	if script.len > 160 || (!script.ends_with('.js') && !script.ends_with('.mjs')) { return 'null' }
	for character in script {
		if !((character >= `0` && character <= `9`) || (character >= `a` && character <= `z`)
			|| (character >= `A` && character <= `Z`) || character in [`-`, `_`, `.`]) { return 'null' }
	}
	return '{"script":"${script}","line":${location.line},"column":${location.column}}'
}

fn (mut host Host) wrap_traced_fetch_response(native &fetch.ResponseObject, trace_id u64) libjs.Value {
	if trace_id != 0 { host.fetch_response_trace_ids[voidptr(native)] = trace_id }
	return host.wrap_response(native, none)
}

fn (host &Host) fetch_response_trace_id(native &fetch.ResponseObject) u64 {
	return if document_fetch_trace_path == '' { u64(0) } else { host.fetch_response_trace_ids[voidptr(native)] }
}

fn write_document_fetch_trace(id u64, event DocumentFetchTraceEvent, address string, status u16, body_method string, promise_id u32) {
	if id == 0 { return }
	scratch := platform.begin_thread_scratch('LibJS Fetch trace receipt')
	defer { scratch.finish() }
	mut file := os.open_append(document_fetch_trace_path) or { return }
	defer { file.close() }
	safe_url := address.replace('\\', '\\\\').replace('"', '\\"')
	at_us := time.now().unix_micro()
	file.write_string('{"id":${id},"event":"${event}","url":"${safe_url}","status":${status},"at_us":${at_us},"body_method":"${body_method}","promise_id":${promise_id}}\n') or {}
}
