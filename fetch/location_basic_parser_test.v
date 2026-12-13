@[has_globals]
module fetch

import dom
import http
import url as liburl

__global location_blob_finish_calls int

fn location_count_blob_finish(record liburl.URL) liburl.URL {
	location_blob_finish_calls++
	return record
}

fn location_identity_blob_finish(record liburl.URL) liburl.URL { return record }

fn test_redirect_location_uses_basic_url_parser_without_resolving_blob_entries() {
	dom.set_url_finish_parsing_hook(location_count_blob_finish)
	defer { dom.set_url_finish_parsing_hook(location_identity_blob_finish) }
	location_blob_finish_calls = 0
	mut response := Response.create()
	response.status = 302
	response.url_list = [dom.URL{value: 'https://example.test/base'}]
	response.header_list.append(http.Header{name: 'Location', value: 'blob:https://example.test/id'})
	assert response.location_url('anchor')!.url?.serialize() == 'blob:https://example.test/id#anchor'
	assert location_blob_finish_calls == 0
}
