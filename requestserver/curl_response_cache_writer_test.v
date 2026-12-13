module requestserver

import dom
import fetch
import html
import http
import net
import time
import xhr

@[heap]
struct CacheWriterRecord {
mut:
	keys    []string
	stores  []string
	statuses []u16
	headers []string
	times   []i64
}

fn serve_cacheable_chunks(mut listener net.TcpListener, status string) {
	mut socket := listener.accept() or { panic(err) }
	defer { socket.close() or {} }
	mut input := []u8{len: 4096}
	_ := socket.read(mut input) or { panic(err) }
	socket.write_string('HTTP/1.1 ${status}\r\nContent-Type: text/javascript\r\nAccess-Control-Allow-Origin: *\r\nCache-Control: public, max-age=31536000, immutable\r\nContent-Length: 11\r\nX-Cache-Test: yes\r\nConnection: close\r\n\r\nexport') or { panic(err) }
	time.sleep(35 * time.millisecond)
	socket.write_string(' x=1;') or { panic(err) }
}

fn cache_writer_settings(address string) (&html.EnvironmentSettingsObject, &html.EventLoop) {
	mut document := dom.Document.create(dom.URL{ value: address })
	document.set_origin(document.url.origin())
	window := html.WindowModel.create_top_level(document, none, 'native-cache-writer-owner') or { panic(err) }
	mut realm := &html.ScriptingRealm{}
	settings := html.WindowEnvironmentSettingsObject.setup(window, document.url, mut realm, none, document.url, document.origin()).settings
	return settings, settings.responsible_event_loop()
}

fn cache_writer_fetch(path string, status_line string, expected_status u16) {
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0') or { panic(err) }
	defer { listener.close() or {} }
	address := listener.addr() or { panic(err) }
	server := spawn serve_cacheable_chunks(mut listener, status_line)
	settings, owner := cache_writer_settings('http://${address}/')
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
	server.wait()
	assert request.state == .done
	assert request.status() == expected_status
	assert request.response_text() or { panic(err) } == 'export x=1;'
	assert connection.active_request_count() == 0
}

fn test_completed_fetch_bodies_reach_the_installed_cache_writer() {
	mut record := &CacheWriterRecord{}
	install_native_response_cache_writer(NativeResponseCacheWriter{
		key: fn [mut record] (request &fetch.Request, status u16, headers &http.HeaderList, request_time i64, response_time i64) ?string {
			record.statuses << status
			if status != 200 { return none }
			record.times << request_time
			record.times << response_time
			return 'key:' + request.current_url().serialize()
		}
		store: fn [mut record] (key string, request &fetch.Request, status u16, headers &http.HeaderList, body []u8, request_time i64, response_time i64) {
			record.keys << key
			record.stores << body.bytestr()
			record.headers << headers.get('X-Cache-Test') or { '' }
			assert status == 200
			assert request.method == 'GET'
		}
	})
	defer { install_native_response_cache_writer(none) }
	cache_writer_fetch('/module.js', '200 OK', 200)
	assert record.stores == ['export x=1;']
	assert record.keys.len == 1 && record.keys[0].starts_with('key:http://127.0.0.1:')
	assert record.keys[0].ends_with('/module.js')
	assert record.headers == ['yes']
	// Request time precedes the response headers.
	assert record.times.len == 2 && record.times[0] > 0 && record.times[0] <= record.times[1]
	// A response the writer declines is never retained or stored.
	cache_writer_fetch('/missing.js', '404 Not Found', 404)
	assert record.statuses == [u16(200), 404]
	assert record.stores.len == 1
}

fn test_cache_body_capture_stops_at_its_limit_and_releases_storage() {
	mut request := fetch.Request.create()
	params := fetch.FetchParams.create(request, fetch.FetchTimingInfo.create())
	pending := fetch.PendingResponse.create(mut request, none)
	mut body := fetch.Body.streaming()
	mut receiver := fetch.FetchedDataReceiver.create_for_stream(body.stream())
	receiver.set_body(body)
	mut native := &CurlRequest{
		connection_: &CurlConnection{}
		request_: request
		params_: params
		pending_: pending
		body_: body
		receiver_: receiver
		sent_headers_: true
		cache_key_: 'key'
	}
	mut chunk := []u8{len: 100 * 1024, init: u8(`a`)}
	assert curl_data_received(chunk.data, 1, uint(chunk.len), voidptr(native)) == uint(chunk.len)
	assert native.cache_body_len_ == chunk.len
	assert native.cache_body_cap_ >= chunk.len
	// Later chunks append after the earlier bytes.
	chunk[0] = `b`
	assert curl_data_received(chunk.data, 1, 1, voidptr(native)) == 1
	assert unsafe { native.cache_body_[chunk.len] } == `b`
	native.cache_body_len_ = fetch_disk_cache_body_limit
	assert curl_data_received(chunk.data, 1, 1, voidptr(native)) == 1
	// Exceeding the limit abandons the entry; the response itself continues.
	assert native.cache_key_ == ''
	assert native.cache_body_ == unsafe { nil }
	assert native.cache_body_len_ == 0
}
