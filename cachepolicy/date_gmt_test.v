module cachepolicy

fn test_cache_policy_dates_require_the_complete_gmt_designator() {
	assert http_date('Thu, 03 Dec 2026 01:02:03 GMT')? == i64(1796259723000)
	for invalid in ['Thu, 03 Dec 2026 01:02:03', 'Thu, 03 Dec 2026 01:02:03 GMT ',
		'Thu, 03 Dec 2026 01:02:03 GMTjunk', 'Thu, 03 Dec 2026 01:02:03 UTC'] {
		assert http_date(invalid) == none
	}
}
