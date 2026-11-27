module fetch

import dom
import streams
import webidl

fn test_taking_accumulated_body_transfers_its_buffer() {
	mut accumulator := FetchBodyAccumulator{bytes: 'firstsecond'.bytes()}
	address := voidptr(accumulator.bytes.data)
	delivery := accumulator.take_bytes()
	assert voidptr(delivery.data) == address
	assert accumulator.bytes.len == 0
	accumulator.bytes << 'next'.bytes()
	assert delivery == 'firstsecond'.bytes()
}

// Ladybird 9c56cf0cb8582a7311cd4957076a5e06cdde7e42.
fn test_consuming_a_buffered_opaque_response_keeps_its_public_filter() {
	state := &ResponseHandoverObservation{}
	mut params := handover_test_params(state)
	params.algorithms = FetchAlgorithms.create(FetchAlgorithmsInput{
		process_response_consume_body: fn [state] (response &Response, result BodyBytes) {
			assert response.response_type == .opaque
			assert response.body == none
			assert response.status == 0
			mut observation := unsafe { &ResponseHandoverObservation(state) }
			observation.results << result
		}
	})
	mut internal := Response.create()
	internal.set_body_bytes('buffered image bytes'.bytes())
	opaque := filtered_response(internal, .opaque)
	fetch_response_handover(params, opaque)
	assert state.results.len == 1
	assert state.results[0].bytes == 'buffered image bytes'.bytes()
	assert params.request.done
}

@[heap]
struct ResponseHandoverObservation {
mut:
	chunks []string
	results []BodyBytes
	ends int
	errors []string
}

fn handover_test_params(state &ResponseHandoverObservation) &FetchParams {
	mut request := Request.create()
	request.url_list = [dom.URL{value: 'https://example.test/streamed'}]
	request.origin = RequestOrigin{ is_client: false, origin: request.current_url().origin() }
	mut params := FetchParams.create(request, FetchTimingInfo.create())
	params.algorithms = FetchAlgorithms.create(FetchAlgorithmsInput{
		process_response_end_of_body: fn [state] (_ &Response) {
			mut observation := unsafe { &ResponseHandoverObservation(state) }
			observation.ends++
		}
	})
	return params
}

fn test_response_done_waits_for_the_identity_stream_to_reach_eof() {
	state := &ResponseHandoverObservation{}
	params := handover_test_params(state)
	mut response := Response.create()
	body := Body.streaming()
	mut producer := body.stream()
	response.body = body
	fetch_response_handover(params, response)
	assert !params.request.done
	mut consumer := response.body or { panic('missing response stream') }
	consumer.incrementally_read(fn [state] (bytes []u8) {
		mut observation := unsafe { &ResponseHandoverObservation(state) }
		observation.chunks << bytes.bytestr()
	}, fn () {}, fn [state] (reason string) {
		mut observation := unsafe { &ResponseHandoverObservation(state) }
		observation.errors << reason
	})
	producer.enqueue(streams.bytes_value('first'.bytes()))!
	assert state.chunks == ['first']
	assert !params.request.done
	assert state.ends == 0
	producer.enqueue(streams.bytes_value('second'.bytes()))!
	assert state.chunks == ['first', 'second']
	producer.close()
	assert params.request.done
	assert state.ends == 1
	assert state.errors.len == 0
}

fn test_consume_body_remains_pending_and_collects_future_chunks() {
	check_consume_body_remains_pending(false)!
	check_consume_body_remains_pending(true)!
}

fn check_consume_body_remains_pending(direct bool) ! {
	state := &ResponseHandoverObservation{}
	mut params := handover_test_params(state)
	params.algorithms = FetchAlgorithms.create(FetchAlgorithmsInput{
		consume_body_directly: direct
		process_response_consume_body: fn [state] (_ &Response, result BodyBytes) {
			mut observation := unsafe { &ResponseHandoverObservation(state) }
			observation.results << result
		}
	})
	mut response := Response.create()
	body := Body.streaming()
	mut producer := body.stream()
	response.body = body
	fetch_response_handover(params, response)
	assert (voidptr(body.stream()) == voidptr(producer)) == direct
	assert state.results.len == 0
	assert !params.request.done
	producer.enqueue(streams.bytes_value('first'.bytes()))!
	producer.enqueue(streams.bytes_value('second'.bytes()))!
	assert state.results.len == 0
	producer.close()
	assert state.results.len == 1
	assert state.results[0].kind == .bytes
	assert state.results[0].bytes == 'firstsecond'.bytes()
	assert params.request.done
	assert params.controller.full_timing_info_ == none
	params.controller.report_timing()
	assert params.timing_info.end_time > 0
}

fn test_consume_body_reports_late_stream_failure_without_a_successful_eof() {
	check_consume_body_reports_late_stream_failure(false)!
	check_consume_body_reports_late_stream_failure(true)!
}

fn check_consume_body_reports_late_stream_failure(direct bool) ! {
	state := &ResponseHandoverObservation{}
	mut params := handover_test_params(state)
	params.algorithms = FetchAlgorithms.create(FetchAlgorithmsInput{
		consume_body_directly: direct
		process_response_consume_body: fn [state] (_ &Response, result BodyBytes) {
			mut observation := unsafe { &ResponseHandoverObservation(state) }
			observation.results << result
		}
	})
	mut response := Response.create()
	body := Body.streaming()
	mut producer := body.stream()
	response.body = body
	fetch_response_handover(params, response)
	producer.enqueue(streams.bytes_value('partial'.bytes()))!
	producer.error('connection failed')
	assert state.results.len == 1
	assert state.results[0].kind == .failure
	assert !params.request.done
	assert params.controller.full_timing_info_ == none
	params.controller.report_timing()
	assert params.timing_info.end_time > 0
}

fn test_consume_body_collects_multiple_network_deliveries_and_eof() {
	state := &ResponseHandoverObservation{}
	mut params := handover_test_params(state)
	params.algorithms = FetchAlgorithms.create(FetchAlgorithmsInput{
		process_response_consume_body: fn [state] (_ &Response, result BodyBytes) {
			mut observation := unsafe { &ResponseHandoverObservation(state) }
			observation.results << result
		}
	})
	mut response := Response.create()
	body := Body.streaming()
	mut receiver := FetchedDataReceiver.create(params, body.stream())
	receiver.set_body(body)
	response.body = body
	fetch_response_handover(params, response)
	receiver.handle_network_data(NetworkResponseData.from_bytes('first'.bytes()), .ongoing)
	assert !receiver.delivery_task_queued_
	receiver.handle_network_data(NetworkResponseData.from_bytes('second'.bytes()), .ongoing)
	receiver.handle_network_data(NetworkResponseData.from_bytes([]u8{}), .complete)
	assert state.results.len == 1
	assert state.results[0].bytes == 'firstsecond'.bytes()
	assert params.request.done
}

@[heap]
struct NetworkBodyJobs {
mut:
	pending []fn ()
}

fn test_network_body_waits_for_transport_without_scheduling_empty_pulls() {
	mut jobs := &NetworkBodyJobs{}
	body := Body.streaming()
	mut stream := body.stream()
	stream.set_realm(streams.StreamRealm.create_with_promise_context(webidl.PromiseContext{
		realm_id: 17
		job_scheduler: fn [mut jobs] (job fn ()) { jobs.pending << job }
	}))
	mut receiver := FetchedDataReceiver.create(FetchParams.create(Request.create(),
		FetchTimingInfo.create()), stream)
	receiver.set_body(body)
	mut reader := stream.get_default_reader() or { panic(err) }
	for byte in [u8(17), 31, 49] {
		read := reader.read()
		assert read.state() == .pending
		assert jobs.pending.len == if keep_network_no_op_pull { 1 } else { 0 }
		receiver.handle_network_data(NetworkResponseData{bytes: [byte]}, .ongoing)
		assert read.result().value.bytes_ == [byte]
		for jobs.pending.len > 0 {
			job := jobs.pending[0]
			jobs.pending.delete(0)
			job()
		}
	}
	end := reader.read()
	assert end.state() == .pending
	receiver.handle_network_data(NetworkResponseData{}, .complete)
	assert end.result().done
	assert stream.state() == .closed
}

fn test_stream_delivery_keeps_the_owned_chunk_while_the_receiver_accepts_more_bytes() {
	body := Body.streaming()
	mut stream := body.stream()
	mut receiver := FetchedDataReceiver.create_for_stream(stream)
	chunk := 'owned chunk'.bytes()
	receiver.enqueue_owned_bytes_into_stream(chunk)
	receiver.handle_network_data(NetworkResponseData.from_bytes('next'.bytes()), .ongoing)
	receiver.handle_network_data(NetworkResponseData.from_bytes([]u8{}), .complete)

	mut reader := stream.get_default_reader()!
	first := reader.read().result().value.bytes_
	assert first == chunk
	assert voidptr(first.data) == voidptr(chunk.data)
	assert reader.read().result().value.bytes_ == 'next'.bytes()
	assert reader.read().result().done
}

fn test_pending_network_batch_transfers_its_owned_buffer_to_the_stream() {
	body := Body.streaming()
	mut stream := body.stream()
	mut receiver := FetchedDataReceiver.create_for_stream(stream)
	// A queued delivery can accumulate more than one borrowed callback buffer.
	receiver.delivery_task_queued_ = true
	mut borrowed := [u8(`a`), `b`, `c`]
	receiver.handle_network_data(NetworkResponseData{bytes: borrowed}, .ongoing)
	borrowed[0] = `d`
	receiver.handle_network_data(NetworkResponseData{bytes: borrowed}, .ongoing)
	owned := receiver.pending_bytes_
	receiver.deliver_pending_bytes()
	assert receiver.pending_bytes_.len == 0
	borrowed[0] = `e`
	receiver.handle_network_data(NetworkResponseData{bytes: borrowed}, .ongoing)
	receiver.handle_network_data(NetworkResponseData{}, .complete)

	mut reader := stream.get_default_reader()!
	first := reader.read().result().value.bytes_
	assert first == 'abcdbc'.bytes()
	assert voidptr(first.data) == voidptr(owned.data)
	assert reader.read().result().value.bytes_ == 'ebc'.bytes()
	assert reader.read().result().done
}

fn test_consume_body_collects_network_bytes_and_eof_buffered_before_handover() {
	state := &ResponseHandoverObservation{}
	mut params := handover_test_params(state)
	params.algorithms = FetchAlgorithms.create(FetchAlgorithmsInput{
		process_response_consume_body: fn [state] (_ &Response, result BodyBytes) {
			mut observation := unsafe { &ResponseHandoverObservation(state) }
			observation.results << result
		}
	})
	mut response := Response.create()
	body := Body.streaming()
	mut receiver := FetchedDataReceiver.create(params, body.stream())
	receiver.set_body(body)
	response.body = body
	receiver.handle_network_data(NetworkResponseData.from_bytes('first'.bytes()), .ongoing)
	receiver.handle_network_data(NetworkResponseData.from_bytes('second'.bytes()), .ongoing)
	receiver.handle_network_data(NetworkResponseData.from_bytes([]u8{}), .complete)
	fetch_response_handover(params, response)
	assert state.results.len == 1
	assert state.results[0].bytes == 'firstsecond'.bytes()
	assert params.request.done
}

fn test_consumed_response_survives_reuse_of_the_network_callback_buffer() {
	state := &ResponseHandoverObservation{}
	mut params := handover_test_params(state)
	params.algorithms = FetchAlgorithms.create(FetchAlgorithmsInput{
		process_response_consume_body: fn [state] (_ &Response, result BodyBytes) {
			mut observation := unsafe { &ResponseHandoverObservation(state) }
			observation.results << result
		}
	})
	mut response := Response.create()
	body := Body.streaming()
	mut receiver := FetchedDataReceiver.create_for_stream(body.stream())
	receiver.set_body(body)
	response.body = body
	fetch_response_handover(params, response)
	mut buffer := [u8(`a`), `b`, `c`]
	receiver.handle_network_data(NetworkResponseData{bytes: buffer}, .ongoing)
	buffer[0] = `d`
	receiver.handle_network_data(NetworkResponseData{bytes: buffer}, .ongoing)
	buffer[1] = `z`
	assert state.results.len == 0
	receiver.handle_network_data(NetworkResponseData{}, .complete)
	assert state.results.len == 1
	assert state.results[0].kind == .bytes
	assert state.results[0].bytes == 'abcdbc'.bytes()
}
