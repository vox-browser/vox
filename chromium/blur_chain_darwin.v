module main

import ggshape
import math
import platform

// A blur can spread color outside the canvas and a subsequent blur can
// bring it back. Include each tile's filter support before cropping its output.
// The native caller supplies the unpadded ink and a separate padded output.
@[export: 'vox_document_blur_chain']
fn draw_document_blur_chain(src &u8, pitch i32, dst &u8, width i32, height i32, bgra i32,
	operations &C.NativeCSSFilterOperation, count i32, scale f32, pad i32,
	first_x i32, first_y i32, tile_width i32, tile_height i32, columns i32, rows i32, backdrop &u8) i32 {
	if src == unsafe { nil } || dst == unsafe { nil } || operations == unsafe { nil }
		|| count < 1 || count > 16 || pad < 0 || pad > 16 * 3 * 64
		|| width <= 2 * pad || height <= 2 * pad || width > 16384 || height > 16384
		|| int(width) * height > 1024 * 1024 || pitch < (width - 2 * pad) * 4 {
		return 0
	}
	if count < 2 && operations.kind != 1 { return 0 }
	mut support := 0
	mut outer_blur := false
	mut tile_dependent := false
	mut shadows := 0
	mut split_input := -1
	mut passes := 0
	// Walk in CSS order. A shadow of a blur replays the input for its
	// translated mask. Cap the total work before publishing any tiles.
	for i := int(count) - 1; i >= 0; i-- {
		op := unsafe { operations[i] }
		if op.kind == 1 {
			if bgra != 0 { return 0 }
			shadows++
			outer_blur = false
			extra := document_shadow_padding(&op, scale)
			if extra < 0 { return 0 }
			support += extra
			// A shadow can clip one branch of a shared full-resolution
			// blur even when no pass downsamples.
			tile_dependent = tile_dependent || split_input >= 0
			passes = if split_input >= 0 { 2 * passes + 1 } else { passes + 1 }
			if ggshape.color_blur_downsamples(op.third * scale) {
				if split_input < 0 { split_input = i }
				tile_dependent = true
			}
		} else if op.kind == 0 {
			sigma := op.first * scale
			if !(sigma >= .03 && sigma <= 64) { return 0 }
			support += int(math.ceil(f64(3 * sigma)))
			outer_blur = true
			passes++
			if split_input < 0 { split_input = i }
			tile_dependent = tile_dependent || ggshape.color_blur_downsamples(sigma)
		} else if op.kind !in [2, 3] {
			return 0
		}
		if passes > 16 { return 0 }
	}
	// Only a final blur or color filter may blend into the document.
	if support != pad || (!outer_blur && shadows == 0)
		|| (backdrop != unsafe { nil } && operations.kind == 1) {
		return 0
	}
	output_pitch := width * 4
	source := BlurBounds{int(pad), int(pad), int(width - pad), int(height - pad)}

	work := platform.begin_thread_scratch('CSS blur chain')
	defer { work.finish() }
	x := blur_axis(first_x, width, tile_width, columns, tile_dependent)
	y := blur_axis(first_y, height, tile_height, rows, tile_dependent)
	// The offset filter samples a one-pixel border around its input.
	// Expand the read footprint without changing tile ownership.
	halo := int(pad) + shadows
	mut pixels := []u8{len: int(width) * height * 4}
	for row in y.first .. y.last + 1 {
		vertical := y.span(row, first_y, height)
		sy, ey := vertical.work_range(halo)
		for col in x.first .. x.last + 1 {
			horizontal := x.span(col, first_x, width)
			sx, ex := horizontal.work_range(halo)
			stride := (ex - sx) * 4
			if row != y.first || col != x.first {
				unsafe { vmemset(pixels.data, 0, stride * (ey - sy)) }
			}
			left := math.max(sx, int(pad))
			right := math.min(ex, int(width - pad))
			for line in math.max(sy, int(pad)) .. math.min(ey, int(height - pad)) {
				unsafe {
					vmemcpy(&pixels[(line - sy) * stride + (left - sx) * 4],
						src + (line - pad) * pitch + (left - pad) * 4, (right - left) * 4)
				}
			}
			// A prior tile may have replaced part of the backdrop in dst.
			// Only the last pass reads it, and we keep only the disjoint
			// owned rectangle, so previously published pixels cannot bleed in.
			base := if backdrop != unsafe { nil } {
				unsafe { backdrop + sy * output_pitch + sx * 4 }
			} else {
				unsafe { &u8(nil) }
			}
			tile := FilterTile{i32(ex - sx), i32(ey - sy), sx, sy, source, count, scale, split_input}
			wanted := BlurBounds{horizontal.low, vertical.low, horizontal.high, vertical.high}
			tile.apply(pixels.data, operations, 0, wanted, wanted, bgra, base, output_pitch,
				.document, none) or {
				return 0
			}
			for line in vertical.first .. vertical.last {
				unsafe {
					vmemcpy(dst + line * output_pitch + horizontal.first * 4,
						&pixels[(line - sy) * stride + (horizontal.first - sx) * 4],
						(horizontal.last - horizontal.first) * 4)
				}
			}
		}
	}
	return 1
}

struct BlurAxis {
	first int
	last  int
	step  int
}

fn (axis BlurAxis) span(index int, offset int, size int) BlurTileSpan {
	return blur_tile_span(index, axis.first, axis.last, offset, axis.step, size)
}

fn blur_axis(offset int, size int, step int, count int, tile_dependent bool) BlurAxis {
	if !tile_dependent || step <= 2 || count < 1 { return BlurAxis{} }
	return BlurAxis{geometry_tile_owner(offset, step, count),
		geometry_tile_owner(offset + size - 1, step, count), step}
}

// Operations wrap their inputs. Group only contiguous color matrices,
// and keep adjacent wide blurs on their reduced grids.
fn (tile FilterTile) apply(pixels &u8, operations &C.NativeCSSFilterOperation, start int,
	output BlurBounds, sibling BlurBounds, bgra i32, backdrop &u8, backdrop_pitch i32,
	resolve ggshape.ColorBlurResolve, tint ?[20]f32) ?BlurBounds {
	width, height := tile.width, tile.height
	sx, sy := tile.sx, tile.sy
	scale := tile.scale
	// The offset sampler requests a texel of support around its mask.
	// Only the translated tile itself sets the edges of the final draw.
	draw := if tint != none { output.expand(-1) } else { output }
	// Only the blurs outside the next shadow expand this request.
	// The shadow handles its own input and returns the merged ink.
	mut remaining := 0
	mut ink := tile.source
	mut stop := start
	for stop < tile.count {
		op := unsafe { operations[stop] }
		if op.kind == 1 {
			ink = tile.draw(pixels, operations, stop, output.expand(remaining))?
			break
		}
		if op.kind == 0 { remaining += int(math.ceil(f64(3 * (op.first * scale)))) }
		stop++
	}
	mut left, mut right := ink.left, ink.right
	mut top, mut bottom := ink.top, ink.bottom
	// The first blur may read only part of the source shared with the
	// shadow's other branch. Later passes own their intermediate textures.
	mut subset := stop == tile.count && ink.is_subset_request(output, sibling, remaining)
	mut stages := []ggshape.ColorBlurStage{cap: stop - start}
	for stop > start {
		mut begin := stop
		for begin > start && unsafe { operations[begin - 1].kind } != 0 {
			begin--
		}
		if stop > begin {
			if begin == start && backdrop != unsafe { nil } {
				matrices := blur_color_matrices(unsafe { operations + begin }, stop - begin)?
				if ggshape.composite_document_colors(pixels, width, height, matrices, backdrop,
					backdrop_pitch) == 0 { return none }
				break
			}
			// The first resize samples the original layer just like any
			// intermediate texture. Apply its color filters to the interpolated
			// sample before writing the reduced grid to bytes.
			if begin == start || bgra != 0
				|| !ggshape.color_blur_downsamples(unsafe { operations[begin - 1].first } * scale) {
				if apply_blur_colors(pixels, width, height, bgra,
					unsafe { operations + begin }, i32(stop - begin)) == 0 { return none }
				// The color filter resolves this branch to its own image.
				subset = false
				stop = begin
			}
		}
		if begin == start { break }
		stages.clear()
		mut subset_outsets := [4]i32{}
		for stop > start {
			// A color filter between two reduced grids maps the sample
			// read by the next blur, before that sample is stored as bytes.
			mut next := stop
			for next > start && unsafe { operations[next - 1].kind } != 0 {
				next--
			}
			if next == start || (next < stop && bgra != 0) { break }
			sigma := unsafe { operations[next - 1].first } * scale
			wide := ggshape.color_blur_downsamples(sigma)
			if stages.len > 0 && !wide { break }
			// Each pass expands the ink and reduces the support needed by the
			// next pass. Center the new grid on the tile's own input.
			ink_left := math.max(sx, math.max(left, output.left - remaining))
			ink_right := math.min(sx + int(width), math.min(right, output.right + remaining))
			ink_top := math.max(sy, math.max(top, output.top - remaining))
			ink_bottom := math.min(sy + int(height), math.min(bottom, output.bottom + remaining))
			if ink_left >= ink_right || ink_top >= ink_bottom {
				// A translated mask can miss this tile even when the
				// foreground hits it, or vice versa. Keep the other branch.
				for row in 0 .. int(height) {
					unsafe {
						line := pixels + row * width * 4
						if backdrop == nil {
							vmemset(line, 0, width * 4)
						} else {
							vmemcpy(line, backdrop + row * backdrop_pitch, width * 4)
						}
					}
				}
				return BlurBounds{}
			}
			if subset && wide && stages.len == 0 {
				// The first resize is centered on this branch's crop, but
				// its edge samples can reach ink shared with the other branch.
				shared := output.combine(sibling).expand(remaining)
				subset_outsets = [i32(ink_left - math.max(left, shared.left)),
					i32(ink_top - math.max(top, shared.top)),
					i32(math.min(right, shared.right) - ink_right),
					i32(math.min(bottom, shared.bottom) - ink_bottom)]!
			}
			stage := ggshape.ColorBlurStage{
				input_matrices: blur_color_matrices(unsafe { operations + next }, stop - next) or { return none }
				sigma: sigma
				ink_x: i32(ink_left - sx)
				ink_y: i32(ink_top - sy)
				ink_width: i32(ink_right - ink_left)
				ink_height: i32(ink_bottom - ink_top)
			}
			stages << stage
			stop = next - 1
			remaining -= int(math.ceil(f64(3 * sigma)))
			if !wide {
				// A full-resolution pass can leave unused padding. In
				// particular, a skipped near-identity resize uses sigma 4.
				// Carry the actual ink into the next sampling grid.
				radius := ggshape.color_blur_kernel_radius(sigma)
				left, right = ink_left - radius, ink_right + radius
				top, bottom = ink_top - radius, ink_bottom + radius
				break
			}
			dx := ggshape.wide_blur_outset(stage.ink_width, sigma)
			dy := ggshape.wide_blur_outset(stage.ink_height, sigma)
			left, right = ink_left - dx, ink_right + dx
			top, bottom = ink_top - dy, ink_bottom + dy
		}
		// A full-resolution blur needs a byte input. When resolving a
		// reduced grid for it, map the interpolated color before rounding.
		// Only the last group of filters may see the actual backdrop.
		mut matrices := [][20]f32{}
		mut transparent := []u8{}
		if remaining == 0 && stop > start && backdrop != unsafe { nil } {
			matrices = blur_color_matrices(unsafe { operations + start }, stop - start) or { return none }
			stop = start
		} else if remaining > 0 && bgra == 0 && ggshape.color_blur_downsamples(stages[0].sigma) {
			mut first := stop
			for first > start && unsafe { operations[first - 1].kind } != 0 {
				first--
			}
			if first < stop {
				matrices = blur_color_matrices(unsafe { operations + first }, stop - first)?
				transparent = []u8{len: int(width) * height * 4}
				stop = first
			}
		}
		if remaining == 0 {
			if matrix := tint { matrices << matrix }
		}
		// Metal uploads the entire input before writing the result back.
		if ggshape.document_color_blurs(pixels, width, height, width * 4, pixels, stages,
			subset: subset
			subset_outsets: subset_outsets
			draw_bounds: draw.offset(-sx, -sy).coordinates()
			resolve: if remaining > 0 { ggshape.ColorBlurResolve.intermediate } else { resolve }
			backdrop: if stop == start { backdrop } else if transparent.len > 0 {
				unsafe { &u8(transparent.data) }
			} else { unsafe { &u8(nil) } }
			backdrop_pitch: if stop == start { backdrop_pitch } else { width * 4 }
			matrices: matrices
		) == 0 {
			return none
		}
		subset = false
	}
	if remaining != 0 { return none }
	return BlurBounds{left, top, right, bottom}
}
