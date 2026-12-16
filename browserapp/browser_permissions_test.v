module main

import browsersettings
import os
import page
import time

fn permission_test_app() !&BrowserApp {
	return &BrowserApp{
		page_model:     page.Page.create(1)!
		script_policy:  .disabled
		viewport_width: 800
		viewport_height: 600
	}
}

fn permission_test_load(mut app BrowserApp, address string) {
	app.install_loaded_page(LoadedPage{
		url:          address
		markup:       '<!doctype html><p>Permissions</p>'
		content_type: 'text/html'
	}, true)
}

fn test_permission_prompt_writes_allow_and_block_to_the_persistent_store() {
	directory := os.join_path(os.temp_dir(), 'vox-browser-permissions-${os.getpid()}-${time.sys_mono_now()}')
	defer { os.rmdir_all(directory) or {} }
	mut app := permission_test_app()!
	defer { app.dispose_browser_tab() }
	app.site_permissions = browsersettings.open_site_permissions(os.join_path(directory,
		'permissions.json'))!
	permission_test_load(mut app, 'https://example.test/start')
	assert app.request_site_permission(.camera) == .ask
	prompt := app.browser_ui().permission_prompt or { panic('missing permission prompt') }
	assert prompt.origin == 'https://example.test'
	assert prompt.kind == .camera
	assert app.browser_permission_prompt_elements(app.browser_chrome).len == 1
	app.resolve_site_permission_prompt(.allow)
	assert app.browser_ui().permission_prompt == none
	assert app.browser_permission_prompt_elements(app.browser_chrome).len == 0
	assert app.site_permissions.decision('https://example.test', .camera) == .allow
	assert app.request_site_permission(.camera) == .allow
	assert app.request_site_permission(.microphone) == .ask
	app.resolve_site_permission_prompt(.block)
	assert browsersettings.open_site_permissions(app.site_permissions.path)!.decision('https://example.test',
		.microphone) == .block
	// A new document dismisses a prompt left over from the previous page.
	assert app.request_site_permission(.location) == .ask
	permission_test_load(mut app, 'https://other.test/')
	assert app.browser_ui().permission_prompt == none
}

fn test_permission_prompt_is_not_shown_for_sites_with_a_stored_decision() {
	directory := os.join_path(os.temp_dir(), 'vox-browser-permissions-stored-${os.getpid()}-${time.sys_mono_now()}')
	defer { os.rmdir_all(directory) or {} }
	mut app := permission_test_app()!
	defer { app.dispose_browser_tab() }
	mut store := browsersettings.open_site_permissions(os.join_path(directory, 'permissions.json'))!
	store.set_decision('https://example.test', .popups, .block)!
	app.site_permissions = store
	permission_test_load(mut app, 'https://example.test/')
	assert app.request_site_permission(.popups) == .block
	assert app.browser_ui().permission_prompt == none
}

fn test_tracking_protection_settings_elements_and_exception_toggle() {
	exceptions := browsersettings.set_exception_site('', 'https://example.test/page', true)!
	assert exceptions == 'example.test'
	settings := browsersettings.Proxy{ tracking_protection_exceptions: exceptions }
	elements := browser_settings_tracking_elements(settings, 'https://example.test/')
	assert elements.len == 3
	assert browsersettings.site_is_excepted(settings.tracking_protection_exceptions,
		'https://sub.example.test/')
	strict := browsersettings.Proxy{
		tracking_protection_mode:       'strict'
		tracking_protection_exceptions: exceptions
	}
	assert !browsersettings.parse_tracking_protection_mode(strict.tracking_protection_mode).honors_site_exceptions()
	assert !browsersettings.site_is_excepted('', 'https://example.test/')
}
