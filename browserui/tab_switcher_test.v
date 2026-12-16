module browserui

import ui

fn tab_switcher_entries() []TabSwitcherEntry {
	return [
		TabSwitcherEntry{ index: 0, title: 'Vox docs', url: 'https://vox.test/docs', selected: true },
		TabSwitcherEntry{ index: 1, title: 'News', url: 'https://news.test/', pinned: true },
		TabSwitcherEntry{ index: 2, title: 'Vox blog', url: 'https://blog.test/' },
	]
}

fn test_tab_switcher_filters_by_title_and_url_ignoring_case() {
	mut switcher := new_tab_switcher(7, tab_switcher_entries())
	assert switcher.matches == [0, 1, 2]
	switcher.query = 'VOX'
	switcher.apply_query()
	assert switcher.matches == [0, 2]
	switcher.query = 'news.test'
	switcher.apply_query()
	assert switcher.matches == [1]
	switcher.query = 'nothing'
	switcher.apply_query()
	assert switcher.matches.len == 0
	assert switcher.active == 0
}

fn test_tab_switcher_starts_on_the_selected_tab_and_wraps() {
	mut switcher := new_tab_switcher(7, tab_switcher_entries())
	assert switcher.active == 0
	switcher.key_action('down')
	assert switcher.active == 1
	switcher.key_action('up')
	assert switcher.active == 0
	switcher.key_action('up')
	assert switcher.active == 2
	switcher.key_action('home')
	assert switcher.active == 0
	switcher.key_action('end')
	assert switcher.active == 2
	assert switcher.key_action('enter') == 'tab-switcher:7:select-2'
	assert switcher.key_action('escape') == 'tab-switcher:7:close'
}

fn test_tab_switcher_elements_show_input_rows_and_empty_state() {
	switcher := new_tab_switcher(3, tab_switcher_entries())
	elements := switcher.elements(800, 600)
	assert elements.len == 1
	panel := elements[0]
	assert panel.id == 'tab-switcher'
	assert panel.children[0].id == switcher.input_id()
	rows := panel.children.filter(it.id.starts_with('tab-switcher-row-'))
	assert rows.len == 3
	assert rows[0].action_id == 'tab-switcher:3:select-0'
	empty := new_tab_switcher(4, []TabSwitcherEntry{})
	assert empty.elements(800, 600)[0].children.any(it.id == 'tab-switcher-empty')
}

fn test_tab_switcher_shortcut_is_command_shift_a() {
	assert shortcut(ui.KeyEvent{ code: .a, cmd: true, shift: true }, false, true) == 'tab-search'
	assert shortcut(ui.KeyEvent{ code: .a, ctrl: true, shift: true }, false, false) == 'tab-search'
	assert shortcut(ui.KeyEvent{ code: .a, cmd: true }, false, true) == ''
}
