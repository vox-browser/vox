module browserui

import ui

fn test_pinned_tab_renders_compact_without_title_or_close_button() {
	tab := tab_strip(800, [Tab{ index: 0, title: 'Pinned', width: 184, pinned: true }], 258).children[3]
	assert tab.children.len == 1
	assert tab.children[0].id == 'tab-icon-0'
	// The icon is centered in the tab instead of leading a title.
	assert tab.children[0].frame.x > tab_icon_x
	assert tab.accessibility_label == 'Pinned'
}

fn test_unpinned_tab_keeps_its_title_and_close_button() {
	tab := tab_strip(800, [Tab{ index: 0, title: 'Plain', width: 184 }], 258).children[3]
	assert tab.children.len == 3
	assert tab.children[1].id == 'tab-title-0'
	assert tab.children[2].id == 'tab-close:0'
}

fn test_pin_action_entry_is_opt_in_and_names_the_current_state() {
	plain := tab_strip(800, [Tab{ title: 'Plain', width: 184 }], 258).children[3]
	assert plain.menu.len == 0
	pinned := tab_strip(800, [Tab{ title: 'Pinned', width: 184, pinned: true, pin_action: 'tab-unpin:owner' }], 258).children[3]
	assert pinned.menu == [ui.MenuEntry{ id: 'tab-unpin:owner', title: 'Unpin Tab' }]
	unpinned := tab_strip(800, [Tab{ title: 'Plain', width: 184, pin_action: 'tab-pin:owner' }], 258).children[3]
	assert unpinned.menu == [ui.MenuEntry{ id: 'tab-pin:owner', title: 'Pin Tab' }]
}
