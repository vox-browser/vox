module fetch

import dom
import http

__global observed_prefetch_purpose ?string

fn observe_prefetch_purpose(request &Request) !&Response {
	observed_prefetch_purpose = request.header_list.get('Sec-Purpose')
	return Response.create()
}

fn test_prefetches_send_the_sec_purpose_token_and_other_fetches_do_not() {
	for prefetch in [false,true] {
		mut request := Request.create()
		request.url_list = [dom.URL{value:'https://example.test/resource'}]
		request.cache_mode = .no_store
		if prefetch {
			request.initiator = .prefetch
			request.header_list.append(http.Header{name:'Sec-Purpose',value:'old'})
		}
		params := FetchParams.create(request, FetchTimingInfo.create())
		response := http_network_or_cache_fetch(params, FetchHost{perform:observe_prefetch_purpose}).response()?
		assert response.status == 200
		if prefetch { assert observed_prefetch_purpose? == 'prefetch' } else { assert observed_prefetch_purpose == none }
	}
}
