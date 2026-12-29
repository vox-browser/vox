module css

import dom

fn pseudo_recompute_has_style(element &dom.Element, pseudo dom.PseudoElement) bool {
	target := dom.AbstractElement.new(element, pseudo)
	return target.computed_properties() != none
}

fn pseudo_recompute_color(element &dom.Element, pseudo dom.PseudoElement) string {
	target := dom.AbstractElement.new(element, pseudo)
	bridge := target.computed_properties() or { panic('missing pseudo style') }
	style := computed_properties_from_dom(bridge) or { panic('missing typed pseudo style') }
	value := style.property(.color, .no) or { panic('missing pseudo color') }
	return value.css_text
}

fn test_pseudo_recomputation_refreshes_previous_markers_and_enters_top_layer_backdrops() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_browsing_context(&dom.BrowsingContext{})
	mut root := document.create_element_ns('http://www.w3.org/1999/xhtml', 'html') or { panic(err) }
	mut element := document.create_element_ns('http://www.w3.org/1999/xhtml', 'div') or { panic(err) }
	element.set_attribute_value('id', 'target')
	mut document_node := document.as_node()
	document_node.append_child(root.as_node()) or { panic(err) }
	mut root_node := root.as_node()
	root_node.append_child(element.as_node()) or { panic(err) }
	add_document_author_style_sheet(document, '#target {display:list-item} #target::before{content:"before"} #target::after{content:"after"} #target::marker{color:red} #target[changed]::marker{color:blue} #target::backdrop{background:blue}')
	computer := css_style_computer_for(document)
	mut target := dom.AbstractElement.new(element, none)
	mut changed := false
	_, first := computer.recompute_style_with_invalidation(mut target, &changed)
	assert first.display().is_list_item()
	assert pseudo_recompute_has_style(element, .before)
	assert pseudo_recompute_has_style(element, .after)
	assert pseudo_recompute_has_style(element, .marker)
	assert pseudo_recompute_color(element, .marker) == 'rgb(255, 0, 0)'
	assert !pseudo_recompute_has_style(element, .backdrop)
	element.set_attribute_value('style', 'display:block')
	element.set_attribute_value('changed', '')
	element.in_top_layer = true
	element.rendered_in_top_layer = true
	_, second := computer.recompute_style_with_invalidation(mut target, &changed)
	assert !second.display().is_list_item()
	// Marker style has an implicit initial value even without a marker box.
	// Its previous list-item role must still schedule this recomputation.
	assert pseudo_recompute_color(element, .marker) == 'rgb(0, 0, 255)'
	assert pseudo_recompute_has_style(element, .backdrop)
	assert pseudo_recompute_has_style(element, .before)
	assert pseudo_recompute_has_style(element, .after)
}

fn test_pseudo_admission_keeps_origin_ancestry_and_clears_removed_styles() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_browsing_context(&dom.BrowsingContext{})
	mut root := document.create_element_ns('http://www.w3.org/1999/xhtml', 'html') or { panic(err) }
	mut element := document.create_element_ns('http://www.w3.org/1999/xhtml', 'div') or { panic(err) }
	mut document_node := document.as_node()
	document_node.append_child(root.as_node()) or { panic(err) }
	mut root_node := root.as_node()
	root_node.append_child(element.as_node()) or { panic(err) }
	add_document_author_style_sheet(document, 'html .red::before{content:"before";color:red} html .blue::before{content:"before";color:blue} html .blue::after{content:"after";color:blue}')
	mut computer := css_style_computer_for(document)
	computer.push_ancestor(root)
	defer { computer.pop_ancestor(root) }
	ancestors := computer.ancestor_filter_.buckets.clone()
	mut target := dom.AbstractElement.new(element, none)
	mut changed := false
	for class_name in ['red', 'missing', 'blue', 'missing'] {
		element.set_attribute_value('class', class_name)
		_, _ = computer.recompute_style_with_invalidation(mut target, &changed)
		assert computer.ancestor_filter_.buckets == ancestors
		assert pseudo_recompute_has_style(element, .before) == (class_name != 'missing')
		assert pseudo_recompute_has_style(element, .after) == (class_name == 'blue')
		if class_name == 'red' {
			assert pseudo_recompute_color(element, .before) == 'rgb(255, 0, 0)'
		} else if class_name == 'blue' {
			assert pseudo_recompute_color(element, .before) == 'rgb(0, 0, 255)'
			assert pseudo_recompute_color(element, .after) == 'rgb(0, 0, 255)'
		}
	}
}

fn test_pseudo_recomputation_uses_ancestors_in_document_and_targeted_walks() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	document.set_browsing_context(&dom.BrowsingContext{active_document_: document})
	document.set_navigable(&dom.Navigable{active_document_: document})
	mut root := document.create_element('html')!
	mut target := document.create_element('div')!
	root.set_attribute_value('class', 'outer')
	target.set_attribute_value('class', 'subject')
	mut document_node := document.as_node()
	document_node.append_child(root.as_node())!
	mut root_node := root.as_node()
	root_node.append_child(target.as_node())!
	add_document_author_style_sheet(document,
		'.outer .subject::before { content:"visible"; color:blue }')
	mut computer := css_style_computer_for(document)
	document.update_style()
	assert pseudo_recompute_color(target, .before) == 'rgb(0, 0, 255)'
	assert computer.ancestor_filter_.buckets.all(it == 0)
	mut abstract := dom.AbstractElement.new(target, none)
	mut changed := false
	_, _ = computer.recompute_style_with_invalidation(mut abstract, &changed)
	assert pseudo_recompute_color(target, .before) == 'rgb(0, 0, 255)'
	assert computer.ancestor_filter_.buckets.all(it == 0)
}

fn test_selection_ancestor_filter_tracks_live_ancestors_and_removes_old_style() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_browsing_context(&dom.BrowsingContext{})
	mut root := document.create_element_ns(dom.namespace_html_uri, 'html')!
	mut parent := document.create_element_ns(dom.namespace_html_uri, 'section')!
	child := document.create_element_ns(dom.namespace_html_uri, 'span')!
	mut node := document.as_node()
	node.append_child(root.as_node())!
	mut root_node := root.as_node()
	root_node.append_child(parent.as_node())!
	mut parent_node := parent.as_node()
	parent_node.append_child(child.as_node())!
	add_document_author_style_sheet(document, '.missing ::selection {color:blue} .selected ::selection {color:red}')
	_ = css_style_computer_for(document)
	document.update_style()
	assert !pseudo_recompute_has_style(child, .selection)
	parent.set_attribute_value('class', 'selected')
	document.update_style()
	assert pseudo_recompute_has_style(child, .selection)
	assert pseudo_recompute_color(child, .selection) == 'rgb(255, 0, 0)'
	parent.remove_attribute('class')
	document.update_style()
	assert !pseudo_recompute_has_style(child, .selection)
	add_document_author_style_sheet(document, '::selection {color:blue}')
	document.set_needs_full_style_update(true)
	document.update_style()
	assert pseudo_recompute_has_style(child, .selection)
	assert pseudo_recompute_color(child, .selection) == 'rgb(0, 0, 255)'
}

fn test_fresh_generated_pseudo_preflight_keeps_queries_and_live_content_changes() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	document.set_browsing_context(&dom.BrowsingContext{})
	mut root := document.create_element('html')!
	mut element := document.create_element('div')!
	mut document_node := document.as_node()
	document_node.append_child(root.as_node())!
	mut root_node := root.as_node()
	root_node.append_child(element.as_node())!
	add_document_author_style_sheet(document,
		'div::before,div::after{padding:7px} .active div::before{content:"on";--tone:red}' +
		'div[data-on=yes]::after{content:"after";--tone:blue}')
	mut computer := css_style_computer_for(document)
	mut target := dom.AbstractElement.new(element, none)
	mut changed := false
	for active in [false, true, false] {
		root.set_attribute_value('class', if active { 'active' } else { 'idle' })
		element.set_attribute_value('data-on', if active { 'yes' } else { 'no' })
		computer.push_ancestor(root)
		_, _ = computer.recompute_style_with_ancestor_filter(mut target, &changed, true)
		computer.pop_ancestor(root)
		assert !element.needs_style_update()
		for kind in [dom.PseudoElement.before, .after] {
			pseudo := dom.AbstractElement.new(element, kind)
			assert (pseudo.computed_properties() != none) == active
			assert (pseudo.get_custom_property('--tone') != none) == active
			if !active {
				queried := computer.compute_style(pseudo)
				assert queried.property(.padding_top, .no)?.css_text == '7px'
			}
		}
	}
}

fn test_generated_pseudo_ancestor_filter_tracks_parent_changes_and_other_rules() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_browsing_context(&dom.BrowsingContext{})
	mut root := document.create_element_ns('http://www.w3.org/1999/xhtml', 'html')!
	mut link := document.create_element_ns('http://www.w3.org/1999/xhtml', 'a')!
	mut document_node := document.as_node()
	document_node.append_child(root.as_node())!
	mut root_node := root.as_node()
	root_node.append_child(link.as_node())!
	add_document_author_style_sheet(document, '.card a::before, .other a::after {content:"label"} .card a::after {content:"card"}')
	mut computer := css_style_computer_for(document)
	mut target := dom.AbstractElement.new(link, none)
	mut changed := false
	for name in ['outside', 'card', 'other', 'outside'] {
		root.set_attribute_value('class', name)
		computer.push_ancestor(root)
		_, _ = computer.recompute_style_with_ancestor_filter(mut target, &changed, true)
		computer.pop_ancestor(root)
		assert pseudo_recompute_has_style(link, .before) == (name == 'card')
		assert pseudo_recompute_has_style(link, .after) == (name != 'outside')
	}
}

fn test_pseudo_custom_data_cleared_on_candidate_miss_and_failed_creation() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_browsing_context(&dom.BrowsingContext{})
	mut element := document.create_element_ns('http://www.w3.org/1999/xhtml', 'div')!
	mut document_node := document.as_node()
	document_node.append_child(element.as_node())!
	// Removing the class drops the before candidate. After still has a
	// matching declaration, but content:none prevents its creation.
	add_document_author_style_sheet(document,
		'div::after{content:none;--label:inactive}' +
		'.on::before,.on::after{content:"label";--label:active}')
	computer := css_style_computer_for(document)
	mut target := dom.AbstractElement.new(element, none)
	mut changed := false
	for active in [true, false, true, false] {
		element.set_attribute_value('class', if active { 'on' } else { 'off' })
		_, _ = computer.recompute_style_with_invalidation(mut target, &changed)
		for kind in [dom.PseudoElement.before, .after] {
			pseudo := dom.AbstractElement.new(element, kind)
			assert (pseudo.computed_properties() != none) == active
			assert (pseudo.custom_property_data() != none) == active
		}
	}
}
