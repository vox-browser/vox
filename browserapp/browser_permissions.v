module main

import adblock
import browsersettings
import platform
import ui

// A pending permission request shown in the browser chrome. The requesting
// page's origin identifies the decision the Allow/Block buttons write.
struct SitePermissionPrompt {
	origin string
	kind   browsersettings.SitePermission
}

fn site_permission_title(kind browsersettings.SitePermission) string {
	return match kind {
		.camera { 'Camera' }
		.microphone { 'Microphone' }
		.location { 'Location' }
		.notifications { 'Notifications' }
		.autoplay { 'Autoplay' }
		.popups { 'Pop-ups' }
	}
}

fn site_permission_decision_title(decision browsersettings.SitePermissionDecision) string {
	return match decision {
		.ask { 'Ask' }
		.allow { 'Allow' }
		.block { 'Block' }
	}
}

fn tracking_protection_mode_title(mode browsersettings.TrackingProtectionMode) string {
	return match mode {
		.standard { 'Standard' }
		.strict { 'Strict' }
		.custom { 'Custom' }
	}
}

fn tracking_protection_mode_description(mode browsersettings.TrackingProtectionMode) string {
	return match mode {
		.standard { 'Filters ads and trackers on every site. Per-site exceptions are honored.' }
		.strict { 'Filters ads and trackers on every site and ignores per-site exceptions.' }
		.custom { 'Filters ads and trackers and honors the per-site exceptions you choose.' }
	}
}

fn (mut app BrowserApp) initialize_browser_permissions() {
	app.site_permissions = browsersettings.open_site_permissions(browsersettings.site_permissions_path()) or {
		eprintln('Vox: could not load site permissions: ${err.msg()}')
		browsersettings.open_site_permissions('') or { panic(err) }
	}
}

fn (mut app BrowserApp) site_permission_store() &browsersettings.SitePermissions {
	if app.site_permissions == unsafe { nil } {
		app.site_permissions = browsersettings.open_site_permissions('') or { panic(err) }
	}
	return app.site_permissions
}

fn (app &BrowserApp) current_site_address() string {
	if app.document == unsafe { nil } { return '' }
	return app.document.url_string()
}

fn active_site_address() string {
	if address_bar_owner.app == unsafe { nil } { return '' }
	return address_bar_owner.app.active_browser_tab().current_site_address()
}

// The enforcement entry point for engine permission requests. A stored
// allow/block returns immediately; otherwise the prompt appears in the chrome
// and the caller gets ask. Wiring media capture, geolocation and notification
// requests through it is a follow-up until their brokers surface prompts.
fn (mut app BrowserApp) request_site_permission(kind browsersettings.SitePermission) browsersettings.SitePermissionDecision {
	origin := browsersettings.permission_origin(app.current_site_address())
	if origin == '' { return .block }
	decision := app.site_permission_store().decision(origin, kind)
	if decision != .ask { return decision }
	app.show_site_permission_prompt(origin, kind)
	app.refresh_browser_ui()
	return .ask
}

fn (mut app BrowserApp) show_site_permission_prompt(origin string, kind browsersettings.SitePermission) {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut state := app.browser_ui()
	state.permission_prompt = SitePermissionPrompt{
		origin: origin.clone()
		kind:   kind
	}
	state.version++
}

fn (mut app BrowserApp) resolve_site_permission_prompt(decision browsersettings.SitePermissionDecision) {
	prompt := app.browser_ui().permission_prompt or { return }
	mut store := app.site_permission_store()
	store.set_decision(prompt.origin, prompt.kind, decision) or {
		eprintln('Vox: could not save site permission: ${err.msg()}')
		return
	}
	mut state := app.browser_ui()
	state.permission_prompt = none
	state.version++
	app.refresh_browser_ui()
}

// Pushes the saved tracking-protection policy into the filter engine. Strict
// mode ignores exceptions; the other modes apply them per site.
fn apply_tracking_protection_settings() {
	settings := browsersettings.current()
	mode := browsersettings.parse_tracking_protection_mode(settings.tracking_protection_mode)
	mut hosts := []string{}
	if mode.honors_site_exceptions() {
		for host in settings.tracking_protection_exceptions.split(', ') {
			if host != '' { hosts << host }
		}
	}
	adblock.set_tracking_protection_exception_hosts(hosts)
}

fn (app &BrowserApp) browser_permission_prompt_elements(chrome BrowserChromeState) []ui.Element {
	state := app.browser_ui()
	prompt := state.permission_prompt or { return []ui.Element{} }
	width := 360.0
	x := if f64(chrome.width) > width { (f64(chrome.width) - width) / 2 } else { 0.0 }
	bookmarks_height := if chrome.bookmarks_visible { bookmark_bar_height } else { 0.0 }
	y := tab_strip_height + browser_toolbar_height(chrome.debug) + bookmarks_height + 8
	mut display := prompt.origin.all_after('://')
	if display == '' { display = prompt.origin }
	return [
		ui.view('permission-prompt', ui.rect(x, y, width, 92), ui.BoxStyle{ bg: 0xffffff, radius: 10 }, [
			ui.label('permission-prompt-text', '${display} wants to use ${site_permission_title(prompt.kind).to_lower()}.',
				ui.rect(14, 12, 332, 22), ui.TextStyle{ size: 13 }),
			browser_settings_button('permission-block', 'Block', 14, 48, 150),
			browser_settings_button('permission-allow', 'Allow', 196, 48, 150),
		]),
	]
}

// One row per saved origin; selecting a site shows a cycling decision button
// for each permission in the editor below the list.
fn browser_settings_permissions_elements(state &BrowserSettingsUI) []ui.Element {
	help := ui.TextStyle{ size: 12, color: 0x525a66 }
	mut rows := []ui.Element{}
	origins := if state.permissions != unsafe { nil } { state.permissions.origins() } else { []string{} }
	if origins.len == 0 {
		rows << ui.label('permissions-empty', 'No sites have saved permissions.', ui.rect(14, 10, 472, 24), help)
	}
	for index, origin in origins {
		y := f64(index * 32)
		selected := origin == state.permission_selected
		rows << ui.Element{
			...browser_settings_button('settings-permissions-site|${origin}', if selected {
				'> ${origin}'
			} else {
				origin
			}, 14, y + 2, 360)
			accessibility_label: 'Edit permissions for ${origin}'
		}
		rows << browser_settings_button('settings-permissions-clear|${origin}', 'Clear', 384, y + 2, 88)
	}
	mut editor := []ui.Element{}
	if state.permission_selected != '' && state.permissions != unsafe { nil } {
		editor << ui.label('permissions-selected', state.permission_selected, ui.rect(14, 10, 472, 20), ui.TextStyle{ size: 13 })
		for index, kind in browsersettings.all_site_permissions() {
			decision := state.permissions.decision(state.permission_selected, kind)
			editor << browser_settings_button('settings-permissions-cycle|${kind.str()}', '${site_permission_title(kind)}: ${site_permission_decision_title(decision)}',
				14 + f64(index % 2) * 238, 36 + f64(index / 2) * 30, 230)
		}
	} else {
		editor << ui.label('permissions-select-help', 'Select a site to change its permissions.', ui.rect(14, 10, 472, 20), help)
	}
	editor_height := if state.permission_selected != '' { 130.0 } else { 44.0 }
	return [
		ui.label('permissions-sites-heading', 'Saved sites', ui.rect(24, 64, 500, 20), ui.TextStyle{ size: 13 }),
		ui.scroll('permissions-list', ui.rect(24, 86, 500, 112), 0xf5f6f8, rows),
		ui.view('permissions-editor', ui.rect(24, 208, 500, editor_height), ui.BoxStyle{ bg: 0xf5f6f8, radius: 10 },
			editor),
	]
}

fn browser_settings_tracking_elements(settings browsersettings.Proxy, site string) []ui.Element {
	style := ui.TextStyle{ size: 13 }
	help := ui.TextStyle{ size: 12, color: 0x525a66 }
	mode := browsersettings.parse_tracking_protection_mode(settings.tracking_protection_mode)
	mut mode_buttons := []ui.Element{}
	for index, option in browsersettings.tracking_protection_modes() {
		title := tracking_protection_mode_title(option)
		mode_buttons << browser_settings_button('settings-tracking-mode|${option.str()}', if option == mode {
			'${title} (selected)'
		} else {
			title
		}, 14 + f64(index) * 158, 14, 150)
	}
	excepted := browsersettings.site_is_excepted(settings.tracking_protection_exceptions, site)
	exception_enabled := mode.honors_site_exceptions() && site != ''
	exceptions := if settings.tracking_protection_exceptions == '' {
		'none'
	} else {
		settings.tracking_protection_exceptions
	}
	mut exception_card := [
		ui.Element{
			...ui.checkbox('settings-tracking-exception', 'Disable tracking protection on this site', excepted, ui.rect(14, 11, 472, 26), style)
			enabled:             exception_enabled
		},
		ui.with_tooltip(ui.label('tracking-site', if site == '' {
			'Open a site to change its exception.'
		} else {
			site
		}, ui.rect(34, 40, 452, 20), help), site),
		ui.with_tooltip(ui.label('tracking-exceptions', 'Excepted sites: ${exceptions}', ui.rect(14, 64,
			360, 20), help), exceptions),
	]
	if settings.tracking_protection_exceptions != '' {
		exception_card << browser_settings_button('settings-tracking-clear', 'Clear', 384, 62, 88)
	}
	return [
		ui.view('tracking-mode-card', ui.rect(24, 64, 500, 56), ui.BoxStyle{ bg: 0xf5f6f8, radius: 10 },
			mode_buttons),
		ui.label('tracking-mode-help', tracking_protection_mode_description(mode), ui.rect(24, 128, 500, 36),
			help),
		ui.view('tracking-exception-card', ui.rect(24, 176, 500, 96), ui.BoxStyle{ bg: 0xf5f6f8, radius: 10 },
			exception_card),
	]
}
