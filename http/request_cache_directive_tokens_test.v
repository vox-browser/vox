module http

fn cache_directive_headers(value string) &HeaderList {
	mut headers := HeaderList.create()
	headers.append(Header{name: 'Cache-Control', value: value})
	return headers
}

fn test_request_cache_directives_are_not_substrings() {
	request := cache_directive_headers('example="no-store, no-cache", max-age=60')
	assert is_cacheable_request('GET', request)
	mut response := cache_directive_headers('max-age=60')
	response.append(Header{name: 'ETag', value: '"tag"'})
	assert cache_lifetime_status(request, response, 60000, 1000) == .fresh
	assert !is_cacheable_request('GET', cache_directive_headers('example=1, No-Store'))
	assert cache_lifetime_status(cache_directive_headers('example=1, No-Cache'), response, 60000, 1000) == .must_revalidate
}
