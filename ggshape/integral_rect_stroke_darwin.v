module ggshape

import math
import os

const retain_gpu_integral_rect_strokes = os.getenv('VOX_RETAIN_GPU_INTEGRAL_RECT_STROKES') == '1'

// For an opaque rectangular stroke whose inner and outer edges land on
// device pixels, every sample of a pixel has the same coverage. Write the
// four edges onto the supplied backdrop without uploading or reading a tile.
fn draw_integral_rect_stroke(pixels &u8, pitch i32, region SurfaceRegion, shape &C.VoxGraphiteShape) bool {
	if shape.fill != 0 || shape.anti_alias == 0 || shape.alpha != 255 || shape.has_float_color != 0
		|| shape.has_underlay != 0 || shape.clip_out_count != 0 || shape.has_intersect_clip != 0
		|| shape.rect[2] <= shape.thickness || shape.rect[3] <= shape.thickness || shape.thickness <= 0 {
		return false
	}
	for radius in shape.rect[4..12] {
		if radius != 0 { return false }
	}
	m := shape.matrix
	if m[0] != m[4] || m[0] !in [f32(1), 2] || m[1] != 0 || m[3] != 0
		|| m[6] != 0 || m[7] != 0 || m[8] != 1 {
		return false
	}
	for value in [shape.rect[0], shape.rect[1], shape.rect[2], shape.rect[3], m[2], m[5]] {
		// Limit the GPU's coordinate arithmetic to small, exactly representable
		// half-pixel (or quarter-pixel at double scale) coordinates.
		doubled := f64(value) * f64(m[0]) * 2
		if !math.is_finite(doubled) || math.abs(doubled) > 32768 || doubled != math.trunc(doubled) {
			return false
		}
	}
	stroke := f64(shape.thickness) * f64(m[0])
	half := stroke / 2
	left := f64(shape.rect[0]) * f64(m[0]) + f64(m[2]) - half
	top := f64(shape.rect[1]) * f64(m[4]) + f64(m[5]) - half
	right := left + f64(shape.rect[2]) * f64(m[0]) + stroke
	bottom := top + f64(shape.rect[3]) * f64(m[4]) + stroke
	for edge in [stroke, left, top, right, bottom] {
		if !math.is_finite(edge) || edge != math.trunc(edge) { return false }
	}
	stroke_px := int(stroke)
	x0 := math.max(region.x, int(left))
	x1 := math.min(region.x + region.width, int(right))
	y0 := math.max(region.y, int(top))
	y1 := math.min(region.y + region.height, int(bottom))
	if x0 >= x1 || y0 >= y1 { return true }
	color := [shape.blue, shape.green, shape.red, u8(255)]!
	for y in y0 .. y1 {
		row := unsafe { pixels + (y - region.y) * int(pitch) }
		if y < int(top) + stroke_px || y >= int(bottom) - stroke_px {
			store_rect_stroke_span(row, x0 - region.x, x1 - region.x, color)
		} else {
			store_rect_stroke_span(row, x0 - region.x, math.min(x1, int(left) + stroke_px) - region.x, color)
			store_rect_stroke_span(row, math.max(x0, int(right) - stroke_px) - region.x, x1 - region.x, color)
		}
	}
	return true
}

fn store_rect_stroke_span(row &u8, first int, end int, color [4]u8) {
	for x in first .. end {
		unsafe { vmemcpy(row + x * 4, &color[0], 4) }
	}
}
