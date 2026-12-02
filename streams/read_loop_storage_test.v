module streams

import webidl

@[heap]
struct ReadLoopStorageObservation {
mut:
	observed []u8
	successes int
	failures []webidl.Value
}

fn test_large_read_loop_owns_completed_bytes_and_releases_storage_on_close_or_error() {
	for fail in [false, true] {
		mut observations := &ReadLoopStorageObservation{}
		mut stream := ReadableStream.create(StreamRealm.create(76), UnderlyingSource{}, QueuingStrategy{})!
		mut reader := stream.get_default_reader()!
		reader.read_all_bytes_with_steps(fn [mut observations] (bytes []u8) {
			observations.observed = bytes
			observations.successes++
		}, fn [mut observations] (reason webidl.Value) {
			observations.failures << reason
		})
		first := reader.read_requests()[0]
		mut controller := stream.default_controller()!
		controller.enqueue(bytes_value([u8(1)]))!
		mut chunk := []u8{len: 32 * 1024, init: u8(42)}
		controller.enqueue(bytes_value(chunk))!
		chunk[0] = 7
		controller.enqueue(bytes_value(chunk))!
		if first is ReadLoopReadRequest {
			$if prealloc { assert first.storage != unsafe { nil } }
		} else {
			panic('missing read-loop request')
		}
		if fail {
			stream.error_value(webidl.dom_exception_value_for_record(webidl.DOMException.create_record('AbortError', 'aborted')))
			assert observations.successes == 0 && observations.failures.len == 1
		} else {
			controller.close()!
			assert observations.successes == 1 && observations.failures.len == 0
			assert observations.observed.len == 1 + 2 * chunk.len
			assert observations.observed[0] == 1
			assert observations.observed[1] == 42
			assert observations.observed[1 + chunk.len] == 7
		}
		assert reader.read_requests().len == 0
		if first is ReadLoopReadRequest {
			assert first.storage == unsafe { nil } && first.bytes.len == 0
		}
	}
}

fn test_copying_read_loop_sink_can_consume_bytes_before_their_storage_retires() {
	mut observations := &ReadLoopStorageObservation{}
	mut stream := ReadableStream.create(StreamRealm.create(77), UnderlyingSource{}, QueuingStrategy{})!
	mut reader := stream.get_default_reader()!
	reader.read_all_bytes_with_borrowed_steps(fn [mut observations] (bytes []u8) {
		observations.observed = bytes.clone()
		observations.successes++
	}, fn [mut observations] (reason webidl.Value) {
		observations.failures << reason
	})
	first := reader.read_requests()[0]
	mut controller := stream.default_controller()!
	large := []u8{len: 32 * 1024, init: u8(index % 251)}
	controller.enqueue(bytes_value(large))!
	controller.close()!
	assert observations.successes == 1 && observations.failures.len == 0
	assert observations.observed == large
	if first is ReadLoopReadRequest {
		assert first.storage == unsafe { nil } && first.bytes.len == 0
	} else {
		panic('missing read-loop request')
	}
}
