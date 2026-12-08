module http

fn test_stale_responses_with_validators_require_revalidation() {
	request := HeaderList.create()
	for validator in ['ETag', 'Last-Modified'] {
		for control in ['max-age=60', 'max-age=60, stale-while-revalidate=10'] {
			mut response := HeaderList.create()
			response.append(Header{name: 'Cache-Control', value: control})
			assert cache_lifetime_status(request, response, 60000, 90000) == .expired
			response.append(Header{name: validator, value: 'valid'})
			assert cache_lifetime_status(request, response, 60000, 90000) == .must_revalidate
			assert cache_lifetime_status(request, response, 60000, 50000) == .fresh
		}
	}
}
