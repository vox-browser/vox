module gfxfont

import os

#flag -lcompression
#include <compression.h>

fn C.compression_decode_buffer(&u8, uint, &u8, uint, voidptr, int) uint

const retain_v_woff2_brotli = os.getenv('VOX_RETAIN_V_WOFF2_BROTLI') == '1'
const trace_woff2_brotli = os.getenv('VOX_TRACE_WOFF2_BROTLI') == '1'

fn decode_woff2_tables_macos(data []u8, expected int) ?[]u8 {
	// compression_decode_buffer returns the destination capacity on overflow.
	// Leave one extra byte to distinguish truncation from an exact fit.
	mut output := []u8{len: expected + 1}
	written := C.compression_decode_buffer(output.data, uint(output.len), data.data,
		uint(data.len), unsafe { nil }, C.COMPRESSION_BROTLI)
	if written != uint(expected) { return none }
	output.trim(expected)
	if trace_woff2_brotli {
		eprintln('Vox WOFF2 system Brotli decoded ${data.len} to ${expected} bytes')
	}
	return output
}
