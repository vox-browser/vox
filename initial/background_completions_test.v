module main

import dom
import html
import layout

fn test_ready_initial_background_is_applied_before_first_paint_recording() {
	address := 'https://initial-background.test/ready.svg'
	document := html.parse_document('<!doctype html><div style="width:40px;height:20px;background:url(${address})"></div>')
	defer { document.finalize() }
	mut app := BrowserApp{document:document, background_resource_results:chan PreloadedResource{cap:1}}
	app.begin_frame_preparation()
	app.relayout(200, 232)
	before := layout.document_layout_result(document) or { panic('first layout') }
	root := voidptr(before.root)
	state := voidptr(before.state)
	app.background_resource_results <- PreloadedResource{
		url:address, body:'<svg xmlns="http://www.w3.org/2000/svg" width="20" height="10"><rect width="20" height="10" fill="red"/></svg>'
	}
	app.finish_initial_ready_background_requests()
	assert app.background_resource_results.len == 0
	assert !app.document_presented
	app.finish_frame_preparation()
	after := layout.document_layout_result(document) or { panic('retained layout') }
	assert voidptr(after.root) == root && voidptr(after.state) == state
	assert app.paint_commands.any(it.image().background_static_svg_resource != none || it.image().background_svg_document != none)
}

fn test_initial_background_completion_does_not_consume_outside_first_preparation() {
	document := html.parse_document('<!doctype html><p>ordinary frame</p>')
	defer { document.finalize() }
	mut app := BrowserApp{document:document, background_resource_results:chan PreloadedResource{cap:1}}
	app.background_resource_results <- PreloadedResource{url:'https://initial-background.test/error.png', error:'fixture failure'}
	app.finish_initial_ready_background_requests()
	assert app.background_resource_results.len == 1
	app.relayout(200, 232)
	app.finish_initial_ready_background_requests()
	assert app.background_resource_results.len == 1
	app.begin_frame_preparation()
	app.document_presented = true
	app.finish_initial_ready_background_requests()
	assert app.background_resource_results.len == 1
}

const deferred_logo_svg = '<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18"><rect width="18" height="18" fill="#f60"/></svg>'

fn deferred_logo_app(address string) (&dom.Document, BrowserApp) {
	document := html.parse_document('<!doctype html><table><tr><td><img src="${address}" width="18" height="18"></td><td>Hacker News</td></tr></table>')
	return document, BrowserApp{document: document, background_resource_results: chan PreloadedResource{cap: 2}}
}

fn test_buffered_svg_image_is_adopted_by_the_deferred_first_geometry() {
	address := 'https://initial-background.test/deferred-logo.svg'
	document, mut app := deferred_logo_app(address)
	defer { document.finalize() }
	app.initial_layout_pending = true
	app.background_resource_results <- PreloadedResource{url: address, body: deferred_logo_svg}
	app.begin_frame_preparation()
	app.relayout(200, 232)
	assert app.background_resource_results.len == 0
	assert !app.initial_layout_pending && !app.adopting_initial_background_results
	first := layout.document_layout_result(document) or { panic('first layout') }
	app.finish_initial_ready_background_requests()
	app.finish_frame_preparation()
	after := layout.document_layout_result(document) or { panic('retained layout') }
	assert voidptr(after.root) == voidptr(first.root) && voidptr(after.state) == voidptr(first.state)
}

fn test_svg_image_arriving_after_the_first_geometry_still_completes() {
	address := 'https://initial-background.test/late-logo.svg'
	document, mut app := deferred_logo_app(address)
	defer { document.finalize() }
	app.initial_layout_pending = true
	app.begin_frame_preparation()
	app.relayout(200, 232)
	assert document.layout_root != unsafe { nil }
	app.background_resource_results <- PreloadedResource{url: address, body: deferred_logo_svg}
	app.finish_initial_ready_background_requests()
	assert app.background_resource_results.len == 0
	app.finish_frame_preparation()
	assert layout.document_layout_result(document) != none
}
