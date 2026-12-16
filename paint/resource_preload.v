module main

import layout
import css
import dom
import os

const disable_paint_resource_prefetch = os.getenv('VOX_DISABLE_PAINT_RESOURCE_PREFETCH') != ''
const paint_resource_prefetch_diagnostics = os.getenv('VOX_PAINT_RESOURCE_PREFETCH_DIAGNOSTICS') != ''

// The root display list has already selected its paintable backgrounds. Start
// unresolved network images during preparation, allowing completed responses to
// join the first paint instead of requesting them from inside native replay.
fn pending_paint_background_url(command &layout.PaintCommand) ?string {
	if command.kind != 'draw_background_image' || command.image_data == unsafe { nil }
		|| command.width <= 0 || command.height <= 0 {
		return none
	}
	image := command.image_data
	if image.background_svg_document != none || image.background_static_svg_resource != none {
		return none
	}
	address := image.image_url
	if !address.starts_with('http://') && !address.starts_with('https://') { return none }
	return address
}

// Native replay requests unresolved backgrounds and repaints when they arrive.
// The first page of a windowed launch is laid out before main creates the
// native context, so also prefetch for that page rather than painting it twice.
fn (app &BrowserApp) document_paints_natively() bool {
	if app.ctx != unsafe { nil } { return app.ctx.native_rendering }
	return app.native_paint_expected
}

fn (mut app BrowserApp) prime_document_paint_resources() {
	if disable_paint_resource_prefetch || !app.document_paints_natively() { return }
	before := app.background_resource_pending.len
	mut jobs := []ResourceFetchJob{}
	for index in 0 .. app.paint_commands.len {
		if address := pending_paint_background_url(&app.paint_commands[index]) {
			app.enqueue_background_resource(address, mut jobs)
		}
	}
	// Viewport recording leaves offscreen backgrounds out; request them as if
	// recorded, so they arrive before scrolling reaches them.
	if app.document != unsafe { nil } {
		for address in layout.document_background_image_urls(app.document) {
			app.enqueue_background_resource(address, mut jobs)
		}
	}
	app.start_background_resource_batch(jobs)
	if paint_resource_prefetch_diagnostics && app.background_resource_pending.len > before {
		eprintln('VOX_PAINT_RESOURCE_PREFETCH requests=${app.background_resource_pending.len - before}')
	}
}

const disable_initial_background_preload = os.getenv('VOX_DISABLE_INITIAL_BACKGROUND_PRELOAD') != ''
const initial_background_preload_diagnostics = os.getenv('VOX_INITIAL_BACKGROUND_PRELOAD_DIAGNOSTICS') != ''
const disable_extended_initial_image_preloads = os.getenv('VOX_DISABLE_EXTENDED_INITIAL_IMAGE_PRELOADS') != ''
const retain_post_style_background_preload = os.getenv('VOX_RETAIN_POST_STYLE_BACKGROUND_PRELOAD') == '1'
// Leave at least half the transport slots available for scripts, fonts, and
// images requested by the document while layout runs.
const initial_image_preload_limit = max_concurrent_resource_fetches / 2
const initial_style_background_visit_limit = 128

struct InitialBackgroundPreloads {
	limit int
mut:
	urls []string
	seen map[string]bool
}

fn (mut found InitialBackgroundPreloads) collect_element(element &dom.Element) bool {
	style := css.computed_properties_for_element(element) or { return false }
	display := style.display()
	if display.is_none() { return false }
	if !display.is_contents() && style.visibility() == .visible {
		for address in style.background_resource_urls() {
			if address in found.seen { continue }
			found.seen[address] = true
			found.urls << address
			if found.urls.len == found.limit { return false }
		}
	}
	return true
}

fn collect_initial_background_preloads(node &dom.Node, mut found InitialBackgroundPreloads) {
	if found.urls.len >= found.limit { return }
	if element := node.as_element() {
		if !found.collect_element(element) { return }
	}
	for child in node.children { collect_initial_background_preloads(child, mut found) }
}

struct InitialBackgroundStyleVisit {
	app &BrowserApp = unsafe { nil }
	follow_quirks_body bool
mut:
	next &dom.Element = unsafe { nil }
	resume &dom.Element = unsafe { nil }
	found InitialBackgroundPreloads
	jobs []ResourceFetchJob
	visited int
}

fn (mut visit InitialBackgroundStyleVisit) collect_next(element &dom.Element) {
	node := element.as_node()
	if visit.found.collect_element(element) {
		visit.next = node.next_element_in_pre_order() or { unsafe { nil } }
		return
	}
	mut candidate := node.next_after_pre_order_subtree(none)
	for {
		current := candidate or {
			visit.next = unsafe { nil }
			return
		}
		if next := current.as_element() {
			visit.next = next
			return
		}
		candidate = current.next_in_pre_order(none)
	}
}

fn initial_background_style_visit(context voidptr, element &dom.Element) bool {
	mut visit := unsafe { &InitialBackgroundStyleVisit(context) }
	if visit.next == unsafe { nil } || visit.found.urls.len >= visit.found.limit {
		return false
	}
	// Quirks tables inherit the body's color, so style visits the body before
	// the head. Follow that subtree only after the root has been checked.
	// Resume the ordinary scan at the skipped sibling once style is complete.
	if voidptr(element) != voidptr(visit.next) {
		if !visit.follow_quirks_body || visit.visited != 1 || element.local_name() != 'body'
			|| !visit.app.document.in_quirks_mode() { return true }
		body := visit.app.document.body() or { return true }
		if voidptr(body) != voidptr(element) { return true }
		visit.resume = visit.next
	}
	visit.visited++
	first := visit.found.urls.len
	visit.collect_next(element)
	if visit.found.urls.len > first {
		mut app := unsafe { &BrowserApp(visit.app) }
		for index in first .. visit.found.urls.len {
			app.enqueue_background_resource(visit.found.urls[index], mut visit.jobs)
		}
		if initial_background_preload_diagnostics && visit.jobs.len != 0 {
			eprintln('VOX_INITIAL_STYLE_BACKGROUND_PRELOAD requests=${visit.jobs.len} elements=${visit.visited}')
		}
		app.start_background_resource_batch(visit.jobs)
		visit.jobs.clear()
	}
	return visit.next != unsafe { nil } && visit.found.urls.len < visit.found.limit
		&& visit.visited < initial_style_background_visit_limit
}

fn (mut app BrowserApp) prime_backgrounds_during_initial_style(width f64, height f64, limit int,
	follow_quirks_body bool, mut jobs []ResourceFetchJob) {
	mut visit := InitialBackgroundStyleVisit{
		app: app
		follow_quirks_body: follow_quirks_body
		next: app.document.document_element() or { unsafe { nil } }
		found: InitialBackgroundPreloads{limit: limit}
		jobs: jobs
	}
	layout.prepare_initial_resource_styles(app.document, width, height,
		visitor: css.StyleUpdateVisitor{context: voidptr(&visit), visit: initial_background_style_visit})
	first := visit.found.urls.len
	if visit.resume != unsafe { nil } { visit.next = visit.resume }
	// The ordinary scan handles the remainder when style did not visit a
	// node, the visitor reached its limit, or the document was up to date.
	for visit.next != unsafe { nil } && visit.found.urls.len < limit {
		visit.collect_next(visit.next)
	}
	for index in first .. visit.found.urls.len {
		app.enqueue_background_resource(visit.found.urls[index], mut visit.jobs)
	}
	jobs = visit.jobs
}

fn early_hacker_news_background(address string) bool {
	return address.starts_with('https://news.ycombinator.com/')
}

// A deferred first layout can compute the cascade while selecting fonts.
// Start the first visible background at that point. The normal paint resource
// pass still handles the rest and coalesces any pending request.
fn (mut app BrowserApp) prepare_initial_fonts_and_background() {
	if disable_initial_background_preload || !app.document_paints_natively()
		|| app.document.layout_root != unsafe { nil } || retain_post_style_background_preload
		|| !early_hacker_news_background(app.document.url.serialize()) {
		layout.prepare_initial_document_fonts(app.document)
		return
	}
	mut visit := InitialBackgroundStyleVisit{
		app: app
		follow_quirks_body: true
		next: app.document.document_element() or { unsafe { nil } }
		found: InitialBackgroundPreloads{limit: 1}
	}
	layout.prepare_initial_document_fonts(app.document,
		visitor: css.StyleUpdateVisitor{context: voidptr(&visit), visit: initial_background_style_visit})
}

fn (mut app BrowserApp) prime_initial_paint_resources(width f64, height f64) {
	if !app.document_paints_natively() || app.document == unsafe { nil }
		|| app.document.layout_root != unsafe { nil } { return }
	before := app.background_resource_pending.len
	mut jobs := []ResourceFetchJob{}
	if !disable_extended_initial_image_preloads && app.ctx != unsafe { nil } {
		app.enqueue_initial_tab_favicon(mut jobs)
	}
	if !disable_initial_background_preload {
		limit := if disable_extended_initial_image_preloads { 4 } else { initial_image_preload_limit - jobs.len }
		document_url := app.document.url.serialize()
		early_body := early_hacker_news_background(document_url)
		if !retain_post_style_background_preload && (early_body || old_reddit_subreddit_listing(document_url)) {
			app.prime_backgrounds_during_initial_style(width, height, limit, early_body, mut jobs)
		} else {
			layout.prepare_initial_resource_styles(app.document, width, height)
			mut found := InitialBackgroundPreloads{limit: limit}
			collect_initial_background_preloads(app.document.as_node(), mut found)
			for address in found.urls { app.enqueue_background_resource(address, mut jobs) }
		}
	}
	app.start_background_resource_batch(jobs)
	if initial_background_preload_diagnostics {
		eprintln('VOX_INITIAL_BACKGROUND_PRELOAD requests=${app.background_resource_pending.len - before}')
	}
}
