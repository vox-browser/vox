module main

import ui2

$if vox_ui2 ? {
	import macos
	import sokol.sapp
}

$if macos {
	import browserwindow
}

struct AddressBarOwner {
mut:
	app &BrowserApp = unsafe { nil }
}

const address_bar_owner = &AddressBarOwner{}

fn (mut app BrowserApp) prepare_window_chrome(omit_capture_chrome bool) {
	if !omit_capture_chrome {
		app.mount_address_bar()
		return
	}
	$if vox_ui2 && macos ? {
		// A document-only capture still uses the same full-size content view.
		// Keep its cropped viewport geometry without creating toolbar controls,
		// menus or the loading and memory indicator timers.
		parent := macos.msg_id(sapp.macos_get_window(), 'contentView')
		browserwindow.prepare_chrome_window(voidptr(parent))
	}
}

fn (mut app BrowserApp) mount_address_bar() {
	$if vox_ui2 ? {
		if app.chrome_height() == 0 { return }
		window := sapp.macos_get_window()
		parent := macos.msg_id(window, 'contentView')
		mut owner := unsafe { address_bar_owner }
		owner.app = app
		size := browser_window_size()
		app.mount_ui2_chrome(voidptr(parent), size.width, size.height) or {
			panic(err)
		}
	}
}

fn (mut app BrowserApp) unmount_address_bar() {
	stop_browser_update_check()
	app.stop_browser_tab_loading_animation()
	app.stop_browser_memory_chrome()
	if app.tabs != unsafe { nil } {
		for mut tab in app.tabs.pages {
			tab.stop_browser_tab_loading_animation()
			tab.stop_browser_memory_chrome()
		}
	}
	$if vox_ui2 ? {
		if !app.native_address_bar { return }
		mut tab := app.active_browser_tab()
		tab.dismiss_browser_popup()
		close_browser_settings()
		ui2.remove_embedded_panel('settings')
		$if macos { browserwindow.restore_chrome_window() }
		ui2.unmount_embedded_browser()
		mut owner := unsafe { address_bar_owner }
		owner.app = unsafe { nil }
		app.native_address_bar = false
	}
	// Unmounting can deliver a final UI event that refreshes the chrome.
	app.stop_browser_tab_loading_animation()
}

fn (mut app BrowserApp) resize_address_bar(width int) {
	$if vox_ui2 ? {
		if app.native_address_bar {
			app.update_browser_chrome(width, app.browser_chrome.height)
		}
	}
}

fn (app &BrowserApp) sync_address_bar() {
	// The field now shows an address the user did not type.
	app.close_address_suggestions()
	$if linux || ui2_custom_rendering ? {
		if app.is_active_browser_tab() { ui2.set_text('address', app.address) }
	}
	$if vox_ui2 ? {
		if app.native_address_bar && app.is_active_browser_tab() {
			ui2.set_text('address', app.address)
		}
	}
}

fn (mut app BrowserApp) focus_address_bar() {
	app.address_active = true
	app.address_select = true
	app.address_cursor = app.address.runes().len
	$if linux || ui2_custom_rendering ? {
		ui2.select_embedded_textbox('address')
	}
	$if vox_ui2 ? {
		if app.native_address_bar { ui2.select_embedded_textbox('address') }
	}
}

fn (mut app BrowserApp) blur_address_bar() {
	$if linux || ui2_custom_rendering ? {
		ui2.blur_embedded_textbox()
	}
	app.address_active = false
	app.address_select = false
	app.close_address_suggestions()
	$if vox_ui2 ? {
		if app.native_address_bar { ui2.blur_embedded_textbox() }
	}
	// Remove a closed dropdown now rather than at the next frame.
	if app.browser_ui_ != unsafe { nil } && app.browser_chrome.ui_version != app.browser_ui_.version
		&& app.is_active_browser_tab() {
		app.update_browser_chrome(app.browser_chrome.width, app.browser_chrome.height)
	}
}

fn (mut app BrowserApp) submit_address_bar() {
	$if vox_ui2 ? {
		if app.native_address_bar { app.address = ui2.text('address') }
	}
	$if linux || ui2_custom_rendering ? {
		app.address = ui2.text('address')
	}
	destination := app.address.trim_space()
	if destination == '' { return }
	// A completed or selected suggestion opens its own destination.
	target := app.address_suggestion_target(app.address) or { destination }
	app.blur_address_bar()
	app.navigate(target, true)
	request_browser_frame()
}

fn (mut app BrowserApp) cancel_address_bar() {
	if app.history_index >= 0 && app.history_index < app.history.len {
		address := app.history[app.history_index].url
		app.address = if is_browser_new_tab_url(address) { '' } else { address }
	}
	app.sync_address_bar()
	app.blur_address_bar()
}

$if vox_ui2 ? {
	fn address_bar_event(event string) { browser_ui_event(event) }

	fn address_bar_shortcut(owner voidptr, action int) {
		mut shell := unsafe { &BrowserApp(owner) }
		mut app := shell.active_browser_tab()
		match action {
			0 { app.focus_address_bar() }
			1 { app.reload() }
			2 { app.cancel_address_bar() }
			3 { app.toggle_browser_debug() }
			4 { app.activate_tab_chrome('tab-new') }
			5 { app.activate_tab_chrome('tab-close') }
			6 { app.activate_tab_chrome('tab-next') }
			7 { app.activate_tab_chrome('tab-previous') }
			8 { app.activate_tab_chrome('tab-last') }
			9...16 { app.activate_tab_chrome('tab-select:${action - 9}') }
			17 { app.activate_browser_zoom('zoom-in') }
			18 { app.activate_browser_zoom('zoom-out') }
			19 { app.activate_browser_zoom('zoom-reset') }
			20 { app.open_browser_history() }
			21 { app.activate_browser_bookmarks('bookmarks-toggle') }
			22 { app.activate_browser_bookmarks('bookmark-add') }
			else {}
		}

		request_browser_frame()
	}
}
