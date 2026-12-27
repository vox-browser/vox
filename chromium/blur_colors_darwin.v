module main

import cpuraster
import css
import html
import math
import platform

#include "@VMODROOT/native/include/native_css_filter_operation.h"

@[typedef]
struct C.NativeCSSFilterOperation {
	kind   i32
	first  f32
	second f32
	third  f32
	red    f32
	green  f32
	blue   f32
	alpha  f32
}

// The native layer stores outermost effects first. Evaluate each contiguous
// color chain in CSS order, quantizing only at the blur or the final output.
@[export: 'vox_apply_blur_colors']
fn apply_blur_colors(pixels &u8, width i32, height i32, bgra i32,
	operations &C.NativeCSSFilterOperation, count i32) i32 {
	if pixels == unsafe { nil } || operations == unsafe { nil } || width <= 0 || height <= 0
		|| int(width) * height > 1024 * 1024 || count <= 0 || count > 15 {
		return 0
	}
	work := platform.begin_thread_scratch('CSS blur colors')
	defer { work.finish() }
	matrices := blur_color_matrices(operations, count) or { return 0 }
	mut bytes := unsafe { pixels.vbytes(int(width) * height * 4) }
	if bgra != 0 { swap_document_raster_channels(pixels, width, height, width * 4) }
	ok := cpuraster.apply_canvas_color_matrices_in_place(mut bytes, width, height, matrices, false)
	if bgra != 0 { swap_document_raster_channels(pixels, width, height, width * 4) }
	return i32(ok)
}

// Both the isolated CPU path and the Metal composite must use the same
// operation order, validation and coefficients.
fn blur_color_matrices(operations &C.NativeCSSFilterOperation, count int) ?[][20]f32 {
	if count < 0 || count > 15 || (count > 0 && operations == unsafe { nil }) { return none }
	mut matrices := [][20]f32{cap: int(count)}
	for i := int(count) - 1; i >= 0; i-- {
		op := unsafe { operations[i] }
		if !math.is_finite(f64(op.first)) { return none }
		mut function := html.CanvasFilterFunction{kind: .hue_rotate, amount: op.first}
		if op.kind == 2 {
			if !(op.second >= 0 && op.second <= int(css.ColorFilterType.sepia))
				|| op.second != math.floor(op.second) || op.first < 0 {
				return none
			}
			kind := unsafe { css.ColorFilterType(int(op.second)) }
			function = html.CanvasFilterFunction{
				kind: .color
				color_operation: kind
				amount: if kind in [.brightness, .contrast, .saturate] { op.first } else { math.min(op.first, f32(1)) }
			}
		} else if op.kind != 3 {
			return none
		}
		matrix := html.canvas_filter_spec(function).matrix
		if !matrix.all(math.is_finite(f64(it))) { return none }
		matrices << matrix
	}
	return matrices
}
