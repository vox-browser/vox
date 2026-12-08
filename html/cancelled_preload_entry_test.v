module html

import dom

__global cancelled_entry_callbacks int

fn receive_cancelled_entry(response ?LinkResourceResponse) {
	assert response == none
	cancelled_entry_callbacks++
}

fn test_cancelled_preload_notifies_its_waiter_once_and_discards_late_bytes() {
	mut entry := &PreloadEntry{on_response_available:receive_cancelled_entry}
	cancelled_entry_callbacks = 0
	entry.cancel()
	entry.cancel()
	entry.set_response(LinkResourceResponse{status:200})
	assert cancelled_entry_callbacks == 1
	assert entry.response == none
	assert entry.on_response_available == none
}

fn test_a_later_consumer_ignores_a_cancelled_preload() {
	document := dom.Document.create(dom.URL{value:'https://example.test/'})
	url := dom.URL{value:'https://example.test/asset'}
	request := create_potential_cors_request(url,RequestDestination.script,.anonymous,.no)
	mut entry := &PreloadEntry{}
	store_preloaded_resource(document,create_a_preload_key(request),entry)
	entry.cancel()
	assert !consume_a_preloaded_resource(document,url,.script,.cors,.same_origin,'',receive_cancelled_entry)
	assert document.preloaded_resource_entry_count() == 0
}

fn test_a_completed_preload_remains_available_when_stopped_later() {
	mut entry := &PreloadEntry{}
	entry.set_response(LinkResourceResponse{status:204})
	entry.cancel()
	assert !entry.cancelled
	assert entry.response?.status == 204
}
