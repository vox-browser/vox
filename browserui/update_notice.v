module browserui

import ui

pub const update_notice_width = 460
pub const update_notice_height = 220

pub struct UpdateNotice {
pub mut:
	latest      string
	open        bool
	open_failed bool
}

pub fn (notice UpdateNotice) elements(current string) ui.Element {
	return ui.Element{
		...ui.view('update-root', ui.rect(0, 0, update_notice_width, update_notice_height), ui.BoxStyle{ bg: 0xf7f7f7 }, [
			ui.label('update-heading', 'Vox update available', ui.rect(24, 20, 412, 28), ui.TextStyle{ size: 18 }),
			ui.label('update-version', 'Version ${notice.latest} is available (installed: ${current}).', ui.rect(24, 58, 412, 22), ui.TextStyle{ size: 13 }),
			ui.label('update-help', 'OK opens vox-browser.org in your default browser', ui.rect(24, 90, 412, 22), ui.TextStyle{ size: 13 }),
			ui.label('update-quit-help', 'and closes this version of Vox.', ui.rect(24, 112, 412, 22), ui.TextStyle{ size: 13 }),
			ui.label('update-error', if notice.open_failed {
				'Could not open your browser. Try OK again.'
			} else {
				''
			}, ui.rect(24, 142, 412, 22), ui.TextStyle{ size: 12, color: 0xb42318 }),
			ui.with_native_style(ui.button('update-later', 'Later', ui.rect(254, 176, 86, 28), ui.BoxStyle{}, ui.TextStyle{ size: 13 })),
			ui.with_native_style(ui.button('update-ok', 'OK', ui.rect(350, 176, 86, 28), ui.BoxStyle{}, ui.TextStyle{ size: 13 })),
		])
		accessibility_role:  'dialog'
		accessibility_label: 'Vox update available'
	}
}

pub fn (notice UpdateNotice) key_action(key string, command bool) string {
	if !notice.open { return '' }
	if key == 'escape' || (command && key == 'w') { return 'update-later' }
	if !command && key in ['enter', 'kp_enter'] { return 'update-ok' }
	return ''
}
