@[has_globals]
module browserjs

import os
import sync.stdatomic

const heap_idl_strings = os.getenv('VOX_HEAP_IDL_STRINGS') == '1'
const retain_heap_jsc_string_buffer = os.getenv('VOX_RETAIN_HEAP_JSC_STRING_BUFFER') != ''
const inline_jsc_string_buffer_diagnostics = os.getenv('VOX_INLINE_JSC_STRING_BUFFER_DIAGNOSTICS') != ''
__global inline_jsc_string_buffer_reported stdatomic.AtomicVal[bool]

fn note_inline_jsc_string_buffer() {
	if inline_jsc_string_buffer_diagnostics && inline_jsc_string_buffer_reported.compare_and_swap(false, true) {
		eprintln('Vox JSC string conversion: bounded stack buffer copied into caller storage')
	}
}

__global inline_idl_string_reported stdatomic.AtomicVal[bool]

const inline_jsc_capacity = 256

// JSC writes synchronously. Clone only the payload into the caller's
// allocation owner before the stack buffer leaves this frame.
fn inline_jsc_string(text voidptr, capacity uint) ?string {
	if capacity == 0 || capacity > inline_jsc_capacity { return none }
	mut buffer := [inline_jsc_capacity]u8{}
	written := unsafe { C.JSStringGetUTF8CString(text, &char(&buffer[0]), capacity) }
	if written == 0 { return none }
	return unsafe { tos(&buffer[0], int(written) - 1).clone() }
}
