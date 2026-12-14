module browsersession

import os
import time

fn test_snapshot_round_trips_and_repairs_an_out_of_range_active_tab() {
	directory := os.join_path(os.vtmp_dir(), 'vox-session-snapshot-${os.getpid()}-${time.sys_mono_now()}')
	defer { os.rmdir_all(directory) or {} }
	path := snapshot_path(directory)
	save_snapshot(path, Snapshot{
		tabs:   [Tab{ url: 'https://example.com', title: 'Example' }, Tab{ url: 'https://second.test' }]
		active: 1
	})!
	loaded := load_snapshot(path)!
	assert loaded.version == snapshot_version
	assert loaded.tabs.len == 2
	assert loaded.tabs[0].url == 'https://example.com'
	assert loaded.tabs[0].title == 'Example'
	assert loaded.active == 1
	os.write_file(path, '{"version":1,"tabs":[{"url":"https://only.test"}],"active":9}')!
	assert load_snapshot(path)!.active == 0
}

fn test_unknown_snapshot_versions_are_rejected() {
	if _ := decode('{"version":99,"tabs":[]}') {
		assert false
	}
}

fn test_running_marker_distinguishes_a_crash_from_a_clean_exit() {
	directory := os.join_path(os.vtmp_dir(), 'vox-session-marker-${os.getpid()}-${time.sys_mono_now()}')
	defer { os.rmdir_all(directory) or {} }
	assert !previous_run_crashed(directory)
	mark_running(directory)!
	assert previous_run_crashed(directory)
	clear_running(directory)
	assert !previous_run_crashed(directory)
}
