module css

import dom
import os

fn extension_document() (&dom.Document, &dom.Element) {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_document_type(.html)
	mut html := document.create_element('html') or { panic(err) }
	mut head := document.create_element('head') or { panic(err) }
	mut body := document.create_element('body') or { panic(err) }
	mut document_node := document.as_node()
	document_node.append_child(html.as_node()) or { panic(err) }
	mut html_node := html.as_node()
	html_node.append_child(head.as_node()) or { panic(err) }
	html_node.append_child(body.as_node()) or { panic(err) }
	return document, head
}

fn extension_style(document &dom.Document, text string) &dom.Element {
	mut owner := document.create_element('style') or { panic(err) }
	mut owner_node := owner.as_node()
	owner_node.append_child(document.create_text_node(text).as_node()) or { panic(err) }
	return owner
}

fn extension_add_sheet(document &dom.Document, head &dom.Element, text string) &dom.Element {
	owner := extension_style(document, text)
	mut head_node := head.as_node()
	head_node.append_child(owner.as_node()) or { panic(err) }
	return owner
}

fn extension_author_sheets(scope &StyleScope) int {
	return scope.stylesheets_for_cascade_origin(.author).len
}

// Matching sorts candidates by specificity, scope proximity, sheet index and
// rule index, so a bucket is compared as a set of rules. Sheet indexes are
// checked separately: they must follow the sheets' cascade order.
fn extension_rules(label string, rules []&MatchingRule, mut out []string) {
	mut parts := []string{}
	for rule in rules {
		identity := if owner := rule.rule { u64(voidptr(owner)) } else { u64(0) }
		sheet := if owner := rule.sheet { u64(voidptr(owner)) } else { u64(0) }
		parts << '${identity}:${sheet}:${rule.rule_index}:${rule.specificity}:${rule.pseudo_element}:${rule.contains_pseudo_element}'
	}
	parts.sort()
	out << '${label}=[${parts.join(' ')}]'
}

fn extension_collect_indexes(cache &RuleCache, mut indexes map[u64]uint) {
	for rules in [cache.root_rules, cache.other_rules] {
		for rule in rules { extension_note_index(rule, mut indexes) }
	}
	for _, rules in cache.rules_by_id { for rule in rules { extension_note_index(rule, mut indexes) } }
	for _, rules in cache.rules_by_class { for rule in rules { extension_note_index(rule, mut indexes) } }
	for _, rules in cache.rules_by_tag_name { for rule in rules { extension_note_index(rule, mut indexes) } }
	for _, rules in cache.rules_by_attribute_name { for rule in rules { extension_note_index(rule, mut indexes) } }
}

fn extension_note_index(rule &MatchingRule, mut indexes map[u64]uint) {
	sheet := rule.sheet or { return }
	key := u64(voidptr(sheet))
	if existing := indexes[key] {
		assert existing == rule.style_sheet_index, 'one index per sheet'
	}
	indexes[key] = rule.style_sheet_index
}

// Every author sheet's rules carry one index, increasing in cascade order.
fn extension_check_index_order(scope &StyleScope) {
	cache := scope.rule_cache or { panic('no rule cache') }
	mut indexes := map[u64]uint{}
	extension_collect_indexes(cache.author_rule_cache.main, mut indexes)
	for _, layer in cache.author_rule_cache.by_layer { extension_collect_indexes(layer, mut indexes) }
	mut last := i64(-1)
	for sheet in scope.stylesheets_for_cascade_origin(.author) {
		index := indexes[u64(voidptr(sheet))] or { continue }
		assert i64(index) > last, 'sheet indexes follow cascade order'
		last = i64(index)
	}
}

fn extension_bucket_map(label string, buckets map[string][]&MatchingRule, mut out []string) {
	mut keys := buckets.keys()
	keys.sort()
	for key in keys {
		extension_rules('${label}.${key}', buckets[key], mut out)
	}
}

fn extension_rule_cache(label string, cache &RuleCache, mut out []string) {
	extension_bucket_map('${label}.id', cache.rules_by_id, mut out)
	extension_bucket_map('${label}.class', cache.rules_by_class, mut out)
	extension_bucket_map('${label}.tag', cache.rules_by_tag_name, mut out)
	extension_bucket_map('${label}.attribute', cache.rules_by_attribute_name, mut out)
	for pseudo, rules in cache.rules_by_pseudo_element {
		extension_rules('${label}.pseudo.${pseudo}', rules, mut out)
	}
	extension_rules('${label}.root', cache.root_rules, mut out)
	extension_rules('${label}.slotted', cache.slotted_rules, mut out)
	extension_rules('${label}.part', cache.part_rules, mut out)
	extension_rules('${label}.other', cache.other_rules, mut out)
	mut keyframes := cache.rules_by_animation_keyframes.keys()
	keyframes.sort()
	out << '${label}.keyframes=${keyframes}'
	if cache.disjunctive_subject_masks_ != unsafe { nil } {
		masks := cache.disjunctive_subject_masks_
		out << '${label}.masks=${masks.bits}:${masks.rules.len}'
	}
	for slot in 0 .. pseudo_subject_type_count {
		pseudo := unsafe { PseudoElement(slot) }
		index := cache.indexed_pseudo_subject_target(pseudo)
		if index == unsafe { nil } { continue }
		extension_rule_cache('${label}.subject.${pseudo}', index, mut out)
	}
}

fn extension_snapshot(scope &StyleScope) []string {
	mut out := []string{}
	cache := scope.rule_cache or { panic('no rule cache') }
	for label, caches in {
		'author': cache.author_rule_cache
		'user':   cache.user_rule_cache
		'ua':     cache.user_agent_rule_cache
	} {
		extension_rule_cache('${label}.main', caches.main, mut out)
		mut layers := caches.by_layer.keys()
		layers.sort()
		for layer in layers {
			extension_rule_cache('${label}.layer.${layer}', caches.by_layer[layer] or { panic('layer') }, mut out)
		}
	}
	for pseudo_class, pseudo_cache in cache.pseudo_class_rule_cache {
		extension_rule_cache('pseudo_class.${pseudo_class}', pseudo_cache, mut out)
	}
	data := cache.style_invalidation_data
	mut plan_keys := data.invalidation_plans.keys()
	plan_keys.sort()
	for key in plan_keys {
		plan := data.invalidation_plans[key] or { panic('plan') }
		out << 'plan.${key}=${plan.invalidate_self}:${plan.invalidate_whole_subtree}:${plan.descendant_rules.len}:${plan.sibling_rules.len}'
	}
	out << 'has.classes=${data.class_names_used_in_has_selectors.keys().len}:${data.has_selectors_sensitive_to_featureless_subtree_changes}'
	insights := cache.selector_insights
	mut attributes := insights.attribute_value_tests.keys()
	attributes.sort()
	out << 'insights=${insights.has_has_selectors}:${insights.has_local_link_selectors}:${attributes}'
	mut functions := cache.function_rules_by_name.keys()
	functions.sort()
	for name in functions {
		out << 'function.${name}=${cache.function_rules_by_name[name].len}'
	}
	out << 'layers=${cache.qualified_layer_names_in_order}'
	out << 'size_queries=${cache.has_size_container_queries}'
	return out
}

fn extension_complete_build(mut scope StyleScope) []string {
	extension_check_index_order(scope)
	scope.invalidate_rule_cache()
	scope.build_rule_cache_if_needed()
	return extension_snapshot(scope)
}

fn test_appended_sheets_extend_the_rule_cache_like_a_complete_build() {
	mut document, head := extension_document()
	defer { document.finalize() }
	extension_add_sheet(document, head, '.a{color:red} #x{margin:1px} div > p{padding:2px} @media (min-width:1px){.m{color:blue}} @keyframes k{from{opacity:0}} .h:has(.i){color:green} [data-v="1"]{color:red} :is(.p,.q){color:red} @function --f(){result:1px}')
	mut scope := css_style_scope_for_document(document)
	scope.build_rule_cache_if_needed()
	// The tree-order sheet precedes the document's empty view-transition sheet.
	assert extension_author_sheets(scope) == 2
	before := rule_cache_extension_count()

	extension_add_sheet(document, head, '.a{color:green} .b::before{content:"x"} p:hover{color:red} @container (min-width:1px){.c{color:red}} @keyframes k{to{opacity:1}} [data-w]{color:red} :is(.r,.s) span{color:red}')
	extension_add_sheet(document, head, '@function --g(){result:2px} li:first-child{margin:0} .h:has(> .j){color:blue}')
	scope.build_rule_cache_if_needed()
	assert rule_cache_extension_count() == before + 1
	extended := extension_snapshot(scope)
	assert extended == extension_complete_build(mut scope)
	assert extended.any(it.starts_with('author.main.class.a=') && it.count(' ') == 1)
	assert extended.contains('size_queries=true')
}

fn test_rule_cache_indexes_selectors_and_effective_keyframes_in_sheet_order() {
	mut document, head := extension_document()
	defer { document.finalize() }
	extension_add_sheet(document, head, '@keyframes pulse { from { opacity: 0.1 } } .tile { color: red }')
	extension_add_sheet(document, head, '
		@supports (display: block) {
			.tile:is(:hover, :focus) { color: blue }
			@keyframes pulse { from { opacity: 0.5 } }
		}
		@supports (display: nonsense) {
			.tile:active { color: green }
			@keyframes pulse { from { opacity: 0.9 } }
		}
	')
	scope := css_style_scope_for_document(document)
	scope.build_rule_cache_if_needed()
	cache := scope.rule_cache or { panic('missing rule cache') }
	pulse := cache.author_rule_cache.main.rules_by_animation_keyframes['pulse'] or {
		panic('missing effective keyframes')
	}
	start := pulse.keyframes_by_key[0] or { panic('missing start keyframe') }
	opacity := start.properties[.opacity] or { panic('missing opacity') }
	assert opacity.css_text == '0.5'
	for pseudo in [PseudoClass.hover, .focus] {
		pseudo_cache := scope.get_pseudo_class_rule_cache(pseudo) or { panic('missing pseudo cache') }
		tile := pseudo_cache.rules_by_class['tile'] or { panic('missing pseudo selector') }
		assert tile.len == 1
	}
	active_cache := scope.get_pseudo_class_rule_cache(.active) or { panic('missing active cache') }
	assert 'tile' !in active_cache.rules_by_class
}

fn test_appended_invalidation_batch_preserves_published_match_sets() {
	mut document, head := extension_document()
	defer { document.finalize() }
	extension_add_sheet(document, head, '.owner > .before {color:red} .owner + .neighbor {color:red}')
	mut scope := css_style_scope_for_document(document)
	scope.build_rule_cache_if_needed()
	property := InvalidationProperty.class('owner')
	data := scope.style_invalidation_data or { panic('missing initial data') }
	old_plan := data.plan_for_property(property) or { panic('missing initial plan') }
	// Published results can retain value copies of these arrays and sets.
	prior := *old_plan
	mut descendants := []string{}
	mut siblings := []string{}
	for index in 0 .. 64 {
		descendants << '.owner > .child-${index} {color:blue}'
		siblings << '.owner + .next-${index} {color:blue}'
	}
	before := rule_cache_extension_count()
	extension_add_sheet(document, head, descendants.join('\n'))
	extension_add_sheet(document, head, siblings.join('\n'))
	scope.build_rule_cache_if_needed()
	assert rule_cache_extension_count() == before + 1
	updated := data.plan_for_property(property) or { panic('missing extended plan') }
	assert prior.descendant_rules[0].match_set.property_count() == 1
	assert prior.sibling_rules[0].match_set.property_count() == 1
	assert updated.descendant_rules[0].match_set.property_count() == 65
	assert updated.sibling_rules[0].match_set.property_count() == 65
	scope.invalidate_rule_cache()
	scope.build_rule_cache_if_needed()
	rebuilt := scope.style_invalidation_data or { panic('missing rebuilt data') }
	assert data.invalidation_plans.len == rebuilt.invalidation_plans.len
	for key, plan in data.invalidation_plans {
		expected := rebuilt.invalidation_plans[key] or { panic('missing rebuilt plan ${key}') }
		assert invalidation_plans_equal(plan, expected), key
		assert data.invalidation_plan_properties[key] == rebuilt.invalidation_plan_properties[key], key
	}
	assert data.class_names_used_in_has_selectors == rebuilt.class_names_used_in_has_selectors
}

fn test_layered_and_inserted_sheets_extend_and_other_invalidations_build_completely() {
	mut document, head := extension_document()
	defer { document.finalize() }
	first := extension_add_sheet(document, head, '@layer base; .a{color:red}')
	mut scope := css_style_scope_for_document(document)
	scope.build_rule_cache_if_needed()
	before := rule_cache_extension_count()

	// Layered rules join by layer name, and the layer order is taken again
	// from every sheet, as a complete build does.
	extension_add_sheet(document, head, '@layer base{.l{color:red}} @layer theme, base; @layer theme{.t{color:blue}}')
	scope.build_rule_cache_if_needed()
	assert rule_cache_extension_count() == before + 1
	layered := extension_snapshot(scope)
	assert layered.contains("layers=['theme', 'base', '']") || layered.any(it.starts_with('layers=') && it.contains('theme') && it.contains('base'))
	assert layered == extension_complete_build(mut scope)

	// A sheet before the existing ones takes an index below theirs.
	earlier := extension_style(document, '.e{color:red} .a{color:blue}')
	mut head_node := head.as_node()
	head_node.insert_before(earlier.as_node(), first.as_node(), false)
	assert extension_author_sheets(scope) == 4
	scope.build_rule_cache_if_needed()
	assert rule_cache_extension_count() == before + 2
	assert extension_snapshot(scope) == extension_complete_build(mut scope)

	// One between two kept sheets, after a complete build.
	between := extension_style(document, '.a{color:green} li{margin:0}')
	head_node.insert_before(between.as_node(), first.as_node(), false)
	scope.build_rule_cache_if_needed()
	assert rule_cache_extension_count() == before + 3
	assert extension_snapshot(scope) == extension_complete_build(mut scope)

	// Keyframes inserted before kept sheets extend unless a later sheet
	// defines the same name, which processing order would then decide.
	mut extensions := before + 3
	keyframes := extension_style(document, '@keyframes k{from{opacity:0}}')
	head_node.insert_before(keyframes.as_node(), first.as_node(), false)
	scope.build_rule_cache_if_needed()
	if !retain_order_dependent_extension_refusal { extensions++ }
	assert rule_cache_extension_count() == extensions
	assert extension_keyframe_opacity(scope, 'k') == '0'
	assert extension_snapshot(scope) == extension_complete_build(mut scope)
	extension_add_sheet(document, head, '@keyframes shared{from{opacity:0.3}}')
	scope.build_rule_cache_if_needed()
	extensions++
	assert rule_cache_extension_count() == extensions
	shadowed := extension_style(document, '@media all{@keyframes shared{from{opacity:0.6}}} @keyframes other{from{opacity:0.1}}')
	head_node.insert_before(shadowed.as_node(), first.as_node(), false)
	scope.build_rule_cache_if_needed()
	assert rule_cache_extension_count() == extensions
	assert extension_keyframe_opacity(scope, 'shared') == '0.3'
	assert extension_keyframe_opacity(scope, 'other') == '0.1'
	assert extension_snapshot(scope) == extension_complete_build(mut scope)

	// Any other invalidation after an append discards the kept cache.
	extension_add_sheet(document, head, '.z{color:red}')
	scope.invalidate_rule_cache()
	scope.build_rule_cache_if_needed()
	assert rule_cache_extension_count() == extensions
	assert extension_snapshot(scope) == extension_complete_build(mut scope)

	// Two appends before the next build extend once.
	extension_add_sheet(document, head, '.y{color:red}')
	extension_add_sheet(document, head, '.x{color:red}')
	scope.build_rule_cache_if_needed()
	assert rule_cache_extension_count() == extensions + 1
	assert extension_snapshot(scope) == extension_complete_build(mut scope)
}

fn extension_keyframe_opacity(scope &StyleScope, name string) string {
	cache := scope.rule_cache or { panic('missing rule cache') }
	set := cache.author_rule_cache.main.rules_by_animation_keyframes[name] or { panic('missing keyframes ${name}') }
	start := set.keyframes_by_key[0] or { panic('missing start keyframe') }
	return (start.properties[.opacity] or { panic('missing opacity') }).css_text
}

fn test_first_layer_addition_indexes_both_previous_and_new_rules() {
	mut document, head := extension_document()
	defer { document.finalize() }
	extension_add_sheet(document, head, '.first { color: red }')
	mut scope := css_style_scope_for_document(document)
	scope.build_rule_cache_if_needed()
	initial := scope.rule_cache or { panic('missing initial rule cache') }
	lookup := scope.rule_cache_for_cascade_origin(.author, all_layers_rule_cache_name) or {
		panic('missing all-layers lookup')
	}
	assert (voidptr(initial.author_rule_cache.main) == voidptr(lookup)) == !retain_combined_unlayered_rule_cache
	before := rule_cache_extension_count()
	extension_add_sheet(document, head, '@layer theme { .second { color: blue } }')
	scope.build_rule_cache_if_needed()
	assert rule_cache_extension_count() == before + if retain_combined_unlayered_rule_cache { 1 } else { 0 }
	combined := scope.rule_cache_for_cascade_origin(.author, all_layers_rule_cache_name) or {
		panic('missing combined rule cache')
	}
	assert 'first' in combined.rules_by_class
	assert 'second' in combined.rules_by_class
	unlayered := scope.rule_cache_for_cascade_origin(.author, none) or { panic('missing main rule cache') }
	assert 'first' in unlayered.rules_by_class
	assert 'second' !in unlayered.rules_by_class
}

// Pages insert sheets at one place in their head, each before the same
// kept sheet: every insertion halves the remaining index gap.
fn test_repeated_insertions_at_one_place_keep_extending() {
	mut document, head := extension_document()
	defer { document.finalize() }
	fixed := extension_add_sheet(document, head, '.fixed{color:red}')
	mut scope := css_style_scope_for_document(document)
	scope.build_rule_cache_if_needed()
	before := rule_cache_extension_count()
	mut previous := fixed
	for index in 0 .. 18 {
		inserted := extension_style(document, '.inserted-${index}{color:blue} .fixed{color:green}')
		mut head_node := head.as_node()
		head_node.insert_before(inserted.as_node(), fixed.as_node(), false)
		previous = inserted
		scope.build_rule_cache_if_needed()
	}
	assert voidptr(previous) != voidptr(fixed)
	if os.getenv('VOX_RULE_CACHE_SHEET_INDEX_STRIDE') == '' {
		assert rule_cache_extension_count() == before + 18
	}
	assert extension_snapshot(scope) == extension_complete_build(mut scope)
	assert rule_cache_index_stride(3) == rule_cache_sheet_index_stride
	assert u64(rule_cache_index_stride(100000)) * 100001 <= u64(max_u32)
}
