module main

import gg
import sokol.sapp
import ui

$if !vox_ui2 ? {
	fn (mut app BrowserApp) handle_portable_bookmark_event(event &gg.Event) bool {
		$if linux || ui_custom_rendering ? {
			mut owner := unsafe { address_bar_owner }
			owner.app = app
			if ui.embedded_elements_event(event) {
				owner.app = app.active_browser_tab()
				app.note_portable_chrome_input_consumed(event.typ)
				request_browser_frame()
				return true
			}
		}
		return false
	}
}

// GG invokes its typed callbacks after event_fn, even when UI2 consumed the
// event. A chrome shortcut or click can open, close, or select another tab
// before GG dispatches click_fn, char_fn, or keydown_fn to the active tab,
// so record the suppression on the active tab after handling the event.
fn (mut app BrowserApp) note_portable_chrome_input_consumed(kind sapp.EventType) {
	mut target := app.active_browser_tab()
	match kind {
		.key_down { target.suppress_next_key_for_chrome = true }
		.char { target.suppress_next_character_for_chrome = true }
		.mouse_down { target.suppress_next_click_for_chrome = true }
		else {}
	}
}
