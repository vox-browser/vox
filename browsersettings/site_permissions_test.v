module browsersettings

import os
import platform
import time

fn test_permission_origins_are_canonical_and_partition_by_scheme_host_and_port() {
	assert permission_origin('https://user:pass@EXAMPLE.com.:443/path?q=1#part') == 'https://example.com'
	assert permission_origin('http://example.com:8080/a') == 'http://example.com:8080'
	assert permission_origin('https://example.com:8443/') == 'https://example.com:8443'
	assert permission_origin('https://bücher.de/') == 'https://xn--bcher-kva.de'
	for address in ['', 'invalid', 'about:blank', 'vox://newtab', 'file:///tmp/page.html',
		'data:text/html,example.com', 'javascript:alert(1)'] {
		assert permission_origin(address) == '', address
	}
}

fn test_site_permissions_persist_per_origin_and_ask_removes_entries() {
	directory := os.join_path(os.temp_dir(), 'vox-permissions-${os.getpid()}-${time.sys_mono_now()}')
	defer { os.rmdir_all(directory) or {} }
	path := os.join_path(directory, 'permissions.json')
	mut store := open_site_permissions(path)!
	assert store.decision('https://first.test', .camera) == .ask
	store.set_decision('https://first.test', .camera, .allow)!
	store.set_decision('https://first.test', .microphone, .block)!
	store.set_decision('https://second.test', .camera, .block)!
	reloaded := open_site_permissions(path)!
	assert reloaded.decision('https://first.test', .camera) == .allow
	assert reloaded.decision('https://first.test', .microphone) == .block
	assert reloaded.decision('https://first.test', .location) == .ask
	assert reloaded.origins() == ['https://first.test', 'https://second.test']
	mut reset := open_site_permissions(path)!
	reset.set_decision('https://first.test', .camera, .ask)!
	assert open_site_permissions(path)!.decision('https://first.test', .camera) == .ask
	assert open_site_permissions(path)!.decision('https://second.test', .camera) == .block
	reset.clear_site('https://second.test')!
	assert open_site_permissions(path)!.origins().len == 0
	assert os.ls(directory)!.len == 2
	assert (os.stat(path)!.mode & 0o777) == 0o600
}

fn test_site_permission_save_failure_keeps_existing_file_and_decision() {
	directory := os.join_path(os.temp_dir(), 'vox-permissions-failure-${os.getpid()}-${time.sys_mono_now()}')
	os.mkdir_all(directory)!
	defer { os.rmdir_all(directory) or {} }
	path := os.join_path(directory, 'permissions.json')
	mut store := open_site_permissions(path)!
	store.set_decision('https://example.test', .camera, .allow)!
	before := os.read_file(path)!
	store.path = os.join_path(directory, 'not-a-file')
	os.mkdir(store.path)!
	if _ := store.set_decision('https://example.test', .camera, .block) {
		assert false
	}
	assert store.decision('https://example.test', .camera) == .allow
	assert os.read_file(path)! == before
}

fn test_site_permission_profile_filters_invalid_entries_and_preserves_corrupt_json() {
	directory := os.join_path(os.temp_dir(), 'vox-permissions-invalid-${os.getpid()}-${time.sys_mono_now()}')
	os.mkdir_all(directory)!
	defer { os.rmdir_all(directory) or {} }
	path := os.join_path(directory, 'permissions.json')
	os.write_file(path, '{"sites":{"https://good.test|camera":"allow","https://good.test|microphone":"maybe","https://good.test|telepathy":"allow","https://good.test/path|camera":"allow","|camera":"allow","https://normal.test|camera":"ask"}}')!
	store := open_site_permissions(path)!
	assert store.origins() == ['https://good.test']
	assert store.decision('https://good.test', .camera) == .allow
	assert store.decision('https://good.test', .microphone) == .ask
	os.write_file(path, '{broken')!
	if _ := open_site_permissions(path) {
		assert false
	}
	assert os.read_file(path)! == '{broken'
}

fn test_permission_decisions_cycle_through_ask_allow_and_block() {
	assert next_site_permission_decision(.ask) == .allow
	assert next_site_permission_decision(.allow) == .block
	assert next_site_permission_decision(.block) == .ask
}

fn test_site_permissions_outlive_document_scratch_allocations() {
	mut store := open_site_permissions('')!
	for index in 0 .. 4 {
		mut scratch := platform.begin_thread_scratch('site permission test document')
		store.set_decision('https://site${index}.test', .camera, .allow)!
		scratch.finish()
	}
	for index in 0 .. 4 {
		assert store.decision('https://site${index}.test', .camera) == .allow
	}
}
