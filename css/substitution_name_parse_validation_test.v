module css

import dom

const substitution_name_ns = 'http://www.w3.org/1999/xhtml'

// The div's computed margin-top after `margin-top: 7px; margin-top: VALUE`.
// A declaration rejected at parse time leaves 7px; any accepted one replaces it.
fn substitution_name_margin_after(value string) string {
	mut doc := dom.Document.create(dom.url_about_blank())
	doc.set_browsing_context(&dom.BrowsingContext{})
	mut html_el := doc.create_element_ns(substitution_name_ns, 'html') or { panic(err) }
	mut div := doc.create_element_ns(substitution_name_ns, 'div') or { panic(err) }
	mut doc_node := unsafe { &dom.Node(doc) }
	doc_node.append_child(html_el.as_node()) or { panic(err) }
	mut html_node := html_el.as_node()
	html_node.append_child(div.as_node()) or { panic(err) }
	add_document_author_style_sheet(doc, 'div { --a: 4px; margin-top: 7px; margin-top: ${value} }')
	return computed_value_for(div, .margin_top) or { panic('no margin-top') }
}

fn test_malformed_var_names_are_rejected_before_the_cascade() {
	for value in ['var(a)', 'var(a, 3px)', 'var(--a b)', 'var(--a b, 3px)', 'var(1px)',
		'var(--a 1)'] {
		assert substitution_name_margin_after(value) == '7px', value
	}
}

fn test_malformed_env_names_are_rejected_before_the_cascade() {
	for value in ['env(1px)', 'env(1px, 3px)', 'env(foo -1, 3px)', 'env(foo 1.5, 3px)',
		'env(foo bar, 3px)', 'env(default, 3px)', 'env(foo 0 -2, 3px)'] {
		assert substitution_name_margin_after(value) == '7px', value
	}
}

fn test_well_formed_substitution_names_still_cascade() {
	assert substitution_name_margin_after('var(--a)') == '4px'
	assert substitution_name_margin_after('var( --a )') == '4px'
	assert substitution_name_margin_after('var(--missing, 3px)') == '3px'
	assert substitution_name_margin_after('var(--a, 3px)') == '4px'
	assert substitution_name_margin_after('env(safe-area-inset-top)') == '0px'
	assert substitution_name_margin_after('env(foo 0 1, 3px)') == '3px'
	assert substitution_name_margin_after('env(foo 0 1)') != '7px'
}
