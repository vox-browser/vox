module loader

import dom
import x.json2

fn compatibility_cap_url(input string) dom.URL {
	return dom.dom_url_parse(input, dom.url_about_blank(), 'utf-8') or { panic('url') }
}

fn test_meet_camera_effects_cap_only_the_matching_origin_and_chrome_product() {
	data := default_site_compatibility_data()
	ua := 'Mozilla/5.0 Ladybird/1.0 Chrome/146.0.0.0 Safari/537.36'
	assert data.user_agent_for_url(compatibility_cap_url('https://meet.google.com/abc'), ua)
		== 'Mozilla/5.0 Ladybird/1.0 Chrome/121.0.0.0 Safari/537.36'
	for url in ['https://other.google.com/', 'http://meet.google.com/',
		'https://meet.google.com:8443/', 'https://meet.google.com.evil.test/'] {
		assert data.user_agent_for_url(compatibility_cap_url(url), ua) == ua
	}
	assert cap_chromium_version('MyChrome/146.0.0.0 Chrome/120.3.4.5', 121) == 'MyChrome/146.0.0.0 Chrome/120.3.4.5'
	assert cap_chromium_version('Chrome/no.version  Safari/537.36', 121) == 'Chrome/no.version  Safari/537.36'
	assert cap_chromium_version('  Chrome/146.1.2.3  Safari/537.36', 121) == '  Chrome/121.0.0.0  Safari/537.36'
}

fn test_origin_compatibility_rules_validate_version_and_origin_scope() {
	rule := SiteCompatibilityRule.from_json(json2.decode[json2.Any]('{"origins":["https://example.test"],"max_chromium_major_version":121}')!)!
	assert rule.matches(compatibility_cap_url('https://example.test/path'))
	assert !rule.matches(compatibility_cap_url('https://sub.example.test/'))
	assert rule.apply_user_agent_transformations('Chrome/146.0.0.0') == 'Chrome/121.0.0.0'
	for source in [
		'{"origins":["https://example.test"],"max_chromium_major_version":0}',
		'{"origins":["https://example.test"],"max_chromium_major_version":1.5}',
		'{"origins":["https://example.test"],"max_chromium_major_version":"121"}',
		'{"origins":["https://example.test"],"max_chromium_major_version":4294967296}',
		'{"origins":["https://example.test/path"],"max_chromium_major_version":121}',
		'{"origins":["data:text/plain,x"],"max_chromium_major_version":121}',
		'{"origins":[],"max_chromium_major_version":121}',
		'{"origins":["https://example.test"],"matches":["https://example.test/*"],"max_chromium_major_version":121}',
	] {
		if _ := SiteCompatibilityRule.from_json(json2.decode[json2.Any](source)!) { assert false, source }
	}
}
