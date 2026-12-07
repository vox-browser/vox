// SPDX-License-Identifier: BSD-2-Clause
module libjs

const code_cache_minimum_gather_size = 64 * 1024
const code_cache_minimum_payload_span = 4096
const code_cache_maximum_payload_spans = 64

struct CodeCachePayloadSpan {
	after int
	data  &u8
	size  int
}

// Only the file suffix borrows payload. The head stays contiguous for offset
// patches and its checksum, and each span records where it follows owned bytes.
struct CodeCacheFileWriter {
	CodeWriter
	gather_payload bool
mut:
	payload_spans []CodeCachePayloadSpan
	payload_size  int
}

@[inline]
fn (writer &CodeCacheFileWriter) file_position() int {
	return writer.bytes.len + writer.payload_size
}

fn (mut writer CodeCacheFileWriter) align_payload(alignment int) {
	if writer.payload_size == 0 {
		writer.align_to(alignment)
		return
	}
	padding := (-writer.file_position()) & (alignment - 1)
	if padding > 0 {
		zeros := [8]u8{}
		writer.append_fixed(&zeros[0], padding)
	}
}

fn (mut writer CodeCacheFileWriter) append_payload(data &u8, size int) {
	if writer.gather_payload && size >= code_cache_minimum_payload_span
		&& writer.payload_spans.len < code_cache_maximum_payload_spans {
		writer.payload_spans << CodeCachePayloadSpan{after: writer.bytes.len, data: data, size: size}
		writer.payload_size += size
		return
	}
	writer.append_span(data, size)
}

fn (encoded &EncodedCodeCache) file_parts() [][]u8 {
	mut parts := [][]u8{cap: 2 * encoded.spans.len + 1}
	mut start := 0
	for span in encoded.spans {
		if start < span.after { parts << unsafe { encoded.bytes[start..span.after] } }
		parts << unsafe { span.data.vbytes(span.size) }
		start = span.after
	}
	if start < encoded.bytes.len { parts << unsafe { encoded.bytes[start..] } }
	return parts
}

// Mapping failure can occur after the rename. Make an owned copy of the
// published parts while the source, pending buffer and scratch are still live.
fn (encoded &EncodedCodeCache) materialize() []u8 {
	if encoded.spans.len == 0 { return encoded.bytes.clone() }
	mut bytes := []u8{cap: encoded.size}
	for part in encoded.file_parts() {
		unsafe { bytes.push_many(part.data, part.len) }
	}
	return bytes
}
