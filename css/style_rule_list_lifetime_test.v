module css

import dom
import platform

fn test_leaf_style_rule_exposes_one_live_cssom_list_in_its_native_owner() {
	mut document := dom.Document.create(dom.URL{value: 'https://rule-list.test/'})
	document.enable_native_storage()
	defer {
		document.finalize()
		document.release_native_storage()
	}
	mut allocations := document.enter_native_storage()
	defer { allocations.finish() }
	sheet := parse_css_stylesheet_with_params(ParsingParams{document: document},
		'.leaf { color: red; } .outer { & > a { color: blue; } } .late { color: green; }', none)
	mut leaf := sheet.rules.item(0) or { panic('leaf rule') }
	outer := sheet.rules.item(1) or { panic('outer rule') }
	mut late := sheet.rules.item(2) or { panic('late rule') }
	assert (outer.rules or { panic('existing nested rules') }).length() == 1
	assert leaf.css_text().contains('color: red;')
	$if prealloc {
		assert leaf.rules == none
		assert late.rules == none
	}

	scratch := platform.begin_thread_scratch('leaf CSS rule list request')
	children := leaf.css_rules() or { panic('CSSOM child list') }
	scratch.finish()
	assert children.length() == 0
	assert voidptr(children.owner_rule?) == voidptr(leaf)
	assert voidptr(children.owner_style_sheet?) == voidptr(sheet)
	$if prealloc {
		assert document.native_storage().arena.contains(voidptr(children))
	}
	assert voidptr(leaf.css_rules()?) == voidptr(children)
	assert leaf.insert_rule('& > b { color: blue; }', 0)! == 0
	child := children.item(0) or { panic('inserted rule') }
	assert voidptr(child.parent_rule?) == voidptr(leaf)
	assert voidptr(child.parent_style_sheet?) == voidptr(sheet)
	leaf.delete_rule(0)!
	assert children.length() == 0
	assert voidptr(leaf.css_rules()?) == voidptr(children)

	late.delete_rule(0) or {
		assert err.msg().contains('IndexSizeError')
		assert late.insert_rule('& > a { color: red; }', 0)! == 0
		assert (late.css_rules() or { panic('inserted list') }).length() == 1
		return
	}
	panic('an empty CSS rule list accepted deletion')
}
