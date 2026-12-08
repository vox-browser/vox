module compositor

// Give each position a common translate/scale primitive before keyframes are
// cached. The 2D primitive suffices only when every keyframe stays in its plane.
pub fn normalize_transform_keyframe_values(values []?VisualAnimationValue) []?VisualAnimationValue {
	mut result := values.clone()
	mut indices := []int{}
	mut lists := [][]VisualAnimationTransformOperation{}
	mut count := int(0x7fffffff)
	for index, maybe_value in values {
		if value := maybe_value {
			if value is TransformListAnimationValue {
				indices << index
				lists << value.operations.clone()
				if value.operations.len < count { count = value.operations.len }
			}
		}
	}
	if lists.len < 2 { return result }
	for position in 0 .. count {
		for pair in 0 .. 2 {
			plane_kind := if pair == 0 { VisualAnimationTransformOperationKind.translate } else { VisualAnimationTransformOperationKind.scale }
			space_kind := if pair == 0 { VisualAnimationTransformOperationKind.translate3d } else { VisualAnimationTransformOperationKind.scale3d }
			identity := if pair == 0 { f32(0) } else { f32(1) }
			mut has_plane := false
			mut has_space := false
			mut compatible := true
			mut stays_in_plane := true
			for operations in lists {
				operation := operations[position]
				if operation.kind !in [plane_kind, space_kind] || !operation.is_valid() {
					compatible = false
					break
				}
				if operation.kind == plane_kind { has_plane = true }
				else {
					has_space = true
					if operation.values[2] != identity { stays_in_plane = false }
				}
			}
			if !compatible || !has_plane || !has_space { continue }
			for index in 0 .. lists.len {
				operation := lists[index][position]
				x := operation.values[0]
				y := if operation.values.len > 1 { operation.values[1] } else if pair == 1 { x } else { identity }
				z := if operation.kind == space_kind { operation.values[2] } else { identity }
				mut operations := lists[index].clone()
				operations[position] = VisualAnimationTransformOperation{
					kind: if stays_in_plane { plane_kind } else { space_kind }
					values: if stays_in_plane { [x, y] } else { [x, y, z] }
				}
				lists[index] = operations
			}
		}
	}
	for index, operations in lists {
		result[indices[index]] = VisualAnimationValue(TransformListAnimationValue{operations})
	}
	return result
}

pub fn (animation VisualAnimation) normalized_transforms() VisualAnimation {
	if animation.target_kind != .transform { return animation }
	mut values := []?VisualAnimationValue{cap: animation.keyframes.len}
	for keyframe in animation.keyframes { values << keyframe.value }
	normalized := normalize_transform_keyframe_values(values)
	mut keyframes := []VisualAnimationKeyframe{cap: animation.keyframes.len}
	for index, keyframe in animation.keyframes {
		keyframes << VisualAnimationKeyframe{...keyframe, value: normalized[index] or { keyframe.value }}
	}
	return VisualAnimation{...animation, keyframes: keyframes}
}
