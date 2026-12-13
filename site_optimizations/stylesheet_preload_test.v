module main

fn test_worker_stylesheet_selectors_are_preferred_for_old_reddit_https() {
	assert site_prefers_worker_stylesheet_selectors('https://old.reddit.com/r/example/')
	for source_url in ['http://old.reddit.com/', 'https://www.reddit.com/',
		'https://old.reddit.com.example.test/', 'https://old.reddit.com@example.test/',
		'file:///old.reddit.com/', ''] {
		assert !site_prefers_worker_stylesheet_selectors(source_url), source_url
	}
}
