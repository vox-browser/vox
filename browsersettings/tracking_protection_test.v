module browsersettings

fn test_tracking_protection_modes_parse_and_honor_exceptions() {
	assert parse_tracking_protection_mode('') == .standard
	assert parse_tracking_protection_mode('STRICT') == .strict
	assert parse_tracking_protection_mode('custom') == .custom
	assert parse_tracking_protection_mode('unknown') == .standard
	standard := TrackingProtectionMode.standard
	strict := TrackingProtectionMode.strict
	custom := TrackingProtectionMode.custom
	assert standard.honors_site_exceptions()
	assert !strict.honors_site_exceptions()
	assert custom.honors_site_exceptions()
	assert tracking_protection_modes().len == 3
}

fn test_tracking_protection_exception_sites_normalize_and_match_domains() {
	assert normalize_exception_sites('')! == ''
	assert normalize_exception_sites(' Example.COM., other.test, example.com ') == 'example.com, other.test'
	for bad in ['*', '*.example.com', 'https://example.com', 'example.com:443', 'bad..example.com'] {
		if _ := normalize_exception_sites(bad) {
			assert false, bad
		}
	}
	assert tracking_protection_host('https://user:pass@EXAMPLE.com.:8443/path') == 'example.com'
	assert tracking_protection_host('about:blank') == ''
	assert site_is_excepted('example.com', 'https://cdn.example.com/a')
	assert site_is_excepted('example.com', 'http://example.com:8080/')
	assert !site_is_excepted('example.com', 'https://notexample.com/')
	assert !site_is_excepted('example.com', 'https://example.com.evil.test/')
	assert !site_is_excepted('', 'https://example.com/')
	// IP literals match exactly; a numeric suffix is not a domain rule.
	assert !site_is_excepted('0.0.1', 'https://127.0.0.1/')
	assert site_is_excepted('127.0.0.1', 'https://127.0.0.1/')
}

fn test_exception_site_toggle_adds_and_removes_matching_domains() {
	assert set_exception_site('', 'https://example.com/page', true)! == 'example.com'
	assert set_exception_site('example.com', 'https://cdn.example.com/', true)! == 'example.com'
	assert set_exception_site('example.com, other.test', 'https://sub.example.com/', false)! == 'other.test'
	assert set_exception_site('other.test', 'https://example.com/', true)! == 'example.com, other.test'
	if _ := set_exception_site('', 'about:blank', true) {
		assert false
	}
}

fn test_settings_normalize_tracking_protection_fields() {
	raw := Proxy{
		tracking_protection_mode:       ' STRICT '
		tracking_protection_exceptions: ' Example.com. '
	}
	proxy := raw.normalized()!
	assert proxy.tracking_protection_mode == 'strict'
	assert proxy.tracking_protection_exceptions == 'example.com'
	empty := Proxy{}.normalized()!
	assert empty.tracking_protection_mode == 'standard'
	assert empty.tracking_protection_exceptions == ''
}
