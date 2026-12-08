module animations

import compositor

fn test_transform_cache_uses_common_primitive_without_mutating_input() {
	mut effect := KeyframeEffect{}
	mut original := []?compositor.VisualAnimationValue{}
	original << compositor.VisualAnimationValue(compositor.TransformListAnimationValue{[compositor.VisualAnimationTransformOperation{.translate, [f32(0)]}]})
	original << compositor.VisualAnimationValue(compositor.TransformListAnimationValue{[compositor.VisualAnimationTransformOperation{.translate3d, [f32(10), 2, 0]}]})
	effect.set_compositor_keyframe_value_cache(.transform, CompositorKeyframeValueCache{values: original})
	cache := effect.compositor_keyframe_value_cache(.transform)?
	maybe_first := cache.values[0]
	first := maybe_first?
	maybe_second := cache.values[1]
	second := maybe_second?
	assert (first as compositor.TransformListAnimationValue).operations[0].kind == .translate
	assert (first as compositor.TransformListAnimationValue).operations[0].values == [f32(0), 0]
	assert (second as compositor.TransformListAnimationValue).operations[0].kind == .translate
	maybe_before := original[1]
	before := maybe_before?
	assert (before as compositor.TransformListAnimationValue).operations[0].kind == .translate3d
}
