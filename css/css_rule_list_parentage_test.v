module css

fn test_rule_list_create_copies_the_callers_vector() {
	original_rule := CSSRule.create(.style)
	replacement := CSSRule.create(.style)
	mut source := [original_rule]
	mut list := CSSRuleList.create(source)
	assert voidptr(source.data) != voidptr(list.rules.data)
	source[0] = replacement
	assert voidptr(list.rules[0]) == voidptr(original_rule)
	list.rules[0] = replacement
	source[0] = original_rule
	assert voidptr(list.rules[0]) == voidptr(replacement)
}

fn test_rule_list_set_owner_rule_updates_existing_children() {
	child := CSSRule.create(.style)
	mut children := CSSRuleList.create([child])
	owner := CSSRule.create(.media)

	children.set_owner_rule(owner)

	assert child.parent_rule? == owner
}

fn test_rule_list_set_parent_style_sheet_updates_existing_children() {
	child := CSSRule.create(.style)
	mut rules := CSSRuleList.create([child])
	sheet := CSSStyleSheet.create(CSSRuleList.create_empty(), MediaList.create_empty(), none)

	rules.set_parent_style_sheet(sheet)
	assert rules.owner_style_sheet? == sheet
	assert child.parent_style_sheet? == sheet

	rules.set_parent_style_sheet(none)
	assert rules.owner_style_sheet == none
	assert child.parent_style_sheet == none
}

fn test_grouping_rule_parent_sheet_updates_child_rule_list() {
	child := CSSRule.create(.style)
	children := CSSRuleList.create([child])
	group := CSSRule.create_grouping(.media, children)
	sheet := CSSStyleSheet.create(CSSRuleList.create([group]), MediaList.create_empty(), none)

	assert children.owner_rule? == group
	assert children.owner_style_sheet? == sheet
	assert child.parent_rule? == group
	assert child.parent_style_sheet? == sheet
}

fn test_cross_origin_sheet_rejects_cssom_access_but_keeps_its_rules_for_styling() {
	mut sheet := CSSStyleSheet.create(CSSRuleList.create_empty(), MediaList.create_empty(), none)
	assert sheet.insert_rule('p { color: red; }', 0)! == 0
	assert sheet.checked_css_rules()!.length() == 1
	sheet.base.origin_clean = false
	if _ := sheet.checked_css_rules() {
		assert false
	} else {
		assert err.msg().starts_with('SecurityError:')
	}
	if _ := sheet.insert_rule('p { color: blue; }', 1) {
		assert false
	} else {
		assert err.msg().starts_with('SecurityError:')
	}
	if _ := sheet.delete_rule(0) {
		assert false
	} else {
		assert err.msg().starts_with('SecurityError:')
	}
	assert sheet.css_rules().length() == 1
}

fn test_detached_grouping_rule_can_insert_a_child() {
	mut group := CSSRule.create_grouping(.media, CSSRuleList.create_empty())
	assert group.parent_style_sheet == none
	assert group.insert_rule('p { color: red; }', 0)! == 0
	rules := group.css_rules() or { panic('missing child rule list') }
	assert rules.length() == 1
	child := rules.rules[0]
	assert voidptr(child.parent_rule or { panic('missing owner rule') }) == voidptr(group)
	assert child.parent_style_sheet == none
}

fn test_inserted_media_children_keep_their_sheet_and_resource_base() {
	base := 'https://styles.test/theme/main.css'
	mut sheet := CSSStyleSheet.create(CSSRuleList.create_empty(), MediaList.create_empty(), base)
	assert sheet.insert_rule('@media screen { a { background-image: url(icon.png) } }', 0)! == 0
	group := sheet.rules.item(0)?
	child := group.css_rules()?.item(0)?
	assert voidptr(group.parent_style_sheet?) == voidptr(sheet)
	assert voidptr(child.parent_rule?) == voidptr(group)
	assert voidptr(child.parent_style_sheet?) == voidptr(sheet)
	assert child.style()?.get_property(.background_image)?.value.base_url? == base
	sheet.delete_rule(0)!
	assert group.parent_style_sheet == none
	assert child.parent_style_sheet == none
}

fn test_insert_refreshes_the_resource_base_after_a_list_callback() {
	mut sheet := CSSStyleSheet.create(CSSRuleList.create_empty(), MediaList.create_empty(),
		'https://styles.test/old/main.css')
	sheet.rules.on_change = fn [mut sheet] () {
		sheet.base.location = 'https://styles.test/new/main.css'
	}
	assert sheet.insert_rule('a { background-image: url(icon.png) }', 0)! == 0
	child := sheet.rules.item(0)?
	assert child.style()?.get_property(.background_image)?.value.base_url? == 'https://styles.test/new/main.css'
}
