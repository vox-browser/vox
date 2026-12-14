module main

import os
import platform
import sokol.sapp
import time

$if linux {
	#include "@VMODROOT/native/include/native_sokol_image_pool.h"

	fn C.sapp_set_present_on_demand(bool) bool
	fn C.sapp_request_present()
}

$if linux || windows {
	#include "@VMODROOT/native/include/native_browser_portable.h"

	fn (mut app App) capture_portable_screenshot(path string) {
		seconds := os.getenv_opt('SCREENSHOT_SETTLE_SECONDS') or { '2' }
		// A request made during a frame must survive the frame's scratch arena.
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		app.portable_screenshot.schedule(path, time.sys_mono_now(), i64(seconds.f64() * time.second))
	}

	fn (mut app BrowserApp) finish_portable_frame() {
		// Ordinary frames need neither a capture deadline nor a clock sample.
		if app.application.portable_screenshot.pending == none { return }
		// A timed-out interactive capture no longer owns the pending write.
		if app.screenshot_path == '' {
			app.application.portable_screenshot.pending = none
			return
		}
		path := app.application.portable_screenshot.ready_path(time.sys_mono_now()) or { return }
		app.application.portable_screenshot.pending = none
		sapp.screenshot_png(path) or {
			if app.screenshot_interactive {
				app.complete_browser_screenshot(false, err.msg())
				request_browser_frame()
			} else {
				eprintln('Vox screenshot: ${err.msg()}')
				exit(1)
			}
			return
		}
		if app.screenshot_interactive {
			app.complete_browser_screenshot(true, '')
			request_browser_frame()
			return
		}
		exit(0)
	}

	fn pump_portable_browser_events() {
		platform.pump_native_events(0)
	}
}
