module main

import os

const disable_initial_image_completions = os.getenv('VOX_DISABLE_INITIAL_IMAGE_COMPLETIONS') != ''
const initial_image_completion_diagnostics = os.getenv('VOX_INITIAL_IMAGE_COMPLETION_DIAGNOSTICS') != ''
const disable_initial_background_completions = os.getenv('VOX_DISABLE_INITIAL_BACKGROUND_COMPLETIONS') != ''
const initial_background_completion_diagnostics = os.getenv('VOX_INITIAL_BACKGROUND_COMPLETION_DIAGNOSTICS') != ''
const retain_initial_background_completion_order = os.getenv('VOX_RETAIN_INITIAL_BACKGROUND_COMPLETION_ORDER') != ''

const retain_initial_image_replay_layout = os.getenv('VOX_RETAIN_INITIAL_IMAGE_REPLAY_LAYOUT') == '1'

// During GitHub installation an image callback can replay script changes
// and ask the shell for the same layout the caller is about to perform.
// Use the background adoption guard only around this synchronous drain.
// Document geometry reads still flush, and no image or event is postponed.
fn (mut app BrowserApp) finish_images_before_initial_layout() {
	if retain_initial_image_replay_layout || app.frame_preparation_depth == 0
		|| app.initial_layout_pending || app.adopting_initial_background_results
		|| app.layout_tree_only || app.document == unsafe { nil } || app.document.layout_root != unsafe { nil }
		|| app.js_runtime == unsafe { nil } || app.js_runtime.engine != .libjs
		|| !site_is_github_http_url(app.document.url) || app.history_scroll_restoration != none
		|| app.document.autofocus_candidates().len != 0 {
		app.finish_initial_ready_image_requests()
		return
	}
	app.adopting_initial_background_results = true
	defer { app.adopting_initial_background_results = false }
	app.finish_initial_ready_image_requests()
	if initial_image_completion_diagnostics {
		eprintln('VOX_INITIAL_IMAGE_REPLAY layout=${app.document.layout_root != unsafe { nil }}')
	}
}

// Image fetches overlap script/binding setup. Consume only responses already
// buffered on the owning thread, before constructing the first geometry. The
// ordinary completion path retains decoding, events, pending callback replay
// and failures; a slow image still completes on a later frame.
fn (mut app BrowserApp) finish_initial_ready_image_requests() {
	if disable_initial_image_completions || app.document == unsafe { nil }
		|| app.document.layout_root != unsafe { nil } { return }
	loader := app.image_request_loader or { return }
	if voidptr(loader.document) != voidptr(app.document) || loader.results.len == 0 { return }
	ready := loader.results.len
	app.poll_browser_image_requests()
	app.poll_javascript_tasks()
	if initial_image_completion_diagnostics {
		eprintln('VOX_INITIAL_IMAGE_COMPLETIONS ready=${ready}')
	}
}

// Background requests started during style preparation can finish while the
// first geometry is being built. Apply their ordinary completion path before
// recording that frame, rather than recording unavailable images and rebuilding
// its paint commands on the next frame. This never waits for network work.
fn (mut app BrowserApp) finish_initial_ready_background_requests() {
	if disable_initial_background_completions || app.document == unsafe { nil }
		|| app.document_presented || app.frame_preparation_depth == 0
		|| app.document.layout_root == unsafe { nil }
		|| app.background_resource_results.len == 0 { return }
	ready := app.background_resource_results.len
	app.poll_background_resources()
	if initial_background_completion_diagnostics {
		eprintln('VOX_INITIAL_BACKGROUND_COMPLETIONS ready=${ready}')
	}
}

// A first geometry deferred for a parser-blocking script is built after that
// script ran, when responses requested at installation, such as an <img>
// SVG, are often already buffered. Their ordinary completion after that
// geometry laid the page out again (6-8 ms for the Hacker News logo). Adopt
// them through the same completion path first; a relayout it requests is
// the one the caller is about to perform. Never waits for network work.
fn (mut app BrowserApp) adopt_ready_background_results_before_initial_geometry() {
	if retain_initial_background_completion_order || app.document == unsafe { nil }
		|| app.document.layout_root != unsafe { nil } || app.adopting_initial_background_results
		|| app.background_resource_results.len == 0 { return }
	ready := app.background_resource_results.len
	app.adopting_initial_background_results = true
	app.poll_background_resources()
	app.adopting_initial_background_results = false
	if initial_background_completion_diagnostics {
		eprintln('VOX_INITIAL_BACKGROUND_COMPLETIONS before_geometry ready=${ready}')
	}
}

