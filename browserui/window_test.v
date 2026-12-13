module browserui

fn test_window_geometry_and_detach_keep_windows_visible_on_the_selected_display() {
	screens := [Frame{ x: -1200, width: 1200, height: 900 }, Frame{ width: 1920, height: 1080 }]
	frame := visible_frame(Frame{ x: -1500, y: -40, width: 800, height: 600 }, screens, 1, 100, 100, false)
	assert frame.x == -1200 && frame.y == 0
	test_frame := visible_frame(Frame{ width: 800, height: 600 }, screens, 0, 100, 100, true)
	assert test_frame.x == -800 && test_frame.y == 300
	detached := detached_frame(10, 1050, 800, 600, screens)
	assert detached.x == 0 && detached.y == 480
	assert !Frame{ width: 99, height: 600 }.valid()
}

fn test_window_state_preserves_normal_geometry_through_zoom_and_fullscreen() {
	mut state := WindowState{ normal: Frame{ width: 800, height: 600 } }
	assert state.update(0, Frame{ width: 1200, height: 900 }, true, false)
	assert state.maximized && state.normal.width == 800
	assert state.update(1, Frame{ width: 1200, height: 900 }, true, false)
	assert state.transitioning
	assert !state.update(0, Frame{ width: 1920, height: 1080 }, false, false)
	assert state.update(2, Frame{ width: 1920, height: 1080 }, false, false)
	assert state.fullscreen && state.normal.width == 800
	assert !state.update(3, Frame{}, false, false)
	assert state.update(4, Frame{ width: 800, height: 600 }, false, false)
	assert !state.fullscreen
	assert state.update(0, Frame{}, false, true)
	assert state.normal.width == 800
}

fn test_titlebar_double_click_policy_uses_time_and_position() {
	mut clicks := WindowClicks{}
	assert !clicks.press(1_000_000_000, 200, 10)
	assert clicks.press(1_200_000_000, 202, 11)
	assert !clicks.press(1_300_000_000, 202, 11)
	assert !clicks.press(1_400_000_000, 250, 11)
	assert !clicks.press(2_000_000_000, 250, 11)
}

fn test_tab_handoff_transfers_the_restore_frame_and_fullscreen_destination() {
	normal := Frame{ x: 110, y: 90, width: 800, height: 600 }
	screen := Frame{ width: 1920, height: 1080 }
	mut state := WindowState{}
	assert state.update(1, normal, false, false)
	entering := state.tab_frame(screen, false)
	assert entering.fullscreen && entering.x == 110 && entering.width == 800
	assert state.update(2, screen, false, false)
	assert state.tab_frame(screen, true) == entering
	assert !state.update(3, screen, false, false)
	exiting := state.tab_frame(screen, true)
	assert !exiting.fullscreen && exiting.y == 90 && exiting.height == 600
	assert state.update(4, normal, false, false)
	assert state.tab_frame(normal, false) == exiting
}

fn test_fullscreen_handoff_orders_once_and_waits_for_the_native_transition() {
	mut handoff := TabWindowHandoff{}
	assert handoff.next(true, true, false, false, 1) == .enter_fullscreen
	assert handoff.pending()
	assert handoff.next(true, true, false, false, 2) == .wait
	assert handoff.next(true, true, true, true, 3) == .wait
	assert handoff.next(true, true, true, false, 4) == .shown
	assert !handoff.pending()
	// The replaced process must leave fullscreen before hiding its host.
	assert handoff.next(false, true, true, false, 5) == .exit_fullscreen
	assert handoff.next(false, true, false, true, 6) == .wait
	assert handoff.next(false, true, false, false, 7) == .hide
	assert handoff.next(true, false, false, false, 8) == .show
	assert !handoff.pending()
}

fn test_fullscreen_handoff_handles_reselection_and_a_declined_toggle() {
	mut handoff := TabWindowHandoff{}
	assert handoff.next(true, true, false, false, 1) == .enter_fullscreen
	assert handoff.next(false, true, false, true, 2) == .wait
	assert handoff.next(false, true, true, false, 3) == .exit_fullscreen
	assert handoff.next(true, false, false, false, 4) == .show
	assert !handoff.pending()
	assert handoff.next(true, true, true, false, 5) == .show
	assert handoff.next(true, true, false, false, 6) == .enter_fullscreen
	assert handoff.next(true, true, false, false, 4_000_000_000) == .shown
	assert !handoff.pending()
}
