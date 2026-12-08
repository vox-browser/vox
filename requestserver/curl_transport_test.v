module requestserver

import browsersettings
import dom
import fetch
import html
import json2
import net
import os
import platform
import time
import xhr

fn socks_proxy_read_exact(mut socket net.TcpConn, size int) []u8 {
	mut result := []u8{len: size}
	mut offset := 0
	for offset < size {
		mut chunk := []u8{len: size - offset}
		count := socket.read(mut chunk) or { panic(err) }
		if count == 0 { panic('unexpected SOCKS proxy EOF') }
		for index in 0 .. count { result[offset + index] = chunk[index] }
		offset += count
	}
	return result
}

fn serve_native_socks_font_proxy(mut listener net.TcpListener) {
	mut socket := listener.accept() or { panic(err) }
	defer { socket.close() or {} }
	socket.set_read_timeout(3 * time.second)
	greeting := socks_proxy_read_exact(mut socket, 2)
	assert greeting[0] == 5
	assert u8(0) in socks_proxy_read_exact(mut socket, int(greeting[1]))
	socket.write([u8(5), 0]) or { panic(err) }
	connect := socks_proxy_read_exact(mut socket, 4)
	assert connect == [u8(5), 1, 0, 3], 'socks5h must send the hostname to the proxy'
	length := socks_proxy_read_exact(mut socket, 1)[0]
	assert socks_proxy_read_exact(mut socket, int(length)).bytestr() == 'vox-font-proxy.invalid'
	assert socks_proxy_read_exact(mut socket, 2) == [u8(0), 80]
	socket.write([u8(5), 0, 0, 1, 127, 0, 0, 1, 0, 80]) or { panic(err) }
	mut request := ''
	for !request.contains('\r\n\r\n') {
		mut chunk := []u8{len: 4096}
		count := socket.read(mut chunk) or { panic(err) }
		if count == 0 { panic('unexpected HTTP request EOF') }
		request += chunk[..count].bytestr()
	}
	assert request.starts_with('GET /font.woff ')
	socket.write_string('HTTP/1.1 200 OK\r\nContent-Type: font/woff\r\nAccess-Control-Allow-Origin: *\r\nContent-Length: 4\r\nConnection: close\r\n\r\nfont') or { panic(err) }
}

fn restore_native_proxy_test_environment(name string, previous ?string) {
	if value := previous { os.setenv(name, value, true) } else { os.unsetenv(name) }
}

fn test_vox_proxy_routes_native_fetch_through_socks5h_with_remote_dns() {
	$if !darwin && !linux {
		return
	}
	previous := os.getenv_opt('VOX_PROXY')
	previous_no_proxy := os.getenv_opt('NO_PROXY')
	previous_lower_no_proxy := os.getenv_opt('no_proxy')
	defer {
		restore_native_proxy_test_environment('VOX_PROXY', previous)
		restore_native_proxy_test_environment('NO_PROXY', previous_no_proxy)
		restore_native_proxy_test_environment('no_proxy', previous_lower_no_proxy)
	}
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	defer { listener.close() or {} }
	os.setenv('VOX_PROXY', 'socks5h://${listener.addr()!}', true)
	os.setenv('NO_PROXY', '', true)
	os.setenv('no_proxy', '', true)
	server := spawn serve_native_socks_font_proxy(mut listener)
	settings, owner := native_transport_settings('http://vox-font-proxy.invalid/owner')
	mut connection := CurlConnection.create()!
	defer { connection.close() }
	mut request := xhr.XMLHttpRequest.construct_in_settings(settings, connection.fetch_host())
	request.open('GET', '/font.woff', true, none, none)!
	request.send()!
	deadline := time.sys_mono_now() + 3 * time.second
	mut loop := owner
	loop.spin_until(fn [request, deadline] () bool {
		return request.state == .done || time.sys_mono_now() >= deadline
	})
	assert request.state == .done
	assert request.status() == 200
	assert request.response_text()! == 'font'
	assert connection.active_request_count() == 0
	server.wait()
}

fn test_saved_proxy_routes_native_fetch_and_disabled_settings_override_the_environment() {
	$if !darwin && !linux { return }
	directory := os.join_path(os.temp_dir(), 'vox-curl-settings-${os.getpid()}-${time.sys_mono_now()}')
	browsersettings.initialize(os.join_path(directory, 'settings.json'))!
	previous := os.getenv_opt('VOX_PROXY')
	previous_no_proxy := os.getenv_opt('NO_PROXY')
	previous_lower_no_proxy := os.getenv_opt('no_proxy')
	defer {
		restore_native_proxy_test_environment('VOX_PROXY', previous)
		restore_native_proxy_test_environment('NO_PROXY', previous_no_proxy)
		restore_native_proxy_test_environment('no_proxy', previous_lower_no_proxy)
		browsersettings.initialize(os.join_path(directory, 'absent.json')) or { panic(err) }
		os.rmdir_all(directory) or {}
	}
	os.setenv('VOX_PROXY', 'socks5h://127.0.0.1:1', true)
	os.setenv('NO_PROXY', '*', true)
	os.setenv('no_proxy', '*', true)
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	defer { listener.close() or {} }
	browsersettings.save(browsersettings.Proxy{ enabled: true, port: listener.addr()!.port()!.str() })!
	proxy_server := spawn serve_native_socks_font_proxy(mut listener)
	native_settings_fetch('http://vox-font-proxy.invalid/owner', '/font.woff', 200, 'font')
	proxy_server.wait()
	// A listed subresource on an unlisted page uses SOCKS5. The reverse stays
	// direct even with an ambient proxy, proving routing uses the destination.
	browsersettings.save(browsersettings.Proxy{ enabled: true, port: listener.addr()!.port()!.str(), sites: 'vox-font-proxy.invalid' })!
	scoped_proxy_server := spawn serve_native_socks_font_proxy(mut listener)
	native_settings_fetch('http://unlisted.invalid/owner', 'http://vox-font-proxy.invalid/font.woff', 200, 'font')
	scoped_proxy_server.wait()
	mut scoped_direct_listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	defer { scoped_direct_listener.close() or {} }
	scoped_direct_server := spawn serve_streaming_response(mut scoped_direct_listener)
	native_settings_fetch('http://vox-font-proxy.invalid/owner', 'http://${scoped_direct_listener.addr()!}/stream', 201, 'reality')
	scoped_direct_server.wait()
	// Clearing the saved checkbox must explicitly disable the ambient proxy.
	browsersettings.save(browsersettings.Proxy{})!
	os.setenv('NO_PROXY', '', true)
	os.setenv('no_proxy', '', true)
	mut direct_listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	defer { direct_listener.close() or {} }
	direct_server := spawn serve_streaming_response(mut direct_listener)
	native_settings_fetch('http://${direct_listener.addr()!}/owner', '/stream', 201, 'reality')
	direct_server.wait()
}

fn native_settings_fetch(address string, path string, status u16, body string) {
	settings, owner := native_transport_settings(address)
	mut connection := CurlConnection.create() or { panic(err) }
	defer { connection.close() }
	mut request := xhr.XMLHttpRequest.construct_in_settings(settings, connection.fetch_host())
	request.open('GET', path, true, none, none) or { panic(err) }
	request.send() or { panic(err) }
	deadline := time.sys_mono_now() + 3 * time.second
	mut loop := owner
	loop.spin_until(fn [request, deadline] () bool {
		return request.state == .done || time.sys_mono_now() >= deadline
	})
	assert request.state == .done
	assert request.status() == status
	assert request.response_text() or { panic(err) } == body
	assert connection.active_request_count() == 0
}

fn serve_streaming_response(mut listener net.TcpListener) {
	mut socket := listener.accept() or { panic(err) }
	defer { socket.close() or {} }
	mut input := []u8{len: 4096}
	_ := socket.read(mut input) or { panic(err) }
	socket.write_string('HTTP/1.1 201 Native reason\r\nContent-Type: text/plain; charset=UTF-8\r\nAccess-Control-Allow-Origin: *\r\nContent-Length: 7\r\nX-Transport: curl\r\nConnection: close\r\n\r\nreal') or { panic(err) }
	time.sleep(35 * time.millisecond)
	socket.write_string('ity') or { panic(err) }
}

fn test_curl_body_callback_copies_data_before_the_input_buffer_is_reused() {
	mut request := fetch.Request.create()
	params := fetch.FetchParams.create(request, fetch.FetchTimingInfo.create())
	pending := fetch.PendingResponse.create(mut request, none)
	mut body := fetch.Body.streaming()
	mut receiver := fetch.FetchedDataReceiver.create_for_stream(body.stream())
	receiver.set_body(body)
	native := &CurlRequest{
		connection_: &CurlConnection{}
		request_: request
		params_: params
		pending_: pending
		body_: body
		receiver_: receiver
		sent_headers_: true
	}
	mut buffer := [u8(`a`), `b`, `c`]
	assert curl_data_received(buffer.data, 1, 3, voidptr(native)) == 3
	buffer[0] = `d`
	assert curl_data_received(buffer.data, 1, 3, voidptr(native)) == 3
	buffer[1] = `z`
	receiver.handle_network_data(fetch.NetworkResponseData{}, .complete)
	assert body.fully_read()! == 'abcdbc'.bytes()
}

fn serve_redirect_response(mut listener net.TcpListener) string {
	mut redirected_request := ''
	for hop in 0 .. 2 {
		mut socket := listener.accept() or { panic(err) }
		socket.set_read_timeout(2 * time.second)
		mut input := []u8{len: 4096}
		mut request_head := ''
		for !request_head.contains('\r\n\r\n') {
			count := socket.read(mut input) or { panic(err) }
			if count == 0 { break }
			request_head += input[..count].bytestr()
		}
		response := if hop == 0 {
			'HTTP/1.1 103 Early Hints\r\nSet-Cookie: vox_redirect_hint=ignored; Path=/final\r\n\r\n' +
				'HTTP/1.1 302 Found\r\nLocation: /final\r\nContent-Length: 3\r\nConnection: close\r\n' +
				'Set-Cookie: vox_redirect_order=old; Path=/final\r\n' +
				'sEt-CoOkIe: vox_redirect_expiry=good; Path=/final; Expires=Wed, 09 Jun 2038 10:18:14 GMT\r\n' +
				'SET-COOKIE: vox_redirect_order=new; Path=/final\r\n\r\nold'
		} else {
			redirected_request = request_head
			'HTTP/1.1 200 Final\r\nContent-Type: text/plain\r\nContent-Length: 4\r\nConnection: close\r\n\r\nreal'
		}
		socket.write_string(response) or { panic(err) }
		socket.close() or {}
	}
	return redirected_request
}

fn native_transport_settings(address string) (&html.EnvironmentSettingsObject, &html.EventLoop) {
	mut document := dom.Document.create(dom.URL{ value: address })
	document.set_origin(document.url.origin())
	window := html.WindowModel.create_top_level(document, none, 'native-xhr-owner') or { panic(err) }
	mut realm := &html.ScriptingRealm{}
	settings := html.WindowEnvironmentSettingsObject.setup(window, document.url, mut realm, none, document.url, document.origin()).settings
	return settings, settings.responsible_event_loop()
}

fn test_actual_curl_socket_timer_transport_streams_into_owning_xhr_model() {
	$if !darwin && !linux {
		return
	}
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	defer { listener.close() or {} }
	address := 'http://${listener.addr()!}/owner'
	server := spawn serve_streaming_response(mut listener)
	settings, owner := native_transport_settings(address)
	mut connection := CurlConnection.create()!
	defer { connection.close() }
	mut request := xhr.XMLHttpRequest.construct_in_settings(settings, connection.fetch_host())
	request.open('GET', '/stream', true, none, none)!
	request.send()!
	assert request.state == .opened
	assert connection.active_request_count() == 1
	deadline := time.sys_mono_now() + 3 * time.second
	mut loop := owner
	loop.spin_until(fn [request, deadline] () bool {
		return request.state == .done || time.sys_mono_now() >= deadline
	})
	assert request.state == .done
	assert request.status() == 201
	assert request.status_text() == 'Native reason'
	assert request.response_text()! == 'reality'
	assert request.get_response_header('X-Transport')? == 'curl'
	assert request.response_url().ends_with('/stream')
	assert (request.fetch_request_ or { panic('missing live Fetch request') }).done
	assert connection.active_request_count() == 0
	assert request.events.filter(it.type_ == 'load').len == 1
	assert request.events.filter(it.type_ == 'loadend').len == 1
	server.wait()
}

// Hold each connection until the incoming burst pauses, then finish the whole
// batch. An unlimited multi opens all 64 at once; bounded transport must queue
// the remainder without dropping requests or their completion events.
fn serve_bounded_connection_burst(mut listener net.TcpListener, count int) int {
	mut completed := 0
	mut peak := 0
	listener.set_accept_timeout(150 * time.millisecond)
	for completed < count {
		mut batch := []&net.TcpConn{}
		for completed + batch.len < count {
			mut socket := listener.accept() or { break }
			batch << socket
		}
		if batch.len > peak { peak = batch.len }
		assert batch.len > 0, 'Timed out waiting for queued curl transfers'
		for mut socket in batch {
			socket.set_read_timeout(3 * time.second)
			mut request := ''
			for !request.contains('\r\n\r\n') {
				mut bytes := []u8{len: 4096}
				n := socket.read(mut bytes) or { panic(err) }
				assert n > 0
				request += bytes[..n].bytestr()
			}
			socket.write_string('HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 5\r\nConnection: close\r\n\r\nqueue') or { panic(err) }
			socket.close() or {}
		}
		completed += batch.len
	}
	return peak
}

fn test_curl_connection_queues_bursts_without_losing_completions() {
	$if !darwin && !linux { return }
	previous := os.getenv_opt('NO_PROXY')
	previous_lower := os.getenv_opt('no_proxy')
	os.setenv('NO_PROXY', '*', true)
	os.setenv('no_proxy', '*', true)
	defer {
		restore_native_proxy_test_environment('NO_PROXY', previous)
		restore_native_proxy_test_environment('no_proxy', previous_lower)
	}
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	defer { listener.close() or {} }
	address := 'http://${listener.addr()!}/owner'
	settings, owner := native_transport_settings(address)
	mut connection := CurlConnection.create()!
	defer { connection.close() }
	server := spawn serve_bounded_connection_burst(mut listener, 64)
	mut requests := []&xhr.XMLHttpRequest{}
	for index in 0 .. 64 {
		mut request := xhr.XMLHttpRequest.construct_in_settings(settings, connection.fetch_host())
		request.open('GET', '/burst/${index}', true, none, none)!
		request.send()!
		requests << request
	}
	deadline := time.sys_mono_now() + 10 * time.second
	mut loop := owner
	loop.spin_until(fn [requests, deadline] () bool {
		if time.sys_mono_now() >= deadline { return true }
		for request in requests {
			if request.state != .done { return false }
		}
		return true
	})
	assert connection.active_request_count() == 0
	for request in requests {
		assert request.state == .done
		assert request.status() == 200
		assert request.response_text()! == 'queue'
		assert request.events.filter(it.type_ == 'load').len == 1
		assert request.events.filter(it.type_ == 'loadend').len == 1
	}
	peak := server.wait()
	assert peak > 1
	assert peak <= curl_max_host_connections
}

fn test_source_stop_fetch_removes_the_real_curl_request_from_multi() {
	$if !darwin && !linux {
		return
	}
	settings, _ := native_transport_settings('http://127.0.0.1:54321/owner')
	mut connection := CurlConnection.create()!
	defer { connection.close() }
	mut request := fetch.Request.create()
	request.url_list = [dom.URL{ value: 'http://127.0.0.1:54321/pending' }]
	request.client = settings
	mut controller := fetch.fetch(request, fetch.FetchAlgorithms.create(fetch.FetchAlgorithmsInput{}), connection.fetch_host(), .no)
	assert connection.active_request_count() == 1
	controller.stop_fetch()
	assert connection.active_request_count() == 0
	assert controller.state() == .stopped
	platform.pump_native_events(0.001)
}

struct CurlPostLifecycleRecord {
	id          u64
	url         string
	event       string
	status      int
	curl_result int
}

fn test_post_lifecycle_traces_completion_and_cancellation() {
	$if !darwin && !linux { return }
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	defer { listener.close() or {} }
	origin := 'http://${listener.addr()!}'
	settings, owner := native_transport_settings('${origin}/owner')
	mut connection := CurlConnection.create()!
	defer { connection.close() }
	for stage in ['before', 'after'] {
		mut request := fetch.Request.create()
		request.method = 'POST'
		request.url_list = [dom.URL{value: '${origin}/${stage}?private=query#fragment'}]
		request.client = settings
		mut controller := fetch.fetch(request, fetch.FetchAlgorithms.create(fetch.FetchAlgorithmsInput{}), connection.fetch_host(), .no)
		assert connection.active_request_count() == 1
		if stage == 'after' {
			for connection.deferred_.run_one_deferred() {}
			assert connection.requests_.values()[0].in_multi_
		}
		controller.stop_fetch()
		assert connection.active_request_count() == 0
	}
	server := spawn serve_streaming_response(mut listener)
	mut request := xhr.XMLHttpRequest.construct_in_settings(settings, connection.fetch_host())
	request.open('POST', '/complete?private=query#fragment', true, none, none)!
	request.send()!
	deadline := time.sys_mono_now() + 3 * time.second
	mut loop := owner
	loop.spin_until(fn [request, deadline] () bool {
		return request.state == .done || time.sys_mono_now() >= deadline
	})
	assert request.state == .done
	assert request.status() == 201
	assert request.response_text()! == 'reality'
	assert connection.active_request_count() == 0
	server.wait()
	if curl_post_lifecycle_log_path == '' { return }
	mut events := []CurlPostLifecycleRecord{}
	for line in os.read_lines(curl_post_lifecycle_log_path)! {
		event := json2.decode[CurlPostLifecycleRecord](line)!
		if event.url.starts_with('${origin}/') { events << event }
	}
	assert events.map(it.event) == ['queued', 'cancelled', 'queued', 'started', 'cancelled', 'queued', 'started', 'completed']
	assert events.map(it.url.all_after(origin)) == ['/before', '/before', '/after', '/after', '/after', '/complete', '/complete', '/complete']
	assert events[0].id == events[1].id
	assert events[2].id == events[3].id && events[2].id == events[4].id
	assert events[5].id == events[6].id && events[5].id == events[7].id
	assert events[0].id != events[2].id && events[2].id != events[5].id
	assert events[7].status == 201 && events[7].curl_result == 0
}

fn test_actual_redirect_does_not_recursively_add_or_remove_handles_in_curl_body_callback() {
	$if !darwin && !linux {
		return
	}
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	defer { listener.close() or {} }
	server := spawn serve_redirect_response(mut listener)
	settings, owner := native_transport_settings('http://${listener.addr()!}/owner')
	mut connection := CurlConnection.create()!
	defer { connection.close() }
	mut request := xhr.XMLHttpRequest.construct_in_settings(settings, connection.fetch_host())
	request.open('GET', '/redirect', true, none, none)!
	request.send()!
	deadline := time.sys_mono_now() + 3 * time.second
	mut loop := owner
	loop.spin_until(fn [request, deadline] () bool {
		return request.state == .done || time.sys_mono_now() >= deadline
	})
	assert request.state == .done
	assert request.status() == 200
	assert request.response_text()! == 'real'
	assert request.response_url().ends_with('/final')
	assert connection.active_request_count() == 0
	assert (request.fetch_request_ or { panic('missing Fetch request') }).redirect_count == 1
	redirected_request := server.wait()
	assert redirected_request.contains('vox_redirect_order=new')
	assert redirected_request.contains('vox_redirect_expiry=good')
	assert !redirected_request.contains('vox_redirect_order=old')
	assert !redirected_request.contains('vox_redirect_hint')
}
