module browsersettings

fn test_startup_mode_setting_maps_known_values_and_defaults_unknown() {
	assert startup_mode_from_setting('') == StartupMode.new_tab
	assert startup_mode_from_setting('new-tab') == StartupMode.new_tab
	assert startup_mode_from_setting('continue') == StartupMode.continue_where_left_off
	assert startup_mode_from_setting('specific-pages') == StartupMode.specific_pages
	assert startup_mode_from_setting('future-mode') == StartupMode.new_tab
	for mode in [StartupMode.new_tab, StartupMode.continue_where_left_off, StartupMode.specific_pages] {
		assert startup_mode_from_setting(startup_mode_setting(mode)) == mode
	}
}

fn test_startup_pages_accept_lines_and_commas_without_empty_or_duplicate_entries() {
	assert normalize_startup_pages(' example.com, another.org\n\n example.com ') == 'example.com\nanother.org'
	assert normalize_startup_pages('') == ''
}

fn test_normalized_keeps_startup_settings_when_the_proxy_is_disabled() {
	proxy := Proxy{
		enabled:       false
		startup_mode:  'continue'
		startup_pages: ' example.com ,, second.test '
	}.normalized()!
	assert proxy.startup_mode == 'continue'
	assert proxy.startup_pages == 'example.com\nsecond.test'
}
