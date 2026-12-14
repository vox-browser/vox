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

const scalar_ascii_conversion = os.getenv('VOX_LIBJS_SCALAR_ASCII_CONVERSION') == '1'

__global direct_ascii_string_reported bool

// Validate current units, including mutable views. Once every unit fits a
// byte, the output length is exact and we can fill the owned string directly.
@[direct_array_access]
fn utf16_direct_ascii_string(data []u16) ?string {
	if scalar_ascii_conversion { return utf16_scalar_ascii_string(data) }
	// An OR of eight units fits in seven bits iff every unit does. Stop
	// at the first mixed block so non-ASCII inputs still exit early.
	mut i := 0
	for ; i + 8 <= data.len; i += 8 {
		combined := data[i] | data[i + 1] | data[i + 2] | data[i + 3]
			| data[i + 4] | data[i + 5] | data[i + 6] | data[i + 7]
		if combined >= 0x80 { return none }
	}
	for ; i < data.len; i++ {
		if data[i] >= 0x80 { return none }
	}
	unsafe {
		bytes := malloc_noscan(data.len + 1)
		for index in 0 .. data.len {
			bytes[index] = u8(data[index])
		}
		bytes[data.len] = 0
		if utf16_ascii_prefix_diagnostics && !direct_ascii_string_reported && data.len >= 32 {
			direct_ascii_string_reported = true
			eprintln('Vox grouped ASCII string: units=${data.len}')
		}
		return tos(bytes, data.len)
	}
}

// Same-binary control for the original element iteration.
@[direct_array_access]
fn utf16_scalar_ascii_string(data []u16) ?string {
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
