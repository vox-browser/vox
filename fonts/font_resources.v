module main

import browsernet
import cachepolicy
import css
import fetch
import http
import requestserver
import platform
import time

fn (app &BrowserApp) document_pixels_ready_for_frame() bool {
	if app.initial_layout_pending { return false }
	$if macos {
		// A batch capture needs the completed viewport. Keep servicing engine
		// tasks and layout while loading, then replay document pixels once ready.
		if app.ctx != unsafe { nil } && app.ctx.native_rendering
			&& app.screenshot_path != '' && !app.screenshot_scheduled
			&& app.document != unsafe { nil } {
			return !app.has_capture_blocking_background_resources()
				&& app.document_resources_ready_for_capture()
		}
	}
	return true
}

// Readiness polling runs outside a frame. Keep waiting load/font promises
// inexpensive; DOM/script/layout changes still request a real rendering update.
fn capture_retry_needs_frame(target voidptr) int {
	mut heap_scope := platform.begin_browser_activity_heap_scope()
	defer { heap_scope.finish() }
	app := unsafe { &BrowserApp(target) }
	if app.screenshot_scheduled || app.screenshot_path == '' { return -1 }
	if app.document == unsafe { nil } || app.pending_navigation != none { return 1 }
	if app.initial_layout_waits_for_fonts()
		|| (app.initial_script_layout_deadline_ns != 0 && app.initial_layout_waits_for_script(time.sys_mono_now())) { return 0 }
	if app.paint_commands_pending || app.document.needs_style_update_after_layout()
		|| !app.document.layout_is_up_to_date() || app.javascript_tasks_have_unadopted_paint()
		|| (app.js_runtime != unsafe { nil } && app.js_runtime.has_pending_document_state())
		|| app.has_resumable_lazy_image_requests() {
		return 1
	}
	if !app.document_resources_ready_for_capture() { return 0 }
	// Settling animation frames and transitions needs rendering updates.
	reason := app.capture_page_wait_reason()
	return if reason == '' || reason.starts_with('settling ') { 1 } else { 0 }
}

fn install_browser_font_resource_cache() {
	requestserver.install_native_font_response_cache_provider(browser_cached_font_response)
	requestserver.install_native_font_network_provider(start_worker_font_fetch)
}

// A network font request performed on a worker (see
// requestserver.NativeFontNetworkProvider): the worker uses the browser's
// resource path, with its blocking, disk cache and CORS request headers,
// and the frame loop resolves Fetch's pending response in the document
// storage that was current when the request started.
$if macos {
	#include <dispatch/dispatch.h>
}

fn C.dispatch_get_main_queue() voidptr
fn C.dispatch_async_f(queue voidptr, context voidptr, work voidptr)

struct WorkerFontFetch {
	pending &fetch.PendingResponse = unsafe { nil }
	request &fetch.Request = unsafe { nil }
	storage &platform.RetainedArena = unsafe { nil }
	scope   &browsernet.RequestScope = unsafe { nil }
}

struct WorkerFontResult {
	id       u64
	resource PreloadedResource
}

__global worker_font_fetches_ = map[u64]WorkerFontFetch{}
__global worker_font_fetch_next_id_ = u64(1)
// Started worker font fetches, for tests.
__global worker_font_fetch_starts_ = u64(0)
__global worker_font_results_ = chan WorkerFontResult{cap: 64}

fn start_worker_font_fetch(request &fetch.Request, pending &fetch.PendingResponse) {
	address := request.current_url().serialize()
	source := request.serialize_origin()
	id := worker_font_fetch_next_id_
	worker_font_fetch_next_id_++
	worker_font_fetch_starts_++
	persistent := platform.enter_persistent()
	scope := browsernet.new_request_scope()
	storage := platform.current_retained_allocation_owner()
	worker_font_fetches_[id] = WorkerFontFetch{
		pending: pending
		request: request
		storage: storage
		scope:   scope
	}
	owned_address := address.clone()
	owned_source := if source == 'null' { '' } else { source.clone() }
	platform.leave_persistent(persistent)
	if storage != unsafe { nil } {
		// A document released before the response arrives takes its request
		// and pending response with it.
		mut owner := unsafe { storage }
		owner.add_cleanup(fn [id] () { forget_worker_font_fetch(id) })
	}
	scope.retain()
	spawn fetch_font_on_worker(id, owned_address, owned_source, scope)
}

fn forget_worker_font_fetch(id u64) {
	fetch_record := worker_font_fetches_[id] or { return }
	fetch_record.scope.cancel()
	fetch_record.scope.release()
	worker_font_fetches_.delete(id)
}

fn fetch_font_on_worker(id u64, address string, source string, scope &browsernet.RequestScope) {
	defer { scope.release() }
	platform.retain_thread_allocations()
	resource := fetch_resource_job(ResourceFetchJob{url: address, request_type: 'font'}, source, scope)
	worker_font_results_ <- WorkerFontResult{id: id, resource: resource}
	// The main run loop services its dispatch queue between tasks; the frame
	// loop's poll alone left results waiting while no frame was due.
	$if macos {
		C.dispatch_async_f(C.dispatch_get_main_queue(), unsafe { nil }, voidptr(deliver_worker_font_fetches))
	}
}

fn deliver_worker_font_fetches(_ voidptr) {
	entry := platform.enter_persistent()
	defer { platform.leave_persistent(entry) }
	poll_worker_font_fetches()
}

// Resolves the pending responses of finished worker font fetches.
fn poll_worker_font_fetches() {
	if worker_font_fetches_.len == 0 { return }
	for {
		mut result := WorkerFontResult{}
		select {
			finished := <-worker_font_results_ { result = finished }
			else { return }
		}
		fetch_record := worker_font_fetches_[result.id] or { continue }
		worker_font_fetches_.delete(result.id)
		fetch_record.scope.release()
		mut allocations := platform.RetainedArenaScope{}
		if fetch_record.storage != unsafe { nil } {
			mut storage := unsafe { fetch_record.storage }
			allocations = storage.enter_nested()
		}
		mut pending := unsafe { fetch_record.pending }
		pending.resolve(worker_font_response(fetch_record.request, result.resource))
		allocations.finish()
	}
}

fn worker_font_response(request &fetch.Request, resource PreloadedResource) &fetch.Response {
	if resource.error != '' { return fetch.Response.network_error(resource.error) }
	mut response := fetch.Response.create()
	response.status = u16(if resource.status_code == 0 { 200 } else { resource.status_code })
	response.url_list = request.url_list.clone()
	for header in resource.response_headers {
		response.header_list.append(http.Header{name: header.name, value: header.value})
	}
	response.set_body_bytes(resource.body.bytes())
	return response
}

fn browser_cached_font_response(request &fetch.Request) ?&fetch.Response {
	destination := request.destination or { return none }
	if destination != .font
		|| request.current_url().scheme() !in ['http', 'https'] { return none }
	address := request.current_url().serialize()
	accept := request.header_list.get('Accept') or { '*/*' }
	for key in [resource_accept_cache_key_for_header(address, accept), address] {
		path := browser_cache_entry_path(browser_cache_root(), 'resources', key)
		entry := browser_resource_cache_entry(path) or { continue }
		if entry.final_url != address { continue }
		if key == address && resource_response_varies_on_accept(entry.headers) { continue }
		decision := cachepolicy.evaluate(request.cache_policy_request(), entry.metadata,
			cachepolicy.ReuseOptions{storage: .disk}, time.now().unix_milli())
		if !decision.can_reuse() { continue }
		mut response := fetch.Response.create()
		response.status = u16(entry.metadata.status)
		response.url_list = request.url_list.clone()
		for header in entry.headers {
			if header.name.to_lower() != 'age' {
				response.header_list.append(http.Header{name:header.name,value:header.value})
			}
		}
		response.header_list.append(http.Header{name: 'Age', value: decision.age_header_value()})
		response.set_body_bytes(entry.body.bytes())
		return response
	}
	return none
}

fn (app &BrowserApp) font_resources_ready_for_capture() bool {
	if app.document == unsafe { nil } { return false }
	owner := app.document.existing_font_face_set() or { return true }
	if owner.font_face_set_record() == unsafe { nil } { return true }
	fonts := unsafe { &css.FontFaceSet(owner.font_face_set_record()) }
	return fonts.status() == .loaded && fonts.ready_promise.state == .fulfilled
		&& !app.capture_waits_for_load_event_delayers()
		&& app.document.layout_is_up_to_date() && !app.document.needs_style_update_after_layout()
}

// The matched-endpoint capture (VOX_CAPTURE_SETTLE_ANIMATIONS=1) ends where
// Brave's does, whose readiness checks readyState once. A link that a script
// inserts after the load event fired counts as a load-event delayer here, but
// it can no longer delay that event; YouTube's player sheet held Vox's
// capture this way while the page settled.
fn (app &BrowserApp) capture_waits_for_load_event_delayers() bool {
	if capture_settle_animations && app.document.is_completely_loaded() { return false }
	return app.document.anything_is_delaying_the_load_event()
}

fn (app &BrowserApp) document_resources_ready_for_capture() bool {
	if app.document == unsafe { nil } || app.document.readiness() != .complete { return false }
	// Lazy images do not delay the document's load event. Once proximity has
	// started their requests, the captured viewport still needs their pixels.
	if loader := app.image_request_loader {
		if voidptr(loader.document) == voidptr(app.document) && loader.pending.len > 0 {
			return false
		}
	}
	// A synchronous cache hit can invalidate layout midway through a lazy-image
	// batch. After layout settles, another frame must resume its nearby tail
	// before capture can latch this viewport or scroll those images away.
	if app.has_resumable_lazy_image_requests() { return false }
	// Font and load-event delayers can settle before the queued load task
	// advances an interactive document to complete. Capture after that task.
	return app.font_resources_ready_for_capture()
}
