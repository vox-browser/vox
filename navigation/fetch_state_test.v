module main

import adblock
import browserjs
import dom
import html
import libjs
import net
import os
import platform
import time

fn navigation_fetch_state_app() &BrowserApp {
	mut document := parse_browser_navigation_document('<!doctype html><p>Previous page</p>',
		dom.URL{value: 'https://navigation-fetch.test/'}, none)
	document.update_readiness(.complete)
	mut app := &BrowserApp{
		document: document
		navigation_generation: 1
		navigation_results: chan NavigationResult{cap: 4}
		background_resource_results: chan PreloadedResource{cap: 4}
	}
	app.memory_maintenance.document_changed(1_000_000_000)
	return app
}

fn gated_navigation_fetch(mut listener net.TcpListener, requested chan bool, release chan bool) {
	mut connection := listener.accept() or { panic(err) }
	defer { connection.close() or {} }
	connection.set_read_timeout(5 * time.second)
	mut bytes := []u8{len: 4096}
	connection.read(mut bytes) or { panic(err) }
	requested <- true
	_ := <-release
	body := '<!doctype html><p>Next page</p>'
	connection.write_string('HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nContent-Length: ${body.len}\r\nConnection: close\r\n\r\n${body}') or { panic(err) }
}

fn test_running_navigation_fetch_blocks_idle_collection_until_response_is_consumed() {
	cache := os.join_path(os.temp_dir(), 'vox-fetch-state-${os.getpid()}-${time.sys_mono_now()}')
	previous_cache := os.getenv_opt('LADYBIRD_CACHE_DIR')
	os.setenv('LADYBIRD_CACHE_DIR', cache, true)
	defer {
		if previous := previous_cache { os.setenv('LADYBIRD_CACHE_DIR', previous, true) }
		else { os.unsetenv('LADYBIRD_CACHE_DIR') }
		os.rmdir_all(cache) or {}
	}
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	listener.set_accept_timeout(5 * time.second)
	defer { listener.close() or {} }
	mut app := navigation_fetch_state_app()
	mut old := app.document
	defer { app.document.finalize(); old.finalize() }
	requested := chan bool{cap: 1}
	release := chan bool{cap: 1}
	worker := spawn gated_navigation_fetch(mut listener, requested, release)
	app.address = 'http://${listener.addr()!}/next'
	app.start_navigation_fetch(PendingNavigation{
		resolved: app.address
		generation: app.navigation_generation
	})
	assert <-requested
	assert app.pending_navigation == none
	assert app.has_navigation_fetch_in_flight()
	app.release_unused_memory_if_idle(3_000_000_000)
	assert app.memory_maintenance.pending_document_work
	assert app.memory_maintenance.next_check_ns == 0
	release <- true
	worker.wait()
	deadline := time.sys_mono_now() + 5 * time.second
	for app.navigation_results.len == 0 && time.sys_mono_now() < deadline {
		time.sleep(time.millisecond)
	}
	assert app.navigation_results.len == 1
	// The response is still pending UI consumption, so cleanup remains deferred.
	app.release_unused_memory_if_idle(4_000_000_000)
	assert app.memory_maintenance.pending_document_work
	app.poll_navigation()
	assert !app.has_navigation_fetch_in_flight()
	assert voidptr(app.document) != voidptr(old)
	assert app.markup.contains('Next page')
}

fn test_stale_navigation_reply_cannot_clear_current_fetch_and_history_supersedes_it() {
	mut app := navigation_fetch_state_app()
	mut old := app.document
	defer { app.document.finalize(); old.finalize() }
	app.navigation_generation = 2
	app.navigation_fetch_generation = 2
	app.navigation_results <- NavigationResult{generation: 1}
	app.poll_navigation()
	assert app.has_navigation_fetch_in_flight()
	app.navigation_results <- NavigationResult{generation: 2, resolved: 'https://navigation-fetch.test/', error: 'offline'}
	app.poll_navigation()
	assert !app.has_navigation_fetch_in_flight()
	app.navigation_fetch_generation = 2
	app.navigation_generation++
	assert !app.has_navigation_fetch_in_flight()
}

fn serve_initial_navigation_resource(mut listener net.TcpListener, path string, content_type string,
	body string, received chan bool, release chan bool) {
	mut connection := listener.accept() or { panic(err) }
	defer { connection.close() or {} }
	connection.set_read_timeout(5 * time.second)
	mut bytes := []u8{len: 4096}
	count := connection.read(mut bytes) or { panic(err) }
	assert bytes[..count].bytestr().starts_with('GET ${path} ')
	if received.cap > 0 {
		received <- true
		select {
			_ := <-release {}
			5 * time.second { panic('stylesheet was not released') }
		}
	}
	connection.write_string('HTTP/1.1 200 OK\r\nContent-Type: ${content_type}\r\nCache-Control: no-store\r\nContent-Length: ${body.len}\r\nConnection: close\r\n\r\n${body}') or { panic(err) }
}

fn test_named_initial_stylesheet_fetch_starts_before_the_navigation_is_polled() {
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	listener.set_accept_timeout(5 * time.second)
	defer { listener.close() or {} }
	mut app := navigation_fetch_state_app()
	mut old := app.document
	defer { app.document.finalize(); old.finalize() }
	app.script_policy = .enabled
	app.layout_tree_only = true
	address := 'http://${listener.addr()!}/next'
	markup := '<!doctype html><html><head><base href="${address}"><meta http-equiv="Content-Type" content="text/html; charset=UTF-8"><link rel="stylesheet" title="Preferred" href="site.css"></head><body><p id="next">Next page</p><!--' +
		'x'.repeat(360 * 1024) + '--></body></html>'
	stylesheet_requested := chan bool{cap: 1}
	release_stylesheet := chan bool{cap: 1}
	main_response := spawn serve_initial_navigation_resource(mut listener, '/next',
		'text/html; charset=utf-8', markup, chan bool{}, chan bool{})
	app.start_navigation_fetch(PendingNavigation{resolved: address, generation: app.navigation_generation})
	main_response.wait()
	css := '#next { width: 73px }'
	stylesheet_response := spawn serve_initial_navigation_resource(mut listener, '/site.css',
		'text/css', css, stylesheet_requested, release_stylesheet)
	select {
		_ := <-stylesheet_requested {}
		5 * time.second { assert false, 'stylesheet was not requested before polling' }
	}
	deadline := time.sys_mono_now() + 5 * time.second
	for app.navigation_results.len == 0 && time.sys_mono_now() < deadline {
		time.sleep(time.millisecond)
	}
	assert app.navigation_results.len == 1
	app.poll_navigation()
	assert !app.has_navigation_fetch_in_flight()
	assert app.pending_page_preload != none
	assert voidptr(app.document) == voidptr(old)
	release_stylesheet <- true
	stylesheet_response.wait()
	commit_deadline := time.sys_mono_now() + 5 * time.second
	for app.pending_page_preload != none && time.sys_mono_now() < commit_deadline {
		app.poll_navigation()
		time.sleep(time.millisecond)
	}
	assert app.pending_page_preload == none
	assert app.address == address
	assert app.document.get_element_by_id('next')?.get_bounding_client_rect().width == 73
	stylesheet := app.resource_cache['http://${listener.addr()!}/site.css']
	assert stylesheet.body == css
}

fn test_initial_classic_script_preloads_overlap_and_execute_in_parser_order() {
	previous_setting := os.getenv_opt('VOX_PRELOAD_INITIAL_CLASSIC_SCRIPTS')
	os.setenv('VOX_PRELOAD_INITIAL_CLASSIC_SCRIPTS', '1', true)
	defer {
		if previous := previous_setting { os.setenv('VOX_PRELOAD_INITIAL_CLASSIC_SCRIPTS', previous, true) }
		else { os.unsetenv('VOX_PRELOAD_INITIAL_CLASSIC_SCRIPTS') }
	}
	mut page_listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	mut first_listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	mut second_listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	mut retry_listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	page_listener.set_accept_timeout(5 * time.second)
	first_listener.set_accept_timeout(5 * time.second)
	second_listener.set_accept_timeout(5 * time.second)
	retry_listener.set_accept_timeout(5 * time.second)
	defer {
		page_listener.close() or {}
		first_listener.close() or {}
		second_listener.close() or {}
		retry_listener.close() or {}
	}
	mut app := navigation_fetch_state_app()
	mut old := app.document
	defer {
		app.cancel_navigation_fetch()
		app.cancel_page_preload()
		if mut loader := app.script_request_loader { loader.cancel() }
		if app.js_runtime != unsafe { nil } { app.js_runtime.close() }
		app.document.finalize()
		old.finalize()
	}
	app.script_policy = .enabled
	app.js_engine = .libjs
	app.layout_tree_only = true
	page_address := page_listener.addr()!
	address := 'http://localhost:${page_address.port()!}/next'
	first := 'http://${first_listener.addr()!}/first.js'
	second := 'http://${second_listener.addr()!}/second.js'
	third := 'http://${retry_listener.addr()!}/third.js'
	markup := '<!doctype html><html><head><link rel="stylesheet" href="sheet.css"><script src="${first}" id="first"></script><script src="${second}" id="second"></script><script src="${third}" id="third"></script></head><body><p id="payload">ready</p></body></html>'
	first_requested := chan bool{cap: 1}
	second_requested := chan bool{cap: 1}
	release_first := chan bool{cap: 1}
	release_second := chan bool{cap: 1}
	mut main_response := spawn serve_initial_navigation_resource(mut page_listener, '/next',
		'text/html; charset=utf-8', markup, chan bool{}, chan bool{})
	mut first_response := spawn serve_initial_navigation_resource(mut first_listener, '/first.js',
		'text/javascript', 'globalThis.observed=document.currentScript.id;', first_requested, release_first)
	mut second_response := spawn serve_initial_navigation_resource(mut second_listener, '/second.js',
		'text/javascript', 'observed+=","+document.currentScript.id;', second_requested, release_second)
	retries := spawn serve_preloaded_script_retry(mut retry_listener)
	app.start_navigation_fetch(PendingNavigation{resolved: address, generation: app.navigation_generation})
	main_response.wait()
	stylesheet_requested := chan bool{cap: 1}
	release_stylesheet := chan bool{cap: 1}
	stylesheet := spawn serve_initial_navigation_resource(mut page_listener, '/sheet.css',
		'text/css', '#payload { color: green; }', stylesheet_requested, release_stylesheet)
	select {
		_ := <-stylesheet_requested {}
		5 * time.second { assert false, 'stylesheet did not start before polling' }
	}
	deadline := time.sys_mono_now() + 5 * time.second
	for app.navigation_results.len == 0 && time.sys_mono_now() < deadline { time.sleep(time.millisecond) }
	assert app.navigation_results.len == 1
	app.poll_navigation()
	assert app.pending_page_preload != none
	assert voidptr(app.document) == voidptr(old)
	select {
		_ := <-first_requested {}
		5 * time.second { assert false, 'first script waited for the stylesheet' }
	}
	select {
		_ := <-second_requested {}
		5 * time.second { assert false, 'second script waited for the stylesheet or first script' }
	}
	release_second <- true
	second_response.wait()
	release_stylesheet <- true
	stylesheet.wait()
	commit_deadline := time.sys_mono_now() + 5 * time.second
	for app.pending_page_preload != none && time.sys_mono_now() < commit_deadline {
		app.poll_navigation()
		time.sleep(time.millisecond)
	}
	assert app.document.get_element_by_id('payload') == none
	assert app.document.has_pending_parsing_blocking_script()
	assert app.pending_page_preload == none
	release_first <- true
	first_response.wait()
	mut loop := html.main_thread_event_loop()
	finish_deadline := time.sys_mono_now() + 5 * time.second
	for app.document.readiness() != .complete && time.sys_mono_now() < finish_deadline {
		app.poll_browser_script_requests()
		if loop.task_queue().has_runnable_tasks() { loop.process() }
		time.sleep(time.millisecond)
	}
	assert app.document.readiness() == .complete
	assert app.document.get_element_by_id('payload') != none
	assert app.js_runtime.evaluate_host('observed')! == 'first,second,third'
	assert retries.wait() == ['/third.js', '/third.js']
	assert app.js_messages == []
}

fn serve_preloaded_script_retry(mut listener net.TcpListener) []string {
	mut paths := []string{}
	for attempt in 0 .. 2 {
		mut connection := listener.accept() or { panic(err) }
		connection.set_read_timeout(5 * time.second)
		mut bytes := []u8{len: 4096}
		count := connection.read(mut bytes) or { panic(err) }
		paths << bytes[..count].bytestr().all_before('\r\n').split(' ')[1]
		if attempt == 0 {
			connection.write_string('HTTP/1.1 503 Service Unavailable\r\nContent-Length: 0\r\nConnection: close\r\n\r\n') or { panic(err) }
		} else {
			body := 'observed+=","+document.currentScript.id;'
			connection.write_string('HTTP/1.1 200 OK\r\nContent-Type: text/javascript\r\nCache-Control: no-store\r\nContent-Length: ${body.len}\r\nConnection: close\r\n\r\n${body}') or { panic(err) }
		}
		connection.close() or {}
	}
	return paths
}

fn test_initial_classic_script_discovery_requires_plain_cross_site_classics() {
	previous_setting := os.getenv_opt('VOX_PRELOAD_INITIAL_CLASSIC_SCRIPTS')
	defer {
		if previous := previous_setting { os.setenv('VOX_PRELOAD_INITIAL_CLASSIC_SCRIPTS', previous, true) }
		else { os.unsetenv('VOX_PRELOAD_INITIAL_CLASSIC_SCRIPTS') }
	}
	os.unsetenv('VOX_PRELOAD_INITIAL_CLASSIC_SCRIPTS')
	assert !initial_classic_script_preloads_allowed(LoadedPage{})
	reddit := 'https://old.reddit.com/r/example/'
	cdn := 'https://www.redditstatic.com/site.js'
	assert initial_classic_script_preloads_allowed(LoadedPage{url: reddit})
	assert !initial_classic_script_preloads_allowed(LoadedPage{url: 'http://old.reddit.com/'})
	assert !initial_classic_script_preloads_allowed(LoadedPage{url: 'https://old.reddit.com:8443/'})
	assert classic_script_preload_url(cdn, reddit)
	assert !classic_script_preload_url('https://other.test/site.js', reddit)
	assert !classic_script_preload_url('https://www.redditstatic.com:8443/site.js', reddit)
	os.setenv('VOX_PRELOAD_INITIAL_CLASSIC_SCRIPTS', '0', true)
	assert !initial_classic_script_preloads_allowed(LoadedPage{url: reddit})
	os.setenv('VOX_PRELOAD_INITIAL_CLASSIC_SCRIPTS', '1', true)
	assert initial_classic_script_preloads_allowed(LoadedPage{})
	page_url := 'https://page.test/'
	remote := 'https://scripts.test'
	base := '<!doctype html><html><head><script src="${remote}/a.js" type="text/javascript"></script>'
	markup := base + '<script src="${remote}/a.js"></script><script src="/same.js"></script><script src="${remote}/credentialed.js" crossorigin></script><script src="${remote}/delayed.js" defer></script><script src="${remote}/async.js" async></script><script src="${remote}/module.js" type="module"></script><script src="${remote}/checked.js" integrity="sha256-abc"></script><script src="http://scripts.test/insecure.js"></script></head><body></body></html>'
	discovery := collect_tokenized_navigation_preloads(markup, page_url, 'UTF-8',
		stylesheets_only: true, prefetch_classic_scripts: true) or { panic('valid discovery document') }
	assert discovery.classic_scripts == ['${remote}/a.js']
	assert collect_tokenized_navigation_preloads(base + '<meta http-equiv="Content-Security-Policy" content="script-src none"></head><body></body></html>',
		page_url, 'UTF-8', prefetch_classic_scripts: true) == none
	assert !initial_classic_script_preloads_allowed(LoadedPage{response_headers: [
		adblock.ResponseHeader{name: 'CONTENT-SECURITY-POLICY', value: "script-src 'none'"},
	]})
}

fn prepare_navigation_classic_on_worker(source string) ?&libjs.ParsedSource {
	platform.retain_thread_allocations()
	return browserjs.preparse_retained_classic_script(source)
}

fn test_preparsed_classic_execution_checks_the_live_source_bytes() {
	mut runtime := browserjs.Runtime.create_with_engine(.libjs)
	defer { runtime.close() }
	address := 'https://scripts.example/large.js'
	padding := ' '.repeat(64 * 1024)
	original := 'globalThis.preparsedValue = 41;\n//${padding}'
	task := spawn prepare_navigation_classic_on_worker(original)
	parsed := task.wait() or { panic('Worker rejected valid classic syntax') }
	runtime.run_preparsed_classic_document_script(browserjs.ScriptSource{code: original, url: address}, parsed)!
	assert !parsed.syntax_is_released()
	assert runtime.evaluate_host('preparsedValue')! == '41'

	task_again := spawn prepare_navigation_classic_on_worker(original)
	stale := task_again.wait() or { panic('Worker rejected valid classic syntax') }
	runtime.run_preparsed_classic_document_script(browserjs.ScriptSource{
		code: 'globalThis.preparsedValue = 42;'
		url: address
	}, stale)!
	assert stale.syntax_is_released()
	assert runtime.evaluate_host('preparsedValue')! == '42'
}

fn test_page_dependency_wait_blocks_idle_collection_then_keeps_cleanup_available() {
	mut app := navigation_fetch_state_app()
	defer { app.document.finalize() }
	app.pending_page_preload = PendingPagePreload{
		generation: app.navigation_generation
		remaining: 1
		results: chan PreloadedResource{cap: 1}
	}
	app.release_unused_memory_if_idle(3_000_000_000)
	assert app.memory_maintenance.pending_document_work
	assert app.memory_maintenance.next_check_ns == 0
	app.pending_page_preload = none
	app.release_unused_memory_if_idle(4_000_000_000)
	$if gcboehm ? {
		assert !app.memory_maintenance.pending_document_work
	} $else {
		assert app.memory_maintenance.pending_document_work
	}
}
