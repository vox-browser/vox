module fetch

import dom

fn test_credentialless_preserves_only_untainted_same_origin_credentials() {
	mut request := Request.create()
	request.mode = .no_cors
	request.credentials_mode = .include
	request.client_present = true
	request.embedder_policy_credentialless = true
	request.origin = RequestOrigin{is_client: false, origin: dom.Origin{value: 'https://origin.example'}}
	request.url_list = [dom.URL{value: 'https://origin.example/image'}]
	assert request.includes_credentials()
	request.url_list << dom.URL{value: 'https://origin.example/redirected'}
	assert request.includes_credentials()
	request.url_list << dom.URL{value: 'https://foreign.test/image'}
	assert !request.includes_credentials()
	request.url_list << dom.URL{value: 'https://origin.example/back'}
	assert !request.includes_credentials()
	request.mode = .cors
	assert request.includes_credentials()
	request.credentials_mode = .omit
	assert !request.includes_credentials()
}
