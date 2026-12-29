module css

import dom

fn pair_bucket_rule(index uint, text string) &MatchingRule {
	return &MatchingRule{rule_index: index, selector: selector_from_text(text), cascade_origin: .author}
}

// Every matching nonempty attribute value pattern must contain these pairs.
// ASCII folding and hash collisions only admit extra candidates. The ordinary
// matcher still decides operators, case, namespaces and the whole selector.
fn attribute_bucket_pattern_might_match(value string, pattern string, mut pairs AttributeBucketBytePairs) bool {
	if pattern.len < 2 { return true }
	if pattern.len > value.len { return false }
	return !unordered_attribute_pairs_impossible(value, attribute_bucket_pair_hash(pattern[0], pattern[1]),
		attribute_bucket_pair_hash(pattern[pattern.len - 2], pattern[pattern.len - 1]), mut pairs)
}

fn test_attribute_pair_filter_admits_every_borrowed_byte_substring_and_ascii_fold() {
	mut bytes := []u8{}
	for i in 0 .. 256 { bytes << u8(i) }
	value := bytes.bytestr()
	mut pairs := AttributeBucketBytePairs{}
	assert attribute_bucket_pattern_might_match(value, '', mut pairs)
	assert attribute_bucket_pattern_might_match(value, 'x', mut pairs)
	assert !pairs.ready
	for start in 0 .. 255 {
		for size in 2 .. 34 {
			if start + size > value.len { continue }
			pattern := unsafe { value.substr_unsafe(start, start + size) }
			assert attribute_bucket_pattern_might_match(value, pattern, mut pairs)
			assert attribute_bucket_pattern_might_match(value, to_ascii_lowercase(pattern), mut pairs)
		}
	}
	for text in ['CAFÉ\x00İ', 'aBc-DeF', 'é中É'] {
		mut current := AttributeBucketBytePairs{}
		assert attribute_bucket_pattern_might_match(text, text, mut current)
		assert attribute_bucket_pattern_might_match(text, to_ascii_lowercase(text), mut current)
	}
}

fn test_attribute_pair_collisions_are_only_false_positives_and_lengths_stay_live() {
	mut pairs := AttributeBucketBytePairs{}
	assert !attribute_bucket_pattern_might_match('ab', 'abc', mut pairs)
	assert !pairs.ready
	assert attribute_bucket_pattern_might_match('ab', 'AB', mut pairs)
	mut collision := ''
	for a in 0 .. 256 {
		for b in 0 .. 256 {
			candidate := [u8(a), u8(b)].bytestr()
			if !equals_ignoring_ascii_case(candidate, 'ab')
				&& attribute_bucket_pair_hash(u8(a), u8(b)) == attribute_bucket_pair_hash(`a`, `b`) {
				collision = candidate
				break
			}
		}
		if collision.len > 0 { break }
	}
	assert collision.len == 2
	assert attribute_bucket_pattern_might_match('ab', collision, mut pairs)
	assert !selector_string_contains('ab', collision, .case_insensitive)
	mut absent := AttributeBucketBytePairs{}
	assert !attribute_bucket_pattern_might_match('abc', 'xy', mut absent)
	mut empty := AttributeBucketBytePairs{}
	assert !attribute_bucket_pattern_might_match('', 'ab', mut empty)
}

fn test_attribute_pair_filter_keeps_dynamic_scoped_and_namespace_sensitive_rules() {
	for text in ['[data-x*=absent]:hover', '[data-x*=absent]:is(div)', '[data-x*=absent]:not(.x)',
		'[data-x*=absent]:has(span)', 'main [data-x*=absent]', '[data-x*=absent] + div',
		'[data-x*=absent]::before', '[data-x*=absent]::part(label)', '::slotted([data-x*=absent])',
		'[*|data-x*=absent]', '[DATA-X*=absent]', '[data-x]', '[data-x*=a]', '[data-x=""]'] {
		mut pairs := AttributeBucketBytePairs{}
		assert !attribute_bucket_rule_is_impossible(pair_bucket_rule(1, text), 'data-x', 'content', mut pairs), text
	}
	for kind in 0 .. 5 {
		mut rule := pair_bucket_rule(1, '[data-x*=absent]')
		match kind {
			0 { rule.scope_rule = &CSSRule{} }
			1 { rule.container_rule = &CSSRule{} }
			2 { rule.slotted = true }
			3 { rule.contains_part_pseudo_element = true }
			else { rule.contains_pseudo_element = true }
		}
		mut pairs := AttributeBucketBytePairs{}
		assert !attribute_bucket_rule_is_impossible(rule, 'data-x', 'content', mut pairs)
	}
	mut pairs := AttributeBucketBytePairs{}
	assert attribute_bucket_rule_is_impossible(pair_bucket_rule(1, 'div[data-x*=absent]'), 'data-x', 'content', mut pairs)
}

fn test_attribute_pair_filter_reads_mutated_selector_payloads_and_multiple_requirements() {
	mut rule := pair_bucket_rule(1, 'div[data-x*=absent][data-other*=absent]')
	mut pairs := AttributeBucketBytePairs{}
	assert attribute_bucket_rule_is_impossible(rule, 'data-x', 'content', mut pairs)
	mut compounds := rule.selector.compound_selectors()
	compounds[0].simple_selectors[1] = SimpleSelector.with_attribute(.attribute, SelectorAttribute{
		match_type: .contains_string
		qualified_name: SelectorQualifiedName{name: SelectorName.new('data-x')}
		value: 'tent'
	})
	assert !attribute_bucket_rule_is_impossible(rule, 'data-x', 'content', mut pairs)
	rule.selector = selector_from_text('div[data-x*=absent]:hover')
	assert !attribute_bucket_rule_is_impossible(rule, 'data-x', 'content', mut pairs)
	rule.selector = selector_from_text('[data-x*=tent][data-x*=absent]')
	assert attribute_bucket_rule_is_impossible(rule, 'data-x', 'content', mut pairs)
}

fn pair_bucket_compare_with_matcher(computer &StyleComputer, scope &StyleScope, element &dom.Element, rules []&MatchingRule) {
	mut expected := []&MatchingRule{}
	mut attempted := PseudoClassBitmap{}
	for rule in rules {
		mut context := MatchContext{collect_per_element_selector_involvement_metadata: true}
		if matches(rule.selector, element, none, mut context, none, none, .normal, none) { expected << rule }
		attempted.merge(context.attempted_pseudo_class_matches)
	}
	mut actual_attempted := PseudoClassBitmap{}
	actual := style_computer_collect_matching_rules_in_scope(computer, dom.AbstractElement.new(element, none), .author, mut actual_attempted, none, scope)
	assert actual.len == expected.len
	for i, rule in expected { assert voidptr(actual[i].rule) == voidptr(rule) }
	for pseudo in [PseudoClass.hover, .active, .focus] {
		assert actual_attempted.get(pseudo) == attempted.get(pseudo)
	}
}

fn test_attribute_pair_collection_matches_full_oracle_with_live_values_duplicates_and_attempts() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	mut target := document.create_element('div')!
	mut scope := css_style_scope_for_document(document)
	scope.populate_new_rule_cache()
	mut cache := scope.rule_cache_for_cascade_origin(.author, none) or { panic('no cache') }
	mut rules := []&MatchingRule{}
	for i, text in ['[data-x="Alpha two en-US"]', '[data-x~=two]', '[data-x*=pha]',
		'[data-x^=Alpha]', '[data-x$=US]', '[data-x|=en]', '[data-x*=ALPHA i]',
		'[data-x*=absent]', '[data-x=""]', '[data-x*=""]', '[data-x]',
		'[data-x*=absent]:hover', '[data-x*=absent]:active', '[data-x*=absent]:focus'] {
		rules << pair_bucket_rule(uint(i), text)
	}
	rules << rules[2]
	cache.rules_by_attribute_name['data-x'] = rules
	computer := StyleComputer.new(document)
	for value in ['Alpha two en-US', '', 'en-US', 'absent', 'alpha', 'a'.repeat(512), 'a'.repeat(513)] {
		target.set_attribute_value('data-x', value)
		pair_bucket_compare_with_matcher(computer, scope, target, rules)
		gc_collect()
	}
	target.remove_attribute('data-x')
	pair_bucket_compare_with_matcher(computer, scope, target, rules)
	// Late bucket growth, clearing and mutation never reuse stale summaries.
	cache.rules_by_attribute_name['data-x'] = [rules[2]]
	target.set_attribute_value('data-x', 'Alpha')
	pair_bucket_compare_with_matcher(computer, scope, target, [rules[2]])
	cache.rules_by_attribute_name['data-x'] = []&MatchingRule{}
	pair_bucket_compare_with_matcher(computer, scope, target, []&MatchingRule{})
}

fn test_attribute_pair_collection_uses_matcher_attribute_identity_in_html_svg_and_xml() {
	for html_document in [true, false] {
		mut document := dom.Document.create(dom.url_about_blank())
		defer { document.finalize() }
		document.set_document_type(if html_document { .html } else { .xml })
		for namespace in [dom.namespace_html_uri, 'http://www.w3.org/2000/svg'] {
			mut target := document.create_element_ns(namespace, 'g')!
			target.set_attribute_value('data-x', 'plain')
			target.set_attribute_ns_for_bindings('urn:a', 'a:data-x', 'namespaced')!
			target.set_attribute_value('type', 'TeXt')
			mut scope := css_style_scope_for_document(document)
			scope.populate_new_rule_cache()
			mut cache := scope.rule_cache_for_cascade_origin(.author, none) or { panic('no cache') }
			mut rules := []&MatchingRule{}
			for i, text in ['[data-x*=plain]', '[data-x*=absent]', '[*|data-x*=namespaced]',
				'[|data-x*=plain]', '[DATA-X*=plain]', '[data-x*=PLAIN i]', '[data-x]', '[data-x*=la]'] {
				rules << pair_bucket_rule(uint(i), text)
			}
			cache.rules_by_attribute_name['data-x'] = rules
			computer := StyleComputer.new(document)
			pair_bucket_compare_with_matcher(computer, scope, target, rules)
			target.set_attribute_value('data-x', 'changed')
			pair_bucket_compare_with_matcher(computer, scope, target, rules)
			cache.rules_by_attribute_name.delete('data-x')
			mut type_rules := []&MatchingRule{}
			for i, text in ['[type=text]', '[type=text i]', '[type=TeXt s]', '[type=absent]',
				'[type*=ex]', '[type]', '[type*=EX i]', '[*|TYPE=TeXt]'] { type_rules << pair_bucket_rule(uint(i), text) }
			cache.rules_by_attribute_name['type'] = type_rules
			pair_bucket_compare_with_matcher(computer, scope, target, type_rules)
		}
	}
}

fn test_attribute_pair_collection_preserves_live_cascade_after_value_changes() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	mut target := document.create_element_ns(dom.namespace_html_uri, 'div')!
	mut node := unsafe { &dom.Node(document) }
	node.append_child(target.as_node())!
	mut sheet := css_style_sheet_construct(none, document)!
	mut source := ''
	for i in 0 .. 12 { source += 'div[data-x*="needle${i}"] {width:${20 + i}px;}\n' }
	sheet.replace_sync(source)!
	mut list := create_adopted_style_sheets_list(node)
	list.append(sheet)!
	computer := StyleComputer.new(document)
	expectations := ['23px', 'auto', '28px', 'auto', '23px']
	for index, value in ['needle3', 'absent', 'needle8', 'NEEDLE8', 'needle3'] {
		target.set_attribute_value('data-x', value)
		computed := computer.compute_style(dom.AbstractElement.new(target, none))
		assert (computed.property(.width, .no) or { panic('missing width') }).css_text == expectations[index]
	}
	target.remove_attribute('data-x')
	computed := computer.compute_style(dom.AbstractElement.new(target, none))
	assert (computed.property(.width, .no) or { panic('missing width') }).css_text == 'auto'
}

fn test_attribute_pair_collection_prunes_only_proven_false_rules_and_preserves_scope_wrappers() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	mut host := document.create_element_ns(dom.namespace_html_uri, 'div')!
	shadow := host.attach_shadow(dom.ShadowRootInit{mode: .open})!
	mut target := document.create_element('span')!
	target.set_attribute_value('data-x', 'content')
	computer := StyleComputer.new(document)
	mut rules := []&MatchingRule{}
	for i in 0 .. 8 { rules << pair_bucket_rule(uint(i), '[data-x*=absent${i}]') }
	keep := pair_bucket_rule(8, '[data-x*=tent]')
	rules << keep
	rules << keep
	abstract := dom.AbstractElement.new(target, none)
	mut collected := []ScopedMatchingRule{}
	style_scope_add_attribute_bucket_rules_to_run(computer, abstract, 'data-x', rules, shadow, shadow, none, mut collected)
	assert collected.len == if retain_attribute_bucket_candidates { 10 } else { 2 }
	for i, scoped in collected {
		assert voidptr(scoped.rule) == voidptr(if retain_attribute_bucket_candidates { rules[i] } else { keep })
		assert voidptr(scoped.shadow_root or { panic('lost shadow scope') }) == voidptr(shadow)
	}
	// Small buckets, unbounded values and pseudo-element queries stay on the
	// original collector, including public rule-hint behavior.
	for count in [7, 10] {
		if count == 10 { target.set_attribute_value('data-x', 'x'.repeat(513)) }
		mut original := []ScopedMatchingRule{}
		mut filtered := []ScopedMatchingRule{}
		style_scope_add_rules_to_run(computer, abstract, rules[..count], shadow, shadow, none, mut original)
		style_scope_add_attribute_bucket_rules_to_run(computer, abstract, 'data-x', rules[..count], shadow, shadow, none, mut filtered)
		assert original.len == filtered.len
		for i, rule in original { assert voidptr(filtered[i].rule) == voidptr(rule.rule) }
	}
	target.set_attribute_value('data-x', 'content')
	for rule in rules {
		mut writable := unsafe { &MatchingRule(rule) }
		writable.selector = selector_from_text('[data-x*=absent]::before')
		writable.contains_pseudo_element = true
		writable.pseudo_element = PseudoElement.before
	}
	pseudo := dom.AbstractElement.new(target, dom.PseudoElement.before)
	mut original := []ScopedMatchingRule{}
	mut filtered := []ScopedMatchingRule{}
	style_scope_add_rules_to_run(computer, pseudo, rules, shadow, shadow, none, mut original)
	style_scope_add_attribute_bucket_rules_to_run(computer, pseudo, 'data-x', rules, shadow, shadow, none, mut filtered)
	assert original.len == 10 && filtered.len == 10
	for i, rule in original { assert voidptr(filtered[i].rule) == voidptr(rule.rule) }
}

fn test_recorded_attribute_bucket_summaries_answer_like_the_live_selector_walk() {
	selectors := ['[data-x*=absent]', '[data-x^=Alpha]', '[data-x$=US]', '[data-x="Alpha two"]',
		'[data-x~=two]', '[data-x|=en]', '[data-x*=ALPHA i]', '[data-x*=ab]', '[data-x*=a]',
		'[data-x=""]', '[data-x]', 'div[data-x*=absent]', 'div.c#i[data-x*=absent]',
		'*[data-x*=tent][data-x*=absent]', '[data-x*=absent][data-other*=absent]',
		'[data-x*=absent]:hover', '[data-x*=absent]:is(div)', 'main [data-x*=absent]',
		'[*|data-x*=absent]', '[DATA-X*=absent]', '[data-x*=absent]::before']
	values := ['', 'a', 'ab', 'content', 'Alpha two en-US', 'absent', 'ABSENT', 'x'.repeat(40)]
	for text in selectors {
		for name in ['data-x', 'DATA-X'] {
			for kind in 0 .. 6 {
				mut rule := pair_bucket_rule(1, text)
				match kind {
					0 {}
					1 { rule.scope_rule = &CSSRule{} }
					2 { rule.container_rule = &CSSRule{} }
					3 { rule.slotted = true }
					4 { rule.contains_part_pseudo_element = true }
					else { rule.contains_pseudo_element = true }
				}
				summary := attribute_bucket_summary(rule, name)
				assert summary.describes(rule), text
				for value in values {
					mut live_pairs := AttributeBucketBytePairs{}
					mut summary_pairs := AttributeBucketBytePairs{}
					assert summary.rule_is_impossible(rule, value, mut summary_pairs) == attribute_bucket_rule_is_impossible(rule,
						name, value, mut live_pairs), '${text} ${name} ${kind} ${value}'
				}
			}
		}
	}
}

fn test_recorded_attribute_bucket_summaries_follow_their_rule_and_selector_storage() {
	mut rule := pair_bucket_rule(1, '[data-x*=absent]')
	summary := attribute_bucket_summary(rule, 'data-x')
	assert summary.describes(rule)
	assert !summary.describes(pair_bucket_rule(1, '[data-x*=absent]'))
	rule.selector = selector_from_text('[data-x*=tent]')
	assert !summary.describes(rule)
}

fn attribute_bucket_collected_indexes(computer &StyleComputer, scope &StyleScope, element &dom.Element) []uint {
	mut attempted := PseudoClassBitmap{}
	mut indexes := style_computer_collect_matching_rules_in_scope(computer, dom.AbstractElement.new(element,
		none), .author, mut attempted, none, scope).map(it.rule.rule_index)
	indexes.sort()
	return indexes
}

fn attribute_bucket_oracle_indexes(element &dom.Element, rules []&MatchingRule) []uint {
	mut indexes := []uint{}
	for rule in rules {
		mut context := MatchContext{collect_per_element_selector_involvement_metadata: true}
		if matches(rule.selector, element, none, mut context, none, none, .normal, none) {
			indexes << rule.rule_index
		}
	}
	indexes.sort()
	return indexes
}

fn test_attribute_buckets_built_by_the_rule_cache_collect_like_the_full_matcher() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	mut target := document.create_element('a')!
	mut scope := css_style_scope_for_document(document)
	scope.populate_new_rule_cache()
	mut cache := scope.rule_cache_for_cascade_origin(.author, none) or { panic('no cache') }
	mut rules := []&MatchingRule{}
	for i, text in ['[href^="https://ads.example/"]', '[href*="/afu.php"]', '[href^="item?id="]',
		'[href$=".pdf"]', '[href="from?site=example.com"]', '[href*=ITEM i]', '[href]', '[href*=x]',
		'[href^="https://news.example/"]:hover', 'div [href*=item]', '[href^="//look.example/offer"]',
		'[href*=tem][href*=absent]', '[href~=two]', '[href|=en]'] {
		rule := pair_bucket_rule(uint(i), text)
		rules << rule
		cache.add_rule(rule, none, false)
	}
	bucket := cache.rules_by_attribute_name['href'] or { panic('no href bucket') }
	assert bucket.len >= 8
	assert cache.attribute_bucket_summaries_['href'] or { panic('no summaries') }.len == bucket.len
	computer := StyleComputer.new(document)
	values := ['item?id=46242321', 'https://ads.example/x', 'https://ADS.example/', 'from?site=example.com',
		'/afu.php?x', 'doc.pdf', 'en-US', 'one two three', '', 'x'.repeat(600)]
	for value in values {
		target.set_attribute_value('href', value)
		assert attribute_bucket_collected_indexes(computer, scope, target) == attribute_bucket_oracle_indexes(target,
			rules), value
	}
	// A replaced selector no longer matches its recorded summary.
	rules[1].selector = selector_from_text('[href*=tem]')
	rules[2].selector = selector_from_text('[href^="absent"]')
	for value in values {
		target.set_attribute_value('href', value)
		assert attribute_bucket_collected_indexes(computer, scope, target) == attribute_bucket_oracle_indexes(target,
			rules), value
	}
	target.remove_attribute('href')
	assert attribute_bucket_collected_indexes(computer, scope, target) == attribute_bucket_oracle_indexes(target,
		rules)
}

fn test_anchored_attribute_pairs_reject_misplaced_matches_and_keep_ascii_folds() {
	for i, selector in ['[href^="abCD" i]', '[href$="abCD" i]', '[href="abCD" i]', '[href|="abCD" i]'] {
		rule := pair_bucket_rule(1, selector)
		summary := attribute_bucket_summary(rule, 'href')
		miss := ['xABcd', 'ABcdx', 'ABcdABcd', 'ABcdx'][i]
		hit := ['ABcdx', 'xABcd', 'ABcd', 'ABcd-x'][i]
		mut pairs := AttributeBucketBytePairs{}
		assert summary.rule_is_impossible(rule, miss, mut pairs) == positional_attribute_pairs
		assert attribute_bucket_rule_is_impossible(rule, 'href', miss, mut pairs) == positional_attribute_pairs
		if positional_attribute_pairs && !trace_positional_attribute_pairs { assert !pairs.ready }
		for value in [hit, 'ABcd'] {
			mut current := AttributeBucketBytePairs{}
			assert !summary.rule_is_impossible(rule, value, mut current)
			assert !attribute_bucket_rule_is_impossible(rule, 'href', value, mut current)
		}
	}
}
