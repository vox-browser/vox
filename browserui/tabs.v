module browserui

import ui
import browsertabs
import math
import platform

pub struct Tab {
pub:
	index    int
	title    string
	icon     string
	loading  bool
	loading_frame int
	hibernated bool
	hibernate_action string
	x        f64
	width    f64 // distance between tab origins; shoulders overlap by 10px
	selected bool
	dragging bool
	color    browsertabs.TabColor
	color_action string
	rename_action string
}

// Inactive tabs sit slightly lighter than the strip so each silhouette reads as
// a tab, with a softer outline; the selected tab matches the toolbar below it.
const tab_strip_bg = u32(0xd8d8d8)
const tab_strip_edge = u32(0xadadad)
const tab_inactive_edge = u32(0xbababa)
const tab_selected_text = u32(0x1f1f1f)
const tab_inactive_text = u32(0x555555)
const tab_glyph = u32(0x666666)
// Favicons, the loading arc and fallback icons share one slot, centered on the
// title's line with room before the text.
const tab_icon_x = 14.0
const tab_title_x = 36.0

fn tab_loading_icon_id(index int) string {
	return 'tab-icon-${index}'
}

fn tab_loading_vector(frame int) ui.VectorPath {
	mut points := []ui.VectorPoint{cap: 33}
	start := f64(frame % 60) * 2 * math.pi / 60 - math.pi / 2
	for step in 0 .. 33 {
		angle := start + f64(step) * 1.5 * math.pi / 32
		points << ui.VectorPoint{ x: 8 + 6 * math.cos(angle), y: 8 + 6 * math.sin(angle) }
	}
	return ui.VectorPath{
		points: points
		closed: false
		fill_enabled: false
		stroke: 0x1a73e8
		stroke_width: 2
	}
}

// The same rotating arc occupies the favicon slot on every UI2 backend.
pub fn tab_loading_icon(index int, frame int) ui.Element {
	return ui.Element{
		...ui.view(tab_loading_icon_id(index), ui.rect(tab_icon_x, 4, 16, 16), ui.BoxStyle{ transparent: true }, [])
		vector: tab_loading_vector(frame)
		accessibility_label: tr('tab.loading')
	}
}

$if vox_ui2 ? {
	pub fn refresh_tab_loading_icon(index int, frame int) {
		$if macos && !ui_custom_rendering ? {
			scratch := platform.begin_thread_scratch('tab loading vector')
			defer { scratch.finish() }
			update_embedded_vector_path(tab_loading_icon_id(index), tab_loading_vector(frame))
		} $else {
			persistent := platform.enter_persistent()
			defer { platform.leave_persistent(persistent) }
			icon := tab_loading_icon(index, frame)
			ui.refresh_element(icon.id, icon)
		}
	}
}

fn tab_context_menu(tab Tab) []ui.MenuEntry {
	mut entries := []ui.MenuEntry{}
	if tab.hibernate_action != '' {
		entries << ui.MenuEntry{
			id: tab.hibernate_action
			title: if tab.hibernated { tr('tab.wake') } else { tr('tab.hibernate') }
		}
	}
	if tab.color_action != '' { entries << ui.MenuEntry{ id: tab.color_action, title: tr('tab.color.menu') } }
	if tab.rename_action != '' { entries << ui.MenuEntry{ id: tab.rename_action, title: tr('tab.rename.menu') } }
	return entries
}

pub fn tab_fill(color browsertabs.TabColor, selected bool) u32 {
	if selected {
		return match color {
			.none { u32(0xf7f7f7) }
			.red { u32(0xffd6d6) }
			.orange { u32(0xffe0bd) }
			.yellow { u32(0xffefb0) }
			.green { u32(0xd0edcf) }
			.blue { u32(0xd0e4ff) }
			.purple { u32(0xe6d8fa) }
			.pink { u32(0xfad5e7) }
		}
	}
	return match color {
		.none { u32(0xe4e4e4) }
		.red { u32(0xe9b3b3) }
		.orange { u32(0xe9c49e) }
		.yellow { u32(0xe6d793) }
		.green { u32(0xafd0ad) }
		.blue { u32(0xadc6e6) }
		.purple { u32(0xc6b5df) }
		.pink { u32(0xdfb1c7) }
	}
}

pub fn tab_color_rows(selected browsertabs.TabColor) []MenuRow {
	mut rows := [MenuRow{ text: tr('tab.color.group'), group: true }]
	for color in [browsertabs.TabColor.none, .red, .orange, .yellow, .green, .blue, .purple, .pink] {
		rows << MenuRow{
			id: 'tab-color-${color}'
			text: if color == .none { tr('tab.color.default') } else { tab_color_text(color.str()) }
			checked: color == selected
		}
	}
	return rows
}

fn tab_cubic(mut points []ui.VectorPoint, c1 ui.VectorPoint, c2 ui.VectorPoint, end ui.VectorPoint) {
	start := points.last()
	for i in 1 .. 17 {
		t := f64(i) / 16
		u := 1 - t
		points << ui.VectorPoint{
			x: u * u * u * start.x + 3 * u * u * t * c1.x + 3 * u * t * t * c2.x + t * t * t * end.x
			y: u * u * u * start.y + 3 * u * u * t * c1.y + 3 * u * t * t * c2.y + t * t * t * end.y
		}
	}
}

// The previous silhouette, with smooth shoulder tangents and a half-pixel
// inset for its 1px outline. The same contour reaches both UI2 backends.
fn classic_tab_outline(width f64, height f64) []ui.VectorPoint {
	bottom := height - 0.5
	// The shoulder's lower control point follows the tab height so taller
	// compact tabs keep the same silhouette (at 24 this is exactly 7.5).
	shoulder := 4.5 + (bottom - 4.5) * 3.0 / 19.0
	mut points := [ui.VectorPoint{ x: 0.5, y: bottom }]
	tab_cubic(mut points, ui.VectorPoint{ x: 5.5, y: bottom }, ui.VectorPoint{ x: 10.5, y: shoulder }, ui.VectorPoint{ x: 11.5, y: 4.5 })
	tab_cubic(mut points, ui.VectorPoint{ x: 12.5, y: 1.5 }, ui.VectorPoint{ x: 13.5, y: 0.5 }, ui.VectorPoint{ x: 16.5, y: 0.5 })
	points << ui.VectorPoint{ x: width - 16.5, y: 0.5 }
	tab_cubic(mut points, ui.VectorPoint{ x: width - 13.5, y: 0.5 }, ui.VectorPoint{ x: width - 12.5, y: 1.5 }, ui.VectorPoint{ x: width - 11.5, y: 4.5 })
	tab_cubic(mut points, ui.VectorPoint{ x: width - 10.5, y: shoulder }, ui.VectorPoint{ x: width - 5.5, y: bottom }, ui.VectorPoint{ x: width - 0.5, y: bottom })
	return points
}

// A plus of two bars, `size` long and `thickness` wide, centered on (cx, cy)
// and turned by `angle` radians; a quarter turn gives the close cross. One
// filled contour keeps the glyph crisp on both UI2 backends, unlike a font's
// × or + whose weight and baseline vary.
fn tab_cross_glyph(cx f64, cy f64, size f64, thickness f64, angle f64) []ui.VectorPoint {
	h := size / 2
	t := thickness / 2
	corners := [[-t, -h], [t, -h], [t, -t], [h, -t], [h, t], [t, t], [t, h], [-t, h], [-t, t],
		[-h, t], [-h, -t], [-t, -t]]
	cos := math.cos(angle)
	sin := math.sin(angle)
	mut points := []ui.VectorPoint{cap: corners.len}
	for corner in corners {
		points << ui.VectorPoint{ x: cx + corner[0] * cos - corner[1] * sin, y: cy + corner[0] * sin + corner[1] * cos }
	}
	return points
}

fn tab_fallback_icon(tab Tab) ui.Element {
	if tab.title == 'Apps' {
		mut squares := []ui.Element{}
		for row in 0 .. 3 {
			for col in 0 .. 3 {
				squares << ui.view('tab-app-square-${tab.index}-${row}-${col}', ui.rect(2 + col * 4, 3 + row * 4, 3, 3), ui.BoxStyle{
					bg: [
						u32(0xe85447),
						0xf5b838,
						0x47a873,
					][(row + col) % 3]
				}, [])
			}
		}
		return ui.view('tab-icon-${tab.index}', ui.rect(tab_icon_x, 4, 16, 16), ui.BoxStyle{ transparent: true }, squares)
	}
	// A blank page with a clipped corner stands in for a missing favicon.
	return ui.Element{
		...ui.view('tab-icon-${tab.index}', ui.rect(tab_icon_x, 4, 16, 16), ui.BoxStyle{ transparent: true }, [])
		vector: ui.VectorPath{
			points:       [ui.VectorPoint{ x: 3.5, y: 1.5 }, ui.VectorPoint{ x: 9.5, y: 1.5 },
				ui.VectorPoint{ x: 12.5, y: 4.5 }, ui.VectorPoint{ x: 12.5, y: 14.5 },
				ui.VectorPoint{ x: 3.5, y: 14.5 }]
			fill:         0xfbfbfb
			stroke:       0x8a8a8a
			stroke_width: 1
		}
	}
}

fn classic_caption_buttons(strip_height f64) []ui.Element {
	colors := [u32(0xff5f57), 0xffbd2e, 0x28c840]!
	// A taller compact strip centers the window controls instead of leaving
	// them pinned to its top edge.
	offset := if strip_height > classic_strip_height { (strip_height - classic_strip_height) / 2 } else { 0.0 }
	mut buttons := []ui.Element{cap: 3}
	$if macos {
		for index, action in ['close', 'minimize', 'fullscreen'] {
			label := tr(['window.mac-close', 'window.mac-minimize', 'window.fullscreen'][index])
			buttons << ui.Element{
				...ui.button('window-${action}', ['×', '−', '⤢'][index],
					ui.rect(8 + f64(index) * 18, 7.5 + offset, 14, 14),
					ui.BoxStyle{ bg: colors[index], radius: 7 }, ui.TextStyle{ size: 11, color: 0x252525, bold: true })
				tooltip:             label
				accessibility_label: label
			}
		}
	} $else {
		for index, action in ['close', 'minimize', 'zoom'] {
			buttons << ui.Element{
				...ui.button('window-${action}', '', ui.rect(10 + f64(index) * 16, 8 + offset, 12, 12),
					ui.BoxStyle{ bg: colors[index], radius: 6 }, ui.TextStyle{})
				tooltip:             window_button_text(action)
				accessibility_label: window_button_text(action)
			}
		}
	}
	return buttons
}

@[params]
pub struct TabStripOptions {
pub:
	windows_style bool
	maximized     bool
	// Compact strips use the taller touch band; the tab silhouettes follow it.
	compact bool
}

const classic_strip_height = 29.0

pub fn tab_strip(width f64, tabs []Tab, new_x f64, options TabStripOptions) ui.Element {
	windows_style := options.windows_style
	height := if windows_style {
		windows_strip_height
	} else if options.compact {
		compact_tab_strip_height
	} else {
		classic_strip_height
	}
	mut children := if windows_style {
		windows_caption_buttons(width, options.maximized)
	} else {
		classic_caption_buttons(height)
	}
	top := if windows_style || options.compact { 6.0 } else { 5.0 }
	tab_height := height - top
	band := (tab_height - 16) / 2
	mut inactive := []ui.Element{}
	mut selected := []ui.Element{}
	mut dragged := []ui.Element{}
	for tab in tabs {
		paint_width := if windows_style { tab.width } else { tab.width + 10 }
		mut content := []ui.Element{}
		icon := if tab.loading {
			tab_loading_icon(tab.index, tab.loading_frame)
		} else if tab.icon != '' {
			ui.image('tab-icon-${tab.index}', tab.icon, ui.rect(tab_icon_x, 4, 16, 16))
		} else {
			tab_fallback_icon(tab)
		}
		content << ui.Element{ ...icon, frame: ui.rect(tab_icon_x, band, 16, 16) }
		// The title, icon and close cross share the 16px band centered in the tab.
		content << ui.label('tab-title-${tab.index}', if tab.hibernated { '💤 ${tab.title}' } else { tab.title }, ui.rect(tab_title_x, band, math.max(0.0, paint_width - 30 - tab_title_x), 16),
			ui.TextStyle{ size: 12, color: if tab.selected { tab_selected_text } else { tab_inactive_text } })
		close := ui.Element{
			...ui.button('tab-close:${tab.index}', '', ui.rect(paint_width - 26, band, 16, 16), ui.BoxStyle{ transparent: true, bg: 0xd5d9df, radius: 4 }, ui.TextStyle{})
			vector:              ui.VectorPath{
				points: tab_cross_glyph(8, 8, if windows_style { 12 } else { 10 }, 1.25, math.pi / 4)
				fill:   tab_glyph
			}
			tooltip:             close_tab_text(tab.title)
			accessibility_label: close_tab_text(tab.title)
		}
		content << if windows_style { windows_glyph_button(close) } else { close }
		// The selected tab opens into the toolbar. An inactive tab's lighter
		// outline gives way to the strip's edge along its foot.
		surface := if windows_style {
			windows_tab_surface(tab)
		} else {
			content << if tab.selected {
				ui.view('tab-seam-${tab.index}', ui.rect(1, tab_height - 1, paint_width - 2, 1), ui.BoxStyle{ bg: tab_fill(tab.color, true) }, [])
			} else {
				ui.view('tab-foot-${tab.index}', ui.rect(0, tab_height - 1, paint_width, 1), ui.BoxStyle{ bg: tab_strip_edge }, [])
			}
			ui.VectorPath{
				points:       classic_tab_outline(paint_width, tab_height)
				fill:         tab_fill(tab.color, tab.selected)
				stroke:       if tab.selected { tab_strip_edge } else { tab_inactive_edge }
				stroke_width: 1
			}
		}
		element := ui.Element{
			...ui.view('tab-${tab.index}', ui.rect(tab.x, top, paint_width, tab_height), ui.BoxStyle{ transparent: true }, content)
			vector:              surface
			key:                 'tab-${tab.index}'
			action_id:           'tabdrag-${tab.index}'
			clickable:           true
			draggable:           true
			menu:                tab_context_menu(tab)
			tooltip:             tab.title
			accessibility_role:  'tab'
			accessibility_label: tab.title
			accessibility_value: if tab.selected { 'selected' } else { '' }
		}
		if tab.dragging {
			dragged << element
		} else if tab.selected {
			selected << element
		} else {
			inactive << element
		}
	}
	// Earlier inactive tabs overlap later ones. The selected tab, and then a
	// dragged tab, paint above their neighbors rather than becoming pill buttons.
	children << inactive.reverse()
	children << selected
	children << dragged
	new_button := ui.Element{
		...ui.button('tab-new', '', ui.rect(new_x, top, 28, tab_height), ui.BoxStyle{ transparent: true, bg: 0xd5dbe3, radius: 5 }, ui.TextStyle{})
		vector:              ui.VectorPath{
			points: tab_cross_glyph(14, band + 8, if windows_style { 14 } else { 11 }, 1.4, 0)
			fill:   tab_glyph
		}
		tooltip:             tr('tab.new')
		accessibility_label: tr('tab.new')
	}
	children << if windows_style { windows_glyph_button(new_button) } else { new_button }
	background := if windows_style {
		ui.BoxStyle{ bg: windows_strip_bg }
	} else {
		ui.BoxStyle{ bg: tab_strip_bg, border_bottom: 1, border_color: tab_strip_edge }
	}
	return ui.Element{
		...ui.view('tab-strip', ui.rect(0, 0, width, height), background, children)
		accessibility_role: 'tab_list'
		action_id:          'window-drag'
		clickable:          true
	}
}
