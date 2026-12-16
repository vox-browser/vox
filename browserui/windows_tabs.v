module browserui

import math
import ui

pub const windows_strip_height = 36.0
pub const windows_caption_width = 3 * 46.0

// Keep the host's draggable rectangle between the last interactive element
// and the caption buttons, even when the visible range is full.
pub fn windows_drag_area(width f64, new_x f64) ui.Rect {
	left := new_x + 28
	return ui.rect(left, 0, math.max(0.0, width - windows_caption_width - left), windows_strip_height)
}

fn windows_caption_icon(action string, maximized bool) ui.VectorPath {
	theme := chrome_theme()
	if action == 'close' {
		return ui.VectorPath{
			points: tab_cross_glyph(23, 18, 14, 1.2, math.pi / 4)
			fill:   theme.text_strong
		}
	}
	mut points := [ui.VectorPoint{ x: 18, y: 18.5 }, ui.VectorPoint{ x: 28, y: 18.5 }]
	if action == 'zoom' {
		points = if maximized {
			// Two overlapping frames, traced as a single continuous path.
			[ui.VectorPoint{ x: 20.5, y: 15.5 }, ui.VectorPoint{ x: 20.5, y: 12.5 },
				ui.VectorPoint{ x: 28.5, y: 12.5 }, ui.VectorPoint{ x: 28.5, y: 20.5 },
				ui.VectorPoint{ x: 25.5, y: 20.5 }, ui.VectorPoint{ x: 25.5, y: 15.5 },
				ui.VectorPoint{ x: 17.5, y: 15.5 }, ui.VectorPoint{ x: 17.5, y: 23.5 },
				ui.VectorPoint{ x: 25.5, y: 23.5 }, ui.VectorPoint{ x: 25.5, y: 20.5 }]
		} else {
			[ui.VectorPoint{ x: 18.5, y: 13.5 }, ui.VectorPoint{ x: 27.5, y: 13.5 },
				ui.VectorPoint{ x: 27.5, y: 22.5 }, ui.VectorPoint{ x: 18.5, y: 22.5 }]
		}
	}
	return ui.VectorPath{
		points:       points
		closed:       action == 'zoom' && !maximized
		fill_enabled: false
		stroke:       theme.text_strong
		stroke_width: 1
	}
}

// The custom renderer paints a button's hover fill over its vector.
// Layer a non-interactive glyph above the button so it stays visible.
fn windows_glyph_button(button ui.Element) ui.Element {
	bounds := ui.rect(0, 0, button.frame.width, button.frame.height)
	return ui.view('${button.id}-container', button.frame, ui.BoxStyle{ transparent: true }, [
		ui.Element{
			...button
			frame:        bounds
			native_style: true
			vector:       ui.VectorPath{}
		},
		ui.Element{
			...ui.view('${button.id}-glyph', bounds, ui.BoxStyle{ transparent: true }, [])
			vector: button.vector
		},
	])
}

fn windows_caption_buttons(width f64, maximized bool) []ui.Element {
	mut buttons := []ui.Element{}
	theme := chrome_theme()
	for i, action in ['close', 'zoom', 'minimize'] {
		label := match action {
			'zoom' {
				if maximized { tr('window.restore') } else { tr('window.maximize') }
			}
			'close' { tr('window.win-close') }
			else { tr('window.win-minimize') }
		}
		frame := ui.rect(width - (i + 1) * 46, 0, 46, windows_strip_height)
		buttons << windows_glyph_button(ui.Element{
			...ui.button('window-${action}', '', frame, ui.BoxStyle{
				transparent: true
				bg:          if action == 'close' { u32(0xff6868) } else { theme.button }
			}, ui.TextStyle{})
			vector:              windows_caption_icon(action, maximized)
			tooltip:             label
			accessibility_label: label
		})
	}
	return buttons
}

fn windows_tab_surface(tab Tab) ui.VectorPath {
	theme := chrome_theme()
	if !tab.selected && !tab.dragging && tab.color == .none {
		return ui.VectorPath{
			points:       [ui.VectorPoint{ x: tab.width - 0.5, y: 7 },
				ui.VectorPoint{ x: tab.width - 0.5, y: 23 }]
			fill_enabled: false
			closed:       false
			stroke:       theme.tab_inactive_edge
			stroke_width: 1
		}
	}
	w := tab.width - 1
	mut points := [ui.VectorPoint{ y: 30 }, ui.VectorPoint{ y: 8 }]
	tab_cubic(mut points, ui.VectorPoint{ y: 3.6 }, ui.VectorPoint{ x: 3.6 }, ui.VectorPoint{ x: 8 })
	points << ui.VectorPoint{ x: w - 8 }
	tab_cubic(mut points, ui.VectorPoint{ x: w - 3.6 }, ui.VectorPoint{ x: w, y: 3.6 }, ui.VectorPoint{ x: w, y: 8 })
	points << ui.VectorPoint{ x: w, y: 30 }
	return ui.VectorPath{ points: points, fill: tab_fill(tab.color, tab.selected) }
}
