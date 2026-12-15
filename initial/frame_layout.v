module main

import css
import dom
import html
import os
import processmetrics
import time

const disable_bbc_initial_font_layout = os.getenv('VOX_DISABLE_BBC_INITIAL_FONT_LAYOUT') == '1'
const disable_initial_script_layout_wait = os.getenv('VOX_DISABLE_INITIAL_SCRIPT_LAYOUT_WAIT') == '1'
const disable_old_reddit_readiness_layout_wait = os.getenv('VOX_DISABLE_OLD_REDDIT_READINESS_LAYOUT_WAIT') == '1'
const retain_initial_image_layout_order = os.getenv('VOX_RETAIN_INITIAL_IMAGE_LAYOUT_ORDER') == '1'
const retain_readiness_background_preload_order = os.getenv('VOX_RETAIN_READINESS_BACKGROUND_PRELOAD_ORDER') == '1'
const initial_readiness_layout_diagnostics = os.getenv('VOX_FRAME_TIMELINE_DIAGNOSTICS') != ''
const disable_initial_deferred_script_wait = os.getenv('VOX_DISABLE_INITIAL_MODULE_LAYOUT_WAIT') == '1'
const initial_script_layout_budget = 16 * time.millisecond

fn (app &BrowserApp) can_wait_for_initial_readiness_layout() bool {
	return $if macos {
		app.ctx != unsafe { nil } && app.ctx.native_rendering && (app.old_reddit_initial_readiness_needs_layout()
			|| app.github_deferred_scripts_before_layout())
	} $else { false }
}

// Buffered image callbacks can request shell layout before the first
// deferred script runs. Give queued scripts or a pending module evaluation
// one frame to make progress. Synchronous geometry still flushes layout.
fn (app &BrowserApp) github_deferred_scripts_before_layout() bool {
	return !disable_initial_deferred_script_wait && app.document != unsafe { nil }
		&& app.js_runtime != unsafe { nil } && app.js_runtime.engine == .libjs
		&& app.document.readiness() == .interactive && site_is_github_http_url(app.document.url)
		&& app.history_scroll_restoration == none && app.document.autofocus_candidates().len == 0
		&& app.document.has_html_parser_end_state()
		&& (app.document.first_script_to_execute_when_parsing_has_finished() != none
			|| html.document_runs_deferred_scripts(app.document))
}

fn (mut app BrowserApp) prepare_initial_layout_and_images(width int, height int) {
	// A buffered image's callback can cause the shell to synchronize layout.
	// Arm readiness and font waits first so that only an explicit DOM geometry
	// query can force layout while the first frame is deferred.
	wait_before_images := !retain_initial_image_layout_order
		&& (app.can_wait_for_initial_readiness_layout() || app.can_prime_bbc_fonts())
	if !wait_before_images { app.finish_initial_ready_image_requests() }
	app.prepare_initial_document_layout(width, height)
	if wait_before_images { app.finish_initial_ready_image_requests() }
}

// Start BBC's selected faces together before laying out its headline grid.
// The interactive window gets at most one frame before falling back. Forced
// geometry queries still enter the ordinary synchronous document hook.
fn (app &BrowserApp) can_prime_bbc_fonts() bool {
	$if !macos { return false }
	if disable_bbc_initial_font_layout || app.js_runtime == unsafe { nil }
		|| app.ctx == unsafe { nil } || !app.ctx.native_rendering
		|| app.document == unsafe { nil } || app.document.url.scheme() !in ['http', 'https']
		|| app.document.url.serialized_host() !in ['bbc.com', 'www.bbc.com'] {
		return false
	}
	return app.history_scroll_restoration == none && app.document.autofocus_candidates().len == 0
}

// Native capture already waits for fonts before publishing document pixels.
// Start the selected text faces before geometry, then let their HTML loading
// tasks settle. A forced geometry query still uses the ordinary layout hook.
fn (mut app BrowserApp) prepare_initial_document_layout(width int, height int) {
	native_capture := app.ctx != unsafe { nil } && app.ctx.native_rendering
		&& app.screenshot_path != ''
	wait_for_readiness := app.can_wait_for_initial_readiness_layout()
	if initial_readiness_layout_diagnostics && app.document != unsafe { nil }
		&& site_is_github_http_url(app.document.url) {
		eprintln('VOX_INITIAL_DEFERRED_SCRIPTS wait=${wait_for_readiness} layout=${app.document.layout_root != unsafe { nil }}'
			+ ' readiness=${app.document.readiness()} active=${html.document_runs_deferred_scripts(app.document)}'
			+ ' modules=${app.document.pending_module_readiness_scripts} queued=${app.document.first_script_to_execute_when_parsing_has_finished() != none}')
	}
	if initial_readiness_layout_diagnostics && app.document != unsafe { nil }
		&& old_reddit_subreddit_listing(app.document.url.serialize()) {
		eprintln('VOX_INITIAL_READINESS_LAYOUT wait=${wait_for_readiness} has_layout=${app.document.layout_root != unsafe { nil }}'
			+ ' readiness=${app.document.readiness()}'
			+ ' event_pending=${html.document_can_dispatch_dom_content_loaded(app.document)}'
			+ ' styles_blocking=${app.document.has_a_style_sheet_that_is_blocking_scripts()}'
			+ ' autofocus=${app.document.autofocus_candidates().len} restoring_scroll=${app.history_scroll_restoration != none}')
	}
	prime_fonts := app.can_prime_bbc_fonts()
	if (!prime_fonts && !wait_for_readiness && (!native_capture || app.js_runtime != unsafe { nil }))
		|| app.layout_tree_only
		|| app.document.layout_root != unsafe { nil } {
		app.relayout(width, height)
		return
	}
	sheet_reads := css.begin_initial_sheet_reads(app.document)
	defer { sheet_reads.finish() }
	app.defer_initial_rendering_opportunity(true)
	app.sync_layout_coordinate_scale()
	app.sync_window_activity()
	viewport_width := if width > 0 { width } else { initial_width }
	viewport_height := if height > app.chrome_height() { height - app.chrome_height() } else { 1 }
	css_width := f64(viewport_width) / app.page_zoom
	css_height := f64(viewport_height) / app.page_zoom
	app.document.set_viewport_rect(dom.Rect{width: css_width, height: css_height})
	$if macos {
		// Select and fetch the initial CSS images while the layout tree is
		// deferred. Later style changes still go through ordinary paint discovery.
		if wait_for_readiness && !retain_readiness_background_preload_order
			&& app.old_reddit_initial_readiness_needs_layout() {
			app.prime_initial_paint_resources(css_width, css_height)
		}
		// Document-only capture already waits for parsing to finish. Give one
		// short, stylesheet-unblocked script a chance to finish before building
		// geometry that its changes could invalidate.
		if wait_for_readiness || (os.getenv('VOX_CAPTURE_DOCUMENT_ONLY') == '1'
			&& !disable_initial_script_layout_wait && app.document.has_pending_parsing_blocking_script()
			&& !app.document.has_a_style_sheet_that_is_blocking_scripts()) {
			app.arm_initial_layout_deadline()
		}
	}
	if app.initial_script_layout_deadline_ns == 0 {
		app.prepare_discussion_viewport(css_width, css_height)
		app.prepare_initial_fonts_and_background()
		if !app.initial_text_fonts_are_loading() {
			app.relayout(width, height)
			return
		}
		if prime_fonts {
			if initial_readiness_layout_diagnostics {
				eprintln('VOX_BBC_INITIAL_FONTS pending before first geometry')
			}
			if !native_capture {
				app.arm_initial_layout_deadline()
			}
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

fn (mut app BrowserApp) arm_initial_layout_deadline() {
	$if macos {
		app.initial_script_layout_deadline_ns = time.sys_mono_now() + initial_script_layout_budget
		C.native_wake_browser_after(int(initial_script_layout_budget / time.millisecond))
	}
}

fn (app &BrowserApp) initial_layout_waits_for_script(now i64) bool {
	return app.initial_layout_pending && now < app.initial_script_layout_deadline_ns
		&& app.document != unsafe { nil } && app.document.layout_root == unsafe { nil }
		&& (app.document.has_pending_parsing_blocking_script() || app.old_reddit_initial_readiness_needs_layout()
			|| app.github_deferred_scripts_before_layout()
			|| (app.can_prime_bbc_fonts() && app.initial_text_fonts_are_loading()))
}

// The listing's ready handlers initialize controls before reading timestamp
// geometry. Give their queued tasks a bounded head start before building the
// first tree. Geometry reads still flush at their normal boundary.
fn (app &BrowserApp) old_reddit_initial_readiness_needs_layout() bool {
	return !disable_old_reddit_readiness_layout_wait && app.js_runtime != unsafe { nil }
		&& app.js_runtime.engine == .libjs && app.document != unsafe { nil }
		&& app.document.readiness() == .interactive
		&& old_reddit_subreddit_listing(app.document.url.serialize())
		&& app.history_scroll_restoration == none && app.document.autofocus_candidates().len == 0
		&& html.document_can_dispatch_dom_content_loaded(app.document)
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
	return app.initial_layout_pending && app.screenshot_path != '' && app.document != unsafe { nil }
		&& app.initial_text_fonts_are_loading()
}

fn (mut app BrowserApp) defer_initial_rendering_opportunity(deferred bool) {
	if app.page_model == unsafe { nil } { return }
	mut client := app.page_model.client()
	client.defer_rendering_opportunities(deferred)
}
