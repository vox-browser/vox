@[has_globals]
module libjs

import os
import platform
import sync.stdatomic

const native_site_waiting_limit = 4

// Submission and queue retirement run on the browser's event-loop thread.
// The worker receives a sealed snapshot and returns its lease on that loop.
__global (
	native_site_waiting = []&NativeSiteWarmupJob{cap: native_site_waiting_limit}
	native_site_worker_active bool
)

@[heap]
pub struct NativeSiteWarmupJob {
	storage  &platform.RetainedArena
	root     string
	identity string
	compiler string
	options  NativeCodeCacheOptions
mut:
	source_storage ?&platform.RetainedArena
	sources   &NativeSiteSources = unsafe { nil }
	wake      fn () = unsafe { nil }
	submitted bool
	finished  bool
	percent   i64
}

pub fn new_native_site_warmup_job(root string, identity string, compiler string,
	options NativeCodeCacheOptions) &NativeSiteWarmupJob {
	mut storage := platform.new_retained_arena('LibJS site source snapshot')
	mut source_storage := platform.new_retained_arena('LibJS site source bytes')
	mut source_scope := source_storage.enter_nested()
	sources := &NativeSiteSources{}
	source_scope.finish()
	mut scope := storage.enter_nested()
	defer { scope.finish() }
	return &NativeSiteWarmupJob{
		storage: storage
		root: os.real_path(root).clone()
		identity: identity.clone()
		compiler: compiler.clone()
		options: options
		source_storage: source_storage
		sources: sources
	}
}

pub fn (mut job NativeSiteWarmupJob) collect(source NativeWarmupSource) {
	if job.submitted { return }
	mut storage := job.source_storage or { return }
	mut scope := storage.enter_nested()
	defer { scope.finish() }
	job.sources.collect(source)
}

// False means the visit contained no scripts to prepare. An admitted job
// retains its place in the FIFO until it starts or the document closes.
pub fn (mut job NativeSiteWarmupJob) submit(wake fn ()) !bool {
	if job.submitted { return true }
	if job.sources.records.len == 0 {
		if job.sources.omitted > 0 { return error(job.sources.omission.clone()) }
		return false
	}
	if native_site_waiting.len >= native_site_waiting_limit {
		return error('LibJS site warmup queue is full')
	}
	job.wake = wake
	job.submitted = true
	native_site_waiting << &job
	start_next_native_site_job()
	wake()
	return true
}

pub fn (job &NativeSiteWarmupJob) progress() ?int {
	if !job.submitted || job.finished { return none }
	return int(stdatomic.load_i64(&job.percent))
}

pub fn (job &NativeSiteWarmupJob) is_finished() bool {
	return job.finished
}

// Discard a collecting or waiting visit. Once dispatched, the worker lease
// lets an already-running warmup publish its cache after navigation.
pub fn (mut job NativeSiteWarmupJob) close() {
	if !job.submitted {
		job.discard_sources()
	} else {
		for index, queued in native_site_waiting {
			if voidptr(queued) != voidptr(&job) { continue }
			native_site_waiting.delete(index)
			job.discard_sources()
			break
		}
	}
	mut storage := job.storage
	storage.release()
}

fn (mut job NativeSiteWarmupJob) discard_sources() {
	job.sources.remove_spool()
	job.release_sources()
}

fn (mut job NativeSiteWarmupJob) release_sources() {
	mut storage := job.source_storage or { return }
	job.sources = unsafe { nil }
	job.source_storage = none
	storage.release()
}

fn start_next_native_site_job() {
	for !native_site_worker_active && native_site_waiting.len > 0 {
		mut job := native_site_waiting[0]
		native_site_waiting.delete(0)
		invoker := platform.capture_native_deferred_invoker_for_storage(job.storage) or {
			job.discard_sources()
			job.finished = true
			eprintln('LibJS site warmup requires an event loop')
			continue
		}
		native_site_worker_active = true
		spawn run_native_site_job(job, invoker)
	}
}

fn run_native_site_job(job &NativeSiteWarmupJob, invoker platform.NativeDeferredInvoker) {
	compile_native_site_records(job.root, job.identity, job.compiler, job.options, job.sources.records,
		job.sources.omitted, job.sources.omission, on_percent: fn [job] (percent int) {
		if stdatomic.load_i64(&job.percent) == i64(percent) { return }
		stdatomic.store_i64(&job.percent, i64(percent))
		job.wake()
	}) or { eprintln('LibJS site warmup failed for ${job.identity}: ${err.msg()}') }
	job.sources.remove_spool()
	invoker.deferred_invoke(fn [job] () {
		mut completed := unsafe { &NativeSiteWarmupJob(job) }
		completed.release_sources()
		completed.finished = true
		native_site_worker_active = false
		start_next_native_site_job()
		completed.wake()
	})
}
