module css

// An offset above zero must never overwrite the initial keyframe, even when
// quantizing it would otherwise truncate to zero.
fn keyframe_key_from_scaled_offset(scaled f64) int {
	key := int(scaled)
	return if key == 0 && scaled > 0 { 1 } else { key }
}

pub fn keyframe_key_for_offset(offset f64) int {
	return keyframe_key_from_scaled_offset(offset * (100 * animation_key_frame_key_scale_factor))
}
