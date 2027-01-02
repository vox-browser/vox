module main

fn test_idle_frames_repeat_only_while_every_input_is_unchanged() {
	mut state := IdleFrameState{}
	key := IdleFrameKey{ page: 1, repaint_requests: 4, paint_generation: 2, width: 800, height: 600, page_zoom: 1 }
	assert !state.unchanged(key, 0)
	assert state.unchanged(key, 1)
	for changed in [
		IdleFrameKey{ ...key, page: 2 },
		IdleFrameKey{ ...key, repaint_requests: 5 },
		IdleFrameKey{ ...key, live_wakes: 1 },
		IdleFrameKey{ ...key, document: 1 },
		IdleFrameKey{ ...key, revision: 1 },
		IdleFrameKey{ ...key, paint_generation: 3 },
		IdleFrameKey{ ...key, width: 801 },
		IdleFrameKey{ ...key, height: 601 },
		IdleFrameKey{ ...key, scroll_y: 1 },
		IdleFrameKey{ ...key, page_zoom: 1.5 },
		IdleFrameKey{ ...key, page_top: 1 },
		IdleFrameKey{ ...key, scrollbars: 0.5 },
	] {
		assert !state.unchanged(changed, 2)
		assert state.unchanged(changed, 3)
		assert !state.unchanged(key, 4)
	}
}

fn test_idle_frames_refresh_periodically() {
	mut state := IdleFrameState{}
	key := IdleFrameKey{ page: 1 }
	assert !state.unchanged(key, 0)
	assert state.unchanged(key, idle_frame_refresh_ns - 1)
	assert !state.unchanged(key, idle_frame_refresh_ns)
	assert state.drawn == 2
	assert state.skipped == 1
}

fn test_idle_refresh_runs_from_the_end_of_a_slow_replay() {
	mut state := IdleFrameState{}
	key := IdleFrameKey{ page: 1 }
	finished := 3 * idle_frame_refresh_ns
	assert !state.unchanged(key, 0)
	state.finish_replay(finished)
	assert state.replay_ns == finished
	assert state.unchanged(key, finished + 1)
	assert !state.unchanged(key, finished + idle_frame_refresh_ns)
}
