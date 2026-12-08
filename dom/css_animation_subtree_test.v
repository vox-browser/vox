module dom

@[heap]
struct DisplayAnimationObservation {
mut:
	plays int
	cancellations int
}

fn observe_display_animation_play(target voidptr) {
	mut observation := unsafe { &DisplayAnimationObservation(target) }
	observation.plays++
}

fn observe_display_animation_cancel(target voidptr) {
	mut observation := unsafe { &DisplayAnimationObservation(target) }
	observation.cancellations++
}

fn display_animation_running(_ voidptr) ?CSSAnimationPlayState_ {
	return .running
}

fn display_animation_test_element(document &Document, name string) !&Element {
	return document.create_element_ns('http://www.w3.org/1999/xhtml', name)
}

fn test_display_change_finds_css_animation_after_shadow_attachment_and_reparenting() {
	mut document := Document.create(url_about_blank())
	defer { document.finalize() }
	root_element := display_animation_test_element(document, 'main')!
	mut root := root_element.as_node()
	mut document_node := document.as_node()
	document_node.append_child(root)!
	mut first_host := display_animation_test_element(document, 'div')!
	mut second_host := display_animation_test_element(document, 'div')!
	destination := display_animation_test_element(document, 'div')!
	mut destination_node := destination.as_node()
	root.append_child(first_host.as_node())!
	root.append_child(second_host.as_node())!
	root.append_child(destination_node)!
	marker_element := display_animation_test_element(document, 'span')!
	marker := marker_element.as_node()
	destination_node.append_child(marker)!
	shadow := first_host.attach_shadow(ShadowRootInit{mode: .open})!
	mut shadow_node := shadow.as_node()
	target := display_animation_test_element(document, 'span')!
	mut animated_target := AbstractElement.new(target, .before)
	mut observation := &DisplayAnimationObservation{}
	animated_target.set_css_defined_animation('fade', &CSSAnimation_{
		target: voidptr(observation)
		play_callback: observe_display_animation_play
		cancel_callback: observe_display_animation_cancel
		last_play_state_callback: display_animation_running
	})
	assert !root.may_have_css_animations_in_subtree_
	shadow_node.append_child(target.as_node())!
	assert root.may_have_css_animations_in_subtree_
	assert !destination_node.may_have_css_animations_in_subtree_
	first_host.set_computed_properties(none, &CSSComputedProperties_{
		display_: CSSDisplay_{is_none_: true}
	})
	first_host.as_node().update_css_animations_after_display_change()
	assert observation.cancellations == 1
	first_host.set_computed_properties(none, &CSSComputedProperties_{})
	before_show := observation.plays
	first_host.as_node().update_css_animations_after_display_change()
	assert observation.plays == before_show + 1

	first_host.set_shadow_root(none)
	assert !second_host.as_node().may_have_css_animations_in_subtree_
	second_host.set_shadow_root(shadow)
	assert second_host.as_node().may_have_css_animations_in_subtree_
	destination_node.pre_insert(target.as_node(), marker)!
	assert destination_node.may_have_css_animations_in_subtree_
	before_update := observation.plays
	destination_node.update_css_animations_after_display_change()
	assert observation.plays == before_update + 1
	animated_target.remove_css_defined_animation('fade')
	destination_node.update_css_animations_after_display_change()
	assert observation.plays == before_update + 1
}
