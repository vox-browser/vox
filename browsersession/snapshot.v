module browsersession

import json2
import os
import platform

pub const snapshot_version = 1

// Tab is the persisted chrome-level identity of one open tab. A restored tab
// navigates again; its documents, processes and JavaScript state are never
// persisted.
pub struct Tab {
pub:
	url   string
	title string
}

// Snapshot is the last published tab set of one browser run. It lives beside
// the profile settings, while a separate running marker distinguishes a crash
// from a clean exit.
pub struct Snapshot {
pub mut:
	version int = snapshot_version
	tabs    []Tab
	active  int
}

pub fn snapshot_path(profile_dir string) string {
	return os.join_path(profile_dir, 'session.json')
}

pub fn running_marker_path(profile_dir string) string {
	return os.join_path(profile_dir, 'session.running')
}

pub fn encode(snapshot Snapshot) string {
	return json2.encode(snapshot)
}

// decode rejects tab sets written by a different snapshot format and repairs
// an active index that no longer addresses a tab.
pub fn decode(source string) !Snapshot {
	mut snapshot := json2.decode[Snapshot](source)!
	if snapshot.version != snapshot_version {
		return error('unsupported browser session snapshot')
	}
	if snapshot.active < 0 || snapshot.active >= snapshot.tabs.len {
		snapshot.active = 0
	}
	return snapshot
}

// save_snapshot replaces the snapshot atomically, so a crash during the write
// cannot leave a partial tab set for the next start.
pub fn save_snapshot(path string, snapshot Snapshot) ! {
	os.mkdir_all(os.dir(path))!
	temporary := '${path}.tmp-${os.getpid()}'
	defer { os.rm(temporary) or {} }
	os.write_file(temporary, encode(snapshot))!
	os.chmod(temporary, 0o600)!
	platform.atomic_replace_file(temporary, path)!
}

pub fn load_snapshot(path string) !Snapshot {
	return decode(os.read_file(path)!)
}

// mark_running records that a browser run owns the profile. The caller reads a
// previous marker first and replaces it only when the run is about to start.
pub fn mark_running(profile_dir string) ! {
	os.mkdir_all(profile_dir)!
	os.write_file(running_marker_path(profile_dir), '${os.getpid()}\n')!
}

// A clean exit removes the marker; a crashed run leaves it for the next start.
pub fn clear_running(profile_dir string) {
	os.rm(running_marker_path(profile_dir)) or {}
}

pub fn previous_run_crashed(profile_dir string) bool {
	return os.exists(running_marker_path(profile_dir))
}
