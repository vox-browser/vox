module css

import dom

fn static_has_oracle(selector Selector, anchor &dom.Element, fast bool) (bool, PseudoClassBitmap) {
	mut context := MatchContext{
		inside_has_argument_match: true
		collect_per_element_selector_involvement_metadata: true
		has_result_cache: unsafe { nil }
	}
	if fast {
		compound := static_has_descendant_compound(selector, none, context) or { panic('ineligible') }
		return has_static_matching_descendant(compound, anchor.as_node(), mut context), context.attempted_pseudo_class_matches
	}
	// This relative matcher invokes the ordinary per-element matching algorithm
	// without entering the specialized descendant-search entry point.
	mut pending := anchor.as_node().children.clone()
	for pending.len > 0 {
		node := pending[0]
		pending.delete(0)
		if element := node.as_element() {
			mut mutable_element := unsafe { &dom.Element(element) }
			mutable_element.set_in_has_scope(true)
			if matches(selector, element, none, mut context, none, none, .relative, anchor) {
				return true, context.attempted_pseudo_class_matches
			}
		}
		pending.prepend(node.children)
	}
	return false, context.attempted_pseudo_class_matches
}

fn test_static_has_descendants_preserve_matches_tree_order_and_involvement() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	mut anchor := document.create_element('section')!
	mut branch := document.create_element('div')!
	mut match_node := document.create_element('span')!
	match_node.set_attribute_value('class', 'flag')
	match_node.set_attribute_value('data-x', 'yes')
	mut later := document.create_element('span')!
	mut rootnode := anchor.as_node()
	rootnode.append_child(branch.as_node())!
	mut branch_node := branch.as_node()
	branch_node.append_child(document.create_text_node('before').as_node())!
	branch_node.append_child(match_node.as_node())!
	rootnode.append_child(later.as_node())!
	for text in ['.flag', '.flag[data-x="yes"]', '[data-x]', '[data-missing]', 'SPAN.flag', '.missing'] {
		selector := parse_selector_with_parser(':has(${text})', map[string]bool{})?.selectors[0].compound_selectors()[0].simple_selectors[0].pseudo_class().argument_selector_list.selectors[0]
		mut elements := [branch, match_node, later]
		for fast in [false, true] {
			for mut element in elements { element.set_in_has_scope(false) }
			matched, attempts := static_has_oracle(selector, anchor, fast)
			assert matched == !text.contains('missing')
			assert attempts == PseudoClassBitmap{}
			assert branch.in_has_scope && match_node.in_has_scope
			assert later.in_has_scope == !matched
		}
	}
}

fn static_has_test_selector(text string) Selector {
	return parse_selector_with_parser(':has(${text})', map[string]bool{}) or { panic(text) }.selectors[0].compound_selectors()[0].simple_selectors[0].pseudo_class().argument_selector_list.selectors[0]
}

// Within a style pass, each node's "has a matching descendant" answer is
// shared by every anchor above it. Anchors evaluated in either order through
// one pass cache agree with the plain walk, including the has-scope marks.
fn test_static_has_descendant_memo_matches_plain_walks_for_nested_anchors() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	mut outer := document.create_element('section')!
	mut mid := document.create_element('div')!
	mut inner := document.create_element('div')!
	mut flag := document.create_element('span')!
	flag.set_attribute_value('class', 'flag')
	mut later := document.create_element('span')!
	mut outer_node := outer.as_node()
	outer_node.append_child(mid.as_node())!
	outer_node.append_child(later.as_node())!
	mut mid_node := mid.as_node()
	mid_node.append_child(inner.as_node())!
	mut inner_node := inner.as_node()
	inner_node.append_child(flag.as_node())!
	mut elements := [mid, inner, flag, later]
	for text in ['.flag', '.flag:where(*)', ':is(.flag, [data-missing])', '.missing:where(*)', 'span:is(.flag)'] {
		selector := static_has_test_selector(text)
		mut probe := MatchContext{ has_result_cache: unsafe { nil } }
		eligible := static_has_descendant_compound(selector, none, probe) != none
		assert eligible == (text == '.flag' || !retain_dynamic_has_where_arguments)
		if !eligible { continue }
		for order in [[inner, mid, outer], [outer, mid, inner]] {
			for mut element in elements { element.set_in_has_scope(false) }
			mut expected := []bool{}
			for anchor in order {
				matched, _ := static_has_oracle(selector, anchor, false)
				expected << matched
			}
			expected_marks := elements.map(it.in_has_scope)
			for mut element in elements { element.set_in_has_scope(false) }
			mut context := MatchContext{
				inside_has_argument_match: true
				collect_per_element_selector_involvement_metadata: true
				has_result_cache: &HasResultCache{}
			}
			compound := static_has_descendant_compound(selector, none, context) or { panic('ineligible') }
			for index, anchor in order {
				assert has_static_matching_descendant(compound, anchor.as_node(), mut context) == expected[index], text
			}
			assert elements.map(it.in_has_scope) == expected_marks, text
		}
	}
	for text in ['.flag:where(:hover)', ':where(.a .b)', '.flag:is(div > span)', ':where(:is(:focus))'] {
		mut probe := MatchContext{ has_result_cache: unsafe { nil } }
		assert static_has_descendant_compound(static_has_test_selector(text), none, probe) == none, text
	}
}

fn test_indexed_has_descendant_matches_remain_scoped_and_live() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	mut anchor := document.create_element('section')!
	mut root := document.as_node()
	root.append_child(anchor.as_node())!
	mut section := anchor.as_node()
	mut row := document.create_element('div')!
	row.set_attribute_value('id', 'row')
	section.append_child(row.as_node())!
	mut link := document.create_element('a')!
	link.set_attribute_value('href', '/commit/1')
	mut branch := row.as_node()
	branch.append_child(link.as_node())!
	text := '#row a[href*="/commit/"]'
	selector := static_has_test_selector(text)
	mut context := MatchContext{inside_has_argument_match: true}
	assert has_indexed_descendant_match(selector, anchor, none, mut context, none) == !retain_full_has_id_walk
	assert !has_indexed_descendant_match(selector, row, none, mut context, none)
	context.collect_per_element_selector_involvement_metadata = true
	assert !has_indexed_descendant_match(selector, anchor, none, mut context, none)
	assert query_selector(root, 'section:has(${text})') != none
	link.set_attribute_value('href', '/tree/')
	assert query_selector(root, 'section:has(${text})') == none
	mut duplicate := document.create_element('div')!
	duplicate.set_attribute_value('id', 'row')
	section.append_child(duplicate.as_node())!
	mut second := duplicate.as_node()
	mut target := document.create_element('a')!
	target.set_attribute_value('href', '/commit/2')
	second.append_child(target.as_node())!
	assert query_selector(root, 'section:has(${text})') != none
	duplicate.set_attribute_value('id', 'renamed')
	assert query_selector(root, 'section:has(${text})') == none
	assert query_selector(root, 'section:has(#renamed a)') != none
}
