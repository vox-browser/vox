module main

import browsersession

fn test_restore_actions_open_tabs_backwards_so_the_saved_order_survives() {
	tabs := [browsersession.Tab{ url: 'https://second.test' }, browsersession.Tab{
		url: 'https://third.test'
	}]
	// A background tab is inserted next to its opener, so the last saved tab
	// must be opened first.
	assert tab_restore_actions(tabs, 1, 3) == [
		'tab-open-background:https://third.test',
		'tab-open-background:https://second.test',
		'tab-select:1',
	]
	assert tab_restore_actions([], 0, 1) == ['tab-select:0']
	assert tab_restore_actions(tabs, 9, 3) == [
		'tab-open-background:https://third.test',
		'tab-open-background:https://second.test',
		'tab-select:2',
	]
}

fn test_restored_tabs_replace_blank_addresses_with_the_new_tab_page() {
	tabs := restorable_session_tabs(browsersession.Snapshot{
		tabs: [browsersession.Tab{}, browsersession.Tab{ url: 'about:blank' },
			browsersession.Tab{ url: 'https://kept.test' }]
	})
	assert tabs.len == 3
	assert tabs[0].url == browser_new_tab_url
	assert tabs[1].url == browser_new_tab_url
	assert tabs[2].url == 'https://kept.test'
}

fn test_specific_startup_pages_accept_lines_and_commas() {
	assert startup_page_tabs(' https://a.test,\nhttps://b.test\n\nhttps://a.test ') == [
		browsersession.Tab{ url: 'https://a.test' },
		browsersession.Tab{ url: 'https://b.test' },
	]
}
