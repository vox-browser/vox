// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause

module url

// LibURL/RustIntegration.cpp normalizes WTF-8 before handing input to the
// scalar-value URL parser. A surrogate encoded as ED A0..BF 80..BF becomes
// one replacement character, rather than one for each of its three bytes.
// Leave other input to the existing UTF-8 decoder, and retain a leading BOM.
fn replace_url_wtf8_surrogates(input string) string {
	mut first := -1
	for index := 0; index + 2 < input.len; index++ {
		if input[index] == 0xed && input[index + 1] >= 0xa0
			&& input[index + 1] <= 0xbf && (input[index + 2] & 0xc0) == 0x80 {
			first = index
			break
		}
	}
	if first < 0 {
		return input
	}
	mut bytes := input.bytes()
	for index := first; index + 2 < bytes.len; index++ {
		if bytes[index] == 0xed && bytes[index + 1] >= 0xa0
			&& bytes[index + 1] <= 0xbf && (bytes[index + 2] & 0xc0) == 0x80 {
			bytes[index] = 0xef
			bytes[index + 1] = 0xbf
			bytes[index + 2] = 0xbd
			index += 2
		}
	}
	return bytes.bytestr()
}
