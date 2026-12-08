module fetch

import dom

__global cancelled_preload_network_calls int

fn cancelled_preload_network(_ &Request) !&Response {
	cancelled_preload_network_calls++
	return Response.create()
}

fn test_a_cancelled_preload_falls_back_to_its_own_fetch() {
	mut request := Request.create()
	request.url_list = [dom.URL{value:'https://example.test/preloaded'}]
	request.cache_mode = .no_store
	mut params := FetchParams.create(request,FetchTimingInfo.create())
	params.set_preloaded_response_candidate(PreloadedResponseCandidate{kind:.pending})
	cancelled_preload_network_calls = 0
	pending := main_fetch(params,FetchHost{perform:cancelled_preload_network})
	assert !pending.is_resolved() && cancelled_preload_network_calls == 0
	params.set_preloaded_response_candidate(PreloadedResponseCandidate{kind:.null_})
	assert pending.response()?.status == 200
	assert cancelled_preload_network_calls == 1
	params.set_preloaded_response_candidate(PreloadedResponseCandidate{kind:.null_})
	assert cancelled_preload_network_calls == 1
}

fn test_stopping_the_consumer_prevents_cancelled_preload_fallback() {
	mut request := Request.create()
	request.url_list = [dom.URL{value:'https://example.test/preloaded'}]
	mut params := FetchParams.create(request,FetchTimingInfo.create())
	params.set_preloaded_response_candidate(PreloadedResponseCandidate{kind:.pending})
	cancelled_preload_network_calls = 0
	pending := main_fetch(params,FetchHost{perform:cancelled_preload_network})
	mut controller := params.controller
	controller.stop_fetch()
	params.set_preloaded_response_candidate(PreloadedResponseCandidate{kind:.null_})
	assert !pending.is_resolved() && cancelled_preload_network_calls == 0
}
