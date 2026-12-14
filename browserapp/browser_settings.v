module main

import browsersettings
import browserui
import loader
import gg
import platform
import ui

enum BrowserSettingsSection {
	tabs
	extensions
	proxy
	languages
	advanced
	reading
}

struct BrowserSettingsUI {
mut:
	open           bool
	languages      string
	section        BrowserSettingsSection
	proxy_draft    browsersettings.Proxy
	proxy_baseline browsersettings.Proxy
	proxy_error    string
	extensions     BrowserExtensionsUI
	translation_status string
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
		.tabs { browserui.tr('settings.tabs') }
		.extensions { browserui.tr('settings.extensions') }
		.proxy { browserui.tr('settings.proxy-section') }
		.languages { browserui.tr('settings.languages') }
		.advanced { browserui.tr('settings.advanced') }
		.reading { 'Reading & translation' }
	}
}

fn browser_settings_sidebar(section BrowserSettingsSection) ui.TabBarConfig {
	return ui.TabBarConfig{
		id: browser_settings_sidebar_id
		frame: ui.rect(10, 16, browser_settings_sidebar_width - 20, browser_settings_height - 32)
		items: [
			ui.TabBarItem{ id: 'tabs', label: browserui.tr('settings.tabs'), icon: 'square.stack.3d.up' },
			ui.TabBarItem{ id: 'extensions', label: browserui.tr('settings.extensions'), icon: 'rectangle.grid.2x2' },
			ui.TabBarItem{ id: 'proxy', label: browserui.tr('settings.proxy-section'), icon: 'globe' },
			ui.TabBarItem{ id: 'languages', label: browserui.tr('settings.languages'), icon: 'character.book.closed' },
			ui.TabBarItem{ id: 'reading', label: 'Reading', icon: 'textformat.size' },
			ui.TabBarItem{ id: 'advanced', label: browserui.tr('settings.advanced'), icon: 'slider.horizontal.3' },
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
			ui.checkbox('settings-tab-coloring', browserui.tr('settings.tab-coloring'), draft.enable_tab_coloring, ui.rect(14, 11, 472, 26), style),
			ui.view('settings-tabs-divider', ui.rect(14, 44, 472, 1), ui.BoxStyle{ bg: 0xe1e3e7 }, []),
			ui.checkbox('settings-custom-tab-titles', browserui.tr('settings.custom-titles'), draft.enable_custom_tab_titles, ui.rect(14, 53, 472, 26), style),
		]),
	]
}

fn browser_settings_proxy_elements(draft browsersettings.Proxy) []ui.Element {
	style := ui.TextStyle{ size: 13 }
	help := ui.TextStyle{ size: 12, color: 0x525a66 }
	return [
		browser_settings_card('settings-proxy-card', 190, [
			ui.checkbox('settings-enabled', browserui.tr('settings.proxy'), draft.enabled, ui.rect(14, 11, 472, 26), style),
			ui.label('settings-host-label', browserui.tr('settings.host'), ui.rect(14, 51, 342, 20), style),
			ui.label('settings-port-label', browserui.tr('settings.port'), ui.rect(370, 51, 116, 20), style),
			browser_settings_input('settings-host', draft.host, '127.0.0.1', browserui.tr('settings.a11y.host'), ui.rect(14, 73, 342, 26), draft.enabled),
			browser_settings_input('settings-port', draft.port, '1080', browserui.tr('settings.a11y.port'), ui.rect(370, 73, 116, 26), draft.enabled),
			ui.label('settings-sites-label', browserui.tr('settings.sites'), ui.rect(14, 119, 472, 20), style),
			browser_settings_input('settings-sites', draft.sites, 'example.com, another.org', 'Only use SOCKS5 proxy for these sites. Leave empty for all sites.', ui.rect(14, 141, 472, 26), draft.enabled),
		]),
		ui.label('settings-sites-help', 'Includes subdomains. Separate with commas or leave empty for all sites.', ui.rect(24, 269, 500, 20), help),
		ui.label('settings-help', browserui.tr('settings.other-direct'), ui.rect(24, 289, 500, 20), help),
		ui.label('settings-request-help', 'Proxy details save when you leave this section and apply to new requests.', ui.rect(24, 309, 500, 20), help),
	]
}

fn browser_settings_advanced_elements(draft browsersettings.Proxy) []ui.Element {
	style := ui.TextStyle{ size: 13 }
	help := ui.TextStyle{ size: 12, color: 0x525a66 }
	return [
		browser_settings_card('settings-advanced-card', 262, [
			ui.checkbox('settings-gpu-canvas', browserui.tr('settings.gpu'), !draft.disable_gpu_canvas, ui.rect(14, 10, 472, 24), style),
			ui.label('settings-gpu-canvas-help', browserui.tr('settings.gpu-help'), ui.rect(34, 36, 452, 20), help),
			ui.view('settings-advanced-divider', ui.rect(14, 65, 472, 1), ui.BoxStyle{ bg: 0xe1e3e7 }, []),
			ui.checkbox('settings-libjs', 'Use LibJS after background compilation (experimental)', draft.javascript_engine == 'libjs', ui.rect(14, 75, 472, 24), style),
			ui.label('settings-libjs-help', 'Restart Vox to apply. JavaScriptCore is the default.', ui.rect(34, 101, 452, 20), help),
			ui.view('settings-appearance-divider', ui.rect(14, 130, 472, 1), ui.BoxStyle{ bg: 0xe1e3e7 }, []),
			ui.checkbox('settings-force-dark', 'Force dark mode', draft.force_dark_enabled, ui.rect(14, 140, 472, 24), style),
			ui.label('settings-force-dark-help', 'For pages without a dark theme.', ui.rect(34, 166, 452, 20), help),
			ui.view('settings-youtube-divider', ui.rect(14, 195, 472, 1), ui.BoxStyle{ bg: 0xe1e3e7 }, []),
			ui.checkbox('settings-youtube', 'Faster YouTube client', draft.faster_youtube, ui.rect(14, 205, 472, 24), style),
			ui.label('settings-youtube-help', 'Search and play videos in this tab using yt-dlp and FFmpeg.', ui.rect(34, 231, 452, 20), help),
		]),
	]
}

fn browser_settings_field(id string, value string, hint string, label string, frame ui.Rect,
	submit_id string) ui.Element {
	return ui.Element{
		...ui.text_input(
			id:          id
			submit_id:   submit_id
			text:        value
			hint_text:   hint
			multiline:   false
			autocorrect: false
			frame:       frame
			text_style:  ui.TextStyle{ size: 13 }
		) or { panic(err) }
		accessibility_label: label
	}
}

fn browser_translation_provider_name() string {
	if address_bar_owner.app == unsafe { nil } { return 'none' }
	app := address_bar_owner.app.active_browser_tab()
	return app.translation_provider().name
}

fn browser_settings_reading_elements(state &BrowserSettingsUI, draft browsersettings.Proxy) []ui.Element {
	style := ui.TextStyle{ size: 13 }
	help := ui.TextStyle{ size: 12, color: 0x525a66 }
	status := if state.translation_status != '' {
		state.translation_status
	} else {
		'Provider: ${browser_translation_provider_name()}'
	}
	return [
		browser_settings_card('settings-reading-card', 244, [
			ui.label('settings-min-font-label', 'Minimum font size (pixels)', ui.rect(14, 10, 300, 20), style),
			browser_settings_field('settings-min-font-size', draft.minimum_font_size.str(), '0',
				'Minimum font size in pixels', ui.rect(14, 31, 120, 26), 'settings-reading-apply'),
			browser_settings_button('settings-reading-apply', 'Apply', 142, 31, 90),
			ui.label('settings-min-font-help', 'Raise small page text to at least this size. 0 disables the floor.',
				ui.rect(14, 64, 472, 32), help),
			ui.view('settings-reading-divider', ui.rect(14, 100, 472, 1), ui.BoxStyle{ bg: 0xe1e3e7 }, []),
			ui.label('settings-translation-source-label', 'Source language', ui.rect(14, 110, 220, 18), style),
			ui.label('settings-translation-target-label', 'Target language', ui.rect(258, 110, 220, 18), style),
			browser_settings_field('settings-translation-source', draft.translation_source_language, 'auto',
				'Translation source language', ui.rect(14, 129, 220, 26), 'settings-reading-apply'),
			browser_settings_field('settings-translation-target', draft.translation_target_language, 'en',
				'Translation target language', ui.rect(258, 129, 228, 26), 'settings-reading-apply'),
			ui.label('settings-translation-never-label', 'Never translate these sites', ui.rect(14, 160, 472, 18), style),
			browser_settings_field('settings-translation-never', draft.translation_never_sites, 'example.com',
				'Sites that are never translated', ui.rect(14, 179, 472, 26), 'settings-reading-apply'),
			browser_settings_button('settings-translation-apply', 'Save', 14, 212, 80),
			browser_settings_button('settings-translate-page', 'Translate page', 102, 212, 120),
			ui.with_tooltip(ui.label('settings-translation-status', status, ui.rect(230, 216, 256, 20), help), status),
		]),
	]
}

fn (state &BrowserSettingsUI) elements() ui.Element {
	sidebar := ui.tab_bar(browser_settings_sidebar(state.section)) or { panic(err) }
	pane := match state.section {
		.tabs { browser_settings_tabs_elements(browsersettings.current()) }
		.extensions { state.extensions.elements() }
		.proxy { browser_settings_proxy_elements(state.proxy_draft) }
		.languages { browser_language_elements() }
		.advanced { browser_settings_advanced_elements(browsersettings.current()) }
		.reading { browser_settings_reading_elements(state, browsersettings.current()) }
	}
	message := browsersettings.localize_error(browserui.ui_locale(), if state.section == .proxy { state.proxy_error } else { state.error })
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
		ui.show_embedded_panel('settings', browserui.tr('settings.title'), browser_settings_width, browser_settings_height, browser_settings_ui.elements())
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
	if state.section == .languages && event == 'settings-language-apply' {
		value := ui.text('settings-languages').clone()
		browsersettings.save(browsersettings.Proxy{ ...browsersettings.current(), languages: value }) or {
			state.error = err.msg()
			refresh_browser_settings()
			ui.set_text('settings-languages', value)
			return
		}
		state.error = ''
		apply_preferred_languages()
		install_browser_menus()
		refresh_browser_settings()
		ui.set_text('settings-languages', browsersettings.current().languages)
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
	if state.section == .reading {
		if event in ['settings-reading-apply', 'settings-translation-apply'] {
			state.save_reading()
			refresh_browser_settings()
			return
		}
		if event == 'settings-translate-page' {
			state.translate_page()
			refresh_browser_settings()
			return
		}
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

fn (mut state BrowserSettingsUI) save_reading() {
	previous := browsersettings.current()
	text := ui.text('settings-min-font-size').trim_space()
	if text != '' && !text.bytes().all(it >= `0` && it <= `9`) {
		state.error = 'Enter a whole number of pixels between 0 and 72.'
		return
	}
	next := browsersettings.Proxy{
		...previous
		minimum_font_size: if text == '' { 0 } else { text.int() }
		translation_source_language: ui.text('settings-translation-source').trim_space()
		translation_target_language: ui.text('settings-translation-target').trim_space()
		translation_never_sites: ui.text('settings-translation-never').trim_space()
	}
	state.error = ''
	if next == previous { return }
	browsersettings.save(next) or {
		state.error = err.msg()
		return
	}
	if next.minimum_font_size != previous.minimum_font_size {
		apply_browser_minimum_font_size_to_open_tabs(f64(next.minimum_font_size))
	}
}

// The provider boundary is the only place translation leaves the browser. With
// no provider installed the default returns its configuration error, which the
// settings pane shows instead of changing the page.
fn (mut state BrowserSettingsUI) translate_page() {
	if address_bar_owner.app == unsafe { nil } {
		state.translation_status = 'No page to translate.'
		return
	}
	app := address_bar_owner.app.active_browser_tab()
	state.translation_status = app.translate_current_page()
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

fn apply_preferred_languages() {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut state := unsafe { browser_settings_ui }
	value := browsersettings.current().languages
	state.languages = value.clone()
	languages := if value == '' { []string{} } else { value.split(', ') }
	browserui.set_preferred_languages(languages)
	if languages.len == 0 && !loader.is_initialized() { return }
	if !loader.is_initialized() { loader.initialize() }
	mut resource := loader.ResourceLoader.the()
	resource.set_preferred_languages(if languages.len == 0 { ['en-US'] } else { languages }) or { eprintln(err) }
}

fn browser_language_elements() []ui.Element {
	return [
		browser_settings_card('settings-languages-card', 120, [
			ui.Element{
				...ui.text_input(
					id: 'settings-languages'
					submit_id: 'settings-language-apply'
					text: browsersettings.current().languages
					hint_text: 'fa, en-US'
					autocorrect: false
					frame: ui.rect(14, 12, 370, 28)
					text_style: ui.TextStyle{ size: 13 }
				) or { panic(err) }
				accessibility_label: browserui.tr('settings.a11y.languages')
			},
			browser_settings_button('settings-language-apply', browserui.tr('settings.apply'), 390, 12, 96),
			ui.label('settings-languages-help', browserui.tr('settings.languages-help'),
				ui.rect(14, 52, 472, 40), ui.TextStyle{ size: 12, color: 0x525a66 }),
		]),
	]
}
