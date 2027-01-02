module main

import gg
import os
import time

const disable_idle_frame_skip = os.getenv('VOX_DISABLE_IDLE_FRAME_SKIP') == '1'
// '1' reports to stderr; any other value names a file to append to, because a
// Windows GUI process often has no usable stderr.
const idle_frame_diagnostics = os.getenv('VOX_IDLE_FRAME_DIAGNOSTICS')

// Repaint at this interval even without a request. It bounds how long a
// portable control that changed without asking for a frame can look stale.
const idle_frame_refresh_ns = i64(500 * time.millisecond)

// Everything that decides the next portable frame's pixels, like the macOS
// stationary raster's key. Document changes, including animation steps, advance
// its paint revision; input and browser chrome request a repaint.
struct IdleFrameKey {
	page             u64
	repaint_requests int
	// Live canvases, videos and frames can change without a new display list.
	live_wakes       int
	document         u64
	revision         u64
	paint_generation u64
	width            int
	height           int
	scroll_y         f64
	page_zoom        f64
	page_top         f64
	scrollbars       f64
}

struct IdleFrameState {
mut:
	painted     bool
	key         IdleFrameKey
	painted_at  i64
	drawn       u64
	skipped     u64
	reported_at i64
	replay_ns   i64
}

// Report whether the displayed frame is still current. Otherwise record the
// frame that is about to be drawn: requests made while drawing it stay pending.
fn (mut state IdleFrameState) unchanged(key IdleFrameKey, now i64) bool {
	if state.painted && state.key == key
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

// The refresh interval runs from the end of a replay. Timed from its start, a
// page that takes longer than the interval to draw would never be skipped.
fn (mut state IdleFrameState) finish_replay(now i64) {
	state.replay_ns += now - state.painted_at
	state.painted_at = now
}

fn report_idle_frame(message string) {
	if idle_frame_diagnostics == '1' {
		eprintln(message)
		return
	}
	mut file := os.open_append(idle_frame_diagnostics) or { return }
	file.writeln(message) or {}
	file.close()
}

$if windows {
	fn C.native_browser_wakes() i32
	fn C.native_request_browser_repaint()
	fn C.native_browser_repaint_requests() i32

	const portable_idle_frames = &IdleFrameState{}

	// Sokol calls the frame function at every display refresh. Replaying an
	// unchanged page there rasterizes and uploads all of its pixels again.
	fn (app &BrowserApp) portable_frame_is_unchanged(window gg.Size) bool {
		if disable_idle_frame_skip || app.screenshot_path != '' || app.scroll_profile.enabled
			|| !app.initial_window_frame_presented
			|| (app.document != unsafe { nil } && !app.document_presented) {
			if idle_frame_diagnostics != '' {
				report_idle_frame('VOX_IDLE_FRAME ineligible window_presented=${app.initial_window_frame_presented} document=${app.document != unsafe { nil }} document_presented=${app.document_presented}')
			}
			return false
		}
		mut state := unsafe { portable_idle_frames }
		now := time.sys_mono_now()
		live := app.document != unsafe { nil } && !stationary_document_raster_eligible(app.paint_commands)
		unchanged := state.unchanged(IdleFrameKey{
			page:             u64(voidptr(app))
			repaint_requests: int(C.native_browser_repaint_requests())
			live_wakes:       if live { int(C.native_browser_wakes()) } else { 0 }
			document:         if app.document != unsafe { nil } { u64(app.document.unique_id().value()) } else { 0 }
			revision:         app.stationary_document_revision()
			paint_generation: app.paint_generation
			width:            window.width
			height:           window.height
			scroll_y:         app.scroll_y
			page_zoom:        app.page_zoom
			page_top:         f64(app.page_top())
			scrollbars:       f64(app.overlay_scrollbars.paint_opacity)
		}, now)
		if idle_frame_diagnostics != '' && now - state.reported_at >= i64(time.second) {
			report_idle_frame('VOX_IDLE_FRAME drawn=${state.drawn} skipped=${state.skipped} replay_ms=${state.replay_ns / time.millisecond} live=${live} loading=${app.browser_document_loading()} repaints=${C.native_browser_repaint_requests()} wakes=${C.native_browser_wakes()} revision=${app.stationary_document_revision()} generation=${app.paint_generation}')
			state.reported_at = now
		}
		return unchanged
	}
	fn finish_portable_idle_replay() {
		mut state := unsafe { portable_idle_frames }
		state.finish_replay(time.sys_mono_now())
	}
}
