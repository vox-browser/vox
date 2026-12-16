module main

import browserwindow
import gg

// Feed the same normalized key to V UI and GG's subsequent keydown callback.
fn windows_shortcut_key(key gg.KeyCode, modifier gg.Modifier) gg.KeyCode {
	if modifier.has(.ctrl) && !modifier.has(.alt) && !modifier.has(.super)
		&& browserwindow.current_key_is_plus(modifier.has(.shift)) {
		return .equal
	}
	return key
}
