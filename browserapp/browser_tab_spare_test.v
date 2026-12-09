module main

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
