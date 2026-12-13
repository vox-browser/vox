module css

import dom
import platform

// Indices are ordered by offset and include only frames declaring this
// property. The first/last interval also handles easing overshoot.
fn animation_property_keyframe_interval(keys []int, specifying []int, progress f64) (int, int) {
	mut start := specifying[0]
	mut end := specifying[1]
	for next in 2 .. specifying.len {
		if progress < f64(keys[end]) {
			break
		}
		start = end
		end = specifying[next]
	}
	return start, end
}

fn animation_keyframe_interval_progress(effect &KeyframeEffect, start_frame ResolvedKeyFrame,
	start_key int, end_key int, progress f64, abstract_element dom.AbstractElement) f64 {
	interval_progress := (progress - f64(start_key)) / f64(end_key - start_key)
	mut easing := effect.default_easing
	if specified := start_frame.easing {
		match specified {
			EasingFunction { easing = specified }
			UnresolvedKeyframeEasing {
				if resolved := resolve_keyframe_easing(specified.value, abstract_element) {
					easing = resolved
				}
			}
		}
	}
	return easing.evaluate_at(interval_progress, false)
}

fn animation_keyframe_uses_initial_property(frame ResolvedKeyFrame, physical_property PropertyID,
	mapping LogicalAliasMappingContext) bool {
	for property, _ in frame.use_initial_properties {
		if map_logical_alias_to_physical_property(property, mapping) == physical_property {
			return true
		}
	}
	return false
}

// When both resolved endpoints contain the same properties, the interval and
// its easing apply to all of them. Leave sparse declarations, failed endpoint
// resolution and custom properties to the per-property sampler.
fn (s &StyleComputer) sample_two_animation_keyframes(abstract_element dom.AbstractElement,
	effect &KeyframeEffect, first ResolvedKeyFrame, last ResolvedKeyFrame, first_key int,
	last_key int, progress f64, mut computed ComputedProperties, mut samples AnimationSampleStorage) bool {
	if first.custom_properties.len != 0 || last.custom_properties.len != 0
		|| first.use_initial_custom_properties.len != 0 || last.use_initial_custom_properties.len != 0 {
		return false
	}
	start_values := s.compute_keyframe_values(abstract_element, first, &computed)
	end_values := s.compute_keyframe_values(abstract_element, last, &computed)
	s.clear_computation_context_caches()
	if start_values.len != end_values.len { return false }
	for property_id, _ in start_values {
		if property_id !in end_values { return false }
	}
	interval_progress := animation_keyframe_interval_progress(effect, first, first_key, last_key,
		progress, abstract_element)
	color_context := ColorResolutionContext.for_computed_properties(computed, abstract_element.document())
	mapping := LogicalAliasMappingContext{
		writing_mode: computed.writing_mode()
		direction: computed.direction()
	}
	accumulate := effect.iteration_composite_accumulate && effect.current_iteration > 0
	for property_id, start in start_values {
		end := end_values[property_id] or { continue }
		final_value := if accumulate { ?&dom.StyleValue(end) } else { none }
		apply_animation_property_interval(abstract_element, effect, property_id, &first, &last,
			start, end, final_value, interval_progress, mapping, color_context, mut computed, mut samples)
	}
	return true
}

fn apply_animation_property_interval(abstract_element dom.AbstractElement, effect &KeyframeEffect,
	property_id PropertyID, first &ResolvedKeyFrame, last &ResolvedKeyFrame,
	start_value ?&dom.StyleValue, end_value ?&dom.StyleValue, final_value ?&dom.StyleValue,
	progress f64, mapping LogicalAliasMappingContext, color_context ColorResolutionContext,
	mut computed ComputedProperties, mut samples AnimationSampleStorage) {
	if !effect.is_css_transition && computed.is_property_important(property_id) { return }
	mut end := end_value or {
		// Keep a successfully resolved start when its end failed to resolve.
		if value := start_value {
			install_animation_property_sample(effect, property_id, value, mut computed, mut samples)
		}
		return
	}
	mut start := start_value or { computed_interpolation_property_initial_value(property_id) }
	// Each sampled effect uses the result of the preceding effect as its base.
	underlying := computed.property(property_id, .yes) or { return }
	start_operation := first.composite or { effect.composite }
	if start_operation != .replace && !animation_keyframe_uses_initial_property(*first, property_id, mapping) {
		if composited := composite_value_with_color_context(property_id, underlying, start, start_operation, color_context) {
			start = composited
		}
	}
	end_operation := last.composite or { effect.composite }
	if end_operation != .replace && !animation_keyframe_uses_initial_property(*last, property_id, mapping) {
		if composited := composite_value_with_color_context(property_id, underlying, end, end_operation, color_context) {
			end = composited
		}
	}
	if value := final_value {
		start = accumulate_animation_iterations_with_color_context(property_id, start, value, effect.current_iteration, color_context)
		end = accumulate_animation_iterations_with_color_context(property_id, end, value, effect.current_iteration, color_context)
	}
	if sample := interpolate_property_with_color_context(abstract_element.element(), property_id,
		start, end, progress, .yes, color_context) {
		install_animation_property_sample(effect, property_id, sample, mut computed, mut samples)
	}
}

fn install_animation_property_sample(effect &KeyframeEffect, property_id PropertyID, value &dom.StyleValue,
	mut computed ComputedProperties, mut samples AnimationSampleStorage) {
	installed := samples.adopt(value)
	persistent := platform.enter_persistent()
	computed.set_animated_property(property_id, installed, if effect.is_css_transition {
		AnimatedPropertyResultOfTransition.yes
	} else {
		AnimatedPropertyResultOfTransition.no
	}, .no)
	platform.leave_persistent(persistent)
}
