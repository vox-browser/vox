module html

// The navigation lookahead consults data-* names for attribute eligibility
// and duplicate detection. It never reads their values. The live parser
// tokenizes the original source independently.
pub fn HTMLTokenizer.new_for_navigation_resource_discovery(input string) HTMLTokenizer {
	mut tokenizer := HTMLTokenizer.new(input)
	tokenizer.omit_quoted_data_values = true
	return tokenizer
}

fn (mut t HTMLTokenizer) skip_quoted_discovery_attribute(quote rune, stop StopAtInsertionPoint) bool {
	if !t.input_stream_closed || stop != .no || t.parser_ != none { return false }
	start := t.current_offset
	mut end := start
	mut last_newline := start - 1
	mut lines := 0
	// A character reference can produce a quote in the value but it cannot
	// consume a literal quote from the input. Leave the delimiter for the
	// ordinary state machine and keep every attribute name on the token.
	input := unsafe { &rune(t.decoded_input.data) }
	for end < t.decoded_input.len {
		code_point := unsafe { input[end] }
		if code_point == quote { break }
		if code_point == `\n` {
			last_newline = end
			lines++
		}
		end++
	}
	if end == start { return true }
	if t.source_positions.len > 0 {
		mut position := t.source_positions.last()
		position.line += lines
		position.column = if lines == 0 { position.column + end - start } else { end - last_newline - 1 }
		// The skipped input is committed. A later reference can rewind only
		// the source at and after its own ampersand.
		t.source_positions[0] = position
		t.source_positions.trim(1)
	}
	t.prev_offset = end - 1
	t.current_offset = end
	return true
}

// A speculative resource scan does not publish text nodes. Use the same
// guarded committed runs as the tree builder, leaving delimiters, references,
// NULs and script escape transitions to the ordinary tokenizer.
pub fn (mut tokenizer HTMLTokenizer) skip_resource_discovery_text_run() bool {
	// RCDATA has the same ordinary-character delimiters as Data. Temporarily
	// select that run guard only; no token is emitted or parser callback run.
	previous := tokenizer.state
	if previous == .rcdata { tokenizer.state = .data }
	skipped := tokenizer.consume_parser_text_run(.no) != none
	tokenizer.state = previous
	return skipped
}
