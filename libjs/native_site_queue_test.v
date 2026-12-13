module libjs

import os
import platform
import rand
import time

fn test_site_warmup_spools_large_collections_without_losing_late_sources() {
	directory := os.join_path(os.temp_dir(), 'vox-site-spooled-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	address := 'https://site-spooled.test/'
	options := NativeCodeCacheOptions{generated_code_identity: true}
	mut job := new_native_site_warmup_job(directory, address, '/usr/bin/clang', options)
	defer { job.close() }
	padding := '/*' + ' '.repeat(34 * 1024) + '*/'
	regular := padding + '1;'
	for i in 0 .. 128 {
		job.collect(NativeWarmupSource{code: regular, filename: address + '${i}.js'})
	}
	last := NativeWarmupSource{
		code: padding + 'function late(x){return x+2} late(40);'
		filename: address + 'last.js'
	}
	job.collect(last)
	job.collect(last)
	assert job.sources.records.len == 129
	assert job.sources.omitted == 0
	assert job.sources.total > native_site_retained_source_bytes
	assert job.sources.retained <= native_site_retained_source_bytes
	assert job.sources.records.last().source.code == ''
	spool := job.sources.directory.clone()
	assert os.is_dir(spool)
	assert job.submit(fn () {})!
	wait_for_native_site_jobs([job])
	assert job.source_storage == none && !os.exists(spool)
	assert native_site_cache_ready(directory, address, options)
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_native_code_cache_with_options(directory, '/usr/bin/false', options)!
	defer { vm.close_native_code() or { panic(err) } }
	mut script := Script.parse(last.code, vm.realm(), last.filename, unsafe { nil })!
	assert vm.run_with_limits(mut script, ExecutionLimits{})!.as_double() == 42
	stats := vm.native_code_cache_stats()
	assert stats.cache_hits == 2 && stats.cache_misses == 0 && stats.compiler_invocations == 0
}

fn test_site_warmup_retains_admitted_sources_when_one_source_is_omitted() {
	directory := os.join_path(os.temp_dir(), 'vox-site-partial-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	address := 'https://site-partial.test/'
	mut sources := NativeSiteSources{}
	before := NativeWarmupSource{code: '1;', filename: address + 'before.js'}
	after := NativeWarmupSource{code: '2;', filename: address + 'after.js'}
	sources.collect(before)
	sources.collect(NativeWarmupSource{code: ' '.repeat(native_site_retained_source_bytes + 1), filename: address + 'too-large.js'})
	sources.collect(after)
	assert sources.records.len == 2 && sources.omitted == 1
	if _ := compile_native_site_records(directory, address, '/usr/bin/clang',
		NativeCodeCacheOptions{}, sources.records, sources.omitted, sources.omission,
		NativeSiteCompileObserver{}) {
		assert false, 'Omitted sources must keep the visit partial'
	} else {
		assert err.msg().contains('1 omitted sources: individual source byte limit')
	}
	assert !native_site_cache_ready(directory, address, NativeCodeCacheOptions{})
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_native_code_cache(directory, '/usr/bin/false')!
	defer { vm.close_native_code() or { panic(err) } }
	for index, source in [before, after] {
		mut script := Script.parse(source.code, vm.realm(), source.filename, unsafe { nil })!
		assert vm.run_with_limits(mut script, ExecutionLimits{})!.as_double() == index + 1
	}
	assert vm.native_code_cache_stats().cache_hits == 2
}

fn test_waiting_site_warmups_run_in_order_and_allow_cancellation() {
	directory := os.join_path(os.temp_dir(), 'vox-site-waiting-' + rand.uuid_v4())
	os.mkdir_all(directory)!
	defer { os.rmdir_all(directory) or {} }
	address := 'https://site-queue.test/'
	options := NativeCodeCacheOptions{}
	mut first := new_native_site_warmup_job(directory, address + 'first', '/usr/bin/clang', options)
	mut second := new_native_site_warmup_job(directory, address + 'second', '/usr/bin/clang', options)
	mut cancelled := new_native_site_warmup_job(directory, address + 'cancelled', '/usr/bin/clang', options)
	defer { second.close() }
	first.collect(NativeWarmupSource{code: '1;', filename: address + 'one.js'})
	second.collect(NativeWarmupSource{code: '2;', filename: address + 'two.js'})
	cancelled.collect(NativeWarmupSource{
		code: ' '.repeat(native_site_retained_source_bytes)
		filename: address + 'padding.js'
	})
	cancelled.collect(NativeWarmupSource{code: '3;', filename: address + 'three.js'})
	spool := cancelled.sources.directory.clone()
	assert os.is_dir(spool)
	assert first.submit(fn () {})!
	assert cancelled.submit(fn () {})!
	assert second.submit(fn () {})!
	// Compiler completion can only advance the worker queue on this thread.
	assert native_site_worker_active && native_site_waiting.len == 2
	assert voidptr(native_site_waiting[0]) == voidptr(cancelled)
	assert second.progress()? == 0
	cancelled.close()
	assert !os.exists(spool)
	assert native_site_waiting.len == 1
	assert voidptr(native_site_waiting[0]) == voidptr(second)
	// The running visit still owns a worker lease after its document closes.
	first.close()
	wait_for_native_site_jobs([second])
	assert !native_site_worker_active && native_site_waiting.len == 0
	assert native_site_cache_ready(directory, address + 'first', options)
	assert native_site_cache_ready(directory, address + 'second', options)
	assert !native_site_cache_ready(directory, address + 'cancelled', options)
}

fn wait_for_native_site_jobs(jobs []&NativeSiteWarmupJob) {
	deadline := time.sys_mono_now() + 15 * time.second
	for jobs.any(!it.is_finished()) && time.sys_mono_now() < deadline {
		platform.pump_native_events(0.01)
	}
	assert jobs.all(it.is_finished())
}
