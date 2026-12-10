module viewtransition

fn test_transition_rules_escape_names_without_changing_capture_identity() {
	for name, escaped in {
		'card:item': 'card\\:item'
		'123': '\\31 23'
		'a b': 'a\\ b'
		'x) { color:red }': 'x\\)\\ \\{\\ color\\:red\\ \\}'
		'photo\\name': 'photo\\\\name'
		'тест': 'тест'
	} {
		mut document := &TransitionDocument{}
		mut transition := ViewTransition.create(document)
		capture := &CapturedElement{
			old_image: &ImageFrame{}
			new_element: &TransitionElement{ id: 'new', rendered: true }
		}
		transition.named_elements[name] = capture
		transition.setup_transition_pseudo_elements()
		transition.update_pseudo_element_styles()!
		assert transition.pseudo_elements[0].view_transition_name == name
		assert capture.group_styles_rule?.selector_text == ':root::view-transition-group(${escaped})'
		assert capture.group_animation_name_rule?.starts_with(':root::view-transition-group(${escaped})')
		assert capture.image_pair_isolation_rule?.starts_with(':root::view-transition-image-pair(${escaped})')
		assert capture.image_animation_name_rule?.contains('::view-transition-old(${escaped})')
		assert capture.image_animation_name_rule?.contains('::view-transition-new(${escaped})')
		// Digits need no escape within the prefixed animation name. Escape the
		// complete identifier instead of attaching the prefix to an escaped name.
		animation_name := if name == '123' { '-ua-view-transition-group-anim-123' }
			else { '-ua-view-transition-group-anim-${escaped}' }
		assert capture.group_keyframes?.starts_with('@keyframes ${animation_name} {')
		assert capture.group_animation_name_rule?.contains('animation-name: ${animation_name};')
	}
}

fn test_old_only_and_new_only_transition_rules_escape_names() {
	for has_old_image in [true, false] {
		mut document := &TransitionDocument{}
		mut transition := ViewTransition.create(document)
		capture := &CapturedElement{
			old_image: if has_old_image { ?&ImageFrame(&ImageFrame{}) } else { none }
			new_element: if has_old_image { none } else { ?&TransitionElement(&TransitionElement{ id: 'new', rendered: true }) }
		}
		transition.named_elements['a)b'] = capture
		transition.setup_transition_pseudo_elements()
		kind := if has_old_image { 'old' } else { 'new' }
		assert capture.image_animation_name_rule?.starts_with(':root::view-transition-${kind}(a\\)b)')
	}
}

fn test_existing_group_rule_selector_update_escapes_new_name() {
	mut document := &TransitionDocument{}
	mut transition := ViewTransition.create(document)
	capture := &CapturedElement{}
	transition.named_elements['before'] = capture
	transition.update_pseudo_element_styles()!
	rule := capture.group_styles_rule?
	transition.named_elements.delete('before')
	transition.named_elements['a.b'] = capture
	transition.update_pseudo_element_styles()!
	assert voidptr(capture.group_styles_rule?) == voidptr(rule)
	assert rule.selector_text == ':root::view-transition-group(a\\.b)'
}
