module main

import css
import dom
import html
import layout
import os
import processmetrics
import time

const disable_initial_script_layout_wait = os.getenv('VOX_DISABLE_INITIAL_SCRIPT_LAYOUT_WAIT') == '1'
const retain_layout_before_ready_head_script = os.getenv('VOX_RETAIN_LAYOUT_BEFORE_READY_HEAD_SCRIPT') == '1'
const initial_script_layout_budget = 16 * time.millisecond

fn (app &BrowserApp) head_script_can_resume_before_layout() bool {
	if disable_initial_script_layout_wait || retain_layout_before_ready_head_script {
		return false
	}
	script := app.document.pending_parsing_blocking_script() or { return false }
	if app.document.body() != none || app.document.has_a_style_sheet_that_is_blocking_scripts() {
		return false
	}
	return html.html_script_element_is_ready_to_be_parser_executed(script)
		|| app.can_deliver_blocking_script_responses()
}

// Give a paused head parser one frame to make progress before initial layout.
// Native capture can also let the selected fonts settle before building geometry.
fn (mut app BrowserApp) prepare_initial_document_layout(width int, height int) {
	if app.ctx == unsafe { nil } || !app.ctx.native_rendering || app.layout_tree_only
		|| app.document.layout_root != unsafe { nil } {
		app.relayout(width, height)
		return
	}
	capture_waits_for_fonts := app.screenshot_path != '' && app.js_runtime == unsafe { nil }
	mut wait_for_script := false
	$if macos {
		capture_waits_for_script := capture_waits_for_fonts && os.getenv('VOX_CAPTURE_DOCUMENT_ONLY') == '1'
			&& !disable_initial_script_layout_wait && app.document.has_pending_parsing_blocking_script()
			&& !app.document.has_a_style_sheet_that_is_blocking_scripts()
		head_can_progress := app.head_script_can_resume_before_layout()
		wait_for_script = head_can_progress || capture_waits_for_script
		if head_can_progress && !capture_waits_for_script && processmetrics.instructions_enabled() {
			eprintln('Vox initial layout: yielding to a pending head script')
		}
	}
	if !capture_waits_for_fonts && !wait_for_script {
		app.relayout(width, height)
		return
	}
	app.defer_initial_rendering_opportunity(true)
	app.sync_layout_coordinate_scale()
	app.sync_window_activity()
	viewport_width := if width > 0 { width } else { initial_width }
	viewport_height := if height > app.chrome_height() { height - app.chrome_height() } else { 1 }
	app.document.set_viewport_rect(dom.Rect{
		width: f64(viewport_width) / app.page_zoom
		height: f64(viewport_height) / app.page_zoom
	})
	$if macos {
		if wait_for_script {
			app.initial_script_layout_deadline_ns = time.sys_mono_now() + initial_script_layout_budget
			C.native_wake_browser_after(int(initial_script_layout_budget / time.millisecond))
		}
	}
	if app.initial_script_layout_deadline_ns == 0 {
		layout.prepare_initial_document_fonts(app.document)
		if !app.initial_text_fonts_are_loading() {
			app.relayout(width, height)
			return
		}
	}
	app.viewport_width = viewport_width
	app.viewport_height = viewport_height
	app.applied_page_zoom = app.page_zoom
	app.content_height = viewport_height
	app.initial_layout_pending = true
	app.initial_capture_font_layout_pending = capture_waits_for_fonts
	app.paint_commands_pending = true
	if capture_waits_for_fonts && !wait_for_script && processmetrics.instructions_enabled() {
		eprintln('Vox initial font layout: capture geometry deferred until requested faces settle')
	}
	if app.frame_preparation_depth == 0 { request_browser_frame() }
}

fn (app &BrowserApp) initial_layout_waits_for_script(now i64) bool {
	return app.initial_layout_pending && now < app.initial_script_layout_deadline_ns
		&& app.document != unsafe { nil } && app.document.layout_root == unsafe { nil }
		&& app.document.has_pending_parsing_blocking_script()
}

fn (app &BrowserApp) initial_text_fonts_are_loading() bool {
	owner := app.document.existing_font_face_set() or { return false }
	if owner.font_face_set_record() == unsafe { nil } { return false }
	fonts := unsafe { &css.FontFaceSet(owner.font_face_set_record()) }
	// The ready promise also waits for layout. Only outstanding face requests
	// can hold initial geometry, otherwise capture would deadlock on itself.
	return fonts.loading_fonts().len > 0
}

fn (app &BrowserApp) initial_layout_waits_for_fonts() bool {
	return app.initial_layout_pending && app.initial_capture_font_layout_pending
		&& app.document != unsafe { nil }
		&& app.initial_text_fonts_are_loading()
}

fn (mut app BrowserApp) defer_initial_rendering_opportunity(deferred bool) {
	if app.page_model == unsafe { nil } { return }
	mut client := app.page_model.client()
	client.defer_rendering_opportunities(deferred)
}
