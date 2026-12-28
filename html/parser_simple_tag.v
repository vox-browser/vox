module html

import os

const retain_parser_work = os.getenv('VOX_RETAIN_PARSER_WORK') == '1'

// Closed-input parsing often sees whole tags consisting of lower-case names
// and literal quoted values on one line. Record their spans before allocating
// anything. Any other syntax leaves the tokenizer at the original '<', so
// the state machine handles normalization, references and error recovery.
struct LiteralAttribute {
	name  int
	equal int
	end   int
}

fn (mut t HTMLTokenizer) consume_simple_tag() ?HTMLToken {
	start := t.current_offset
	input := t.decoded_input
	if t.state != .data || !t.input_stream_closed || t.aborted || t.blocked
		|| t.queued_tokens.len != 0 || t.current_builder.len != 0 || t.source_positions.len != 1
		|| start + 2 >= input.len || input[start] != `<` {
		return none
	}
	closing := input[start + 1] == `/`
	name := start + if closing { 2 } else { 1 }
	if input[name] < `a` || input[name] > `z` { return none }
	mut i := name + 1
	for i < input.len && input[i] >= `a` && input[i] <= `z` { i++ }
	name_end := i
	mut spans := [8]LiteralAttribute{}
	mut count := 0
	for i < input.len && input[i] == ` ` {
		for i < input.len && input[i] == ` ` { i++ }
		if i == input.len || input[i] == `>` { break }
		if closing || count == spans.len { return none }
		attr := i
		for i < input.len && ((input[i] >= `a` && input[i] <= `z`) || input[i] == `-`) { i++ }
		if i == attr || i + 1 >= input.len || input[i] != `=` { return none }
		equal := i
		quote := input[i + 1]
		if quote != `"` && quote != `'` { return none }
		i += 2
		for i < input.len && input[i] != quote {
			c := input[i]
			if c == 0 || c == `&` || c == `\r` || c == `\n` { return none }
			i++
		}
		if i == input.len { return none }
		i++
		spans[count] = LiteralAttribute{attr, equal, i}
		count++
	}
	if i == input.len || input[i] != `>` { return none }
	origin := t.source_positions[0]
	col := origin.column - start
	mut token := HTMLToken{
		type_:          if closing { TokenType.end_tag } else { TokenType.start_tag }
		tag_name:       runes_to_string(input[name..name_end])
		start_position: Position{origin.line, col + name}
		end_position:   Position{origin.line, col + i}
	}
	if count != 0 {
		token.attributes = []Attribute{cap: count}
		for index in 0 .. count {
			a := spans[index]
			local_name := runes_to_string(input[a.name..a.equal])
			// Discovery keeps names for duplicate and eligibility checks,
			// but skips quoted data-* payloads just like the state machine.
			value := if t.omit_quoted_data_values && local_name.starts_with('data-') {
				''
			} else {
				runes_to_string(input[a.equal + 2..a.end - 1])
			}
			token.attributes << Attribute{
				local_name:           local_name
				value:                value
				name_start_position:  Position{origin.line, col + a.name}
				name_end_position:    Position{origin.line, col + a.equal}
				value_start_position: Position{origin.line, col + a.equal + 1}
				value_end_position:   Position{origin.line, col + a.end}
			}
		}
		token.normalize_attributes()
	}
	t.current_token = token
	if !closing { t.last_emitted_start_tag_name = token.tag_name }
	t.prev_offset = i
	t.current_offset = i + 1
	t.source_positions[0] = Position{origin.line, col + i + 1}
	return token
}

fn (mut t HTMLTokenizer) next_tree_token(stop StopAtInsertionPoint) ?HTMLToken {
	if !retain_parser_work && stop == .no {
		if token := t.consume_simple_tag() { return token }
	}
	return t.next_token_impl(stop)
}
