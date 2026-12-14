module html

@[heap]
struct TimerTurnLog {
mut:
	events []string
}

fn test_timer_wakeup_preserves_checkpoints_and_source_order() {
	mut loop := EventLoop.create(.window)
	mut log := &TimerTurnLog{}
	queue_a_task(.timer_task, loop, none, fn [mut log, mut loop] () {
		log.events << 'first'
		loop.enqueue_microtask(Task.create(.microtask, none, fn [mut log] () {
			log.events << 'checkpoint'
		}))
	})
	queue_a_task(.timer_task, loop, none, fn [mut log] () { log.events << 'second' })
	queue_a_task(.networking, loop, none, fn [mut log] () { log.events << 'network' })
	queue_a_task(.timer_task, loop, none, fn [mut log] () { log.events << 'last' })
	loop.process_timer_turns()
	if separate_timer_turns { loop.process_timer_turns() }
	assert log.events == ['first', 'checkpoint', 'second']
	assert loop.task_generation() == 2
	assert loop.scheduled
	loop.process_timer_turns()
	assert log.events.last() == 'network'
	loop.process_timer_turns()
	assert log.events.last() == 'last'
	assert loop.task_queue().is_empty()
}

fn test_timer_wakeup_bounds_and_step_one_barrier() {
	mut loop := EventLoop.create(.window)
	queue_a_task(.timer_task, loop, none, fn [mut loop] () {
		loop.run_upon_reaching_step_1(fn () {})
	})
	for _ in 0 .. 12 {
		queue_a_task(.timer_task, loop, none, fn () {})
	}
	loop.process_timer_turns()
	assert loop.task_generation() == 1
	assert loop.scheduled
	loop.process()
	assert loop.task_generation() == 2
	loop.process_timer_turns()
	assert loop.task_generation() <= 2 + max_shared_turns
	assert loop.scheduled
	clock := loop.system_event_loop_timer_ or { panic('missing clock') }
	assert clock.is_active()
	for loop.task_queue().has_runnable_tasks() { loop.process() }
}

fn test_expired_timer_turn_deadline_rearms_the_native_clock() {
	mut loop := EventLoop.create(.window)
	for _ in 0 .. 2 {
		queue_a_task(.timer_task, loop, none, fn () {})
	}
	assert !loop.process_turn(1, .timer_task)
	assert loop.task_generation() == 1
	assert loop.scheduled
	clock := loop.system_event_loop_timer_ or { panic('missing clock') }
	assert clock.is_active()
	loop.process()
	assert loop.task_queue().is_empty()
}

fn test_network_turns_preserve_checkpoint_and_stop_at_rendering() {
	mut loop := EventLoop.create(.window)
	mut log := &TimerTurnLog{}
	queue_a_task(.networking, loop, none, fn [mut log, mut loop] () {
		log.events << 'first'
		loop.enqueue_microtask(Task.create(.microtask, none, fn [mut log] () {
			log.events << 'checkpoint'
		}))
	})
	queue_a_task(.networking, loop, none, fn [mut log] () { log.events << 'second' })
	queue_a_task(.rendering, loop, none, fn [mut log] () { log.events << 'render' })
	queue_a_task(.networking, loop, none, fn [mut log] () { log.events << 'last' })
	loop.process_timer_turns()
	if separate_network_turns { loop.process_timer_turns() }
	assert log.events == ['first', 'checkpoint', 'second']
	assert loop.task_generation() == 2
	assert loop.scheduled
	loop.process_timer_turns()
	assert log.events.last() == 'render'
	loop.process_timer_turns()
	assert log.events.last() == 'last'
	assert loop.task_queue().is_empty()
}

fn test_network_turns_yield_at_deadline_step_one_and_turn_limit() {
	mut loop := EventLoop.create(.window)
	queue_a_task(.networking, loop, none, fn [mut loop] () {
		loop.run_upon_reaching_step_1(fn () {})
	})
	for _ in 0 .. 12 {
		queue_a_task(.networking, loop, none, fn () {})
	}
	loop.process_timer_turns()
	assert loop.task_generation() == 1
	assert loop.scheduled
	loop.process()
	assert loop.task_generation() == 2
	assert !loop.process_turn(1, .networking)
	assert loop.task_generation() == 3
	loop.process_timer_turns()
	assert loop.task_generation() <= 3 + max_shared_turns
	assert loop.scheduled
	clock := loop.system_event_loop_timer_ or { panic('missing clock') }
	assert clock.is_active()
	for loop.task_queue().has_runnable_tasks() { loop.process() }
}
