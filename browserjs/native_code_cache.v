module browserjs

import libjs
import json2
import os
import platform
import time

const native_cache_quiet_ms = 1000
const native_cache_max_wait_ms = 3000
const native_cache_batch_delay_ms = 50
const keep_abandoned_native_work = os.getenv('VOX_LIBJS_KEEP_ABANDONED_NATIVE_WORK') != ''
const poll_document_native_cache = os.getenv('VOX_LIBJS_NATIVE_COMPLETION_POLL') == '1'
const map_native_eager_at_script_boundary = os.getenv('VOX_LIBJS_NATIVE_CACHE_EAGER_AT_SCRIPT_BOUNDARY') == '1'

fn native_cache_lookup_only() bool {
	return os.getenv('VOX_LIBJS_NATIVE_CACHE_LOOKUP_ONLY') == '1'
}

// Every LibJS document uses its profile's persistent executable cache. Ordinary
// standalone Runtime.evaluate calls and the JavaScriptCore backend are unaffected.
fn (mut runtime Runtime) initialize_document_native_cache() {
	if runtime.engine != .libjs || runtime.libjs_native_cache_enabled_ { return }
	directory := native_cache_root()
	if directory == '' { return }
	compiler := os.getenv_opt('VOX_LIBJS_NATIVE_COMPILER') or { 'clang' }
	options := libjs.NativeCodeCacheOptions{
		...site_warmup_options()
		lookup_only: native_cache_lookup_only()
		defer_keys_for_new_cache: runtime.scripting_settings_ != none
			&& os.getenv('VOX_LIBJS_NATIVE_CACHE_DEFER_KEYS') != '0'
	}
	runtime.agent_vm.enable_native_code_cache_with_options(directory, compiler, options) or {
		eprintln('LibJS native cache unavailable: ${err.msg()}')
		return
	}
	runtime.libjs_native_cache_enabled_ = true
	runtime.libjs_native_cache_lookup_only_ = options.lookup_only
	runtime.libjs_native_cache_partition_ = os.real_path(directory)
	// Compiled modules beside the native code: later visits skip parsing them.
	runtime.enable_document_code_cache(os.join_path(directory, 'compiled-js')) or {
		eprintln('LibJS code cache unavailable: ${err.msg()}')
	}
	if os.getenv('VOX_LIBJS_NATIVE_DIAGNOSTICS') == '1' {
		runtime.agent_vm.diagnose_native_code(true) or {
			eprintln('LibJS native cache diagnostics unavailable: ${err.msg()}')
		}
	}
}

pub fn (runtime &Runtime) native_code_cache_stats() libjs.NativeCacheStats {
	return runtime.agent_vm.native_code_cache_stats()
}

// Snapshot the current document's compilation. Warmup jobs publish on a
// worker, while the live VM installs its completed batches on this thread.
pub fn (runtime &Runtime) javascript_compilation_progress() ?int {
	if mut warmup := runtime.site_native_warmup_ {
		return warmup.compilation_progress()
	}
	base := runtime.libjs_compilation_base_ or { return none }
	stats := runtime.native_code_cache_stats()
	completed := stats.compiled_executables - base
	total := completed + u64(stats.pending_executables)
	return if total == 0 { 0 } else { int(completed * 100 / total) }
}

fn (mut runtime Runtime) flush_document_native_cache() {
	if !runtime.libjs_native_cache_enabled_ { return }
	if !runtime.libjs_native_cache_failed_ && !runtime.libjs_native_cache_lookup_only_ {
		if runtime.scripting_settings_ == none {
			for runtime.has_pending_native_module_templates() { runtime.prepare_native_module_templates_batch() }
			runtime.agent_vm.flush_native_code_cache() or { runtime.fail_document_native_cache(err) }
		} else if runtime.agent_vm.native_code_cache_is_idle() {
			// A document can close while the compiler is running. Consume any ready
			// result, with the unfinished compiler retaining only its build files.
			runtime.agent_vm.poll_background_native_cache_batch() or { runtime.fail_document_native_cache(err) }
		}
	}
	// The lookup index contains independently verified entries, including
	// libraries opened before a different batch failed to compile.
	runtime.agent_vm.persist_native_lookup_index() or {
		eprintln('LibJS native lookup index was not saved: ${err.msg()}')
	}
}

fn (runtime &Runtime) write_final_native_cache_audit() {
	path := os.getenv('VOX_LIBJS_NATIVE_CACHE_FINAL_AUDIT_PATH')
	if path == '' || !runtime.libjs_native_cache_enabled_ { return }
	os.write_file(path, json2.encode(runtime.compiled_code_cache_audit()) + '\n') or {
		eprintln('LibJS final native cache audit failed: ${err.msg()}')
	}
}

fn (runtime &Runtime) schedule_document_native_cache() {
	mut owner := unsafe { &Runtime(runtime) }
	if !owner.libjs_native_cache_enabled_ || owner.libjs_native_cache_lookup_only_ || owner.closed {
		return
	}
	if owner.libjs_native_cache_failed_ {
		if !keep_abandoned_native_work { owner.agent_vm.discard_pending_native_cache_work() }
		return
	}
	if !owner.agent_vm.native_code_cache_is_idle() || !owner.has_pending_native_cache_work() {
		return
	}
	if owner.scripting_settings_ != none {
		if owner.agent_vm.has_background_native_cache_batch() { return }
		now := time.sys_mono_now()
		if !owner.libjs_native_cache_pending_ {
			owner.libjs_native_cache_deadline_ = now + native_cache_max_wait_ms * u64(time.millisecond)
		}
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		owner.libjs_native_cache_pending_ = true
		// Coalesce initial author work within a fixed window so recurring
		// callbacks cannot keep moving the compilation deadline.
		if owner.libjs_native_cache_timer_ == unsafe { nil } {
			owner.libjs_native_cache_timer_ = platform.Timer.create_single_shot(native_cache_quiet_ms, fn [owner] () {
				mut runtime := unsafe { &Runtime(owner) }
				// The same handler can run from an origin-thread compiler
				// completion or a timer. Both are active document work.
				mut heap_scope := platform.begin_browser_activity_heap_scope()
				defer { heap_scope.finish() }
				runtime.advance_document_native_cache()
			})
		}
		if map_native_eager_at_script_boundary && now < owner.libjs_native_cache_deadline_ {
			owner.agent_vm.map_eager_native_startup_at_boundary()
		}
		if owner.agent_vm.has_eager_native_startup_work() {
			mut timer := owner.libjs_native_cache_timer_
			if timer.is_active() && timer.interval() != native_cache_batch_delay_ms {
				timer.restart_with_interval(native_cache_batch_delay_ms)
			} else {
				timer.start_with_interval(native_cache_batch_delay_ms)
			}
			return
		}
		delay := owner.native_cache_quiet_delay_ms(now)
		if delay == 0 {
			owner.libjs_native_cache_timer_.start_with_interval(native_cache_batch_delay_ms)
		} else {
			owner.libjs_native_cache_timer_.restart_with_interval(delay)
		}
	} else {
		// Embedders without an HTML event loop still get the same first/second
		// visit semantics, with compilation after the outer script returns.
		owner.flush_document_native_cache()
	}
}

fn (runtime &Runtime) has_pending_native_cache_work() bool {
	return runtime.native_code_cache_stats().pending_executables > 0
		|| runtime.has_pending_native_module_templates() || runtime.libjs_native_script_jobs_.len > 0
}

fn (runtime &Runtime) native_cache_quiet_delay_ms(now u64) int {
	if now >= runtime.libjs_native_cache_deadline_ { return 0 }
	remaining := int((runtime.libjs_native_cache_deadline_ - now + u64(time.millisecond) - 1) / u64(time.millisecond))
	return if remaining < native_cache_quiet_ms { remaining } else { native_cache_quiet_ms }
}

fn (mut runtime Runtime) advance_document_native_cache() {
	if runtime.closed { return }
	previous_progress := runtime.javascript_compilation_progress()
	defer {
		if !runtime.libjs_native_cache_pending_ { runtime.libjs_compilation_base_ = none }
		if runtime.javascript_compilation_progress() != previous_progress {
			if wakeup := runtime.document_state_wakeup_ { wakeup() }
		}
	}
	if !runtime.agent_vm.native_code_cache_is_idle() {
		runtime.libjs_native_cache_timer_.start_with_interval(native_cache_batch_delay_ms)
		return
	}
	if runtime.agent_vm.has_background_native_cache_batch() {
		finished := runtime.agent_vm.poll_background_native_cache_batch() or {
			runtime.fail_document_native_cache(err)
			return
		}
		if !finished {
			runtime.libjs_native_cache_timer_.start_with_interval(native_cache_batch_delay_ms)
			return
		}
	} else {
		options := libjs.NativeCacheBatchOptions{
			on_ready: if poll_document_native_cache { none } else { runtime.libjs_native_cache_timer_.on_timeout }
		}
		now := time.sys_mono_now()
		delay := runtime.native_cache_quiet_delay_ms(now)
		eager := delay > 0 && runtime.agent_vm.has_eager_native_startup_work()
		if eager {
			runtime.agent_vm.start_eager_native_startup_batch(options) or {
				runtime.fail_document_native_cache(err)
				return
			}
		} else {
			if delay > 0 && (runtime.has_pending_module_scripts() || runtime.has_pending_libjs_fetches()) {
				runtime.libjs_native_cache_timer_.start_with_interval(delay)
				return
			}
			runtime.libjs_native_cache_deadline_ = now
			runtime.queue_cached_native_module_misses()
			defer_templates := runtime.agent_vm.should_defer_native_template_preparation()
			if runtime.has_pending_native_module_templates() {
				if defer_templates {
					runtime.libjs_native_template_audit_.yielded_to_executed_keys++
				} else {
					runtime.prepare_native_module_templates_batch()
				}
			} else if !defer_templates && runtime.libjs_native_script_jobs_.len > 0 {
				runtime.prepare_native_script_templates_batch()
			}
			runtime.agent_vm.start_background_native_cache_batch(options) or {
				runtime.fail_document_native_cache(err)
				return
			}
		}
		if runtime.agent_vm.has_background_native_cache_batch() {
			if runtime.libjs_compilation_base_ == none {
				runtime.libjs_compilation_base_ = runtime.native_code_cache_stats().compiled_executables
			}
			if poll_document_native_cache {
				runtime.libjs_native_cache_timer_.start_with_interval(native_cache_batch_delay_ms)
			}
			return
		}
		if eager && runtime.has_pending_native_cache_work() {
			runtime.libjs_native_cache_timer_.start_with_interval(delay)
			return
		}
	}
	if runtime.has_pending_native_cache_work() {
		runtime.libjs_native_cache_timer_.start_with_interval(native_cache_batch_delay_ms)
	} else {
		runtime.libjs_native_cache_pending_ = false
	}
}

fn (mut runtime Runtime) fail_document_native_cache(err IError) {
	// Compilation is optional. Keep interpreting author code and continue
	// using any entries already loaded from the cache.
	runtime.libjs_native_cache_failed_ = true
	runtime.libjs_native_cache_pending_ = false
	runtime.agent_vm.cancel_native_template_bytecode()
	if !keep_abandoned_native_work { runtime.agent_vm.discard_pending_native_cache_work() }
	eprintln('LibJS native cache compilation failed: ${err.msg()}')
}

fn (mut runtime Runtime) stop_document_native_cache_timer() {
	if runtime.libjs_native_cache_enabled_ { runtime.agent_vm.cancel_native_template_bytecode() }
	if runtime.libjs_native_cache_timer_ == unsafe { nil } { return }
	runtime.agent_vm.cancel_native_cache_batch_notification()
	mut timer := runtime.libjs_native_cache_timer_
	timer.stop()
	callback := timer.on_timeout
	timer.on_timeout = unsafe { nil }
	runtime.libjs_native_cache_timer_ = unsafe { nil }
	runtime.libjs_compilation_base_ = none
	runtime.libjs_native_cache_pending_ = false
	platform.release_closure(voidptr(callback))
}
