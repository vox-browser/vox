module libjs

import os
import platform

// Expression parsing: primary, secondary (binary/postfix), unary, and
// precedence climbing.
//
// Translated from expressions.rs.

// Same-binary memory control for the old eager left operand and boxed names.
const keep_boxed_secondary_expressions = os.getenv('VOX_LIBJS_KEEP_BOXED_SECONDARY_EXPRESSIONS') != ''
const early_strict_arguments_check = os.getenv('VOX_LIBJS_EARLY_STRICT_ARGUMENTS_CHECK') != '0'

fn (expression Expression) retain_secondary_operand(eager &Expression) &Expression {
	if eager != unsafe { nil } { return eager }
	return &Expression{
		range: expression.range
		kind: expression.kind
	}
}

enum EscapeMode {
	// Tagged template literals: invalid escapes produce `undefined` cooked value.
	tagged_template
	// String literals: invalid escapes emit syntax errors, legacy octals are tracked.
	string_literal
}

fn (mut p Parser) match_expression() bool {
	return match p.current_token_type() {
		.bool_literal, .numeric_literal, .big_int_literal, .string_literal, .null_literal,
		.regex_literal, .template_literal_start, .this_kw, .super_kw, .new_kw, .class_kw,
		.function_kw, .paren_open, .curly_open, .bracket_open, .private_identifier, .slash,
		.slash_equals {
			true
		}
		.async, .yield_kw, .await_kw {
			true
		}
		.import_kw {
			next := p.next_token()
			next.token_type == .paren_open || next.token_type == .period
		}
		else {
			if p.match_identifier() {
				true
			} else {
				p.match_unary_prefixed_expression()
			}
		}
	}
}

fn (p &Parser) match_unary_prefixed_expression() bool {
	if p.flags.await_expression_is_valid && p.match_token(.await_kw) {
		return true
	}
	return match p.current_token_type() {
		.plus_plus, .minus_minus, .exclamation_mark, .tilde, .plus, .minus, .typeof_kw, .void_kw,
		.delete_kw {
			true
		}
		else {
			false
		}
	}
}

const secondary_operator_precedences = build_secondary_operator_precedences()

fn build_secondary_operator_precedences() []u8 {
	mut table := []u8{len: int(TokenType.yield_kw) + 1}
	for index in 0 .. table.len {
		token := unsafe { TokenType(index) }
		precedence := operator_precedence(token)
		// The parser handles comma, yield, prefix operators and new separately.
		if precedence > precedence_assignment && precedence != precedence_unary
			&& token != .new_kw {
			table[index] = u8(precedence)
		}
	}
	return table
}

fn (mut p Parser) parse_expression_any() Expression {
	return p.parse_expression(precedence_comma, .right, ForbiddenTokens{})
}

fn (mut p Parser) parse_assignment_expression() Expression {
	return p.parse_expression(precedence_assignment, .right, ForbiddenTokens{})
}

fn (mut p Parser) parse_expression(min_precedence int, associativity Associativity, forbidden ForbiddenTokens) Expression {
	if !p.enter_recursion() {
		return p.expression(p.position(), ExpressionKind.error())
	}
	defer {
		p.leave_recursion()
	}
	if p.match_unary_prefixed_expression() {
		start := p.position()
		expression := p.parse_unary_prefixed_expression()

		// https://tc39.es/ecma262/#sec-exp-operator
		// UnaryExpression cannot be the base of `**`, only UpdateExpression can.
		if p.match_token(.double_asterisk) && !is_update_expression(expression) {
			p.syntax_error("Unparenthesized unary expression can't appear on the left-hand side of '**'")
		}

		return p.continue_parse_expression(start, expression, min_precedence, associativity,
			forbidden)
	}

	lhs_start := p.position()
	p.last_primary_was_parenthesized = false
	expression, should_continue := p.parse_primary_expression(min_precedence, forbidden)

	// Only sloppy functions need to track references to mapped arguments here.
	if (!p.flags.strict_mode || !early_strict_arguments_check) && expression.kind.tag == .identifier_expr {
		if id := expression.kind.identifier() {
			if utf16_equals_ascii(id.name.as_slice(), 'arguments') {
				p.note_mapped_arguments_use(id.name.as_slice())
			}
		}
	}

	if !should_continue {
		// Yield/Await expressions don't participate in secondary expression
		// parsing but do participate in comma expressions.
		return p.parse_comma_expression(lhs_start, expression, min_precedence)
	}

	expression2 := if p.match_token(.template_literal_start) {
		p.parse_tagged_template_literals(lhs_start, expression)
	} else { expression }

	return p.continue_parse_expression(lhs_start, expression2, min_precedence, associativity,
		forbidden)
}

fn (mut p Parser) note_mapped_arguments_use(name []u16) {
	if !p.flags.strict_mode && !p.scope_collector.has_declaration_in_current_function(name) {
		p.scope_collector.set_contains_access_to_arguments_object_in_non_strict_mode()
	}
}

fn (mut p Parser) continue_parse_expression(lhs_start Position, expression_ Expression, min_precedence int, associativity Associativity, forbidden_ ForbiddenTokens) Expression {
	first_precedence := p.next_secondary_precedence(min_precedence, associativity)
	if first_precedence == 0 {
		p.last_primary_was_parenthesized = false
		return p.parse_comma_expression(lhs_start, expression_, min_precedence)
	}
	return p.parse_secondary_operators(lhs_start, expression_, min_precedence, associativity,
		forbidden_, first_precedence)
}

fn (p &Parser) next_secondary_precedence(min_precedence int, associativity Associativity) int {
	precedence := int(unsafe { secondary_operator_precedences[int(p.current_token_type())] })
	if precedence < min_precedence || (precedence == min_precedence && associativity == .left) {
		return 0
	}
	return precedence
}

// Keep the larger operator parser's stack frame off the path for primaries
// followed by delimiters or by operators belonging to an outer expression.
@[noinline]
fn (mut p Parser) parse_secondary_operators(lhs_start Position, expression_ Expression, min_precedence int, associativity Associativity, forbidden_ ForbiddenTokens, first_precedence int) Expression {
	original_forbidden := forbidden_
	mut forbidden := forbidden_
	mut expression := expression_
	mut lhs_is_parenthesized := p.last_primary_was_parenthesized
	p.last_primary_was_parenthesized = false
	mut new_precedence := first_precedence
	for new_precedence != 0 && !p.recursion_limit_reached {
		token := p.current_token_type()
		if !forbidden.allows(token)
			|| (p.current_token.trivia_has_line_terminator && token in [.plus_plus, .minus_minus]) {
			break
		}

		result_expr, result_forbidden := p.parse_secondary_expression(expression, new_precedence,
			original_forbidden, lhs_is_parenthesized)
		lhs_is_parenthesized = false
		expression = result_expr
		forbidden = forbidden.merge(result_forbidden)

		// Tagged template literals bind tighter than any operator.
		if p.match_token(.template_literal_start) && !is_update_expression(expression) {
			expression = p.parse_tagged_template_literals(lhs_start, expression)
		}
		new_precedence = p.next_secondary_precedence(min_precedence, associativity)
	}

	return p.parse_comma_expression(lhs_start, expression, min_precedence)
}

fn (mut p Parser) parse_comma_expression(start Position, expression Expression, min_precedence int) Expression {
	if min_precedence <= 1 && p.match_token(.comma) {
		mark := p.expression_scratch.len
		p.expression_scratch << expression
		for p.match_token(.comma) {
			p.consume()
			p.expression_scratch << p.parse_assignment_expression()
		}
		expressions := take_scratch_list(mut p.expression_scratch, mark)
		return p.expression(start, ExpressionKind{
			tag:   .sequence
			sequence_payload: &SequenceExpressionData{
				expressions: expressions
			}
		})
	}
	return expression
}

// Parse a primary expression (literal, identifier, `this`, etc.).
// Returns `(expression, should_continue)` — `false` means the caller
// should not attempt to parse a secondary expression (e.g. arrow).
fn (mut p Parser) parse_primary_expression(min_precedence int, forbidden ForbiddenTokens) (Expression, bool) {
	start := p.position()
	token := p.current_token

	match token.token_type {
		.paren_open {
			paren_start := p.position()
			p.consume_token(.paren_open)
			if arrow := p.try_parse_arrow_function_expression_impl(true, false, paren_start,
				forbidden)
			{
				return arrow, false
			}
			if p.match_token(.paren_close) {
				p.syntax_error('Unexpected token )')
				p.consume()
				return p.expression(start, ExpressionKind.error()), true
			}
			expression := p.parse_expression_any()
			p.consume_token(.paren_close)
			p.last_primary_was_parenthesized = true
			return expression, true
		}
		.this_kw {
			p.consume()
			p.scope_collector.set_uses_this()
			return p.expression(start, ExpressionKind{
				tag: .this_expr
			}), true
		}
		.class_kw {
			expression := p.parse_class_expression(false)
			return expression, true
		}
		.super_kw {
			p.consume()
			after_super := p.position()
			if p.scope_collector.has_current_scope() {
				p.scope_collector.set_uses_this()
			}
			if p.match_token(.paren_open) {
				if !p.flags.allow_super_constructor_call {
					p.syntax_error("'super' keyword unexpected here")
				}
				call_arguments := p.parse_arguments()
				return p.expression(after_super, ExpressionKind{
					tag:             .super_call
					super_call_payload: &SuperCallData{
						arguments:    call_arguments
						is_synthetic: false
					}
				}), true
			} else if p.match_token(.period) || p.match_token(.bracket_open) {
				if !p.flags.allow_super_property_lookup {
					p.syntax_error("'super' keyword unexpected here")
				}
				return p.expression(start, ExpressionKind{
					tag: .super_expr
				}), true
			} else {
				p.syntax_error("'super' keyword unexpected here")
				return p.expression(start, ExpressionKind{
					tag: .super_expr
				}), true
			}
		}
		.numeric_literal {
			num_token := p.consume_and_validate_numeric_literal()
			value_str := p.token_value(num_token)
			value := parse_numeric_value(value_str)
			return p.expression(start, ExpressionKind{
				tag:           .numeric_literal
				numeric_value: value
			}), true
		}
		.big_int_literal {
			bi_token := p.consume()
			value := p.token_value(bi_token)
			mut value_utf8 := []u8{cap: value.len}
			for c in value {
				assert c < 128, 'BigIntLiteral should only contain ASCII characters'
				value_utf8 << u8(c)
			}
			return p.expression(start, ExpressionKind{
				tag:           .big_int_literal
				big_int_payload: &BigIntExpressionData{
					big_int_value: value_utf8.bytestr()
				}
			}), true
		}
		.bool_literal {
			bl_token := p.consume()
			value := p.token_value(bl_token)
			is_true := utf16_equals_ascii(value, 'true')
			return p.expression(start, ExpressionKind{
				tag:        .boolean_literal
				bool_value: is_true
			}), true
		}
		.string_literal {
			str_token := p.consume()
			after_string := p.position()
			str_value, has_octal := p.parse_string_value(str_token)
			if has_octal {
				if p.flags.strict_mode {
					p.syntax_error('Octal escape sequence in string literal not allowed in strict mode')
				} else {
					p.flags.string_legacy_octal_escape_sequence_in_scope = true
				}
			}
			return p.expression(after_string, ExpressionKind{
				tag:          .string_literal
				string_payload: ast_text(str_value)
			}), true
		}
		.null_literal {
			p.consume()
			return p.expression(start, ExpressionKind{
				tag: .null_literal
			}), true
		}
		.curly_open {
			expression := p.parse_object_expression()
			return expression, true
		}
		.bracket_open {
			expression := p.parse_array_expression()
			return expression, true
		}
		.function_kw {
			expression := p.parse_function_expression()
			return expression, true
		}
		.async {
			next := p.next_token()
			if next.token_type == .function_kw && !next.trivia_has_line_terminator {
				expression := p.parse_function_expression()
				return expression, true
			}
			if arrow := p.try_parse_arrow_function_expression(next.token_type == .paren_open, true,
				forbidden)
			{
				return arrow, false
			}
			async_token := p.consume_and_check_identifier()
			id := p.make_identifier(start, Utf16String.from_slice(p.token_value(async_token)))
			p.scope_collector.register_identifier(id, id.name.as_slice(), none)
			return p.expression(start, ExpressionKind.identifier_kind(id)), true
		}
		.template_literal_start {
			expression := p.parse_template_literal(false)
			return expression, true
		}
		.new_kw {
			expression := p.parse_new_expression()
			return expression, true
		}
		.import_kw {
			p.consume()
			if p.match_token(.period) {
				p.consume()
				meta_token := p.current_token
				p.consume_token(.identifier)
				meta_utf16 := [u16(ch(`m`)), ch(`e`), ch(`t`),
					ch(`a`)]
				if !utf16_equals(p.token_original_value(meta_token), meta_utf16) {
					p.syntax_error("Expected 'meta' after 'import.'")
				}
				if p.program_type != .module {
					p.syntax_error('import.meta is only allowed in modules')
				}
				return p.expression(start, ExpressionKind{
					tag:                .meta_property
					meta_property_type: .import_meta
				}), true
			} else if p.match_token(.paren_open) {
				p.consume()
				specifier := p.parse_assignment_expression()
				mut has_options := false
				mut options_expr := Expression{}
				if p.match_token(.comma) {
					p.consume()
					if !p.match_token(.paren_close) {
						opts := p.parse_assignment_expression()
						has_options = true
						options_expr = opts
						if p.match_token(.comma) {
							p.consume()
						}
					}
				}
				p.consume_token(.paren_close)
				return p.expression(start, ExpressionKind{
					tag:       .import_call
					left: &Expression{
						...specifier
					}
					right: if has_options { &Expression{
						...options_expr
					} } else { unsafe { nil } }
				}), true
			} else {
				p.expected("'.' or '('")
				return p.expression(start, ExpressionKind.error()), true
			}
		}
		.yield_kw {
			if p.flags.in_generator_function_context && min_precedence <= 3 {
				expression := p.parse_yield_expression(forbidden)
				return expression, false
			}
			// Fall through to identifier handling below
			return p.parse_primary_expression_identifier(start, forbidden)
		}
		.await_kw {
			// Fall through to identifier handling below
			return p.parse_primary_expression_identifier(start, forbidden)
		}
		.private_identifier {
			id := p.parse_private_identifier(start)
			// The "in" must belong to this expression. In 2 ** #x in obj,
			// precedence would otherwise make #x the exponent.
			if !p.match_token(.in_kw) || !forbidden.allows(.in_kw)
				|| min_precedence >= operator_precedence(.in_kw) {
				p.syntax_error_at_position('A private name can only be the left side of `in`', start)
			}
			return p.expression(start, ExpressionKind{
				tag:                .private_identifier_expr
				private_payload: id
			}), true
		}
		.regex_literal {
			regex_token := p.consume()
			return p.parse_regex_literal(start, regex_token), true
		}
		.slash, .slash_equals {
			forced_token := p.lexer.force_slash_as_regex()
			p.current_token = forced_token
			regex_token := p.consume()
			return p.parse_regex_literal(start, regex_token), true
		}
		else {
			return p.parse_primary_expression_identifier(start, forbidden)
		}
	}
}

// Helper for the default/fallthrough case in parse_primary_expression.
fn (mut p Parser) parse_primary_expression_identifier(start Position, forbidden ForbiddenTokens) (Expression, bool) {
	if p.match_identifier() || p.match_token(.await_kw) || p.match_token(.yield_kw) {
		if arrow := p.try_parse_arrow_function_expression(false, false, forbidden) {
			return arrow, false
		}
		if p.match_token(.await_kw) && (p.program_type == .module
			|| p.flags.await_expression_is_valid
			|| p.flags.in_class_static_init_block) {
			p.syntax_error("'await' is not allowed as an identifier in this context")
		}
		if p.match_token(.yield_kw)
			&& (p.flags.strict_mode || p.flags.in_generator_function_context) {
			p.syntax_error("'yield' is not allowed as an identifier in this context")
		}
	} else if p.match_token(.escaped_keyword) {
		p.syntax_error('Keyword must not contain escaped characters')
	} else {
		p.expected('primary expression')
		p.consume()
		return p.expression(start, ExpressionKind.error()), true
	}
	id_token := p.consume_and_check_identifier()
	// One shared copy and key per distinct name (parser_names.v).
	name := p.names.intern(p.token_value(id_token))
	id := p.make_interned_identifier(start, name)
	p.scope_collector.register_identifier_key(id, name.key, none)
	return p.expression(start, ExpressionKind.identifier_kind(id)), true
}

fn (mut p Parser) parse_regex_literal(start Position, token Token) Expression {
	value := p.token_value(token)
	pattern := if value.len >= 2 {
		Utf16String.from_slice(value[1..value.len - 1])
	} else {
		Utf16String.from_slice(value)
	}
	mut flags := Utf16String{}
	if p.match_token(.regex_flags) {
		ftok := p.consume()
		flags = Utf16String.from_slice(p.token_value(ftok))
	}
	p.validate_regex_literal(pattern, flags, token)
	return p.expression(start, ExpressionKind{
		tag:         .regexp_literal
		regexp_payload: &RegExpLiteralData{
			pattern: pattern
			flags:   flags
		}
	})
}

fn (mut p Parser) validate_regex_literal(pattern Utf16String, flags Utf16String, token Token) {
	scratch := platform.begin_thread_scratch('RegExp literal validation')
	defer { scratch.finish() }
	check_regex_literal_syntax(pattern, flags) or {
		scratch.leave()
		p.syntax_error_at('Invalid regular expression: ' + err.msg(), token.line_number, token.line_column)
	}
}

fn (mut p Parser) parse_secondary_expression(lhs Expression, min_precedence int, forbidden ForbiddenTokens, lhs_is_parenthesized bool) (Expression, ForbiddenTokens) {
	// Calls, conditional tails and optional chains already store the left
	// expression by value. Publish a pointer only for a branch that uses it.
	eager_lhs := if keep_boxed_secondary_expressions {
		lhs.retain_secondary_operand(unsafe { nil })
	} else {
		unsafe { nil }
	}
	start := p.position()
	tt := p.current_token_type()

	match tt {
		// === Binary operators ===
		.plus, .minus, .asterisk, .slash, .percent, .double_asterisk, .shift_left, .shift_right,
		.unsigned_shift_right, .ampersand, .caret, .pipe, .less_than, .less_than_equals,
		.greater_than, .greater_than_equals, .equals_equals, .exclamation_mark_equals,
		.equals_equals_equals, .exclamation_mark_equals_equals, .in_kw, .instanceof_kw {
			op := token_to_binary_op(tt)
			p.consume()
			rhs := p.parse_expression(min_precedence, operator_associativity(tt), forbidden)
			return p.expression(start, ExpressionKind{
				tag:       .binary
				binary_op: op
				left:       lhs.retain_secondary_operand(eager_lhs)
				right:       &rhs
			}), ForbiddenTokens{}
		}
		// === Logical operators ===
		.double_ampersand {
			p.consume()
			new_forbidden := forbidden.merge(forbidden_coalesce)
			rhs := p.parse_expression(min_precedence, .left, new_forbidden)
			return p.expression(start, ExpressionKind{
				tag:        .logical
				logical_op: .and_op
				left:        lhs.retain_secondary_operand(eager_lhs)
				right:        &rhs
			}), new_forbidden
		}
		.double_pipe {
			p.consume()
			new_forbidden := forbidden.merge(forbidden_coalesce)
			rhs := p.parse_expression(min_precedence, .left, new_forbidden)
			return p.expression(start, ExpressionKind{
				tag:        .logical
				logical_op: .or_op
				left:        lhs.retain_secondary_operand(eager_lhs)
				right:        &rhs
			}), new_forbidden
		}
		.double_question_mark {
			p.consume()
			new_forbidden := forbidden.merge(forbidden_logical)
			rhs := p.parse_expression(min_precedence, .left, new_forbidden)
			return p.expression(start, ExpressionKind{
				tag:        .logical
				logical_op: .nullish_coalescing
				left:        lhs.retain_secondary_operand(eager_lhs)
				right:        &rhs
			}), new_forbidden
		}
		// === Assignment ===
		.equals, .plus_equals, .minus_equals, .double_asterisk_equals, .asterisk_equals,
		.slash_equals, .percent_equals, .shift_left_equals, .shift_right_equals,
		.unsigned_shift_right_equals, .ampersand_equals, .caret_equals, .pipe_equals,
		.double_ampersand_equals, .double_pipe_equals, .double_question_mark_equals {
			op := token_to_assignment_op(tt)
			if op == .assignment && (is_object_expression(lhs) || is_array_expression(lhs))
				&& !lhs_is_parenthesized {
				saved_bound_names := p.pattern_bound_names.clone()
				p.pattern_bound_names = []BoundName{}
				if pattern := p.synthesize_binding_pattern(lhs.range.start) {
					// Register synthesized identifiers with the scope collector.
					for bn in p.pattern_bound_names {
						p.scope_collector.register_identifier(bn.identifier, bn.name.as_slice(), none)
					}
					p.pattern_bound_names = saved_bound_names
					p.consume()
					rhs := p.parse_expression(min_precedence, .right, forbidden)
					return p.expression(start, ExpressionKind{
						tag:                  .assignment
						assignment_op:        op
						lhs_is_parenthesized: lhs_is_parenthesized
						binding_payload: &BindingPattern{...pattern}
						right:                  &rhs
					}), ForbiddenTokens{}
				} else {
					p.pattern_bound_names = saved_bound_names
				}
			}
			allow_call := tt != .double_ampersand_equals && tt != .double_pipe_equals
				&& tt != .double_question_mark_equals
			if !is_simple_assignment_target(lhs, allow_call) {
				p.syntax_error('Invalid left-hand side in assignment')
			}
			if lhs.kind.tag == .identifier_expr {
				id := lhs.kind.identifier_payload
				if id != unsafe { nil } {
					p.check_identifier_name_for_assignment_validity(id.name.as_slice(), false)
				}
			}
			p.consume()
			rhs := p.parse_expression(min_precedence, .right, forbidden)
			return p.expression(start, ExpressionKind{
				tag:                  .assignment
				assignment_op:        op
				lhs_is_parenthesized: lhs_is_parenthesized
				left: lhs.retain_secondary_operand(eager_lhs)
				right:                  &rhs
			}), ForbiddenTokens{}
		}
		// === Ternary ===
		.question_mark {
			return p.parse_conditional_tail(lhs, forbidden), ForbiddenTokens{}
		}
		// === Member access ===
		.period {
			p.consume()
			property_start := p.position()
			if p.match_token(.private_identifier) {
				id := p.parse_private_identifier(property_start)
				boxed := if keep_boxed_secondary_expressions {
					&Expression{
						range: id.range
						kind: ExpressionKind{tag: .private_identifier_expr, private_payload: id}
					}
				} else {
					unsafe { nil }
				}
				return p.expression(start, ExpressionKind{
					tag: .member
					left: lhs.retain_secondary_operand(eager_lhs)
					right: boxed
					private_member: true
					private_payload: id
				}), ForbiddenTokens{}
			} else if p.match_identifier_name() {
				mem_token := p.consume()
				id := p.make_interned_identifier(property_start, p.names.intern(p.token_value(mem_token)))
				boxed := if keep_boxed_secondary_expressions {
					&Expression{
						range: p.range_from(property_start)
						kind: ExpressionKind.identifier_kind(id)
					}
				} else {
					unsafe { nil }
				}
				return p.expression(start, ExpressionKind{
					tag: .member
					left: lhs.retain_secondary_operand(eager_lhs)
					right: boxed
					identifier_payload: id
				}), ForbiddenTokens{}
			} else {
				p.expected('property name')
				return lhs, ForbiddenTokens{}
			}
		}
		// === Computed member access ===
		.bracket_open {
			p.consume()
			property := p.parse_expression_any()
			p.consume_token(.bracket_close)
			return p.expression(start, ExpressionKind{
				tag:      .member
				left:   lhs.retain_secondary_operand(eager_lhs)
				right: &property
				computed: true
			}), ForbiddenTokens{}
		}
		// === Call ===
		.paren_open {
			expression := p.parse_call_expression(lhs)
			return expression, ForbiddenTokens{}
		}
		// === Optional chaining ===
		.question_mark_period {
			chain := p.parse_optional_chain(start, lhs)
			return chain, ForbiddenTokens{}
		}
		// === Postfix ===
		.plus_plus {
			if !is_simple_assignment_target(lhs, true) {
				p.syntax_error('Invalid left-hand side in postfix operation')
			}
			if lhs.kind.tag == .identifier_expr {
				id := lhs.kind.identifier_payload
				if id != unsafe { nil } {
					p.check_identifier_name_for_assignment_validity(id.name.as_slice(), false)
				}
			}
			p.consume()
			return p.expression(start, ExpressionKind{
				tag:       .update
				update_op: .increment
				left:  lhs.retain_secondary_operand(eager_lhs)
				prefixed:  false
			}), ForbiddenTokens{}
		}
		.minus_minus {
			if !is_simple_assignment_target(lhs, true) {
				p.syntax_error('Invalid left-hand side in postfix operation')
			}
			if lhs.kind.tag == .identifier_expr {
				id := lhs.kind.identifier_payload
				if id != unsafe { nil } {
					p.check_identifier_name_for_assignment_validity(id.name.as_slice(), false)
				}
			}
			p.consume()
			return p.expression(start, ExpressionKind{
				tag:       .update
				update_op: .decrement
				left:  lhs.retain_secondary_operand(eager_lhs)
				prefixed:  false
			}), ForbiddenTokens{}
		}
		else {
			p.expected('secondary expression')
			return lhs, ForbiddenTokens{}
		}
	}
}

fn (mut p Parser) parse_unary_prefixed_expression() Expression {
	start := p.position()
	tt := p.current_token_type()

	match tt {
		.await_kw {
			return p.parse_await_expression()
		}
		.plus_plus {
			p.consume()
			expression := p.parse_expression(precedence_unary, .right, ForbiddenTokens{})
			if !is_simple_assignment_target(expression, true) {
				p.syntax_error('Invalid left-hand side in prefix operation')
			}
			if expression.kind.tag == .identifier_expr {
				if id := expression.kind.identifier() {
					p.check_identifier_name_for_assignment_validity(id.name.as_slice(), false)
				}
			}
			return p.expression(start, ExpressionKind{
				tag:       .update
				update_op: .increment
				left:  &expression
				prefixed:  true
			})
		}
		.minus_minus {
			p.consume()
			expression := p.parse_expression(precedence_unary, .right, ForbiddenTokens{})
			if !is_simple_assignment_target(expression, true) {
				p.syntax_error('Invalid left-hand side in prefix operation')
			}
			if expression.kind.tag == .identifier_expr {
				if id := expression.kind.identifier() {
					p.check_identifier_name_for_assignment_validity(id.name.as_slice(), false)
				}
			}
			return p.expression(start, ExpressionKind{
				tag:       .update
				update_op: .decrement
				left:  &expression
				prefixed:  true
			})
		}
		.exclamation_mark, .tilde, .plus, .minus, .typeof_kw, .void_kw {
			op := match tt {
				.exclamation_mark { UnaryOp.not_op }
				.tilde { UnaryOp.bitwise_not }
				.plus { UnaryOp.plus }
				.minus { UnaryOp.minus }
				.typeof_kw { UnaryOp.typeof_op }
				else { UnaryOp.void_op }
			}

			p.consume()
			expression := p.parse_expression(precedence_unary, .right, ForbiddenTokens{})
			return p.expression(start, ExpressionKind{
				tag:      .unary
				unary_op: op
				left:  &expression
			})
		}
		.delete_kw {
			p.consume()
			rhs_start := p.position()
			expression := p.parse_expression(precedence_unary, .right, ForbiddenTokens{})
			if p.flags.strict_mode && is_identifier_expression(expression) {
				p.syntax_error_at('Delete of an unqualified identifier in strict mode.',
					rhs_start.line, rhs_start.column)
			}
			if expression.kind.tag == .member {
				if prop := expression.member_property() {
					if prop.kind.tag == .private_identifier_expr {
						p.syntax_error('Private fields cannot be deleted')
					}
				}
			}
			return p.expression(start, ExpressionKind{
				tag:      .unary
				unary_op: .delete_op
				left:  &expression
			})
		}
		else {
			p.expected('unary expression')
			p.consume()
			return p.expression(start, ExpressionKind.error())
		}
	}
}

// Parse a `new` expression, handling `new.target` and nested `new` calls.
fn (mut p Parser) parse_new_expression() Expression {
	start := p.position()
	p.consume_token(.new_kw)

	if p.match_token(.period) {
		p.consume()
		target_token := p.current_token
		p.consume_token(.identifier)
		if !utf16_equals_ascii(p.token_original_value(target_token), 'target') {
			p.syntax_error("Expected 'target' after 'new.'")
		}
		if !p.flags.new_target_is_valid && !p.in_eval_function_context {
			p.syntax_error("'new.target' not allowed outside of a function")
		}
		if p.scope_collector.has_current_scope() {
			p.scope_collector.set_uses_this()
		}
		return p.expression(start, ExpressionKind{
			tag:                .meta_property
			meta_property_type: .new_target
		})
	}

	callee_starts_with_grouping_paren := p.match_token(.paren_open)
	callee := if p.match_token(.new_kw) {
		p.parse_new_expression()
	} else {
		forbidden := forbidden_call.merge(forbidden_optional_chain)
		p.parse_expression(precedence_member, .right, forbidden)
	}

	// ImportCall is a CallExpression, so its unparenthesized member and tagged
	// template chains cannot become the MemberExpression operand of `new`.
	if !callee_starts_with_grouping_paren {
		mut base := callee
		for {
			if base.kind.tag == .member {
				if object := base.kind.object() { base = *object } else { break }
			} else if base.kind.tag == .tagged_template_literal {
				if tag := base.kind.tag_expr() { base = *tag } else { break }
			} else { break }
		}
		if base.kind.tag == .import_call {
			p.syntax_error('Cannot call new on dynamic import')
		}
	}

	if p.match_token(.paren_open) {
		call_arguments := p.parse_arguments()
		return p.expression(start, ExpressionKind{
			tag:       .new_expr
			call_payload: &CallExpressionData{
				callee:    callee
				arguments: call_arguments
			}
		})
	} else {
		return p.expression(start, ExpressionKind{
			tag:       .new_expr
			call_payload: &CallExpressionData{
				callee: callee
			}
		})
	}
}

// Parse a call expression `callee(arguments...)`.
fn (mut p Parser) parse_call_expression(callee Expression) Expression {
	start := p.position()
	call_arguments := p.parse_arguments()
	// Check for direct call to eval.
	if callee.kind.tag == .identifier_expr {
		if id := callee.kind.identifier() {
			if utf16_equals_ascii(id.name.as_slice(), 'eval') {
				p.scope_collector.set_contains_direct_call_to_eval()
				p.scope_collector.set_uses_this()
			}
		}
	}
	return p.expression(start, ExpressionKind{
		tag:       .call
		call_payload: &CallExpressionData{
			callee:    callee
			arguments: call_arguments
		}
	})
}

fn (mut p Parser) parse_arguments() []CallArgument {
	p.consume_token(.paren_open)
	mark := p.argument_scratch.len

	for !p.match_token(.paren_close) && !p.done() {
		is_spread := p.eat(.triple_dot)
		value := p.parse_assignment_expression()
		p.argument_scratch << CallArgument{
			value:     value
			is_spread: is_spread
		}
		if !p.match_token(.comma) {
			break
		}
		p.consume()
	}

	p.consume_token(.paren_close)
	return take_scratch_list(mut p.argument_scratch, mark)
}

// Parse an optional chaining expression (`a?.b`, `a?.[x]`, `a?.()`).
fn (mut p Parser) parse_optional_chain(start Position, base Expression) Expression {
	mut references := []OptionalChainReference{}

	for {
		if p.match_token(.question_mark_period) {
			p.consume()
			match p.current_token_type() {
				.paren_open {
					call_arguments := p.parse_arguments()
					references << OptionalChainCall{
						arguments: call_arguments
						mode:      .optional
					}
				}
				.bracket_open {
					p.consume()
					expression := p.parse_expression_any()
					p.consume_token(.bracket_close)
					references << OptionalChainComputedRef{
						expression: expression
						mode:       .optional
					}
				}
				.private_identifier {
					property_start := p.position()
					id := p.parse_private_identifier(property_start)
					references << OptionalChainPrivateMemberRef{
						private_identifier: id
						mode:               .optional
					}
				}
				.template_literal_start {
					p.syntax_error('Invalid tagged template literal after ?.')
					break
				}
				else {
					if p.match_identifier_name() {
						property_start := p.position()
						mem_token := p.consume()
						references << OptionalChainMemberRef{
							identifier: p.make_interned_identifier(property_start,
								p.names.intern(p.token_value(mem_token)))
							mode:       .optional
						}
					} else {
						p.syntax_error('Invalid optional chain reference after ?.')
						break
					}
				}
			}
		} else if p.match_token(.paren_open) {
			call_arguments := p.parse_arguments()
			references << OptionalChainCall{
				arguments: call_arguments
				mode:      .not_optional
			}
		} else if p.match_token(.period) {
			p.consume()
			if p.match_token(.private_identifier) {
				property_start := p.position()
				id := p.parse_private_identifier(property_start)
				references << OptionalChainPrivateMemberRef{
					private_identifier: id
					mode:               .not_optional
				}
			} else if p.match_identifier_name() {
				property_start := p.position()
				mem_token := p.consume()
				references << OptionalChainMemberRef{
					identifier: p.make_interned_identifier(property_start, p.names.intern(p.token_value(mem_token)))
					mode:       .not_optional
				}
			} else {
				p.expected('an identifier')
				break
			}
		} else if p.match_token(.template_literal_start) {
			p.syntax_error('Invalid tagged template literal after optional chain')
			break
		} else if p.match_token(.bracket_open) {
			p.consume()
			expression := p.parse_expression_any()
			p.consume_token(.bracket_close)
			references << OptionalChainComputedRef{
				expression: expression
				mode:       .not_optional
			}
		} else {
			break
		}

		if p.done() {
			break
		}
	}

	return p.expression(start, ExpressionKind{
		tag: .optional_chain
		optional_chain_payload: &OptionalChainData{
			base:       base
			references: references
		}
	})
}

// Parse a `yield` or `yield*` expression.
fn (mut p Parser) parse_yield_expression(forbidden ForbiddenTokens) Expression {
	start := p.position()

	if p.flags.in_formal_parameter_context {
		p.syntax_error("'Yield' expression is not allowed in formal parameters of generator function")
	}

	p.consume_token(.yield_kw)

	if p.current_token.trivia_has_line_terminator {
		return p.expression(start, ExpressionKind{
			tag:           .yield_expr
			is_yield_from: false
		})
	}

	is_yield_from := p.match_token(.asterisk)
	if is_yield_from {
		p.consume()
	}

	if is_yield_from || p.match_expression() || p.match_token(.class_kw) {
		// YieldExpression forwards its surrounding In grammar parameter.
		argument := p.parse_expression(precedence_assignment, .right, forbidden)
		return p.expression(start, ExpressionKind{
			tag:           .yield_expr
			left:      &argument
			is_yield_from: is_yield_from
		})
	} else {
		return p.expression(start, ExpressionKind{
			tag:           .yield_expr
			is_yield_from: false
		})
	}
}

// Parse an `await` expression.
fn (mut p Parser) parse_await_expression() Expression {
	start := p.position()

	if p.flags.in_formal_parameter_context {
		p.syntax_error("'Await' expression is not allowed in formal parameters of an async function")
	}

	p.consume_token(.await_kw)
	argument := p.parse_expression(precedence_unary, .right, ForbiddenTokens{})
	p.scope_collector.set_contains_await_expression()
	return p.expression(start, ExpressionKind{
		tag:     .await_expr
		left: &argument
	})
}

fn (mut p Parser) parse_object_expression() Expression {
	start := p.position()
	p.consume_token(.curly_open)

	mark := p.property_scratch.len
	mut has_proto_setter := false
	for !p.match_token(.curly_close) && !p.done() {
		if p.match_token(.triple_dot) {
			p.consume()
			expression := p.parse_assignment_expression()
			p.property_scratch << ObjectProperty{
				range:         p.range_from(start)
				property_type: .spread
				key:           expression
				is_computed:   false
			}
		} else {
			property := p.parse_object_property(start)
			if property.property_type == .proto_setter {
				if has_proto_setter {
					p.syntax_error('Duplicate __proto__ fields are not allowed in object expressions')
				}
				has_proto_setter = true
			}
			p.property_scratch << property
		}

		if !p.match_token(.comma) {
			break
		}
		p.consume()
	}

	p.consume_token(.curly_close)
	properties := take_scratch_list(mut p.property_scratch, mark)
	return p.expression(start, ExpressionKind{
		tag:   .object_expr
		object_payload: &ObjectExpressionData{
			object_properties: properties
		}
	})
}

fn (mut p Parser) parse_object_property(obj_start Position) ObjectProperty {
	start := p.position()
	mut is_getter := false
	mut is_setter := false
	mut is_async := false
	mut is_generator := false

	if p.match_identifier_name() {
		// A view of the source, which parsing never modifies.
		value := p.token_original_value(p.current_token)
		if utf16_equals_ascii(value, 'get') && p.match_property_key_ahead() {
			is_getter = true
			p.consume()
		} else if utf16_equals_ascii(value, 'set') && p.match_property_key_ahead() {
			is_setter = true
			p.consume()
		} else if utf16_equals_ascii(value, 'async') {
			next := p.next_token()
			if !next.trivia_has_line_terminator && next.token_type != .paren_open
				&& next.token_type != .colon && next.token_type != .comma
				&& next.token_type != .curly_close {
				is_async = true
				p.consume()
				if p.match_token(.asterisk) {
					is_generator = true
					p.consume()
				}
			}
		}
	}

	if !is_getter && !is_setter && !is_async && p.match_token(.asterisk) {
		is_generator = true
		p.consume()
	}

	pk := p.parse_property_key()
	key := pk.expression
	key_value := pk.name
	is_proto := pk.is_proto
	is_computed := pk.is_computed
	is_identifier := pk.is_identifier

	// Private names are not allowed in object literals.
	if key.kind.tag == .private_identifier_expr {
		p.syntax_error('Private field or method is not allowed in object literal')
	}

	if p.match_token(.paren_open) {
		method_kind := if is_getter {
			MethodKind.getter
		} else if is_setter {
			MethodKind.setter
		} else {
			MethodKind.normal
		}
		function := p.parse_method_definition(is_async, is_generator, method_kind, start)
		property_type := if is_getter {
			ObjectPropertyType.getter
		} else if is_setter {
			ObjectPropertyType.setter
		} else {
			ObjectPropertyType.key_value
		}
		return ObjectProperty{
			range:         p.range_from(obj_start)
			property_type: property_type
			key:           key
			value:         function
			is_method:     true
			is_computed:   is_computed
		}
	}

	// async modifier requires a method (must have parens)
	if is_async {
		p.syntax_error('Expected function after async keyword')
	}

	if is_getter || is_setter {
		method_kind := if is_getter { MethodKind.getter } else { MethodKind.setter }
		function := p.parse_method_definition(false, false, method_kind, start)
		property_type := if is_getter {
			ObjectPropertyType.getter
		} else {
			ObjectPropertyType.setter
		}
		return ObjectProperty{
			range:         p.range_from(obj_start)
			property_type: property_type
			key:           key
			value:         function
			is_method:     true
			is_computed:   is_computed
		}
	}

	if p.match_token(.colon) {
		p.consume()
		value := p.parse_assignment_expression()
		property_type := if is_proto {
			ObjectPropertyType.proto_setter
		} else {
			ObjectPropertyType.key_value
		}
		return ObjectProperty{
			range:         p.range_from(obj_start)
			property_type: property_type
			key:           key
			value:         value
			is_method:     false
			is_computed:   is_computed
		}
	}

	// CoverInitializedName: { x = y }
	if p.match_token(.equals) && is_identifier {
		if kv := key_value {
			id := p.make_identifier(obj_start, kv.clone())
			p.scope_collector.register_identifier(id, id.name.as_slice(), none)
			value := p.expression(obj_start, ExpressionKind.identifier_kind(id))
			p.consume() // consume '='
			p.syntax_error('Invalid property in object literal')
			saved_scope_state := p.scope_collector.save_state()
			_ = p.parse_assignment_expression()
			p.scope_collector.load_state(saved_scope_state)
			return ObjectProperty{
				range:         p.range_from(obj_start)
				property_type: .key_value
				key:           key
				value:         value
				is_method:     false
				is_computed:   false
			}
		}
	}

	// Shorthand property: { x }
	if is_identifier {
		if kv := key_value {
			// A literal key suppresses reference checks until we know that
			// the key is also the value of a shorthand property.
			if utf16_equals_ascii(kv.as_slice(), 'arguments') {
				if p.flags.in_class_field_initializer {
					p.syntax_error("'arguments' is not allowed in class field initializer")
				}
				p.flags.function_might_need_arguments_object = true
				p.note_mapped_arguments_use(kv.as_slice())
			}
			if p.flags.strict_mode && is_strict_reserved_word(kv.as_slice()) {
				name_str := string_from_utf16_lossy(kv.as_slice())
				p.syntax_error("'${name_str}' is a reserved keyword")
			}
			id := p.make_identifier(obj_start, kv)
			p.scope_collector.register_identifier(id, id.name.as_slice(), none)
			value := p.expression(obj_start, ExpressionKind.identifier_kind(id))
			return ObjectProperty{
				range:         p.range_from(obj_start)
				property_type: .key_value
				key:           key
				value:         value
				is_method:     false
				is_computed:   false
			}
		}
	}

	p.expected("':' or '('")
	return ObjectProperty{
		range:         p.range_from(obj_start)
		property_type: .key_value
		key:           key
		is_method:     false
		is_computed:   is_computed
	}
}

fn (mut p Parser) match_property_key_ahead() bool {
	next := p.next_token()
	return match next.token_type {
		.bracket_open, .string_literal, .numeric_literal, .big_int_literal, .private_identifier {
			true
		}
		else {
			next.token_type.is_identifier_name()
		}
	}
}

fn (mut p Parser) parse_property_key() PropertyKey {
	proto_name := utf16('__proto__')
	start := p.position()
	match p.current_token_type() {
		.bracket_open {
			p.consume()
			expression := p.parse_assignment_expression()
			p.consume_token(.bracket_close)
			return PropertyKey{
				expression:  expression
				is_computed: true
			}
		}
		.string_literal {
			str_token := p.consume_property_key_token()
			after_string := p.position()
			str_value, has_octal := p.parse_string_value(str_token)
			if has_octal {
				if p.flags.strict_mode {
					p.syntax_error('Octal escape sequence in string literal not allowed in strict mode')
				} else {
					p.flags.string_legacy_octal_escape_sequence_in_scope = true
				}
			}
			is_proto := utf16_equals(str_value.as_slice(), proto_name)
			expression := p.expression(after_string, ExpressionKind{
				tag:          .string_literal
				string_payload: ast_text(str_value.clone())
			})
			return PropertyKey{
				expression: expression
				name:       str_value
				is_proto:   is_proto
			}
		}
		.numeric_literal {
			num_token := p.consume_and_validate_numeric_literal()
			value_str := p.token_value(num_token)
			value := parse_numeric_value(value_str)
			expression := p.expression(start, ExpressionKind{
				tag:           .numeric_literal
				numeric_value: value
			})
			return PropertyKey{
				expression: expression
			}
		}
		.big_int_literal {
			bi_token := p.consume()
			value := p.token_value(bi_token)
			mut value_utf8 := []u8{cap: value.len}
			for c in value {
				assert c < 128, 'BigIntLiteral should only contain ASCII characters'
				value_utf8 << u8(c)
			}
			expression := p.expression(start, ExpressionKind{
				tag:           .big_int_literal
				big_int_payload: &BigIntExpressionData{
					big_int_value: value_utf8.bytestr()
				}
			})
			return PropertyKey{
				expression: expression
			}
		}
		.private_identifier {
			pi_token := p.consume()
			value := Utf16String.from_slice(p.token_value(pi_token))
			if utf16_equals_ascii(value.as_slice(), '#constructor') {
				p.syntax_error("Private property with name '#constructor' is not allowed")
			}
			key_start := start
			expression := p.expression(key_start, ExpressionKind{
				tag:                .private_identifier_expr
				private_payload: &PrivateIdentifier{
					range: p.range_from(key_start)
					name:  value.clone()
				}
			})
			return PropertyKey{
				expression: expression
				name:       value
			}
		}
		else {
			if p.match_identifier_name() {
				is_ident := p.match_identifier()
				id_token := p.consume_property_key_token()
				// Object keys repeat as often as identifiers; share one copy per name.
				name := p.names.intern(p.token_value(id_token))
				value := *name.text
				is_proto := utf16_equals(value.as_slice(), proto_name)
				key_start := start
				expression := p.expression(key_start, ExpressionKind{
					tag:          .string_literal
					string_payload: name.text
				})
				return PropertyKey{
					expression:    expression
					name:          value
					is_proto:      is_proto
					is_identifier: is_ident
				}
			} else {
				p.expected('property key')
				p.consume_property_key_token()
				expression := p.expression(start, ExpressionKind{
					tag:          .string_literal
				})
				return PropertyKey{
					expression: expression
				}
			}
		}
	}
}

fn (mut p Parser) parse_array_expression() Expression {
	start := p.position()
	p.consume_token(.bracket_open)

	mark := p.element_scratch.len
	for !p.match_token(.bracket_close) && !p.done() {
		if p.match_token(.comma) {
			p.element_scratch << ?Expression(none)
			p.consume()
			continue
		}
		if p.match_token(.triple_dot) {
			p.consume()
			expression := p.parse_assignment_expression()
			// C++ uses the array's rule_start ([ position) for SpreadExpression.
			p.element_scratch << ?Expression(p.expression(start, ExpressionKind{
				tag:     .spread
				left: &expression
			}))
		} else {
			p.element_scratch << ?Expression(p.parse_assignment_expression())
		}
		if !p.match_token(.comma) {
			break
		}
		p.consume()
	}

	p.consume_token(.bracket_close)
	elements := take_scratch_list(mut p.element_scratch, mark)
	return p.expression(start, ExpressionKind{
		tag:   .array_expr
		array_payload: &ArrayExpressionData{
			array_elements: elements
		}
	})
}

// Consume any tagged template literals following an expression.
fn (mut p Parser) parse_tagged_template_literals(tag_start Position, expression_ Expression) Expression {
	mut expression := expression_
	for p.match_token(.template_literal_start) {
		template := p.parse_template_literal(true)
		expression = p.expression(tag_start, ExpressionKind{
			tag:                   .tagged_template_literal
			left: &Expression{
				...expression
			}
			right: &Expression{
				...template
			}
		})
	}
	return expression
}

fn (mut p Parser) parse_template_literal(is_tagged bool) Expression {
	start := p.position()
	p.consume_token(.template_literal_start)

	mut expressions := []Expression{}
	mut raw_strings := []Utf16String{}

	needs_leading_empty := !p.match_token(.template_literal_string)
	if needs_leading_empty {
		if is_tagged {
			raw_strings << Utf16String.new()
		}
		expressions << p.expression(start, ExpressionKind{
			tag:          .string_literal
		})
	}

	for {
		if p.match_token(.template_literal_end) {
			p.consume()
			break
		}
		if p.match_token(.template_literal_string) {
			tpl_token := p.consume()
			string_pos := p.position()
			raw := p.token_value(tpl_token)
			if is_tagged {
				raw_value := raw_template_value(raw)
				raw_strings << raw_value
				cooked := p.process_template_escape_sequences(raw)
				if cooked_val := cooked {
					expressions << p.expression(string_pos, ExpressionKind{
						tag:          .string_literal
						string_payload: ast_text(cooked_val)
					})
				} else {
					// C++ uses rule_start (template literal start) for NullLiteral.
					expressions << p.expression(start, ExpressionKind{
						tag: .null_literal
					})
				}
			} else {
				value, has_octal := p.process_escape_sequences(raw)
				if has_octal {
					p.syntax_error('Octal escape sequence not allowed in template literal')
				}
				expressions << p.expression(string_pos, ExpressionKind{
					tag:          .string_literal
					string_payload: ast_text(value)
				})
			}
		} else if p.match_token(.template_literal_expr_start) {
			p.consume()
			expression := p.parse_expression_any()
			expressions << expression
			p.consume_token(.template_literal_expr_end)
			// After an expression, if no template string follows, insert empty.
			if !p.match_token(.template_literal_string) {
				expressions << p.expression(start, ExpressionKind{
					tag:          .string_literal
				})
				if is_tagged {
					raw_strings << Utf16String.new()
				}
			}
		} else if p.done() {
			p.expected('template literal end')
			break
		} else {
			p.consume()
		}
	}

	return p.expression(start, ExpressionKind{
		tag:           .template_literal
		template_payload: &TemplateLiteralData{
			expressions: expressions
			raw_strings: raw_strings
		}
	})
}

fn (p &Parser) process_template_escape_sequences(raw []u16) ?Utf16String {
	result := process_escape_sequences_impl(raw, .tagged_template)
	if result.failed {
		return none
	}
	return result.value
}

// Parse a string literal token's value, processing escape sequences.
// Returns `(value, has_legacy_octal)`.
fn (mut p Parser) parse_string_value(token Token) (Utf16String, bool) {
	raw := p.token_value(token)
	if raw.len < 2 {
		return Utf16String.new(), false
	}
	return p.process_escape_sequences(raw[1..raw.len - 1])
}

fn (mut p Parser) process_escape_sequences(inner []u16) (Utf16String, bool) {
	result := process_escape_sequences_impl(inner, .string_literal)
	if result.malformed_hex {
		p.syntax_error('Malformed hexadecimal escape sequence')
	}
	if result.malformed_unicode {
		p.syntax_error('Malformed unicode escape sequence')
	}
	return result.value, result.has_legacy_octal
}

struct EscapeResult {
mut:
	value             Utf16String
	has_legacy_octal  bool
	failed            bool
	malformed_hex     bool
	malformed_unicode bool
}

// Unified escape sequence processor for both string and template literals.
fn process_escape_sequences_impl(input []u16, mode EscapeMode) EscapeResult {
	mut first_special := input.len
	for index, code_unit in input {
		if code_unit == ch(`\\`) || code_unit == ch(`\r`) {
			first_special = index
			break
		}
	}
	if first_special == input.len {
		return EscapeResult{
			value: Utf16String.from_slice(input)
		}
	}

	mut result := []u16{cap: input.len}
	result << input[..first_special]
	mut has_legacy_octal := false
	mut malformed_hex := false
	mut malformed_unicode := false
	mut i := first_special

	n_ch := ch(`n`)
	r_ch := ch(`r`)
	t_ch := ch(`t`)
	b_ch := ch(`b`)
	f_ch := ch(`f`)
	v_ch := ch(`v`)
	zero := ch(`0`)
	one := ch(`1`)
	seven := ch(`7`)
	eight := ch(`8`)
	nine := ch(`9`)
	x_ch := ch(`x`)
	u_ch := ch(`u`)
	lf := ch(`\n`)
	cr := ch(`\r`)
	ls := u16(0x2028)
	ps := u16(0x2029)

	for i < input.len {
		if input[i] == u16(`\\`) && i + 1 < input.len {
			i++
			c := input[i]
			if c == n_ch {
				result << ch(`\n`)
			} else if c == r_ch {
				result << ch(`\r`)
			} else if c == t_ch {
				result << ch(`\t`)
			} else if c == b_ch {
				result << u16(8)
			} else if c == f_ch {
				result << u16(12)
			} else if c == v_ch {
				result << u16(11)
			} else if c == zero {
				if mode == .tagged_template {
					if i + 1 < input.len && (is_octal_char(input[i + 1])
						|| input[i + 1] == eight || input[i + 1] == nine) {
						return EscapeResult{
							value:  Utf16String.from_units(result)
							failed: true
						}
					}
					result << u16(0)
				} else if i + 1 < input.len && is_octal_char(input[i + 1]) {
					has_legacy_octal = true
					val, consumed := parse_octal_escape(input, i)
					result << val
					i += consumed
				} else if i + 1 < input.len && (input[i + 1] == eight || input[i + 1] == nine) {
					has_legacy_octal = true
					result << u16(0)
				} else {
					result << u16(0)
				}
			} else if c >= one && c <= seven {
				if mode == .tagged_template {
					return EscapeResult{
						value:  Utf16String.from_units(result)
						failed: true
					}
				}
				has_legacy_octal = true
				val, consumed := parse_octal_escape(input, i)
				result << val
				i += consumed
			} else if c == eight || c == nine {
				if mode == .tagged_template {
					return EscapeResult{
						value:  Utf16String.from_units(result)
						failed: true
					}
				}
				has_legacy_octal = true
				result << input[i]
			} else if c == x_ch {
				if advance, hex_ch := parse_hex_escape(input, i) {
					result << hex_ch
					i += advance
				} else if mode == .tagged_template {
					return EscapeResult{
						value:  Utf16String.from_units(result)
						failed: true
					}
				} else {
					malformed_hex = true
					result << input[i]
				}
			} else if c == u_ch {
				if advance, code_point := parse_unicode_escape(input, i) {
					push_code_point(mut result, code_point)
					i += advance
				} else if mode == .tagged_template {
					return EscapeResult{
						value:  Utf16String.from_units(result)
						failed: true
					}
				} else {
					malformed_unicode = true
					result << input[i]
				}
			} else if c == lf {
				// line continuation
			} else if c == cr {
				if i + 1 < input.len && input[i + 1] == lf {
					i++
				}
			} else if c == ls || c == ps {
				// skip LS/PS
			} else {
				result << c
			}
		} else if input[i] == ch(`\r`) {
			// Normalize \r\n and bare \r to \n per spec (12.9.6).
			result << ch(`\n`)
			if i + 1 < input.len && input[i + 1] == ch(`\n`) {
				i++
			}
		} else {
			result << input[i]
		}
		i++
	}
	return EscapeResult{
		value:             Utf16String.from_units(result)
		has_legacy_octal:  has_legacy_octal
		malformed_hex:     malformed_hex
		malformed_unicode: malformed_unicode
	}
}

// The opening parenthesis has been consumed. Reject prefixes that cannot
// enter the formal parameter grammar before opening a speculative scope.
fn (mut p Parser) can_start_parenthesized_arrow_parameters() bool {
	kind := p.current_token_type()
	if kind == .paren_close {
		next := p.next_token()
		return next.token_type == .arrow && !next.trivia_has_line_terminator
	}
	if kind in [.curly_open, .bracket_open, .triple_dot] {
		return true
	}
	if p.match_identifier() || kind in [.await_kw, .yield_kw] {
		return p.next_token().token_type in [.equals, .comma, .paren_close]
	}
	return false
}

// Try to parse an arrow function expression. Returns none on failure.
fn (mut p Parser) try_parse_arrow_function_expression(expect_parens bool, is_async bool, forbidden ForbiddenTokens) ?Expression {
	return p.try_parse_arrow_function_expression_impl(expect_parens, is_async, p.position(),
		forbidden)
}

fn (mut p Parser) try_parse_arrow_function_expression_impl(expect_parens bool, is_async bool, source_start_override Position, forbidden ForbiddenTokens) ?Expression {
	start := source_start_override

	if expect_parens && !is_async && !p.can_start_parenthesized_arrow_parameters() {
		return none
	}

	if !expect_parens && !is_async {
		if !p.match_identifier() && !p.match_token(.await_kw) && !p.match_token(.yield_kw) {
			return none
		}
		next := p.next_token()
		if next.token_type != .arrow || next.trivia_has_line_terminator {
			return none
		}
	}

	saved_pattern_bound_names := p.pattern_bound_names.clone()
	p.pattern_bound_names = []BoundName{}

	p.save_state()

	saved_formal_parameter_ctx := p.flags.in_formal_parameter_context
	p.flags.in_formal_parameter_context = false

	if is_async {
		p.consume() // consume 'async'
		if p.current_token.trivia_has_line_terminator {
			p.pattern_bound_names = saved_pattern_bound_names
			p.load_state()
			return none
		}
		if expect_parens {
			p.consume_token(.paren_open)
			if !p.can_start_parenthesized_arrow_parameters() {
				p.pattern_bound_names = saved_pattern_bound_names
				p.load_state()
				return none
			}
		}
	}

	// Open function scope before parsing parameters.
	p.scope_collector.open_function_scope(none)
	p.scope_collector.set_is_arrow_function()

	saved_await := p.flags.await_expression_is_valid
	saved_static_init := p.flags.in_class_static_init_block
	if is_async {
		p.flags.await_expression_is_valid = true
	}

	mut parsed := ParsedParameters{}

	if expect_parens {
		previous_errors := p.errors.len
		parsed = p.parse_formal_parameters_impl(true)
		if p.errors.len > previous_errors {
			p.pattern_bound_names = saved_pattern_bound_names
			p.load_state()
			return none
		}
		if !p.match_token(.paren_close) {
			p.pattern_bound_names = saved_pattern_bound_names
			p.load_state()
			return none
		}
		p.consume() // consume ')'
	} else if p.match_identifier() || p.match_token(.await_kw) {
		param_token := p.consume()
		name := p.names.intern(p.token_value(param_token))
		if name.key == 'await'
			&& (is_async || p.program_type == .module || p.flags.in_class_static_init_block) {
			p.syntax_error("'await' is a reserved identifier in async functions")
		}
		binding := p.make_interned_identifier(start, name)
		parsed = ParsedParameters{
			parameters:      [
				FunctionParameter{
					binding: IdentifierBinding{
						identifier: binding
					}
				},
			]
			function_length: 1
			parameter_info:  [
				ParamInfo{
					name:       name
					identifier: binding
				},
			]
			is_simple:       true
		}
	} else {
		p.flags.await_expression_is_valid = saved_await
		p.pattern_bound_names = saved_pattern_bound_names
		p.load_state()
		return none
	}

	// Restore await flag during arrow-check.
	p.flags.await_expression_is_valid = saved_await

	// [no LineTerminator here] before `=>`
	if !p.match_token(.arrow) || p.current_token.trivia_has_line_terminator {
		p.pattern_bound_names = saved_pattern_bound_names
		p.load_state()
		return none
	}
	p.consume() // consume =>

	p.discard_saved_state()

	parameters := parsed.parameters
	function_length := parsed.function_length
	parameter_info := parsed.parameter_info
	is_simple := parsed.is_simple

	// Arrow functions always reject duplicate parameter names.
	p.check_arrow_duplicate_parameters(parameter_info)

	p.scope_collector.set_function_parameters(parameters, parameter_info)

	fn_kind := if is_async { FunctionKind.async_kind } else { FunctionKind.normal }
	src_start := source_start_override.offset

	// Set context flags for the arrow body.
	saved_await_body := p.flags.await_expression_is_valid
	p.flags.await_expression_is_valid = is_async
	p.flags.in_class_static_init_block = false

	if p.match_token(.curly_open) {
		body, has_use_strict, insights := p.parse_function_body(is_async, false, is_simple)

		p.scope_collector.close_scope()
		p.pattern_bound_names = saved_pattern_bound_names

		if has_use_strict || fn_kind != .normal {
			p.check_parameters_post_body(parameter_info, has_use_strict, fn_kind)
		}

		p.flags.await_expression_is_valid = saved_await_body
		p.flags.in_class_static_init_block = saved_static_init
		p.flags.in_formal_parameter_context = saved_formal_parameter_ctx
		function_id := p.function_table.insert(JsFunctionData{
			source_text_start: src_start
			source_text_end:   p.source_text_end_offset()
			body:              body
			parameters:        parameters
			function_length:   function_length
			kind:              fn_kind
			is_strict_mode:    p.flags.strict_mode || has_use_strict
			is_arrow_function: true
			parsing_insights:  insights
		})
		return p.expression(start, ExpressionKind{
			tag:         .function_expr
			function_id: function_id
		})
	} else {
		// C++ uses rule_start (function start) for ReturnStatement and FunctionBody.
		expression := p.parse_expression(precedence_assignment, .right, forbidden)
		return_statement := Statement.new(p.range_from(start), StatementKind{
			tag:        .return_stmt
			expression_: &expression
		})
		scope := ScopeData.shared_with_children([return_statement])
		p.scope_collector.set_scope_node(scope)
		body := Statement.new(p.range_from(start), StatementKind{
			tag:            .function_body
			scope_payload:          scope
			in_strict_mode: p.flags.strict_mode
		})

		insights := FunctionParsingInsights{
			contains_direct_call_to_eval: p.scope_collector.contains_direct_call_to_eval()
			uses_this_from_environment:   p.scope_collector.uses_this_from_environment()
		}

		p.scope_collector.close_scope()
		p.pattern_bound_names = saved_pattern_bound_names

		p.flags.await_expression_is_valid = saved_await_body
		p.flags.in_class_static_init_block = saved_static_init
		p.flags.in_formal_parameter_context = saved_formal_parameter_ctx
		function_id := p.function_table.insert(JsFunctionData{
			source_text_start: src_start
			source_text_end:   p.source_text_end_offset()
			body:              body
			parameters:        parameters
			function_length:   function_length
			kind:              fn_kind
			is_strict_mode:    p.flags.strict_mode
			is_arrow_function: true
			parsing_insights:  insights
		})
		return p.expression(start, ExpressionKind{
			tag:         .function_expr
			function_id: function_id
		})
	}
}

fn (mut p Parser) parse_method_definition(is_async bool, is_generator bool, method_kind MethodKind, function_start Position) Expression {
	start := function_start

	saved_might_need_arguments := p.flags.function_might_need_arguments_object
	p.flags.function_might_need_arguments_object = false

	fn_kind := FunctionKind.from_async_generator(is_async, is_generator)

	// Open function scope for method.
	p.scope_collector.open_function_scope(none)

	in_generator_before := p.flags.in_generator_function_context
	await_before := p.flags.await_expression_is_valid
	saved_static_init := p.flags.in_class_static_init_block
	saved_field_init := p.flags.in_class_field_initializer
	saved_new_target := p.flags.new_target_is_valid
	saved_allow_super_call := p.flags.allow_super_constructor_call
	saved_allow_super_lookup := p.flags.allow_super_property_lookup
	p.flags.in_generator_function_context = is_generator
	p.flags.await_expression_is_valid = is_async
	p.flags.in_class_static_init_block = false
	p.flags.in_class_field_initializer = false
	p.flags.new_target_is_valid = true
	p.flags.allow_super_constructor_call = method_kind == .constructor && p.class_has_super_class
	p.flags.allow_super_property_lookup = true

	saved_pattern_bound_names := p.pattern_bound_names.clone()
	p.pattern_bound_names = []BoundName{}

	parsed := p.parse_formal_parameters()
	p.check_unique_formal_parameters(parsed.parameter_info)

	p.scope_collector.set_function_parameters(parsed.parameters, parsed.parameter_info)

	if method_kind == .getter && parsed.parameters.len > 0 {
		p.syntax_error('Getter function must have no arguments')
	}
	if method_kind == .setter && (parsed.parameters.len != 1
		|| (parsed.parameters.len > 0 && parsed.parameters[0].is_rest)) {
		p.syntax_error('Setter function must have one argument')
	}

	p.flags.in_generator_function_context = in_generator_before
	p.flags.await_expression_is_valid = await_before

	body, has_use_strict, mut insights := p.parse_function_body(is_async, is_generator,
		parsed.is_simple)
	p.flags.allow_super_constructor_call = saved_allow_super_call
	p.flags.allow_super_property_lookup = saved_allow_super_lookup

	p.scope_collector.close_scope()
	p.pattern_bound_names = saved_pattern_bound_names

	p.flags.in_class_static_init_block = saved_static_init
	p.flags.in_class_field_initializer = saved_field_init
	p.flags.new_target_is_valid = saved_new_target

	parameters_are_strict := p.flags.strict_mode || has_use_strict
	if parameters_are_strict || fn_kind != .normal {
		p.check_parameters_post_body(parsed.parameter_info, parameters_are_strict, fn_kind)
	}

	insights.might_need_arguments_object = p.flags.function_might_need_arguments_object
	p.flags.function_might_need_arguments_object = saved_might_need_arguments

	// All constructors use this. Keep the body's own capture information.
	if method_kind == .constructor {
		insights.uses_this = true
	}

	function_id := p.function_table.insert(JsFunctionData{
		source_text_start: function_start.offset
		source_text_end:   p.source_text_end_offset()
		body:              body
		parameters:        parsed.parameters
		function_length:   parsed.function_length
		kind:              fn_kind
		is_strict_mode:    p.flags.strict_mode || has_use_strict
		parsing_insights:  insights
	})
	return p.expression(start, ExpressionKind{
		tag:         .function_expr
		function_id: function_id
	})
}

// === Helper functions ===

fn hex_digit(c u16) ?u16 {
	if c >= 0x30 && c <= 0x39 {
		return c - 0x30
	}
	if c >= 0x41 && c <= 0x46 {
		return c - 0x41 + 10
	}
	if c >= 0x61 && c <= 0x66 {
		return c - 0x61 + 10
	}
	return none
}

fn is_octal_char(c u16) bool {
	return c >= ch(`0`) && c <= ch(`7`)
}

fn parse_octal_escape(inner []u16, i int) (u16, int) {
	first := u32(inner[i] - ch(`0`))
	mut value := first
	mut consumed := 0

	if i + 1 < inner.len && is_octal_char(inner[i + 1]) {
		value = value * 8 + u32(inner[i + 1] - ch(`0`))
		consumed = 1

		if i + 2 < inner.len && is_octal_char(inner[i + 2]) && first <= 3 {
			value = value * 8 + u32(inner[i + 2] - ch(`0`))
			consumed = 2
		}
	}
	return u16(value), consumed
}

fn parse_hex_escape(raw []u16, i int) ?(int, u16) {
	if i + 2 >= raw.len {
		return none
	}
	high := hex_digit(raw[i + 1]) or { return none }
	low := hex_digit(raw[i + 2]) or { return none }
	return 2, high * 16 + low
}

fn parse_unicode_escape(raw []u16, i int) ?(int, u32) {
	if i + 1 >= raw.len {
		return none
	}
	if raw[i + 1] == ch(`{`) {
		mut j := i + 2
		mut value := u32(0)
		mut digits := 0
		for j < raw.len && raw[j] != ch(`}`) {
			d := hex_digit(raw[j]) or { return none }
			value = value * 16 + u32(d)
			if value > 0x10FFFF {
				return none
			}
			digits++
			j++
		}
		if j >= raw.len || digits == 0 {
			return none
		}
		return j - i, value
	} else {
		if i + 4 >= raw.len {
			return none
		}
		d0 := u32(hex_digit(raw[i + 1]) or { return none })
		d1 := u32(hex_digit(raw[i + 2]) or { return none })
		d2 := u32(hex_digit(raw[i + 3]) or { return none })
		d3 := u32(hex_digit(raw[i + 4]) or { return none })
		return 4, (d0 << 12) | (d1 << 8) | (d2 << 4) | d3
	}
}

fn push_code_point(mut result []u16, code_point u32) {
	if code_point > 0xFFFF {
		adjusted := code_point - 0x10000
		result << u16(0xD800 | ((adjusted >> 10) & 0x3FF))
		result << u16(0xDC00 | (adjusted & 0x3FF))
	} else {
		result << u16(code_point)
	}
}

fn raw_template_value(raw []u16) Utf16String {
	mut result := []u16{cap: raw.len}
	mut i := 0
	for i < raw.len {
		if raw[i] == ch(`\r`) {
			result << ch(`\n`)
			if i + 1 < raw.len && raw[i + 1] == ch(`\n`) {
				i++
			}
		} else {
			result << raw[i]
		}
		i++
	}
	return Utf16String.from_units(result)
}

fn token_to_binary_op(tt TokenType) BinaryOp {
	return match tt {
		.plus { .addition }
		.minus { .subtraction }
		.asterisk { .multiplication }
		.slash { .division }
		.percent { .modulo }
		.double_asterisk { .exponentiation }
		.equals_equals_equals { .strictly_equals }
		.exclamation_mark_equals_equals { .strictly_inequals }
		.equals_equals { .loosely_equals }
		.exclamation_mark_equals { .loosely_inequals }
		.greater_than { .greater_than }
		.greater_than_equals { .greater_than_equals }
		.less_than { .less_than }
		.less_than_equals { .less_than_equals }
		.ampersand { .bitwise_and }
		.pipe { .bitwise_or }
		.caret { .bitwise_xor }
		.shift_left { .left_shift }
		.shift_right { .right_shift }
		.unsigned_shift_right { .unsigned_right_shift }
		.in_kw { .in_op }
		.instanceof_kw { .instance_of }
		else { .addition }
	}
}

fn token_to_assignment_op(tt TokenType) AssignmentOp {
	return match tt {
		.equals { .assignment }
		.plus_equals { .addition_assignment }
		.minus_equals { .subtraction_assignment }
		.asterisk_equals { .multiplication_assignment }
		.slash_equals { .division_assignment }
		.percent_equals { .modulo_assignment }
		.double_asterisk_equals { .exponentiation_assignment }
		.ampersand_equals { .bitwise_and_assignment }
		.pipe_equals { .bitwise_or_assignment }
		.caret_equals { .bitwise_xor_assignment }
		.shift_left_equals { .left_shift_assignment }
		.shift_right_equals { .right_shift_assignment }
		.unsigned_shift_right_equals { .unsigned_right_shift_assignment }
		.double_ampersand_equals { .and_assignment }
		.double_pipe_equals { .or_assignment }
		.double_question_mark_equals { .nullish_assignment }
		else { .assignment }
	}
}

fn parse_numeric_value(value []u16) f64 {
	// Up to 15 decimal digits fit exactly in a Number. Handle them directly
	// while leaving leading-zero spellings to the radix and legacy-octal logic.
	if value.len > 0 && value.len <= 15 && (value.len == 1 || value[0] != u16(`0`)) {
		mut integer := u64(0)
		mut digits := 0
		for unit in value {
			if unit < u16(`0`) || unit > u16(`9`) { break }
			integer = integer * 10 + u64(unit - u16(`0`))
			digits++
		}
		if digits == value.len { return f64(integer) }
	}
	// Filter underscores and convert to ASCII string.
	mut buf := []u8{cap: value.len}
	for c in value {
		if c != u16(`_`) {
			buf << u8(c)
		}
	}
	s := buf.bytestr()

	if s.starts_with('0x') || s.starts_with('0X') {
		return parse_integer_with_radix(s[2..], 16)
	} else if s.starts_with('0o') || s.starts_with('0O') {
		return parse_integer_with_radix(s[2..], 8)
	} else if s.starts_with('0b') || s.starts_with('0B') {
		return parse_integer_with_radix(s[2..], 2)
	} else if s.len > 1 && s[0] == `0` && s[1] >= `0` && s[1] <= `9` {
		digits := s[1..]
		mut all_octal := true
		for b in digits.bytes() {
			if b < `0` || b > `7` {
				all_octal = false
				break
			}
		}
		if all_octal {
			return parse_integer_with_radix(digits, 8)
		}
		return s.f64()
	} else {
		return s.f64()
	}
}

fn parse_integer_with_radix(digits string, radix u32) f64 {
	// Keep the significant bits and a sticky remainder, then round once.
	// Accumulating in f64 rounds each step of a long non-decimal literal.
	bits_per_digit := match radix {
		2 { 1 }
		8 { 3 }
		16 { 4 }
		else { panic('unexpected numeric literal radix') }
	}
	return power_of_two_radix_digits_to_f64(digits.bytes().map(u16(it)), int(radix), bits_per_digit)
}
