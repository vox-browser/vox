module fetch

import dom
import http

fn text_accept_test_host(_ &Request) !&Response {
	return Response.create()
}

fn test_text_fetch_sends_plain_text_accept_without_replacing_an_authored_header() {
	for authored in [false, true] {
		mut request := Request.create()
		request.url_list = [dom.URL{value: 'about:blank'}]
		request.origin = RequestOrigin{is_client: false, origin: dom.Origin{value: 'opaque'}}
		request.destination = .text
		if authored { request.header_list.append(http.Header{name: 'Accept', value: 'custom/type'}) }
		fetch(request, FetchAlgorithms.create(FetchAlgorithmsInput{}), FetchHost{perform: text_accept_test_host}, .no)
		assert request.header_list.get('Accept')? == if authored { 'custom/type' } else { 'text/plain,*/*;q=0.5' }
	}
}
