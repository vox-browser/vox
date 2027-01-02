module main

import css
import gg
import os
import time

const disable_idle_frame_skip = os.getenv('VOX_DISABLE_IDLE_FRAME_SKIP') == '1'
const idle_frame_diagnostics = os.getenv('VOX_IDLE_FRAME_DIAGNOSTICS') == '1'

// Repaint at this interval even without a request. It bounds how long a
// portable control that changed without asking for a frame can look stale.
const idle_frame_refresh_ns = i64(500 * time.millisecond)

// Everything that decides the next portable frame's pixels. Document changes
// advance the paint generation; chrome, media and timers request a frame.
struct IdleFrameKey {
	page             u64
	requests         int
	paint_generation u64
	width            int
	height           int
	scroll_y         f64
	page_zoom        f64
}

struct IdleFrameState {
mut:
	painted     bool
	key         IdleFrameKey
	painted_at  i64
	drawn       u64
	skipped     u64
	reported_at i64
}

// Report whether the displayed frame is still current. Otherwise record the
// frame that is about to be drawn: requests made while drawing it stay pending.
fn (mut state IdleFrameState) unchanged(key IdleFrameKey, animating bool, now i64) bool {
	if state.painted && !animating && state.key == key
		&& now - state.painted_at < idle_frame_refresh_ns {
		state.skipped++
		return true
	}
	state.painted = true
	state.key = key
	state.painted_at = now
	state.drawn++
	return false
}

$if windows {
	fn C.native_browser_frame_requests() i32

	const portable_idle_frames = &IdleFrameState{}

	// Sokol calls the frame function at every display refresh. Replaying an
	// unchanged page there rasterizes and uploads all of its pixels again.
	fn (app &BrowserApp) portable_frame_is_unchanged(window gg.Size) bool {
		if disable_idle_frame_skip || app.screenshot_path != '' || app.scroll_profile.enabled
			|| !app.initial_window_frame_presented
			|| (app.document != unsafe { nil } && !app.document_presented) {
			return false
		}
		mut state := unsafe { portable_idle_frames }
		now := time.sys_mono_now()
		animating := app.document != unsafe { nil }
			&& css.document_has_clock_driven_css_animations(app.document)
		unchanged := state.unchanged(IdleFrameKey{
			page:             u64(voidptr(app))
			requests:         int(C.native_browser_frame_requests())
			paint_generation: app.paint_generation
			width:            window.width
			height:           window.height
			scroll_y:         app.scroll_y
			page_zoom:        app.page_zoom
		}, animating, now)
		if idle_frame_diagnostics && now - state.reported_at >= i64(time.second) {
			eprintln('VOX_IDLE_FRAME drawn=${state.drawn} skipped=${state.skipped} animating=${animating} loading=${app.browser_document_loading()} requests=${C.native_browser_frame_requests()} generation=${app.paint_generation}')
			state.reported_at = now
		}
		return unchanged
	}
}
