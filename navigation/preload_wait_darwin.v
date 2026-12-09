module main

import ggshape
import os
import platform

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

// The first draw of a shared GG Metal context waited 4-6 ms for its cold
// command queue's warm-up pass. When a page is about to install, create the
// context and start that pass, leaving pipelines to the first draw. A page
// that never draws GG shapes pays only for the context.
fn (app &BrowserApp) start_gg_queue_before_install() {
	if retain_first_use_gg_context || app.ctx == unsafe { nil } || !app.ctx.native_rendering {
		return
	}
	ggshape.start_shared_queue()
}

// Style asks CoreText for each font family its sheets name. When a page's
// render-blocking stylesheets have loaded, resolve those families in the
// background while the page installs and its scripts start.
fn warm_preloaded_font_families(resources map[string]PreloadedResource) {
	mut families := []string{}
	for _, resource in resources {
		if resource.request_type != 'stylesheet' || resource.error != '' { continue }
		stylesheet_font_families(resource.body, mut families)
	}
	if families.len > 0 { platform.warm_system_font_families(families) }
}
