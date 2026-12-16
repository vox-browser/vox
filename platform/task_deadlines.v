@[has_globals]
module platform

import os
import time

const separate_task_clocks = os.getenv('VOX_SEPARATE_TASK_CLOCKS') == '1'
const task_clock_diagnostics = os.getenv('VOX_TASK_CLOCK_DIAGNOSTICS') == '1'

@[heap]
struct TaskDeadlineQueue {
mut:
	// Descending order lets delivery pop the oldest deadline without moving
	// the rest. The timers themselves retain their usual activity roots.
	pending []&Timer
	wakeup &Timer @[required]
	delivering bool
}

__global task_deadlines &TaskDeadlineQueue

// Only for one-shot completions which enqueue tasks. Author callbacks still
// run on separate event-loop turns, after the native wakeup returns.
pub fn (mut timer Timer) enable_task_deadline_queue() {
	timer.queues_task_ = true
}

fn (mut timer Timer) schedule_task_deadline(delay int) bool {
	$if !macos { return false }
	if !timer.queues_task_ || !timer.single_shot_ || delay <= 0 || delay > max_i32
		|| separate_task_clocks || !is_main_thread() { return false }
	persistent := enter_persistent()
	defer { leave_persistent(persistent) }
	if task_deadlines == unsafe { nil } {
		task_deadlines = &TaskDeadlineQueue{
			wakeup: Timer.create_single_shot(0, deliver_task_deadlines)
		}
	}
	mut queue := task_deadlines
	timer.task_deadline_ns_ = time.sys_mono_now() + i64(delay) * time.millisecond
	mut lo := 0
	mut hi := queue.pending.len
	for lo < hi {
		mid := lo + (hi - lo) / 2
		if queue.pending[mid].task_deadline_ns_ > timer.task_deadline_ns_ {
			lo = mid + 1
		} else {
			hi = mid
		}
	}
	queue.pending.insert(lo, &timer)
	if lo == queue.pending.len - 1 { queue.arm() }
	return true
}

fn (mut queue TaskDeadlineQueue) arm() {
	if queue.delivering { return }
	if queue.pending.len == 0 {
		queue.wakeup.stop()
		return
	}
	remaining := queue.pending.last().task_deadline_ns_ - time.sys_mono_now()
	// Round up. Recheck monotonic time on delivery even for native clocks
	// that woke early, without ever making a timeout eligible early.
	delay := if remaining <= 0 { 0 } else { int((remaining + time.millisecond - 1) / time.millisecond) }
	queue.wakeup.restart_with_interval(delay)
}

fn (mut timer Timer) cancel_task_deadline() {
	mut queue := task_deadlines
	for index in 0 .. queue.pending.len {
		if voidptr(queue.pending[index]) != voidptr(&timer) { continue }
		queue.pending.delete(index)
		timer.task_deadline_ns_ = 0
		if index == queue.pending.len { queue.arm() }
		return
	}
}

fn deliver_task_deadlines() {
	mut queue := task_deadlines
	queue.delivering = true
	cutoff := time.sys_mono_now()
	mut count := 0
	for queue.pending.len > 0 && queue.pending.last().task_deadline_ns_ <= cutoff {
		mut timer := queue.pending.last()
		// delete clears the pointer in the process-lifetime backing array.
		queue.pending.delete(queue.pending.len - 1)
		timer.task_deadline_ns_ = 0
		timer.fire()
		count++
	}
	queue.delivering = false
	queue.arm()
	if task_clock_diagnostics { eprintln('Vox task clock: delivered=${count}') }
}
