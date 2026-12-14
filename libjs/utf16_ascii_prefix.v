@[has_globals]
module libjs

import os

const disable_utf16_ascii_prefix = os.getenv('VOX_DISABLE_UTF16_ASCII_PREFIX') != ''
const utf16_ascii_prefix_diagnostics = os.getenv('VOX_UTF16_ASCII_PREFIX_DIAGNOSTICS') != ''

__global utf16_ascii_prefix_reported bool

// The caller provides an equally sized byte buffer. Every read and write stays
// below that shared length; stop before the first unit requiring UTF-8 encoding.
// Inspect current units rather than relying on mutable storage metadata.
@[direct_array_access]
fn utf16_copy_ascii_prefix(data []u16, mut output []u8) int {
	mut index := 0
	for index < data.len {
		unit := data[index]
		if unit >= 0x80 { break }
		output[index] = u8(unit)
		index++
	}
	if utf16_ascii_prefix_diagnostics && !utf16_ascii_prefix_reported && index >= 32 {
		utf16_ascii_prefix_reported = true
		eprintln('Vox UTF16 ASCII prefix: copied=${index} input=${data.len}')
	}
	return index
}

const disable_direct_ascii_string = os.getenv('VOX_DISABLE_DIRECT_ASCII_STRING') != ''

__global direct_ascii_string_reported bool

// Validate current units, including mutable views. Once every unit fits a
// byte, the output length is exact and we can fill the owned string directly.
@[direct_array_access]
fn utf16_direct_ascii_string(data []u16) ?string {
	for unit in data {
		if unit >= 0x80 { return none }
	}
	unsafe {
		bytes := malloc_noscan(data.len + 1)
		for index, unit in data {
			bytes[index] = u8(unit)
		}
		bytes[data.len] = 0
		if utf16_ascii_prefix_diagnostics && !direct_ascii_string_reported && data.len >= 32 {
			direct_ascii_string_reported = true
			eprintln('Vox direct ASCII string: units=${data.len}')
		}
		return tos(bytes, data.len)
	}
}
