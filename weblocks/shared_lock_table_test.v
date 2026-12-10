module weblocks

import dom
import platform
import storageapi
import url as liburl

fn shared_lock_environment(client string, origin string, agent_id u64) &LockEnvironment {
	return &LockEnvironment{
		client_id:           client
		storage_environment: storageapi.StorageEnvironment{
			origin: (liburl.parse(origin) or { panic('invalid test origin') }).origin()
		}
		agent_id:            agent_id
	}
}

fn shared_lock_manager(client string, origin string) &LockManager {
	return obtain_lock_manager(shared_lock_environment(client, origin, 0))
}

fn shared_hold(_ ?&Lock) LockCallbackResult {
	return pending_callback_result()
}

fn shared_finish(granted_lock ?&Lock) LockCallbackResult {
	assert granted_lock != none
	return fulfilled_callback_result('done')
}

fn shared_unavailable(granted_lock ?&Lock) LockCallbackResult {
	assert granted_lock == none
	return fulfilled_callback_result('unavailable')
}

fn test_shared_managers_arbitrate_same_origin_and_snapshot_other_clients() {
	mut page := shared_lock_manager('page', 'https://shared-locks.test')
	mut worker := shared_lock_manager('worker', 'https://shared-locks.test')
	defer {
		page.terminate_remaining_locks_and_requests()
		worker.terminate_remaining_locks_and_requests()
	}
	first := page.request_with_defaults('resource', shared_hold)
	page.run_until_idle()
	second := worker.request_with_defaults('resource', shared_finish)
	worker.run_until_idle()
	assert second.callback_invocations() == 0
	query := worker.query()
	worker.run_until_idle()
	snapshot := query.snapshot()
	assert snapshot.held.len == 1
	assert snapshot.held[0].client_id == 'page'
	assert snapshot.pending.len == 1
	assert snapshot.pending[0].client_id == 'worker'
	assert page.settle_callback_result(first, fulfilled_callback_result('released'))
	page.run_until_idle()
	// A grant on the page never invokes the worker's callback on this thread.
	assert second.callback_invocations() == 0
	assert worker.has_queued_tasks()
	worker.run_until_idle()
	assert second.state() == .fulfilled
	assert second.value() == 'done'
	// query() snapshots remain stable after the shared entries are removed.
	assert snapshot.held[0].client_id == 'page'
	assert snapshot.pending[0].client_id == 'worker'
}

fn test_shared_lock_queue_keeps_exclusive_waiters_ahead_of_later_readers() {
	mut first := shared_lock_manager('first', 'https://fifo-locks.test')
	mut second := shared_lock_manager('second', 'https://fifo-locks.test')
	mut third := shared_lock_manager('third', 'https://fifo-locks.test')
	defer {
		first.terminate_remaining_locks_and_requests()
		second.terminate_remaining_locks_and_requests()
		third.terminate_remaining_locks_and_requests()
	}
	reader := first.request('resource', LockOptions{ mode: .shared }, shared_hold)
	first.run_until_idle()
	writer := second.request_with_defaults('resource', shared_hold)
	second.run_until_idle()
	later_reader := third.request('resource', LockOptions{ mode: .shared }, shared_finish)
	third.run_until_idle()
	probe := third.request('resource', LockOptions{ mode: .shared, if_available: true }, shared_unavailable)
	third.run_until_idle()
	assert probe.value() == 'unavailable'
	assert writer.callback_invocations() == 0
	assert later_reader.callback_invocations() == 0
	assert first.settle_callback_result(reader, fulfilled_callback_result('released'))
	first.run_until_idle()
	third.run_until_idle()
	assert later_reader.callback_invocations() == 0
	second.run_until_idle()
	assert writer.callback_invocations() == 1
	assert second.settle_callback_result(writer, fulfilled_callback_result('released'))
	second.run_until_idle()
	third.run_until_idle()
	assert later_reader.state() == .fulfilled
}

fn test_shared_locks_partition_storage_origins_and_reject_opaque_origins() {
	mut first := shared_lock_manager('https', 'https://partition-locks.test')
	mut second := shared_lock_manager('http', 'http://partition-locks.test')
	mut third := shared_lock_manager('port', 'https://partition-locks.test:8443')
	mut opaque := shared_lock_manager('opaque', 'data:text/plain,opaque')
	defer {
		first.terminate_remaining_locks_and_requests()
		second.terminate_remaining_locks_and_requests()
		third.terminate_remaining_locks_and_requests()
		opaque.terminate_remaining_locks_and_requests()
	}
	first.request_with_defaults('resource', shared_hold)
	first.run_until_idle()
	mut isolated_managers := [second, third]
	for mut manager in isolated_managers {
		request := manager.request_with_defaults('resource', shared_finish)
		manager.run_until_idle()
		assert request.state() == .fulfilled
		query := manager.query()
		manager.run_until_idle()
		assert query.snapshot().held.len == 0
	}
	request := opaque.request_with_defaults('resource', shared_finish)
	assert request.state() == .rejected
	assert request.reason().starts_with('SecurityError:')
	query := opaque.query()
	assert query.state() == .rejected
	assert query.reason().starts_with('SecurityError:')
}

fn test_shared_lock_stealing_notifies_only_the_owning_manager() {
	mut owner := shared_lock_manager('owner', 'https://steal-locks.test')
	mut thief := shared_lock_manager('thief', 'https://steal-locks.test')
	defer {
		owner.terminate_remaining_locks_and_requests()
		thief.terminate_remaining_locks_and_requests()
	}
	old := owner.request_with_defaults('resource', shared_hold)
	owner.run_until_idle()
	replacement := thief.request('resource', LockOptions{ steal: true }, shared_finish)
	thief.run_until_idle()
	assert replacement.state() == .fulfilled
	// The thief updates plain table data, not another agent's promise.
	assert old.state() == .pending
	owner.run_until_idle()
	assert old.state() == .rejected
	assert old.reason() == 'AbortError: Lock was stolen'
}

fn test_a_grant_then_steal_keeps_the_already_queued_callback() {
	mut owner := shared_lock_manager('owner', 'https://grant-then-steal.test')
	mut thief := shared_lock_manager('thief', 'https://grant-then-steal.test')
	defer {
		owner.terminate_remaining_locks_and_requests()
		thief.terminate_remaining_locks_and_requests()
	}
	old := owner.request_with_defaults('resource', shared_hold)
	assert owner.run_next_task() // The table grants, before the owner handles its notice.
	replacement := thief.request('resource', LockOptions{ steal: true }, shared_finish)
	thief.run_until_idle()
	assert replacement.state() == .fulfilled
	assert old.callback_invocations() == 0
	// Upstream processes Grant then Steal in notice order. The callback already
	// queued by Grant still runs, while the released promise stays rejected.
	owner.run_until_idle()
	assert old.callback_invocations() == 1
	assert old.state() == .rejected
	assert old.reason() == 'AbortError: Lock was stolen'
	assert owner.held_lock_set().len == 0
	query := owner.query()
	owner.run_until_idle()
	assert query.snapshot().held.len == 0
	assert query.snapshot().pending.len == 0
}

fn test_aborting_a_shared_pending_request_does_not_hold_up_other_agents() {
	mut owner := shared_lock_manager('owner', 'https://abort-locks.test')
	mut waiter := shared_lock_manager('waiter', 'https://abort-locks.test')
	defer {
		owner.terminate_remaining_locks_and_requests()
		waiter.terminate_remaining_locks_and_requests()
	}
	held := owner.request_with_defaults('resource', shared_hold)
	owner.run_until_idle()
	mut signal := dom.AbortSignal.new()
	cancelled := waiter.request('resource', LockOptions{ signal: signal }, shared_finish)
	waiter.run_until_idle()
	signal.signal_abort(dom.js_string('cancelled'))
	waiter.run_until_idle()
	assert cancelled.state() == .rejected
	assert cancelled.callback_invocations() == 0
	assert owner.pending_lock_count('resource') == 0
	assert owner.settle_callback_result(held, fulfilled_callback_result('released'))
	owner.run_until_idle()
	next := waiter.request_with_defaults('resource', shared_finish)
	waiter.run_until_idle()
	assert next.state() == .fulfilled
}

fn test_abort_after_a_table_grant_never_invokes_the_callback() {
	mut manager := shared_lock_manager('owner', 'https://abort-grant-locks.test')
	defer { manager.terminate_remaining_locks_and_requests() }
	mut signal := dom.AbortSignal.new()
	request := manager.request('resource', LockOptions{ signal: signal }, shared_finish)
	assert manager.run_next_task() // Submit the request and queue a grant notice.
	signal.signal_abort(dom.js_string('cancelled before callback'))
	manager.run_until_idle()
	assert request.state() == .rejected
	assert request.callback_invocations() == 0
	assert manager.held_lock_set().len == 0
}

fn test_terminating_an_agent_removes_all_its_clients_before_granting_waiters() {
	agent_id := create_lock_agent()
	mut first := obtain_lock_manager(shared_lock_environment('first', 'https://terminate-locks.test', agent_id))
	mut dying_waiter := obtain_lock_manager(shared_lock_environment('dying', 'https://terminate-locks.test', agent_id))
	mut survivor := shared_lock_manager('survivor', 'https://terminate-locks.test')
	defer { survivor.terminate_remaining_locks_and_requests() }
	first.request_with_defaults('resource', shared_hold)
	first.run_until_idle()
	dying := dying_waiter.request_with_defaults('resource', shared_finish)
	dying_waiter.run_until_idle()
	live := survivor.request_with_defaults('resource', shared_finish)
	survivor.run_until_idle()
	terminate_lock_agent(agent_id)
	survivor.run_until_idle()
	assert live.state() == .fulfilled
	dying_waiter.run_until_idle()
	first.run_until_idle()
	assert dying.callback_invocations() == 0
	// An already terminated worker cannot register new environments for its id.
	mut ended := obtain_lock_manager(shared_lock_environment('ended', 'https://terminate-locks.test', agent_id))
	late := ended.request_with_defaults('resource', shared_finish)
	ended.run_until_idle()
	assert late.callback_invocations() == 0
}

fn departed_lock_worker() u64 {
	scratch := platform.begin_thread_scratch('Web Locks departed worker')
	// Deliberately allocate the key, resource and client strings in this arena.
	origin := ['https://departed', '-locks.test'].join('')
	client := ['departed', 'worker'].join('-')
	name := ['shared', 'resource'].join('-')
	mut manager := shared_lock_manager(client, origin)
	held := manager.request_with_defaults(name, shared_hold)
	manager.run_until_idle()
	assert held.callback_invocations() == 1
	agent_id := manager.agent_id()
	scratch.finish()
	return agent_id
}

fn test_shared_lock_records_outlive_the_creating_worker_arena() {
	worker := spawn departed_lock_worker()
	agent_id := worker.wait()
	mut manager := shared_lock_manager('survivor', 'https://departed-locks.test')
	defer {
		terminate_lock_agent(agent_id)
		manager.terminate_remaining_locks_and_requests()
	}
	query := manager.query()
	manager.run_until_idle()
	snapshot := query.snapshot()
	assert snapshot.held.len == 1
	assert snapshot.held[0].name == 'shared-resource'
	assert snapshot.held[0].client_id == 'departed-worker'
	waiter := manager.request_with_defaults('shared-resource', shared_finish)
	manager.run_until_idle()
	assert waiter.callback_invocations() == 0
	// No reference to a LockManager, promise, callback or worker string is read.
	terminate_lock_agent(agent_id)
	manager.run_until_idle()
	assert waiter.state() == .fulfilled
	assert snapshot.held[0].client_id == 'departed-worker'
}

fn test_storage_keys_keep_typed_hosts_and_ignore_document_domain() {
	domain_origin := liburl.Origin.tuple('https', liburl.Host.from_string('127.0.0.1'), none, none)
	ip_origin := (liburl.parse('https://127.0.0.1') or { panic('invalid test origin') }).origin()
	assert domain_origin.serialize() == ip_origin.serialize()
	assert !domain_origin.is_same_origin(ip_origin)
	mut domain := obtain_lock_manager(&LockEnvironment{
		client_id:           'domain'
		storage_environment: storageapi.StorageEnvironment{ origin: domain_origin }
	})
	mut ip := obtain_lock_manager(&LockEnvironment{
		client_id:           'ip'
		storage_environment: storageapi.StorageEnvironment{ origin: ip_origin }
	})
	mut relaxed := obtain_lock_manager(&LockEnvironment{
		client_id:           'relaxed'
		storage_environment: storageapi.StorageEnvironment{
			origin: liburl.Origin.tuple('https', liburl.Host.from_string('127.0.0.1'), none, 'other.test')
		}
	})
	defer {
		domain.terminate_remaining_locks_and_requests()
		ip.terminate_remaining_locks_and_requests()
		relaxed.terminate_remaining_locks_and_requests()
	}
	domain.request_with_defaults('resource', shared_hold)
	domain.run_until_idle()
	ip_request := ip.request_with_defaults('resource', shared_finish)
	ip.run_until_idle()
	assert ip_request.state() == .fulfilled
	relaxed_request := relaxed.request('resource', LockOptions{ if_available: true }, shared_unavailable)
	relaxed.run_until_idle()
	assert relaxed_request.value() == 'unavailable'
}

fn test_environment_without_a_storage_owner_rejects_lock_operations() {
	mut manager := obtain_lock_manager(&LockEnvironment{ client_id: 'no-storage-environment' })
	defer { manager.terminate_remaining_locks_and_requests() }
	assert manager.request_with_defaults('resource', shared_finish).reason().starts_with('SecurityError:')
	assert manager.query().reason().starts_with('SecurityError:')
}

fn test_termination_removes_abort_steps_before_or_after_a_grant() {
	for tasks_before_termination in 0 .. 3 {
		mut manager := shared_lock_manager('terminated-client', 'https://terminated-signals.test')
		mut signal := dom.AbortSignal.new()
		request := manager.request('resource', LockOptions{ signal: signal }, shared_finish)
		for _ in 0 .. tasks_before_termination {
			assert manager.run_next_task()
		}
		manager.terminate_remaining_locks_and_requests()
		signal.signal_abort(dom.js_string('after termination'))
		assert !manager.has_queued_tasks()
		assert request.callback_invocations() == 0
	}
}

fn competing_lock_worker(ready chan bool, advance chan bool, completed chan bool, hold bool) {
	mut manager := shared_lock_manager(if hold { 'holder' } else { 'waiter' }, 'https://threads-locks.test')
	defer { manager.terminate_remaining_locks_and_requests() }
	request := manager.request_with_defaults('resource', if hold {
		shared_hold
	} else {
		shared_finish
	})
	manager.run_until_idle()
	ready <- (request.callback_invocations() == 1)
	_ = <-advance
	if hold {
		assert manager.settle_callback_result(request, fulfilled_callback_result('released'))
	}
	manager.run_until_idle()
	completed <- (request.state() == .fulfilled)
}

fn test_two_live_worker_threads_use_one_storage_key_queue() {
	ready := chan bool{cap: 1}
	first_advance := chan bool{cap: 1}
	second_advance := chan bool{cap: 1}
	completed := chan bool{cap: 1}
	first := spawn competing_lock_worker(ready, first_advance, completed, true)
	first_acquired := <-ready
	assert first_acquired
	second := spawn competing_lock_worker(ready, second_advance, completed, false)
	second_acquired := <-ready
	assert !second_acquired
	first_advance <- true
	first_completed := <-completed
	assert first_completed
	second_advance <- true
	second_completed := <-completed
	assert second_completed
	first.wait()
	second.wait()
}
