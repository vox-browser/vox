module main

import adblock
import css
import dom
import fetch
import html
import net
import os
import requestserver
import time

fn test_font_response_cache_requires_actual_status_headers_and_redirect_provenance() {
	previous := os.getenv_opt('LADYBIRD_CACHE_DIR')
	cache := os.join_path(os.temp_dir(), 'vox-font-provenance-${os.getpid()}-${time.sys_mono_now()}')
	os.setenv('LADYBIRD_CACHE_DIR', cache, true)
	defer {
		if value := previous { os.setenv('LADYBIRD_CACHE_DIR', value, true) } else { os.unsetenv('LADYBIRD_CACHE_DIR') }
		os.rmdir_all(cache) or {}
	}
	address := 'https://fonts-cache.example/font.ttf'
	mut request := fetch.Request.create()
	request.url_list = [dom.URL{value:address}]
	request.destination = .font
	headers := [adblock.ResponseHeader{name:'Content-Type',value:'font/ttf'},
		adblock.ResponseHeader{name:'Access-Control-Allow-Origin',value:'https://owner.example'},
		adblock.ResponseHeader{name:'Cache-Control',value:'public, max-age=60'},
		adblock.ResponseHeader{name:'Date',value:time.utc().http_header_string()}]
	cache_resource_response_headers(address, address, 'font bytes', headers)
	assert browser_cached_font_response(request) == none
	cache_resource_response_headers_with_status(address, address, 'font bytes', headers, 200)
	response := browser_cached_font_response(request) or { panic('missing cached font') }
	assert response.status == 200
	assert response.body?.bytes().bytestr() == 'font bytes'
	assert response.header_list.get('Access-Control-Allow-Origin')? == 'https://owner.example'
	assert response.url_list == request.url_list
	request.destination = .image
	assert browser_cached_font_response(request) == none
	request.destination = .font
	request.method = 'POST'
	assert browser_cached_font_response(request) == none
	request.method = 'GET'
	for status in [0, 199, 302, 404] {
		cache_resource_response_headers_with_status(address, address, 'font bytes', headers, status)
		assert browser_cached_font_response(request) == none
	}
	cache_resource_response_headers_with_status(address, 'https://elsewhere.example/font.ttf', 'font bytes', headers, 200)
	assert browser_cached_font_response(request) == none
	cache_resource_response_headers_with_status(address, address, 'font bytes', headers, 200)
	path := browser_cache_entry_path(cache, 'resources', address)
	os.rm(path + '.headers.json')!
	assert browser_cached_font_response(request) == none
	cache_resource_response_headers_with_status(address, address, 'font bytes', headers, 200)
	cache_resource_response_headers(address, address, 'unknown-status replacement', headers)
	assert !os.exists(path + '.status')
	assert browser_cached_font_response(request) == none
	cache_resource_response_headers_with_status(address, address, '', headers, 200)
	assert !os.exists(path + '.status')
}

fn test_cached_font_fetch_stays_asynchronous_and_enforces_cors_and_adblock() {
	$if !darwin { return }
	previous := os.getenv_opt('LADYBIRD_CACHE_DIR')
	cache := os.join_path(os.temp_dir(), 'vox-font-fetch-cache-${os.getpid()}-${time.sys_mono_now()}')
	os.setenv('LADYBIRD_CACHE_DIR', cache, true)
	install_browser_font_resource_cache()
	defer {
		requestserver.install_native_font_response_cache_provider(none)
		requestserver.install_native_font_network_provider(none)
		if value := previous { os.setenv('LADYBIRD_CACHE_DIR', value, true) } else { os.unsetenv('LADYBIRD_CACHE_DIR') }
		os.rmdir_all(cache) or {}
	}
	bytes := os.read_file('/System/Library/Fonts/Supplemental/Arial.ttf')!
	for index, address in ['https://fonts-cache.example/allowed.ttf',
		'https://fonts-cache.example/denied.ttf', 'https://www.google-analytics.com/analytics.js'] {
		mut document := html.parse_document_with_url('<!doctype html><body>font</body>', dom.URL{value:'https://owner-font-cache.example/'})
		document.set_origin(document.url.origin())
		_ = html.WindowModel.create_top_level(document, none, 'cached-font')!
		settings := unsafe { &html.EnvironmentSettingsObject(document.relevant_settings_object()) }
		mut owner := settings.responsible_event_loop()
		mut computer := css.FontComputer.create_for_document(document)
		mut set := css.FontFaceSet.create_for_font_computer(computer)
		mut transport := requestserver.NativeFontFetchTransport.create()!
		computer.set_fetch_host(transport.fetch_host())
		mut headers := [adblock.ResponseHeader{name:'Content-Type',value:'font/ttf'},
			adblock.ResponseHeader{name:'Cache-Control',value:'public, max-age=60'},
			adblock.ResponseHeader{name:'Date',value:time.utc().http_header_string()}]
		if index != 1 { headers << adblock.ResponseHeader{name:'Access-Control-Allow-Origin',value:'*'} }
		cache_resource_response_headers_with_status(address, address, bytes, headers, 200)
		mut face := css.FontFaceObject.construct_impl('Cached native font',
			css.FontFaceSource.from_string('url("${address}")'), css.FontFaceDescriptors{})
		set.add(face)!
		promise := face.load()
		assert face.status() == .loading
		assert promise.state == .pending
		deadline := time.sys_mono_now() + 4 * time.second
		owner.spin_until(fn [promise, deadline] () bool { return promise.state != .pending || time.sys_mono_now() >= deadline })
		if index == 0 {
			assert promise.state == .fulfilled
			assert face.status() == .loaded
			assert face.parsed_font != unsafe { nil }
			assert os.is_file(face.parsed_font.source_path)
		} else {
			assert promise.state == .rejected
			assert face.status() == .error
			assert face.parsed_font == unsafe { nil }
		}
		transport.close()
		document.finalize()
	}
}

fn test_capture_waits_for_existing_fonts_and_clean_layout_without_materializing_a_set() {
	mut document := html.parse_document('<!doctype html><body>font capture</body>')
	mut app := BrowserApp{document:document,layout_tree_only:true}
	defer { document.finalize() }
	assert document.existing_font_face_set() == none
	assert app.font_resources_ready_for_capture()
	assert document.existing_font_face_set() == none
	app.relayout(320, 240 + app.chrome_height())
	mut fonts := css.css_style_computer_for(document).font_face_set_
	assert !app.font_resources_ready_for_capture()
	assert !app.document_resources_ready_for_capture()
	document.update_readiness(.complete)
	loop := html.main_thread_event_loop()
	loop.update_font_face_sets_pending_on_the_environment([document])
	assert app.font_resources_ready_for_capture()
	assert app.document_resources_ready_for_capture()
	failed_face := css.FontFaceObject.construct_impl('Failed capture font',
		css.FontFaceSource.from_string(''), css.FontFaceDescriptors{})
	assert failed_face.status() == .error
	fonts.add(failed_face)!
	assert app.document_resources_ready_for_capture()
	fonts.switch_to_loading()
	assert !app.font_resources_ready_for_capture()
	assert !app.document_resources_ready_for_capture()
	fonts.switch_to_loaded()
	assert app.font_resources_ready_for_capture()
	assert app.document_resources_ready_for_capture()
	mut delayer := dom.DocumentLoadEventDelayer.new(mut document)
	assert !app.font_resources_ready_for_capture()
	assert !app.document_resources_ready_for_capture()
	delayer.finish()
	assert app.font_resources_ready_for_capture()
	assert app.document_resources_ready_for_capture()
	mut body := document.body()?.as_node().as_element()?
	body.set_attribute_value('style', 'width:71px')
	assert !app.font_resources_ready_for_capture()
	assert !app.document_resources_ready_for_capture()
	app.relayout(320, 240 + app.chrome_height())
	assert app.font_resources_ready_for_capture()
	assert app.document_resources_ready_for_capture()
}

fn test_capture_waits_for_completed_document_without_materializing_fonts() {
	assert !BrowserApp{}.document_resources_ready_for_capture()
	mut document := html.parse_document('<!doctype html><body>complete capture</body>')
	app := BrowserApp{document:document,layout_tree_only:true}
	defer { document.finalize() }
	assert document.existing_font_face_set() == none
	document.update_readiness(.loading)
	assert app.font_resources_ready_for_capture()
	assert !app.document_resources_ready_for_capture()
	document.update_readiness(.interactive)
	assert app.font_resources_ready_for_capture()
	assert !app.document_resources_ready_for_capture()
	document.update_readiness(.complete)
	assert app.document_resources_ready_for_capture()
	assert document.existing_font_face_set() == none
	document.update_readiness(.loading)
	assert !app.document_resources_ready_for_capture()
	assert document.existing_font_face_set() == none
}

fn serve_worker_fonts(mut listener net.TcpListener, font string) []string {
	mut requests := []string{}
	for _ in 0 .. 2 {
		mut socket := listener.accept() or { break }
		socket.set_read_timeout(2 * time.second)
		mut input := []u8{len: 8192}
		count := socket.read(mut input) or { 0 }
		request := input[..count].bytestr()
		requests << request
		response := if request.starts_with('GET /font.ttf ') {
			'HTTP/1.1 200 OK\r\nContent-Type: font/ttf\r\nAccess-Control-Allow-Origin: *\r\nContent-Length: ${font.len}\r\nConnection: close\r\n\r\n${font}'
		} else {
			'HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n'
		}
		socket.write_string(response) or {}
		socket.close() or {}
	}
	return requests
}

// Network font requests run on a worker: the main thread only resolves the
// response, so a busy main thread does not stall the transfer.
fn test_network_font_fetch_runs_on_a_worker_with_cors_request_headers() {
	$if !darwin { return }
	// The LAN-intrusion filter list blocks a page's requests to 127.0.0.1.
	was_enabled := adblock.is_enabled()
	adblock.set_enabled(false)
	defer { adblock.set_enabled(was_enabled) }
	previous := os.getenv_opt('LADYBIRD_CACHE_DIR')
	cache := os.join_path(os.temp_dir(), 'vox-worker-font-${os.getpid()}-${time.sys_mono_now()}')
	os.setenv('LADYBIRD_CACHE_DIR', cache, true)
	install_browser_font_resource_cache()
	defer {
		requestserver.install_native_font_response_cache_provider(none)
		requestserver.install_native_font_network_provider(none)
		if value := previous { os.setenv('LADYBIRD_CACHE_DIR', value, true) } else { os.unsetenv('LADYBIRD_CACHE_DIR') }
		os.rmdir_all(cache) or {}
	}
	font := os.read_file('/System/Library/Fonts/Supplemental/Arial.ttf')!
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	listener.set_accept_timeout(5 * time.second)
	defer { listener.close() or {} }
	server := spawn serve_worker_fonts(mut listener, font)
	base := 'http://${listener.addr()!}'
	for index, path in ['/font.ttf', '/missing.ttf'] {
		mut document := html.parse_document_with_url('<!doctype html><body>font</body>', dom.URL{value:'http://localhost/'})
		document.set_origin(document.url.origin())
		_ = html.WindowModel.create_top_level(document, none, 'worker-font')!
		settings := unsafe { &html.EnvironmentSettingsObject(document.relevant_settings_object()) }
		mut owner := settings.responsible_event_loop()
		mut computer := css.FontComputer.create_for_document(document)
		mut set := css.FontFaceSet.create_for_font_computer(computer)
		mut transport := requestserver.NativeFontFetchTransport.create()!
		computer.set_fetch_host(transport.fetch_host())
		mut face := css.FontFaceObject.construct_impl(if index == 0 { 'Worker font found' } else { 'Worker font missing' },
			css.FontFaceSource.from_string('url("${base}${path}")'), css.FontFaceDescriptors{})
		set.add(face)!
		starts := worker_font_fetch_starts_
		promise := face.load()
		deadline := time.sys_mono_now() + 5 * time.second
		owner.spin_until(fn [promise, deadline] () bool {
			poll_worker_font_fetches()
			return promise.state != .pending || time.sys_mono_now() >= deadline
		})
		assert worker_font_fetch_starts_ == starts + 1
		assert worker_font_fetches_.len == 0
		if index == 0 {
			assert promise.state == .fulfilled
			assert face.status() == .loaded
		} else {
			assert promise.state == .rejected
			assert face.status() == .error
		}
		transport.close()
		document.finalize()
	}
	requests := server.wait()
	assert requests.len == 2
	assert requests[0].starts_with('GET /font.ttf ')
	assert requests[0].to_lower().contains('\r\norigin: http://localhost\r\n')
	assert !requests[0].to_lower().contains('\r\ncookie:')
}
