module fetch

import dom
import platform
import streams

fn test_taking_accumulated_body_transfers_its_buffer() {
	mut accumulator := FetchBodyAccumulator{bytes: 'firstsecond'.bytes()}
	address := voidptr(accumulator.bytes.data)
	mut controller := FetchController.create()
	delivery := accumulator.take_bytes(mut controller)
	assert voidptr(delivery.data) == address
	assert accumulator.bytes.len == 0
	accumulator.bytes << 'next'.bytes()
	assert delivery == 'firstsecond'.bytes()
}

fn test_large_fetch_body_keeps_only_the_completed_payload_in_retained_storage() {
	$if !prealloc { return }
	mut owner := platform.new_retained_arena('fetch response result test')
	defer { owner.release() }
	mut owner_scope := owner.enter()
	defer { owner_scope.finish() }
	chunk := []u8{len: 96 * 1024, init: 41}
	mut accumulator := &FetchBodyAccumulator{}
	mut controller := FetchController.create()
	before := owner.arena.usage().used
	for _ in 0 .. 9 {
		accumulator.append(mut controller, chunk)
	}
	growth_storage := accumulator.storage
	assert growth_storage != unsafe { nil }
	assert growth_storage.contains(accumulator.bytes.data)
	result := accumulator.take_bytes(mut controller)
	assert result.len == chunk.len * 9
	assert result.cap == result.len
	assert owner.arena.contains(result.data)
	assert result[0] == 41 && result.last() == 41
	assert growth_storage.usage().used == 0
	assert owner.arena.usage().used - before < i64(result.len + 16 * 1024)

	accumulator.append(mut controller, chunk)
	stopped_storage := accumulator.storage
	assert stopped_storage != unsafe { nil }
	controller.stop_fetch()
	assert accumulator.bytes.len == 0
	assert stopped_storage.usage().used == 0
	accumulator.append(mut controller, chunk)
	assert accumulator.storage == unsafe { nil }
	assert result[result.len - 1] == 41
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
	producer.enqueue(streams.bytes_value([]u8{len: 96 * 1024, init: 41}))!
	$if prealloc {
		assert params.controller.body_accumulator_ != unsafe { nil }
	}
	producer.error('connection failed')
	assert params.controller.body_accumulator_ == unsafe { nil }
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

fn test_stream_delivery_keeps_the_owned_chunk_while_the_receiver_accepts_more_bytes() {
	body := Body.streaming()
	mut stream := body.stream()
	mut receiver := FetchedDataReceiver.create_for_stream(stream)
	chunk := 'owned chunk'.bytes()
	receiver.enqueue_network_bytes_into_stream(chunk, false)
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

@[heap]
struct NetworkBatchObservation {
mut:
	storage &platform.Arena = unsafe { nil }
	borrowed bool
	length int
	last u8
}

fn test_large_network_batch_borrows_to_waiting_fetch_consumer() {
	$if !prealloc { return }
	mut body := Body.streaming()
	mut receiver := FetchedDataReceiver.create_for_stream(body.stream())
	receiver.delivery_task_queued_ = true
	mut observation := &NetworkBatchObservation{}
	body.read_chunks(fn [observation] (chunk []u8) {
		mut result := unsafe { &NetworkBatchObservation(observation) }
		result.borrowed = result.storage.contains(chunk.data)
		result.length = chunk.len
		result.last = chunk.last()
	}, fn () {}, fn (reason string) { panic(reason) }, true)
	mut source := []u8{len: 24 * 1024, init: 41}
	receiver.handle_network_data(NetworkResponseData{bytes: source}, .ongoing)
	storage := receiver.pending_byte_storage_
	assert storage != unsafe { nil }
	observation.storage = storage
	source[source.len - 1] = 42
	receiver.handle_network_data(NetworkResponseData{bytes: source}, .ongoing)
	source[source.len - 1] = 43
	receiver.deliver_pending_bytes()
	assert observation.borrowed
	assert observation.length == source.len * 2
	assert observation.last == 42
	assert storage.usage().used == 0
	assert receiver.pending_byte_storage_ == unsafe { nil }
}

fn test_single_large_network_batch_preserves_the_owned_queue_buffer() {
	mut stream := Body.streaming().stream()
	mut receiver := FetchedDataReceiver.create_for_stream(stream)
	receiver.delivery_task_queued_ = true
	mut source := []u8{len: 30 * 1024, init: 41}
	receiver.handle_network_data(NetworkResponseData{bytes: source}, .ongoing)
	assert receiver.pending_byte_storage_ == unsafe { nil }
	owned := receiver.pending_bytes_
	receiver.deliver_pending_bytes()
	source[0] = 42
	mut reader := stream.get_default_reader()!
	value := reader.read().result().value.bytes_
	assert voidptr(value.data) == voidptr(owned.data)
	assert value[0] == 41
}

fn test_stopped_transport_releases_pending_workspace_and_preserves_readable_bytes() {
	$if !prealloc { return }
	for stream_still_readable in [true, false] {
		body := Body.streaming()
		mut stream := body.stream()
		mut receiver := FetchedDataReceiver.create_for_stream(stream)
		receiver.delivery_task_queued_ = true
		source := []u8{len: 24 * 1024, init: 41}
		receiver.handle_network_data(NetworkResponseData{bytes: source}, .ongoing)
		receiver.handle_network_data(NetworkResponseData{bytes: source}, .ongoing)
		storage := receiver.pending_byte_storage_
		assert storage != unsafe { nil }
		if !stream_still_readable { stream.error('stopped') }
		receiver.stop_caching_incomplete_response()
		assert receiver.pending_byte_storage_ == unsafe { nil }
		assert storage.usage().used == 0
		receiver.deliver_pending_bytes()
		mut reader := stream.get_default_reader()!
		result := reader.read()
		if stream_still_readable {
			value := result.result().value.bytes_
			assert value.len == source.len * 2
			assert value[..source.len] == source
			assert value[source.len..] == source
		} else {
			assert result.state() == .rejected
		}
	}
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

fn test_pending_body_completion_keeps_consumer_after_fetch_stops() {
	for direct in [false, true] {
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
		assert state.results.len == 0

		mut controller := params.controller
		controller.stop_fetch()
		assert params.algorithms.input.process_response_consume_body == none
		producer.error('transport stopped')
		assert state.results.len == 1
		assert state.results[0].kind == .failure
	}
}
