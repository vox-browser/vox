module main

import browsertabs
import os

fn test_spare_tabs_default_on_except_in_test_windows() {
	saved_setting := os.getenv('VOX_SPARE_TAB')
	saved_window := os.getenv('VOX_TEST_WINDOW')
	defer {
		os.setenv('VOX_SPARE_TAB', saved_setting, true)
		os.setenv('VOX_TEST_WINDOW', saved_window, true)
	}
	os.unsetenv('VOX_SPARE_TAB')
	os.unsetenv('VOX_TEST_WINDOW')
	assert spare_process_tabs_enabled()
	os.setenv('VOX_TEST_WINDOW', '1', true)
	assert !spare_process_tabs_enabled()
	os.setenv('VOX_SPARE_TAB', '1', true)
	assert spare_process_tabs_enabled()
	os.unsetenv('VOX_TEST_WINDOW')
	os.setenv('VOX_SPARE_TAB', '0', true)
	assert !spare_process_tabs_enabled()
}

fn test_process_tab_strip_highlights_its_own_tab_during_a_switch() {
	mut app := &BrowserApp{ tabs: &BrowserTabs{} }
	tabs := [browsertabs.Tab{ id: 'left' }, browsertabs.Tab{ id: 'own' }, browsertabs.Tab{ id: 'right' }]
	// Another tab was selected; this window stays up until that one covers it.
	app.tabs.session = &browsertabs.Session{ id: 'own', state: browsertabs.State{ tabs: tabs, selected: 'right', shown: 'own' } }
	assert app.browser_selected_tab() == 1
	// A hidden spare is outside the strip and follows the group's selection.
	app.tabs.session = &browsertabs.Session{ id: 'spare', state: browsertabs.State{ tabs: tabs, selected: 'right', spare: browsertabs.Tab{ id: 'spare' } } }
	assert app.browser_selected_tab() == 2
}
