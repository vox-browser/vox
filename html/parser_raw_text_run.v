@[has_globals]
module html

import os

const rescan_text_positions = os.getenv('VOX_RESCAN_TEXT_POSITIONS') == '1'
const disable_compact_text_run_positions = os.getenv('VOX_DISABLE_COMPACT_TEXT_RUN_POSITIONS') != ''
const compact_text_run_position_diagnostics = os.getenv('VOX_COMPACT_TEXT_RUN_POSITION_DIAGNOSTICS') != ''

__global compact_text_run_positions_reported bool

// In Text mode, and in the guarded In Body case below, ordinary characters
// share one stable insertion location. Keep delimiters, newline normalization and script
// escape transitions in the ordinary tokenizer, and bound each batch so the
// parser can keep servicing cooperative checkpoints.
fn (mut t HTMLTokenizer) consume_parser_text_run(stop StopAtInsertionPoint) ?[]rune {
	if t.state !in [.data, .rawtext, .script_data] || t.queued_tokens.len != 0
		|| t.aborted || t.blocked || t.should_pause_before_next_input_character(stop) { return none }
	start := t.current_offset
	mut limit := t.decoded_input.len
	if limit - start > 4096 { limit = start + 4096 }
	if stop == .yes {
		if point := t.insertion_point {
			if point < limit { limit = point }
		}
	}
	mut end := start
	mut lines := 0
	mut line_start := start
	data := t.state == .data
	for end < limit {
		c := t.decoded_input[end]
		if c in [rune(`<`), 0, `\r`] || (data && c == `&`) { break }
		end++
		if c == `\n` && !rescan_text_positions {
			lines++
			line_start = end
		}
	}
	if end == start { return none }
	// next_token_impl normally resets this history before each token. A run
	// emits no token, but the following token needs the same final position.
	if t.source_positions.len > 0 {
		last := t.source_positions[t.source_positions.len - 1]
		t.source_positions.clear()
		t.source_positions << last
	}
	if disable_compact_text_run_positions {
		t.skip(end - start)
	} else {
		// This guarded run is committed as text, without token backtracking.
		// The next token only needs its final position as its history origin.
		if t.source_positions.len > 0 {
			mut position := t.source_positions[0]
			if rescan_text_positions {
				for code_point in t.decoded_input[start..end] {
					if code_point == `\n` { position.line++; position.column = 0 }
					else { position.column++ }
				}
			} else {
				position.line += lines
				position.column = if lines == 0 { position.column + (end - start) } else { end - line_start }
			}
			t.source_positions[0] = position
		}
		t.prev_offset = end - 1
		t.current_offset = end
		if compact_text_run_position_diagnostics && !compact_text_run_positions_reported {
			compact_text_run_positions_reported = true
			eprintln('Vox HTML text runs: retained final committed source position rescan=${rescan_text_positions}')
		}
	}
	return t.decoded_input[start..end]
}

fn (mut p HTMLParser) insert_text_run_if_available(stop StopAtInsertionPoint) bool {
	if p.next_line_feed_can_be_ignored { return false }
	// A tag opener always stops the text run. Avoid inspecting the open
	// elements and entering token storage only to discover an empty run.
	if !retain_parser_work && p.tokenizer.current_offset < p.tokenizer.decoded_input.len
		&& p.tokenizer.decoded_input[p.tokenizer.current_offset] == `<` { return false }
	body := p.insertion_mode in [.in_body, .in_cell, .in_caption]
	if !body && p.insertion_mode != .text { return false }
	current := p.current_node() or { return false }
	if !element_in_namespace(current, ns_html) { return false }
	if body {
		// A fragment's adjusted current node can select foreign-content rules.
		// Leave formatting reconstruction and table insertion to normal tokens.
		if p.parsing_fragment || p.foster_parenting || p.tokenizer.state != .data { return false }
		entries := p.list_of_active_formatting_elements.entries
		if entries.len > 0 {
			last := entries[entries.len - 1]
			if element := last.element {
				if !p.stack_of_open_elements.contains(element) { return false }
			}
		}
	}
	run := p.parser_text_run(stop) or { return false }
	p.insert_character(run[0])
	p.append_character_insertion_run(run[1..])
	if body && p.frameset_ok {
		for code_point in run {
			if code_point !in [rune(`\t`), `\n`, `\f`, `\r`, ` `] {
				p.frameset_ok = false
				break
			}
		}
	}
	return true
}
