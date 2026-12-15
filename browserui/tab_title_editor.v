module browserui

import math
import ui

pub struct TabTitleEditor {
pub:
	token u64
pub mut:
	title string
	error string
}

pub fn (editor TabTitleEditor) input_id() string {
	return 'tab-title-input-${editor.token}'
}

pub fn (editor TabTitleEditor) action(name string) string {
	return 'tab-title-editor:${editor.token}:${name}'
}

pub fn (editor TabTitleEditor) elements(width f64, height f64) []ui.Element {
	panel_width := math.min(400.0, math.max(0.0, width - 16))
	x := math.max(0.0, (width - panel_width) / 2)
	y := math.max(8.0, (height - 196) / 2)
	theme := chrome_theme()
	return [ui.Element{
		...ui.view('tab-title-overlay-${editor.token}', ui.rect(0, 0, width, height), ui.BoxStyle{ transparent: true }, [
			ui.with_action(ui.button('tab-title-dismiss', '', ui.rect(0, 0, width, height), ui.BoxStyle{ transparent: true }, ui.TextStyle{}), editor.action('cancel')),
			ui.Element{
				...ui.view('tab-title-dialog', ui.rect(x, y, panel_width, 196), ui.BoxStyle{ bg: theme.surface, radius: 8, border_left: 1, border_top: 1, border_right: 1, border_bottom: 1, border_color: theme.border }, [
					ui.label('tab-title-heading', tr('tab.title.heading'), ui.rect(16, 14, panel_width - 32, 24), ui.TextStyle{ size: 18 }),
					ui.Element{
						...ui.text_input(id: editor.input_id(), action_id: editor.action('change'), submit_id: editor.action('save'),
							text: editor.title, hint_text: tr('tab.title.hint'), multiline: false, autocorrect: false,
							frame: ui.rect(16, 52, panel_width - 32, 28), text_style: ui.TextStyle{ size: 13 }) or { panic(err) }
						accessibility_label: tr('tab.title.a11y')
					},
					ui.label('tab-title-help', tr('tab.title.help'), ui.rect(16, 88, panel_width - 32, 20), ui.TextStyle{ size: 12 }),
					ui.label('tab-title-error', editor.error, ui.rect(16, 112, panel_width - 32, 20), ui.TextStyle{ size: 12, color: theme.error }),
					ui.with_action(ui.button('tab-title-reset', tr('tab.title.use-page'), ui.rect(16, 150, 116, 28), ui.BoxStyle{ bg: theme.button, radius: 4 }, ui.TextStyle{ size: 12 }), editor.action('reset')),
					ui.with_action(ui.button('tab-title-cancel', tr('tab.title.cancel'), ui.rect(panel_width - 172, 150, 72, 28), ui.BoxStyle{ bg: theme.button, radius: 4 }, ui.TextStyle{ size: 12 }), editor.action('cancel')),
					ui.with_action(ui.button('tab-title-save', tr('tab.title.save'), ui.rect(panel_width - 88, 150, 72, 28), ui.BoxStyle{ bg: theme.hover, radius: 4 }, ui.TextStyle{ size: 12 }), editor.action('save')),
				])
				accessibility_role: 'dialog'
				accessibility_label: tr('tab.title.heading')
			},
		])
		key: 'tab-title-overlay-${editor.token}'
	}]
}
