module http

fn test_http_cache_dates_require_the_complete_gmt_designator() {
	valid := 'Thu, 03 Dec 2026 01:02:03 GMT'
	assert parse_http_date(valid)? == i64(1796259723000)
	for invalid in ['Thu, 03 Dec 2026 01:02:03', 'Thu, 03 Dec 2026 01:02:03 GMT ',
		'Thu, 03 Dec 2026 01:02:03 GMTjunk', 'Thu, 03 Dec 2026 01:02:03 UTC',
		'Thu, 03 Dec 2026 01:02:03 gmt'] {
		assert parse_http_date(invalid) == none
	}
}
