module browserui

import ui

fn test_duplicate_entry_is_opt_in() {
	plain := tab_strip(800, [Tab{ title: 'Plain', width: 184 }], 258).children[3]
	assert plain.menu.len == 0
	tab := tab_strip(800, [Tab{ title: 'Plain', width: 184, duplicate_action: 'tab-duplicate:owner' }], 258).children[3]
	assert tab.menu == [ui.MenuEntry{ id: 'tab-duplicate:owner', title: 'Duplicate Tab' }]
}

fn test_duplicate_shortcut_is_command_shift_k() {
	assert shortcut(ui.KeyEvent{ code: .k, cmd: true, shift: true }, false, true) == 'tab-duplicate'
	assert shortcut(ui.KeyEvent{ code: .k, ctrl: true, shift: true }, false, false) == 'tab-duplicate'
	assert shortcut(ui.KeyEvent{ code: .k, cmd: true }, false, true) == ''
	assert shortcut(ui.KeyEvent{ code: .k, cmd: true, shift: true }, false, false) == ''
}
