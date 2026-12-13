module main

import browsersettings
import gg
import platform
import ui

enum BrowserSettingsSection {
	tabs
	extensions
	proxy
	advanced
}

struct BrowserSettingsUI {
mut:
	open           bool
	section        BrowserSettingsSection
	proxy_draft    browsersettings.Proxy
	proxy_baseline browsersettings.Proxy
	proxy_error    string
	extensions     BrowserExtensionsUI
	error          string
}

const browser_settings_ui = &BrowserSettingsUI{}
const browser_settings_width = 704
const browser_settings_height = 380
const browser_settings_sidebar_width = 156
const browser_settings_content_width = browser_settings_width - browser_settings_sidebar_width
const browser_settings_sidebar_id = 'settings-sidebar-tabs'

fn is_browser_settings_shortcut(key gg.KeyCode, modifier gg.Modifier) bool {
	return key == .comma && modifier == $if macos { gg.Modifier.super } $else { gg.Modifier.ctrl }
}

fn (section BrowserSettingsSection) title() string {
	return match section {
		.tabs { 'Tabs' }
		.extensions { 'Extensions' }
		.proxy { 'Proxy' }
		.advanced { 'Advanced' }
	}
}

fn browser_settings_sidebar(section BrowserSettingsSection) ui.TabBarConfig {
	return ui.TabBarConfig{
		id: browser_settings_sidebar_id
		frame: ui.rect(10, 16, browser_settings_sidebar_width - 20, browser_settings_height - 32)
		items: [
			ui.TabBarItem{ id: 'tabs', label: 'Tabs', icon: 'square.stack.3d.up' },
			ui.TabBarItem{ id: 'extensions', label: 'Extensions', icon: 'rectangle.grid.2x2' },
			ui.TabBarItem{ id: 'proxy', label: 'Proxy', icon: 'globe' },
			ui.TabBarItem{ id: 'advanced', label: 'Advanced', icon: 'slider.horizontal.3' },
		]
		state: ui.TabBarState{ selected: section.str() }
		position: .left
		variant: .pill
		animate: false
		theme: ui.ComponentTheme{
			background: 0xf3f4f6
			muted_foreground: 0x343a44
			primary: 0x2168d6
		}
		accessibility_label: 'Settings sections'
	}
}

fn browser_settings_button(id string, title string, x f64, y f64, width f64) ui.Element {
	return ui.with_native_style(ui.button(id, title, ui.rect(x, y, width, 28),
		ui.BoxStyle{}, ui.TextStyle{ size: 13 }))
}

fn browser_settings_input(id string, value string, hint string, label string, frame ui.Rect, enabled bool) ui.Element {
	return ui.Element{
		...ui.text_input(
			id:          id
			action_id:   'settings-proxy-edit'
			submit_id:   'settings-proxy-save'
			text:        value
			hint_text:   hint
			multiline:   false
			autocorrect: false
			frame:       frame
			text_style:  ui.TextStyle{ size: 13 }
		) or { panic(err) }
		enabled:             enabled
		accessibility_label: label
	}
}

fn browser_settings_card(id string, height f64, children []ui.Element) ui.Element {
	return ui.view(id, ui.rect(24, 64, 500, height), ui.BoxStyle{ bg: 0xf5f6f8, radius: 10 }, children)
}

fn browser_settings_tabs_elements(draft browsersettings.Proxy) []ui.Element {
	style := ui.TextStyle{ size: 13 }
	return [
		browser_settings_card('settings-tabs-card', 90, [
			ui.checkbox('settings-tab-coloring', 'Enable tab coloring', draft.enable_tab_coloring, ui.rect(14, 11, 472, 26), style),
			ui.view('settings-tabs-divider', ui.rect(14, 44, 472, 1), ui.BoxStyle{ bg: 0xe1e3e7 }, []),
			ui.checkbox('settings-custom-tab-titles', 'Enable custom tab titles', draft.enable_custom_tab_titles, ui.rect(14, 53, 472, 26), style),
		]),
	]
}

fn browser_settings_proxy_elements(draft browsersettings.Proxy) []ui.Element {
	style := ui.TextStyle{ size: 13 }
	help := ui.TextStyle{ size: 12, color: 0x525a66 }
	return [
		browser_settings_card('settings-proxy-card', 190, [
			ui.checkbox('settings-enabled', 'Use SOCKS5 proxy', draft.enabled, ui.rect(14, 11, 472, 26), style),
			ui.label('settings-host-label', 'Host', ui.rect(14, 51, 342, 20), style),
			ui.label('settings-port-label', 'Port', ui.rect(370, 51, 116, 20), style),
			browser_settings_input('settings-host', draft.host, '127.0.0.1', 'SOCKS5 proxy host', ui.rect(14, 73, 342, 26), draft.enabled),
			browser_settings_input('settings-port', draft.port, '1080', 'SOCKS5 proxy port', ui.rect(370, 73, 116, 26), draft.enabled),
			ui.label('settings-sites-label', 'Only for these sites', ui.rect(14, 119, 472, 20), style),
			browser_settings_input('settings-sites', draft.sites, 'example.com, another.org', 'Only use SOCKS5 proxy for these sites. Leave empty for all sites.', ui.rect(14, 141, 472, 26), draft.enabled),
		]),
		ui.label('settings-sites-help', 'Includes subdomains. Separate with commas or leave empty for all sites.', ui.rect(24, 269, 500, 20), help),
		ui.label('settings-help', 'Other sites connect directly. Proxied DNS uses SOCKS5.', ui.rect(24, 289, 500, 20), help),
		ui.label('settings-request-help', 'Proxy details save when you leave this section and apply to new requests.', ui.rect(24, 309, 500, 20), help),
	]
}

fn browser_settings_advanced_elements(draft browsersettings.Proxy) []ui.Element {
	style := ui.TextStyle{ size: 13 }
	help := ui.TextStyle{ size: 12, color: 0x525a66 }
	return [
		browser_settings_card('settings-advanced-card', 262, [
			ui.checkbox('settings-gpu-canvas', 'GPU-accelerated scrolling', !draft.disable_gpu_canvas, ui.rect(14, 10, 472, 24), style),
			ui.label('settings-gpu-canvas-help', 'Turn off if scrolled pages show drawing errors.', ui.rect(34, 36, 452, 20), help),
			ui.view('settings-advanced-divider', ui.rect(14, 65, 472, 1), ui.BoxStyle{ bg: 0xe1e3e7 }, []),
			ui.checkbox('settings-libjs', 'Use LibJS after background compilation (experimental)', draft.javascript_engine == 'libjs', ui.rect(14, 75, 472, 24), style),
			ui.label('settings-libjs-help', 'Restart Vox to apply. JavaScriptCore is the default.', ui.rect(34, 101, 452, 20), help),
			ui.view('settings-appearance-divider', ui.rect(14, 130, 472, 1), ui.BoxStyle{ bg: 0xe1e3e7 }, []),
			ui.checkbox('settings-force-dark', 'Force dark mode', draft.force_dark_enabled, ui.rect(14, 140, 472, 24), style),
			ui.label('settings-force-dark-help', 'For pages without a dark theme.', ui.rect(34, 166, 452, 20), help),
			ui.view('settings-youtube-divider', ui.rect(14, 195, 472, 1), ui.BoxStyle{ bg: 0xe1e3e7 }, []),
			ui.checkbox('settings-youtube', 'Faster YouTube client', draft.faster_youtube, ui.rect(14, 205, 472, 24), style),
			ui.label('settings-youtube-help', 'Reload YouTube to search with yt-dlp and play in FFmpeg’s ffplay.', ui.rect(34, 231, 452, 20), help),
		]),
	]
}

fn (state &BrowserSettingsUI) elements() ui.Element {
	sidebar := ui.tab_bar(browser_settings_sidebar(state.section)) or { panic(err) }
	pane := match state.section {
		.tabs { browser_settings_tabs_elements(browsersettings.current()) }
		.extensions { state.extensions.elements() }
		.proxy { browser_settings_proxy_elements(state.proxy_draft) }
		.advanced { browser_settings_advanced_elements(browsersettings.current()) }
	}
	message := if state.section == .proxy { state.proxy_error } else { state.error }
	mut content := [
		ui.Element{
			...ui.label('settings-heading', state.section.title(), ui.rect(24, 18, 500, 30), ui.TextStyle{ size: 20, bold: true })
			accessibility_role: 'heading'
		},
		// Pane controls at the same positions have distinct native identities.
		ui.Element{
			...ui.view('settings-pane', ui.rect(0, 0, browser_settings_content_width, 338), ui.BoxStyle{ transparent: true }, pane)
			key: state.section.str()
		},
		ui.with_tooltip(ui.label('settings-error', message, ui.rect(24, 339, 500, 24), ui.TextStyle{ size: 12, color: 0xb42318 }), message),
	]
	$if !vox_ui2 ? {
		content << ui.Element{
			...browser_settings_button('settings-close', '×', 496, 19, 28)
			accessibility_label: 'Close Settings'
			tooltip: 'Close Settings'
		}
	}
	return ui.view('settings-root', ui.rect(0, 0, browser_settings_width, browser_settings_height), ui.BoxStyle{}, [
		ui.view('settings-sidebar', ui.rect(0, 0, browser_settings_sidebar_width, browser_settings_height), ui.BoxStyle{
			bg: 0xf3f4f6
			border_right: 1
			border_color: 0xe1e3e7
		}, [sidebar]),
		ui.view('settings-content', ui.rect(browser_settings_sidebar_width, 0, browser_settings_content_width, browser_settings_height), ui.BoxStyle{}, content),
	])
}

fn browser_settings_visible() bool {
	$if vox_ui2 ? {
		return ui.embedded_panel_visible('settings')
	}
	return browser_settings_ui.open
}

fn show_browser_settings() {
	if browser_settings_visible() {
		refresh_browser_settings()
		return
	}
	show_browser_settings_section(.tabs)
}

fn show_browser_settings_section(section BrowserSettingsSection) {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut state := unsafe { browser_settings_ui }
	if browser_settings_visible() {
		state.select_section(section)
		refresh_browser_settings()
		return
	}
	if address_bar_owner.app != unsafe { nil } {
		mut app := address_bar_owner.app.active_browser_tab()
		app.dismiss_browser_popup()
	}
	state.open = true
	state.section = section
	state.proxy_draft = browsersettings.current()
	state.proxy_baseline = state.proxy_draft
	state.proxy_error = ''
	state.error = ''
	state.extensions = BrowserExtensionsUI{}
	if section == .extensions {
		state.extensions.load_rows()
	}
	refresh_browser_settings()
	if section == .extensions {
		ui.set_text('extensions-path', '')
	}
}

fn refresh_browser_settings() {
	$if vox_ui2 ? {
		ui.show_embedded_panel('settings', 'Vox Settings', browser_settings_width, browser_settings_height, browser_settings_ui.elements())
	}
	if address_bar_owner.app != unsafe { nil } {
		mut app := address_bar_owner.app.active_browser_tab()
		mut state := app.browser_ui()
		state.version++
		app.refresh_browser_ui()
	}
}

fn close_browser_settings() {
	mut state := unsafe { browser_settings_ui }
	if !state.open { return }
	if state.section == .proxy {
		persistent := platform.enter_persistent()
		state.save_proxy()
		platform.leave_persistent(persistent)
	}
	state.open = false
	$if vox_ui2 ? {
		ui.hide_embedded_panel('settings')
	}
	if address_bar_owner.app != unsafe { nil } {
		mut app := address_bar_owner.app.active_browser_tab()
		mut ui_state := app.browser_ui()
		ui_state.version++
		app.refresh_browser_ui()
	}
}

fn (state &BrowserSettingsUI) read_proxy_controls() browsersettings.Proxy {
	return browsersettings.Proxy{
		...state.proxy_baseline
		enabled: ui.control_checked('settings-enabled')
		host: ui.text('settings-host').clone()
		port: ui.text('settings-port').clone()
		sites: ui.text('settings-sites').clone()
	}
}

fn (state &BrowserSettingsUI) proxy_validation_error() string {
	_ = state.read_proxy_controls().normalized() or { return err.msg() }
	return ''
}

fn (mut state BrowserSettingsUI) save_proxy() {
	draft := state.read_proxy_controls()
	state.proxy_draft = draft
	baseline := state.proxy_baseline
	state.proxy_error = ''
	if draft == baseline { return }
	current := browsersettings.current()
	next := browsersettings.Proxy{
		...current
		enabled: if draft.enabled != baseline.enabled { draft.enabled } else { current.enabled }
		host: if draft.host != baseline.host { draft.host } else { current.host }
		port: if draft.port != baseline.port { draft.port } else { current.port }
		sites: if draft.sites != baseline.sites { draft.sites } else { current.sites }
	}
	if next != current {
		browsersettings.save(next) or {
			state.proxy_error = err.msg()
			return
		}
	}
	state.proxy_baseline = draft
}

fn (mut state BrowserSettingsUI) select_section(section BrowserSettingsSection) {
	if state.section == section { return }
	match state.section {
		.proxy { state.save_proxy() }
		.extensions { state.extensions.folder = ui.text('extensions-path').clone() }
		else {}
	}
	state.section = section
	state.error = ''
	if section == .extensions {
		state.extensions.load_rows()
	}
}

fn browser_settings_event(event string) {
	match event {
		'settings-open' { show_browser_settings(); return }
		'extensions-open' { show_browser_settings_section(.extensions); return }
		'settings-close', 'panel-close:settings' { close_browser_settings(); return }
		else {}
	}
	if !browser_settings_visible() { return }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut state := unsafe { browser_settings_ui }
	if next := ui.tab_bar_update(browser_settings_sidebar(state.section), event) {
		section := BrowserSettingsSection.from(next.state.selected) or { return }
		state.select_section(section)
		refresh_browser_settings()
		return
	}
	if state.section == .extensions && event.starts_with('extensions-') {
		state.extensions.handle_event(event)
		return
	}
	if state.section == .proxy && event in ['settings-enabled', 'settings-proxy-save'] {
		state.save_proxy()
		refresh_browser_settings()
		return
	}
	if state.section == .proxy && event == 'settings-proxy-edit' {
		message := state.proxy_validation_error()
		if message != state.proxy_error {
			state.proxy_error = message
			refresh_browser_settings()
		}
		return
	}
	if (state.section == .tabs && event in ['settings-tab-coloring', 'settings-custom-tab-titles'])
		|| (state.section == .advanced && event in ['settings-gpu-canvas', 'settings-libjs', 'settings-force-dark', 'settings-youtube']) {
		state.save_checkbox(event)
		refresh_browser_settings()
	}
}

fn (mut state BrowserSettingsUI) save_checkbox(event string) {
	previous := browsersettings.current()
	checked := ui.control_checked(event)
	next := match event {
		'settings-tab-coloring' { browsersettings.Proxy{ ...previous, enable_tab_coloring: checked } }
		'settings-custom-tab-titles' { browsersettings.Proxy{ ...previous, enable_custom_tab_titles: checked } }
		'settings-gpu-canvas' { browsersettings.Proxy{ ...previous, disable_gpu_canvas: !checked } }
		'settings-youtube' { browsersettings.Proxy{ ...previous, faster_youtube: checked } }
		'settings-force-dark' { browsersettings.Proxy{ ...previous, force_dark_enabled: checked } }
		'settings-libjs' { browsersettings.Proxy{ ...previous, javascript_engine: if checked { 'libjs' } else { 'javascriptcore' } } }
		else { return }
	}
	state.error = ''
	if next == previous { return }
	browsersettings.save(next) or {
		state.error = err.msg()
		ui.set_control_checked(event, !checked)
		return
	}
	if previous.force_dark_enabled != next.force_dark_enabled {
		apply_browser_appearance_to_open_tabs(next.force_dark_enabled)
	}
	if state.section == .tabs && address_bar_owner.app != unsafe { nil } {
		mut app := address_bar_owner.app.active_browser_tab()
		if !next.enable_custom_tab_titles && app.browser_ui().tab_title_editor != none { app.dismiss_browser_popup() }
		app.invalidate_tab_customization_snapshot()
	}
}

fn (app &BrowserApp) browser_settings_overlay(width int, height int) []ui.Element {
	$if vox_ui2 ? {
		return []ui.Element{}
	}
	if !browser_settings_ui.open { return []ui.Element{} }
	return [ui.view('settings-overlay', ui.rect(0, 0, width, height), ui.BoxStyle{ transparent: true }, [
		ui.with_action(ui.button('settings-dismiss', '', ui.rect(0, 0, width, height), ui.BoxStyle{ transparent: true }, ui.TextStyle{}), 'settings-close'),
		ui.scroll_with_mode('settings-panel', ui.rect(if width > browser_settings_width {
			f64(width - browser_settings_width) / 2
		} else {
			0
		}, 0, if width > browser_settings_width { browser_settings_width } else { width },
			if height > browser_settings_height { browser_settings_height } else { height }), 0xffffff,
			.both, [browser_settings_ui.elements()]),
	])]
}
