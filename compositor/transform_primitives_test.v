module compositor

fn primitive_animation(from VisualAnimationTransformOperation, to VisualAnimationTransformOperation) VisualAnimation {
	return VisualAnimation{
		target_kind: .transform
		visual_context_node_indices: [u32(1)]
		iteration_duration_ms: 1000
		iteration_count: 1
		keyframes: [VisualAnimationKeyframe{offset: 0, value: TransformListAnimationValue{[from]}},
			VisualAnimationKeyframe{offset: 1, value: TransformListAnimationValue{[to]}}]
	}
}

fn test_mixed_translation_dimensions_are_normalized_before_sampling() {
	for z in [f32(0), 5] {
		original := primitive_animation(VisualAnimationTransformOperation{.translate, [f32(0)]},
			VisualAnimationTransformOperation{.translate3d, [f32(20), 10, z]})
		normalized := original.normalized_transforms()
		assert normalized.is_valid()
		assert !original.is_valid()
		matrix := normalized.sample(0.25)?.transform
		assert matrix.m14 == 5 && matrix.m24 == 2.5 && matrix.m34 == z / 4
		first := (normalized.keyframes[0].value as TransformListAnimationValue).operations[0]
		assert first.kind == if z == 0 { VisualAnimationTransformOperationKind.translate } else { VisualAnimationTransformOperationKind.translate3d }
	}
}

fn test_mixed_scale_dimensions_preserve_uniform_scale_and_z() {
	for z in [f32(1), 3] {
		normalized := primitive_animation(VisualAnimationTransformOperation{.scale3d, [f32(2), 0.5, z]},
			VisualAnimationTransformOperation{.scale, [f32(1)]}).normalized_transforms()
		assert normalized.is_valid()
		matrix := normalized.sample(0.25)?.transform
		assert matrix.m11 == 1.75 && matrix.m22 == 0.625
		assert matrix.m33 == z + (1 - z) / 4
	}
	mismatch := primitive_animation(VisualAnimationTransformOperation{.translate, [f32(1)]},
		VisualAnimationTransformOperation{.scale3d, [f32(2), 2, 1]}).normalized_transforms()
	assert !mismatch.is_valid()
}
