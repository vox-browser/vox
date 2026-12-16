module main

import browsersettings
import os

$if macos {
	import browserwindow
}

// browser_cookie_profile_path returns the persistent cookie jar for an
// ordinary window. A private window keeps cookies in memory instead, using the
// existing empty-path mode of browsercookies, so nothing reaches the profile.
fn browser_cookie_profile_path(private bool) string {
	if private { return '' }
	return os.join_path(os.dir(browsersettings.default_path()), 'cookies.json')
}

// open_private_window starts a separate Vox process for a private window.
// Process separation is what isolates the in-memory cookie jar and the
// suppressed history writes from ordinary windows. The new process drops any
// tab-group identity it inherited from the launcher (see run_browser).
fn (mut app BrowserApp) open_private_window() {
	executable := browser_tab_executable() or {
		app.status = 'Could not open private window: ${err.msg()}'
		return
	}
	$if macos {
		if !browserwindow.open_private_window(executable) {
			app.status = 'Could not open private window'
		}
	} $else {
		mut child := os.new_process(executable)
		child.set_args(['--private-window'])
		child.run()
		if child.status == .aborted {
			app.status = 'Could not open private window: ${child.err}'
			return
		}
		spawn reap_detached_browser_window(mut child)
	}
}
