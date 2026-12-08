module browsernet

import net
import time

fn websocket_drop_after_client_close(mut listener net.TcpListener) {
	mut socket := listener.accept() or { panic(err) }
	defer { socket.close() or {} }
	socket.set_read_timeout(time.second)
	mut bytes := []u8{len:128}
	socket.read(mut bytes) or { panic(err) }
	// Drop the transport after reading the client's Close, without replying.
}

fn test_websocket_transport_ending_during_close_emits_error_and_abnormal_close() {
	mut listener := net.listen_tcp(.ip,'127.0.0.1:0')!
	defer { listener.close() or {} }
	address := listener.addr()!.str()
	server := spawn websocket_drop_after_client_close(mut listener)
	mut socket := net.dial_tcp(address)!
	mut stream := WebSocketStream{tcp:socket}
	defer { stream.close() }
	mut connection := WebSocketConnection{
		close_requested:true
		close_code:1000
		wake:C.vox_websocket_wake_create()
	}
	defer { C.vox_websocket_wake_close(connection.wake) }
	connection.exchange(mut stream,[]u8{})
	server.wait()
	events := connection.take_events()
	assert events.len == 2
	assert events[0].kind == .error
	assert events[1].kind == .close && events[1].code == 1006 && !events[1].was_clean
}
