module browserui

import math
import ui

pub struct FindBar {
pub:
	token u64
pub mut:
	query     string
	matched   bool = true
	current   int
	total     int
	searched  bool
}

pub fn (bar FindBar) input_id() string {
	return 'find-input-${bar.token}'
}

pub fn (bar FindBar) action(name string) string {
	return 'find-bar:${bar.token}:${name}'
}

pub fn (bar FindBar) status() string {
	return find_status_text(bar.query, bar.searched, bar.current, bar.total)
}

// elements floats a compact panel at the document's top-right corner.
pub fn (bar FindBar) elements(width f64, top f64) []ui.Element {
	panel_width := math.min(360.0, math.max(0.0, width - 16))
	x := math.max(0.0, width - panel_width - 8)
	theme := chrome_theme()
	status_color := if bar.searched && bar.total == 0 && bar.query != '' { theme.error } else { theme.text_muted }
	return [ui.Element{
		...ui.view('find-bar', ui.rect(x, top + 6, panel_width, 36), ui.BoxStyle{ bg: theme.surface, radius: 8, border_left: 1, border_top: 1, border_right: 1, border_bottom: 1, border_color: theme.border }, [
			ui.Element{
				...ui.text_input(id: bar.input_id(), action_id: bar.action('change'), submit_id: bar.action('next'),
					text: bar.query, hint_text: tr('find.hint'), multiline: false, autocorrect: false,
					frame: ui.rect(8, 5, panel_width - 164, 26), text_style: ui.TextStyle{ size: 13, color: theme.text }) or { panic(err) }
				accessibility_label: tr('find.hint')
			},
			ui.label('find-status', bar.status(), ui.rect(panel_width - 150, 9, 64, 18), ui.TextStyle{ size: 11, color: status_color }),
			ui.with_action(ui.button('find-previous', '‹', ui.rect(panel_width - 82, 5, 26, 26), ui.BoxStyle{ bg: theme.button, radius: 4 }, ui.TextStyle{ size: 14 }), bar.action('previous')),
			ui.with_action(ui.button('find-next', '›', ui.rect(panel_width - 54, 5, 26, 26), ui.BoxStyle{ bg: theme.button, radius: 4 }, ui.TextStyle{ size: 14 }), bar.action('next')),
			ui.with_action(ui.button('find-close', '×', ui.rect(panel_width - 26, 5, 22, 26), ui.BoxStyle{ transparent: true }, ui.TextStyle{ size: 14 }), bar.action('close')),
		])
		accessibility_role: 'search'
		accessibility_label: tr('find.hint')
	}]
}
