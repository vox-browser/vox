module animations

import css

fn test_tiny_waapi_offset_keeps_the_underlying_initial_frame() {
	processed := process_a_keyframes_argument([
		BaseKeyframe{offset: 0.0000001, properties: {'opacity': '1'}},
	])!
	effect := KeyframeEffect.create_from_processed_keyframes(none, processed, ProcessedKeyframeOptions(100.0))!
	frames := effect.key_frame_set_.keyframes_by_key
	assert frames.len == 3
	assert frames[u64(0)].properties[css.PropertyID.opacity].use_initial
	assert !frames[u64(1)].properties[css.PropertyID.opacity].use_initial
	assert frames[u64(100000)].properties[css.PropertyID.opacity].use_initial
}
