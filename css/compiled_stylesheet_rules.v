module css

import platform
import strings

// The converted rule tree of a compiled stylesheet. A later parse of the same
// text builds its CSSOM rules from these records instead of tokenizing and
// converting the sheet. Style rules keep their selector graphs and declaration
// sources from the file. At-rules keep the text their converter reads:
// grouping rules convert only their prelude, and other at-rules convert their
// own source, which the first parse checks against its rule.
//
// Texts that need tokens (sources, keyframe keys and other preludes) are
// joined into the header's token text, which a replay tokenizes once and
// hands out in record order; each record knows how many component values
// are its own.
enum CompiledRuleKind as u8 {
	style
	// Declarations directly inside a style rule, deferred like its own.
	nested_declarations
	// Declarations inside a grouping rule, which converts them eagerly.
	group_declarations
	media
	supports
	// @layer blocks, @container and @scope: a prelude and child rules.
	prelude
	// Any other at-rule, converted from its source.
	source
	// @keyframes: a name and its keyframes, each a key prelude with eager
	// declarations.
	keyframes
	keyframe
}

struct CompiledRule {
	kind             u8
	nested           u8
	declaration_kind u8
	has_children     u8
	name             string
	text             string
	selectors        &Selector = unsafe { nil }
	selector_count   u64
	sources          &DeferredPropertySource = unsafe { nil }
	source_count     u64
	children         &CompiledRule = unsafe { nil }
	child_count      u64
	value_count      u64
}

// What the first parse records of an at-rule, a keyframe or eager
// declarations. The raw syntax stays alive until the capture after
// conversion, which alone reads it.
struct CompiledRuleNote {
	kind             CompiledRuleKind
	nested           ParserNested
	declaration_kind NestedDeclarationRuleKind
	name             string
	at_rule          AtRule
	prelude          []ComponentValue
	declarations     []Declaration
}

// The text a replay reads: as each converter serializes it, or the source.
fn (note &CompiledRuleNote) text() string {
	return match note.kind {
		.media { parser_component_values_to_string(note.at_rule.prelude) }
		.supports { ParserTokenStream.from_values(note.at_rule.prelude).dump_string() }
		.prelude { parser_component_values_original_text(note.at_rule.prelude) }
		.source { compiled_rule_source_text(Rule(note.at_rule)) }
		.keyframe { parser_component_values_original_text(note.prelude) }
		else { '' }
	}
}

struct CompiledRuleInput {
mut:
	kind             CompiledRuleKind
	nested           ParserNested
	declaration_kind NestedDeclarationRuleKind
	name             string
	text             string
	selectors        []Selector
	sources          []DeferredPropertySource
	has_children     bool
	children         []CompiledRuleInput
	value_count      int
}

// Separates two texts in the token text: one whitespace token that keeps
// adjacent texts from forming one token.
const compiled_token_text_separator = '/**/'

fn (kind CompiledRuleKind) has_token_text() bool {
	return kind in [.prelude, .source, .keyframe]
}

// Token texts in the order a replay takes them: a grouping rule's prelude
// after its children, which convert first.
fn compiled_token_texts(rules []CompiledRuleInput, mut texts []string) {
	for rule in rules {
		compiled_token_texts(rule.children, mut texts)
		if rule.kind.has_token_text() { texts << rule.text }
	}
}

fn compiled_tokens(text string) []ComponentValue {
	return ParserTokenStream.from_source(text, 'utf-8').values
}

// The joined text, when tokenizing it gives each record exactly the values
// of its own text. Sets each record's value count.
fn compiled_token_text(mut rules []CompiledRuleInput) ?string {
	mut texts := []string{}
	compiled_token_texts(rules, mut texts)
	if texts.len == 0 { return '' }
	joined := texts.join(compiled_token_text_separator)
	scratch := platform.begin_thread_scratch('compiled stylesheet token text check')
	defer { scratch.finish() }
	values := compiled_tokens(joined)
	mut counts := []int{cap: texts.len}
	mut cursor := 0
	for index, text in texts {
		count := compiled_tokens(text).len
		counts << count
		if cursor + count > values.len
			|| parser_component_values_original_text(values[cursor..cursor + count]) != text {
			return none
		}
		cursor += count
		if index + 1 < texts.len {
			if cursor >= values.len || !values[cursor].is(.whitespace)
				|| values[cursor].original_source_text() != compiled_token_text_separator {
				return none
			}
			cursor++
		}
	}
	if cursor != values.len { return none }
	compiled_set_value_counts(mut rules, counts, 0)
	return joined
}

// In the order of compiled_token_texts, from counts[first]; returns the next.
fn compiled_set_value_counts(mut rules []CompiledRuleInput, counts []int, first int) int {
	mut next := first
	for mut rule in rules {
		next = compiled_set_value_counts(mut rule.children, counts, next)
		if rule.kind.has_token_text() {
			rule.value_count = counts[next]
			next++
		}
	}
	return next
}

// Rules that a replay builds without converting their source.
const compiled_structural_rule_types = [CSSRuleType.style, .media, .supports, .layer_block, .container_rule, .scope,
	.keyframes]

fn (sheet &CompiledStylesheet) collecting_rules() bool {
	return sheet.header == unsafe { nil } && !sheet.rules_done
}

// Conversion

fn (mut parser RuleSelectorParser) note_compiled_rule(rule Rule, converted &CSSRule, nested ParserNested,
	declaration_rule_kind NestedDeclarationRuleKind) {
	mut compiled := parser.compiled_stylesheet
	if !compiled.collecting_rules() { return }
	if rule is AtRule {
		kind := match converted.type_ {
			.media { CompiledRuleKind.media }
			.supports { CompiledRuleKind.supports }
			.layer_block, .container_rule, .scope { CompiledRuleKind.prelude }
			.keyframes { CompiledRuleKind.keyframes }
			else { CompiledRuleKind.source }
		}
		compiled.notes[voidptr(converted)] = CompiledRuleNote{
			kind:             kind
			nested:           nested
			declaration_kind: declaration_rule_kind
			name:             if kind == .keyframes { converted.keyframes_name() } else { '' }
			at_rule:          rule
		}
	}
}

// Deferred declarations keep their sources in the rule; eager ones are
// recorded here.
fn (mut parser RuleSelectorParser) note_compiled_declarations(rule &CSSRule, declarations []Declaration) {
	mut compiled := parser.compiled_stylesheet
	if !compiled.collecting_rules() || compiled_rule_deferred_input(rule) != unsafe { nil } { return }
	compiled.notes[voidptr(rule)] = CompiledRuleNote{
		declarations: declarations
	}
}

fn (mut parser RuleSelectorParser) note_compiled_keyframe(rule &CSSRule, prelude []ComponentValue, declarations []Declaration) {
	mut compiled := parser.compiled_stylesheet
	if !compiled.collecting_rules() { return }
	compiled.notes[voidptr(rule)] = CompiledRuleNote{
		kind:         .keyframe
		prelude:      prelude
		declarations: declarations
	}
}

fn compiled_rule_deferred_input(rule &CSSRule) &DeferredStyleDeclaration {
	if rule.deferred_declaration_ != unsafe { nil } { return rule.deferred_declaration_ }
	if declaration := rule.declaration_ {
		if deferred := declaration.deferred_declarations_ { return deferred }
	}
	return unsafe { platform.null_reference[DeferredStyleDeclaration]() }
}

// The source of a raw rule, which parses to the same rule.
fn compiled_rule_source_text(rule Rule) string {
	mut builder := strings.new_builder(256)
	write_compiled_rule_source(mut builder, rule)
	return builder.str()
}

fn write_compiled_rule_source(mut builder strings.Builder, rule Rule) {
	match rule {
		AtRule {
			builder.write_u8(`@`)
			builder.write_string(rule.name)
			builder.write_string(parser_component_values_original_text(rule.prelude))
			if !rule.is_block_rule {
				builder.write_u8(`;`)
				return
			}
			builder.write_u8(`{`)
			write_compiled_rule_children(mut builder, rule.child_rules_and_lists_of_declarations)
			builder.write_u8(`}`)
		}
		QualifiedRule {
			builder.write_string(parser_component_values_original_text(rule.prelude))
			builder.write_u8(`{`)
			write_compiled_declarations(mut builder, rule.declarations)
			write_compiled_rule_children(mut builder, rule.child_rules)
			builder.write_u8(`}`)
		}
	}
}

fn write_compiled_rule_children(mut builder strings.Builder, children []RuleOrListOfDeclarations) {
	for child in children {
		match child {
			RuleNode { write_compiled_rule_source(mut builder, child.rule) }
			DeclarationList { write_compiled_declarations(mut builder, child.declarations) }
		}
	}
}

fn write_compiled_declarations(mut builder strings.Builder, declarations []Declaration) {
	for declaration in declarations {
		builder.write_string(declaration.name)
		builder.write_u8(`:`)
		builder.write_string(parser_component_values_original_text(declaration.value))
		if declaration.important == .yes { builder.write_string('!important') }
		builder.write_u8(`;`)
	}
}

// After converting the whole sheet: describe its rules for the file. A rule
// that cannot be described leaves the file without a rule tree.
fn (mut parser RuleSelectorParser) capture_compiled_rules(rules []&CSSRule, syntax_id u64) {
	mut compiled := parser.compiled_stylesheet
	if compiled == unsafe { nil } || !compiled.collecting_rules() { return }
	compiled.rules_done = true
	compiled.syntax_id = syntax_id
	defer { compiled.notes = map[voidptr]CompiledRuleNote{} }
	// Namespace prefixes change how later selectors parse.
	if parser.declared_namespaces.len > 0 { return }
	// Converting every rule from its source saves nothing.
	if !rules.any(it.type_ in compiled_structural_rule_types) { return }
	// Checking a rule's source converts it again; that must not be recorded.
	parser.compiled_stylesheet = unsafe { nil }
	defer { parser.compiled_stylesheet = compiled }
	mut context := []RuleContext{}
	mut captured := parser.capture_compiled_rule_list(compiled, rules, false, mut context) or { return }
	compiled.token_text = compiled_token_text(mut captured) or { return }
	compiled.rules = captured
	compiled.has_rules = true
}

fn (mut parser RuleSelectorParser) capture_compiled_rule_list(compiled &CompiledStylesheet, rules []&CSSRule,
	in_style bool, mut context []RuleContext) ?[]CompiledRuleInput {
	mut result := []CompiledRuleInput{cap: rules.len}
	for rule in rules {
		result << parser.capture_compiled_rule(compiled, rule, in_style, mut context) or {
			if compiled_stylesheet_diagnostics {
				eprintln('VOX_CSS_CACHE no rule tree: ${rule.type_} ${rule.css_text()}')
			}
			return none
		}
	}
	return result
}

fn compiled_captured_sources(compiled &CompiledStylesheet, rule &CSSRule) ?[]DeferredPropertySource {
	deferred := compiled_rule_deferred_input(rule)
	if deferred != unsafe { nil } {
		if deferred.declarations.len > 0 { return none }
		return deferred.source_declarations
	}
	note := compiled.notes[voidptr(rule)] or { return none }
	return deferred_property_sources(note.declarations)
}

fn (mut parser RuleSelectorParser) capture_compiled_rule(compiled &CompiledStylesheet, rule &CSSRule,
	in_style bool, mut context []RuleContext) ?CompiledRuleInput {
	match rule.type_ {
		.style {
			mut input := CompiledRuleInput{
				kind:      .style
				selectors: rule.selectors.selectors
				sources:   compiled_captured_sources(compiled, rule)?
			}
			if children := rule.rules {
				if children.rules.len > 0 {
					context << RuleContext.style
					captured := parser.capture_compiled_rule_list(compiled, children.rules, true, mut context)
					context.delete_last()
					input.children = captured?
					input.has_children = true
				}
			}
			return input
		}
		.nested_declarations {
			return CompiledRuleInput{
				kind:    if in_style { CompiledRuleKind.nested_declarations } else { CompiledRuleKind.group_declarations }
				sources: compiled_captured_sources(compiled, rule)?
			}
		}
		else {
			note := compiled.notes[voidptr(rule)] or { return none }
			if note.kind in [.style, .nested_declarations, .group_declarations, .keyframe] { return none }
			mut input := CompiledRuleInput{
				kind:             note.kind
				nested:           note.nested
				declaration_kind: note.declaration_kind
				name:             if note.kind == .keyframes { note.name } else { note.at_rule.name.clone() }
				text:             note.text()
			}
			if note.kind == .source {
				scratch := platform.begin_thread_scratch('compiled stylesheet rule check')
				values := compiled_tokens(input.text)
				scratch.leave()
				defer { scratch.finish() }
				replayed := parser.replay_compiled_source(values, note.nested, note.declaration_kind, context) or {
					return none
				}
				if replayed.type_ != rule.type_ || replayed.css_text() != rule.css_text() { return none }
				return input
			}
			if note.kind == .keyframes {
				keyframes := rule.rules or { return none }
				mut replayed := []&CSSRule{cap: keyframes.rules.len}
				for keyframe in keyframes.rules {
					child := compiled.notes[voidptr(keyframe)] or { return none }
					if child.kind != .keyframe { return none }
					captured := CompiledRuleInput{
						kind:    .keyframe
						text:    child.text()
						sources: deferred_property_sources(child.declarations)
					}
					input.children << captured
					replayed << parser.compiled_keyframe(compiled_tokens(captured.text), captured.sources)
				}
				input.has_children = true
				if CSSRule.create_keyframes(note.name, CSSRuleList.from_converted_rules(replayed)).css_text() != rule.css_text() {
					return none
				}
				return input
			}
			children := rule.rules or { return none }
			context << rule_context_type_for_at_rule_local(input.name)
			captured := parser.capture_compiled_rule_list(compiled, children.rules, false, mut context)
			context.delete_last()
			input.children = captured?
			input.has_children = true
			return input
		}
	}
}

// Writing

fn (mut w CompiledStylesheetWriter) rules(rules []CompiledRuleInput) u64 {
	address := w.reserve(rules.len * int(sizeof(CompiledRule)))
	for index, rule in rules {
		mut selectors := u64(0)
		if rule.selectors.len > 0 {
			selectors = w.reserve(rule.selectors.len * int(sizeof(Selector)))
			for n, selector in rule.selectors {
				written := w.selector(selector)
				w.store(selectors + u64(n) * u64(sizeof(Selector)), &written, int(sizeof(Selector)))
			}
		}
		sources := w.sources(rule.sources, compiled_sources_hash(rule.sources))
		children := if rule.children.len > 0 { w.rules(rule.children) } else { u64(0) }
		record := CompiledRule{
			kind:             u8(rule.kind)
			nested:           u8(rule.nested)
			declaration_kind: u8(rule.declaration_kind)
			has_children:     if rule.has_children { u8(1) } else { u8(0) }
			name:             w.text(rule.name)
			text:             w.text(if rule.kind.has_token_text() { '' } else { rule.text })
			selectors:        unsafe { &Selector(voidptr(selectors)) }
			selector_count:   u64(rule.selectors.len)
			sources:          unsafe { &DeferredPropertySource(voidptr(sources)) }
			source_count:     u64(rule.sources.len)
			children:         unsafe { &CompiledRule(voidptr(children)) }
			child_count:      u64(rule.children.len)
			value_count:      u64(rule.value_count)
		}
		w.store(address + u64(index) * u64(sizeof(CompiledRule)), &record, int(sizeof(CompiledRule)))
	}
	return address
}

// Replay

// The sheet's rules from its file, or none when a record no longer converts.
fn (mut parser RuleSelectorParser) replay_compiled_stylesheet(header &CompiledStylesheetHeader) ?[]&CSSRule {
	// Conversion owns what it keeps of the tokens, as with a parsed sheet.
	scratch := platform.begin_thread_scratch('compiled stylesheet tokens')
	parser.compiled_values = if header.token_text.len > 0 { compiled_tokens(header.token_text) } else { []ComponentValue{} }
	parser.compiled_value_index = 0
	scratch.leave()
	defer {
		parser.compiled_values = []ComponentValue{}
		scratch.finish()
	}
	mut context := []RuleContext{}
	mut rules := []&CSSRule{cap: int(header.rule_count)}
	for index in 0 .. int(header.rule_count) {
		platform.cooperative_work_checkpoint()
		rules << parser.replay_compiled_rule(unsafe { &header.rules[index] }, mut context)?
	}
	return rules
}

fn (mut parser RuleSelectorParser) replay_compiled_children(record &CompiledRule, parent RuleContext,
	mut context []RuleContext) ?&CSSRuleList {
	context << parent
	mut rules := []&CSSRule{cap: int(record.child_count)}
	for index in 0 .. int(record.child_count) {
		rule := parser.replay_compiled_rule(unsafe { &record.children[index] }, mut context) or {
			context.delete_last()
			return none
		}
		rules << rule
	}
	context.delete_last()
	return CSSRuleList.from_converted_rules(rules)
}

// The next record's component values in the token text.
fn (mut parser RuleSelectorParser) next_compiled_values(record &CompiledRule) ?[]ComponentValue {
	start := parser.compiled_value_index
	end := start + int(record.value_count)
	if end > parser.compiled_values.len { return none }
	parser.compiled_value_index = end + 1 // and the separator
	return parser.compiled_values[start..end]
}

fn (record &CompiledRule) mapped_sources() []DeferredPropertySource {
	mut sources := []DeferredPropertySource{}
	point_array_at(mut sources, u64(voidptr(record.sources)), int(record.source_count))
	return sources
}

// Like declaration_for_style_rule.
fn (mut parser RuleSelectorParser) compiled_declaration_input(record &CompiledRule) RuleDeclarationInput {
	if !parser.defer_style_declarations || record.source_count == 0 {
		return RuleDeclarationInput{properties: parser.compiled_style_properties(record.mapped_sources())}
	}
	return RuleDeclarationInput{
		deferred: &DeferredStyleDeclaration{
			source_declarations: record.mapped_sources()
			params:              parser.deferred_style_params()
		}
	}
}

// Like convert_to_style_declaration.
fn (mut parser RuleSelectorParser) compiled_style_properties(sources []DeferredPropertySource) &CSSStyleProperties {
	if sources.len == 0 { return parser.convert_to_style_declaration([]Declaration{}) }
	mut result := &CSSStyleProperties{}
	parser.write_source_declarations(sources, mut result)
	return result
}

// Like convert_to_keyframe_rule.
fn (mut parser RuleSelectorParser) compiled_keyframe(prelude []ComponentValue, sources []DeferredPropertySource) &CSSRule {
	keys := parser.parse_keyframe_selector_list(prelude)
	return CSSRule.create_keyframe_with_keys(keys, parser.compiled_style_properties(sources))
}

// Equal conditions of one sheet share their parsed expression.
fn (mut parser RuleSelectorParser) compiled_supports(text string) ?&Supports {
	parsed := parser.compiled_supports_memo[text] or {
		supports := parse_css_supports(parser.parsing_params(), text)?
		parser.compiled_supports_memo[text] = supports
		supports
	}
	return &Supports{
		condition: parsed.condition
		matches:   parsed.matches
	}
}

fn (mut parser RuleSelectorParser) replay_compiled_rule(record &CompiledRule, mut context []RuleContext) ?&CSSRule {
	nested := unsafe { ParserNested(record.nested) }
	declaration_kind := unsafe { NestedDeclarationRuleKind(record.declaration_kind) }
	kind := unsafe { CompiledRuleKind(record.kind) }
	match kind {
		.style {
			mut selectors := []Selector{len: int(record.selector_count)}
			for index in 0 .. selectors.len {
				selectors[index] = unsafe { record.selectors[index] }
			}
			children := if record.has_children != 0 {
				?&CSSRuleList(parser.replay_compiled_children(record, .style, mut context)?)
			} else {
				?&CSSRuleList(none)
			}
			mut rule := CSSRule.create_style_with_children(SelectorList{ selectors: selectors }, children)
			rule.set_declaration_input(parser.compiled_declaration_input(record))
			return rule
		}
		.nested_declarations {
			mut rule := CSSRule.create(.nested_declarations)
			rule.set_declaration_input(parser.compiled_declaration_input(record))
			return rule
		}
		.group_declarations {
			return CSSRule.create_nested_declarations(parser.compiled_style_properties(record.mapped_sources()))
		}
		.media {
			media := if disable_stylesheet_media_query_reuse {
				mut list := MediaList.create_empty()
				list.set_media_text(record.text)
				list
			} else {
				parser.media_list_for_rule_text(record.text, record.text.trim_space() == '', false)
			}
			children := parser.replay_compiled_children(record, .media, mut context)?
			return CSSRule.create_media(media, children)
		}
		.supports {
			supports := parser.compiled_supports(record.text)?
			children := parser.replay_compiled_children(record, .supports, mut context)?
			return CSSRule.create_supports(supports, children)
		}
		.prelude {
			// Children convert first, as they do inside the converter.
			mut children := parser.replay_compiled_children(record, rule_context_type_for_at_rule_local(record.name), mut
				context)?
			prelude := parser.next_compiled_values(record)?
			mut rule := parser.convert_to_rule(Rule(AtRule{
				name:          record.name
				prelude:       prelude
				is_block_rule: true
			}), nested, declaration_kind)?
			rule.rules = children
			children.set_owner_rule(rule)
			return rule
		}
		.source {
			return parser.replay_compiled_source(parser.next_compiled_values(record)?, nested, declaration_kind,
				context)
		}
		.keyframes {
			mut keyframes := []&CSSRule{cap: int(record.child_count)}
			for index in 0 .. int(record.child_count) {
				keyframe := unsafe { &record.children[index] }
				keyframes << parser.compiled_keyframe(parser.next_compiled_values(keyframe)?, keyframe.mapped_sources())
			}
			return CSSRule.create_keyframes(record.name, CSSRuleList.from_converted_rules(keyframes))
		}
		.keyframe {
			return none
		}
	}
}

// Parses one at-rule in the context it had in the sheet, then converts it
// with the sheet's parser.
fn (mut parser RuleSelectorParser) replay_compiled_source(values []ComponentValue, nested ParserNested,
	declaration_kind NestedDeclarationRuleKind, context []RuleContext) ?&CSSRule {
	scratch := platform.begin_thread_scratch('compiled stylesheet rule source')
	mut input := ParserTokenStream.from_values(values)
	saved := parser.rule_context
	parser.rule_context = context.clone()
	raw := parser.parse_a_rule(mut input, if nested == .no { ParserNested.no } else { ParserNested.yes })
	parser.rule_context = saved
	scratch.leave()
	defer { scratch.finish() }
	rule := raw or { return none }
	return parser.convert_to_rule(rule, nested, declaration_kind)
}
