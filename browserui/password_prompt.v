module browserui

import math
import ui

// The save-password prompt floats over the document like the find bar. It is
// deliberately separate from the transient popup menu so navigating to the
// submitted URL cannot dismiss it before the user decides.
pub struct PasswordPrompt {
pub:
	token    u64
	origin   string
	username string
pub mut:
	password  string
	generated bool
	message   string
}

pub fn (prompt PasswordPrompt) action(name string) string {
	return 'password-prompt:${prompt.token}:${name}'
}

pub fn (prompt PasswordPrompt) value_text() string {
	if prompt.generated {
		return prompt.password
	}
	return '********'
}

pub fn (prompt PasswordPrompt) elements(width f64, top f64) []ui.Element {
	panel_width := math.min(440.0, math.max(0.0, width - 16))
	x := math.max(0.0, width - panel_width - 8)
	account := if prompt.username == '' { prompt.origin } else { '${prompt.username} · ${prompt.origin}' }
	return [ui.Element{
		...ui.view('password-prompt', ui.rect(x, top + 6, panel_width, 132), ui.BoxStyle{
			bg:           0xf7f7f7
			radius:       8
			border_top:    1
			border_right:  1
			border_bottom: 1
			border_left:   1
			border_color:  0xadadad
		}, [
			ui.label('password-prompt-title', 'Save password?', ui.rect(12, 8, panel_width - 24, 20), ui.TextStyle{
				size: 13
				bold: true
			}),
			ui.label('password-prompt-account', account, ui.rect(12, 30, panel_width - 24, 18), ui.TextStyle{
				size:  12
				color: 0x555555
			}),
			ui.label('password-prompt-value', prompt.value_text(), ui.rect(12, 50, panel_width - 24, 20), ui.TextStyle{
				size: 13
			}),
			ui.with_action(ui.button('password-prompt-save', 'Save', ui.rect(12, 78, 72, 26), ui.BoxStyle{
				bg:     0x2168d6
				radius: 4
			}, ui.TextStyle{
				size:  12
				color: 0xffffff
			}), prompt.action('save')),
			ui.with_action(ui.button('password-prompt-generate', if prompt.generated { 'Regenerate' } else { 'Generate' }, ui.rect(92, 78, 96, 26), ui.BoxStyle{
				bg:     0xe4e4e4
				radius: 4
			}, ui.TextStyle{ size: 12 }), prompt.action('generate')),
			ui.with_action(ui.button('password-prompt-dismiss', 'Not now', ui.rect(196, 78, 84, 26), ui.BoxStyle{
				bg:     0xe4e4e4
				radius: 4
			}, ui.TextStyle{ size: 12 }), prompt.action('dismiss')),
			ui.label('password-prompt-message', prompt.message, ui.rect(12, 110, panel_width - 24, 16), ui.TextStyle{
				size:  11
				color: 0x555555
			}),
		])
		accessibility_role:  'dialog'
		accessibility_label: 'Save password'
	}]
}
