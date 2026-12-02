// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause

module xmlcompat

import encoding.xml as vxml
import io

struct XMLSourceReader {
	source string
mut:
	position int
}

fn (mut reader XMLSourceReader) read(mut buffer []u8) !int {
	if reader.position == reader.source.len {
		return io.Eof{}
	}
	remaining := reader.source.len - reader.position
	count := if buffer.len < remaining { buffer.len } else { remaining }
	for index in 0 .. count {
		buffer[index] = reader.source[reader.position + index]
	}
	reader.position += count
	return count
}

fn xml_parse_prepared(source string) !(vxml.XMLDocument, int) {
	// Pass a reference so the reader position survives conversion to io.Reader.
	mut reader := &XMLSourceReader{ source: source }
	parsed := vxml.XMLDocument.from_reader(mut reader)!
	return parsed, reader.position
}
