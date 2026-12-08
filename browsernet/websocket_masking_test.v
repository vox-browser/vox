module browsernet

fn test_word_wide_websocket_masking_preserves_every_key_byte_and_tail() {
	mask := [u8(0x11),0x23,0x45,0x67]!
	mut lengths := []int{len:40,init:index}
	lengths << [125,126,127,65535,65536]
	for length in lengths {
		payload := []u8{len:length,init:u8(index%251)}
		frame := websocket_frame_with_mask(2,payload,mask)
		header := if length < 126 { 2 } else if length <= 65535 { 4 } else { 10 }
		assert frame[header..header+4] == mask[..]
		assert frame.len == header+4+length
		for index,value in payload { assert frame[header+4+index] ^ mask[index&3] == value }
	}
}

fn test_websocket_masking_key_pool_consumes_each_key_once_before_refill() {
	mut connection := WebSocketConnection{masking_key_pool:[]u8{len:1024,init:u8(index%251)},masking_key_pool_offset:0}
	for index in 0..256 {
		key := connection.next_masking_key()!
		for byte in 0..4 { assert key[byte] == u8((index*4+byte)%251) }
	}
	assert connection.masking_key_pool_offset == 1024
	connection.next_masking_key()!
	assert connection.masking_key_pool_offset == 4
	assert connection.masking_key_pool.len == 1024
}
