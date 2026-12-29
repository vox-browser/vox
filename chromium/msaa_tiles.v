module main

import layout
import math
import painting
import os
import platform
import processmetrics
import gg.canvas

fn C.native_set_chromium_raster_layer_size(f64, f64)
fn C.native_set_chromium_save_layer_image_raster(f64, f64, f64, f64, i32)
fn C.native_set_chromium_paint_origin(f64, f64, i32)

// Chromium rasterizes the root layer on the GPU in tiles as wide as the
// viewport. CalculateGpuTileSize() covers the viewport height with four
// tiles, adds one border texel on each side, rounds up to 32 rows and keeps at
// least 256, so a 768-row viewport uses 256-row tiles spaced 254 rows apart.
const chromium_min_gpu_raster_tile_rows = 256
const chromium_root_capture_width = os.getenv('VOX_DIAGNOSTIC_ROOT_CAPTURE_WIDTH') == '1'
// Paint-layer tracing: every recorded command, layer decisions and the raster
// parity paths taken. Read once; the checks sit inside per-command loops.
const chromium_paint_layer_diagnostics = os.getenv('VOX_DIAGNOSTIC_PAINT_LAYER') != ''
// Each frame's multisampled tiles and the commands that select them, by layer.
const chromium_msaa_tile_diagnostics = os.getenv('VOX_MSAA_TILE_DIAGNOSTICS') != ''

fn chromium_gpu_raster_tile_rows(viewport_device_height int) int {
	quarter := (viewport_device_height + 3) / 4 + 2
	return math.max((quarter + 31) / 32 * 32, chromium_min_gpu_raster_tile_rows)
}

// Graphite multisamples a tile's whole render pass when any draw in it needs
// MSAA: an SVG path, a CSS border with diagonal corner clips, or a draw clipped
// by two or more rectangles, such as a skip-ink underline crossing two glyphs.
// The tile's other anti-aliased shapes then take multisampled coverage too.
// Returns the indices of those tiles; a draw affects every tile whose raster
// rows, including border texels, it touches.
struct ChromiumMSAATrigger {
	command_index int
	top           f64
	bottom        f64
	left          f64
	right         f64
}

struct ChromiumMSAAViewport {
	scroll_y f64
	height   f64
	fringe   f64
}

fn chromium_msaa_triggers(commands []layout.PaintCommand) []ChromiumMSAATrigger {
	return chromium_msaa_triggers_for_viewport(commands, none)
}

fn chromium_msaa_triggers_for_viewport(commands []layout.PaintCommand, viewport ?ChromiumMSAAViewport) []ChromiumMSAATrigger {
	mut triggers := []ChromiumMSAATrigger{}
	append_chromium_msaa_triggers(commands, viewport, mut triggers)
	return triggers
}

fn append_chromium_msaa_triggers(commands []layout.PaintCommand,
	viewport ?ChromiumMSAAViewport, mut triggers []ChromiumMSAATrigger) {
	mut path_work := ChromiumMSAAPathWork{}
	for index in 0 .. commands.len {
		append_chromium_msaa_trigger(unsafe { &commands[index] }, index, viewport, false,
			mut path_work, mut triggers)
	}
}

fn chromium_msaa_has_empty_clip(command &layout.PaintCommand) bool {
	// Native replay discards empty clips before drawing. Culled geometry must
	// not select multisampling for the other draws in its document tile.
	return command.has_clip && (command.clip_width <= 0 || command.clip_height <= 0
		|| chromium_msaa_clip_list_has_empty_clip(command.clip_list))
}

fn append_chromium_msaa_trigger(command &layout.PaintCommand, index int,
	viewport ?ChromiumMSAAViewport, batch_paths bool, mut path_work ChromiumMSAAPathWork,
	mut triggers []ChromiumMSAATrigger) {
	if chromium_msaa_has_empty_clip(command) { return }
	if rect := chromium_msaa_trigger_rect(command) {
		triggers << ChromiumMSAATrigger{index, rect.y, rect.y + rect.height, rect.x, rect.x + rect.width}
	} else if command.kind == 'draw_background_image' {
		if visible := viewport {
			if !chromium_svg_background_intersects_raster_viewport(command, visible) { return }
		}
		collect_chromium_svg_background_msaa_triggers(command, index, batch_paths,
			mut path_work, mut triggers)
	} else if command.kind == 'paint_nested_display_list' {
		paintable := command.nested_viewport_paintable or { return }
		converter := painting.new_device_pixel_converter(1) or { return }
		result := paintable.paint(converter) or { return }
		// Nested replay projects clip and mask payloads. Only the scalar
		// trigger bounds belong to the frame's reusable tile storage.
		scratch := platform.begin_thread_scratch('nested viewport MSAA')
		defer { scratch.finish() }
		mut nested_triggers := []ChromiumMSAATrigger{}
		for path in command.nested_viewport_commands {
			transformed := layout.paint_command_for_nested_viewport(path, command.transform,
				painting.IntPoint{result.nested_rect.x, result.nested_rect.y}, command.opacity)
			append_chromium_msaa_trigger(unsafe { &transformed }, index, viewport, false,
				mut path_work, mut nested_triggers)
		}
		scratch.leave()
		triggers << nested_triggers
	}
}

fn chromium_msaa_tiles_for_triggers(triggers []ChromiumMSAATrigger, origin_y f64,
	device_scale f64, tile_rows int) []int {
	mut tiles := []i32{}
	chromium_msaa_tiles_for_triggers_into(triggers, origin_y, device_scale, tile_rows, mut tiles)
	return tiles.map(int(it))
}

fn chromium_msaa_tiles_for_triggers_into(triggers []ChromiumMSAATrigger, origin_y f64,
	device_scale f64, tile_rows int, mut tiles []i32) {
	spacing := tile_rows - 2
	tiles.clear()
	for trigger in triggers {
		top := (trigger.top - origin_y) * device_scale
		bottom := (trigger.bottom - origin_y) * device_scale
		if !(bottom > top) || math.is_nan(top) || math.is_inf(bottom, 0) {
			continue
		}
		first := math.max(0, int(math.ceil((top - f64(tile_rows)) / f64(spacing))))
		last := int(math.floor(math.max(bottom - 1, 0) / f64(spacing)))
		for tile in first .. last + 1 {
			if f64(tile * spacing) >= bottom || f64(tile * spacing + tile_rows) <= top { continue }
			// Keep the vector sorted while inserting unique indices. Both V's
			// i32 sort and comparator sort reserve a fresh merge buffer.
			mut position := 0
			for position < tiles.len && tiles[position] < tile { position++ }
			if position == tiles.len {
				tiles << i32(tile)
			} else if tiles[position] != tile {
				tiles.insert(position, i32(tile))
			}
		}
	}
}

$if test {
	fn chromium_msaa_tiles(commands []layout.PaintCommand, device_scale f64, tile_rows int) []int {
		return chromium_msaa_tiles_for_triggers(chromium_msaa_triggers(commands), 0, device_scale,
			tile_rows)
	}
}

// The document rows covered by a draw that makes Chromium's tile multisampled.
$if test {
	fn chromium_msaa_trigger_bounds(command layout.PaintCommand) ?[]f64 {
		rect := chromium_msaa_trigger_rect(command) or { return none }
		return [rect.y, rect.y + rect.height]
	}
}

fn chromium_msaa_trigger_rect(command &layout.PaintCommand) ?layout.LayoutRect {
	return chromium_msaa_trigger_rect_with_transform(command, command.transform)
}

fn chromium_msaa_trigger_rect_with_transform(command &layout.PaintCommand,
	transform [6]f64) ?layout.LayoutRect {
	match command.kind {
		'draw_replaced_image' {
			paintable := command.image_paintable or { return none }
			m := normalized_paint_transform(transform)
			// A full bitmap rectangle can absorb its own rounded clip as an
			// analytic rrect draw. Testing the clip alone incorrectly selects
			// MSAA for an ellipse and changes every other draw in its tile.
			// Cropped images, SVGs and ancestor clips keep their existing path.
			if !command.has_clip && !paintable.is_svg_image && paintable.object_fit == .fill
				&& m[0] > 0 && m[3] > 0 && m[1] == 0 && m[2] == 0 {
				return none
			}
			converter := painting.new_device_pixel_converter(1) or { return none }
			rect := converter.rounded_device_rect(painting.Rect{
				paintable.image_rect.x + paintable.paint_offset_adjustment.x,
				paintable.image_rect.y + paintable.paint_offset_adjustment.y,
				paintable.image_rect.width, paintable.image_rect.height})
			if rect.width <= 0 || rect.height <= 0 { return none }
			clip := replaced_image_gpu_clip_data(command, rect, painting.CornerRadii{}, -1)
			if !canvas.document_image_clip_requires_msaa(canvas.Rect.xywh(clip[0], clip[1], clip[2], clip[3]),
				[canvas.Point{clip[4], clip[5]}, canvas.Point{clip[6], clip[7]},
				canvas.Point{clip[8], clip[9]}, canvas.Point{clip[10], clip[11]}]!) { return none }
			return transformed_raster_bounds(transform, f64(rect.x), f64(rect.y), f64(rect.width), f64(rect.height))
		}
		'paint_outer_box_shadow' {
			// An unfiltered non-round contour is a path on the parent pass.
			// Filtered shadows rasterize that path in their own blur surface.
			if command.blur != 0 || !chromium_contoured_path_required(command)
				|| command.corner_radii == layout.BoxRadii{}
				|| command.local_border_data.corner_shapes.all(it >= 10) { return none }
			return transformed_raster_bounds(transform,command.x-1,command.y-1,
				command.width+2,command.height+2)
		}
		'paint_uniform_border' {
			// A superellipse's outer clip is a path on the parent pass.
			if chromium_contoured_path_required(command) {
				outset := math.max(command.stroke_width,0)/2+1
				return transformed_raster_bounds(transform,command.x-outset,command.y-outset,
					command.width+outset*2,command.height+outset*2)
			}
			// An elliptical ring clips its inner rrect through the path
			// renderer. Other draws in the same tile share that MSAA pass.
			r := command.corner_radii
			if r.top_left.x == r.top_left.y && r.top_right.x == r.top_right.y
				&& r.bottom_right.x == r.bottom_right.y && r.bottom_left.x == r.bottom_left.y {
				return none
			}
			outset := math.max(command.stroke_width, 0) / 2 + 1
			return transformed_raster_bounds(transform, command.x - outset,
				command.y - outset, command.width + outset * 2, command.height + outset * 2)
		}
		'paint_rounded_border_top', 'paint_rounded_border_right', 'paint_rounded_border_bottom', 'paint_rounded_border_left', 'paint_partial_rounded_border' {
			// A single rounded side is filled through intersecting outer and
			// inner clips (and corner miters), requiring a multisampled pass.
			return transformed_raster_bounds(transform, command.x, command.y,
				command.width, command.height)
		}
		'fill_rounded_rect' {
			if !command.underlays_next && chromium_contoured_path_required(command)
				&& command.corner_radii != layout.BoxRadii{} {
				return transformed_raster_bounds(transform,command.x-1,command.y-1,
					command.width+2,command.height+2)
			}
			return none
		}
		'fill_rect' {
			if !command.underlays_next && command.radius>0 && chromium_contoured_path_required(command) {
				return transformed_raster_bounds(transform,command.x-1,command.y-1,
					command.width+2,command.height+2)
			}
			if command.clip_outs.len < 8 {
				return none
			}
			return transformed_raster_bounds(transform, command.x, command.y, command.width,
				command.height)
		}
		'draw_svg_path' {
			// Uniform CSS borders use rectangles. Differently colored sides
			// also need diagonal corner clips, which take the path renderer.
			if command.force_dark_role == .border && !chromium_border_has_diagonal_path(command)
				&& (command.svg_data == unsafe { nil } || command.svg_data.stroke_dasharray.len == 0) {
				return none
			}
			// Read the retained payload without copying the command.
			if command.svg_data == unsafe { nil } {
				return none
			}
			svg_data := command.svg_data
			// A transparent fill without a visible stroke never reaches the
			// path renderer, including paths inside recorded SVG backgrounds.
			mut has_stroke := command.stroke_color != '' || svg_data.stroke_pattern != none
			if gradients := svg_data.svg_gradient_data {
				has_stroke = has_stroke || gradients.stroke_linear_gradient != none
					|| gradients.stroke_radial_gradient != none
			}
			if command.opacity <= 0 || (svg_data.fill_opacity <= 0
				&& (!has_stroke || command.stroke_width <= 0 || svg_data.stroke_opacity <= 0)) {
				return none
			}
			stride := layout.compatibility_clip_path_segment_stride
			if svg_data.path_data.len < stride {
				return none
			}
			// Graphite recognizes an isolated filled oval and uses analytic
			// coverage; it joins an existing MSAA pass but cannot create one.
			if !has_stroke && svg_data.path_data.len == stride
				&& svg_data.path_data[0] == 6 && command.clip_outs.len == 0
				&& (command.clip_list == unsafe { nil } || command.clip_list.items.len == 0) {
				return none
			}
			mut min_x := math.inf(1)
			mut min_y := math.inf(1)
			mut max_x := math.inf(-1)
			mut max_y := math.inf(-1)
			for index := 0; index + stride <= svg_data.path_data.len; index += stride {
				// Curves hold an end point followed by their controls. Explicit
				// ellipses instead hold both LTRB corners in these coordinate slots.
				kind := int(svg_data.path_data[index])
				if kind == 5 {
					continue
				}
				points := match kind {
					2, 6 { 2 }
					3 { 3 }
					else { 1 }
				}

				// An arc can bulge up to its radius beyond its end point.
				bulge := if kind == 4 {
					math.max(math.abs(f64(svg_data.path_data[index + 7])), math.abs(f64(svg_data.path_data[index + 8])))
				} else {
					0.0
				}
				for point := 1; point < 1 + points * 2; point += 2 {
					x := f64(svg_data.path_data[index + point])
					y := f64(svg_data.path_data[index + point + 1])
					min_x = math.min(min_x, x - bulge)
					min_y = math.min(min_y, y - bulge)
					max_x = math.max(max_x, x + bulge)
					max_y = math.max(max_y, y + bulge)
				}
			}
			if !(max_y >= min_y) {
				return none
			}
			// A fill can inherit stroke-width even with stroke="none". Expanding
			// for that width also shifts the dither grid of an isolated SVG layer.
			outset := if has_stroke { math.max(command.stroke_width, 0) / 2 + 1 } else { 1.0 }
			matrix := multiply_paint_transforms(transform, svg_data.path_transform)
			return transformed_raster_bounds(matrix, min_x - outset, min_y - outset, max_x - min_x +
				outset * 2, max_y - min_y + outset * 2)
		}
		else {
			return none
		}
	}
}

fn chromium_border_has_diagonal_path(command layout.PaintCommand) bool {
	return chromium_border_has_diagonal_path_with_arc_policy(command,
		retain_degenerate_border_msaa)
}

fn chromium_border_has_diagonal_path_with_arc_policy(command layout.PaintCommand,
	retain_degenerate_arcs bool) bool {
	if command.svg_data == unsafe { nil } { return false }
	data := command.svg_data.path_data
	stride := layout.compatibility_clip_path_segment_stride
	mut x := f32(0)
	mut y := f32(0)
	mut start_x := f32(0)
	mut start_y := f32(0)
	mut has_point := false
	for index := 0; index + stride <= data.len; index += stride {
		kind := int(data[index])
		if kind == 5 {
			if has_point && x != start_x && y != start_y { return true }
			x = start_x
			y = start_y
			continue
		}
		next_x := data[index + 1]
		next_y := data[index + 2]
		if kind == 4 {
			if retain_degenerate_arcs {
				report_archived_border_msaa()
				return true
			}
			// SVG omits an arc whose endpoints coincide, and a zero radius
			// makes it a straight segment. Square CSS borders retain these
			// arc records, but they do not require a multisampled path pass.
			if !has_point { return true }
			if next_x == x && next_y == y { continue }
			if data[index + 7] != 0 && data[index + 8] != 0 { return true }
		} else if kind > 1 {
			return true
		}
		if kind == 0 {
			start_x = next_x
			start_y = next_y
		} else if has_point && next_x != x && next_y != y {
			return true
		}
		x = next_x
		y = next_y
		has_point = true
	}
	return false
}

fn transformed_raster_bounds(transform [6]f64, x f64, y f64, width f64, height f64) layout.LayoutRect {
	matrix := normalized_paint_transform(transform)
	mut left := math.inf(1)
	mut top := math.inf(1)
	mut right := math.inf(-1)
	mut bottom := math.inf(-1)
	// The four corners, without allocating a list of them for every command.
	for corner in 0 .. 4 {
		corner_x := if corner & 1 == 0 { x } else { x + width }
		corner_y := if corner < 2 { y } else { y + height }
		column := matrix[0] * corner_x + matrix[2] * corner_y + matrix[4]
		row := matrix[1] * corner_x + matrix[3] * corner_y + matrix[5]
		left = math.min(left, column)
		right = math.max(right, column)
		top = math.min(top, row)
		bottom = math.max(bottom, row)
	}
	return layout.LayoutRect{ x: left, y: top, width: right - left, height: bottom - top }
}

// Without the native GPU painter, the parts of an anti-aliased rectangle left
// between its clip-outs. A clip without antialiasing covers whole pixels, so
// each clip edge rounds to the nearest one.
fn clipped_out_rect_segments(command layout.PaintCommand) [][]f64 {
	mut clips := [][]f64{}
	for index := 0; index + 3 < command.clip_outs.len; index += 4 {
		clips << [math.round(command.clip_outs[index]), math.round(command.clip_outs[index + 2])]
	}
	clips.sort_with_compare(fn (a &[]f64, b &[]f64) int {
		first := unsafe { a[0] }
		second := unsafe { b[0] }
		return if first < second {
			-1
		} else if first > second {
			1
		} else {
			0
		}
	})
	end := command.x + command.width
	mut segments := [][]f64{}
	mut start := command.x
	for clip in clips {
		if clip[0] > start {
			segments << [start, math.min(clip[0], end)]
		}
		start = math.max(start, clip[1])
	}
	if end > start {
		segments << [start, end]
	}
	return segments
}

// Classify paths in their owning layer. A path in the document's root tile
// does not force an overlapping scroll button's independent tile to use MSAA.
$if test {
	fn chromium_msaa_layer_tiles(commands []layout.PaintCommand, layer layout.ChromiumRasterLayer,
		device_scale f64, tile_rows int, root bool) []int {
		triggers := chromium_msaa_triggers(commands).filter(it.command_index in layer.command_indices)
		origin_y := if root { 0.0 } else { math.floor(layer.bounds.y * device_scale) / device_scale }
		return chromium_msaa_tiles_for_triggers(triggers, origin_y, device_scale, tile_rows)
	}
}

// The triggers of each raster layer, in paint order. One pass: filtering
// them for every layer reserved room for all of them each time.
$if test {
	fn chromium_msaa_triggers_by_layer(triggers []ChromiumMSAATrigger, plan layout.ChromiumRasterLayerPlan) [][]ChromiumMSAATrigger {
		mut by_layer := [][]ChromiumMSAATrigger{len: plan.layers.len}
		for trigger in triggers {
			if trigger.command_index < plan.command_layers.len {
				layer := plan.command_layers[trigger.command_index]
				if layer >= 0 && layer < by_layer.len {
					by_layer[layer] << trigger
				}
			}
		}
		return by_layer
	}
}

// Each layer keeps its own vectors, including while temporarily inactive.
// Native setters copy their inputs before returning; the next preparation is
// the only writer of these shell-owned buffers.
struct ChromiumMSAAStorage {
mut:
	triggers []ChromiumMSAATrigger
	path_work ChromiumMSAAPathWork
	leaf_work ChromiumMSAALeafWork
	by_layer [][]ChromiumMSAATrigger
	legacy_tiles []i32
	tiles [][]i32
	grids []ChromiumRasterGrid
	raster_parents []int
}

fn (mut storage ChromiumMSAAStorage) update(commands []layout.PaintCommand,
	plan layout.ChromiumRasterLayerPlan, viewport_width int, viewport_height int,
	scroll_y f64, scale f64) {
	storage.update_for_device_viewport(commands, plan, viewport_width, viewport_height,
		viewport_width, viewport_height, scroll_y, scale, none)
}

fn (mut storage ChromiumMSAAStorage) update_for_device_viewport(commands []layout.PaintCommand,
	plan layout.ChromiumRasterLayerPlan, viewport_width int, viewport_height int,
	device_viewport_width int, device_viewport_height int, scroll_y f64, scale f64,
	root_extent ?layout.LayoutRect) {
	tile_rows := chromium_gpu_raster_tile_rows(int(math.ceil(f64(viewport_height) * scale)))
	tail := storage.queue_triggers(commands, ChromiumMSAAViewport{
		scroll_y: scroll_y
		height: f64(viewport_height)
		fringe: f64(tile_rows) / scale
	}, !chromium_serial_msaa_paths)
	for storage.by_layer.len < plan.layers.len {
		storage.by_layer << []ChromiumMSAATrigger{}
		storage.tiles << []i32{}
		storage.grids << ChromiumRasterGrid{}
	}
	for index in 0 .. storage.by_layer.len { storage.by_layer[index].clear() }
	for storage.raster_parents.len < plan.layers.len { storage.raster_parents << 0 }
	for index in 0 .. plan.layers.len {
		storage.raster_parents[index] = chromium_opacity_raster_parent(commands, plan, index)
	}
	storage.finish_triggers(tail)
	chromium_msaa_tiles_for_triggers_into(storage.triggers, 0, scale, tile_rows, mut storage.legacy_tiles)
	for trigger in storage.triggers {
		if trigger.command_index >= 0 && trigger.command_index < plan.command_layers.len {
			layer := plan.command_layers[trigger.command_index]
			if layer >= 0 && layer < plan.layers.len { storage.by_layer[layer] << trigger }
			if layer >= 0 && layer < plan.layers.len {
				parent := storage.raster_parents[layer]
				if parent != layer { storage.by_layer[parent] << trigger }
			}
		}
	}
	for index, layer in plan.layers {
		selected := storage.by_layer[index]
		root := index == 0
		if layer.legacy_raster {
			storage.grids[index].columns = 0
			storage.tiles[index].clear()
			storage.tiles[index] << storage.legacy_tiles
		} else {
			root_bounds := root_extent or { layer.bounds }
			content_width := if !root {
				layer.bounds.width
			} else if plan.empty_horizontal_overflow {
				f64(viewport_width)
			} else {
				math.max(f64(viewport_width), root_bounds.x + root_bounds.width)
			}
			content_height := if root { math.max(f64(viewport_height), root_bounds.y + root_bounds.height) } else { layer.bounds.height }
			update_chromium_raster_grid(selected, device_viewport_width, device_viewport_height, content_width, content_height,
				if root { 0.0 } else { math.floor(layer.bounds.x * scale) / scale },
				if root { -scroll_y } else { math.floor(layer.bounds.y * scale) / scale }, scale,
				mut storage.grids[index])
			origin_y := if root { 0.0 } else { math.floor(layer.bounds.y * scale) / scale }
			chromium_msaa_tiles_for_triggers_into(selected, origin_y, scale, tile_rows, mut storage.tiles[index])
		}
	}
}

fn (mut app BrowserApp) update_chromium_viewport_raster_plan() {
	stage := processmetrics.begin_instruction_stage('viewport_raster_plan')
	defer { stage.finish() }
	$if macos {
		if app.page_zoom != 1 || app.document == unsafe { nil } { return }
		scale := C.native_raster_device_pixel_ratio()
		viewport := layout.LayoutRect{0, app.scroll_y, app.viewport_width, app.viewport_height}
		if !layout.chromium_raster_cull_changed(app.document, viewport, scale, &app.chromium_raster_plan) {
			return
		}
		previous := if scroll_raster_damage_diagnostics { app.chromium_raster_plan.paint_cull_description() } else { '' }
		layout.update_chromium_raster_layer_plan_for_viewport(app.document, app.paint_commands,
			scale, viewport, mut app.chromium_raster_plan)
		if scroll_raster_damage_diagnostics {
			eprintln('VOX_SCROLL_RASTER_PLAN_DISCARD revision=${app.document.paint_content_revision()} from ${previous} to ${app.chromium_raster_plan.paint_cull_description()}')
		}
		// A changed interest rect can change compositor grouping and dither
		// origins. Pixels retained under the preceding plan cannot be reused.
		C.native_discard_scroll_raster()
	}
}

const overlap_initial_document_clear = os.getenv('VOX_OVERLAP_INITIAL_DOCUMENT_CLEAR') == '1'

fn C.native_start_initial_document_clear(width f32, height f32) voidptr
fn C.native_finish_initial_document_clear(work voidptr)

fn (mut app BrowserApp) prepare_chromium_msaa_tiles(window_width int, window_height int) {
	$if macos {
		// A deferred frame cannot enter scroll raster reuse. Its first draw
		// clears the complete bitmap after this pixel-free setup.
		clear := if overlap_initial_document_clear && app.scroll_raster_frame_deferred
			&& os.getenv('VOX_DISABLE_SCROLL_RASTER_DAMAGE_OPTIMIZATIONS') == '' {
			C.native_start_initial_document_clear(f32(window_width), f32(window_height))
		} else { voidptr(0) }
		defer { if clear != unsafe { nil } { C.native_finish_initial_document_clear(clear) } }
		app.set_chromium_msaa_tiles()
	}
}

fn (mut app BrowserApp) set_chromium_msaa_tiles() {
	stage := processmetrics.begin_instruction_stage('raster_tile_setup')
	defer { stage.finish() }
	$if macos {
		document_geometry_grid = DocumentGeometryGrid{}
		document_picture_grid = DocumentGeometryGrid{}
		app.chromium_background_uses_local_origin = false
		scale := C.native_raster_device_pixel_ratio()
		layout_scale := if app.document != unsafe { nil } { app.document.layout_coordinate_scale() } else { 1.0 }
		if chromium_paint_layer_diagnostics {
			top := app.scroll_y * layout_scale
			bottom := (app.scroll_y + app.viewport_height) * layout_scale
			for index, command in app.paint_commands {
				owner := app.chromium_raster_plan.command_layers[index]
				if owner >= 0 && (command.y + command.height < top || command.y > bottom) { continue }
				eprintln('VOX_PAINT_COMMAND index=${index} kind=${command.kind} owner=${owner} xywh=${command.x},${command.y},${command.width},${command.height}')
				eprintln('VOX_PAINT_GEOMETRY index=${index} matrix=${normalized_paint_transform(command.transform)} aa=${command.antialiased_rect} radius=${command.radius} clip_outs=${command.clip_outs}')
				if effect := command.visual_layer_data {
					eprintln('VOX_PAINT_EFFECT index=${index} kind=${effect.kind} opacity=${effect.opacity} blend=${effect.blend_mode} filter=${effect.filter != none} scope=${effect.scope_id}')
				}
			}
		}
		app.chromium_msaa_storage.update_for_device_viewport(app.paint_commands, app.chromium_raster_plan,
			app.viewport_width, app.viewport_height,
			int(math.ceil(app.viewport_width * layout_scale)), int(math.ceil(app.viewport_height * layout_scale)),
			app.scroll_y, scale, chromium_root_raster_extent(app.document))
		count := app.chromium_raster_plan.layers.len
		app.chromium_raster_tiles = app.chromium_msaa_storage.tiles[..count]
		app.chromium_raster_grids = app.chromium_msaa_storage.grids[..count]
		if chromium_msaa_tile_diagnostics {
			app.report_chromium_msaa_tiles()
		}
		C.native_set_chromium_raster_scroll_y(app.scroll_y)
		C.native_set_chromium_raster_layer(0, 0, 1)
		C.native_set_chromium_save_layer_image_raster(0, 0, 0, 0, 0)
		C.native_set_chromium_msaa_tiles(unsafe { nil }, 0,
			chromium_gpu_raster_tile_rows(int(math.ceil(f64(app.viewport_height) * scale))))
	}
}

fn (app &BrowserApp) report_chromium_msaa_tiles() {
	revision := if app.document != unsafe { nil } { app.document.paint_content_revision() } else { u64(0) }
	for layer in 0 .. app.chromium_msaa_storage.by_layer.len {
		if layer >= app.chromium_raster_tiles.len { break }
		triggers := app.chromium_msaa_storage.by_layer[layer]
		mut listed := []string{}
		for trigger in triggers {
			if listed.len >= 24 { break }
			kind := if trigger.command_index >= 0 && trigger.command_index < app.paint_commands.len {
				app.paint_commands[trigger.command_index].kind
			} else { '?' }
			listed << '${trigger.command_index}:${kind}@${int(trigger.left)},${int(trigger.top)}'
		}
		grid := if layer < app.chromium_raster_grids.len { app.chromium_raster_grids[layer] } else { ChromiumRasterGrid{} }
		eprintln('VOX_MSAA_TILES revision=${revision} layer=${layer} tiles=${app.chromium_raster_tiles[layer]} grid=${grid.tile_width}x${grid.tile_height}/${grid.columns} cells=${grid.cells} triggers=${triggers.len} ${listed.join(' ')}')
	}
}

fn (mut app BrowserApp) select_chromium_raster_layer(index int) {
	$if macos {
		document_geometry_grid = DocumentGeometryGrid{}
		document_picture_grid = DocumentGeometryGrid{}
		compositor_raster_phase = [2]f64{}
		compositor_capture_bounds = none
		if index < 0 || index >= app.chromium_raster_plan.layers.len
			|| index >= app.chromium_raster_tiles.len {
			return
		}
		original := app.chromium_raster_plan.layers[index]
		set_chromium_image_decode_scope(if index == 0 || original.legacy_raster { 0 } else { index })
		raster_index := if index < app.chromium_msaa_storage.raster_parents.len {
			app.chromium_msaa_storage.raster_parents[index]
		} else { index }
		layer := app.chromium_raster_plan.layers[raster_index]
		app.chromium_background_uses_local_origin = raster_index > 0 && !layer.legacy_raster
		scale := C.native_raster_device_pixel_ratio()
		phase_origin := layer.compositor_origin or { [layer.bounds.x, layer.bounds.y]! }
		compositor_shape_basis = f32(1 / app.document.layout_coordinate_scale())
		select_compositor_raster_phase(phase_origin[0], phase_origin[1],
			app.document.rendering_device_pixel_ratio(), scale,
			raster_index > 0 && layer.composited_contents && !layer.legacy_raster)
		if size := layer.compositor_size {
			compositor_capture_bounds = compositor_picture_capture_bounds(phase_origin, size,
				app.document.rendering_device_pixel_ratio(), scale)
		}
		x := if raster_index == 0 || layer.legacy_raster {
			0.0
		} else {
			math.floor(layer.bounds.x * scale) / scale
		}
		y := if raster_index == 0 || layer.legacy_raster {
			0.0
		} else {
			math.floor(layer.bounds.y * scale) / scale
		}
		C.native_set_chromium_raster_layer(x, y, int(raster_index == 0 || layer.legacy_raster))
		C.native_set_chromium_raster_layer_size(layer.bounds.width, layer.bounds.height)
		C.native_set_chromium_paint_origin(original.fixed_opacity_paint_origin_x,
			original.fixed_opacity_paint_origin_y, i32(raster_index != index))
		direct_image := app.page_zoom == 1 && chromium_direct_image_layer_supported(app.paint_commands, app.chromium_raster_plan, index)
		C.native_set_chromium_direct_image_layer(i32(direct_image))
		C.native_set_chromium_layer_shared_recording(i32(!direct_image && app.page_zoom == 1 && chromium_shared_recording_layer_supported(app.paint_commands, app.chromium_raster_plan, index)))
		tiles := app.chromium_raster_tiles[raster_index]
		pointer := if tiles.len > 0 { &tiles[0] } else { unsafe { &i32(nil) } }
		rows := chromium_gpu_raster_tile_rows(int(math.ceil(f64(app.viewport_height) * scale)))
		C.native_set_chromium_msaa_tiles(pointer, tiles.len, rows)
		C.native_set_chromium_save_layer_image_raster(0, 0, 0, 0, 0)
		if app.chromium_raster_grids.len > 0 {
			root_grid := app.chromium_raster_grids[0]
			if bounds := chromium_save_layer_image_bounds(app.paint_commands,
				app.chromium_raster_plan, raster_index, root_grid, scale) {
				C.native_set_chromium_save_layer_image_raster(bounds.x, bounds.y,
					bounds.width, bounds.height, i32(root_grid.tile_height))
			}
		}
		if raster_index < app.chromium_raster_grids.len {
			original_grid := app.chromium_raster_grids[raster_index]
			grid := if raster_index == 0 {
				chromium_root_capture_grid(original_grid, app.viewport_width, scale,
					app.document.layout_coordinate_scale(), chromium_root_capture_width)
			} else { original_grid }
			if grid.tile_width != original_grid.tile_width && chromium_paint_layer_diagnostics {
				eprintln('VOX_ROOT_CAPTURE_WIDTH from=${original_grid.tile_width} to=${grid.tile_width} rows=${grid.tile_height} columns=${grid.columns}')
			}
			if grid.columns > 0 {
				set_document_geometry_grid(grid, x, y, layer.bounds.height, scale, raster_index == 0)
				root := chromium_root_capture_grid(app.chromium_raster_grids[0], app.viewport_width,
					scale, app.document.layout_coordinate_scale(), chromium_root_capture_width)
				document_picture_grid = picture_raster_grid(document_geometry_grid, root, layer)
				cell_pointer := if grid.native_cells.len > 0 {
					&grid.native_cells[0]
				} else {
					unsafe { &i32(nil) }
				}
				C.native_set_chromium_msaa_grid(cell_pointer, grid.native_cells.len, grid.tile_width, grid.tile_height, grid.columns)
			}
		}
	}
}
