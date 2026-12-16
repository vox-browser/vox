module adblock

fn test_tracking_protection_exceptions_match_hosts_and_subdomains() {
	previous := tracking_protection_exception_hosts_snapshot()
	defer { set_tracking_protection_exception_hosts(previous) }
	set_tracking_protection_exception_hosts(['Example.COM.', 'sub.test'])
	assert tracking_protection_exception_hosts_snapshot() == ['example.com', 'sub.test']
	assert is_tracking_protection_excepted('https://example.com/page')
	assert is_tracking_protection_excepted('https://cdn.example.com/a.js')
	assert is_tracking_protection_excepted('http://sub.test:8080/')
	assert is_tracking_protection_excepted('https://deep.sub.test/')
	assert !is_tracking_protection_excepted('https://notexample.com/')
	assert !is_tracking_protection_excepted('https://example.com.evil.test/')
	assert !is_tracking_protection_excepted('about:blank')
	set_tracking_protection_exception_hosts([]string{})
	assert !is_tracking_protection_excepted('https://example.com/')
	// IP literals match exactly; a numeric suffix is not a domain rule.
	set_tracking_protection_exception_hosts(['0.0.1'])
	assert !is_tracking_protection_excepted('https://127.0.0.1/')
	set_tracking_protection_exception_hosts(['127.0.0.1'])
	assert is_tracking_protection_excepted('https://127.0.0.1/')
}

fn test_tracking_protection_exception_applies_to_page_and_its_subresources() {
	previous := tracking_protection_exception_hosts_snapshot()
	defer { set_tracking_protection_exception_hosts(previous) }
	set_tracking_protection_exception_hosts(['example.com'])
	page := 'https://example.com/'
	assert request_is_tracking_protection_excepted(Request{ url: page, source_url: page, request_type: 'main_frame' })
	assert request_is_tracking_protection_excepted(Request{
		url:          'https://tracker.test/a.js'
		source_url:   page
		request_type: 'script'
	})
	assert !request_is_tracking_protection_excepted(Request{
		url:          'https://tracker.test/a.js'
		source_url:   'https://other.test/'
		request_type: 'script'
	})
}
