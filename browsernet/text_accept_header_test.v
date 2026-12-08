module browsernet

fn test_text_accept_header() {
	assert request_accept_header('text') == 'text/plain,*/*;q=0.5'
	assert request_accept_header('script') == '*/*'
}
