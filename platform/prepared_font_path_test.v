module platform

import crypto.sha256
import os

fn test_prepared_font_path_keeps_the_full_sha256_of_decoded_bytes() {
	mut data := []u8{len: 131073, init: u8(index)}
	data[0] = 0
	data[1] = 1
	data[2] = 0
	data[3] = 0
	first := prepare_font_data(data) or { panic('missing prepared font') }
	defer { os.rm(first) or {} }
	assert os.file_name(first) == sha256.sum(data).hex() + '.ttf'
	assert os.read_bytes(first)! == data
	assert cache_prepared_font_data(data)? == first
	data[data.len - 1] ^= 1
	second := cache_prepared_font_data(data) or { panic('missing changed font') }
	defer { os.rm(second) or {} }
	assert second != first
	assert os.file_name(second) == sha256.sum(data).hex() + '.ttf'
	assert os.read_bytes(second)! == data
}
