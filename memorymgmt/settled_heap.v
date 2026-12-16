module main

import os

$if prealloc {
	import browserjs
	import libjs
	import platform
	import time
}

// A page's last idle cleanup often runs while it still loads: GitHub's comes
// about 3 s in, and what dies in the next seconds (hydration state, restored
// query data, lazily loaded modules) stayed for as long as the page was open.
// One more collection runs once the page has been quiet for a while. A page
// that keeps allocating is collected at doubling intervals.
// VOX_JS_HEAP_SETTLED=0 disables it.
const settled_heap_first_delay_ms = 5000
const settled_heap_longest_delay_ms = 160_000
// A collection scans every arena; less garbage than this is not worth one.
const settled_heap_minimum_bytes = i64(2) * 1024 * 1024
const settled_heap_quiet_ns = i64(1_000_000_000)
const settled_heap_diagnostics = os.getenv('VOX_JS_HEAP_DIAGNOSTICS') == '1'
const settled_heap_disabled = os.getenv('VOX_JS_HEAP_SETTLED') == '0'

struct SettledHeapPolicy {
mut:
	delay_ms int = settled_heap_first_delay_ms
	// Bytes allocated before the last idle collection. Collections at the end
	// of JavaScript tasks do not count: they keep WeakRef targets alive.
	collected_at i64
	deferred_cleanup bool
}

// Any idle collection, also the cleanup's own.
fn (mut policy SettledHeapPolicy) idle_collection(allocated_total i64) {
	policy.collected_at = allocated_total
	policy.deferred_cleanup = false
}

// Avoid back-to-back scans when a task just collected a growing heap.
// The settled timer must still have enough work to run. A second cleanup
// collects even if continued activity keeps restarting that timer.
fn (mut policy SettledHeapPolicy) defer_recent_scan(allocated_total i64, since_gc i64) bool {
	if policy.deferred_cleanup || since_gc >= js_heap_collection_growth
		|| allocated_total - policy.collected_at < settled_heap_minimum_bytes {
		return false
	}
	policy.deferred_cleanup = true
	return true
}

// Document work finished: the page may be settling now.
fn (mut policy SettledHeapPolicy) activity() int {
	policy.delay_ms = settled_heap_first_delay_ms
	return policy.delay_ms
}

// The timer fired. Whether to collect, and the delay of the next check, 0 for
// none until the next activity.
fn (mut policy SettledHeapPolicy) check(quiet bool, allocated_total i64) (bool, int) {
	if !quiet { return false, policy.delay_ms }
	if allocated_total - policy.collected_at < settled_heap_minimum_bytes { return false, 0 }
	if policy.delay_ms < settled_heap_longest_delay_ms { policy.delay_ms *= 2 }
	return true, policy.delay_ms
}

fn (mut app BrowserApp) arm_settled_heap_collection() {
	$if prealloc {
		if settled_heap_disabled || !platform.js_heap_enabled() { return }
		app.start_settled_heap_timer(app.memory_maintenance.settled_heap.activity())
	}
}

fn (mut app BrowserApp) start_settled_heap_timer(delay_ms int) {
	$if prealloc {
		if app.memory_maintenance.settled_heap_timer == unsafe { nil } {
			// This app timer is reused across navigations.
			persistent := platform.enter_persistent()
			owner := voidptr(&app)
			app.memory_maintenance.settled_heap_timer = platform.Timer.create_single_shot(delay_ms, fn [owner] () {
				mut browser := unsafe { &BrowserApp(owner) }
				browser.collect_settled_heap(time.sys_mono_now())
			})
			platform.leave_persistent(persistent)
		}
		app.memory_maintenance.settled_heap_timer.restart_with_interval(delay_ms)
	}
}

fn (mut app BrowserApp) collect_settled_heap(now_ns i64) {
	$if prealloc {
		quiet := app.idle_memory_release_allowed()
			&& now_ns - app.memory_maintenance.last_document_activity_ns >= settled_heap_quiet_ns
		total := platform.js_heap_allocated_total()
		collect, delay_ms := app.memory_maintenance.settled_heap.check(quiet, total)
		if settled_heap_diagnostics {
			eprintln('Settled heap check: collect ${collect}, next ${delay_ms} ms, allowed ${app.idle_memory_release_allowed()}, quiet for ${(now_ns - app.memory_maintenance.last_document_activity_ns) / 1_000_000} ms, navigation ${app.navigation_work_depth}/${app.has_navigation_fetch_in_flight()}, resources ${app.background_resource_pending.len}, readiness ${app.document.readiness()}, allocated ${total}, since idle collection ${total - app.memory_maintenance.settled_heap.collected_at}, heap ${platform.js_heap_bytes()}')
		}
		if collect {
			app.collect_js_heap()
			platform.release_unused_browser_memory()
		}
		if delay_ms > 0 { app.start_settled_heap_timer(delay_ms) }
	}
}

fn (mut app BrowserApp) release_idle_weak_ref_targets() {
	$if prealloc {
		// End the keep-alive period at idle even if a recent scan lets us wait.
		if app.js_runtime != unsafe { nil } && app.js_runtime.engine == .libjs {
			mut vm := unsafe { &libjs.VM(app.js_runtime.libjs_vm()) }
			vm.release_weak_ref_targets()
		}
	}
}

fn (mut app BrowserApp) collect_js_heap() {
	$if prealloc {
		app.release_idle_weak_ref_targets()
		browserjs.release_closed_libjs_runtimes()
		before := platform.js_heap_bytes()
		app.memory_maintenance.js_heap_after_collection = platform.js_heap_collect()
		if settled_heap_diagnostics { eprintln('Idle heap collection: ${before} -> ${app.memory_maintenance.js_heap_after_collection} B') }
		app.memory_maintenance.settled_heap.idle_collection(platform.js_heap_allocated_total())
	}
}
