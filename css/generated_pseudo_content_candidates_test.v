module css

import dom

fn content_candidates_test_declaration(source string) &CSSStyleProperties {
	sheet := parse_css_stylesheet(ParsingParams{}, 'div::before{${source}}', none, none)
	return sheet.css_rules().rules[0].declaration() or { panic('declaration') }
}

fn test_content_candidate_names_do_not_force_lazy_parsing() {
	for source in ['color:red;--content:"custom"', 'padding:var(--gap);border:1px solid'] {
		declaration := content_candidates_test_declaration(source)
		was_deferred := declaration.deferred_declarations_ != none
		assert !declaration_may_set_content_without_parsing(declaration)
		assert (declaration.deferred_declarations_ != none) == was_deferred
	}
	for source in ['CoNtEnT:"text"', 'content:var(--text)', 'content:inherit', 'content:normal',
		'content:none!important', 'all:initial'] {
		declaration := content_candidates_test_declaration(source)
		was_deferred := declaration.deferred_declarations_ != none
		assert declaration_may_set_content_without_parsing(declaration), source
		assert (declaration.deferred_declarations_ != none) == was_deferred
	}
	raw := &CSSStyleProperties{ properties: [CSSStyleProperty{ name: 'content', value: 'invalid-value' }] }
	assert declaration_may_set_content_without_parsing(raw)
	mut declaration := content_candidates_test_declaration('color:red')
	_ = declaration_style_properties(declaration)
	assert !declaration_may_set_content_without_parsing(declaration)
	declaration.set_property('content', '"added"', '')!
	assert declaration_may_set_content_without_parsing(declaration)
	declaration.remove_property('content')!
	assert !declaration_may_set_content_without_parsing(declaration)
}

fn test_content_candidate_preflight_preserves_dynamic_content_and_pseudo_queries() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_document_type(.html)
	defer { document.finalize() }
	document.set_browsing_context(&dom.BrowsingContext{})
	mut root := document.create_element('html')!
	mut element := document.create_element('div')!
	element.set_attribute_value('class', 'target')
	mut document_node := document.as_node()
	document_node.append_child(root.as_node())!
	mut root_node := root.as_node()
	root_node.append_child(element.as_node())!
	add_document_author_style_sheet(document,
		'.target::before{color:red;padding:7px}' +
			'.target:hover::before{content:"hovered"}')
	computer := css_style_computer_for(document)
	scope := css_style_scope_for_document(document)
	scope.build_rule_cache_if_needed()
	pseudo := dom.AbstractElement.new(element, dom.PseudoElement.before)
	assert !scope.generated_pseudo_has_no_content_candidates(pseudo, computer)
	assert computer.compute_style_impl(pseudo, .create_pseudo_element_style_if_needed, none, scope) == none
	queried := computer.compute_style(pseudo)
	assert queried.has_attempted_match_against_pseudo_class(.hover)
	document.set_hovered_node(element.as_node())
	created := computer.compute_style_impl(pseudo, .create_pseudo_element_style_if_needed, none, scope) or { panic('hover content') }
	assert created.property(.content, .no)?.css_text.contains('hovered')
	ordinary := computer.compute_style(pseudo)
	assert ordinary.property(.padding_top, .no)?.css_text == '7px'
}

fn test_content_candidate_preflight_clears_previously_published_styles() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_document_type(.html)
	defer { document.finalize() }
	document.set_browsing_context(&dom.BrowsingContext{})
	mut element := document.create_element('div')!
	element.set_attribute_value('class', 'generated')
	add_document_author_style_sheet(document,
		'.generated::before{content:"old"}.plain::before{color:red;padding:7px}')
	computer := css_style_computer_for(document)
	mut target := dom.AbstractElement.new(element, none)
	mut changed := false
	_, _ = computer.recompute_style_with_invalidation(mut target, &changed)
	pseudo := dom.AbstractElement.new(element, dom.PseudoElement.before)
	assert pseudo.computed_properties() != none
	element.set_attribute_value('class', 'plain')
	scope := css_style_scope_for_document(document)
	assert scope.generated_pseudo_has_no_content_candidates(pseudo, computer)
	_, _ = computer.recompute_style_with_invalidation(mut target, &changed)
	assert pseudo.computed_properties() == none
	ordinary := computer.compute_style(pseudo)
	assert ordinary.property(.padding_top, .no)?.css_text == '7px'
}

fn test_content_candidate_preflight_keeps_layer_and_origin_sources() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_document_type(.html)
	defer { document.finalize() }
	mut element := document.create_element('div')!
	element.set_attribute_value('class', 'target')
	add_document_author_style_sheet(document, '@layer generated{.target::after{content:"layer"}}')
	computer := css_style_computer_for(document)
	scope := css_style_scope_for_document(document)
	scope.build_rule_cache_if_needed()
	pseudo := dom.AbstractElement.new(element, dom.PseudoElement.after)
	assert !scope.generated_pseudo_has_no_content_candidates(pseudo, computer)
	for origin in [CascadeOrigin.user, .user_agent] {
		mut isolated := RuleCache.new()
		sheet := parse_css_stylesheet(ParsingParams{}, '.target::after{all:initial}', none, none)
		rule := &MatchingRule{
			rule:           sheet.css_rules().rules[0]
			selector:       sheet.css_rules().rules[0].selectors.selectors[0]
			pseudo_element: PseudoElement.after
		}
		isolated.add_rule(rule, PseudoElement.after, false)
		for layered in [false, true] {
			mut caches := RuleCaches.new()
			if layered {
				caches.by_layer['test'] = isolated
			} else {
				caches.main = isolated
			}
			mut isolated_scope := StyleScope{}
			if origin == .user {
				isolated_scope.user_rule_cache = caches
			} else {
				isolated_scope.user_agent_rule_cache = caches
			}
			assert !isolated_scope.generated_pseudo_has_no_content_candidates(pseudo, computer)
		}
	}
}

fn test_content_candidate_preflight_retains_shadow_and_host_matching() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_document_type(.html)
	defer { document.finalize() }
	mut host := document.create_element('div')!
	shadow := host.attach_shadow(dom.ShadowRootInit{ mode: .open })!
	mut child := document.create_element('span')!
	mut shadow_node := shadow.as_node()
	shadow_node.append_child(child.as_node())!
	computer := css_style_computer_for(document)
	assert !css_style_scope_for_document(document).generated_pseudo_has_no_content_candidates(dom.AbstractElement.new(host, dom.PseudoElement.before), computer)
	assert !css_style_scope_for_shadow_root(shadow).generated_pseudo_has_no_content_candidates(dom.AbstractElement.new(child, dom.PseudoElement.after), computer)
}

fn test_combined_pseudo_candidates_follow_layer_edits_and_keep_manually_added_layers() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_document_type(.html)
	defer { document.finalize() }
	mut element := document.create_element('div')!
	element.set_attribute_value('class', 'target')
	add_document_author_style_sheet(document, '@layer first, second;' +
		'@layer first {.target::before{color:red}}' +
		'@layer second {.other::before{content:"other"}}')
	computer := css_style_computer_for(document)
	scope := css_style_scope_for_document(document)
	scope.build_rule_cache_if_needed()
	before := dom.AbstractElement.new(element, dom.PseudoElement.before)
	assert scope.has_indexed_candidate_rule_for_pseudo_element(before, .before)
	assert scope.generated_pseudo_has_no_content_candidates(before, computer)
	sheet := scope.stylesheets_for_cascade_origin(.author)[0]
	layer := sheet.css_rules().rules[1]
	mut declaration := layer.css_rules()?.rules[0].style()?
	declaration.set_property('content', '"added"', '')!
	scope.build_rule_cache_if_needed()
	assert !scope.generated_pseudo_has_no_content_candidates(before, computer)
	declaration.remove_property('content')!
	scope.build_rule_cache_if_needed()
	assert scope.generated_pseudo_has_no_content_candidates(before, computer)

	manual_sheet := parse_css_stylesheet(ParsingParams{}, '.target::after{content:"manual"}', none, none)
	rule := manual_sheet.css_rules().rules[0]
	mut layer_cache := RuleCache.new()
	layer_cache.add_rule(&MatchingRule{
		rule: rule
		selector: rule.selectors.selectors[0]
		pseudo_element: PseudoElement.after
	}, PseudoElement.after, false)
	mut author := scope.author_rule_caches()?
	author.by_layer['manual'] = layer_cache
	after := dom.AbstractElement.new(element, dom.PseudoElement.after)
	assert !scope.prepare_pseudo_candidate_rules().available
	assert scope.has_indexed_candidate_rule_for_pseudo_element(after, .after)
	assert !scope.generated_pseudo_has_no_content_candidates(after, computer)
}

// SVG elements take the same preflight: without a rule that can set content
// their ::before is not matched, and a content rule still creates it.
fn test_content_candidate_preflight_covers_svg_elements() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_document_type(.html)
	defer { document.finalize() }
	document.set_browsing_context(&dom.BrowsingContext{})
	mut root := document.create_element('html')!
	mut svg := document.create_element_ns('http://www.w3.org/2000/svg', 'svg')!
	mut path := document.create_element_ns('http://www.w3.org/2000/svg', 'path')!
	path.set_attribute_value('class', 'icon')
	mut document_node := document.as_node()
	document_node.append_child(root.as_node())!
	mut root_node := root.as_node()
	root_node.append_child(svg.as_node())!
	mut svg_node := svg.as_node()
	svg_node.append_child(path.as_node())!
	add_document_author_style_sheet(document, '*,:before,:after{box-sizing:border-box}svg ::before{color:red}.icon::after{content:"x"}')
	computer := css_style_computer_for(document)
	scope := css_style_scope_for_document(document)
	scope.build_rule_cache_if_needed()
	before := dom.AbstractElement.new(path, dom.PseudoElement.before)
	assert scope.generated_pseudo_has_no_content_candidates(before, computer)
	assert computer.compute_style_impl(before, .create_pseudo_element_style_if_needed, none, scope) == none
	// An ordinary query still matches the color rule.
	assert computer.compute_style(before).property(.color, .no)?.css_text != ''
	after := dom.AbstractElement.new(path, dom.PseudoElement.after)
	assert !scope.generated_pseudo_has_no_content_candidates(after, computer)
	created := computer.compute_style_impl(after, .create_pseudo_element_style_if_needed, none, scope) or { panic('svg content') }
	assert created.property(.content, .no)?.css_text.contains('x')
}

fn test_generated_content_checks_live_subject_attributes_before_matching() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_document_type(.html)
	defer { document.finalize() }
	document.set_browsing_context(&dom.BrowsingContext{})
	mut link := document.create_element('a')!
	add_document_author_style_sheet(document,
		'a[href$="/spoiler" i][title]::before{content:"hidden"}' +
			'a[href="#s"]::before{content:"short"}' +
			'a:not([href="#s"])::after{content:"ordinary"}')
	computer := css_style_computer_for(document)
	scope := css_style_scope_for_document(document)
	scope.build_rule_cache_if_needed()
	mut target := dom.AbstractElement.new(link, none)
	before := dom.AbstractElement.new(link, dom.PseudoElement.before)
	after := dom.AbstractElement.new(link, dom.PseudoElement.after)
	mut changed := false
	link.set_attribute_value('title', 'story')
	for href in ['article', 'post/SPOILER', '#s', 'other'] {
		link.set_attribute_value('href', href)
		expected := href in ['post/SPOILER', '#s']
		assert scope.generated_pseudo_has_no_content_candidates(before, computer) == !expected
		_, _ = computer.recompute_style_with_invalidation(mut target, &changed)
		assert (before.computed_properties() != none) == expected
		assert (after.computed_properties() != none) == (href != '#s')
	}
	link.remove_attribute('title')
	link.set_attribute_value('href', 'post/spoiler')
	assert scope.generated_pseudo_has_no_content_candidates(before, computer)
}

fn test_seeded_recompute_rechecks_absent_generated_content_after_class_changes() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_document_type(.html)
	defer { document.finalize() }
	document.set_browsing_context(&dom.BrowsingContext{})
	mut element := document.create_element('div')!
	mut document_node := document.as_node()
	document_node.append_child(element.as_node())!
	add_document_author_style_sheet(document, 'div::before,div::after{padding:7px}' +
		'.show::before,.show::after{--label:"visible";content:var(--label)}')
	computer := css_style_computer_for(document)
	mut target := dom.AbstractElement.new(element, none)
	mut changed := false
	for class_name in ['plain', 'show', 'plain', 'show'] {
		element.set_attribute_value('class', class_name)
		_, _ = computer.recompute_style_with_ancestor_filter(mut target, &changed, true)
		for kind in [dom.PseudoElement.before, .after] {
			pseudo := dom.AbstractElement.new(element, kind)
			if class_name == 'show' {
				assert pseudo.computed_properties() != none
				assert pseudo.custom_property_data() != none
			} else {
				assert pseudo.computed_properties() == none
				assert pseudo.custom_property_data() == none
				assert computer.compute_style(pseudo).property(.padding_top, .no)?.css_text == '7px'
			}
		}
	}
}

fn test_generated_content_rechecks_live_declaration_and_attribute_in_same_bucket() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_document_type(.html)
	defer { document.finalize() }
	document.set_browsing_context(&dom.BrowsingContext{})
	mut element := document.create_element('div')!
	element.set_attribute_value('title', 'yes')
	add_document_author_style_sheet(document, '*::before{color:red}div[title=yes]::before{padding:2px}')
	computer := css_style_computer_for(document)
	scope := css_style_scope_for_document(document)
	scope.build_rule_cache_if_needed()
	before := dom.AbstractElement.new(element, dom.PseudoElement.before)
	assert scope.generated_pseudo_has_no_content_candidates(before, computer)
	sheet := css_author_style_sheets_for(document).sheets[0]
	mut declaration := sheet.css_rules().rules[1].style()?
	declaration.set_property('content', '"added"', '')!
	assert !scope.generated_pseudo_has_no_content_candidates(before, computer)
	element.set_attribute_value('title', 'no')
	assert scope.generated_pseudo_has_no_content_candidates(before, computer)
	element.set_attribute_value('title', 'yes')
	declaration.remove_property('content')!
	assert scope.generated_pseudo_has_no_content_candidates(before, computer)
	declaration.set_property('all', 'initial', '')!
	assert !scope.generated_pseudo_has_no_content_candidates(before, computer)
}
