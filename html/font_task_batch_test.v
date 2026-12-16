module html

fn test_font_tasks_keep_separate_turns_and_stop_at_other_work() {
	mut loop := EventLoop.create(.window)
	for _ in 0 .. 3 {
		queue_a_task(.font_loading, loop, none, fn () {})
	}
	queue_a_task(.timer_task, loop, none, fn () {})
	queue_a_task(.font_loading, loop, none, fn () {})
	loop.process_timer_turns()
	assert loop.task_generation() == 3
	assert loop.task_queue().tasks.len == 2
	assert loop.scheduled
	loop.process_timer_turns()
	assert loop.task_generation() == 4
	loop.process_timer_turns()
	assert loop.task_queue().is_empty()
}

fn test_font_task_burst_is_bounded_and_manual_process_still_steps_once() {
	mut loop := EventLoop.create(.window)
	for _ in 0 .. 20 {
		queue_a_task(.font_loading, loop, none, fn () {})
	}
	loop.process()
	assert loop.task_generation() == 1
	loop.process_timer_turns()
	assert loop.task_generation() <= 17
	assert loop.scheduled
	for loop.task_queue().has_runnable_tasks() {
		loop.process()
	}
}
