module main

import os
import time
import ui

// A screenshot requested from the browser UI reuses the capture readiness
// machinery of the --screenshot launch mode, but the browser keeps running
// after the PNG is written.
const interactive_screenshot_timeout_ns = i64(30_000_000_000)

fn browser_screenshot_file_name(stamp i64) string {
	return 'vox-screenshot-${stamp}.png'
}

fn browser_screenshot_directory() string {
	home := os.home_dir()
	downloads := os.join_path(home, 'Downloads')
	return if os.is_dir(downloads) { downloads } else { home }
}

fn browser_screenshot_default_path(stamp i64) string {
	return os.join_path(browser_screenshot_directory(), browser_screenshot_file_name(stamp))
}

fn interactive_screenshot_expired(deadline_ns i64, now_ns i64) bool {
	return deadline_ns != 0 && now_ns >= deadline_ns
}

// request_browser_screenshot enters the same capture mode as a --screenshot
// launch. The frame loop waits for the document to settle, then the platform
// capture writes `path` and complete_browser_screenshot leaves capture mode.
fn (mut app BrowserApp) request_browser_screenshot(path string, copy_to_clipboard bool, now_ns i64) bool {
	if path == '' || app.screenshot_path != '' {
		return false
	}
	app.screenshot_path = path
	app.screenshot_scheduled = false
	app.screenshot_scroll_applied = false
	app.screenshot_scroll_awaits_content = false
	app.screenshot_initial_viewport_ready = false
	app.screenshot_interactive = true
	app.screenshot_copy_to_clipboard = copy_to_clipboard
	app.screenshot_deadline_ns = now_ns + interactive_screenshot_timeout_ns
	return true
}

// The native clipboard writes an image where the UI backend provides it. The
// text fallback at least leaves the saved file's path on the clipboard.
fn copy_screenshot_to_clipboard(path string) bool {
	$if macos || linux || ui_custom_rendering ? {
		if ui.save_clipboard_image_png(path) {
			return true
		}
		ui.copy_embedded_text(path)
	}
	return false
}

fn (mut app BrowserApp) complete_browser_screenshot(saved bool, failure string) {
	if !app.screenshot_interactive {
		return
	}
	path := app.screenshot_path
	copy := app.screenshot_copy_to_clipboard
	app.screenshot_path = ''
	app.screenshot_scheduled = false
	app.screenshot_interactive = false
	app.screenshot_copy_to_clipboard = false
	app.screenshot_deadline_ns = 0
	app.screenshot_scroll_applied = false
	app.screenshot_scroll_awaits_content = false
	app.screenshot_initial_viewport_ready = false
	app.status = if !saved {
		if failure == '' { 'Screenshot failed' } else { 'Screenshot failed: ${failure}' }
	} else if copy && copy_screenshot_to_clipboard(path) {
		'Screenshot copied to the clipboard'
	} else {
		'Screenshot saved: ${path}'
	}
}

fn (mut app BrowserApp) save_browser_screenshot() {
	if app.screenshot_path != '' {
		return
	}
	stamp := time.now().unix()
	mut path := browser_screenshot_default_path(stamp)
	if ui.file_dialog_supported() {
		chosen := ui.save_file_dialog(
			title:     'Save Screenshot'
			directory: browser_screenshot_directory()
			filename:  browser_screenshot_file_name(stamp)
			filters:   [ui.FileDialogFilter{ name: 'PNG image', extensions: ['png'] }]
		)
		if chosen.len == 0 {
			return
		}
		path = chosen[0]
	}
	if app.request_browser_screenshot(path, false, i64(time.sys_mono_now())) {
		request_browser_frame()
	}
}

fn (mut app BrowserApp) copy_browser_screenshot() {
	if app.screenshot_path != '' {
		return
	}
	path := os.join_path(os.temp_dir(), browser_screenshot_file_name(time.now().unix()))
	if app.request_browser_screenshot(path, true, i64(time.sys_mono_now())) {
		request_browser_frame()
	}
}
