module css

import dom

fn independent_query_append(parent &dom.Node, child &dom.Node) {
 mut mutable_parent := unsafe { &dom.Node(parent) }
 mutable_parent.append_child(child) or { panic(err) }
}

fn independent_query_compare(root &dom.Node, text string) {
 selectors := parse_query_selector_list(text) or { panic(text) }
 mut expected := []&dom.Element{}
 query_selector_all_in(root, selectors, mut expected)
 actual := query_selector_all(root, text)
 assert actual.len == expected.len, text
 for index, element in expected { assert voidptr(actual[index]) == voidptr(element), text }
 old_first := query_selector_first_in(root, selectors)
 new_first := query_selector(root, text)
 if first := old_first {
  assert voidptr(new_first or { panic('missing first: '+text) }) == voidptr(first), text
 } else { assert new_first == none, text }
}

fn test_independent_queries_preserve_namespace_case_attributes_and_group_order() {
 for html_document in [false, true] {
  for quirks in [false, true] {
   mut document := dom.Document.create(dom.url_about_blank())
   defer { document.finalize() }
   document.set_document_type(if html_document { dom.DocumentType_.html } else { dom.DocumentType_.xml })
   if quirks { document.set_quirks_mode(.yes) }
   mut root := document.create_element_ns('http://www.w3.org/1999/xhtml', 'div')!
   independent_query_append(document.as_node(),root.as_node())
   for namespace in ['http://www.w3.org/1999/xhtml','http://www.w3.org/2000/svg',''] {
    mut element := document.create_element_ns(namespace, 'linearGradient')!
    element.set_attribute_value('id','TARGET')
    element.set_attribute_value('class','ITEM beta')
    element.set_attribute_value('data-label','Value two')
    element.set_attribute_value_ns('token', 'Name', 'q', 'urn:query')
    independent_query_append(root.as_node(),element.as_node())
   }
   for text in ['*','*|*','|*','linearGradient','lineargradient','*|linearGradient','|linearGradient','#TARGET','#target','.ITEM','.item','[id], [class]','[data-label="Value two"]','[data-label="value two" i]','[data-label~=two]','[data-label^=Value]','[data-label$=two]','[data-label*=lue]','[*|token]','[|token]','linearGradient.ITEM[data-label], #TARGET, *'] {
    selectors := (parse_query_selector_list(text) or { panic(text) })
    assert independent_query_compounds(selectors) != none, text
    independent_query_compare(root.as_node(),text)
   }
  }
 }
}

fn test_independent_queries_observe_live_mutations_and_exclude_shadow_descendants() {
 mut document := dom.Document.create(dom.url_about_blank())
 defer { document.finalize() }
 document.set_document_type(.html)
 mut root := document.create_element('main')!
 independent_query_append(document.as_node(),root.as_node())
 mut host := document.create_element('section')!
 host.set_attribute_value('class','target')
 independent_query_append(root.as_node(),host.as_node())
 shadow := host.attach_shadow(dom.ShadowRootInit{mode:.open})!
 hidden := document.create_element('div')!
 independent_query_append(unsafe { &dom.Node(shadow) },hidden.as_node())
 mut visible := document.create_element('span')!
 independent_query_append(host.as_node(),visible.as_node())
 for _ in 0..3 {
  gc_collect()
  for text in ['*','.target','[data-x], .target','span, section'] { independent_query_compare(root.as_node(),text) }
  assert query_selector_all(root.as_node(),'*').len == 2
  visible.set_attribute_value('class','target')
  visible.set_attribute_value('data-x','present')
 }
 mut host_node := host.as_node()
 host_node.remove_child(visible.as_node())!
 independent_query_compare(root.as_node(),'.target, [data-x]')
 assert query_selector_all(root.as_node(),'*').len == 1
 independent_query_compare(unsafe { &dom.Node(shadow) },'div')
 assert query_selector_all(unsafe { &dom.Node(shadow) },'div').len == 1
}

fn test_independent_queries_leave_relations_and_pseudo_classes_to_full_matcher() {
 mut document := dom.Document.create(dom.url_about_blank())
 defer { document.finalize() }
 root := document.create_element('div')!
 independent_query_append(document.as_node(),root.as_node())
 first := document.create_element('span')!
 second := document.create_element('span')!
 independent_query_append(root.as_node(),first.as_node())
 independent_query_append(root.as_node(),second.as_node())
 for text in ['div > span','span + span','span ~ span',':scope > span','span:first-child','span:not(.missing)','span:is(.missing, span)','span, :last-child','div:has(span)'] {
  assert independent_query_compounds((parse_query_selector_list(text) or { panic(text) })) == none, text
  independent_query_compare(root.as_node(),text)
 }
}

fn test_tag_queries_follow_a_detached_branch_into_a_new_document() {
	mut first := dom.Document.create(dom.url_about_blank())
	defer { first.finalize() }
	mut second := dom.Document.create(dom.url_about_blank())
	defer { second.finalize() }
	first.set_document_type(.html)
	second.set_document_type(.html)
	branch := first.create_element('section')!.as_node()
	inner := first.create_element('div')!.as_node()
	mut matched_image := first.create_element('img')!
	matched_image.set_attribute_value('alt', 'preview')
	independent_query_append(inner, matched_image.as_node())
	independent_query_append(branch, inner)
	assert voidptr(query_selector(branch, 'IMG[alt]')?) == voidptr(matched_image)
	independent_query_append(first.as_node(), branch)

	mut target := second.create_element('main')!.as_node()
	mut other := second.create_element('span')!
	other.set_attribute_value('class', 'other')
	independent_query_append(target, other.as_node())
	independent_query_append(second.as_node(), target)
	if !dom.retain_unpruned_tag_queries {
		assert !other.as_node().subtree_may_match_tag_query(dom.tag_query_bit('img'))
	}
	install_document_selector_query_hook(second)
	target.pre_insert(branch, other.as_node())!
	assert query_selector(first.as_node(), 'img') == none
	assert voidptr(query_selector(target, 'img')?) == voidptr(matched_image)
	for text in ['img', 'IMG[alt], video', '.other, img', '*|K, img'] {
		independent_query_compare(second.as_node(), text)
	}
	list := second.query_selector_all('IMG[alt], span')!
	assert list.length() == 2
	assert voidptr(list.item(0)?) == voidptr(matched_image.as_node())
	target.remove_child(branch)!
	assert query_selector(target, 'img') == none
	assert voidptr(query_selector(branch, 'img')?) == voidptr(matched_image)
}

fn test_independent_tag_filter_keeps_descendants_and_exact_predicates() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	root := document.create_element('section')!
	parent := document.create_element('div')!
	first := document.create_element('span')!
	mut second := document.create_element('span')!
	second.set_attribute_value('data-ready', 'yes')
	independent_query_append(root.as_node(), parent.as_node())
	independent_query_append(parent.as_node(), first.as_node())
	independent_query_append(parent.as_node(), second.as_node())
	for text in ['span', 'span[data-ready]', '|span', '*|span', 'SPAN', 'span, div', '[data-ready]'] {
		independent_query_compare(root.as_node(), text)
	}
	assert voidptr(query_selector(root.as_node(), 'span[data-ready]')?) == voidptr(second)
	assert query_selector_all(root.as_node(), 'span').len == 2
}

fn test_plain_tag_walk_respects_namespace_restrictions_and_additional_conditions() {
	for html in [false, true] {
		mut document := dom.Document.create(dom.url_about_blank())
		defer { document.finalize() }
		document.set_document_type(if html { dom.DocumentType_.html } else { dom.DocumentType_.xml })
		root := document.create_element_ns('http://www.w3.org/1999/xhtml', 'img')!
		independent_query_append(document.as_node(), root.as_node())
		for namespace in ['http://www.w3.org/1999/xhtml', 'http://www.w3.org/2000/svg', ''] {
			child := document.create_element_ns(namespace, 'img')!
			independent_query_append(root.as_node(), child.as_node())
		}
		for text in ['img', '*|img', '|img', 'IMG', 'img.missing', 'img[hidden]', 'img, section'] {
			independent_query_compare(root.as_node(), text)
		}
		assert query_selector_all(root.as_node(), 'img').len == 3
		assert query_selector_all(root.as_node(), '|img').len == 1
	}
}
