module main

import os

$if prealloc {
	import browserjs
	import css
	import platform
	import time
	import layout
	import libjs
}

const keep_scripted_layout_pages = os.getenv('VOX_KEEP_SCRIPTED_LAYOUT_PAGES') != ''
const keep_idle_stylesheet_tokens = os.getenv('VOX_KEEP_IDLE_STYLESHEET_TOKENS') != ''
const keep_idle_libjs_syntax = os.getenv('VOX_LIBJS_KEEP_IDLE_SYNTAX') == '1'
const release_libjs_syntax_after_load = os.getenv('VOX_LIBJS_SYNTAX_RELEASE_AFTER_LOAD') == '1'

fn (mut app BrowserApp) arm_arena_cache_cleanup() {
	$if prealloc {
		if app.memory_maintenance.cleanup_timer == unsafe { nil } {
			// This app timer is reused across navigations, including when its
			// first registration happens inside the old document's frame.
			persistent := platform.enter_persistent()
			owner := voidptr(&app)
			app.memory_maintenance.cleanup_timer = platform.Timer.create_single_shot(500, fn [owner] () {
				mut browser := unsafe { &BrowserApp(owner) }
				browser.release_unused_arena_caches_if_idle(time.sys_mono_now())
				if browser.memory_maintenance.has_pending_cleanup(0) {
					browser.arm_arena_cache_cleanup()
				}
			})
			platform.leave_persistent(persistent)
		}
		app.memory_maintenance.cleanup_timer.restart_with_interval(500)
	}
}

fn (app &BrowserApp) uses_native_arena_memory_policy() bool {
	return app.ctx != unsafe { nil } && app.ctx.native_rendering
		&& app.document != unsafe { nil }
}

fn (app &BrowserApp) idle_memory_release_allowed() bool {
	return app.uses_native_arena_memory_policy() && app.pending_navigation == none
		&& !app.has_navigation_fetch_in_flight() && app.pending_page_preload == none
		&& app.background_resource_pending.len == 0 && app.frame_preparation_depth == 0
		&& app.navigation_work_depth == 0 && app.document.readiness() == .complete
}

fn (mut app BrowserApp) release_unused_arena_caches_if_idle(now_ns i64) {
	$if prealloc {
		if !app.idle_memory_release_allowed() {
			return
		}
		if app.memory_maintenance.cleanup_due(now_ns, 0) {
			// Only caches with their own recyclable storage can release memory
			// here. Dropping pointers into document arenas would just orphan it.
			// This trim preserves every live allocation and only decommits empty
			// spares or unused suffix pages, including on scripted documents.
			if !keep_scripted_layout_pages || app.uses_static_native_memory_policy() {
				layout.trim_unused_layout_pages(app.paint_display_list)
			}
			if keep_idle_stylesheet_tokens {
				css.release_unused_stylesheet_rule_syntax()
			} else {
				css.release_unused_stylesheet_syntax()
			}
			css.release_document_rule_selector_memo(mut app.document)
			if app.uses_static_native_memory_policy() {
				platform.release_unused_text_shaping()
			}
			if app.native_replay_scratch != unsafe { nil } {
				app.native_replay_scratch.trim_empty_pages()
			}
			// Syntax trees of large scripts that compiled code no longer asks
			// for; a later first call parses the source again.
			if !keep_idle_libjs_syntax && app.js_runtime != unsafe { nil } && app.js_runtime.engine == .libjs {
				mut vm := unsafe { &libjs.VM(app.js_runtime.libjs_vm()) }
				vm.syntax_idle_ns = app.syntax_release_idle_ns()
				vm.release_idle_syntax(now_ns)
				app.schedule_idle_syntax_release(voidptr(vm), now_ns)
			}
			// Objects JavaScript allocated and no longer reaches.
			app.collect_js_heap_if_grown()
			// Scripted documents also leave recycled transport/replay pages
			// behind. These pages contain no live allocations, independently
			// of the DOM, JavaScript runtime or retained shaping caches.
			platform.release_unused_browser_memory()
			if settled_heap_diagnostics { eprintln('Idle cleanup: allocated ${platform.js_heap_allocated_total()}, heap ${platform.js_heap_bytes()} B') }
			app.arm_settled_heap_collection()
		}
	}
}

// A cleanup skips sources compiled from within the idle period, and the next
// cleanup waits for more document work, which a settled page may never do.
// Release those sources when they become idle.
// `libjs` is imported only by -prealloc builds, so the VM arrives untyped.
fn (mut app BrowserApp) schedule_idle_syntax_release(vm_pointer voidptr, now_ns i64) {
	$if prealloc {
		mut vm := unsafe { &libjs.VM(vm_pointer) }
		if vm.host_wants_syntax_release == unsafe { nil } {
			// Keep the usual idle interval for modules serving function calls.
			// Unused modules and background compilation still get the short one.
			if !short_active_module_idle {
				vm.module_function_idle_ns = libjs.syntax_release_idle_ns
				// Late hydration can re-enter the earliest modules after the
				// first idle interval. Respect explicit host timing overrides.
				if !single_module_idle_interval && os.getenv('VOX_LIBJS_SYNTAX_IDLE_MS') == '' {
					vm.module_function_grace_bytes = 48 * 1024 * 1024
				}
			}
			// A source parsed again after the last release asks for another one.
			persistent := platform.enter_persistent()
			owner := voidptr(&app)
			vm.host_wants_syntax_release = fn [owner] () {
				mut browser := unsafe { &BrowserApp(owner) }
				browser.arm_syntax_release_timer(int(syntax_release_retry_ms))
			}
			platform.leave_persistent(persistent)
		}
		vm.syntax_idle_ns = app.syntax_release_idle_ns()
		due := vm.next_idle_syntax_release_ns() or { return }
		delay_ms := int(if due > now_ns { (due - now_ns) / 1_000_000 } else { 0 }) + 50
		app.arm_syntax_release_timer(delay_ms)
	}
}

const syntax_release_retry_ms = 1000
const single_module_idle_interval = os.getenv('VOX_LIBJS_SINGLE_MODULE_INTERVAL') == '1'
const short_active_module_idle = os.getenv('VOX_LIBJS_SHORT_ACTIVE_MODULE_IDLE') == '1'

// While a document loads, sources stay parsed until 1 s after their last
// compile instead of 3 s: on the GitHub fixture only 16% of the parsed
// functions compile during the load, and the parsed sources made up most of
// its peak. A source parsed again stays attached until it is idle again.
// VOX_LIBJS_SYNTAX_RELEASE_AFTER_LOAD=1 releases only once the page is idle.
const syntax_release_loading_idle_ns = i64(1_000_000_000)

fn (app &BrowserApp) syntax_release_idle_ns() i64 {
	$if prealloc {
		if app.idle_memory_release_allowed() { return libjs.syntax_release_idle_ns }
		return if libjs.syntax_release_idle_ns < syntax_release_loading_idle_ns {
			libjs.syntax_release_idle_ns
		} else {
			syntax_release_loading_idle_ns
		}
	}
	return syntax_release_loading_idle_ns
}

// Releases also run while the document loads, outside navigation and frame
// work.
fn (app &BrowserApp) syntax_release_allowed() bool {
	if release_libjs_syntax_after_load { return app.idle_memory_release_allowed() }
	return app.uses_native_arena_memory_policy() && app.pending_navigation == none
		&& app.frame_preparation_depth == 0 && app.navigation_work_depth == 0
}

// The VM asks for a release from its first compile on, rather than from the
// first idle cleanup after the document loaded.
fn (mut app BrowserApp) install_syntax_release_hook(now_ns i64) {
	$if prealloc {
		if release_libjs_syntax_after_load || keep_idle_libjs_syntax || app.js_runtime == unsafe { nil }
			|| app.js_runtime.engine != .libjs {
			return
		}
		vm := unsafe { &libjs.VM(app.js_runtime.libjs_vm()) }
		if vm.host_wants_syntax_release != unsafe { nil } { return }
		app.schedule_idle_syntax_release(voidptr(vm), now_ns)
	}
}

fn (mut app BrowserApp) arm_syntax_release_timer(delay_ms int) {
	$if prealloc {
		if app.memory_maintenance.syntax_release_timer == unsafe { nil } {
			persistent := platform.enter_persistent()
			owner := voidptr(&app)
			app.memory_maintenance.syntax_release_timer = platform.Timer.create_single_shot(delay_ms, fn [owner] () {
				mut browser := unsafe { &BrowserApp(owner) }
				browser.release_idle_libjs_syntax(time.sys_mono_now())
			})
			platform.leave_persistent(persistent)
		}
		app.memory_maintenance.syntax_release_timer.restart_with_interval(delay_ms)
	}
}

fn (mut app BrowserApp) release_idle_libjs_syntax(now_ns i64) {
	$if prealloc {
		if keep_idle_libjs_syntax || app.js_runtime == unsafe { nil } || app.js_runtime.engine != .libjs {
			return
		}
		if !app.syntax_release_allowed() {
			// Navigation or loading: try again shortly.
			app.arm_syntax_release_timer(syntax_release_retry_ms)
			return
		}
		mut vm := unsafe { &libjs.VM(app.js_runtime.libjs_vm()) }
		vm.syntax_idle_ns = app.syntax_release_idle_ns()
		if vm.release_idle_syntax(now_ns) > 0 {
			platform.release_unused_browser_memory()
		}
		app.schedule_idle_syntax_release(voidptr(vm), now_ns)
	}
}

// A collection scans every arena as roots, so skip it until the collected
// heap has grown enough to be worth the pause.
const repeat_recent_heap_scan = os.getenv('VOX_JS_HEAP_REPEAT_RECENT_SCAN') == '1'
const js_heap_collection_growth = i64(32) * 1024 * 1024

fn (mut app BrowserApp) collect_js_heap_if_grown() {
	$if prealloc {
		if !platform.js_heap_enabled() { return }
		if !platform.js_heap_has_retired() && !browserjs.has_closed_libjs_runtimes() {
			if platform.js_heap_bytes() - app.memory_maintenance.js_heap_after_collection < js_heap_collection_growth {
				return
			}
			if !settled_heap_disabled && !repeat_recent_heap_scan && platform.js_heap_collections() > 0 {
				since_gc := platform.js_heap_allocated_since_gc()
				if app.memory_maintenance.settled_heap.defer_recent_scan(platform.js_heap_allocated_total(), since_gc) {
					app.release_idle_weak_ref_targets()
					if settled_heap_diagnostics { eprintln('Idle heap scan deferred after ${since_gc} B since collection') }
					return
				}
			}
		}
		app.collect_js_heap()
	}
}
