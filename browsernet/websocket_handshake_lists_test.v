module browsernet

fn test_websocket_handshake_reads_all_connection_and_accept_lines() {
	key := 'dGhlIHNhbXBsZSBub25jZQ=='
	accept := websocket_accept_value(key)
	head := 'HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: keep-alive\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: '+accept
	protocol, _ := websocket_parse_handshake_response(head+'\r\nSec-WebSocket-Accept: '+accept, key, [])!
	assert protocol == ''
	for extra in ['wrong',accept+', '+accept] {
		_, _ := websocket_parse_handshake_response(head+'\r\nSec-WebSocket-Accept: '+extra,key,[]) or { continue }
		assert false, 'a conflicting accept value must reject the handshake' 
	}
}

fn test_websocket_handshake_ignores_empty_extension_list_members() {
	key := 'dGhlIHNhbXBsZSBub25jZQ=='
	head := 'HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: '+websocket_accept_value(key)
	for extensions in ['',' , , ','\t,\t',' ,\r\nSec-WebSocket-Extensions: ,'] {
		protocol, _ := websocket_parse_handshake_response(head+'\r\nSec-WebSocket-Extensions: '+extensions,key,[])!
		assert protocol == ''
	}
	_, _ := websocket_parse_handshake_response(head+'\r\nSec-WebSocket-Extensions: , permessage-deflate ,',key,[]) or { return }
	assert false, 'an extension that was not offered must reject the handshake' 
}
