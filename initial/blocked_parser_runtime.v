module main

import os
import time

// Create the document's script runtime when the parser-blocking script is used.
const retain_script_runtime_at_first_script = os.getenv('VOX_RETAIN_SCRIPT_RUNTIME_AT_FIRST_SCRIPT') != ''

// Capture withholds the first geometry for a parser-blocking script, and the
// main thread then waits for its response. Hacker News requests hn.js when the
// parser reaches it at the end of the document, about 9 ms before the bytes
// arrive, and creating the runtime took another 24 ms once they had. Create it
// during that wait instead. The script's own budget does not include this work,
// so the wait's deadline moves by the time it took.
fn (mut app BrowserApp) initialize_script_runtime_while_parser_waits() {
	if retain_script_runtime_at_first_script || app.frame_preparation_depth != 0
		|| app.initial_script_layout_deadline_ns == 0 || app.js_runtime != unsafe { nil } {
		return
	}
	start := time.sys_mono_now()
	if !app.initial_layout_waits_for_script(start) { return }
	loader := app.script_request_loader or { return }
	// A response that has arrived resumes the parser, which creates the runtime.
	if loader.cancelled || voidptr(loader.document) != voidptr(app.document)
		|| loader.results.len > 0 || loader.has_classic_script_preload_results() {
		return
	}
	mut host := loader.parser_host or { return }
	if !host.initialize_for_blocked_parser() { return }
	app.initial_script_layout_deadline_ns += time.sys_mono_now() - start
	$if macos {
		remaining := app.initial_script_layout_deadline_ns - time.sys_mono_now()
		if remaining > 0 {
			C.native_wake_browser_after(int((remaining + time.millisecond - 1) / time.millisecond))
		}
	}
}
