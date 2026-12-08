module main

import css
import dom
import layout
import os
import processmetrics
import time

const disable_initial_script_layout_wait = os.getenv('VOX_DISABLE_INITIAL_SCRIPT_LAYOUT_WAIT') == '1'
const initial_script_layout_budget = 16 * time.millisecond

// Native capture already waits for fonts before publishing document pixels.
// Start the selected text faces before geometry, then let their HTML loading
// tasks settle. A forced geometry query still uses the ordinary layout hook.
fn (mut app BrowserApp) prepare_initial_document_layout(width int, height int) {
	native_capture := app.ctx != unsafe { nil } && app.ctx.native_rendering
		&& app.screenshot_path != ''
	if !native_capture || app.layout_tree_only || app.js_runtime != unsafe { nil }
		|| app.document.layout_root != unsafe { nil } {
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
		// Document-only capture already waits for parsing to finish. Give one
		// short, stylesheet-unblocked script a chance to finish before building
		// geometry that its changes could invalidate.
		if os.getenv('VOX_CAPTURE_DOCUMENT_ONLY') == '1' && !disable_initial_script_layout_wait
			&& app.document.has_pending_parsing_blocking_script()
			&& !app.document.has_a_style_sheet_that_is_blocking_scripts() {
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
	app.paint_commands_pending = true
	if app.initial_script_layout_deadline_ns == 0 && processmetrics.instructions_enabled() {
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
	return app.initial_layout_pending && app.document != unsafe { nil }
		&& app.initial_text_fonts_are_loading()
}

fn (mut app BrowserApp) defer_initial_rendering_opportunity(deferred bool) {
	if app.page_model == unsafe { nil } { return }
	mut client := app.page_model.client()
	client.defer_rendering_opportunities(deferred)
}
