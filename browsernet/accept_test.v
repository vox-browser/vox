module browsernet

import adblock
import net
import time

fn serve_accept_fixture(mut listener net.TcpListener) []string {
	mut accepts := []string{}
	for hop in 0 .. 3 {
		mut socket := listener.accept() or { panic(err) }
		socket.set_read_timeout(3 * time.second)
		mut bytes := []u8{len: 8192}
		length := socket.read(mut bytes) or { panic(err) }
		mut accept := ''
		for line in bytes[..length].bytestr().split('\r\n') {
			if line.to_lower().starts_with('accept:') { accept = line.all_after(':').trim_space() }
		}
		accepts << accept
		response := if hop == 0 {
			'HTTP/1.1 302 Found\r\nLocation: /final\r\nContent-Length: 0\r\nConnection: close\r\n\r\n'
		} else {
			'HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nok'
		}
		socket.write_string(response) or { panic(err) }
		socket.close() or {}
	}
	return accepts
}

fn test_image_accept_survives_redirects_and_other_requests_keep_the_generic_accept() {
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	listener.set_accept_timeout(5 * time.second)
	defer { listener.close() or {} }
	server := spawn serve_accept_fixture(mut listener)
	address := 'http://${listener.addr()!}'
	image := get(adblock.Request{ url: address + '/start', source_url: address, request_type: 'image' }, '')!
	assert image.response.body == 'ok'
	redirect := image.image_redirect or { panic('missing image redirect') }
	assert redirect.from_url == address + '/start'
	assert redirect.to_url == address + '/final'
	assert redirect.headers.any(it.name.to_lower() == 'location' && it.value == '/final')
	assert get(adblock.Request{ url: address + '/other', source_url: address, request_type: 'script' }, '')!.response.body == 'ok'
	assert server.wait() == [request_accept_header('image'), request_accept_header('image'), '*/*']
	$if macos {
		assert request_accept_header('image').starts_with('image/webp,')
	}
}

// Web fonts are CORS requests with credentials mode "same-origin".
fn test_cross_origin_font_requests_carry_the_origin_and_no_cookies() {
	cross := resource_request_headers('https://fonts.gstatic.com/s/roboto/font.woff2',
		'https://www.youtube.com/', 'font')
	assert cross.get(.origin) or { '' } == 'https://www.youtube.com'
	assert (cross.get(.cookie) or { '' }) == ''
	same := resource_request_headers('https://www.youtube.com/font.woff2', 'https://www.youtube.com/',
		'font')
	assert (same.get(.origin) or { '' }) == ''
	script := resource_request_headers('https://fonts.gstatic.com/x.js', 'https://www.youtube.com/',
		'script')
	assert (script.get(.origin) or { '' }) == ''
}

fn serve_image_redirect_chain(mut listener net.TcpListener) {
	for path in ['/second', '/last', ''] {
		mut socket := listener.accept() or { panic(err) }
		socket.set_read_timeout(3 * time.second)
		mut bytes := []u8{len: 8192}
		socket.read(mut bytes) or { panic(err) }
		status := if path == '' { '200 OK' } else { '302 Found\r\nLocation: ${path}' }
		socket.write_string('HTTP/1.1 ${status}\r\nContent-Length: 0\r\nConnection: close\r\n\r\n') or { panic(err) }
		socket.close() or {}
	}
}

fn test_multiple_image_redirects_cannot_supply_single_hop_replay() {
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	listener.set_accept_timeout(5 * time.second)
	defer { listener.close() or {} }
	server := spawn serve_image_redirect_chain(mut listener)
	address := 'http://${listener.addr()!}'
	image := get(adblock.Request{ url: address + '/first', source_url: address, request_type: 'image' }, '')!
	server.wait()
	assert image.url == address + '/last'
	assert image.image_redirect == none
}
