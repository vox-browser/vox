module css

import dom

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
