module libjs

import os
import strings

const use_native_integer_tables = os.getenv('VOX_LIBJS_NATIVE_INTEGER_TABLES') == '1'
const use_native_binary_tables = os.getenv('VOX_LIBJS_NATIVE_BINARY_TABLES') != '0'
const native_table_file = 'tables.bin'
const native_word_literal_chunk_bytes = 256

fn use_native_word_literals() bool {
	$if little_endian {
		return !use_native_integer_tables
	} $else {
		return false
	}
}

struct NativeBulkTables {
	binary bool
mut:
	data    []u8
	offsets []int
}

// Apple Clang can assemble a batch's little-endian tables directly into
// read-only storage. The portable emitter keeps each table in its C source.
fn (mut tables NativeBulkTables) write(mut source strings.Builder, name string, words &u32, rows int, width int, zero_tail bool) string {
	if !tables.binary {
		write_native_word_table(mut source, name, words, rows, width, zero_tail)
		return '${name}.values'
	}
	index := tables.offsets.len
	tables.append_words(words, rows, width, zero_tail)
	return native_binary_table_declaration(mut source, index, rows + int(zero_tail), width)
}

fn (mut tables NativeBulkTables) append_words(words &u32, rows int, width int, zero_tail bool) {
	tables.offsets << tables.data.len
	row_size := width * int(sizeof(u32))
	unsafe { tables.data.push_many(words, rows * row_size) }
	if zero_tail {
		for _ in 0 .. row_size { tables.data << u8(0) }
	}
}

fn native_binary_table_declaration(mut source strings.Builder, index int, rows int, width int) string {
	dimensions := if width == 1 { '[${rows}]' } else { '[${rows}][${width}]' }
	// The hidden declaration makes Clang address the local assembler label
	// directly. Each alias retains the table's natural 32-bit alignment.
	symbol := 'vox_table_${index}'
	source.writeln('extern const uint32_t ${symbol}${dimensions} __asm__("L_${symbol}") __attribute__((visibility("hidden")));')
	return symbol
}

fn (tables &NativeBulkTables) storage_source(path string) string {
	mut source := strings.new_builder(256)
	source.write_string('__asm__(".section __TEXT,__const\\n.p2align 2\\nL_vox_tables:\\n.incbin \\"')
	// Quote for the assembler first, then for the surrounding C literal.
	// An absolute path keeps the compiler's working directory out of lookup.
	for byte in path {
		if byte == `\\` || byte == `"` {
			write_native_literal_byte(mut source, `\\`)
		} else if byte < 32 || byte == 127 {
			write_native_literal_byte(mut source, `\\`)
			source.write_byte(48 + (byte >> 6))
			source.write_byte(48 + ((byte >> 3) & 7))
			source.write_byte(48 + (byte & 7))
			continue
		}
		write_native_literal_byte(mut source, byte)
	}
	source.writeln('\\"\\n"')
	for index, offset in tables.offsets {
		source.writeln('"L_vox_table_${index} = L_vox_tables+${offset}\\n"')
	}
	source.writeln('".text\\n");')
	return source.str()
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
