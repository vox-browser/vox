module layout

import math
import painting

// Keep authored transforms in their own paint space. Only the displacement
// contributed by sticky constraints moves the pixel grid used by layout.
fn (context &CompatibilityFlattenedVisualContext) sticky_snap_delta() f64 {
	if context.sticky_y == 0 || context.sticky_scale == 0 { return 0 }
	m := context.transform
	if m[0] != 1 || m[1] != 0 || m[2] != 0 || m[3] != 1 { return 0 }
	delta := context.sticky_y * context.sticky_scale
	return delta - math.floor(delta)
}

fn sticky_clip_rect(clip painting.ClipVisualData, context &CompatibilityFlattenedVisualContext) LayoutRect {
	rect := compatibility_clip_layout_rect(clip)
	delta := context.sticky_snap_delta()
	if delta == 0 || clip.layout_rect_override != none { return rect }
	top := (math.floor(clip.snap_top_residual + delta + 0.5) - delta) / context.sticky_scale
	bottom := (math.floor(clip.snap_bottom_residual + delta + 0.5) - delta) / context.sticky_scale
	return LayoutRect{rect.x, rect.y + top, rect.width, math.max(0.0, rect.height + bottom - top)}
}

fn apply_sticky_paint_origin(mut command PaintCommand, box &BlockBox, context &CompatibilityFlattenedVisualContext) {
	delta := context.sticky_snap_delta()
	if delta == 0 { return }
	if command.glyph_snap_scale != 0 {
		apply_sticky_glyph_origin(mut command, context.sticky_y)
		return
	}
	if !box.snaps_background_rect || command.local_border_data != unsafe { nil }
		|| command.local_image_data != unsafe { nil }
		|| command.kind !in ['fill_rect', 'fill_rounded_rect', 'draw_background_image',
			'paint_uniform_border', 'paint_inner_box_shadow'] { return }
	// An integral device height keeps both edges on the same grid. If snapping
	// would resize the box, the cached geometry cannot simply be translated.
	rect := box.border_box()
	scale := context.sticky_scale
	height := rect.height * scale
	if height != math.floor(height) { return }
	y := rect.y * scale
	command.transform[5] += (math.floor(y + delta + 0.5) - math.floor(y + 0.5) - delta) / scale
}

// The live transform already includes the sticky displacement. Snap just
// the line origin again, keeping baseline and shadow offsets within the line.
fn apply_sticky_glyph_origin(mut command PaintCommand, sticky_y f64) {
	if sticky_y == 0 || command.glyph_snap_scale == 0 { return }
	scale := f64(command.glyph_snap_scale)
	delta := sticky_y * scale
	if delta == math.floor(delta) { return }
	command.glyph_translation_y += (math.floor(delta + f64(command.glyph_snap_residual_y) * scale + 0.5)
		- delta) / scale
}
