module layout

import css
import math
import platform

// Preserve computed color precision for opaque solid sides that share one
// color. Invisible sides need no matching color; a border-bottom is common.
fn chromium_border_srgb_color(handle voidptr, widths BoxEdges, colors BoxColors,
	styles BoxBorderStyles) &PaintSRGBColor {
	return chromium_border_srgb_color_with_alpha(handle, widths, colors, styles, false)
}

fn chromium_border_srgb_color_with_alpha(handle voidptr, widths BoxEdges, colors BoxColors,
	styles BoxBorderStyles, allow_translucent bool) &PaintSRGBColor {
	if handle == unsafe { nil } { return unsafe { platform.null_reference[PaintSRGBColor]() } }
	node := unsafe { &Node(handle) }
	if node.document().font_rendering_policy() != .chromium { return unsafe { platform.null_reference[PaintSRGBColor]() } }
	computed := unsafe { &css.ComputedProperties(node.computed_values()) }
	properties := [css.PropertyID.border_top_color, .border_right_color, .border_bottom_color,
		.border_left_color]!
	sizes := [widths.top, widths.right, widths.bottom, widths.left]!
	side_colors := [colors.top, colors.right, colors.bottom, colors.left]!
	side_styles := [styles.top, styles.right, styles.bottom, styles.left]!
	mut chosen := unsafe { &PaintSRGBColor(nil) }
	mut fractional := false
	for index, size in sizes {
		if size <= 0 || side_styles[index] in [.none, .hidden] { continue }
		if side_styles[index] != .solid || (!allow_translucent && side_colors[index].a != 255) {
			return unsafe { platform.null_reference[PaintSRGBColor]() }
		}
		value := computed.typed_property_value(properties[index]) or { return unsafe { platform.null_reference[PaintSRGBColor]() } }
		components := value.srgb_paint_components() or { return unsafe { platform.null_reference[PaintSRGBColor]() } }
		if !allow_translucent && components[3] != 1 { return unsafe { platform.null_reference[PaintSRGBColor]() } }
		serialized := side_colors[index].serialize()
		if chosen != unsafe { nil } {
			if chosen.components != components || chosen.serialized != serialized {
				return unsafe { platform.null_reference[PaintSRGBColor]() }
			}
		} else {
			chosen = &PaintSRGBColor{serialized, components}
		}
		bytes := [side_colors[index].r, side_colors[index].g, side_colors[index].b]!
		for channel in 0 .. 3 {
			fractional = fractional || math.abs(components[channel] * 255 - f64(bytes[channel])) > 1e-6
		}
		fractional = fractional || math.abs(components[3] * 255 - f64(side_colors[index].a)) > 1e-6
	}
	return if fractional { chosen } else { unsafe { nil } }
}

fn retain_chromium_border_color(mut commands []PaintCommand, start int, handle voidptr,
	widths BoxEdges, colors BoxColors, styles BoxBorderStyles, radii BoxRadii) {
	if start >= commands.len { return }
	retain_chromium_dashed_border_color(mut commands, start, handle, widths, colors, styles)
	remaining := unsafe { commands[start..] }
	partial := remaining.any(it.kind == 'paint_partial_rounded_border')
	color := chromium_border_srgb_color_with_alpha(handle, widths, colors, styles, partial)
	if color == unsafe { nil } { return }
	for index in start .. commands.len {
		command := commands[index]
		if command.color != color.serialized { continue }
		if command.kind == 'draw_svg_path' && box_radii_are_zero(radii) {
			// A single square side is exactly a rectangle. Keep its float color
			// on the rectangle player instead of quantizing a generic SVG path.
			sizes := [widths.top, widths.right, widths.bottom, widths.left]!
			if sizes.filter(it > 0).len != 1 { continue }
			mut x := command.x
			mut y := command.y
			mut width := command.width
			mut height := command.height
			if widths.top > 0 { height = math.round(widths.top) }
			if widths.right > 0 {
				width = math.round(widths.right)
				x += command.width - width
			}
			if widths.bottom > 0 {
				height = math.round(widths.bottom)
				y += command.height - height
			}
			if widths.left > 0 { width = math.round(widths.left) }
			commands[index] = PaintCommand{
				...command
				kind:             'fill_rect'
				x:                x
				y:                y
				width:            width
				height:           height
				svg_data:         unsafe { nil }
				srgb_color_data:  color
				antialiased_rect: true
			}
		} else if command.kind == 'paint_uniform_border'
			|| rounded_single_border_mode(command.kind) != 0 || command.kind in [
			'fill_rect',
			'fill_rounded_rect',
		] {
			commands[index].srgb_color_data = color
		}
	}
}

// A dashed side is a stroked path. Retain its computed channels before the
// compatibility color string rounds alpha and RGB to bytes.
fn retain_chromium_dashed_border_color(mut commands []PaintCommand, start int, handle voidptr,
	widths BoxEdges, colors BoxColors, styles BoxBorderStyles) {
	if handle == unsafe { nil } { return }
	node := unsafe { &Node(handle) }
	if node.document().font_rendering_policy() != .chromium { return }
	sizes := [widths.top, widths.right, widths.bottom, widths.left]!
	side_styles := [styles.top, styles.right, styles.bottom, styles.left]!
	side_colors := [colors.top, colors.right, colors.bottom, colors.left]!
	properties := [css.PropertyID.border_top_color, .border_right_color, .border_bottom_color,
		.border_left_color]!
	mut edge := -1
	for index, size in sizes {
		if size <= 0 { continue }
		if edge >= 0 || side_styles[index] != .dashed { return }
		edge = index
	}
	if edge < 0 { return }
	computed := unsafe { &css.ComputedProperties(node.computed_values()) }
	value := computed.typed_property_value(properties[edge]) or { return }
	components := value.srgb_paint_components() or { return }
	color := side_colors[edge]
	serialized := color.serialize()
	for index in start .. commands.len {
		command := unsafe { &commands[index] }
		if command.kind != 'draw_svg_path' || command.stroke_color != serialized
			|| command.svg_data == unsafe { nil } { continue }
		commands[index].svg_data = &PaintSVGPathData{
			...command.svg_data
			svg_solid_color_data: retained_svg_solid_color_data_with_srgb('', none,
				serialized, color, none, components)
		}
	}
}
