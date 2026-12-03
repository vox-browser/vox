module libjs

import os
import strings

const use_native_integer_tables = os.getenv('VOX_LIBJS_NATIVE_INTEGER_TABLES') == '1'
const native_word_literal_chunk_bytes = 256

fn use_native_word_literals() bool {
	$if little_endian {
		return !use_native_integer_tables
	} $else {
		return false
	}
}

// A C union gives the byte initializer and the word view identical alignment
// and storage. Adjacent string literals replace per-word initializer nodes.
// The exact array length drops C's terminating zero. Plan loops explicitly
// request a final zero row.
fn write_native_word_table(mut source strings.Builder, name string, words &u32, rows int, width int, zero_tail bool) {
	row_size := width * int(sizeof(u32))
	table_rows := rows + int(zero_tail)
	dimensions := if width == 1 { '[${table_rows}]' } else { '[${table_rows}][${width}]' }
	source.writeln('static const union { unsigned char bytes[${table_rows * row_size}]; uint32_t values${dimensions}; } ${name}={.bytes=')
	bytes := unsafe { (&u8(words)).vbytes(rows * row_size) }
	for offset := 0; offset < bytes.len; offset += native_word_literal_chunk_bytes {
		end := if bytes.len - offset > native_word_literal_chunk_bytes {
			offset + native_word_literal_chunk_bytes
		} else {
			bytes.len
		}
		source.write_byte(34)
		for value in bytes[offset..end] {
			write_native_literal_byte(mut source, value)
		}
		source.writeln('"')
	}
	if zero_tail {
		source.write_byte(34)
		for _ in 0 .. row_size { write_native_literal_byte(mut source, 0) }
		source.writeln('"')
	}
	source.writeln('};')
}

fn write_native_literal_byte(mut source strings.Builder, value u8) {
	// Literal octal digits could extend a preceding short escape. Escape
	// question marks as well so the literal cannot contain trigraphs.
	if value >= 32 && value <= 126 && value != 34 && value != 63 && value != 92
		&& (value < 48 || value > 55) {
		source.write_byte(value)
		return
	}
	source.write_byte(92)
	if value >= 64 { source.write_byte(48 + (value >> 6)) }
	if value >= 8 { source.write_byte(48 + ((value >> 3) & 7)) }
	source.write_byte(48 + (value & 7))
}
