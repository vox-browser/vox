// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause
// Fetch/Fetching/Fetching.cpp: fetch_response_handover, response stream and EOF steps.
module fetch

import highresolutiontime
import mimesniff
import platform
import streams

@[heap]
struct FetchBodyAccumulator {
mut:
	bytes []u8
	storage &platform.Arena = unsafe { nil }
}

fn (mut accumulator FetchBodyAccumulator) append(mut controller FetchController, bytes []u8) {
	if controller.state() != .ongoing { return }
	$if prealloc {
		promote := accumulator.storage == unsafe { nil }
			&& accumulator.bytes.len + bytes.len >= 16 * 1024
			&& platform.arena_thread_is_current()
		if promote {
			accumulator.storage = platform.new_arena('fetch response aggregation')
			controller.body_accumulator_ = accumulator
		}
		if accumulator.storage != unsafe { nil } {
			entry := accumulator.storage.enter()
			if promote { accumulator.bytes = accumulator.bytes.clone() }
			accumulator.bytes << bytes
			accumulator.storage.leave(entry)
			return
		}
	}
	accumulator.bytes << bytes
}

fn (mut accumulator FetchBodyAccumulator) take_bytes(mut controller FetchController) []u8 {
	// The completion task can outlive this read. Only its final payload
	// needs the caller's lifetime.
	bytes := if accumulator.storage == unsafe { nil } {
		accumulator.bytes
	} else {
		accumulator.bytes[..accumulator.bytes.len].clone()
	}
	accumulator.discard(mut controller)
	return bytes
}

fn (mut accumulator FetchBodyAccumulator) discard(mut controller FetchController) {
	accumulator.bytes = []
	if accumulator.storage != unsafe { nil } {
		controller.body_accumulator_ = unsafe { nil }
		accumulator.storage.release()
		accumulator.storage = unsafe { nil }
	}
}

fn setup_response_report_timing(params &FetchParams, response &Response) {
	unsafe_end_time := highresolutiontime.unsafe_shared_current_time()
	mut controller := params.controller
	controller.set_report_timing_steps(fn [params, response, unsafe_end_time] (global ?FetchTimingReportDestination) {
		if !is_http_or_https_scheme(params.request.url().scheme()) { return }
		mut timing := params.timing_info
		timing.end_time = unsafe_end_time
		mut cache_state := response.fetch_response_cache_state()
		mut body_info := response.fetch_response_body_info()
		if !response.fetch_response_timing_allow_passed() {
			timing = create_opaque_timing_info(timing)
			cache_state = none
		}
		mut response_status := u16(0)
		if params.request.mode != .navigate || response.fetch_response_redirect_taint() == .same_origin {
			response_status = response.status
			if mime := extract_mime_type(response.header_list) {
				body_info.content_type = mimesniff.minimise_a_supported_mime_type(&mime)
			}
		}
		if initiator := params.request.initiator_type {
			if destination := global {
				destination.fetch_mark_resource_timing(timing, params.request.url().serialize(), initiator_type_to_string(initiator), cache_state, body_info, response_status)
			}
		}
	})
}

fn response_end_of_body(params &FetchParams, response &Response) {
	setup_response_report_timing(params, response)
	mut controller := params.controller
	queue_fetch_task_for_controller(mut controller, fn [params, response] () {
		mut request := params.request
		request.done = true
		if callback := params.algorithms.input.process_response_end_of_body {
			callback(response)
		}
		if params.request.initiator_type != none {
			if global := params.reporting_global {
				if params.task_destination_global_identity == global.fetch_timing_global_identity() {
					params.controller.report_timing_with_global(global)
				}
			}
		}
	})
}

fn queue_response_body_consumed(params &FetchParams, callback ProcessResponseConsumeBody, response &Response, result BodyBytes) {
	mut controller := params.controller
	queue_fetch_task_for_controller(mut controller, fn [callback, response, result] () {
		callback(response, result)
	})
}

pub fn fetch_response_handover(params &FetchParams, response &Response) {
	mut controller := params.controller
	if params.request.is_navigation_request() {
		controller.set_full_timing_info(params.timing_info)
	}
	// Step 4 precedes stream setup. The response task runs on the owning loop,
	// after the identity transform and its flush algorithm have been installed.
	if callback := params.algorithms.input.process_response {
		queue_fetch_task_for_controller(mut controller, fn [callback, response] () {
			callback(response)
		})
	}
	internal_response := if response.is_network_error() { response } else { response.unsafe_response() }
	direct := params.algorithms.input.consume_body_directly
		&& params.algorithms.input.process_response == none
		&& params.algorithms.input.process_response_consume_body != none
	if mut body := internal_response.body {
		if !direct {
			mut transform := streams.TransformStream.construct_impl(streams.Transformer{
				transform: fn (chunk streams.Value) ![]streams.Value {
					return [chunk]
				}
				flush: fn [params, response] () ![]streams.Value {
					response_end_of_body(params, response)
					return []streams.Value{}
				}
			}, streams.QueuingStrategy{}, streams.QueuingStrategy{}) or { panic(err) }
			mut stream := body.stream()
			body.set_stream(stream.piped_through(mut transform, false, false, false, none))
		}
	} else {
		response_end_of_body(params, response)
	}
	// Retain the body consumer before asynchronous reads. stop_fetch() may
	// replace params.algorithms while an in-flight read is still completing.
	callback := params.algorithms.input.process_response_consume_body or { return }
	if mut body := internal_response.body {
		// Fully reading a response is asynchronous: pending read promises retain
		// these callbacks until the producer supplies bytes, closes, or errors.
		accumulator := &FetchBodyAccumulator{}
		has_in_memory_body := body.source_kind == .bytes
		body.read_chunks(fn [params, accumulator, has_in_memory_body] (chunk []u8) {
			// Drain the stream for its completion/error semantics, but do not
			// reconstruct bytes that the internal response already retains.
			if has_in_memory_body { return }
			mut result := unsafe { &FetchBodyAccumulator(accumulator) }
			mut controller := params.controller
			result.append(mut controller, chunk)
		}, fn [params, callback, response, internal_response, accumulator, direct] () {
			mut controller := params.controller
			mut completed := unsafe { &FetchBodyAccumulator(accumulator) }
			mut bytes := completed.take_bytes(mut controller)
			if direct { response_end_of_body(params, response) }
			if controller.state() != .ongoing {
				queue_response_body_consumed(params, callback, response, BodyBytes{ kind: .failure })
				return
			}
			if response_body := internal_response.body {
				if response_body.source_kind == .bytes { bytes = response_body.bytes() }
			}
			queue_response_body_consumed(params, callback, response, BodyBytes{ kind: .bytes, bytes: bytes })
		}, fn [params, callback, response, accumulator] (_ string) {
			mut controller := params.controller
			mut failed := unsafe { &FetchBodyAccumulator(accumulator) }
			failed.discard(mut controller)
			setup_response_report_timing(params, response)
			queue_response_body_consumed(params, callback, response, BodyBytes{ kind: .failure })
		}, true)
	} else {
		queue_response_body_consumed(params, callback, response, BodyBytes{ kind: .empty })
	}
}
