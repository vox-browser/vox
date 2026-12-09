module main

import ggshape
import os

// Create the shared GG Metal context at its first draw instead.
const retain_first_use_gg_context = os.getenv('VOX_RETAIN_FIRST_USE_GG_CONTEXT') != ''

// The drawing thread waits for a page's render-blocking resources before it
// installs the document. On Hacker News captures that wait for news.css was
// 7-9 ms, and the first SVG background later spent about 7 ms creating the
// shared GG Metal context and 5 ms waiting for the cold queue's first
// read-back. The context depends on no document, so it is created during the
// wait, which also gives the queue's warm-up pass time to finish.
fn (app &BrowserApp) prepare_gg_context_while_preload_waits() {
	if retain_first_use_gg_context || app.ctx == unsafe { nil } || !app.ctx.native_rendering {
		return
	}
	ggshape.prepare_shared_context()
}
