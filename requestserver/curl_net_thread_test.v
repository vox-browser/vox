module requestserver

import dom
import html
import net
import os
import time
import xhr

fn serve_net_thread_requests(mut listener net.TcpListener, count int) []string {
	mut paths := []string{}
	listener.set_accept_timeout(5 * time.second)
	for paths.len < count {
		mut socket := listener.accept() or { break }
		socket.set_read_timeout(3 * time.second)
		mut request := ''
		for !request.contains('\r\n\r\n') {
			mut bytes := []u8{len: 4096}
			n := socket.read(mut bytes) or { break }
			if n <= 0 { break }
			request += bytes[..n].bytestr()
		}
		path := request.all_after('GET ').all_before(' ')
		paths << path
		if path == '/slow' {
			// Headers and part of the body, then nothing until the client stops.
			socket.write_string('HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 100000\r\n\r\npartial') or {}
			mut rest := []u8{len: 16}
			_ := socket.read(mut rest) or { 0 }
		} else {
			body := 'net:${path}'
			socket.write_string('HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: ${body.len}\r\nConnection: close\r\n\r\n${body}') or {}
		}
		socket.close() or {}
	}
	return paths
}

fn net_thread_transport_settings(address string) (&html.EnvironmentSettingsObject, &html.EventLoop) {
	mut document := dom.Document.create(dom.URL{ value: address })
	document.set_origin(document.url.origin())
	window := html.WindowModel.create_top_level(document, none, 'net-thread-owner') or { panic(err) }
	mut realm := &html.ScriptingRealm{}
	settings := html.WindowEnvironmentSettingsObject.setup(window, document.url, mut realm, none,
		document.url, document.origin()).settings
	return settings, settings.responsible_event_loop()
}

fn close_shared_curl_pools() {
	for key in curl_connection_pools_.keys() {
		mut pool := curl_connection_pools_[key] or { continue }
		pool.close()
		curl_connection_pools_.delete(key)
	}
}

// A shared pool's transfers run on its network thread; the main thread only
// receives their headers, bodies and completions.
fn test_shared_pool_transfers_complete_and_stop_on_the_network_thread() {
	$if !macos { return }
	if main_thread_curl { return }
	previous := os.getenv_opt('NO_PROXY')
	os.setenv('NO_PROXY', '*', true)
	defer {
		if value := previous { os.setenv('NO_PROXY', value, true) } else { os.unsetenv('NO_PROXY') }
		close_shared_curl_pools()
	}
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	defer { listener.close() or {} }
	address := 'http://${listener.addr()!}/owner'
	server := spawn serve_net_thread_requests(mut listener, 9)
	settings, owner := net_thread_transport_settings(address)
	mut connection := CurlConnection.create_pooled()!
	defer { connection.close() }
	mut requests := []&xhr.XMLHttpRequest{}
	for index in 0 .. 8 {
		mut request := xhr.XMLHttpRequest.construct_in_settings(settings, connection.fetch_host())
		request.open('GET', '/burst/${index}', true, none, none)!
		request.send()!
		requests << request
	}
	mut loop := owner
	deadline := time.sys_mono_now() + 10 * time.second
	loop.spin_until(fn [requests, deadline] () bool {
		if time.sys_mono_now() >= deadline { return true }
		return requests.all(it.state == .done)
	})
	assert curl_connection_pools_.values().any(it.net_ != unsafe { nil })
	for index, request in requests {
		assert request.state == .done
		assert request.status() == 200
		assert request.response_text()! == 'net:/burst/${index}'
		assert request.events.filter(it.type_ == 'load').len == 1
	}
	assert connection.active_request_count() == 0

	// Stopping a transfer whose body is still arriving removes it from the
	// thread; no event reaches the aborted request afterwards.
	mut slow := xhr.XMLHttpRequest.construct_in_settings(settings, connection.fetch_host())
	slow.open('GET', '/slow', true, none, none)!
	slow.send()!
	loading_deadline := time.sys_mono_now() + 5 * time.second
	loop.spin_until(fn [slow, loading_deadline] () bool {
		return slow.state == .loading || time.sys_mono_now() >= loading_deadline
	})
	assert slow.state == .loading
	slow.abort()
	settle := time.sys_mono_now() + 200 * time.millisecond
	loop.spin_until(fn [settle] () bool { return time.sys_mono_now() >= settle })
	assert slow.events.filter(it.type_ == 'abort').len == 1
	assert slow.events.filter(it.type_ == 'load').len == 0
	assert connection.active_request_count() == 0
	listener.close() or {}
	paths := server.wait()
	assert paths.len == 9
}
