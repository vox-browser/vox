module main

import browserjs
import css
import dom
import gg
import html
import layout
import os
import page
import time

fn initial_capture_font_fixture() (&BrowserApp, &css.FontFaceSet, &css.FontFaceObject) {
	mut document := html.parse_document('<!doctype html><style>html,body{margin:0}#target{width:70px;height:20px;background:green}</style><p id="target">Initial font layout</p>')
	mut fonts := css.css_style_computer_for(document).font_face_set_
	face := &css.FontFaceObject{family_:'PendingCaptureFixture',status_:.loading}
	fonts.add(face) or { panic(err) }
	assert fonts.loading_fonts().len == 1
	return &BrowserApp{
		document:document
		ctx:&gg.Context{native_rendering:true}
		screenshot_path:'unused-capture.png'
	}, fonts, face
}

fn complete_initial_capture_font(mut fonts css.FontFaceSet, mut face css.FontFaceObject) {
	fonts.loading_fonts_.clear()
	face.status_ = .loaded
}

fn test_capture_defers_initial_geometry_until_face_requests_settle_without_waiting_for_ready() {
	mut app, mut fonts, mut face := initial_capture_font_fixture()
	defer { app.document.finalize() }
	app.begin_frame_preparation()
	app.prepare_initial_document_layout(320,240 + app.chrome_height())
	assert app.initial_layout_pending
	assert app.document.layout_engine_handle() == unsafe { nil }
	assert app.document.cached_display_list() == none
	assert capture_retry_needs_frame(voidptr(app)) == 0
	app.finish_frame_preparation()
	assert app.initial_layout_pending
	assert !app.document_pixels_ready_for_frame()
	assert app.document.layout_engine_handle() == unsafe { nil }
	complete_initial_capture_font(mut fonts, mut face)
	// The ready promise still depends on layout; it must not hold geometry.
	assert fonts.status() == .loading
	app.begin_frame_preparation()
	app.finish_frame_preparation()
	assert !app.initial_layout_pending
	assert app.document.layout_is_up_to_date()
	assert app.document.cached_display_list() != none
	assert app.paint_generation == 1
	assert app.document.get_element_by_id('target')?.get_bounding_client_rect().width == 70
}

fn test_forced_geometry_bypasses_a_withheld_capture_opportunity_in_nested_preparation() {
	mut app, mut fonts, mut face := initial_capture_font_fixture()
	defer { app.document.finalize() }
	app.page_model = page.Page.create(1) or { panic(err) }
	app.document.set_page(unsafe { &dom.Page(app.page_model) })
	app.begin_frame_preparation()
	app.begin_frame_preparation()
	app.prepare_initial_document_layout(320,240 + app.chrome_height())
	assert !app.page_model.client().has_rendering_opportunity()
	assert app.document.get_element_by_id('target')?.get_bounding_client_rect().width == 70
	assert app.document.layout_is_up_to_date()
	app.finish_frame_preparation()
	// A geometry consumer can flush fallback layout without making the fonts
	// ready for capture. Keep the host opportunity withheld until they settle.
	assert app.initial_layout_pending
	assert app.frame_preparation_depth == 1
	assert !app.page_model.client().has_rendering_opportunity()
	assert capture_retry_needs_frame(voidptr(app)) == 0
	complete_initial_capture_font(mut fonts, mut face)
	app.finish_frame_preparation()
	assert !app.initial_layout_pending
	assert app.page_model.client().has_rendering_opportunity()
	assert app.paint_generation == 1
}

fn test_capture_withholds_a_rendering_grant_already_queued_before_document_installation() {
	mut app, mut fonts, mut face := initial_capture_font_fixture()
	defer { app.document.finalize() }
	app.page_model = page.Page.create(1) or { panic(err) }
	mut client := app.page_model.client()
	client.set_manual_rendering_opportunities(true)
	client.rendering_opportunity(time.sys_mono_now(), 16)
	assert client.has_rendering_opportunity()
	app.begin_frame_preparation()
	app.prepare_initial_document_layout(320,240 + app.chrome_height())
	app.deliver_rendering_opportunity(time.sys_mono_now(), 16)
	assert !client.has_rendering_opportunity()
	complete_initial_capture_font(mut fonts, mut face)
	app.deliver_rendering_opportunity(time.sys_mono_now(), 16)
	assert !client.has_rendering_opportunity()
	app.finish_frame_preparation()
	assert client.has_rendering_opportunity()
	assert !app.initial_layout_pending
}

fn test_background_capture_installation_completes_in_its_next_ready_frame() {
	mut app, mut fonts, mut face := initial_capture_font_fixture()
	defer { app.document.finalize() }
	app.prepare_initial_document_layout(320,240 + app.chrome_height())
	assert app.initial_layout_pending
	assert !app.document_pixels_ready_for_frame()
	complete_initial_capture_font(mut fonts, mut face)
	app.begin_frame_preparation()
	app.finish_frame_preparation()
	assert !app.initial_layout_pending
	assert app.paint_generation == 1
}

fn test_initial_font_layout_keeps_navigation_scripted_tree_and_portable_callers_synchronous() {
	for kind in ['navigation','scripted','tree-dump','portable','existing-geometry'] {
		mut app, _, _ := initial_capture_font_fixture()
		defer { app.document.finalize() }
		if kind == 'navigation' { app.screenshot_path = '' }
		if kind == 'scripted' { app.js_runtime = browserjs.Runtime.create() }
		if kind == 'tree-dump' { app.layout_tree_only = true }
		if kind == 'portable' { app.ctx = unsafe { nil } }
		if kind == 'existing-geometry' { app.relayout(320,240 + app.chrome_height()) }
		app.begin_frame_preparation()
		app.prepare_initial_document_layout(320,240 + app.chrome_height())
		assert !app.initial_layout_pending
		assert app.document.layout_is_up_to_date()
		app.finish_frame_preparation()
		if app.js_runtime != unsafe { nil } { app.js_runtime.close() }
	}
}

fn test_completed_local_css_faces_do_not_defer_initial_capture_layout() {
	$if macos {
		mut document := html.parse_document('<!doctype html><style>@font-face{font-family:InitialFace;src:url("file:///System/Library/Fonts/Supplemental/Arial.ttf")}html{font-family:InitialFace,sans-serif}</style><p>Initial face</p>')
		defer { document.finalize() }
		mut app := BrowserApp{document:document,ctx:&gg.Context{native_rendering:true},screenshot_path:'unused-capture.png'}
		app.begin_frame_preparation()
		app.prepare_initial_document_layout(320,240 + app.chrome_height())
		fonts := css.css_style_computer_for(document).font_face_set_
		assert fonts.set_entries().len == 1
		assert fonts.set_entries()[0].status() == .loaded
		assert !app.initial_layout_pending
		assert document.layout_is_up_to_date()
		app.finish_frame_preparation()
		assert app.paint_generation == 1
	}
}

fn test_document_capture_waits_briefly_for_the_initial_parser_blocking_script() {
	$if !macos { return }
	previous := os.getenv_opt('VOX_CAPTURE_DOCUMENT_ONLY')
	os.setenv('VOX_CAPTURE_DOCUMENT_ONLY', '1', true)
	defer {
		if value := previous { os.setenv('VOX_CAPTURE_DOCUMENT_ONLY', value, true) }
		else { os.unsetenv('VOX_CAPTURE_DOCUMENT_ONLY') }
	}
	for completes in [true, false] {
		mut document := html.parse_document('<!doctype html><p>Initial layout</p><script id="pending"></script>')
		defer { document.finalize() }
		script := document.get_element_by_id('pending')?
		document.set_pending_parsing_blocking_script(unsafe { &dom.HTMLScriptElement(script) })
		mut app := BrowserApp{
			document: document
			ctx: &gg.Context{native_rendering: true}
			screenshot_path: 'unused-capture.png'
		}
		app.begin_frame_preparation()
		app.prepare_initial_document_layout(320, 240 + app.chrome_height())
		assert app.initial_layout_pending
		deadline := app.initial_script_layout_deadline_ns
		assert deadline > 0
		assert app.initial_layout_waits_for_script(deadline - 1)
		assert !app.initial_layout_waits_for_script(deadline)
		assert document.layout_root == unsafe { nil }
		app.initial_script_layout_deadline_ns = time.sys_mono_now() + time.second
		app.finish_frame_preparation()
		assert app.initial_layout_pending
		assert document.layout_root == unsafe { nil }
		if completes {
			_ = document.take_pending_parsing_blocking_script()
		} else {
			app.initial_script_layout_deadline_ns = 1
		}
		app.begin_frame_preparation()
		app.finish_frame_preparation()
		assert !app.initial_layout_pending
		assert document.layout_root != unsafe { nil }
	}
}

fn test_old_reddit_readiness_wait_preserves_forced_geometry_and_deadline() {
	$if !macos { return }
	for completion in ['geometry', 'readiness', 'deadline'] {
		address := dom.URL{value: 'https://old.reddit.com/r/voxtest/'}
		mut document := html.parse_document_with_url('<!doctype html><p id="probe" style="width:70px">Initial layout</p>', address)
		defer { document.finalize() }
		_ = html.WindowModel.create_top_level(document, none, 'initial-readiness-layout')!
		layout.install_document_layout_hook(document)
		document.detach_parser()
		document.set_ready_to_run_scripts()
		html.HTMLParser.the_end(document, none)
		assert html.document_can_dispatch_dom_content_loaded(document)
		mut app := BrowserApp{
			document: document
			ctx: &gg.Context{native_rendering: true}
			js_runtime: browserjs.Runtime.create_with_engine(.libjs)
		}
		defer { app.js_runtime.close() }
		image_url := 'https://old.reddit.com/fixture.png'
		mut loader := new_browser_image_request_loader(document, map[string]PreloadedResource{})
		completed := chan bool{cap: 1}
		loader.pending[address.serialize() + '\n' + image_url] = [fn [completed] (decoded ?html.DecodedImageData) {
			completed <- decoded == none
		}]
		if refill_image_queue_on_main { loader.transfers.active = 1 }
		loader.results <- PreloadedResource{url: image_url, source_url: address.serialize(), error: 'fixture failure'}
		app.image_request_loader = loader
		mut runtime := app.js_runtime
		runtime.mark_document_state_dirty()
		app.prepare_initial_resource_viewport()
		app.begin_frame_preparation()
		styles_before := document.style_invalidation_counters().element_style_recomputations
		before := time.sys_mono_now()
		app.prepare_initial_layout_and_images(320, 240 + app.chrome_height())
		assert completed.len == 1
		assert <-completed
		assert !runtime.take_document_state_dirty()
		if retain_initial_image_layout_order {
			assert document.layout_root != unsafe { nil }
			app.finish_frame_preparation()
			continue
		}
		assert app.initial_layout_pending
		deadline := app.initial_script_layout_deadline_ns
		assert deadline >= before + initial_script_layout_budget
		assert deadline <= time.sys_mono_now() + initial_script_layout_budget
		assert app.initial_layout_waits_for_script(deadline - 1)
		assert !app.initial_layout_waits_for_script(deadline)
		assert document.layout_root == unsafe { nil }
		styles_after := document.style_invalidation_counters().element_style_recomputations
		assert (styles_after > styles_before) == (!retain_readiness_background_preload_order
			&& !disable_initial_background_preload)
		app.initial_script_layout_deadline_ns = time.sys_mono_now() + time.second
		app.finish_frame_preparation()
		assert app.initial_layout_pending
		if completion == 'geometry' {
			assert document.get_element_by_id('probe')?.get_bounding_client_rect().width == 70
		} else if completion == 'readiness' {
			assert document.claim_readiness_event('DOMContentLoaded')
			assert !html.document_can_dispatch_dom_content_loaded(document)
		} else {
			app.initial_script_layout_deadline_ns = 1
		}
		app.begin_frame_preparation()
		app.finish_frame_preparation()
		assert !app.initial_layout_pending
		assert document.layout_root != unsafe { nil }
	}
}

fn test_capture_rechecks_style_selected_fonts_before_committing_initial_geometry() {
	$if !macos { return }
	mut document := html.parse_document('<!doctype html><style>@font-face{font-family:NextCaptureFont;src:url("file:///System/Library/Fonts/Supplemental/Arial.ttf")}#target{width:70px;height:20px}</style><p id="target">New font selection</p>')
	defer { document.finalize() }
	_ = html.WindowModel.create_top_level(document, none, 'capture-font-cycle') or { panic(err) }
	mut fonts := css.css_style_computer_for(document).font_face_set_
	mut pending := &css.FontFaceObject{family_:'PendingCaptureFixture',status_:.loading}
	fonts.add(pending) or { panic(err) }
	mut app := BrowserApp{document:document,ctx:&gg.Context{native_rendering:true},screenshot_path:'unused-capture.png'}
	app.begin_frame_preparation()
	app.prepare_initial_document_layout(320,240 + app.chrome_height())
	app.finish_frame_preparation()
	assert app.initial_layout_pending
	complete_initial_capture_font(mut fonts, mut pending)
	mut target := document.get_element_by_id('target')?
	target.set_attribute_value('style', 'font-family:NextCaptureFont')
	app.begin_frame_preparation()
	app.finish_frame_preparation()
	assert app.initial_layout_pending
	assert fonts.loading_fonts().len > 0
	assert document.layout_engine_handle() == unsafe { nil }
	mut loop := html.main_thread_event_loop()
	mut queue := loop.task_queue()
	for _ in 0 .. 100 {
		task := queue.take_first_runnable() or { break }
		task.execute()
	}
	assert fonts.loading_fonts().len == 0
	app.begin_frame_preparation()
	app.finish_frame_preparation()
	assert !app.initial_layout_pending
	assert document.layout_is_up_to_date()
	assert app.paint_generation == 1
	assert target.get_bounding_client_rect().width == 70
}

fn test_deferred_native_rendering_preserves_queued_and_active_opportunities() {
	mut client := page.PageClient.create()
	client.set_manual_rendering_opportunities(true)
	client.rendering_opportunity(123_000_000, 16)
	client.defer_rendering_opportunities(true)
	assert !client.has_rendering_opportunity()
	assert client.last_rendering_frame_time_nanoseconds() == 123_000_000
	client.defer_rendering_opportunities(false)
	assert client.has_rendering_opportunity()
	client.will_begin_rendering_update()
	client.defer_rendering_opportunities(true)
	assert !client.has_rendering_opportunity()
	client.defer_rendering_opportunities(false)
	assert client.has_rendering_opportunity()
	client.did_finish_rendering_update()
	assert !client.has_rendering_opportunity()
}

fn test_bbc_scripted_font_preparation_preserves_sync_queries_and_window_deadline() {
	$if !macos { return }
	for kind in ['capture', 'window', 'other'] {
		mut app, mut fonts, mut face := initial_capture_font_fixture()
		defer { app.document.finalize() }
		mut document := unsafe { &dom.Document(app.document) }
		address := if kind == 'other' { 'https://www.bbc.com.example/' } else { 'https://www.bbc.com/' }
		document.set_url(dom.URL{value: address})
		app.js_runtime = browserjs.Runtime.create()
		defer { app.js_runtime.close() }
		if kind == 'window' { app.screenshot_path = '' }
		app.begin_frame_preparation()
		app.prepare_initial_document_layout(320, 240 + app.chrome_height())
		if kind == 'other' || disable_bbc_initial_font_layout {
			assert !app.initial_layout_pending
		} else {
			assert app.initial_layout_pending
			assert document.layout_root == unsafe { nil }
			if kind == 'window' {
				deadline := app.initial_script_layout_deadline_ns
				assert deadline > 0
				assert app.initial_layout_waits_for_script(deadline - 1)
				assert !app.initial_layout_waits_for_script(deadline)
				app.initial_script_layout_deadline_ns = 1
			} else {
				assert document.get_element_by_id('target')?.get_bounding_client_rect().width == 70
				complete_initial_capture_font(mut fonts, mut face)
			}
		}
		app.finish_frame_preparation()
		assert !app.initial_layout_pending
		assert document.layout_is_up_to_date()
	}
}

fn test_bbc_buffered_image_replays_after_initial_font_wait_is_armed() {
	$if !macos { return }
	if disable_bbc_initial_font_layout || retain_initial_image_layout_order
		|| disable_initial_image_completions { return }
	mut app, mut fonts, mut face := initial_capture_font_fixture()
	defer { app.document.finalize() }
	mut document := unsafe { &dom.Document(app.document) }
	address := 'https://www.bbc.com/'
	document.set_url(dom.URL{value: address})
	app.js_runtime = browserjs.Runtime.create()
	defer { app.js_runtime.close() }
	mut loader := new_browser_image_request_loader(document, map[string]PreloadedResource{})
	image_url := address + 'fixture.png'
	completed := chan bool{cap: 2}
	loader.pending[address + '\n' + image_url] = [fn [completed] (decoded ?html.DecodedImageData) {
		completed <- decoded == none
	}]
	if refill_image_queue_on_main { loader.transfers.active = 1 }
	loader.results <- PreloadedResource{url: image_url, source_url: address, error: 'fixture failure'}
	app.image_request_loader = loader
	mut runtime := app.js_runtime
	runtime.mark_document_state_dirty()
	app.begin_frame_preparation()
	app.prepare_initial_layout_and_images(320, 240 + app.chrome_height())
	assert completed.len == 1
	assert loader.pending.len == 0
	assert !runtime.take_document_state_dirty()
	assert app.initial_layout_pending
	assert document.layout_root == unsafe { nil }
	complete_initial_capture_font(mut fonts, mut face)
	app.finish_frame_preparation()
	assert !app.initial_layout_pending
	assert document.layout_is_up_to_date()
	assert completed.len == 1
}

fn test_github_module_wait_releases_initial_layout_on_geometry_completion_or_timeout() {
	$if !macos { return }
	for completion in ['geometry', 'module', 'deadline', 'queued'] {
		address := dom.URL{value: 'https://github.com/fixture/project'}
		mut document := html.parse_document_with_url('<!doctype html><div id="probe" style="width:73px"></div>', address)
		defer { document.finalize() }
		_ = html.WindowModel.create_top_level(document, none, 'initial-module-layout')!
		layout.install_document_layout_hook(document)
		document.detach_parser()
		document.set_ready_to_run_scripts()
		if completion == 'queued' {
			script := document.create_element('script')!
			document.add_script_to_execute_when_parsing_has_finished(unsafe { &dom.HTMLScriptElement(script) })
		} else {
			document.begin_module_readiness_delay()
		}
		html.HTMLParser.the_end(document, none)
		mut app := BrowserApp{
			document: document
			ctx: &gg.Context{native_rendering: true}
			js_runtime: browserjs.Runtime.create_with_engine(.libjs)
		}
		defer { app.js_runtime.close() }
		app.prepare_initial_resource_viewport()
		app.begin_frame_preparation()
		if completion == 'queued' {
			assert !html.document_runs_deferred_scripts(document)
			mut runtime := app.js_runtime
			runtime.mark_document_state_dirty()
			mut loader := new_browser_image_request_loader(document, map[string]PreloadedResource{})
			image_url := 'https://github.com/fixture.png'
			if refill_image_queue_on_main { loader.transfers.active = 1 }
			loader.pending[address.serialize() + '\n' + image_url] = [fn (_ ?html.DecodedImageData) {}]
			loader.results <- PreloadedResource{url: image_url, source_url: address.serialize(), error: 'fixture failure'}
			app.image_request_loader = loader
			app.prepare_initial_layout_and_images(320, 240 + app.chrome_height())
			assert !runtime.take_document_state_dirty()
			document.remove_first_script_to_execute_when_parsing_has_finished()
			assert app.initial_layout_pending == (!disable_initial_deferred_script_wait && !retain_initial_image_layout_order)
			app.finish_frame_preparation()
			assert !app.initial_layout_pending
			assert document.layout_root != unsafe { nil }
			continue
		}
		app.prepare_initial_document_layout(320, 240 + app.chrome_height())
		if disable_initial_deferred_script_wait || !html.document_runs_deferred_scripts(document) {
			assert !app.initial_layout_pending
			app.finish_frame_preparation()
			document.end_module_readiness_delay()
			continue
		}
		assert app.initial_layout_pending
		assert document.layout_root == unsafe { nil }
		deadline := app.initial_script_layout_deadline_ns
		assert app.initial_layout_waits_for_script(deadline - 1)
		assert !app.initial_layout_waits_for_script(deadline)
		if completion == 'geometry' {
			assert document.get_element_by_id('probe')?.get_bounding_client_rect().width == 73
		} else if completion == 'module' {
			document.end_module_readiness_delay()
		} else {
			app.initial_script_layout_deadline_ns = 1
		}
		app.finish_frame_preparation()
		assert !app.initial_layout_pending
		assert document.layout_root != unsafe { nil }
		if completion != 'module' { document.end_module_readiness_delay() }
	}
}
