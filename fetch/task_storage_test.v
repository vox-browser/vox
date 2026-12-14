module fetch

struct TaskStorageDestination {
mut:
	canceled []u64
}

fn (_ &TaskStorageDestination) fetch_request_client_queue_fetch_task(_ fn ()) u64 {
	return 0
}

fn (_ &TaskStorageDestination) fetch_request_client_deferred_invoke(_ fn ()) {}

fn (destination &TaskStorageDestination) fetch_request_client_cancel_fetch_task(id u64) {
	mut receiver := unsafe { &TaskStorageDestination(destination) }
	receiver.canceled << id
}

fn test_fetch_task_replacement_completion_and_stop_preserve_event_order() {
	for overflow in [false, true] {
		destination := &TaskStorageDestination{}
		mut params := FetchParams.create(Request.create(), FetchTimingInfo.create())
		params.task_destination_provider = destination
		mut controller := params.controller
		controller.fetch_task_queued(0, 0)
		controller.fetch_task_queued(1, 11)
		controller.fetch_task_queued(1, 12)
		controller.fetch_task_complete(42)
		assert controller.ongoing_task_count() == 2
		assert controller.inline_task_count_ == if retain_fetch_task_map { 0 } else { 2 }
		controller.fetch_task_complete(0)
		controller.fetch_task_complete(0)
		assert controller.ongoing_task_count() == 1
		controller.fetch_task_queued(2, 22)
		if overflow {
			controller.fetch_task_queued(3, 33)
			assert controller.ongoing_fetch_tasks_.len == 3
			controller.fetch_task_complete(2)
			controller.fetch_task_queued(3, 34)
		}
		controller.stop_fetch()
		assert controller.ongoing_task_count() == 0
		assert destination.canceled == if overflow { [u64(12), 34] } else { [u64(12), 22] }
	}
}

fn test_fetch_task_queue_returns_to_inline_storage_after_draining() {
	mut controller := FetchController.create()
	for i in 0 .. 8 {
		controller.fetch_task_queued(u64(i), u64(i + 1))
	}
	for i in 0 .. 8 {
		controller.fetch_task_complete(u64(7 - i))
		assert controller.ongoing_task_count() == 7 - i
	}
	controller.fetch_task_queued(8, 0)
	assert controller.inline_task_count_ == if retain_fetch_task_map { 0 } else { 1 }
	controller.fetch_task_complete(8)
	assert controller.ongoing_task_count() == 0
}
