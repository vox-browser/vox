module css

import dom

// Hidden descendants may keep their previous computed style without another
// cascade. Record that it cannot serve as a transition's before-change style.
fn mark_descendant_styles_in_display_none_subtree(element &dom.Element) {
	element.as_node().for_each_shadow_including_descendant(fn (node &dom.Node) dom.TraversalDecision {
		descendant := node.as_element() or { return .@continue }
		dom_style := descendant.el_computed_properties() or { return .skip_children_and_continue }
		style := computed_properties_from_dom(dom_style) or { return .skip_children_and_continue }
		if style.in_display_none_subtree_ { return .skip_children_and_continue }
		mut mutable_style := unsafe { &ComputedProperties(style) }
		mutable_style.in_display_none_subtree_ = true
		if descendant.pseudo_element_record_count() > 0 {
			for pseudo_type in 0 .. int(dom.PseudoElement.known_pseudo_element_count) {
				pseudo := descendant.get_pseudo_element(pseudo_type) or { continue }
				pseudo_dom_style := pseudo.computed_properties() or { continue }
				pseudo_style := computed_properties_from_dom(pseudo_dom_style) or { continue }
				mut mutable_pseudo_style := unsafe { &ComputedProperties(pseudo_style) }
				mutable_pseudo_style.in_display_none_subtree_ = true
			}
		}
		return .@continue
	})
}

fn mark_revealed_descendants_for_style_update(element &dom.Element) {
	element.as_node().for_each_shadow_including_descendant(fn (node &dom.Node) dom.TraversalDecision {
		descendant := node.as_element() or { return .@continue }
		dom_style := descendant.el_computed_properties() or { return .skip_children_and_continue }
		style := computed_properties_from_dom(dom_style) or { return .skip_children_and_continue }
		if style.display().is_none() { return .skip_children_and_continue }
		mut mutable_node := unsafe { &dom.Node(node) }
		mutable_node.set_needs_style_update(true)
		return .@continue
	})
}
