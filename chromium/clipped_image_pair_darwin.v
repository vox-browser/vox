module main

import layout

// A scaled image can overhang a translated overflow box. Clip the image
// and its backing fill together, so the fill cannot bleed through the
// opaque parts of the image on partially covered pixels.
fn chromium_clipped_image_pair(commands []layout.PaintCommand, layers []int, start int) bool {
	if start < 0 || start + 1 >= commands.len || layers.len != commands.len
		|| layers[start] <= 0 || layers[start] != layers[start + 1] {
		return false
	}
	fill := unsafe { &commands[start] }
	image := unsafe { &commands[start + 1] }
	if fill.kind != 'fill_rect' || fill.radius != 0 || fill.underlays_next
		|| image.kind != 'draw_replaced_image' || fill.width != image.width || fill.height != image.height
		|| fill.width <= 0 || fill.height <= 0 {
		return false
	}
	for i in start .. start + 2 {
		c := unsafe { &commands[i] }
		m := c.transform
		if !c.has_clip || c.clip_list == unsafe { nil } || c.clip_width <= 0 || c.clip_height <= 0
			|| c.fixed_to_viewport || c.opacity != 1 || c.group_opacity != 1
			|| c.blur != 0 || c.outer_shadow || c.visual_layer_data != none
			|| c.recording_clip != none || c.clip_outs.len != 0 || c.scrollbar_axis != ''
			|| m[0] <= 1 || m[3] <= 1 || m[1] != 0 || m[2] != 0 {
			return false
		}
	}
	a := fill.transform
	b := image.transform
	if a[0] != b[0] || a[3] != b[3] || f32(a[0] * fill.x + a[4]) != f32(b[0] * image.x + b[4])
		|| f32(a[3] * fill.y + a[5]) != f32(b[3] * image.y + b[5])
		|| fill.clip_list.items.len != image.clip_list.items.len {
		return false
	}
	mut fractional := false
	for i, clip in fill.clip_list.items {
		other := image.clip_list.items[i]
		if clip.is_svg_mask || clip.is_svg_content_mask || clip.is_path
			|| other.is_svg_mask || other.is_svg_content_mask || other.is_path
			|| clip.rect != other.rect || clip.corner_radii != other.corner_radii
			|| clip.transform != other.transform {
			return false
		}
		if chromium_fractional_translation(clip.transform) && chromium_ordinary_rectangle_clip(clip) {
			fractional = true
		}
	}
	return fractional
}

fn (mut app BrowserApp) draw_chromium_clipped_image_pair(start int, page_y f32, window_height int) int {
	if !chromium_clipped_image_pair(app.paint_commands, app.chromium_raster_plan.command_layers, start)
		|| !app.ctx.native_rendering || app.page_zoom != 1 || app.document == unsafe { nil }
		|| app.document.font_rendering_policy() != .chromium || C.native_raster_device_pixel_ratio() != 1
		|| app.paint_svg_mask_depth != 0 {
		return start
	}
	app.flush_rounded_rect_underlay(0, page_y, window_height)
	fill := unsafe { &app.paint_commands[start] }
	C.native_begin_clip()
	for index, clip in fill.clip_list.items {
		if chromium_duplicate_rectangle_clip(fill, index) { continue }
		app.add_native_rounded_paint_clip(chromium_background_edge_clip(fill, clip, index), 0, page_y, 0)
	}
	C.native_begin_background_blend_group()
	for i in start .. start + 2 {
		leaf := layout.PaintCommand{ ...app.paint_commands[i], has_clip: false, clip_list: unsafe { nil } }
		app.draw_command(&leaf, 0, page_y, window_height)
	}
	C.native_end_background_blend_group()
	C.native_end_clip()
	return start + 2
}
