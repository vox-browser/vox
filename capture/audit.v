module main

import adblock
import browserjs
import crypto.sha256
import css
import dom
import html
import json2
import os
import platform

// Observe a normally active window after a benchmark's memory endpoint. The
// screenshot launch mode intentionally changes document activity, so it cannot
// serve as the content check for an ordinary scripted browsing measurement.
fn (mut app BrowserApp) schedule_native_observation() bool {
	interval := os.getenv('VOX_NATIVE_OBSERVATION_INTERVAL_MS').int()
	delay_text := os.getenv('VOX_NATIVE_OBSERVATION_DELAY_MS')
	if delay_text == '' && interval <= 0 { return false }
	delay := delay_text.int()
	if delay <= 0 && interval <= 0 { return false }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	// Interactive diagnostics of script-driven pages rewrite the audit while
	// the window stays open; it observes the active tab like the single shot.
	if interval > 0 {
		mut repeating := platform.Timer.create_repeating(interval, fn [app] () {
			app.active_browser_tab().write_capture_audit_if_requested()
		})
		repeating.start()
		if delay <= 0 { return true }
	}
	screenshot := os.getenv('VOX_NATIVE_OBSERVATION_SCREENSHOT')
	mut timer := platform.Timer.create_single_shot(delay, fn [mut app, screenshot] () {
		active := app.active_browser_tab()
		if active.schedule_document_screenshot(screenshot) { return }
		active.write_capture_audit_if_requested()
		if screenshot != '' { app.application.schedule_native_screenshot(screenshot) }
	})
	timer.start()
	return true
}

// Optional observer output for reproducible native capture benchmarks. Reading
// this snapshot does not materialize image/font state or force another layout.
// Error descriptions opt into JavaScript string conversion; ordinary captures
// only count errors. Selectors and output paths belong to the test caller.
struct CaptureAuditSelector {
	name         string
	selector     string
	limit        int = 100
	attributes   []string
	layout_depth int
	input_state  bool
}

struct CaptureAuditConfig {
	selectors               []CaptureAuditSelector
	describe_native_errors  bool
	describe_paint_geometry bool
	describe_text_geometry bool
}

struct CaptureAuditPaintGeometry {
	index         int
	kind          string
	x             f64
	y             f64
	width         f64
	height        f64
	transform     [6]f64
	svg_transform [6]f64
	path_sha256   string
	path_segments int
}

struct CaptureAuditActiveElement {
	id            string
	tag           string
	focus_visible bool
}

fn capture_audit_active_element(document &dom.Document) CaptureAuditActiveElement {
	if node := document.focused_area() {
		if element := node.as_element() {
			return CaptureAuditActiveElement{element.get_attribute_value('id'),
				element.local_name().to_upper(), element.should_indicate_focus()}
		}
	}
	return CaptureAuditActiveElement{tag: 'BODY'}
}

struct CaptureAuditImage {
	model_present  bool
	complete       bool
	current_src    string
	natural_width  u32
	natural_height u32
	paint_decoded  bool
	paint_width    int
	paint_height   int
}

struct CaptureAuditElement {
	tag             string
	text            string
	text_utf8_bytes int
	text_sha256     string
	rect            dom.Rect
	attributes      map[string]string
	image           ?CaptureAuditImage
	media           ?CaptureAuditMedia
	layout          []CaptureAuditLayout
	input           ?CaptureAuditInput
}

struct CaptureAuditMedia {
	current_src   string
	current_time  f64
	duration      f64
	paused        bool
	ready_state   string
	network_state string
	error_message string
	frame_width   u32
	frame_height  u32
	frame_sha256  string
}

fn (app &BrowserApp) capture_audit_media(element &dom.Element) ?CaptureAuditMedia {
	for player in app.media_players {
		if voidptr(player.element) == voidptr(element) {
			mut width := u32(0)
			mut height := u32(0)
			mut frame_hash := ''
			if frame := player.frame {
				width = frame.width
				height = frame.height
				if bitmap := frame.rgba_bitmap { frame_hash = sha256.sum(bitmap.data).hex() }
			}
			media := player.media
			return CaptureAuditMedia{
				current_src:   media.current_src()
				current_time:  media.current_time()
				duration:      media.duration()
				paused:        media.paused()
				ready_state:   media.ready_state().str()
				network_state: media.network_state().str()
				error_message: if error_ := media.error() { error_.message() } else { '' }
				frame_width:   width
				frame_height:  height
				frame_sha256:  frame_hash
			}
		}
	}
	return none
}

struct CaptureAuditSelection {
	name     string
	selector string
	count    int
	elements []CaptureAuditElement
}

struct CaptureAuditFontFace {
	family              string
	style               string
	weight              string
	status              string
	parsed_font_present bool
	source_path         string
	declared_sources    []string
}

struct CaptureAudit {
	url                    string
	// The window environment retains its creation URL across same-document history updates.
	environment_creation_url string
	navigation_start_ms    f64
	title                  string
	ready                  string
	visibility             string
	fully_active           bool
	viewport_width         int
	viewport_height        int
	// Window points from the top edge, and window points per CSS pixel.
	viewport_top           f64
	page_zoom              f64
	display_device_pixel_ratio f64
	rendering_device_pixel_ratio f64
	layout_coordinate_scale f64
	font_rendering_policy string
	font_set_present       bool
	fonts_status           string
	font_faces             []CaptureAuditFontFace
	paint_commands         int
	paint_geometry         []CaptureAuditPaintGeometry
	text_geometry          []CaptureAuditTextGeometry
	active_element         CaptureAuditActiveElement
	javascript_diagnostics []string
	compiled_javascript_cache ?browserjs.CompiledJavaScriptCacheAudit
	configured_javascript_engine string
	javascript_runtime ?browserjs.RuntimeExecutionAudit
	arena_census platform.ArenaCensus
	document_arena platform.ArenaUsage
	// Matches the scope column of a VOX_PREALLOC_SAMPLE_SCOPED_OUT report.
	document_arena_scope u64
	// Native HTML timer/event exceptions bypass the compact bridge log.
	native_reported_error_count int
	native_reported_errors      []string
	native_reported_error_information []html.ReportedErrorInformation
	selections                  []CaptureAuditSelection
	note                        string = 'Retained DOM/layout/image snapshot. Document-only captures collect after PNG encoding; other captures collect when scheduled. Collection is included in process-exit instruction totals.'
}

fn (app &BrowserApp) capture_audit_image(element &dom.Element) ?CaptureAuditImage {
	if !element.is_html_element() || element.local_name() != 'img' { return none }
	image := unsafe { &dom.HTMLImageElement(element) }
	mut model_present := false
	mut complete := false
	mut current_src := ''
	mut natural_width := u32(0)
	mut natural_height := u32(0)
	if image.image_element_model_ != unsafe { nil } {
		model_present = true
		model := unsafe { &html.HTMLImageElementModel(image.image_element_model_) }
		complete = model.complete()
		current_src = model.current_src()
		natural_width = model.natural_width()
		natural_height = model.natural_height()
	}
	mut paint_decoded := false
	mut paint_width := 0
	mut paint_height := 0
	if app.ctx != unsafe { nil } && app.document != unsafe { nil } {
		source := resolve_document_reference(element.get_attribute_value('src'), app.document.base_url().serialize())
		key := app.document.url.serialize() + '\n' + adblock.is_enabled().str() + '\n' + source
		if image_id := app.background_image_ids[key] {
			decoded := app.ctx.get_cached_image_by_idx(image_id)
			if decoded.ok {
				paint_decoded = true
				paint_width = decoded.width
				paint_height = decoded.height
			}
		}
	}
	return CaptureAuditImage{model_present, complete, current_src, natural_width, natural_height, paint_decoded, paint_width, paint_height}
}

fn (app &BrowserApp) capture_audit_matches(config CaptureAuditConfig) ![]&dom.NodeList {
	if app.document == unsafe { nil } { return error('Capture audit requires a document') }
	mut matches := []&dom.NodeList{cap: config.selectors.len}
	for query in config.selectors {
		if query.name == '' || query.selector == '' || query.limit < 0 || query.limit > 1000
			|| query.layout_depth < 0 || query.layout_depth > 4 {
			return error('Invalid capture audit selector configuration')
		}
		matches << unsafe { &dom.ParentNode(app.document) }.query_selector_all(query.selector)!
	}
	return matches
}

fn (app &BrowserApp) collect_capture_audit(config CaptureAuditConfig) !CaptureAudit {
	matches := app.capture_audit_matches(config)!
	return app.capture_audit_from_matches(config, matches)
}

fn (app &BrowserApp) capture_audit_from_matches(config CaptureAuditConfig, matches []&dom.NodeList) CaptureAudit {
	mut selections := []CaptureAuditSelection{cap: config.selectors.len}
	for i, query in config.selectors {
		list := matches[i]
		limit := if list.length() < query.limit { list.length() } else { query.limit }
		mut elements := []CaptureAuditElement{cap: limit}
		for index in 0 .. limit {
			node := list.item(index) or { continue }
			element := node.as_element() or { continue }
			text := node.text_content() or { '' }
			mut attributes := map[string]string{}
			for name in query.attributes {
				if value := element.get_attribute(name) { attributes[name] = value }
			}
			elements << CaptureAuditElement{
				tag:             element.local_name()
				text:            text
				text_utf8_bytes: text.len
				text_sha256:     sha256.hexhash(text)
				rect:            element.bounding_client_rect_assuming_layout_clean()
				attributes:      attributes
				image:           app.capture_audit_image(element)
				media:           app.capture_audit_media(element)
				layout:          app.capture_audit_layout(element, query.layout_depth)
				input:           capture_audit_input(element, query.input_state)
			}
		}
		selections << CaptureAuditSelection{query.name, query.selector, list.length(), elements}
	}
	mut font_set_present := false
	mut fonts_status := 'unmaterialized'
	mut font_faces := []CaptureAuditFontFace{}
	if owner := app.document.existing_font_face_set() {
		if owner.font_face_set_record() != unsafe { nil } {
			font_set_present = true
			fonts := unsafe { &css.FontFaceSet(owner.font_face_set_record()) }
			fonts_status = fonts.status().str()
			for face in fonts.set_entries() {
				parsed := face.parsed_font != unsafe { nil }
				font_faces << CaptureAuditFontFace{
					family:              face.family()
					style:               face.style()
					weight:              face.weight()
					status:              face.status().str()
					parsed_font_present: parsed
					source_path:         if parsed { face.parsed_font.source_path } else { '' }
					declared_sources:    face.urls.map(it.value)
				}
			}
		}
	}
	mut native_reported_error_count := 0
	mut native_reported_errors := []string{}
	mut native_reported_error_information := []html.ReportedErrorInformation{}
	mut environment_creation_url := ''
	record := app.document.relevant_settings_object()
	if record != unsafe { nil } {
		settings := unsafe { &html.EnvironmentSettingsObject(record) }
		environment_creation_url = settings.environment().creation_url.serialize()
		if scope := settings.window_or_worker_global_scope() {
			native_reported_error_count = scope.reported_error_count()
			native_reported_error_information = scope.reported_error_information()
			if config.describe_native_errors {
				for reason in scope.reported_errors() {
					native_reported_errors << reason.to_string_value()
				}
			}
		}
	}
	mut paint_geometry := []CaptureAuditPaintGeometry{}
	if config.describe_paint_geometry {
		for index, command in app.paint_commands {
			if paint_geometry.len >= 256 { break }
			if command.kind != 'draw_svg_path' { continue }
			svg := command.svg()
			paint_geometry << CaptureAuditPaintGeometry{
				index:         index
				kind:          command.kind
				x:             command.x
				y:             command.y
				width:         command.width
				height:        command.height
				transform:     command.transform
				svg_transform: svg.path_transform
				path_sha256:   sha256.hexhash(svg.path)
				path_segments: svg.path_data.len / 12
			}
		}
	}
	return CaptureAudit{
		url:                         app.document.url.serialize()
		environment_creation_url:    environment_creation_url
		navigation_start_ms:         app.document.load_timing_info.navigation_start_time
		title:                       app.document.title()
		ready:                       app.document.readiness().str()
		visibility:                  app.document.visibility_state()
		fully_active:                app.document.is_fully_active()
		viewport_width:              app.viewport_width
		viewport_height:             app.viewport_height
		viewport_top:                f64(app.page_top())
		page_zoom:                   app.page_zoom
		display_device_pixel_ratio: app.document.display_device_pixel_ratio()
		rendering_device_pixel_ratio: app.document.rendering_device_pixel_ratio()
		layout_coordinate_scale: app.document.layout_coordinate_scale()
		font_rendering_policy: app.document.font_rendering_policy().str()
		font_set_present:            font_set_present
		fonts_status:                fonts_status
		font_faces:                  font_faces
		paint_commands:              app.paint_commands.len
		paint_geometry:              paint_geometry
		text_geometry:               if config.describe_text_geometry { app.capture_audit_text_geometry() } else { []CaptureAuditTextGeometry{} }
		active_element:              capture_audit_active_element(app.document)
		javascript_diagnostics:      app.js_messages.clone()
		compiled_javascript_cache: if app.js_runtime != unsafe { nil } { ?browserjs.CompiledJavaScriptCacheAudit(app.js_runtime.compiled_code_cache_audit()) } else { none }
		configured_javascript_engine: app.js_engine.str()
		javascript_runtime: if app.js_runtime != unsafe { nil } { ?browserjs.RuntimeExecutionAudit(app.js_runtime.execution_audit()) } else { none }
		arena_census:                platform.arena_census()
		document_arena:              capture_audit_document_arena(app.document)
		document_arena_scope:        capture_audit_document_arena_scope(app.document)
		native_reported_error_count: native_reported_error_count
		native_reported_errors:      native_reported_errors
		native_reported_error_information: native_reported_error_information
		selections:                  selections
	}
}

fn capture_audit_document_arena(document &dom.Document) platform.ArenaUsage {
	storage := document.native_storage()
	if storage == unsafe { nil } || storage.arena == unsafe { nil } { return platform.ArenaUsage{} }
	return storage.arena.usage()
}

fn capture_audit_document_arena_scope(document &dom.Document) u64 {
	storage := document.native_storage()
	if storage == unsafe { nil } || storage.arena == unsafe { nil } { return 0 }
	return storage.arena.scope_address()
}

fn (app &BrowserApp) write_capture_audit_if_requested() {
	app.write_capture_document_html_if_requested()
	path := os.getenv('VOX_CAPTURE_AUDIT_PATH')
	if path == '' { return }
	block_dump := os.getenv('VOX_CAPTURE_ARENA_BLOCKS_PATH')
	if block_dump != '' { platform.dump_arena_blocks(block_dump) }
	config_path := os.getenv('VOX_CAPTURE_AUDIT_CONFIG')
	config := if config_path != '' {
		encoded := os.read_file(config_path) or {
			eprintln('Vox capture audit: ${err.msg()}')
			return
		}
		json2.decode[CaptureAuditConfig](encoded) or {
			eprintln('Vox capture audit: ${err.msg()}')
			return
		}
	} else {
		CaptureAuditConfig{}
	}
	// Selector matches can populate a document cache on the first audit.
	// Resolve them before entering the workspace for one output snapshot.
	matches := app.capture_audit_matches(config) or {
		eprintln('Vox capture audit: ${err.msg()}')
		return
	}
	// Native error descriptions can run author coercion hooks. Keep their
	// original allocation context for any state created by those callbacks.
	snapshot := if config.describe_native_errors {
		platform.ThreadScratchScope{}
	} else {
		platform.begin_thread_scratch('capture audit snapshot')
	}
	audit := app.capture_audit_from_matches(config, matches)
	write_capture_audit_json(path, audit) or { eprintln('Vox capture audit: ${err.msg()}') }
	snapshot.finish()
	if app.js_runtime != unsafe { nil } {
		app.js_runtime.report_host_callback_diagnostics('capture_audit')
	}
}

// Diagnostic: VOX_CAPTURE_DOCUMENT_HTML_PATH=PATH writes the captured
// document's serialized markup, so layout can be studied on the scripted DOM
// outside the browser. Stylesheets inserted through the CSSOM are not included.
fn (app &BrowserApp) write_capture_document_html_if_requested() {
	path := os.getenv('VOX_CAPTURE_DOCUMENT_HTML_PATH')
	if path == '' || app.document == unsafe { nil } { return }
	root := app.document.document_element() or { return }
	markup := root.outer_html() or {
		eprintln('Vox capture document HTML: ${err.msg()}')
		return
	}
	os.write_file(path, '<!doctype html>' + markup) or { eprintln('Vox capture document HTML: ${err.msg()}') }
}
