module css

fn test_tiny_keyframe_percentage_keeps_the_underlying_initial_frame() {
	rule := parse_css_rule(ParsingParams{}, '@keyframes tiny { 0.00001% { opacity: 1 } }') or {
		panic('missing keyframes rule')
	}
	set := style_scope_resolve_keyframe_set_from_rule(rule)
	assert set.keyframes_by_key.len == 3
	assert set.keyframes_by_key[0].use_initial_properties[.opacity]
	assert set.keyframes_by_key[1].properties[.opacity].css_text == '1'
	assert set.keyframes_by_key[100000].use_initial_properties[.opacity]
	assert keyframe_key_for_offset(0) == 0
	assert keyframe_key_for_offset(0.0000001) == 1
	assert keyframe_key_for_offset(1) == 100000
	assert keyframe_key_for_offset(0.9999999) == 99999
}
