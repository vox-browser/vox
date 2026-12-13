module libjs

import platform
import processmetrics

const cold_native_cache_key_batch_size = 128

@[params]
pub struct NativeCacheBatchOptions {
pub:
	// Called on the origin thread when the result is ready to install.
	// The host owns the callback and can cancel it before releasing captures.
	on_ready ?fn ()
}

@[heap]
struct NativeCacheBackgroundBatch {
	storage   &platform.RetainedArena
	keys      []string
	directory string
	abi       string
	build     NativeLibraryBuild
	startup_work_selected u64
mut:
	finished   bool
	compiled   ?NativeCompiledLibrary
	failure    string
	abandoned  bool
	on_ready   ?fn ()
}

// One batch per VM. The worker owns the compiler and disk publication. It
// never reads a VM or its bytecode. Only the origin thread installs entries
// in the VM, and disk publication can finish after its document closes.
pub fn (mut vm VM) start_background_native_cache_batch(options NativeCacheBatchOptions) ! {
	vm.start_native_cache_batch(false, options)!
}

pub fn (mut vm VM) start_eager_native_startup_batch(options NativeCacheBatchOptions) ! {
	if vm.has_eager_native_startup_work() { vm.start_native_cache_batch(true, options)! }
}

// The host can reach an idle VM between author callbacks while its timer and
// the worker's completion still have to wait for the microtask drain. Map only
// a bounded eager batch here, with the ordinary scheduler handling fallback.
pub fn (mut vm VM) map_eager_native_startup_at_boundary() {
	if !vm.native_code_cache_is_idle() || !vm.has_eager_native_startup_work() { return }
	mut tier := vm.native_tier or { return }
	mut cache := tier.persistent or { return }
	if cache.background_batch != none || cache.eager_boundary_mapping_failed
		|| !cache.can_map_packaged_batches() || cache.packaged_compiler.preamble == '' {
		return
	}
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	minimum_calls := cache.eager_startup_minimum_calls()
	if !tier.resolve_hot_native_cache_keys(minimum_calls) { return }
	stage := processmetrics.begin_thread_instruction_substage('libjs_native_eager_boundary_batch')
	defer { stage.finish() }
	if !cache.map_eager_startup_batch(vm, mut tier, minimum_calls) {
		// Keep resolved keys in the normal queue so a later worker can retry
		// or use the external compiler if the bundled mapping is unavailable.
		cache.eager_boundary_mapping_failed = true
	}
}

fn (cache &NativeCodeCache) eager_startup_minimum_calls() u64 {
	return if cache.eager_startup_batches == 0 { native_initial_startup_calls } else { native_eager_startup_calls }
}

fn (mut cache NativeCodeCache) map_eager_startup_batch(vm &VM, mut tier NativeTier, minimum_calls u64) bool {
	scratch := platform.begin_thread_scratch('LibJS eager native boundary batch')
	defer { scratch.finish() }
	keys, selected, work_selected := cache.select_hot_native_cache_batch(vm, tier, minimum_calls) or { return false }
	if selected.len == 0 { return true }
	build := prepare_native_library_inputs(selected, cache.directory, cache.compiler, true,
		native_arm64_lazy_staging, cache.packaged_compiler) or { return false }
	defer { build.discard() }
	if build.arm64_runner == '' { return false }
	compiled := build.compile_mapped() or { return false }
	publish_native_cache_batch(cache.directory, cache.abi, keys, compiled.stats) or {
		compiled.close()
		return false
	}
	scratch.leave()
	cache.install_batch(mut tier, keys, compiled) or { return false }
	cache.eager_startup_batches++
	cache.stats.eager_selected_bodies += u64(keys.len)
	cache.stats.eager_selected_instructions += u64(compiled.stats.compiled_instructions)
	cache.stats.startup_work_selected_bodies += work_selected
	cache.stats.eager_boundary_batches++
	cache.stop_startup_meter_if_unused()
	return true
}

fn (mut vm VM) start_native_cache_batch(startup_only bool, options NativeCacheBatchOptions) ! {
	if !vm.native_code_cache_is_idle() {
		return error('Native disk cache compilation requires an idle VM')
	}
	mut tier := vm.native_tier or { return }
	mut cache := tier.persistent or { return }
	if cache.lookup_only { return }
	if cache.background_batch != none { return }
	quiet_hot_batch := !startup_only && tier.resolve_quiet_hot_native_batch()
	minimum_calls := if quiet_hot_batch { native_eager_startup_calls }
		else if !startup_only { u64(0) }
		else { cache.eager_startup_minimum_calls() }
	keys_ready := quiet_hot_batch || if startup_only { tier.resolve_hot_native_cache_keys(minimum_calls) }
		else { tier.resolve_background_native_cache_keys() }
	if !keys_ready || cache.pending.len == 0 { return }

	mut storage := platform.new_retained_arena('LibJS native compiler batch')
	mut scope := storage.enter_nested()
	mut batch := cache.prepare_background_batch(vm, tier, storage, minimum_calls) or {
		scope.finish()
		message := err.msg().clone()
		storage.release()
		return error(message)
	}
	batch.on_ready = options.on_ready
	scope.finish()
	invoker := platform.capture_native_deferred_invoker_for_storage(storage) or {
		batch.build.discard()
		storage.release()
		return error('Native compiler requires an event loop')
	}
	cache.background_batch = batch
	cache.stats.startup_work_selected_bodies += batch.startup_work_selected
	if startup_only {
		cache.eager_startup_batches++
		cache.stats.eager_selected_bodies += u64(batch.keys.len)
		cache.stats.eager_selected_instructions += u64(batch.build.stats.compiled_instructions)
	} else if quiet_hot_batch {
		cache.stats.quiet_hot_selected_bodies += u64(batch.keys.len)
		cache.stats.quiet_hot_selected_instructions += u64(batch.build.stats.compiled_instructions)
	}
	cache.stop_startup_meter_if_unused()
	spawn run_native_cache_background_batch(batch, invoker)
}

fn (mut cache NativeCodeCache) prepare_background_batch(vm &VM, tier &NativeTier, storage &platform.RetainedArena, minimum_calls u64) !&NativeCacheBackgroundBatch {
	keys, selected, work_selected := if minimum_calls > 0 {
		cache.select_hot_native_cache_batch(vm, tier, minimum_calls)!
	} else {
		pending_keys, pending_bodies := cache.select_background_batch(vm, tier)!
		pending_keys, pending_bodies, u64(0)
	}
	// Keep generated source builders out of the batch's retained storage.
	scratch := platform.begin_thread_scratch('LibJS native compiler source')
	defer { scratch.finish() }
	// The packaged runner can map even a small first batch in-process.
	// Keep the optimized initial batch for compilers that need C source.
	fast_compile := minimum_calls > 0 || cache.stats.compiled_executables != 0
		|| selected.len > native_startup_batch_functions
		|| (native_cache_map_quiet_startup && cache.can_map_packaged_batches())
	build := prepare_native_library_inputs(selected, cache.directory, cache.compiler, fast_compile,
		native_arm64_lazy_staging, cache.packaged_compiler) or {
		scratch.leave()
		return error(err.msg().clone())
	}
	scratch.leave()
	return &NativeCacheBackgroundBatch{
		storage: storage
		keys: keys.map(it.clone())
		directory: cache.directory.clone()
		abi: cache.abi.clone()
		startup_work_selected: work_selected
		build: NativeLibraryBuild{
			compiler: build.compiler.clone()
			job: build.job.clone()
			stats: NativeCodeStats{...build.stats, library: build.stats.library.clone()}
			optimization: build.optimization
			preamble_length: build.preamble_length
			runner_object: build.runner_object.clone()
			arm64_runner: build.arm64_runner.clone()
			arm64_image: build.arm64_image.clone()
			arm64_image_digest: build.arm64_image_digest.clone()
			arm64_preamble: build.arm64_preamble.clone()
			assembly: build.assembly
			object_file: build.object_file
		}
	}
}

fn run_native_cache_background_batch(batch &NativeCacheBackgroundBatch, invoker platform.NativeDeferredInvoker) {
	mut compiled := ?NativeCompiledLibrary(none)
	mut failure := ''
	if library := batch.build.compile_and_publish(batch.directory, batch.abi, batch.keys) {
		compiled = library
	} else {
		failure = err.msg()
	}
	invoker.deferred_invoke(fn [batch, compiled, failure] () {
		mut completed := unsafe { &NativeCacheBackgroundBatch(batch) }
		if completed.abandoned {
			if library := compiled { library.close() }
			return
		}
		mut storage := completed.storage
		mut scope := storage.enter_nested()
		if library := compiled {
			completed.compiled = NativeCompiledLibrary{
				handle: library.handle
				mapping: library.mapping
				entries: library.entries.clone()
				stats: NativeCodeStats{...library.stats,
					library: library.stats.library.clone()
					library_sha256: library.stats.library_sha256.clone()
				}
			}
		}
		completed.failure = failure.clone()
		completed.finished = true
		on_ready := completed.on_ready
		completed.on_ready = none
		scope.finish()
		// Installation can retire the batch. Leave its arena and finish all
		// writes before notifying the embedding runtime.
		if notify := on_ready {
			stage := processmetrics.begin_thread_instruction_substage('libjs_native_batch_ready')
			defer { stage.finish() }
			notify()
		}
	})
}

// The compiler still publishes disk entries after the host detaches. Only
// origin-thread code reads or replaces its completion notification.
pub fn (mut vm VM) cancel_native_cache_batch_notification() {
	mut tier := vm.native_tier or { return }
	mut cache := tier.persistent or { return }
	mut batch := cache.background_batch or { return }
	batch.on_ready = none
}

// Poll the posted compiler result on the origin thread. True means that the
// VM is ready to start another batch.
pub fn (mut vm VM) poll_background_native_cache_batch() !bool {
	if !vm.native_code_cache_is_idle() {
		return error('Native disk cache installation requires an idle VM')
	}
	mut tier := vm.native_tier or { return true }
	mut cache := tier.persistent or { return true }
	mut batch := cache.background_batch or { return true }
	if !batch.finished { return false }
	defer { cache.release_background_batch() }
	if batch.failure != '' {
		cache.stats.last_error = batch.failure.clone()
		return error(cache.stats.last_error)
	}
	compiled := batch.compiled or { return error('Missing compiled native cache library') }
	batch.compiled = none
	cache.install_batch(mut tier, batch.keys, compiled)!
	cache.stop_startup_meter_if_unused()
	return true
}

pub fn (vm &VM) has_background_native_cache_batch() bool {
	if tier := vm.native_tier {
		if cache := tier.persistent { return cache.background_batch != none }
	}
	return false
}

// A host that has stopped scheduling compilation can release uncompiled work
// at an idle boundary. Installed entries and disk lookups remain usable.
pub fn (mut vm VM) discard_pending_native_cache_work() {
	if !vm.native_code_cache_is_idle() { return }
	mut tier := vm.native_tier or { return }
	mut cache := tier.persistent or { return }
	if cache.background_batch != none { return }
	for executable in cache.cold_executables[cache.cold_executable_cursor..] {
		cache.keys.delete(voidptr(executable))
	}
	cache.cold_executables = []
	cache.cold_executable_cursor = 0
	cache.deferred_template_keys.clear()
	cache.collect_cold_executables = false
	cache.pending_key_index = unsafe { nil }
	if cache.pending.len == 0 { return }
	for _, mut bodies in cache.completed_module_bodies {
		for mut body in bodies {
			body.release_module_bytecode()
		}
	}
	cache.completed_module_bodies.clear()
	cache.pending.clear()
	cache.pending_aliases.clear()
}

fn (mut cache NativeCodeCache) release_background_batch() {
	mut batch := cache.background_batch or { return }
	cache.background_batch = none
	batch.abandoned = true
	batch.on_ready = none
	if library := batch.compiled { library.close() }
	mut storage := batch.storage
	storage.release()
}
