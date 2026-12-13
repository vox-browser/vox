module css

import dom

fn keyframe_effect_uses_inherited_endpoints(effect &KeyframeEffect) bool {
	frames := effect.key_frame_set or { return false }
	for _,frame in frames.keyframes_by_key {
		for id,value in frame.properties {
			if computed_interpolation_style_value_is_inherit(value)
				|| (computed_interpolation_style_value_is_unset(value) && is_inherited_property(id)) { return true }
		}
	}
	return false
}

// An inherited-style refresh normally preserves the target's own animation
// overlay. Explicit inherit/unset keyframes need that overlay sampled again
// against the newly computed parent, even while the animation is paused.
fn (computer &StyleComputer) target_animation_uses_inherited_endpoints(target dom.AbstractElement) bool {
	for effect in web_animation_effects_for_style(target) {
		if keyframe_effect_uses_inherited_endpoints(effect) { return true }
	}
	if computer.css_animation_storage_ != unsafe { nil } {
		for entry in computer.css_animation_storage_.entries {
			if !abstract_elements_equal(entry.abstract_element,target) { continue }
			if effect := entry.animation.effect() {
				if keyframe_effect_uses_inherited_endpoints(effect) { return true }
			}
		}
	}
	return false
}

fn (computer &StyleComputer) target_has_relevant_css_animations(target dom.AbstractElement) bool {
	if computer.css_animation_storage_ != unsafe { nil }
		&& computer.css_animation_storage_.has_entries_for(target) {
		for entry in computer.css_animation_storage_.entries {
			if !abstract_elements_equal(entry.abstract_element, target)
				|| entry.animation.play_state() == .idle { continue }
			effect := entry.animation.effect() or { continue }
			if effect.current_phase in [.before, .active] || effect.output_progress != none {
				return true
			}
			if timeline := entry.animation.timeline() {
				// A scroll timeline can move back into the active interval.
				if timeline.kind == .scroll { return true }
			}
		}
	}
	if computer.css_transition_storage_ != unsafe { nil } {
		if bucket := computer.css_transition_storage_.associated_transitions[abstract_element_storage_key(target)] {
			for entry in bucket.entries {
				if entry.transition.is_idle() { continue }
				effect := entry.transition.effect() or { continue }
				if entry.transition.current_phase_ in [.pending, .before, .active]
					|| effect.output_progress != none { return true }
			}
		}
	}
	return false
}

// The native CSS stores keep pseudo targets separately, while Web Animations
// associates them with their originating element. Both kinds must be refreshed
// when that element is reached through ordinary inherited-style propagation.
fn (computer &StyleComputer) element_has_relevant_animations(element &dom.Element) bool {
	target := dom.AbstractElement.new(element, none)
	if hook := element.document().animations_hook_ {
		if hook.has_relevant_animations != unsafe { nil }
			&& hook.has_relevant_animations(hook.target, target) { return true }
	}
	if (computer.css_animation_storage_ == unsafe { nil } || computer.css_animation_storage_.entries.len == 0)
		&& (computer.css_transition_storage_ == unsafe { nil } || computer.css_transition_storage_.associated_transitions.len == 0) {
		return false
	}
	if computer.target_has_relevant_css_animations(target) { return true }
	if element.pseudo_element_record_count() > 0 {
		for raw := 0; raw < int(dom.PseudoElement.known_pseudo_element_count); raw++ {
			if element.get_pseudo_element(raw) == none { continue }
			pseudo := unsafe { dom.PseudoElement(raw) }
			if computer.target_has_relevant_css_animations(dom.AbstractElement.new(element, pseudo)) {
				return true
			}
		}
	}
	return false
}
