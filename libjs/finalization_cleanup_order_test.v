module libjs

@[heap]
struct CleanupOrderLog { mut: values []int }
@[heap]
struct OrderedCleanupRegistry {
	id int
	log &CleanupOrderLog
	retry bool
mut:
	attempts int
}
fn (registry &OrderedCleanupRegistry) has_empty_cells() bool { return registry.retry && registry.attempts == 1 }
fn (mut registry OrderedCleanupRegistry) cleanup(mut vm VM) ! {
	mut log := unsafe { registry.log }
	log.values << registry.id
	registry.attempts++
	if registry.retry && registry.attempts == 1 { return error('retry cleanup') }
}
fn test_finalization_cleanup_jobs_are_fifo_and_retries_join_the_tail() {
	mut vm := VM.create()
	mut log := &CleanupOrderLog{}
	mut first := &OrderedCleanupRegistry{id:1,log:log,retry:true}
	mut second := &OrderedCleanupRegistry{id:2,log:log}
	mut third := &OrderedCleanupRegistry{id:3,log:log}
	vm.enqueue_finalization_registry_cleanup_job(mut first)
	vm.enqueue_finalization_registry_cleanup_job(mut second)
	vm.enqueue_finalization_registry_cleanup_job(mut third)
	vm.run_queued_finalization_registry_cleanup_jobs()
	assert log.values == [1,2,3,1]
	assert vm.finalization_registry_cleanup_job_count() == 0
	assert !vm.heap_roots().contains(finalization_registry_identity(first))
}
