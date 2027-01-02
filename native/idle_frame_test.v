module main

fn test_idle_frames_repeat_only_while_every_input_is_unchanged() {
	mut state := IdleFrameState{}
	key := IdleFrameKey{ page: 1, requests: 4, paint_generation: 2, width: 800, height: 600, page_zoom: 1 }
	assert !state.unchanged(key, false, 0)
	assert state.unchanged(key, false, 1)
	for changed in [
		IdleFrameKey{ ...key, page: 2 },
		IdleFrameKey{ ...key, requests: 5 },
		IdleFrameKey{ ...key, paint_generation: 3 },
		IdleFrameKey{ ...key, width: 801 },
		IdleFrameKey{ ...key, height: 601 },
		IdleFrameKey{ ...key, scroll_y: 1 },
		IdleFrameKey{ ...key, page_zoom: 1.5 },
	] {
		assert !state.unchanged(changed, false, 2)
		assert state.unchanged(changed, false, 3)
		assert !state.unchanged(key, false, 4)
	}
}

fn test_idle_frames_draw_running_animations_and_refresh_periodically() {
	mut state := IdleFrameState{}
	key := IdleFrameKey{ page: 1 }
	assert !state.unchanged(key, false, 0)
	assert !state.unchanged(key, true, 1)
	assert state.unchanged(key, false, idle_frame_refresh_ns)
	assert !state.unchanged(key, false, idle_frame_refresh_ns + 1)
	assert state.drawn == 3
	assert state.skipped == 1
}
