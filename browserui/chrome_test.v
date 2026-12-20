module browserui

import ui

fn test_tabs_share_controls_actions_and_accessibility() {
	strip := tab_strip(800, [Tab{ index: 2, title: 'Saved', x: 62, width: 184, selected: true, icon: '/icon.png' }], 258)
	assert strip.id == 'tab-strip'
	assert strip.children[0].id == 'window-close'
	assert strip.children[1].id == 'window-minimize'
	$if macos {
		assert strip.children[2].id == 'window-fullscreen'
		assert strip.children[2].accessibility_label == 'Toggle Full Screen'
		assert strip.children[2].frame == ui.rect(44, 7.5, 14, 14)
	} $else {
		assert strip.children[2].id == 'window-zoom'
	}
	tab := strip.children[3]
	assert tab.clickable && tab.draggable
	assert tab.action_id == 'tabdrag-2'
	assert tab.accessibility_value == 'selected'
	assert tab.children[0].image_path == '/icon.png'
	assert tab.children[2].id == 'tab-close:2'
	assert strip.children.last().id == 'tab-new'
}

fn test_shortcuts_share_platform_policy_and_preserve_editing_commands() {
	assert shortcut(ui.KeyEvent{ code: .d, cmd: true }, true, true) == 'bookmark-add'
	assert shortcut(ui.KeyEvent{ code: .d, ctrl: true }, true, false) == 'bookmark-add'
	assert shortcut(ui.KeyEvent{ code: .d, cmd: true, shift: true }, false, true) == 'debug-toggle'
	assert shortcut(ui.KeyEvent{ code: .tab, ctrl: true, shift: true }, false, true) == 'tab-previous'
	assert shortcut(ui.KeyEvent{ code: ._8, cmd: true }, false, true) == 'tab-select:7'
	assert shortcut(ui.KeyEvent{ code: .escape }, true, true) == 'address-cancel'
	assert shortcut(ui.KeyEvent{ code: .left, cmd: true }, true, true) == ''
	assert shortcut(ui.KeyEvent{ code: .equal, ctrl: true }, false, false) == 'zoom-in'
	assert shortcut(ui.KeyEvent{ code: .equal, ctrl: true, shift: true }, true, false) == 'zoom-in'
	assert shortcut(ui.KeyEvent{ code: .kp_add, ctrl: true }, true, false) == 'zoom-in'
	assert shortcut(ui.KeyEvent{ code: .equal, ctrl: true, alt: true }, true, false) == ''
	assert shortcut(ui.KeyEvent{ code: .kp_add, cmd: true }, true, true) == 'zoom-in'
	assert shortcut(ui.KeyEvent{ code: .kp_subtract, cmd: true }, true, true) == 'zoom-out'
	assert shortcut(ui.KeyEvent{ code: .kp_0, cmd: true }, true, true) == 'zoom-reset'
	assert shortcut(ui.KeyEvent{ code: .c, cmd: true }, true, true) == ''
	assert shortcut(ui.KeyEvent{ code: .comma, ctrl: true }, false, false) == 'settings-open'
	assert shortcut(ui.KeyEvent{ code: .d, cmd: true, alt: true }, false, true) == ''
}

fn test_command_brackets_traverse_history_and_shifted_brackets_switch_tabs() {
	assert shortcut(ui.KeyEvent{ code: .left_bracket, cmd: true }, false, true) == 'back'
	assert shortcut(ui.KeyEvent{ code: .right_bracket, cmd: true }, true, true) == 'forward'
	assert shortcut(ui.KeyEvent{ code: .left_bracket, cmd: true, shift: true }, false, true) == 'tab-previous'
	assert shortcut(ui.KeyEvent{ code: .right_bracket, cmd: true, shift: true }, false, true) == 'tab-next'
	assert shortcut(ui.KeyEvent{ code: .left_bracket }, false, true) == ''
	assert shortcut(ui.KeyEvent{ code: .right_bracket, cmd: true, alt: true }, false, true) == ''
	assert shortcut(ui.KeyEvent{ code: .left_bracket, cmd: true, ctrl: true }, false, true) == ''
	assert shortcut(ui.KeyEvent{ code: .left_bracket, ctrl: true }, false, false) == ''
}

fn test_devtools_shortcuts_follow_chrome() {
	assert shortcut(ui.KeyEvent{ code: .i, cmd: true, alt: true }, false, true) == 'devtools-toggle'
	assert shortcut(ui.KeyEvent{ code: .i, cmd: true, alt: true }, true, true) == 'devtools-toggle'
	assert shortcut(ui.KeyEvent{ code: .c, cmd: true, shift: true }, false, true) == 'devtools-inspect'
	assert shortcut(ui.KeyEvent{ code: .c, cmd: true, alt: true }, false, true) == 'devtools-inspect'
	assert shortcut(ui.KeyEvent{ code: .f12 }, false, true) == 'devtools-toggle'
	assert shortcut(ui.KeyEvent{ code: .i, ctrl: true, shift: true }, false, false) == 'devtools-toggle'
	assert shortcut(ui.KeyEvent{ code: .c, ctrl: true, shift: true }, false, false) == 'devtools-inspect'
	assert shortcut(ui.KeyEvent{ code: .i, ctrl: true, shift: true }, false, true) == ''
	assert shortcut(ui.KeyEvent{ code: .c, cmd: true }, true, true) == ''
	assert shortcut(ui.KeyEvent{ code: .f12, shift: true }, false, true) == ''
	assert shortcut(ui.KeyEvent{ code: .j, cmd: true, alt: true }, false, true) == 'devtools-console'
	assert shortcut(ui.KeyEvent{ code: .j, ctrl: true, shift: true }, false, false) == 'devtools-console'
}

fn vector_area(points []ui.VectorPoint) f64 {
	mut area := 0.0
	for i, p in points {
		q := points[(i + 1) % points.len]
		area += p.x * q.y - q.x * p.y
	}
	return if area < 0 { -area / 2 } else { area / 2 }
}

fn test_vector_tessellation_keeps_concave_cutouts_in_both_windings() {
	points := [ui.VectorPoint{ x: 0, y: 0 }, ui.VectorPoint{ x: 10, y: 0 },
		ui.VectorPoint{ x: 10, y: 4 }, ui.VectorPoint{ x: 4, y: 4 }, ui.VectorPoint{ x: 4, y: 10 },
		ui.VectorPoint{ x: 0, y: 10 }]
	for contour in [points, points.reverse(), classic_tab_outline(194, 24), classic_tab_outline(82, 24)] {
		path := ui.VectorPath{ points: contour }
		triangles := path.triangles()
		assert triangles.len == (contour.len - 2) * 3
		mut filled := 0.0
		for i := 0; i < triangles.len; i += 3 {
			filled += vector_area([contour[triangles[i]], contour[triangles[i + 1]],
				contour[triangles[i + 2]]])
		}
		delta := filled - vector_area(contour)
		assert delta > -0.00001 && delta < 0.00001
	}
	assert ui.VectorPath{ points: points, closed: false }.triangles() == []
}

fn test_classic_tabs_overlap_with_the_active_tab_above_its_neighbors() {
	strip := tab_strip(800, [
		Tab{ index: 0, title: 'First', x: 62, width: 184, selected: true },
		Tab{ index: 1, title: 'Second', x: 246, width: 184 },
	], 442)
	inactive := strip.children[3]
	assert inactive.id == 'tab-1'
	assert inactive.vector.stroke == 0xbababa && inactive.vector.fill == 0xe4e4e4
	// The strip's edge continues beneath an inactive tab's softer outline.
	assert inactive.children.last().id == 'tab-foot-1' && inactive.children.last().box.bg == 0xadadad
	active := strip.children[4]
	assert active.id == 'tab-0' && active.frame.width == 194
	assert active.box.transparent && active.box.radius == 0
	assert active.vector.stroke_width == 1 && active.vector.stroke == 0xadadad
	assert active.vector.points[0].x == 0.5 && active.vector.points[0].y == 23.5
	assert active.children.last().id == 'tab-seam-0'
	// Title, icon and close cross share one centered band; the glyphs are vectors.
	assert active.children[0].frame.y == 4 && active.children[1].frame.y == 4 && active.children[2].frame.y == 4
	assert active.children[1].text_style.valign == .middle && active.children[2].text == ''
	assert active.children[2].vector.points.len == 12
	new_tab := strip.children.last()
	assert new_tab.frame.height == 24 && new_tab.text == '' && new_tab.vector.points.len == 12
}

fn test_compact_tab_strip_uses_the_taller_touch_band() {
	strip := tab_strip(390, [Tab{ index: 0, title: 'Phone', x: 62, width: 184, selected: true }], 258, compact: true)
	assert strip.frame.height == compact_tab_strip_height
	tab := strip.children[3]
	assert tab.id == 'tab-0'
	assert tab.frame.y == 6 && tab.frame.height == 30
	// Icon, title and close cross stay centered in the taller band.
	assert tab.children[0].frame.y == 7 && tab.children[1].frame.y == 7 && tab.children[2].frame.y == 7
	assert tab.vector.points[0].y == 29.5
	assert tab.children.last().id == 'tab-seam-0' && tab.children.last().frame.y == 29
	assert strip.children.last().frame.height == 30
	// The classic strip keeps its exact geometry.
	classic := tab_strip(800, [Tab{ index: 0, title: 'Desk', x: 62, width: 184, selected: true }], 258)
	assert classic.frame.height == 29
	assert classic.children[3].frame.y == 5 && classic.children[3].frame.height == 24
	assert classic.children[3].children.last().frame.y == 23
}

fn test_windows_tab_row_shares_caption_space_and_preserves_tab_actions() {
	tabs := [Tab{ x: 8, width: 184, selected: true, color: .blue },
		Tab{ index: 1, x: 192, width: 184 }]
	strip := tab_strip(800, tabs, 388, windows_style: true, maximized: false)
	assert strip.frame.height == windows_strip_height
	assert strip.children[0].frame == ui.rect(754, 0, 46, 36)
	assert strip.children[1].children[0].accessibility_label == 'Maximize'
	assert strip.children[2].children[0].id == 'window-minimize'
	drag := windows_drag_area(800, 388)
	assert drag.x == strip.children.last().frame.x + strip.children.last().frame.width
	assert drag.x + drag.width == strip.children[2].frame.x
	inactive := strip.children[3]
	assert !inactive.vector.fill_enabled
	selected := strip.children[4]
	assert selected.frame == ui.rect(8, 6, 184, 30)
	assert selected.vector.fill == tab_fill(.blue, true)
	assert selected.vector.triangles().len > 0
	assert selected.action_id == 'tabdrag-0'
	assert selected.children[0].frame.y == 7
	zoom := tab_strip(800, tabs, 388, windows_style: true, maximized: true).children[1]
	assert zoom.children[0].id == 'window-zoom' && zoom.children[0].accessibility_label == 'Restore'
	assert zoom.children[1].vector.points.len > strip.children[1].children[1].vector.points.len
}
