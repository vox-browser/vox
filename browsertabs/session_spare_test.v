module browsertabs

import os
import time

fn wait_for_spare_exit(pid int) bool {
	for _ in 0 .. 200 {
		if C.vox_tabs_reap(i32(pid)) != 0 { return true }
		time.sleep(10 * time.millisecond)
	}
	return false
}

fn test_spare_stays_out_of_the_strip_and_is_shown_at_once_when_adopted() {
	mut session := create(Frame{ width: 800, height: 600 })!
	defer { session.leave() or {} }
	assert !session.has_spare()
	assert session.open_spare('/bin/sleep', ['30'])!
	pid := session.state.spare.pid
	defer {
		C.vox_tabs_terminate(i32(pid))
		C.waitpid(i32(pid), unsafe { nil }, 0)
	}
	// One spare per group.
	assert !session.open_spare('/bin/sleep', ['30'])!
	assert session.state.tabs.len == 1
	assert session.has_spare()
	assert !session.is_spare()
	spare_id := session.state.spare.id.clone()
	assert spare_id != session.id
	assert pid != os.getpid()
	// The spare joins as itself and publishes its first frame without
	// selecting or entering the strip.
	mut spare := &Session{ folder: session.folder, id: spare_id }
	spare.poll('New Tab', '', '', true)!
	assert spare.is_spare()
	assert spare.index() < 0
	assert !spare.visible()
	assert spare.state.spare.ready
	assert spare.state.tabs.len == 1
	assert spare.state.selected == session.id
	// The ready spare is selected in the same update that adds it.
	assert session.adopt_spare(Frame{ x: 5, width: 900, height: 700, fullscreen: true })!
	assert !session.has_spare()
	assert session.state.tabs.len == 2
	assert session.state.tabs[1].id == spare_id
	assert session.state.selected == spare_id
	assert !session.state.tabs[1].activate
	assert session.state.frame.x == 5
	spare.poll('New Tab', '', '', true)!
	assert !spare.is_spare()
	assert spare.visible()
	assert spare.state.frame.fullscreen && spare.state.frame.width == 900
	assert !session.adopt_spare(Frame{})!
}

fn test_starting_spare_is_selected_when_ready_and_dead_spares_are_dropped() {
	mut session := create(Frame{ width: 800, height: 600 })!
	defer { session.leave() or {} }
	assert session.open_spare('/bin/sleep', ['30'])!
	pid := session.state.spare.pid
	defer {
		C.vox_tabs_terminate(i32(pid))
		C.waitpid(i32(pid), unsafe { nil }, 0)
	}
	spare_id := session.state.spare.id.clone()
	assert session.adopt_spare(Frame{})!
	assert session.state.selected == session.id
	assert session.state.tabs[1].activate
	mut spare := &Session{ folder: session.folder, id: spare_id }
	spare.poll('New Tab', '', '', true)!
	assert spare.visible()

	assert session.open_spare('/bin/sleep', ['30'])!
	second := session.state.spare.pid
	C.vox_tabs_terminate(i32(second))
	assert wait_for_spare_exit(second)
	session.poll('Page', 'https://example.test', '', true)!
	assert !session.has_spare()
	assert !session.adopt_spare(Frame{})!
}

fn test_spare_ends_with_the_group() {
	mut session := create(Frame{ width: 800, height: 600 })!
	folder := session.folder
	assert session.open_spare('/bin/sleep', ['30'])!
	pid := session.state.spare.pid
	session.leave()!
	assert wait_for_spare_exit(pid)
	assert !os.exists(folder)
}
