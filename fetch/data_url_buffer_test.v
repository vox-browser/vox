module fetch

import crypto.sha256
import dom
import encoding.base64
import platform

fn test_embedded_font_sized_data_urls_decode_without_quadratic_temporary_storage() {
	payload := []u8{len: 256 * 1024, init: u8(index % 251)}
	encoded := base64.encode(payload)
	result := process_data_url(dom.URL{ value: 'data:font/ttf;base64,${encoded}' })!
	assert result.mime_type.essence() == 'font/ttf'
	assert result.body.len == payload.len
	assert sha256.sum(result.body) == sha256.sum(payload)
}

fn test_forgiving_base64_keeps_ascii_whitespace_and_invalid_length_behavior() {
	assert forgiving_base64_decode(' \tSGVs\nbG8=\r\x0c ')!.bytestr() == 'Hello'
	assert forgiving_base64_decode('')!.len == 0
	if _ := forgiving_base64_decode(' A\n') {
		assert false, 'A single base64 character must fail'
	}
}

fn test_embedded_font_data_decodes_percent_escapes_before_base64_and_omits_fragment() {
	result := process_data_url(dom.URL{ value: 'data:font/ttf;base64,SG%20Vs%0AbG8=#font' })!
	assert result.body.bytestr() == 'Hello'
}

fn test_data_url_body_uses_canonical_url_serialization() {
	result := process_data_url(dom.URL{value: ' \tDaTa:text/plain,he\nllo#fragment '})!
	assert result.mime_type.essence() == 'text/plain'
	assert result.body.bytestr() == 'hello'
}

fn test_data_url_keeps_only_the_decoded_body_after_its_input_retires() {
	payload := []u8{len: 256 * 1024, init: u8(index % 251)}
	encoded := base64.encode(payload)
	mut output := platform.new_arena('data URL output')
	for use_escapes in [false, true] {
		scratch := platform.begin_thread_scratch('data URL input')
		text := if use_escapes { 'data:font/ttf;base64,%20${encoded}#font' } else { 'data:font/ttf;base64,${encoded}' }
		scratch.leave()
		entry := output.enter()
		before := output.usage().used
		result := process_data_url(dom.URL{value: text})!
		used := output.usage().used - before
		output.leave(entry)
		scratch.finish()
		assert result.mime_type.essence() == 'font/ttf'
		assert result.body.len == payload.len
		assert sha256.sum(result.body) == sha256.sum(payload)
		$if prealloc {
			assert used < payload.len + 8192
		}
		output.reset()
	}
	output.release()
}
