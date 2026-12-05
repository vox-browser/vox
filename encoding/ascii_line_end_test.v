module encoding

fn test_ascii_line_end_stays_inside_the_view_at_every_alignment() {
	for prefix in 0 .. 16 {
		for length in 0 .. 24 {
			for delimiter in ['\n', '\r', '\r\n'] {
				line := '\x00é'.repeat(length) + 'x'
				backing := 'x'.repeat(prefix) + line + delimiter + 'tail\r\n'
				view := backing.substr_unsafe(prefix, prefix + line.len + delimiter.len + 4)
				assert ascii_line_end(view, 0) == line.len
				assert ascii_line_end(view, 1) == line.len
				assert ascii_line_end(view, line.len) == line.len
				assert ascii_line_end(view, line.len + delimiter.len) == view.len
				assert ascii_line_end(view, view.len) == view.len
			}
		}
	}
}
