module css

import dom

struct InlineStyleFixture {
mut:
	document &dom.Document
	host     &dom.Element
	middle   &dom.Element
	target   &dom.Element
	sibling  &dom.Element
}

const inline_style_fixture_sheet = '.mid{border-left-style:solid;border-left-width:inherit}
.target{width:2em;height:calc(1em + 1px);margin-inline-start:3px;color:var(--tone,blue)}
.sibling{color:green}
@container style(--flag: on){.target{padding-left:9px}}'

// html > div#host > div.mid > span.target, then p.sibling after the host.
fn inline_style_fixture() InlineStyleFixture {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_document_type(.html)
	document.set_browsing_context(&dom.BrowsingContext{})
	mut root := document.create_element_ns(dom.namespace_html_uri, 'html') or { panic(err) }
	mut document_node := document.as_node()
	document_node.append_child(root.as_node()) or { panic(err) }
	mut host := document.create_element_ns(dom.namespace_html_uri, 'div') or { panic(err) }
	mut root_node := root.as_node()
	root_node.append_child(host.as_node()) or { panic(err) }
	mut middle := document.create_element_ns(dom.namespace_html_uri, 'div') or { panic(err) }
	middle.set_attribute_value('class', 'mid')
	mut host_node := host.as_node()
	host_node.append_child(middle.as_node()) or { panic(err) }
	mut target := document.create_element_ns(dom.namespace_html_uri, 'span') or { panic(err) }
	target.set_attribute_value('class', 'target')
	mut middle_node := middle.as_node()
	middle_node.append_child(target.as_node()) or { panic(err) }
	// Plain descendants that only inherit: a whole-subtree pass recomputes them.
	for _ in 0 .. 20 {
		plain := document.create_element_ns(dom.namespace_html_uri, 'b') or { panic(err) }
		middle_node.append_child(plain.as_node()) or { panic(err) }
	}
	mut sibling := document.create_element_ns(dom.namespace_html_uri, 'p') or { panic(err) }
	sibling.set_attribute_value('class', 'sibling')
	root_node.append_child(sibling.as_node()) or { panic(err) }
	add_document_author_style_sheet(document, inline_style_fixture_sheet)
	css_style_computer_for(document)
	document.update_style()
	return InlineStyleFixture{document, host, middle, target, sibling}
}

fn inline_style_fixture_values(element &dom.Element) string {
	style := computed_properties_for_element(element) or { panic('missing style') }
	mut values := []string{}
	for id in [PropertyID.color, .display, .font_size, .width, .height, .border_left_width,
		.margin_left, .margin_right, .padding_left, .direction] {
		values << (style.property(id, .no) or { panic('missing ${id}') }).css_text
	}
	return values.join(' ')
}

// The styles after the pending invalidations, checked against a complete
// style pass over the same tree. Returns the elements recomputed in full
// (the plain descendants only refresh inherited values) and the target's values.
fn (mut fixture InlineStyleFixture) check(label string) (u64, string) {
	before := fixture.document.style_invalidation_counters().element_style_recomputations
	fixture.document.update_style()
	recomputed := fixture.document.style_invalidation_counters().element_style_recomputations - before
	elements := [fixture.host, fixture.middle, fixture.target, fixture.sibling]
	incremental := elements.map(inline_style_fixture_values(it))
	fixture.document.set_needs_full_style_update(true)
	fixture.document.update_style()
	complete := elements.map(inline_style_fixture_values(it))
	for index, value in incremental {
		assert value == complete[index], '${label}: element ${index}'
	}
	return recomputed, incremental[2]
}

// Inline style feeds no selector, so editing it recomputes only its element.
// Its descendants follow through inheritance, `inherit`, font-relative
// lengths, display, writing direction and custom properties.
fn test_inline_style_edits_recompute_their_element_and_reach_dependent_descendants() {
	mut fixture := inline_style_fixture()
	defer { fixture.document.finalize() }
	host := inline_style(fixture.host)
	for edit in [['color', 'rgb(255, 0, 0)'], ['font-size', '20px'], ['border-left-width', '7px'],
		['direction', 'rtl'], ['--tone', 'rgb(1, 2, 3)'], ['--flag', 'on'], ['display', 'none'],
		['display', 'block'], ['font-size', '11px']] {
		host.set_property(edit[0], edit[1])
		recomputed, _ := fixture.check('set ${edit[0]}: ${edit[1]}')
		if edit[0] !in ['display', 'direction', '--tone', '--flag'] {
			assert recomputed <= 3, 'set ${edit[0]}: ${edit[1]}'
		}
	}
	_, target := fixture.check('settled')
	assert target.contains('22px'), target
	assert target.contains('rgb(1, 2, 3)'), target
	assert target.contains('9px'), target
	host.remove_property('font-size')
	host.remove_property('--flag')
	fixture.check('removed')
	host.set_css_text('color: rgb(0, 128, 0); direction: ltr')
	fixture.check('css text')
	fixture.host.set_attribute_value('style', 'font-size: 30px')
	recomputed, after_attribute := fixture.check('attribute')
	assert recomputed <= 3
	assert after_attribute.contains('60px'), after_attribute
}

// `[style]` selectors still see the attribute change itself.
fn test_inline_style_edits_keep_style_attribute_selectors() {
	mut fixture := inline_style_fixture()
	defer { fixture.document.finalize() }
	add_document_author_style_sheet(fixture.document, '[style*="--mark"] .target{width:5px}')
	fixture.document.set_needs_full_style_update(true)
	fixture.check('initial')
	inline_style(fixture.host).set_property('--mark', '1')
	_, target := fixture.check('marked')
	assert target.contains('5px'), target
	inline_style(fixture.host).remove_property('--mark')
	_, unmarked := fixture.check('unmarked')
	assert !unmarked.contains(' 5px'), unmarked
}

// Root font-size edits reach rem and rlh lengths anywhere in the document.
fn test_root_inline_font_size_reaches_root_relative_lengths() {
	mut fixture := inline_style_fixture()
	defer { fixture.document.finalize() }
	add_document_author_style_sheet(fixture.document, '.sibling{width:2rem;height:1rlh}.mid{margin-right:1rem}')
	fixture.document.set_needs_full_style_update(true)
	fixture.check('initial')
	root := fixture.document.document_element() or { panic('missing root') }
	inline_style(root).set_property('font-size', '25px')
	fixture.check('root font size')
	sibling := inline_style_fixture_values(fixture.sibling)
	assert sibling.contains('50px'), sibling
	inline_style(root).set_property('line-height', '40px')
	fixture.check('root line height')
	assert inline_style_fixture_values(fixture.sibling).contains('40px')
}
