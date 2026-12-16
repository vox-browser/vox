module platform

import time

@[heap]
struct DeadlineResults {
mut:
	order []int
}

fn test_task_deadlines_keep_earliest_wakeup_and_release_each_owner() {
	$if macos {
		observed := &DeadlineResults{}
		mut timers := []&Timer{}
		for index, delay in [30000, 12, 4, 12, 2] {
			mut timer := Timer.create_single_shot(delay, fn [index, observed] () {
				mut results := unsafe { &DeadlineResults(observed) }
				results.order << index
			})
			timer.enable_task_deadline_queue()
			timer.start()
			timers << timer
		}
		if !separate_task_clocks {
			assert task_deadlines.pending.len == 5
			assert task_deadlines.wakeup.is_active()
			assert timers[0].native_timer_ == unsafe { nil }
		}
		timers[4].stop()
		timers[1].restart_with_interval(30000)
		timers[0].restart_with_interval(24)
		timers[1].stop()
		assert observed.order.len == 0
		end := time.sys_mono_now() + time.second
		for observed.order.len < 3 && time.sys_mono_now() < end { pump_native_events(0.04) }
		assert observed.order == [2, 3, 0]
		for timer in timers {
			assert !timer.is_active()
			assert !timer.has_activity_root()
		}
		if !separate_task_clocks {
			assert task_deadlines.pending.len == 0
			assert !task_deadlines.wakeup.is_active()
		}
	}
}

fn test_manually_fired_task_deadline_cannot_fire_twice() {
	$if macos {
		observed := &DeadlineResults{}
		mut timer := Timer.create_single_shot(10, fn [observed] () {
			mut results := unsafe { &DeadlineResults(observed) }
			results.order << 1
		})
		timer.enable_task_deadline_queue()
		timer.start()
		timer.fire()
		pump_native_events(0.03)
		assert observed.order == [1]
		assert !timer.has_activity_root()
		assert timer.task_deadline_ns_ == 0
	}
}

fn test_shared_task_clock_removes_cancelled_deadlines_during_delivery() {
	$if macos {
		observed := &DeadlineResults{}
		mut later := Timer.create_single_shot(10, fn [observed] () {
			mut results := unsafe { &DeadlineResults(observed) }
			results.order << 2
		})
		mut first := Timer.create_single_shot(5, fn [later, observed] () {
			mut pending := unsafe { &Timer(later) }
			pending.stop()
			mut results := unsafe { &DeadlineResults(observed) }
			results.order << 1
		})
		first.enable_task_deadline_queue()
		later.enable_task_deadline_queue()
		first.start()
		later.start()
		time.sleep(20 * time.millisecond)
		pump_native_events(0.04)
		assert observed.order == [1]
		assert !later.has_activity_root()
		assert !first.has_activity_root()
	}
}
