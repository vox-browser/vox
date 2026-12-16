module main

import browserhistory
import browsersettings
import os
import ui

fn test_private_window_keeps_cookies_out_of_the_profile() {
	previous := os.getenv_opt('VOX_PROFILE_DIR')
	os.setenv('VOX_PROFILE_DIR', os.join_path(os.temp_dir(), 'vox-private-cookie-test'), true)
	defer {
		if value := previous {
			os.setenv('VOX_PROFILE_DIR', value, true)
		} else {
			os.unsetenv('VOX_PROFILE_DIR')
		}
	}
	assert browser_cookie_profile_path(true) == ''
	assert browser_cookie_profile_path(false) == os.join_path(os.dir(browsersettings.default_path()),
		'cookies.json')
}

fn test_private_window_does_not_write_browsing_history() {
	directory := os.join_path(os.temp_dir(), 'vox-private-history-${os.getpid()}')
	os.mkdir_all(directory)!
	defer { os.rmdir_all(directory) or {} }
	path := os.join_path(directory, 'history.json')
	mut store := browserhistory.open(path, browserhistory.now())!
	store.record('https://shared.example/', 'Shared', browserhistory.now())!
	shared := os.read_file(path)!
	mut app := BrowserApp{
		private:          true
		browsing_history: store
	}
	app.record_browser_visit(LoadedPage{ url: 'https://private.example/', status: 'OK' })
	assert store.visits.len == 1
	assert os.read_file(path)! == shared
}

fn test_private_window_opens_history_without_touching_the_profile() {
	profile := os.join_path(os.temp_dir(), 'vox-private-profile-${os.getpid()}')
	os.mkdir_all(profile)!
	defer { os.rmdir_all(profile) or {} }
	previous := os.getenv_opt('VOX_PROFILE_DIR')
	os.setenv('VOX_PROFILE_DIR', profile, true)
	defer {
		if value := previous {
			os.setenv('VOX_PROFILE_DIR', value, true)
		} else {
			os.unsetenv('VOX_PROFILE_DIR')
		}
	}
	mut app := BrowserApp{ private: true }
	app.initialize_browser_history()
	assert app.browsing_history != unsafe { nil }
	assert app.browsing_history.visits.len == 0
	assert !os.exists(os.join_path(profile, 'history.json'))
}

fn test_private_window_does_not_restore_its_geometry() {
	assert !browser_window_state_enabled(LaunchOptions{ private: true }, [])
	assert browser_window_state_enabled(LaunchOptions{}, [])
}

fn test_private_window_shortcut() {
	assert browser_tab_shortcut(.n, .super | .shift) == 'private-window'
	assert browser_tab_shortcut(.n, .ctrl | .shift) == 'private-window'
	assert browser_tab_shortcut(.n, .super) == ''
}

fn test_private_chrome_shows_an_indicator_and_narrows_the_address_field() {
	assert browser_address_field_width(800, true) == browser_address_field_width(800, false) - 26
	private := BrowserChromeState{ width: 800, height: 600, private: true }
	elements := browser_chrome_elements(private, ui.Element{}, [])
	assert elements[0].children.any(it.id == 'private-indicator')
	ordinary := browser_chrome_elements(BrowserChromeState{ width: 800, height: 600 },
		ui.Element{}, [])
	assert ordinary[0].children.all(it.id != 'private-indicator')
}
