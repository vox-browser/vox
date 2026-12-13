module fetch

import dom

__global preload_stop_deliveries int

fn stopped_preload_delivery(_ &Response) { preload_stop_deliveries++ }

fn test_stopping_a_preload_wait_drops_ownership_and_never_delivers_late_bytes() {
	for state in [FetchControllerState.stopped, .aborted, .terminated] {
		mut request := Request.create()
		request.url_list = [dom.URL{value:'https://example.test/preloaded'}]
		mut params := FetchParams.create(request, FetchTimingInfo.create())
		params.set_preloaded_response_candidate(PreloadedResponseCandidate{kind:.pending})
		mut pending := main_fetch(params, FetchHost{perform:stopped_preload_unused_host})
		preload_stop_deliveries = 0
		pending.when_loaded(stopped_preload_delivery)
		mut controller := params.controller
		match state {
			.stopped { controller.stop_fetch() }
			.aborted { controller.abort('cancelled') }
			.terminated { controller.terminate() }
			else {}
		}
		assert controller.pending_preloaded_response() == none
		assert request.pending_responses.len == 0
		params.set_preloaded_response_candidate(PreloadedResponseCandidate{kind:.response,response:Response.create()})
		assert preload_stop_deliveries == 0
		assert !pending.is_resolved()
	}
}

fn test_a_stopped_fetch_cannot_begin_another_preload_wait() {
	mut request := Request.create()
	request.url_list = [dom.URL{value:'https://example.test/preloaded'}]
	mut params := FetchParams.create(request, FetchTimingInfo.create())
	params.set_preloaded_response_candidate(PreloadedResponseCandidate{kind:.pending})
	mut controller := params.controller
	controller.stop_fetch()
	pending := main_fetch(params, FetchHost{perform:stopped_preload_unused_host})
	assert !pending.is_resolved()
	assert controller.pending_preloaded_response() == none
	assert request.pending_responses.len == 0
}

fn stopped_preload_unused_host(_ &Request) !&Response {
	assert false, 'a stopped preload must not start a network request'
	return Response.create()
}
