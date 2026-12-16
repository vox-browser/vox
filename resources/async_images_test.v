module main

import adblock
import browsernet
import encoding.base64
import html
import net
import net.http
import os
import page
import time

const async_browser_image_png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII='

fn serve_async_browser_image(mut listener net.TcpListener, requested chan bool, release chan bool, finished chan bool) {
	mut socket := listener.accept() or { panic(err) }
	defer { socket.close() or {} }
	socket.set_read_timeout(5 * time.second)
	mut input := []u8{len: 4096}
	_ := socket.read(mut input) or { panic(err) }
	requested <- true
	select {
		_ := <-release {}
		5 * time.second { panic('image response was never released') }
	}
	pixels := base64.decode(async_browser_image_png).bytestr()
	socket.write_string('HTTP/1.1 200 OK\r\nContent-Type: image/png\r\nContent-Length: ${pixels.len}\r\nConnection: close\r\n\r\n${pixels}') or { panic(err) }
	finished <- true
}

fn test_search_document_paints_and_runs_scripts_while_shared_thumbnail_response_is_blocked() {
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	listener.set_accept_timeout(5 * time.second)
	defer { listener.close() or {} }
	address := 'http://${listener.addr()!}'
	requested := chan bool{cap: 1}
	release := chan bool{cap: 1}
	finished := chan bool{cap: 1}
	spawn serve_async_browser_image(mut listener, requested, release, finished)
	owner := page.Page.create(1)!
	mut app := &BrowserApp{page_model: owner, script_policy: .enabled, viewport_width: 320, viewport_height: 200}
	app.start_page_preload(LoadedPage{
		url: '${address}/search'
		markup: '<!doctype html><p>Search results are ready</p><input id="query"><img id="one" src="/shared.png" width="1" height="1"><img id="two" src="/shared.png" width="1" height="1"><script>globalThis.ran=true;globalThis.loaded=0;window.addEventListener("load",()=>loaded++);</script>'
		content_type: 'text/html'
	}, true)
	app.poll_page_preload()
	defer { app.js_runtime.close(); app.document.finalize() }
	assert app.pending_page_preload == none
	assert app.paint_commands.any(it.text.contains('Search results are ready'))
	assert app.js_runtime.evaluate_host('ran&&!one.complete&&!two.complete&&loaded===0')! == 'true'
	assert app.document.anything_is_delaying_the_load_event()
	assert <-requested
	loader := app.image_request_loader or { panic('missing native image loader') }
	assert loader.pending.len == 1
	for _, callbacks in loader.pending { assert callbacks.len == 2 }
	// Neither painting nor script bindings wait for this response. Loading
	// completes once for the shared URL and updates both native image models.
	release <- true
	assert <-finished
	// Navigation readiness is delivered by queued HTML tasks even after
	// the image completion has released the last load-event delayer.
	mut loop := html.main_thread_event_loop()
	deadline := time.sys_mono_now() + 5 * time.second
	for app.document.readiness() != .complete && time.sys_mono_now() < deadline {
		app.poll_browser_image_requests()
		loop.process()
		app.poll_javascript_tasks()
		time.sleep(time.millisecond)
	}
	observed := app.js_runtime.evaluate_host('JSON.stringify([one.complete,two.complete,one.naturalWidth,two.naturalWidth,loaded])')!
	assert observed == '[true,true,1,1,1]'
	assert loader.pending.len == 0 && !app.document.anything_is_delaying_the_load_event()
	listener.set_accept_timeout(30 * time.millisecond)
	if mut extra := listener.accept() {
		extra.close() or {}
		assert false, 'duplicate thumbnail request'
	}
}

fn test_image_transfer_reuses_slot_without_running_document_callbacks() {
	mut first := net.listen_tcp(.ip, '127.0.0.1:0')!
	mut second := net.listen_tcp(.ip, '127.0.0.1:0')!
	first.set_accept_timeout(5 * time.second)
	second.set_accept_timeout(5 * time.second)
	defer {
		first.close() or {}
		second.close() or {}
	}
	first_requested := chan bool{cap: 1}
	second_requested := chan bool{cap: 1}
	first_release := chan bool{cap: 1}
	second_release := chan bool{cap: 1}
	first_finished := chan bool{cap: 1}
	second_finished := chan bool{cap: 1}
	spawn serve_async_browser_image(mut first, first_requested, first_release, first_finished)
	spawn serve_async_browser_image(mut second, second_requested, second_release, second_finished)
	address := 'http://${first.addr()!}'
	owner := page.Page.create(1)!
	mut app := &BrowserApp{page_model: owner, script_policy: .disabled, viewport_width: 320, viewport_height: 200}
	app.install_loaded_page(LoadedPage{url: '${address}/document', markup: '<!doctype html><p>Image queue</p>'}, false)
	mut loader := app.image_request_loader or { panic('missing image loader') }
	defer { loader.cancel(); app.document.finalize() }
	source := app.document.url.serialize()
	initial := '${address}/initial.png'
	waiting := 'http://${second.addr()!}/waiting.png'
	mut marker := &AsyncImageCompletionMarker{}
	// Fill the other slots so both real transfers must use the same permit.
	loader.transfers.active = max_browser_image_fetches - 1
	loader.pending[source + '\n' + initial] = [html.HTMLImageFetchCompletion(fn [mut marker] (decoded ?html.DecodedImageData) {
		assert decoded != none
		marker.called = true
	})]
	loader.transfers.enqueue(BrowserImageFetchJob{url: initial, source_url: source})
	loader.transfers.enqueue(BrowserImageFetchJob{url: waiting, source_url: source})
	loader.start_queued_fetches()
	assert <-first_requested
	first_release <- true
	assert <-first_finished
	if refill_image_queue_on_main {
		deadline := time.sys_mono_now() + 5 * time.second
		for loader.results.len == 0 && time.sys_mono_now() < deadline {
			time.sleep(time.millisecond)
		}
		assert second_requested.len == 0
		app.poll_browser_image_requests()
		assert marker.called
	}
	select {
		ready := <-second_requested { assert ready }
		5 * time.second { panic('queued image was never requested') }
	}
	if !refill_image_queue_on_main {
		assert !marker.called
		assert loader.results.len == 1
		app.poll_browser_image_requests()
		assert marker.called
	}
	second_release <- true
	assert <-second_finished
}

fn test_worker_slot_refill_respects_waiting_cors_requests_and_cancellation() {
	mut queue := new_browser_image_transfer_queue()
	queue.active = max_browser_image_fetches
	queue.enqueue(BrowserImageFetchJob{url: 'https://images.test/queued.png'})
	queue.set_cors_waiting()
	assert queue.finish_and_refill() == none
	assert queue.active == max_browser_image_fetches - 1
	assert queue.claim_job() == none
	assert queue.claim_cors(true)
	assert queue.active == max_browser_image_fetches
	queue.cancel()
	assert queue.finish_and_refill() == none
	assert queue.jobs.len == 0
}

fn test_cached_image_keeps_its_natural_dimensions_in_the_first_layout() {
	owner := page.Page.create(1)!
	resource_url := 'https://async-native-image.test/cached.png'
	mut app := &BrowserApp{
		page_model: owner
		script_policy: .enabled
		viewport_width: 320
		viewport_height: 200
		navigation_preloaded_resources: {
			resource_url: PreloadedResource{url: resource_url, body: base64.decode(async_browser_image_png).bytestr(), request_type: 'image'}
		}
	}
	app.install_loaded_page(LoadedPage{
		url: 'https://async-native-image.test/'
		markup: '<!doctype html><img id="thumbnail" src="/cached.png"><script>globalThis.initialWidth=thumbnail.naturalWidth</script>'
		content_type: 'text/html'
	}, false)
	defer { app.js_runtime.close(); app.document.finalize() }
	assert app.js_runtime.evaluate_host('initialWidth===1&&thumbnail.complete')! == 'true'
	assert app.document.get_element_by_id('thumbnail')?.get_bounding_client_rect().width == 1
	assert !app.document.anything_is_delaying_the_load_event()
}

// JPEG and WebP replay decodes the response bytes, not the image model. A
// synchronous disk-cache hit must leave them where replay looks, or the first
// frame requests the image again and repaints the document when it arrives.
fn test_static_disk_cached_image_response_reaches_the_replay_cache_before_paint() {
	previous_cache := os.getenv_opt('LADYBIRD_CACHE_DIR')
	cache := os.join_path(os.temp_dir(), 'vox-disk-image-retention-${os.getpid()}-${time.sys_mono_now()}')
	os.setenv('LADYBIRD_CACHE_DIR', cache, true)
	defer {
		if value := previous_cache { os.setenv('LADYBIRD_CACHE_DIR', value, true) }
		else { os.unsetenv('LADYBIRD_CACHE_DIR') }
		os.rmdir_all(cache) or {}
	}
	resource_url := 'https://async-native-image.test/thumb.png?width=140&s=1'
	pixels := base64.decode(async_browser_image_png).bytestr()
	cache_resource_response_headers_with_status(resource_url, resource_url, pixels,
		[adblock.ResponseHeader{name: 'content-type', value: 'image/png'},
			adblock.ResponseHeader{name: 'cache-control', value: 'public, max-age=60'},
			adblock.ResponseHeader{name: 'date', value: time.utc().http_header_string()}], 200)
	source_url := 'https://async-native-image.test/listing'
	assert disk_cached_browser_resource_after_filter(resource_url, source_url, 'image',
		browsernet.FilteredRequest{url: resource_url})?.body == pixels
	assert disk_cached_browser_resource_after_filter(resource_url, source_url, 'image',
		browsernet.FilteredRequest{url: source_url}) == none
	assert disk_cached_browser_resource_after_filter(resource_url, source_url, 'image',
		browsernet.FilteredRequest{url: resource_url, replacement: http.Response{}}) == none
	owner := page.Page.create(1)!
	mut app := &BrowserApp{page_model: owner, script_policy: .disabled, viewport_width: 320, viewport_height: 200}
	app.install_loaded_page(LoadedPage{
		url: source_url
		markup: '<!doctype html><img id="thumb" src="/thumb.png?width=140&amp;s=1" width="1" height="1">'
		content_type: 'text/html'
	}, false)
	defer { app.document.finalize() }
	assert app.js_runtime == unsafe { nil }
	loader := app.image_request_loader or { panic('missing native image loader') }
	// The disk cache answered the request synchronously; nothing is in flight.
	assert loader.pending.len == 0 && loader.transfers.jobs.len == 0
	assert app.document.get_element_by_id('thumb')?.get_bounding_client_rect().width == 1
	app.poll_browser_image_requests()
	retained := app.resource_cache[resource_url] or { panic('disk-cached image response was not retained') }
	assert retained.body == pixels && retained.error == '' && retained.request_type == 'image'
	assert loader.disk_cache_responses.len == 0
	assert app.background_resource_pending.len == 0
}

fn test_superseded_native_image_completion_cannot_mutate_replacement_document() {
	owner := page.Page.create(1)!
	mut app := &BrowserApp{page_model: owner, script_policy: .enabled, viewport_width: 320, viewport_height: 200}
	app.install_loaded_page(LoadedPage{
		url: 'https://async-native-image.test/'
		markup: '<!doctype html><p id="old">Old document</p><script>globalThis.ran=true</script>'
	}, false)
	mut old := app.document
	mut loader := app.image_request_loader or { panic('missing loader') }
	mut marker := &AsyncImageCompletionMarker{}
	key := old.url.serialize() + '\nhttps://async-native-image.test/stale.png'
	on_complete := fn [marker] (_ ?html.DecodedImageData) {
		mut mutable_marker := unsafe { &AsyncImageCompletionMarker(marker) }
		mutable_marker.called = true
	}
	loader.pending[key] = [html.HTMLImageFetchCompletion(on_complete)]
	app.install_loaded_page(LoadedPage{
		url: 'https://async-native-image.test/replacement'
		markup: '<!doctype html><p id="new">Replacement document</p>'
	}, false)
	defer { app.document.finalize(); old.finalize() }
	loader.results <- PreloadedResource{url: 'https://async-native-image.test/stale.png', source_url: old.url.serialize(), body: base64.decode(async_browser_image_png).bytestr()}
	app.poll_browser_image_requests()
	assert !marker.called
	assert app.document.get_element_by_id('new') != none
}

@[heap]
struct AsyncImageCompletionMarker {
mut:
	called bool
}

fn test_failed_script_preload_does_not_suppress_image_request_for_the_same_url() {
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	listener.set_accept_timeout(5 * time.second)
	defer { listener.close() or {} }
	address := 'http://${listener.addr()!}'
	requested := chan bool{cap: 1}
	release := chan bool{cap: 1}
	finished := chan bool{cap: 1}
	spawn serve_async_browser_image(mut listener, requested, release, finished)
	owner := page.Page.create(1)!
	resource_url := '${address}/mixed'
	mut app := &BrowserApp{
		page_model: owner
		script_policy: .enabled
		viewport_width: 320
		viewport_height: 200
		navigation_preloaded_resources: {
			resource_url: PreloadedResource{url: resource_url, source_url: '${address}/search', error: 'Script response rejected', request_type: 'script'}
		}
	}
	app.install_loaded_page(LoadedPage{
		url: '${address}/search'
		markup: '<!doctype html><script src="/mixed"></script><img id="thumbnail" src="/mixed"><script>globalThis.ran=true</script>'
		content_type: 'text/html'
	}, false)
	defer { app.js_runtime.close(); app.document.finalize() }
	assert app.js_runtime.evaluate_host('ran&&!thumbnail.complete')! == 'true'
	assert <-requested
	release <- true
	assert <-finished
	deadline := time.sys_mono_now() + 5 * time.second
	for app.document.anything_is_delaying_the_load_event() && time.sys_mono_now() < deadline {
		app.poll_browser_image_requests()
		time.sleep(time.millisecond)
	}
	assert app.js_runtime.evaluate_host('thumbnail.complete&&thumbnail.naturalWidth===1')! == 'true'
}

fn test_retained_redirect_requires_the_current_loaders_exact_response() {
	mut document := html.parse_document('<!doctype html><body>')
	defer { document.finalize() }
	mut loader := new_browser_image_request_loader(document, map[string]PreloadedResource{})
	defer { loader.cancel() }
	app := BrowserApp{
		document: document
		image_request_loader: loader
	}
	source := 'https://example.test/page'
	address := 'https://example.test/image'
	final := 'https://example.test/final.png'
	response := persistent_preloaded_resource(PreloadedResource{
		url: address
		final_url: final
		request_type: 'image'
		source_url: source
		status_code: 200
		body: 'pixels'
		image_redirect: &browsernet.ImageRedirect{
			from_url: address
			to_url: final
			headers: [adblock.ResponseHeader{ name: 'Location', value: '/final.png' }]
		}
	})
	assert !app.can_replay_image_redirect(response, source)
	loader.redirects[address] = response.image_redirect or { panic('lost redirect') }
	assert app.can_replay_image_redirect(response, source) == !disable_image_redirect_replay
	assert !app.can_replay_image_redirect(response, source + '/other')
	assert !app.can_replay_image_redirect(persistent_preloaded_resource(response), source)
	assert !app.can_replay_image_redirect(PreloadedResource{ ...response, final_url: final + '?new' }, source)
	assert !app.can_replay_image_redirect(PreloadedResource{ ...response, request_type: 'script' }, source)
	assert !app.can_replay_image_redirect(PreloadedResource{ ...response, error: 'failed' }, source)
	if !disable_image_redirect_replay {
		filtered := app.filter_retained_image(response, source)!
		assert filtered.body == 'pixels'
	}
}
