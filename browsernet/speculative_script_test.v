module browsernet

import browsercookies
import net
import time

fn serve_speculative_script_responses(mut listener net.TcpListener) []string {
	mut paths := []string{}
	for response in [
		'HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nok',
		'HTTP/1.1 302 Found\r\nLocation: /target\r\nContent-Length: 0\r\nConnection: close\r\n\r\n',
		'HTTP/1.1 200 OK\r\nSet-Cookie: eager=1; Path=/\r\nContent-Length: 2\r\nConnection: close\r\n\r\nok',
		'HTTP/1.1 200 OK\r\nContent-Length: ${speculative_script_body_limit + 1}\r\nConnection: close\r\n\r\n',
	] {
		mut socket := listener.accept() or { panic(err) }
		socket.set_read_timeout(5 * time.second)
		mut input := []u8{len: 4096}
		count := socket.read(mut input) or { panic(err) }
		request := input[..count].bytestr()
		assert !request.to_lower().contains('\r\ncookie:')
		paths << request.all_before('\r\n').split(' ')[1]
		socket.write_string(response) or { panic(err) }
		if paths.last() == '/large.js' {
			socket.write_string('x'.repeat(speculative_script_body_limit + 1)) or {}
		}
		socket.close() or {}
	}
	return paths
}

fn test_speculative_script_transport_skips_cookies_and_redirects() {
	browsercookies.initialize('')!
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	listener.set_accept_timeout(5 * time.second)
	defer { listener.close() or {} }
	address := 'http://${listener.addr()!}'
	scope := new_request_scope()
	defer { scope.release() }
	browsercookies.store_response_cookies('${address}/private', address, true, 'GET', ['session=fixture; Path=/private'])
	if _ := speculate_classic_script('${address}/private/credentials.js', address, '', scope) {
		assert false, 'a credentialed request must stay with the live script'
	}
	server := spawn serve_speculative_script_responses(mut listener)
	assert speculate_classic_script('${address}/plain.js', address, '', scope)!.response.body == 'ok'
	if _ := speculate_classic_script('${address}/redirect.js', address, '', scope) {
		assert false, 'the speculative request followed a redirect'
	}
	if _ := speculate_classic_script('${address}/cookie.js', address, '', scope) {
		assert false, 'the speculative response included Set-Cookie'
	}
	if _ := speculate_classic_script('${address}/large.js', address, '', scope) {
		assert false, 'the speculative response exceeded the body limit'
	}
	assert server.wait() == ['/plain.js', '/redirect.js', '/cookie.js', '/large.js']
	assert browsercookies.request_header('${address}/cookie.js', address, false, 'GET') == ''
}
