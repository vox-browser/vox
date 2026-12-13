module main

import crypto.sha256
import browserjs
import css
import dom
import html
import json2
import os
import platform
import time

fn test_normal_window_observation_does_not_enable_screenshot_document_mode() {
	path := os.join_path(os.temp_dir(), 'vox-normal-window-observation-${os.getpid()}.json')
	previous_document_only := os.getenv_opt('VOX_CAPTURE_DOCUMENT_ONLY')
	previous_screenshot := os.getenv_opt('VOX_NATIVE_OBSERVATION_SCREENSHOT')
	defer {
		os.unsetenv('VOX_NATIVE_OBSERVATION_DELAY_MS')
		os.unsetenv('VOX_CAPTURE_AUDIT_PATH')
		if previous := previous_document_only {
			os.setenv('VOX_CAPTURE_DOCUMENT_ONLY', previous, true)
		} else {
			os.unsetenv('VOX_CAPTURE_DOCUMENT_ONLY')
		}
		if previous := previous_screenshot {
			os.setenv('VOX_NATIVE_OBSERVATION_SCREENSHOT', previous, true)
		}
		os.rm(path) or {}
	}
	os.setenv('VOX_CAPTURE_AUDIT_PATH', path, true)
	os.unsetenv('VOX_NATIVE_OBSERVATION_SCREENSHOT')
	mut document := html.parse_document('<!doctype html><title>Active observation</title><p>Retained content</p>')
	defer { document.finalize() }
	mut app := &BrowserApp{document: document}
	os.setenv('VOX_CAPTURE_DOCUMENT_ONLY', '1', true)
	assert !app.schedule_document_screenshot('')
	assert !app.schedule_native_observation()
	os.setenv('VOX_NATIVE_OBSERVATION_DELAY_MS', '1', true)
	assert app.schedule_native_observation()
	deadline := time.sys_mono_now() + time.second
	for !os.is_file(path) && time.sys_mono_now() < deadline { platform.pump_native_events(0.01) }
	audit := json2.decode[CaptureAudit](os.read_file(path)!)!
	assert audit.title == 'Active observation'
	assert app.screenshot_path == '' && !app.screenshot_scheduled
}

fn test_interval_observation_rewrites_the_active_audit() {
	path := os.join_path(os.temp_dir(), 'vox-interval-observation-${os.getpid()}.json')
	defer {
		os.unsetenv('VOX_NATIVE_OBSERVATION_INTERVAL_MS')
		os.unsetenv('VOX_CAPTURE_AUDIT_PATH')
		os.rm(path) or {}
	}
	os.setenv('VOX_CAPTURE_AUDIT_PATH', path, true)
	mut document := html.parse_document('<!doctype html><title>First</title><p>Content</p>')
	defer { document.finalize() }
	mut app := &BrowserApp{document: document}
	os.setenv('VOX_NATIVE_OBSERVATION_INTERVAL_MS', '5', true)
	assert app.schedule_native_observation()
	mut deadline := time.sys_mono_now() + time.second
	for !os.is_file(path) && time.sys_mono_now() < deadline { platform.pump_native_events(0.01) }
	assert json2.decode[CaptureAudit](os.read_file(path)!)!.title == 'First'
	os.rm(path)!
	document.set_title('Second')!
	deadline = time.sys_mono_now() + time.second
	for !os.is_file(path) && time.sys_mono_now() < deadline { platform.pump_native_events(0.01) }
	assert json2.decode[CaptureAudit](os.read_file(path)!)!.title == 'Second'
	assert app.screenshot_path == '' && !app.screenshot_scheduled
}

fn test_capture_audit_reads_retained_text_attributes_counts_and_geometry() {
	mut document := html.parse_document('<!doctype html><title>Capture</title><style>body{margin:0}.row{width:70px;height:20px}</style><div class="row" data-key="one">Первый</div><div class="row" data-key="two">Second</div>')
	document.load_timing_info.navigation_start_time = 124.5
	mut app := BrowserApp{document: document, js_messages: ['retained diagnostic']}
	app.relayout(200, 232)
	before_list := document.cached_display_list() or { panic('missing retained display list') }
	audit := app.collect_capture_audit(CaptureAuditConfig{selectors: [
		CaptureAuditSelector{name: 'rows', selector: '.row', limit: 1, attributes: ['data-key', 'missing']},
		CaptureAuditSelector{name: 'count', selector: '.row', limit: 0},
	]})!
	assert audit.title == 'Capture'
	assert audit.visibility == document.visibility_state()
	assert audit.fully_active == document.is_fully_active()
	assert audit.viewport_width == 200 && audit.viewport_height == 232 - app.chrome_height()
	assert audit.viewport_top == f64(app.page_top()) && audit.page_zoom == app.page_zoom
	assert audit.javascript_diagnostics == ['retained diagnostic']
	assert audit.selections.len == 2
	assert audit.selections[0].count == 2
	assert audit.selections[0].elements.len == 1
	row := audit.selections[0].elements[0]
	assert row.text == 'Первый'
	assert row.text_utf8_bytes == 'Первый'.len
	assert row.text_sha256 == sha256.hexhash('Первый')
	assert row.rect.width == 70 && row.rect.height == 20
	assert row.attributes == {'data-key': 'one'}
	assert row.image == none
	assert audit.selections[1].count == 2 && audit.selections[1].elements.len == 0
	assert voidptr(document.cached_display_list() or { panic('missing retained list') }) == voidptr(before_list)
	decoded := json2.decode[CaptureAudit](json2.encode(audit, escape_unicode: true))!
	assert decoded.selections[0].elements[0].text == 'Первый'
	assert decoded.navigation_start_ms == 124.5
}

fn test_capture_audit_does_not_materialize_missing_image_or_font_state() {
	mut document := html.parse_document('<!doctype html><img id="image" src="https://unavailable.invalid/a.png">')
	css.install_document_selector_query_hook(document)
	image := document.get_element_by_id('image') or { panic('missing image') }
	image_dom := unsafe { &dom.HTMLImageElement(image) }
	before_model := image_dom.image_element_model_
	mut before_fonts := voidptr(0)
	if owner := document.existing_font_face_set() {
		before_fonts = owner.font_face_set_record()
	}
	app := BrowserApp{document: document}
	audit := app.collect_capture_audit(CaptureAuditConfig{selectors: [
		CaptureAuditSelector{name: 'images', selector: 'img'},
	]})!
	assert audit.selections[0].count == 1
	state := audit.selections[0].elements[0].image or { panic('missing image audit') }
	assert state.model_present == (before_model != unsafe { nil })
	assert !state.paint_decoded && state.paint_width == 0 && state.paint_height == 0
	assert image_dom.image_element_model_ == before_model
	mut after_fonts := voidptr(0)
	if owner := document.existing_font_face_set() {
		after_fonts = owner.font_face_set_record()
	}
	assert after_fonts == before_fonts
}

fn test_capture_audit_counts_native_async_errors_without_replaying_or_clearing_them() {
	mut document := html.parse_document('<!doctype html><title>Native errors</title>')
	defer { document.finalize() }
	window := html.WindowModel.create_top_level(document, none, 'capture-errors')!
	mut scope := window.window_or_worker_global_scope()
	scope.report_error(dom.js_string('timer failed'))
	scope.report_error(dom.js_string('event failed'))
	app := BrowserApp{document: document}
	first := app.collect_capture_audit(CaptureAuditConfig{})!
	second := app.collect_capture_audit(CaptureAuditConfig{})!
	assert first.javascript_diagnostics == []string{}
	assert first.native_reported_error_count == 2
	assert first.native_reported_errors == []string{}
	assert second.native_reported_error_count == 2
	assert scope.reported_errors().len == 2
	assert scope.reported_errors()[0].string_data == 'timer failed'
	described := app.collect_capture_audit(CaptureAuditConfig{describe_native_errors: true})!
	assert described.native_reported_errors == ['timer failed', 'event failed']
	assert described.native_reported_error_count == 2
	assert scope.reported_errors().len == 2
}

fn test_capture_audit_does_not_create_a_scripting_environment_to_count_errors() {
	mut document := dom.Document.create(dom.URL{value: 'about:blank'})
	defer { document.finalize() }
	assert document.relevant_settings_object() == unsafe { nil }
	app := BrowserApp{document: document}
	audit := app.collect_capture_audit(CaptureAuditConfig{})!
	assert audit.native_reported_error_count == 0
	assert audit.environment_creation_url == ''
	assert document.relevant_settings_object() == unsafe { nil }
}

fn test_capture_audit_keeps_the_environment_url_after_a_document_url_change() {
	address := dom.URL{value: 'https://reload-audit.test/uc/thread'}
	mut document := parse_browser_navigation_document('<!doctype html><title>Conversation</title>', address, none)
	defer { document.finalize() }
	document.set_url(dom.URL{value: 'https://reload-audit.test/'})
	app := BrowserApp{document: document}
	audit := app.collect_capture_audit(CaptureAuditConfig{})!
	assert audit.url == 'https://reload-audit.test/'
	assert audit.environment_creation_url == address.serialize()
	decoded := json2.decode[CaptureAudit](json2.encode(audit, escape_unicode: true))!
	assert decoded.environment_creation_url == address.serialize()
}

fn test_capture_audit_only_describes_native_javascript_errors_when_requested() {
	$if !darwin && !linux { return }
	mut document := html.parse_document('<!doctype html><title>Native error details</title>')
	defer { document.finalize() }
	window := html.WindowModel.create_top_level(document, none, 'capture-error-details')!
	mut runtime := browserjs.Runtime.create()
	defer { runtime.close() }
	mut scope := window.window_or_worker_global_scope()
	error_value := runtime.evaluate_host_value('new TypeError("backdrop failed")')!
	scope.report_error(dom.js_webidl_value(runtime.webidl_value(error_value)!))
	// Description can execute author code. Ordinary snapshots must not do so.
	custom := runtime.evaluate_host_value('globalThis.auditConversions=0;({toString(){auditConversions++;return "custom failure"}})')!
	scope.report_error(dom.js_webidl_value(runtime.webidl_value(custom)!))
	runtime.evaluate_host('auditConversions=0')!
	app := BrowserApp{document: document}
	ordinary := app.collect_capture_audit(CaptureAuditConfig{})!
	assert ordinary.native_reported_error_count == 2
	assert ordinary.native_reported_errors == []string{}
	assert runtime.evaluate_host('auditConversions')! == '0'
	described := app.collect_capture_audit(CaptureAuditConfig{describe_native_errors: true})!
	assert described.native_reported_errors == ['TypeError: backdrop failed', 'custom failure']
	assert runtime.evaluate_host('auditConversions')! == '1'
	assert scope.reported_errors().len == 2
}

fn test_capture_audit_rejects_invalid_config_and_retains_empty_selector_results() {
	mut document := html.parse_document('<!doctype html><p>Content</p>')
	css.install_document_selector_query_hook(document)
	app := BrowserApp{document: document}
	for config in [
		CaptureAuditSelector{name: '', selector: 'p'},
		CaptureAuditSelector{name: 'rows', selector: ''},
		CaptureAuditSelector{name: 'rows', selector: 'p', limit: -1},
		CaptureAuditSelector{name: 'rows', selector: 'p', limit: 1001},
		CaptureAuditSelector{name: 'rows', selector: 'p', layout_depth: -1},
		CaptureAuditSelector{name: 'rows', selector: 'p', layout_depth: 5},
		CaptureAuditSelector{name: 'rows', selector: '['},
	] {
		if _ := app.collect_capture_audit(CaptureAuditConfig{selectors: [config]}) {
			assert false, 'invalid audit config accepted'
		}
	}
	audit := app.collect_capture_audit(CaptureAuditConfig{selectors: [
		CaptureAuditSelector{name: 'missing', selector: '.missing'},
	]})!
	assert audit.selections[0].count == 0 && audit.selections[0].elements.len == 0
}

fn test_capture_audit_reports_existing_font_faces_without_loading_or_replacing_them() {
	mut document := html.parse_document('<!doctype html><p>Retained fonts</p>')
	mut set := css.FontFaceSet.create()
	mut loaded := css.FontFaceObject.construct_impl('Retained face', css.FontFaceSource.from_string('url("https://fonts.test/loaded.woff2")'), css.FontFaceDescriptors{weight: '500'})
	loaded.status_ = .loaded
	loaded.parsed_font = &css.PlatformTypeface{family_name: 'Retained face', source_path: '/retained/loaded.ttf'}
	pending := css.FontFaceObject.construct_impl('Pending face', css.FontFaceSource.from_string('url("https://fonts.test/pending.woff2")'), css.FontFaceDescriptors{})
	set.add(loaded)!
	set.add(pending)!
	document.set_font_face_set(set)
	before_set := set.font_face_set_record()
	before_font := voidptr(loaded.parsed_font)
	before_promise := voidptr(pending.font_status_promise)
	app := BrowserApp{document: document}
	audit := app.collect_capture_audit(CaptureAuditConfig{})!
	assert audit.font_set_present
	assert audit.font_faces.len == 2
	assert audit.font_faces[0].family == 'Retained face'
	assert audit.font_faces[0].weight == '500'
	assert audit.font_faces[0].status == 'loaded'
	assert audit.font_faces[0].parsed_font_present
	assert audit.font_faces[0].source_path == '/retained/loaded.ttf'
	assert audit.font_faces[0].declared_sources == ['https://fonts.test/loaded.woff2']
	assert audit.font_faces[1].status == 'unloaded'
	assert !audit.font_faces[1].parsed_font_present
	assert audit.font_faces[1].source_path == ''
	assert set.font_face_set_record() == before_set
	assert voidptr(loaded.parsed_font) == before_font
	assert voidptr(pending.font_status_promise) == before_promise
	assert pending.status() == .unloaded
}

fn test_capture_audit_layout_observes_committed_control_shadow_geometry() {
	mut document := html.parse_document('<!doctype html><style>body{margin:0}input{font:13px Verdana;width:300px;box-sizing:border-box;padding:6px 25px 6px 9px}</style><input id="search" placeholder="search">')
	defer { document.finalize() }
	mut app := BrowserApp{ document: document }
	app.relayout(800, 684)
	before_list := document.cached_display_list() or { panic('retained list') }
	audit := app.collect_capture_audit(CaptureAuditConfig{
		selectors: [
			CaptureAuditSelector{ name: 'search', selector: '#search', layout_depth: 4 },
		]
	})!
	observed := audit.selections[0].elements[0].layout
	assert observed.len >= 4 && observed.len <= 32
	assert observed[0].tag == 'input'
	assert observed[0].font_size == 13 * observed[0].scale
	assert observed[0].parent == -1
	assert observed[1].parent == 0
	for i := 1; i < observed.len; i++ {
		assert observed[i].parent >= 0 && observed[i].parent < i
	}
	assert observed[0].width > 0 && observed[0].width <= 300 * observed[0].scale
	assert observed[0].height > 0
	decoded := json2.decode[CaptureAudit](json2.encode(audit))!
	assert decoded.selections[0].elements[0].layout[0].width == observed[0].width
	assert voidptr(document.cached_display_list() or { panic('retained list') }) == voidptr(before_list)
}
