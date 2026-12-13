module libjs

// Map a native bytecode position in an assignment target (such as the dot in a
// property store) to that target's first authored token. Calls and other
// instruction positions retain their native coordinates. Inputs and outputs
// use one-based UTF-16 columns, independently of the UTF-8 source storage.
pub fn (source &ParsedSource) assignment_target_start_at(line u32, column u32) ?(u32, u32) {
	if source.has_errors() || source.reached_recursion_limit || line == 0 || column == 0 { return none }
	point := authored_utf16_offset(source.source_text, line, column) or { return none }
	mut match_ := StatementSourceMatch{}
	find_statement_source_position(&source.program, point, mut match_)
	for entry in source.function_table.entries {
		if function := entry {
			find_statement_source_position(&function.body, point, mut match_)
		}
	}
	if !match_.found { return none }
	start := match_.range.start
	line_start := authored_utf16_offset(source.source_text, start.line, 1) or { return none }
	if start.offset < line_start { return none }
	return start.line, start.offset - line_start + 1
}

// Resolve a native coordinate against the original text, counting both
// code units of CRLF in the offset and excluding the middle of a surrogate
// pair from valid columns. The parser and AST use the same UTF-16 offsets.
fn authored_utf16_offset(text string, line u32, column u32) ?u32 {
	mut offset := u32(0)
	mut current_line := u32(1)
	mut current_column := u32(1)
	mut after_cr := false
	for character in text.runes_iterator() {
		if after_cr && character == `\n` {
			offset++
			after_cr = false
			continue
		}
		if current_line == line && current_column == column { return offset }
		after_cr = character == `\r`
		if character in [`\r`, `\n`, `\u2028`, `\u2029`] {
			if current_line == line { return none }
			current_line++
			current_column = 1
			offset++
		} else {
			width := if character > 0xffff { u32(2) } else { u32(1) }
			current_column += width
			offset += width
		}
	}
	if current_line == line && current_column == column { return offset }
	return none
}

struct StatementSourceMatch {
mut:
	found bool
	range SourceRange
}

fn (range SourceRange) contains_offset(point u32) bool {
	return range.start.offset <= point && point < range.end_offset
}

fn find_statement_source_position(statement &Statement, point u32, mut match_ StatementSourceMatch) {
	if !statement.range.contains_offset(point) { return }
	if statement.kind.tag in [.expression_stmt, .class_field_initializer] {
		if expression := statement.kind.expression() {
			if range := assignment_target_range_at(expression, point) {
				if !match_.found || range.end_offset - range.start.offset
					< match_.range.end_offset - match_.range.start.offset {
					match_.found = true
					match_.range = range
				}
			}
		}
	}
	if scope := statement.kind.scope() {
		for child in scope.children { find_statement_source_position(&child, point, mut match_) }
	}
	if program := statement.kind.program_data() {
		for child in program.scope.children { find_statement_source_position(&child, point, mut match_) }
	}
	if child := statement.kind.body() { find_statement_source_position(child, point, mut match_) }
	if child := statement.kind.alternate() { find_statement_source_position(child, point, mut match_) }
	if data := statement.kind.try_data() {
		find_statement_source_position(&data.block, point, mut match_)
		if handler := data.handler { find_statement_source_position(&handler.body, point, mut match_) }
		if finalizer := data.finalizer { find_statement_source_position(&finalizer, point, mut match_) }
	}
	if data := statement.kind.switch_data() {
		for case_ in data.cases {
			for child in case_.scope.children { find_statement_source_position(&child, point, mut match_) }
		}
	}
	if data := statement.kind.export_data() {
		if child := data.statement { find_statement_source_position(child, point, mut match_) }
	}
}

fn assignment_target_range_at(expression &Expression, point u32) ?SourceRange {
	if expression.kind.tag != .assignment { return none }
	lhs := expression.kind.assignment_lhs() or { return none }
	if lhs !is AssignmentLhsExpression { return none }
	target := lhs.expression
	if !target.range.contains_offset(point) { return none }
	mut base := unsafe { target }
	for base.kind.tag == .member {
		base = base.kind.object() or { return none }
	}
	return SourceRange{start: base.range.start, end_offset: target.range.end_offset}
}
