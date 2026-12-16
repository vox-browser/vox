module html

@[heap]
struct MessageTurnLog {
mut:
	events []string
}

fn test_message_wakeup_keeps_microtask_boundary_and_fifo_order() {
	mut loop := EventLoop.create(.window)
	mut log := &MessageTurnLog{}
	queue_a_task(.posted_message, loop, none, fn [mut log, mut loop] () {
		log.events << 'first'
		loop.enqueue_microtask(Task.create(.microtask, none, fn [mut log] () {
			log.events << 'checkpoint'
		}))
	})
	queue_a_task(.posted_message, loop, none, fn [mut log] () { log.events << 'second' })
	queue_a_task(.networking, loop, none, fn [mut log] () { log.events << 'network' })
	queue_a_task(.posted_message, loop, none, fn [mut log] () { log.events << 'last' })
	loop.process_timer_turns()
	if separate_message_wakeups { loop.process_timer_turns() }
	assert log.events == ['first', 'checkpoint', 'second']
	assert loop.task_generation() == 2
	assert loop.scheduled
	loop.process_timer_turns()
	assert log.events.last() == 'network'
	loop.process_timer_turns()
	assert log.events.last() == 'last'
	assert loop.task_queue().is_empty()
}

fn test_message_wakeup_is_bounded_and_respects_step_one_work() {
	mut loop := EventLoop.create(.window)
	for _ in 0 .. 10 {
		queue_a_task(.posted_message, loop, none, fn () {})
	}
	loop.process()
	assert loop.task_generation() == 1
	loop.process_timer_turns()
	assert loop.task_generation() <= 5
	assert loop.scheduled
	loop.run_upon_reaching_step_1(fn () {})
	before := loop.task_generation()
	loop.process_timer_turns()
	assert loop.task_generation() == before + 1
	for loop.task_queue().has_runnable_tasks() { loop.process() }
}
