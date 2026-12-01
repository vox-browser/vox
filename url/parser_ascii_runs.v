// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause

module url

// These ASCII URL code points neither change parser state nor need path
// percent-encoding. Query state also accepts '/' and '?'; its final encoding
// pass still handles the selected query set and any legacy encoder.
fn parser_ascii_copyable_prefix_end(code_points []rune, start int, query bool) int {
	mut end := start
	for end < code_points.len {
		code_point := u32(code_points[end])
		if parser_is_ascii_alphanumeric(code_point)
			|| code_point in [`!`, `$`, `&`, `'`, `(`, `)`, `*`, `+`, `,`, `-`, `.`, `:`, `;`,
				`=`, `@`, `_`, `~`]
			|| (query && code_point in [`/`, `?`]) {
			end++
		} else {
			break
		}
	}
	return end
}
