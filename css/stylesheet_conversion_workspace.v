module css

import processmetrics
import strconv

import platform
import os

// VOX_CSS_PARSE_DIAGNOSTICS: one line per parsed style sheet, to find sources
// converted more than once per load.
const stylesheet_parse_diagnostics = os.getenv('VOX_CSS_PARSE_DIAGNOSTICS') != ''

// The public token-stream API still owns its input. Whole-sheet parsing can
// instead retire that input after conversion: selectors and query preludes own
// their retained spans, typed values own decoded text, and lazy declarations
// retain source spelling rather than tokenizer trees.
fn parse_css_stylesheet_in_workspace(params ParsingParams, text string, location ?string, media_list ?&MediaList, deferred bool) &CSSStyleSheet {
	load_instruction_stage := processmetrics.begin_instruction_stage('css_parsing')
	defer { load_instruction_stage.finish() }
	// The raw syntax grammar depends on the initial rule context. Only
	// top-level stylesheets share a template; all conversion context is fresh.
	cache_rules := !disable_stylesheet_rule_cache && params.rule_context.len == 0
		&& stylesheet_rule_cache_.eligible(text)
	if stylesheet_parse_diagnostics {
		eprintln('VOX_CSS_PARSE location=${location or { '-' }} bytes=${text.len} deferred=${deferred} cached=${cache_rules && stylesheet_rule_cache_.contains(text)} rule_context=${params.rule_context.len}')
	}
	mut compiled := compiled_stylesheets_.open(params, text)
	defer { if compiled != unsafe { nil } { compiled_stylesheets_.finish(compiled) } }
	if compiled != unsafe { nil } && compiled.header != unsafe { nil } && compiled.header.has_rules == 1 {
		if sheet := replay_compiled_stylesheet(params, compiled, location, media_list, deferred) {
			return sheet
		}
	}
	if cache_rules {
		if mut entry := stylesheet_rule_cache_.lookup(text) {
			defer { entry.release() }
			shared := if deferred && compiled == unsafe { nil } { entry.shared_deferred_sources(params.document) } else { unsafe { nil } }
			return convert_transient_stylesheet_rules(params, entry.rules, location, media_list,
				deferred: deferred, syntax_id: entry.id, shared_deferred_sources: shared, compiled: compiled)
		}
	}
	// Only the local batch worker stages sheets below the fetch threshold.
	if params.rule_context.len == 0 && params.is_ua_style_sheet == .no
		&& (text.len >= stylesheet_syntax_minimum_bytes
			|| (text.len >= local_sheet_worker_minimum_bytes && (location or { '' }).starts_with('file:'))) {
		if mut staged := preloaded_stylesheet_syntax_.take(text) {
			defer { staged.discard() }
			if preloaded_stylesheet_syntax_diagnostics {
				off_thread := staged.thread_id != platform.native_thread_identity()
				eprintln('VOX_PRELOADED_STYLESHEET_SYNTAX bytes=${text.len} rules=${staged.rules.len} off_thread=${off_thread}')
			}
			mut id := u64(0)
			if cache_rules && !staged.rule_payload.declined {
				id = if staged.rule_payload.nodes > 0 {
					stylesheet_rule_cache_.store_prepared(staged.rule_payload, mut staged.rule_storage)
				} else {
					stylesheet_rule_cache_.store(text, staged.rules)
				}
			}
			selectors_adopted := staged.adopt_selectors(params.document)
			if preloaded_stylesheet_syntax_diagnostics
				&& (staged.rule_payload.nodes > 0 || selectors_adopted) {
				eprintln('VOX_PRELOADED_STYLESHEET_STORAGE bytes=${text.len} selectors_adopted=${selectors_adopted} rule_nodes=${staged.rule_payload.nodes} rules_cached=${id != 0}')
			}
			return convert_transient_stylesheet_rules(params, staged.rules, location, media_list,
				deferred: deferred, syntax_id: id, prepared_selectors: staged.selectors,
				retained_prepared_selectors: selectors_adopted, compiled: compiled)
		}
	}
	$if prealloc {
		scratch := platform.begin_thread_scratch('stylesheet conversion input')
		input := stylesheet_conversion_input(text)
		defer { stylesheet_syntax_cache_.release(input) }
		mut parser := RuleSelectorParser{
			token_stream:             ParserTokenStream{values: input.values}
			document:                 params.document
			mode:                     params.mode
			value_context:            params.value_context.clone()
			rule_context:             params.rule_context.clone()
			declared_namespaces:      params.declared_namespaces.clone()
			is_ua_style_sheet:        params.is_ua_style_sheet
			defer_style_declarations: deferred
		}
		raw := parser.parse_a_stylesheet(location)
		scratch.leave()
		defer { scratch.finish() }
		syntax_id := if cache_rules { stylesheet_rule_cache_.store(text, raw.rules) } else { u64(0) }
		return convert_transient_stylesheet_rules(params, raw.rules, location, media_list,
			deferred: deferred, syntax_id: syntax_id, compiled: compiled)
	}
	mut parser := RuleSelectorParser.create_for_stylesheet(params, text)
	parser.defer_style_declarations = deferred
	parser.share_empty_deferred_style_params()
	if cache_rules {
		raw := parser.parse_a_stylesheet(location)
		syntax_id := stylesheet_rule_cache_.store(text, raw.rules)
		rules := CSSRuleList.from_converted_rules(parser.convert_rules(raw.rules))
		media := media_list or { MediaList.create_empty() }
		mut sheet := CSSStyleSheet.create(rules, media, location)
		sheet.source_syntax_id_ = syntax_id
		return sheet
	}
	return parser.parse_as_css_stylesheet(location, media_list)
}

@[params]
struct TransientStylesheetOptions {
	deferred bool
	syntax_id u64
	prepared_selectors &PreparedStyleRuleSelectors = unsafe { nil }
	retained_prepared_selectors bool
	shared_deferred_sources &SharedDeferredStylesheetSources = unsafe { nil }
	compiled &CompiledStylesheet = unsafe { nil }
}

fn transient_stylesheet_parser(params ParsingParams, options TransientStylesheetOptions) RuleSelectorParser {
	mut parser := RuleSelectorParser{
		document: params.document
		mode: params.mode
		value_context: params.value_context.clone()
		rule_context: params.rule_context.clone()
		declared_namespaces: params.declared_namespaces.clone()
		is_ua_style_sheet: params.is_ua_style_sheet
		defer_style_declarations: options.deferred
		raw_rules_transient: true
		component_input_transient: true
		prepared_rule_selectors: options.prepared_selectors
		retained_prepared_rule_selectors: options.retained_prepared_selectors
		shared_deferred_sources: options.shared_deferred_sources
		compiled_stylesheet: options.compiled
	}
	parser.share_empty_deferred_style_params()
	return parser
}

// A sheet built from the rule tree of its compiled file, or none when a
// record no longer converts and the text must be parsed.
fn replay_compiled_stylesheet(params ParsingParams, compiled &CompiledStylesheet, location ?string,
	media_list ?&MediaList, deferred bool) ?&CSSStyleSheet {
	mut parser := transient_stylesheet_parser(params, deferred: deferred, compiled: compiled)
	rules := parser.replay_compiled_stylesheet(compiled.header) or {
		if compiled_stylesheet_diagnostics { eprintln('VOX_CSS_CACHE replay failed key=${compiled.key}') }
		return none
	}
	if compiled_stylesheet_diagnostics {
		eprintln('VOX_CSS_CACHE replayed key=${compiled.key} rules=${rules.len}')
	}
	media := media_list or { MediaList.create_empty() }
	mut sheet := CSSStyleSheet.create(CSSRuleList.from_converted_rules(rules), media, location)
	sheet.source_syntax_id_ = compiled_stylesheets_.syntax_id(compiled.key)
	return sheet
}

// Raw syntax can belong to a scratch arena, a retained cache or a worker.
// Conversion owns every span that survives the input's lifetime.
fn convert_transient_stylesheet_rules(params ParsingParams, raw_rules []Rule, location ?string,
	media_list ?&MediaList, options TransientStylesheetOptions) &CSSStyleSheet {
	mut parser := transient_stylesheet_parser(params, options)
	converted := parser.convert_rules(raw_rules)
	parser.capture_compiled_rules(converted, options.syntax_id)
	rules := CSSRuleList.from_converted_rules(converted)
	if stylesheet_parse_diagnostics && parser.reused_media_rule_queries > 0 {
		eprintln('VOX_CSS_MEDIA_QUERIES distinct=${parser.media_rule_query_memo.len} reused=${parser.reused_media_rule_queries}')
	}
	if shared_deferred_stylesheet_sources_diagnostics && parser.reused_deferred_source_lists > 0 {
		eprintln('VOX_SHARED_DEFERRED_STYLESHEET_SOURCES location=${location or { "-" }} reused=${parser.reused_deferred_source_lists}')
	}
	if options.prepared_selectors != unsafe { nil } {
		if params.is_ua_style_sheet == .yes && user_agent_syntax_diagnostics {
			eprintln('VOX_UA_STYLESHEET_SELECTORS prepared=${options.prepared_selectors.lists.len} used=${parser.prepared_rule_selector_hits}')
		} else if params.is_ua_style_sheet == .no && preloaded_stylesheet_syntax_diagnostics {
			eprintln('VOX_PRELOADED_STYLESHEET_SELECTORS prepared=${options.prepared_selectors.lists.len} used=${parser.prepared_rule_selector_hits}')
		}
	}
	media := media_list or { MediaList.create_empty() }
	mut sheet := CSSStyleSheet.create(rules, media, location)
	sheet.source_syntax_id_ = options.syntax_id
	return sheet
}

fn own_transient_rule_prelude(rule Rule) Rule {
	match rule {
		AtRule {
			name := rule.name.to_lower()
			// Descriptor converters may retain nested component values directly,
			// including function defaults and font-feature declaration lists.
			if name in ['font-feature-values', 'counter-style', 'property', 'function',
				'page', 'keyframes', '-webkit-keyframes'] {
				return own_transient_rule_tree(rule)
			}
			// These grouping converters serialize the prelude or build selectors
			// from independently owned source. Ignored rules retain no prelude.
			if name in ['media', 'supports', 'scope']
				|| (name !in ['container', 'import', 'layer', 'namespace', 'position-try']
					&& !is_margin_rule_name(name)) {
				return rule
			}
			return Rule(AtRule{ ...rule, name: rule.name.clone(), prelude: own_stylesheet_components(rule.prelude) })
		}
		QualifiedRule {
			// Selector conversion serializes its input before constructing the
			// retained selector graph. No component of this prelude escapes.
			return rule
		}
	}
}

fn own_transient_rule_tree(rule Rule) Rule {
	match rule {
		AtRule {
			return Rule(AtRule{
				...rule
				name:                                  rule.name.clone()
				prelude:                               own_stylesheet_components(rule.prelude)
				child_rules_and_lists_of_declarations: own_transient_rule_children(rule.child_rules_and_lists_of_declarations)
			})
		}
		QualifiedRule {
			return Rule(QualifiedRule{
				prelude:      own_stylesheet_components(rule.prelude)
				declarations: own_transient_declarations(rule.declarations)
				child_rules:  own_transient_rule_children(rule.child_rules)
			})
		}
	}
}

fn own_transient_rule_children(children []RuleOrListOfDeclarations) []RuleOrListOfDeclarations {
	mut result := []RuleOrListOfDeclarations{cap: children.len}
	for child in children {
		match child {
			RuleNode {
				result << RuleOrListOfDeclarations(RuleNode{ rule: own_transient_rule_tree(child.rule) })
			}
			DeclarationList {
				result << RuleOrListOfDeclarations(DeclarationList{ declarations: own_transient_declarations(child.declarations) })
			}
		}
	}
	return result
}

fn own_transient_declarations(declarations []Declaration) []Declaration {
	mut result := []Declaration{cap: declarations.len}
	for declaration in declarations {
		result << Declaration{
			...declaration
			name:                declaration.name.clone()
			value:               own_stylesheet_components(declaration.value)
			original_value_text: if text := declaration.original_value_text {
				?string(text.clone())
			} else {
				none
			}
			original_full_text:  if text := declaration.original_full_text {
				?string(text.clone())
			} else {
				none
			}
		}
	}
	return result
}

fn deferred_property_sources(declarations []Declaration) []DeferredPropertySource {
	mut result := []DeferredPropertySource{cap: declarations.len}
	for declaration in declarations {
		if declaration.name != '' {
			if spelling := exact_component_source_with_name(declaration.name, declaration.value) {
				result << DeferredPropertySource{
					spelling: spelling.str
					name_length: declaration.name.len
					text_length: spelling.len - declaration.name.len - 1
					important: declaration.important
				}
				continue
			}
		}
		scratch := platform.begin_thread_scratch('deferred source serialization')
		text := parser_component_values_original_text(declaration.value)
		scratch.leave()
		result << pack_deferred_property_source(declaration.name, text, declaration.important)
		scratch.finish()
	}
	return result
}

fn pack_deferred_property_source(name string, text string, important Important) DeferredPropertySource {
	mut spelling := ComponentSourceOutput{bytes: []u8{len: name.len + text.len + 2}}
	copy_component_source_piece(name, mut spelling)
	spelling.offset++
	copy_component_source_piece(text, mut spelling)
	return DeferredPropertySource{
		spelling: unsafe { &u8(spelling.bytes.data) }
		name_length: name.len
		text_length: text.len
		important: important
	}
}

const eager_deferred_value_slots = os.getenv('VOX_EAGER_DEFERRED_VALUE_SLOTS') == '1'
const trace_deferred_value_slots = os.getenv('VOX_TRACE_DEFERRED_VALUE_SLOTS') == '1'
const retokenize_short_custom_values = os.getenv('VOX_RETOKENIZE_SHORT_CUSTOM_VALUES') == '1'
const retokenize_custom_values = os.getenv('VOX_RETOKENIZE_CUSTOM_VALUES') == '1'
const separate_custom_token_buffers = os.getenv('VOX_SEPARATE_CUSTOM_TOKEN_BUFFERS') == '1'
const custom_token_buffer_diagnostics = os.getenv('VOX_CUSTOM_TOKEN_BUFFER_DIAGNOSTICS') == '1'

// A deferred block owns all its spellings through conversion. Reuse the
// numeric input tables and token vector for its short ASCII custom values.
// The component builder copies tokens, and write_style_declaration exports
// the resulting trees before this scratch scope retires.
struct DeferredCustomTokens {
mut:
	points  []u32
	offsets []int
	tokens  []Token
}

const tokenize_plain_var_references = os.getenv('VOX_TOKENIZE_PLAIN_VAR_REFERENCES') == '1'
const trace_var_tokens = os.getenv('VOX_TRACE_VAR_TOKENS') == '1'

// Only unescaped ASCII names have the same byte and column offsets here.
// Preserve all three source spans for CSSOM and the later owned export.
fn plain_var_components(text string) ?[]ComponentValue {
	return [plain_var_component_at(text, 0)?]
}

fn plain_var_component_at(text string, column uint) ?ComponentValue {
	if text.len < 8 || text.len > 256 || !text.starts_with('var(--') || text[text.len - 1] != `)` {
		return none
	}
	end := text.len - 1
	for i in 6 .. end {
		if text[i] >= 0x80 || !is_ident_byte(text[i]) { return none }
	}
	platform.cooperative_work_checkpoint()
	name := text[4..end]
	mut opening := Token.create_function('var', 'var(')
	mut argument := Token.create_ident(name, name)
	mut closing := Token.create(.close_paren, ')')
	start := TokenPosition{column: column + 4}
	stop := TokenPosition{column: column + uint(end)}
	opening.set_position_range(TokenPosition{column: column}, start)
	argument.set_position_range(start, stop)
	closing.set_position_range(stop, TokenPosition{column: column + uint(text.len)})
	if trace_var_tokens { eprintln('Vox direct var tokens') }
	return ComponentValue.from_function(Function{
		name: 'var'
		name_token: opening
		value: [ComponentValue.from_token(argument)]
		end_token: closing
	})
}

const tokenize_variable_colors = os.getenv('VOX_TOKENIZE_VARIABLE_COLORS') == '1'
const trace_variable_colors = os.getenv('VOX_TRACE_VARIABLE_COLORS') == '1'

// Preserve the unresolved token tree. Substitution and color validation
// still run in the consuming property, where the variable is known.
fn variable_color_components(text string) ?[]ComponentValue {
	if text.len < 15 || text.len > 256 || text[text.len - 1] != `)`
		|| !(text.starts_with('hsl(var(--') || text.starts_with('rgb(var(--')) {
		return none
	}
	slash := text.index_u8(`/`)
	if slash < 12 { return none }
	end := text.len - 1
	alpha := text[slash + 1..end]
	number := if alpha == '0' || alpha == '1' {
		Number.with_type(.integer, if alpha == '1' { 1.0 } else { 0.0 })
	} else {
		// Restrict this shortcut to unsigned decimal fractions. Signs,
		// exponents, percentages and other token forms use the tokenizer.
		if alpha.len < 3 || alpha.len > 11 || !alpha.starts_with('0.') { return none }
		for i in 2 .. alpha.len {
			if alpha[i] < `0` || alpha[i] > `9` { return none }
		}
		Number.with_type(.number, strconv.atof64(alpha) or { return none })
	}
	variable := plain_var_component_at(text[4..slash], 4)?
	name := text[..3]
	mut opening := Token.create_function(name, text[..4])
	mut separator := Token.create_delim(`/`, '/')
	mut opacity := Token.create_number(number, alpha)
	mut closing := Token.create(.close_paren, ')')
	opening.set_position_range(TokenPosition{}, TokenPosition{column: 4})
	separator.set_position_range(TokenPosition{column: uint(slash)}, TokenPosition{column: uint(slash + 1)})
	opacity.set_position_range(TokenPosition{column: uint(slash + 1)}, TokenPosition{column: uint(end)})
	closing.set_position_range(TokenPosition{column: uint(end)}, TokenPosition{column: uint(text.len)})
	if trace_variable_colors { eprintln('Vox CSS: direct variable color') }
	return [ComponentValue.from_function(Function{
		name: name
		name_token: opening
		value: [variable, ComponentValue.from_token(separator), ComponentValue.from_token(opacity)]
		end_token: closing
	})]
}

fn (mut buffer DeferredCustomTokens) parse(text string) []ComponentValue {
	if !tokenize_plain_var_references {
		if values := plain_var_components(text) { return values }
		if !tokenize_variable_colors {
			if values := variable_color_components(text) { return values }
		}
	}
	if text.len > 256 || !css_input_is_ascii(text) || css_input_needs_filtering(text) {
		return parse_component_values_for_value_logic(text)
	}
	if buffer.points.len == 0 {
		buffer.points = []u32{len: 256}
		buffer.offsets = []int{len: 256, init: index}
	}
	for i, byte in text {
		buffer.points[i] = u32(byte)
	}
	mut tokenizer := Tokenizer{
		decoded_input: text
		borrow_source_spelling: !disable_borrowed_token_spelling
		input_arena: TokenizerInputArena{
			code_points: buffer.points.data
			byte_offsets: buffer.offsets.data
			len: text.len
		}
	}
	buffer.tokens.clear()
	tokenizer.tokenize_into(mut buffer.tokens)
	mut state := ValueLogicTokenIndex{}
	return consume_component_value_list_for_value_logic(buffer.tokens, mut state, .end_of_file)
}

// Keep matches local to this declaration block. The scratch component
// trees are read-only until write_style_declaration exports a fresh tree
// for each property. Match the full spelling, including whitespace and
// comments, so positions and token boundaries are interchangeable.
struct DeferredCustomValueIndex {
mut:
	first map[string]int
	hits  int
}

fn (mut cache DeferredCustomValueIndex) components(text string, prior []Declaration,
	mut buffer DeferredCustomTokens) []ComponentValue {
	// Even a single dimension or number needs tokenization and a component
	// array. Reuse those trees under the same block-local ownership rules.
	if text.len == 0 || text.len > 256 || (retokenize_short_custom_values && text.len < 8) {
		return buffer.parse(text)
	}
	if index := cache.first[text] {
		cache.hits++
		if custom_token_buffer_diagnostics && text.len < 8 {
			eprintln('Vox CSS short custom value reused')
		}
		return prior[index].value
	}
	if cache.first.len < 4096 {
		cache.first[text] = prior.len
	}
	return buffer.parse(text)
}

fn (mut parser RuleSelectorParser) write_source_declarations(sources []DeferredPropertySource,
	mut target CSSStyleProperties) {
	scratch := platform.begin_thread_scratch('deferred declaration input')
	defer { scratch.finish() }
	// The cached typed values already own their payloads. Keep only their
	// temporary lookup slots here and build the CSSOM wrappers on publication.
	use_cached_values := !disable_simple_declaration_value_reuse && parsed_value_cache_available()
	// Large custom-property blocks often have no cacheable declarations.
	// Allocate the index only on the first successful parse. Keep absolute
	// source indices so mixed blocks still line up with write_style_declaration.
	lazy_slots := use_cached_values && !eager_deferred_value_slots && sources.len >= 32
	mut parsed_values := []?StyleValue{len: if use_cached_values && !lazy_slots { sources.len } else { 0 }, init: none}
	params := parser.parsing_params()
	mut declarations := []Declaration{cap: sources.len}
	mut buffer := DeferredCustomTokens{}
	reuse_tokens := !separate_custom_token_buffers && sources.len >= 32
	mut repeated := if reuse_tokens && !retokenize_custom_values {
		&DeferredCustomValueIndex{}
	} else {
		unsafe { nil }
	}
	for index, source in sources {
		name := source.name()
		text := source.text()
		if lazy_slots {
			if !is_a_custom_property_name_string(name) {
				if value := parse_simple_source_declaration(params, name, text) {
					if parsed_values.len == 0 {
						parsed_values = []?StyleValue{len: sources.len, init: none}
					}
					parsed_values[index] = value
				}
			}
		} else if use_cached_values {
			parsed_values[index] = parse_simple_source_declaration(params, name, text)
		}
		declarations << Declaration{
			name: name
			value: if parsed_values.len != 0 && parsed_values[index] != none {
				[]ComponentValue{}
			} else if reuse_tokens && is_a_custom_property_name_string(name) {
				if repeated != unsafe { nil } {
					repeated.components(text, declarations, mut buffer)
				} else {
					buffer.parse(text)
				}
			} else {
				parse_component_values_for_value_logic(text)
			}
			important: source.important
			original_value_text: text
		}
	}
	if trace_deferred_value_slots && lazy_slots && parsed_values.len == 0 {
		eprintln('Vox CSS slots skipped: ${sources.len}')
	}
	if custom_token_buffer_diagnostics && buffer.points.len != 0 {
		hits := if repeated != unsafe { nil } { repeated.hits } else { 0 }
		eprintln('Vox custom token buffer: declarations=${sources.len} capacity=${buffer.tokens.cap} hits=${hits}')
	}
	scratch.leave()
	parser.raw_rules_transient = true
	parser.component_input_transient = true
	parser.write_style_declaration(declarations, parsed_values, mut target)
}
