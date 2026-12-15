module css

import dom
import platform

@[heap]
struct DeferredStyleDeclaration {
	declarations        []Declaration
	source_declarations []DeferredPropertySource
	params              ?&ParsingParams
mut:
	base_url               string
	resource_owner         ?&CSSStyleSheet
	resource_owner_was_set bool
	content_checked        bool
	sets_content           bool
}

// The name and exact value spelling share one immutable allocation, with
// a NUL terminator after each. Lengths also cover embedded NUL bytes.
struct DeferredPropertySource {
	spelling    &u8 = unsafe { nil }
	name_length int
	text_length int
	important   Important
}

fn (source DeferredPropertySource) name() string {
	if source.name_length == 0 { return '' }
	return unsafe { tos(source.spelling, source.name_length) }
}

fn (source DeferredPropertySource) text() string {
	if source.text_length == 0 { return '' }
	return unsafe { tos(source.spelling + source.name_length + 1, source.text_length) }
}

// A whole-sheet conversion keeps these three fields fixed. Only rules
// without additional grammar context can use the common snapshot.
fn (mut parser RuleSelectorParser) share_empty_deferred_style_params() {
	if parser.defer_style_declarations {
		parser.shared_deferred_style_params = &ParsingParams{
			document: parser.document
			mode: parser.mode
			is_ua_style_sheet: parser.is_ua_style_sheet
		}
	}
}

fn (parser &RuleSelectorParser) deferred_style_params() &ParsingParams {
	if parser.shared_deferred_style_params != unsafe { nil } && parser.value_context.len == 0
		&& parser.rule_context.len == 0 && parser.declared_namespaces.len == 0 {
		return parser.shared_deferred_style_params
	}
	return &ParsingParams{...parser.parsing_params()}
}

struct RuleDeclarationInput {
	properties ?&CSSStyleProperties
	deferred &DeferredStyleDeclaration = unsafe { nil }
}

fn (mut parser RuleSelectorParser) declaration_for_style_rule(declarations []Declaration) RuleDeclarationInput {
	if !parser.defer_style_declarations || declarations.len == 0 {
		return RuleDeclarationInput{properties: parser.convert_to_style_declaration(declarations)}
	}
	return RuleDeclarationInput{
		deferred: &DeferredStyleDeclaration{
			declarations:        if parser.component_input_transient {
				[]Declaration{}
			} else {
				parser.own_deferred_rule_declarations(declarations)
			}
			source_declarations: if parser.component_input_transient {
				parser.source_declarations_for_style_rule(declarations)
			} else {
				[]DeferredPropertySource{}
			}
			params:              parser.deferred_style_params()
		}
	}
}

fn current_style_rule_storage() &platform.RetainedArena {
	if platform.arena_entered() && !platform.transient_arena_entered() {
		return platform.current_retained_arena()
	}
	return unsafe { nil }
}

fn (mut rule CSSRule) set_declaration(properties &CSSStyleProperties) {
	mut declaration := unsafe { &CSSStyleProperties(properties) }
	declaration.set_parent_rule(&rule)
	rule.declaration_ = properties
}

fn (mut rule CSSRule) set_declaration_input(input RuleDeclarationInput) {
	if properties := input.properties {
		rule.set_declaration(properties)
		return
	}
	owner := current_style_rule_storage()
	if owner == unsafe { nil } {
		rule.set_declaration(&CSSStyleProperties{deferred_declarations_: input.deferred})
		return
	}
	// Until style matching or CSSOM requests it, the rule only stores its
	// deferred input. No mutable declaration or custom map exists.
	rule.storage_owner_ = owner
	rule.deferred_declaration_ = input.deferred
}

pub fn (rule &CSSRule) declaration() ?&CSSStyleProperties {
	if existing := rule.declaration_ { return existing }
	pending := rule.deferred_declaration_
	if pending == unsafe { nil } { return none }
	mut owner := rule.storage_owner_
	mut allocations := owner.enter_nested()
	defer { allocations.finish() }
	mut target := unsafe { &CSSRule(rule) }
	declaration := &CSSStyleProperties{parent_rule: rule, deferred_declarations_: pending}
	target.deferred_declaration_ = unsafe { nil }
	target.declaration_ = declaration
	return declaration
}

// Syntax and selectors are parsed eagerly. Only ordinary style-rule property
// conversion waits for matching or CSSOM access; descriptors stay eager.
fn (properties &CSSStyleProperties) ensure_declarations_parsed() {
	deferred := properties.deferred_declarations_ or { return }
	mut owner := unsafe { &platform.RetainedArena(nil) }
	if rule := properties.parent_rule {
		owner = rule.storage_owner_
	}
	mut allocations := if owner != unsafe { nil } { owner.enter_nested() } else { platform.RetainedArenaScope{} }
	persistent := platform.enter_persistent_if(owner == unsafe { nil } && properties.has_process_lifetime_sheet())
	defer {
		platform.leave_persistent(persistent)
		allocations.finish()
	}
	mut target := unsafe { &CSSStyleProperties(properties) }
	target.deferred_declarations_ = none
	params := deferred.params or { &ParsingParams{} }
	mut parser := RuleSelectorParser{
		document:            params.document
		mode:                params.mode
		value_context:       params.value_context
		rule_context:        params.rule_context
		declared_namespaces: params.declared_namespaces
		is_ua_style_sheet:   params.is_ua_style_sheet
	}
	// The rule already owns the CSSOM declaration. Publish its values into
	// that object so materialization consumes only one declaration allocation.
	if deferred.source_declarations.len > 0 {
		parser.write_source_declarations(deferred.source_declarations, mut target)
	} else {
		parser.write_style_declaration(deferred.declarations, []?StyleValue{}, mut target)
	}
	target.clear_typed_properties_cache()
	target.set_rule_base_url(deferred.base_url)
	if deferred.resource_owner_was_set {
		target.set_rule_resource_owner(deferred.resource_owner)
	}
}

fn (properties &CSSStyleProperties) has_process_lifetime_sheet() bool {
	if rule := properties.parent_rule { return rule.has_process_lifetime_sheet() }
	return false
}

fn (mut properties CSSStyleProperties) set_rule_base_url(base_url string) {
	if base_url == '' { return }
	if mut deferred := properties.deferred_declarations_ {
		deferred.base_url = base_url
		return
	}
	for mut property in properties.properties {
		if value := property.style_value {
			mut value_with_base := unsafe { &dom.StyleValue(value) }
			value_with_base.base_url = base_url
		}
	}
	for _, property in properties.custom_properties {
		mut value_with_base := unsafe { &dom.StyleValue(property.value) }
		value_with_base.base_url = base_url
	}
}

fn (mut properties CSSStyleProperties) set_rule_resource_owner(sheet ?&CSSStyleSheet) {
	if mut deferred := properties.deferred_declarations_ {
		deferred.resource_owner = sheet
		deferred.resource_owner_was_set = true
		return
	}
	for property in properties.properties {
		if value := property.style_value {
			set_style_sheet_on_dom_style_value(value, sheet)
		}
	}
}
