module ggshape

import cpuraster
import gg.canvas
import math
import os
import platform

#include "@DIR/blur_filter_darwin.m"

fn C.vox_shadow_filter_pass(&u8, i32, i32, &u8, i32, i32, &f32, &f32, i32, i32) i32
fn C.vox_filter_passes(&u8, i32, i32, i32, &u8, &f32, &C.VoxBlurPass, i32, i32, &u8, i32) i32
fn C.expf(f32) f32

@[typedef]
struct C.VoxBlurPass {
	width     i32
	height    i32
	count     i32
	direction i32
mut:
	mapping   [4]f32
	matrices voidptr
	matrix_count i32
	subset [4]i32
	kernel_index i32
}

// The mask and color filters use the same sequence of half-size steps,
// folding a near-identity final resize into the preceding step.
fn blur_downsample_steps(scale f32) int {
	mut steps := 0
	mut power := f32(1)
	for power < f32(1) / scale {
		power *= 2
		steps++
	}
	if steps > 0 {
		last_scale := scale * (power * f32(0.5))
		if last_scale >= (if steps == 1 { f32(0.999) } else { f32(0.9) }) { steps-- }
	}
	return steps
}

// Only downsampled blurs depend on the center of the tile's input.
pub fn color_blur_downsamples(sigma f32) bool {
	return sigma > 4 && sigma <= 64 && blur_downsample_steps(f32(4) / sigma) > 0
}

// The kernel runs at sigma <= 4 even when a near-identity resize is
// skipped. Its support can be smaller than the reserved layer padding.
pub fn color_blur_kernel_radius(sigma f32) int {
	return int(math.ceil(f64(3 * math.min(sigma, f32(4)))))
}

pub enum ColorBlurResolve {
	document
	shadow
	intermediate
}

@[params]
pub struct ColorBlurRows {
pub:
	// Constrain bilinear taps to the requested subset of a shared input.
	subset bool
	// Shared ink beyond the first resize's left, top, right and bottom edges.
	subset_outsets [4]i32
	// A draw clips the reduced texture to the requested tile before
	// positioning it. A zero span selects the whole axis.
	draw_bounds [4]i32
	resolve ColorBlurResolve
	output_y      i32
	output_height i32 = -1
	// Optional premultiplied destination aligned with the output rows.
	backdrop       &u8 = unsafe { nil }
	backdrop_pitch i32
	// CSS matrices applied to the final sample before blending.
	matrices       [][20]f32
}

pub struct ColorBlurStage {
pub:
	sigma      f32
	ink_x      i32
	ink_y      i32
	ink_width  i32
	ink_height i32
	// Apply the preceding filters to the first resampled value.
	input_matrices [][20]f32
}

// A merged shadow is already resolved. Apply any final color filters and
// blend into the document in one draw, without another byte intermediate.
pub fn composite_document_colors(pixels &u8, width i32, height i32, matrices [][20]f32,
	backdrop &u8, backdrop_pitch i32) i32 {
	if backdrop == unsafe { nil } || matrices.len == 0 || C.pthread_main_np() == 0 {
		return 0
	}
	pairs := [56]f32{}
	pass := C.VoxBlurPass{width, height, 0, 0, [f32(1), 1, 0, 0]!, matrices.data, i32(matrices.len), [4]i32{}, 0}
	return C.vox_filter_passes(pixels, width, height, width * 4, pixels, &pairs[0], &pass, 1, 4,
		backdrop, backdrop_pitch)
}

// All channels use the same weights, so the byte order may be RGBA or BGRA.
pub fn document_color_blur(src &u8, width i32, height i32, pitch i32, dst &u8, sigma f32,
	ink_x i32, ink_y i32, ink_width i32, ink_height i32, rows ColorBlurRows) i32 {
	stages := [ColorBlurStage{sigma, ink_x, ink_y, ink_width, ink_height, [][20]f32{}}]!
	return document_color_blurs(src, width, height, pitch, dst, stages[..], rows)
}

// Keep consecutive blurs on their reduced grids until another filter
// or the final draw needs full pixels.
pub fn document_color_blurs(src &u8, width i32, height i32, pitch i32, dst &u8,
	stages []ColorBlurStage, rows ColorBlurRows) i32 {
	output_height := if rows.output_height == -1 { height } else { rows.output_height }
	if src == unsafe { nil } || dst == unsafe { nil } || width <= 0 || height <= 0
		|| width > 16384 || height > 16384 || pitch < width * 4
		|| stages.len == 0 || stages.len > 16
		|| rows.output_y < 0 || output_height <= 0 || output_height > height - rows.output_y
		|| C.pthread_main_np() == 0 {
		return 0
	}
	for stage in stages {
		if !(stage.sigma >= .03 && stage.sigma <= 64) || stage.ink_x < 0 || stage.ink_y < 0
			|| stage.ink_width <= 0 || stage.ink_height <= 0
			|| stage.ink_width > width - stage.ink_x || stage.ink_height > height - stage.ink_y
			|| ((stages.len > 1 || output_height != height || stage.input_matrices.len > 0)
			&& !color_blur_downsamples(stage.sigma)) {
			return 0
		}
	}
	work := platform.begin_thread_scratch('CSS blur kernel')
	defer { work.finish() }
	sigma := stages[0].sigma
	mut passes := []C.VoxBlurPass{cap: 6 * stages.len + 1}
	identity := [f32(1), 1, 0, 0]!
	wide := color_blur_downsamples(sigma)
	radius := color_blur_kernel_radius(sigma)
	pairs, count := color_blur_kernel(sigma, radius)
	mut kernels := [][56]f32{cap: 1 + 2 * stages.len}
	kernels << pairs
	if radius <= 2 {
		passes << C.VoxBlurPass{width, height, i32(count), 2, identity, unsafe { nil }, 0, [4]i32{}, 0}
	} else if !wide {
		passes << C.VoxBlurPass{width, height, i32(count), 0, identity, unsafe { nil }, 0, [4]i32{}, 0}
		passes << C.VoxBlurPass{width, height, i32(count), 1, identity, unsafe { nil }, 0, [4]i32{}, 0}
		if rows.subset {
			ink := stages[0]
			right := ink.ink_x + ink.ink_width
			bottom := ink.ink_y + ink.ink_height
			passes[0].subset = [ink.ink_x, ink.ink_y, right, bottom]!
			// The horizontal pass has spread the ink across the kernel
			// radius on both sides before the vertical pass samples it.
			passes[1].subset = [ink.ink_x - i32(radius), ink.ink_y, right + i32(radius), bottom]!
		}
	} else {
		mut mapping := identity
		mut edge := [4]i32{}
		for index, stage in stages {
			first := passes.len
			mapping = append_wide_blur(mut passes, stage, i32(count), mapping, rows,
				index == stages.len - 1, mut edge, mut kernels)
			passes[first].matrices = stage.input_matrices.data
			passes[first].matrix_count = i32(stage.input_matrices.len)
		}
		passes << C.VoxBlurPass{width, output_height, 0, 0, mapping, unsafe { nil }, 0, edge, 0}
	}
	// Full-resolution blurs resolve to bytes before compositing the two
	// shadow layers. Wide blurs already end in a separate resample.
	if rows.backdrop != unsafe { nil } && !wide {
		passes << C.VoxBlurPass{width, height, 0, 0, identity, unsafe { nil }, 0, [4]i32{}, 0}
	}
	passes[passes.len - 1].matrices = rows.matrices.data
	passes[passes.len - 1].matrix_count = i32(rows.matrices.len)
	// Keep the first resize in ink-local coordinates. Adding a large
	// transparent margin can round away the fraction that determines
	// which side of a bilinear sampling boundary the edge lands on.
	ink := stages[0]
	mut input := src
	mut input_width, mut input_height := width, height
	if wide {
		// Rounding the grid outward can put the first or last sample
		// just over one source pixel outside the crop. Include its two
		// bilinear taps only where the shared image supplies them.
		extra := rows.subset_outsets
		left := math.min(i32(2), math.min(ink.ink_x, extra[0]))
		top := math.min(i32(2), math.min(ink.ink_y, extra[1]))
		right := math.min(i32(2), math.min(width - ink.ink_x - ink.ink_width, extra[2]))
		bottom := math.min(i32(2), math.min(height - ink.ink_y - ink.ink_height, extra[3]))
		if left < 0 || top < 0 || right < 0 || bottom < 0 { return 0 }
		input = unsafe { src + int(ink.ink_y - top) * pitch + (ink.ink_x - left) * 4 }
		input_width = ink.ink_width + left + right
		input_height = ink.ink_height + top + bottom
		// Framed draws subtract the upload origin after interpolation.
		// A half-size pass instead maps directly into the uploaded pixels.
		if passes[0].direction == C.VOX_BLUR_RESIZE {
			passes[0].subset[0] -= left
			passes[0].subset[1] -= top
		} else {
			passes[0].mapping[2] += left
			passes[0].mapping[3] += top
		}
	}
	return C.vox_filter_passes(input, input_width, input_height, pitch, dst, kernels.data, passes.data, i32(passes.len), 4,
		rows.backdrop, rows.backdrop_pitch)
}

fn color_blur_kernel(sigma f32, radius int) ([56]f32, int) {
	if radius <= 2 { return shadow_small_kernel(sigma, radius) }
	return shadow_linear_kernel(math.min(sigma, f32(4)))
}

fn blur_grid_half_extent(length i32, scale f32) f32 {
	// Use the same tolerance as the document draw when rounding out.
	// A 90px source at sigma 15 otherwise grows from 24 to 26 texels
	// because its scaled half-width is just above 12 in float.
	return f32(math.ceil(f64(f32(length) * scale * .5) - .001))
}

// The first resize has a one-texel transparent border on both surfaces.
// Interpolate in the shared source's coordinates, including the border.
// The shader subtracts the upload origin after interpolation.
fn blur_resize_axis(length i32, scale f32, extent f32, origin i32) (f32, f32) {
	half := f32(length) * .5
	edge := half * scale
	forward := edge / half
	inverse := f32(1) / forward
	// Invert the translation separately, then map the destination edges
	// at 1 and 1 + 2*extent. Cancelling the border before rounding can
	// move samples across a bilinear rounding boundary on the whole quad.
	shift := forward * f32(origin)
	offset := (edge + shift - extent - 1) * inverse
	far := (2 * extent + 1) * inverse
	return inverse + offset, far + offset
}

// After a half-size pass the source is centered on its own grid. Map
// the destination edges and center through the inverse scale separately.
// Cancelling the one-texel frame before rounding can move a bilinear
// sample across a byte boundary on either triangle.
fn blur_reduced_resize_axis(length i32, current f32, next f32, extent f32, center f32) (f32, f32) {
	half := f32(length) * .5
	forward := (half * next) / (half * current)
	inverse := f32(1) / forward
	middle := (extent + 1) * inverse
	far := (2 * extent + 1) * inverse
	return center + (inverse - middle), center + (far - middle)
}

// The centered grid can include a partial texel beyond each ink edge.
// Map the whole padded texture back to device space and round outwards
// before clipping the next wide blur's input to its tile.
pub fn wide_blur_outset(length i32, sigma f32) int {
	half := blur_grid_half_extent(length, f32(4) / sigma)
	return int(math.ceil((f64(half) + 12) * sigma / 4 - f64(length) * .5))
}

// Reconstruct the reduction on each axis from the device transform.
// Rounding the reciprocal before multiplying can put sigma just below
// four, changing byte ties. Otherwise reuse the shared sigma-4 kernel.
fn reduced_blur_kernel(mut kernels [][56]f32, sigma f32, device_scale f32) i32 {
	reduced := sigma * (f32(1) / device_scale)
	if reduced >= 4 { return 0 }
	pairs, _ := shadow_linear_kernel(reduced)
	kernels << pairs
	return i32(kernels.len - 1)
}

// Map each new grid directly into the preceding texture. Enlarging that
// texture to device pixels first would interpolate and round the colors twice.
fn append_wide_blur(mut passes []C.VoxBlurPass, stage ColorBlurStage, count i32,
	previous [4]f32, rows ColorBlurRows, last bool, mut edge [4]i32, mut kernels [][56]f32) [4]f32 {
	scale := f32(4) / stage.sigma
	mut steps := blur_downsample_steps(scale)
	cx := f32(stage.ink_x) + f32(stage.ink_width) * .5
	cy := f32(stage.ink_y) + f32(stage.ink_height) * .5
	mut x, mut y := cx, cy
	mut current := f32(1)
	mut border := i32(0)
	for steps > 0 {
		next := if steps > 1 { current * f32(.5) } else { scale }
		ratio := current / next
		// Round from the original ink on each step, excluding the extra
		// texels added by the preceding resize.
		nx := blur_grid_half_extent(stage.ink_width, next)
		ny := blur_grid_half_extent(stage.ink_height, next)
		mut mapping := [ratio, ratio, x - nx * ratio, y - ny * ratio]!
		mut subset := [4]i32{}
		// Only the final fractional resize needs a framed draw. Earlier
		// half-size steps already sample exact texel boundaries.
		framed := steps == 1 && ratio != 2 && (passes.len == 0 || current != 1)
		if framed { border = 1 }
		if framed && current != 1 {
			// The preceding grid is centered on the original ink, even
			// when it includes a partial texel on either side. Interpolate
			// between its two edges in framed texture coordinates.
			subset[0], subset[1] = border, border
			left, right := blur_reduced_resize_axis(stage.ink_width, current, next, nx, x + border)
			top, bottom := blur_reduced_resize_axis(stage.ink_height, current, next, ny, y + border)
			mapping = [left, top, right, bottom]!
		} else if framed {
			subset[0] = rows.subset_outsets[0] + border
			subset[1] = rows.subset_outsets[1] + border
			left, right := blur_resize_axis(stage.ink_width, next, nx, subset[0])
			top, bottom := blur_resize_axis(stage.ink_height, next, ny, subset[1])
			mapping = [left, top, right, bottom]!
		} else if passes.len == 0 {
			mapping[2] -= stage.ink_x
			mapping[3] -= stage.ink_y
		} else if current == 1 {
			mapping[0] *= previous[0]
			mapping[1] *= previous[1]
			mapping[2] = mapping[2] * previous[0] + previous[2]
			mapping[3] = mapping[3] * previous[1] + previous[3]
		}
		direction := if framed { i32(C.VOX_BLUR_RESIZE) } else { i32(0) }
		passes << C.VoxBlurPass{(i32(nx) + border) * 2, (i32(ny) + border) * 2,
			0, direction, mapping, unsafe { nil }, 0, subset, 0}
		current, x, y = next, nx, ny
		steps--
	}
	w_scale := f32(stage.ink_width) / (f32(stage.ink_width) * current)
	h_scale := f32(stage.ink_height) / (f32(stage.ink_height) * current)
	// Both kernels still extend 12 texels on each side.
	pad := i32(12)
	w, h := 2 * (i32(x) + pad), 2 * (i32(y) + pad)
	origin := f32(border - pad)
	passes << C.VoxBlurPass{w, h, count, 0, [f32(1), 1, origin, origin]!, unsafe { nil }, 0, [4]i32{},
		reduced_blur_kernel(mut kernels, stage.sigma, w_scale)}
	passes << C.VoxBlurPass{w, h, count, 1, [f32(1), 1, 0, 0]!, unsafe { nil }, 0, [4]i32{},
		reduced_blur_kernel(mut kernels, stage.sigma, h_scale)}
	// Only the final draw places the padded texture on the device's
	// subpixel grid. An intermediate blur still samples the original map.
	if !last || rows.resolve == .intermediate {
		offset := if last { f32(rows.output_y) } else { f32(0) }
		return [current, current, x + pad - cx * current, y + pad + (offset - cy) * current]!
	}
	bounds := rows.draw_bounds
	if rows.resolve == .shadow {
		// The shadow merge draws an antialiased quad. Recover the two
		// device-space edge gradients from its inverse transform.
		inv_det := f32(1) / (w_scale * h_scale)
		edge = [bounds[0], bounds[1] - rows.output_y,
			blur_edge_coverage(x + pad, current, cx, bounds[0], bounds[2], h_scale * inv_det),
			blur_edge_coverage(y + pad, current, cy, bounds[1], bounds[3], w_scale * inv_det)]!
	}
	sx, tx := blur_resolve_axis(x + pad, current, w_scale, cx, bounds[0], bounds[2], rows.resolve)
	sy, ty := blur_resolve_axis(y + pad, current, h_scale, cy, bounds[1], bounds[3], rows.resolve)
	return [sx, sy, tx, ty + f32(rows.output_y) * sy]!
}

// The first pixel center is half a pixel from a clipped edge. Keep
// the projected distance separate from the rasterized span: even a
// one-ulp loss of coverage changes exact ties when blending to bytes.
fn blur_edge_coverage(half f32, scale f32, center f32, low i32, high i32, gradient f32) i32 {
	left := (f32(low) - center) * scale
	if high <= low || left <= -half || left >= half { return 0 }
	right := math.min(half, (f32(high) - center) * scale)
	span := math.min(f32(high) - center, half / scale) - (f32(low) - center)
	distance := ((half + right) - (half + left)) * (f32(1) / gradient)
	if distance >= span || span <= 0 { return 0 }
	return i32(math.f32_bits(distance / span))
}

// A document draw takes a whole-texel subset of the reduced texture.
// When merging a shadow, both layers clip at the device pixel instead.
// Project the two edges independently onto Chromium's 1/256-pixel grid
// because a tile can cut just one side of the padded texture.
fn blur_resolve_axis(half f32, scale f32, device_scale f32, center f32, low i32, high i32,
	resolve ColorBlurResolve) (f32, f32) {
	mut left, mut right := -half, half
	if high > low {
		mut lo := (f32(low) - center) * scale
		mut hi := (f32(high) - center) * scale
		if resolve == .document {
			lo = f32(math.floor(f64(lo) + .001))
			hi = f32(math.ceil(f64(hi) - .001))
		}
		left = math.max(left, lo)
		right = math.min(right, hi)
	}
	// Project relative to the output layer, including the two transparent
	// texels around the reduced image. Keep the rounded translation
	// separate from the vertex multiply-add.
	layer := f32(math.floor(center - half * device_scale))
	middle := half + 2
	extent := middle * device_scale
	origin := (center - layer) - extent
	start := layer + blur_snap_vertex(origin, middle + left, device_scale)
	end := layer + blur_snap_vertex(origin, middle + right, device_scale)
	if end <= start { return scale, half - center * scale }
	slope := f64(right - left) / (end - start)
	return f32(slope), f32(f64(half + left) - start * slope)
}

// Halfway positions round toward increasing device coordinates on both
// sides of the quad. Round the transformed vertex only once to float.
fn blur_snap_vertex(origin f32, position f32, scale f32) f64 {
	device := f32(f64(position) * scale + origin)
	return math.floor(f64(device) * 256 + .5) / 256
}

struct ShadowMask {
	pixels []u8
	width  int
	height int
}

struct ShadowFilterLayer {
	mask ShadowMask
	origin canvas.Point
	scale canvas.Point = canvas.Point{1, 1}
}

struct ShadowBounds {
	left   f32
	top    f32
	right  f32
	bottom f32
}

fn shadow_mask_pass(source ShadowMask, width int, height int, mapping [4]f32,
	pairs [56]f32, count int, direction int) !ShadowMask {
	if width <= 0 || height <= 0 || width > 16384 || height > 16384
		|| width * height > 16 * 1024 * 1024 {
		return error('Shadow filter exceeds bounded surface size')
	}
	mut output := []u8{len: width * height}
	if C.vox_shadow_filter_pass(source.pixels.data, i32(source.width), i32(source.height),
		output.data, i32(width), i32(height), &mapping[0], &pairs[0], i32(count), i32(direction)) == 0 {
		return error('Shadow filter GPU pass failed')
	}
	return ShadowMask{output, width, height}
}

// ShaderBlurAlgorithm's normalized Gaussian, packed into bilinear tap pairs.
// Preserve f32 arithmetic and the center/negative/positive tap ordering.
fn shadow_linear_kernel(sigma f32) ([56]f32, int) {
	radius := int(math.ceil(f64(f32(3) * sigma)))
	mut full := []f32{len: radius * 2 + 1}
	denominator := f32(1) / (f32(2) * sigma * sigma)
	mut total := f32(0)
	for i in 0 .. full.len {
		x := f32(i - radius)
		full[i] = C.expf(-(x * x * denominator))
		total += full[i]
	}
	scale := f32(1) / total
	for mut value in full { value *= scale }
	mut result := [56]f32{}
	half_size := radius + 1
	half_radius := half_size / 2
	mut low := half_radius - 1
	mut index := radius
	if radius % 2 != 0 {
		weight := full[index] * f32(0.5) + full[index + 1]
		offset := full[index + 1] / weight
		result[half_radius * 2] = offset
		result[half_radius * 2 + 1] = weight
		result[low * 2] = -offset
		result[low * 2 + 1] = weight
		index++
		low--
	} else {
		result[half_radius * 2 + 1] = full[index]
	}
	index++
	for high in half_radius + 1 .. half_size {
		weight := full[index] + full[index + 1]
		offset := full[index + 1] / weight + f32(index - radius)
		result[high * 2] = offset
		result[high * 2 + 1] = weight
		result[low * 2] = -offset
		result[low * 2 + 1] = weight
		index += 2
		low--
	}
	for i in half_size .. 28 { result[i * 2] = result[(half_size - 1) * 2] }
	for count in [4, 8, 12, 16, 20, 28] {
		if count >= half_size { return result, count }
	}
	return result, 28
}

// Small Gaussian kernels fit in one pass. Resolving each axis to A8 instead
// would introduce an intermediate quantization absent from Chromium's filter.
fn shadow_small_kernel(sigma f32, radius int) ([56]f32, int) {
	width := 2 * radius + 1
	mut kernel := [56]f32{}
	denominator := f32(1) / (f32(2) * sigma * sigma)
	mut total := f32(0)
	for x in 0 .. width {
		x_term := f32(x - radius) * f32(x - radius) * denominator
		for y in 0 .. width {
			y_term := f32(y - radius)
			value := C.expf(-(x_term + y_term * y_term * denominator))
			kernel[y * width + x] = value
			total += value
		}
	}
	scale := f32(1) / total
	for i in 0 .. width * width { kernel[i] *= scale }
	return kernel, width * width
}

// Bounded A8 image filtering requires a positive, uniform axis-aligned scale.
// Round rectangles use a nine-patch; capsule corners use the general mask.
fn affine_shadow_supported(shape &C.VoxGraphiteShape) bool {
	m := shape.matrix
	for value in m {
		if math.is_nan(f64(value)) || math.is_inf(f64(value), 0) { return false }
	}
	for value in shape.rect {
		if math.is_nan(f64(value)) || math.is_inf(f64(value), 0) { return false }
	}
	if m[0] <= 0 || m[4] <= 0 || m[1] != 0 || m[3] != 0
		|| m[6] != 0 || m[7] != 0 || m[8] != 1
		|| math.abs(m[0] - m[4]) > f32(0.00001) {
		return false
	}
	sigma := shape.thickness * f32(0.5) * m[0]
	return sigma >= f32(.5) && sigma <= 135
}

fn capsule_shadow_supported(shape &C.VoxGraphiteShape) bool {
	if !affine_shadow_supported(shape) { return false }
	if shape.rect[2] <= shape.rect[3] || shape.rect[3] <= 0 { return false }
	for i in 4 .. 12 {
		if math.abs(shape.rect[i] - shape.rect[3] * f32(0.5)) > f32(0.00001) { return false }
	}
	return true
}

fn ellipse_shadow(shape &C.VoxGraphiteShape) bool {
	for value in shape.rect {
		if math.is_nan(f64(value)) || math.is_inf(f64(value), 0) { return false }
	}
	if shape.rect[2] <= 0 || shape.rect[3] <= 0 { return false }
	for i in 0 .. 4 {
		if math.abs(shape.rect[4 + 2*i] - shape.rect[2] * f32(.5)) > f32(.00001)
			|| math.abs(shape.rect[5 + 2*i] - shape.rect[3] * f32(.5)) > f32(.00001) {
			return false
		}
	}
	return true
}

// An isotropic blur rotates with its source. Shear and unequal scales require
// a different kernel and retain the existing fallback.
fn shadow_filter_scale(shape &C.VoxGraphiteShape) ?f32 {
	if affine_shadow_supported(shape) { return shape.matrix[0] }
	if !ellipse_shadow(shape) { return none }
	m := shape.matrix
	for value in m {
		if math.is_nan(f64(value)) || math.is_inf(f64(value), 0) { return none }
	}
	if m[6] != 0 || m[7] != 0 || m[8] != 1 { return none }
	first := m[0]*m[0] + m[3]*m[3]
	second := m[1]*m[1] + m[4]*m[4]
	if first <= 0 || math.abs(first-second) > first * f32(.00001)
		|| math.abs(m[0]*m[1] + m[3]*m[4]) > first * f32(.00001) { return none }
	scale := f32(math.sqrt(f64(first)))
	sigma := shape.thickness * f32(.5) * scale
	if math.is_nan(f64(sigma)) || math.is_inf(f64(sigma), 0)
		|| sigma < f32(.5) || sigma > 135 { return none }
	return scale
}

fn rounded_shadow_filter_mask(shape &C.VoxGraphiteShape, width int, height int) ![]u8 {
	if affine_shadow_supported(shape) {
		if shape.rect[4..12].any(it > 0) {
			return shadow_filter_mask(shape, width, height, none, canvas.Point{})
		}
	}
	if !capsule_shadow_supported(shape) && !ellipse_shadow(shape) {
		return error('Unsupported blurred shadow geometry')
	}
	return shadow_filter_mask(shape, width, height, none, canvas.Point{})
}

fn shadow_filter_mask(shape &C.VoxGraphiteShape, width int, height int,
	source_path ?canvas.Path, source_offset canvas.Point) ![]u8 {
	return shadow_filter_layer(shape, width, height, source_path, source_offset, none)!.mask.pixels
}

fn shadow_filter_layer(shape &C.VoxGraphiteShape, width int, height int,
	source_path ?canvas.Path, source_offset canvas.Point, desired_output ?ShadowBounds) !ShadowFilterLayer {
	return shadow_filter_layer_with_path_matrix(shape, width, height, source_path, source_offset,
		desired_output, [f32(1), 0, 0, 0, 1, 0, 0, 0, 1]!, false)
}

fn shadow_filter_layer_with_path_matrix(shape &C.VoxGraphiteShape, width int, height int,
	source_path ?canvas.Path, source_offset canvas.Point, desired_output ?ShadowBounds,
	path_matrix [9]f32, image_filter bool) !ShadowFilterLayer {
	scale_factor := shadow_filter_scale(shape) or { return error('Unsupported shadow filter transform') }
	m := shape.matrix
	sigma := shape.thickness * f32(0.5) * scale_factor
	mut x0, mut y0 := f32(math.inf(1)), f32(math.inf(1))
	mut x1, mut y1 := f32(math.inf(-1)), f32(math.inf(-1))
	for i in 0 .. 4 {
		x := shape.rect[0] + if i & 1 != 0 { shape.rect[2] } else { f32(0) }
		y := shape.rect[1] + if i & 2 != 0 { shape.rect[3] } else { f32(0) }
		dx, dy := x * m[0] + y * m[1] + m[2], x * m[3] + y * m[4] + m[5]
		x0, y0 = math.min(x0, dx), math.min(y0, dy)
		x1, y1 = math.max(x1, dx), math.max(y1, dy)
	}
	// Image-filter bounds use near-integer rounding before source allocation.
	epsilon := if image_filter { f32(.001) } else { f32(0) }
	mut left, mut top := f32(math.floor(f64(x0+epsilon))), f32(math.floor(f64(y0+epsilon)))
	mut right, mut bottom := f32(math.ceil(f64(x1-epsilon))), f32(math.ceil(f64(y1-epsilon)))
	if affine_shadow_supported(shape) {
		// The filter layer needs only the tile's input footprint. Keeping the
		// whole offscreen box changes the centered downsampling grid. Rotated
		// filter layers need their own layer-space bounds and retain replay.
		// The image-filter offset uses linear sampling, including integer offsets.
		pad := f32(math.ceil(f64(f32(3) * sigma))) + if image_filter {
			f32(1)
		} else {
			f32(0)
		}
		left, top = math.max(left, -pad), math.max(top, -pad)
		right, bottom = math.min(right, f32(width) + pad), math.min(bottom, f32(height) + pad)
	}
	original := ShadowBounds{left, top, right, bottom}
	source_width := int(right - left)
	source_height := int(bottom - top)
	if source_width <= 0 || source_height <= 0 || source_width > 16384 || source_height > 16384
		|| source_width * source_height > 16 * 1024 * 1024 {
		return error('Shadow source exceeds bounded surface size')
	}
	mut ctx := context()!
	mut source := ctx.new_surface(width: source_width, height: source_height)!
	defer { source.free() }
	source.clear(canvas.Color4f{})
	mut source_matrix := [9]f32{}
	for i in 0 .. 9 { source_matrix[i] = m[i] }
	source_matrix[2] += source_offset.x * m[0] + source_offset.y * m[1] - left
	source_matrix[5] += source_offset.x * m[3] + source_offset.y * m[4] - top
	source.set_matrix(canvas.Matrix.values(source_matrix))
	white := canvas.Paint{ color: canvas.Color4f{1, 1, 1, 1}, anti_alias: shape.anti_alias != 0 }
	if path := source_path {
		if path_matrix != [f32(1), 0, 0, 0, 1, 0, 0, 0, 1]! {
			source.concat(canvas.Matrix.values(path_matrix))
		}
		source.draw_path(path, white)!
	} else {
		source.draw_rrect(rounded_rect(shape.rect), white)!
	}
	mut rgba := []u8{len: source_width * source_height * 4}
	source.read_pixels(rgba.data, source_width * 4)!
	alpha := cpuraster.copy_rgba_alpha(rgba)
	mut image := ShadowMask{alpha, source_width, source_height}
	mut bounds := original
	mut pixels := original
	scale := if sigma > 4 { f32(4) / sigma } else { f32(1) }
	mut steps := blur_downsample_steps(scale)
	for steps > 0 {
		sx := if steps > 1 {
			f32(0.5)
		} else {
			(original.right - original.left) * scale / (bounds.right - bounds.left)
		}
		sy := if steps > 1 {
			f32(0.5)
		} else {
			(original.bottom - original.top) * scale / (bounds.bottom - bounds.top)
		}
		cx := f32(0.5) * bounds.left + f32(0.5) * bounds.right
		cy := f32(0.5) * bounds.top + f32(0.5) * bounds.bottom
		next := ShadowBounds{(bounds.left - cx) * sx, (bounds.top - cy) * sy, (bounds.right - cx) * sx, (bounds.bottom - cy) * sy}
		pixel_bounds := ShadowBounds{f32(math.floor(f64(next.left))), f32(math.floor(f64(next.top))), f32(math.ceil(f64(next.right))), f32(math.ceil(f64(next.bottom)))}
		image = shadow_mask_pass(image, int(pixel_bounds.right - pixel_bounds.left),
			int(pixel_bounds.bottom - pixel_bounds.top), [f32(1) / sx, f32(1) / sy,
				pixel_bounds.left / sx + cx - pixels.left, pixel_bounds.top / sy + cy - pixels.top]!, [56]f32{}, 0, 0)!
		bounds = next
		pixels = pixel_bounds
		steps--
	}
	low_sigma := f32(math.min(f64(sigma * (bounds.right - bounds.left) / (original.right - original.left)), 4))
	radius := f32(math.ceil(f64(f32(3) * low_sigma)))
	blur_width := image.width + int(radius) * 2
	blur_height := image.height + int(radius) * 2
	if (2 * int(radius) + 1) * (2 * int(radius) + 1) <= 28 {
		kernel, count := shadow_small_kernel(low_sigma, int(radius))
		image = shadow_mask_pass(image, blur_width, blur_height,
			[f32(1), 1, -radius, -radius]!, kernel, count, 2)!
	} else {
		pairs, count := shadow_linear_kernel(low_sigma)
		image = shadow_mask_pass(image, blur_width, blur_height, [f32(1), 1, -radius, -radius]!, pairs, count, 0)!
		image = shadow_mask_pass(image, blur_width, blur_height, [f32(1), 1, 0, 0]!, pairs, count, 1)!
	}
	pixels = ShadowBounds{pixels.left - radius, pixels.top - radius, pixels.right + radius, pixels.bottom + radius}
	sx := (bounds.right - bounds.left) / (original.right - original.left)
	sy := (bounds.bottom - bounds.top) / (original.bottom - original.top)
	if image_filter {
		ix := (original.right - original.left) / (bounds.right - bounds.left)
		iy := (original.bottom - original.top) / (bounds.bottom - bounds.top)
		tx := original.left - bounds.left * ix
		ty := original.top - bounds.top * iy
		return ShadowFilterLayer{image, canvas.Point{f32(f64(pixels.left) * f64(ix) + f64(tx)), f32(f64(pixels.top) * f64(iy) + f64(ty))}, canvas.Point{ix, iy}}
	}
	// Resolve back to an A8 image before the paint color is applied. Fusing
	// upscale and color multiplication skips this required quantization.
	mut output := ShadowBounds{0, 0, f32(width), f32(height)}
	if desired := desired_output {
		// Downsampling rounds the low-resolution image out to whole texels.
		// Its blurred support can therefore exceed the nominal 3-sigma bounds.
		// Resolve that support against the original desired output before rotating.
		output = ShadowBounds{math.max(desired.left, f32(math.floor(f64((pixels.left - bounds.left) / sx + original.left + f32(.001))))), math.max(desired.top, f32(math.floor(f64((pixels.top - bounds.top) / sy + original.top + f32(.001))))), math.min(desired.right, f32(math.ceil(f64((pixels.right - bounds.left) / sx + original.left - f32(.001))))), math.min(desired.bottom, f32(math.ceil(f64((pixels.bottom - bounds.top) / sy + original.top - f32(.001)))))}
	}
	resolved := shadow_mask_pass(image, int(output.right - output.left), int(output.bottom - output.top), [
		sx,
		sy,
		bounds.left + (output.left - original.left) * sx - pixels.left,
		bounds.top + (output.top - original.top) * sy - pixels.top,
	]!, [56]f32{}, 0, 0)!
	return ShadowFilterLayer{resolved, canvas.Point{output.left, output.top}, canvas.Point{1, 1}}
}

// Graphite AnalyticBlurMask::MakeRRect: blur a small rounded rectangle, then
// sample its nine-patch with nearest filtering. Keep the A8 sample intact until
// draw_alpha_mask multiplies it by the floating-point paint color.
fn rounded_shadow_nine_patch(shape &C.VoxGraphiteShape, region SurfaceRegion) ?[]u8 {
	m := shape.matrix
	sigma := shape.thickness * f32(.5) * m[0]
	radius := shape.rect[4] * m[0]
	if radius <= 0 { return none }
	for i in 5 .. 12 { if shape.rect[i] * m[0] != radius { return none } }
	blur_radius := f32(3) * f32(math.ceil(f64(sigma - f32(1) / 6)))
	corner := f32(math.ceil(f64(radius)))
	if shape.rect[2] * m[0] <= 2 * (corner + blur_radius)
		|| shape.rect[3] * m[0] <= 2 * (corner + blur_radius) {
		return none
	}
	size := 2 * blur_radius + 2 * corner + 1
	dimension := int(size + 2 * blur_radius)
	if dimension <= 0 || dimension > 4096 { return none }
	patch_shape := C.VoxGraphiteShape{
		matrix:    [f32(1), 0, 0, 0, 1, 0, 0, 0, 1]!
		rect:      [blur_radius, blur_radius, size, size, corner, corner, corner, corner, corner,
			corner, corner, corner]!
		thickness: sigma * 2
	}
	patch := cached_rounded_shadow_patch(&patch_shape, dimension) or { return none }
	left := shape.rect[0] * m[0] + m[2] - blur_radius
	top := shape.rect[1] * m[4] + m[5] - blur_radius
	center_x := (shape.rect[2] * m[0] + 2 * blur_radius) * f32(.5)
	center_y := (shape.rect[3] * m[4] + 2 * blur_radius) * f32(.5)
	edge := 2 * blur_radius + radius + f32(.5)
	return expand_rounded_shadow_patch(patch, dimension, region, left, top, center_x,
		center_y, edge)
}

// Same-binary control: blur every rounded shadow's patch again.
const retain_rounded_shadow_patch_raster = os.getenv('VOX_RETAIN_ROUNDED_SHADOW_PATCH_RASTER') != ''

struct RoundedShadowPatchEntry {
	sigma     f32
	corner    f32
	blur      f32
	dimension int
	patch     []u8
}

struct RoundedShadowPatchCache {
mut:
	entries []RoundedShadowPatchEntry
}

const rounded_shadow_patch_cache = &RoundedShadowPatchCache{}
const rounded_shadow_patch_cache_entries = 16
const rounded_shadow_patch_cache_bytes = 256 * 1024

// A nine-patch depends only on its blur and corner radius, not on the shape's
// size, position or color. YouTube's consent dialog drew the same shadow on
// every frame while its backdrop faded in, each time blurring the patch on
// the GPU with a blocking read-back and texture uploads (about 60 M
// instructions per frame). Up to sixteen patches of at most 256 KiB are kept
// outside the frame allocation scope.
fn cached_rounded_shadow_patch(patch_shape &C.VoxGraphiteShape, dimension int) ?[]u8 {
	if retain_rounded_shadow_patch_raster || C.pthread_main_np() == 0 {
		return shadow_filter_mask(patch_shape, dimension, dimension, none, canvas.Point{}) or {
			return none
		}
	}
	sigma := patch_shape.thickness
	corner := patch_shape.rect[4]
	blur := patch_shape.rect[0]
	mut cache := unsafe { rounded_shadow_patch_cache }
	for entry in cache.entries {
		if entry.sigma == sigma && entry.corner == corner && entry.blur == blur
			&& entry.dimension == dimension {
			return entry.patch
		}
	}
	patch := shadow_filter_mask(patch_shape, dimension, dimension, none, canvas.Point{}) or {
		return none
	}
	// Entries are never replaced: persistent memory is not reclaimed, so the
	// cache stays within sixteen patches for the life of the process.
	if patch.len <= rounded_shadow_patch_cache_bytes
		&& cache.entries.len < rounded_shadow_patch_cache_entries {
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		if cache.entries.cap == 0 {
			cache.entries = []RoundedShadowPatchEntry{cap: rounded_shadow_patch_cache_entries}
		}
		cache.entries << RoundedShadowPatchEntry{sigma, corner, blur, dimension, patch.clone()}
	}
	return patch
}

@[inline]
fn shadow_patch_coordinate(pixel int, origin f32, center f32, edge f32, dimension int) int {
	distance := f32(pixel) + f32(.5) - origin - center
	position := f32(math.max(0, f64(math.abs(distance) - (center - edge)))) * (if distance < 0 {
		f32(-1)
	} else if distance > 0 {
		f32(1)
	} else {
		f32(0)
	}) + edge
	return int(contour_clamp(f32(math.floor(f64(position / (2 * edge) * f32(dimension)))),
		0, f32(dimension - 1)))
}

fn expand_rounded_shadow_patch(patch []u8, dimension int, region SurfaceRegion, left f32, top f32, center_x f32, center_y f32, edge f32) []u8 {
	columns := []int{len: region.width, init: shadow_patch_coordinate(index + region.x, left, center_x, edge, dimension)}
	output := []u8{len: region.width * region.height}
	scan := RoundedShadowPatchScan{
		patch:     patch
		output:    output
		columns:   columns
		dimension: dimension
		first_row: region.y
		top:       top
		center_y:  center_y
		edge:      edge
	}
	cpuraster.run_raster_scans(&scan, region.height, region.width, scan_rounded_shadow_patch)
	return output
}

struct RoundedShadowPatchScan {
	patch     []u8
	output    []u8
	columns   []int
	dimension int
	first_row int
	top       f32
	center_y  f32
	edge      f32
}

@[direct_array_access]
fn scan_rounded_shadow_patch(context voidptr, first i32, end i32) {
	scan := unsafe { &RoundedShadowPatchScan(context) }
	mut output := unsafe { scan.output }
	for y in int(first) .. int(end) {
		source := shadow_patch_coordinate(y + scan.first_row, scan.top, scan.center_y, scan.edge, scan.dimension) * scan.dimension
		target := y * scan.columns.len
		for x, column in scan.columns {
			output[target + x] = scan.patch[source + column]
		}
	}
}
