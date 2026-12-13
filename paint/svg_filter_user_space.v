module main

import math
import painting

// SVG filter primitive lengths are in the filtered element's user space
// (primitiveUnits="userSpaceOnUse"), and Blink filters through the element's
// transform: a shields.io badge's stdDeviation of 16 inside scale(.1) blurs by
// 1.6px. Map the native graph's length parameters through that transform.
fn native_svg_filter_parameters_in_user_space(node painting.GfxFilterNode, matrix [6]f64) [4]f32 {
	mut parameters := native_svg_filter_parameters(node)
	scale_x := math.hypot(matrix[0], matrix[1])
	scale_y := math.hypot(matrix[2], matrix[3])
	match node.kind {
		'blur', 'erode', 'dilate' {
			parameters[0] = f32(f64(parameters[0]) * scale_x)
			parameters[1] = f32(f64(parameters[1]) * scale_y)
		}
		'offset' {
			dx := f64(parameters[0])
			dy := f64(parameters[1])
			parameters[0] = f32(matrix[0] * dx + matrix[2] * dy)
			parameters[1] = f32(matrix[1] * dx + matrix[3] * dy)
		}
		'turbulence' {
			parameters[0] = if scale_x > 0 { f32(f64(parameters[0]) / scale_x) } else { 0 }
			parameters[1] = if scale_y > 0 { f32(f64(parameters[1]) / scale_y) } else { 0 }
		}
		'displacement-map' {
			// Native displacement, like upstream Skia, has a single scale.
			parameters[0] = f32(f64(parameters[0]) * scale_x)
		}
		else {}
	}
	return parameters
}

fn native_svg_turbulence_tile_size_in_user_space(node painting.GfxFilterNode, matrix [6]f64) [2]f32 {
	tile_size := native_svg_turbulence_tile_size(node)
	return [f32(math.round(f64(tile_size[0]) * math.hypot(matrix[0], matrix[1]))),
		f32(math.round(f64(tile_size[1]) * math.hypot(matrix[2], matrix[3])))]!
}
