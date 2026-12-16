module main

import browserhistory
import css
import dom
import os
import page
import time

fn downloads_test_reset() {
	mut downloads := unsafe { browser_downloads }
	downloads.entries = []BrowserDownloadEntry{}
	downloads.next_id = 1
	downloads.version = 0
}

fn downloads_test_app() &BrowserApp {
	mut app := &BrowserApp{
		page_model:                  page.Page.create(1) or { panic(err) }
		browsing_history:            browserhistory.open('', browserhistory.now()) or { panic(err) }
		viewport_width:              1000
		viewport_height:             700
		navigation_results:          chan NavigationResult{cap: 4}
		background_resource_results: chan PreloadedResource{cap: max_cached_resources}
	}
	app.install_chrome_widget_input_bridge()
	app.initialize_browser_tabs()
	return app
}

fn downloads_test_close(mut app BrowserApp) {
	for mut tab in app.tabs.pages {
		tab.dispose_browser_tab()
	}
}

fn downloads_test_event(mut app BrowserApp, selector string, name string) {
	element := css.query_selector(app.document.as_node(), selector) or { panic(selector) }
	dom.event_target_dispatch_event(unsafe { &dom.EventTarget(element) }, dom.Event.create(name,
		dom.EventInit{ bubbles: true }))
}

fn test_downloads_model_tracks_progress_state_and_cleanup() {
	downloads_test_reset()
	mut downloads := unsafe { browser_downloads }
	first := downloads.add(voidptr(1), 1, 'https://example.test/report.pdf', 'report.pdf', 200, 1000)
	second := downloads.add(voidptr(2), 1, 'https://example.test/image.png', 'image.png', none, 1001)
	assert first == 1
	assert second == 2
	downloads.update_progress(first, 50)
	downloads.finish(first, '/tmp/report.pdf')
	downloads.fail(second, 'network disconnected')
	assert downloads.entry(first)?.received_bytes == 50
	assert downloads.entry(first)?.state == .finished
	assert downloads.entry(first)?.saved_path == '/tmp/report.pdf'
	assert downloads.entry(second)?.state == .failed
	assert downloads.entry(second)?.error == 'network disconnected'
	// A terminal entry keeps its first state.
	downloads.cancel(first)
	assert downloads.entry(first)?.state == .finished
	downloads.clear_finished()
	assert downloads.entries.len == 0
	// Markup escapes both the page-supplied URL and filename.
	downloads.add(voidptr(3), 2, 'https://example.test/?a=1&b=2', '<script>.pdf', none, 1002)
	markup := downloads.list_markup()
	assert markup.contains('&lt;script&gt;.pdf')
	assert markup.contains('a=1&amp;b=2')
	// A closed tab settles its live entries so a reused pointer cannot match.
	downloads_test_reset()
	stale := downloads.add(voidptr(9), 3, 'https://example.test/x', 'x', none, 1003)
	browser_downloads_forget_source(voidptr(9))
	assert downloads.entry(stale)?.state == .canceled
	assert downloads.entry(stale)?.source_page == voidptr(0)
	downloads_test_reset()
}

fn test_download_size_and_percent_formatting() {
	assert browser_download_size(0) == '0 B'
	assert browser_download_size(512) == '512 B'
	assert browser_download_size(1024) == '1.0 KB'
	assert browser_download_size(1536) == '1.5 KB'
	assert browser_download_size(1024 * 1024) == '1.0 MB'
	assert browser_download_percent(BrowserDownloadEntry{ received_bytes: 50, total_bytes: 200 }) == 25
	assert browser_download_percent(BrowserDownloadEntry{ received_bytes: 1, total_bytes: 0 }) == 0
	assert browser_download_percent(BrowserDownloadEntry{ received_bytes: 300, total_bytes: 200 }) == 100
}

fn test_download_directory_prefers_the_setting() {
	assert browser_download_directory_for('  /tmp/files  ') == '/tmp/files'
	assert browser_download_directory_for('') == os.join_path(os.home_dir(), 'Downloads')
}

fn test_unique_download_path_keeps_the_extension() {
	directory := os.join_path(os.temp_dir(), 'vox-downloads-unique-${os.getpid()}-${time.sys_mono_now()}')
	os.mkdir_all(directory)!
	defer { os.rmdir_all(directory) or {} }
	first := unique_download_path(directory, 'report.pdf')
	assert first == os.join_path(directory, 'report.pdf')
	os.write_file(first, 'first')!
	assert unique_download_path(directory, 'report.pdf') == os.join_path(directory, 'report (1).pdf')
	os.write_file(os.join_path(directory, 'report (1).pdf'), 'second')!
	assert unique_download_path(directory, 'report.pdf') == os.join_path(directory, 'report (2).pdf')
	assert unique_download_path(directory, 'README') == os.join_path(directory, 'README')
}

fn test_downloaded_file_url_is_percent_encoded() {
	assert browser_downloaded_file_url('/tmp/a b.pdf') == 'file:///tmp/a%20b.pdf'
	$if windows {
		assert browser_downloaded_file_url('C:\\Users\\me\\a b.pdf') == 'file:///C:/Users/me/a%20b.pdf'
	}
}

fn test_downloads_sync_saves_finished_file_and_discards_page_record() {
	downloads_test_reset()
	mut downloads := unsafe { browser_downloads }
	mut client := page.PageClient.create()
	id := client.page_did_start_download_from_url('https://example.test/report.pdf', 'report.pdf',
		4) or { panic('download hand-off was rejected') }
	client.page_did_receive_download_data(id, [u8(1), 2, 3, 4])
	client.page_did_finish_download(id)
	directory := os.join_path(os.temp_dir(), 'vox-downloads-sync-${os.getpid()}-${time.sys_mono_now()}')
	defer { os.rmdir_all(directory) or {} }
	downloads.sync_client(client, directory)
	entry := downloads.entry(1) or { panic('missing download entry') }
	assert entry.state == .finished
	assert entry.received_bytes == 4
	assert entry.total_bytes == 4
	assert entry.saved_path == os.join_path(directory, 'report.pdf')
	expected := [u8(1), 2, 3, 4]
	assert os.read_file(entry.saved_path)! == expected.bytestr()
	// The page client no longer retains the archive after the hand-off.
	assert client.download(id) == none
	// Repeating the sync must not duplicate the entry or the file.
	downloads.sync_client(client, directory)
	assert downloads.entries.len == 1
	assert os.ls(directory)!.len == 1
}

fn test_downloads_sync_reports_request_server_transfers_as_unsupported() {
	downloads_test_reset()
	mut downloads := unsafe { browser_downloads }
	mut client := page.PageClient.create()
	id := client.page_did_start_download(page.DownloadRequest{
		url:                       'https://example.test/archive.zip'
		suggested_filename:        'archive.zip'
		total_size:                10
		request_server_client_id:  3
		request_server_request_id: 17
	}) or { panic('download hand-off was rejected') }
	client.page_did_finish_download(id)
	directory := os.join_path(os.temp_dir(), 'vox-downloads-rs-${os.getpid()}-${time.sys_mono_now()}')
	defer { os.rmdir_all(directory) or {} }
	downloads.sync_client(client, directory)
	entry := downloads.entry(1) or { panic('missing download entry') }
	assert entry.state == .failed
	assert entry.saved_path == ''
	assert entry.error.contains('request server')
	assert !os.exists(directory) || os.ls(directory)!.len == 0
}

fn test_downloads_page_lists_entries_and_handles_actions() {
	downloads_test_reset()
	mut app := downloads_test_app()
	defer { downloads_test_close(mut app) }
	mut downloads := unsafe { browser_downloads }
	active := downloads.add(voidptr(0), 1, 'https://example.test/report.pdf', 'report.pdf', 2048, 1000)
	downloads.update_progress(active, 1024)
	finished := downloads.add(voidptr(0), 2, 'https://example.test/image.png', 'image.png', none, 1001)
	downloads.finish(finished, '/tmp/image.png')
	app.navigate('about:downloads', true)
	assert app.is_browser_downloads_document()
	assert app.address == browser_downloads_url
	assert app.document.title() == 'Downloads'
	// Newest first.
	rows := css.query_selector_all(app.document.as_node(), '.download-row')
	assert rows.len == 2
	assert rows[0].get_attribute_value('data-download-row') == '${finished}'
	assert css.query_selector(app.document.as_node(), '[data-download-action="cancel"]') != none
	assert css.query_selector(app.document.as_node(), '[data-download-action="open"]') != none
	downloads_test_event(mut app, '[data-download-action="remove"]', 'click')
	assert downloads.entries.len == 1
	downloads.finish(active, '/tmp/report.pdf')
	app.poll_browser_downloads_page()
	downloads_test_event(mut app, '[data-download-action="clear"]', 'click')
	assert downloads.entries.len == 0
	assert css.query_selector(app.document.as_node(), '.empty') != none
	assert resolve_url('chrome://downloads', 'https://example.com/') == browser_downloads_url
	assert !is_browser_downloads_url('https://downloads/')
	$if macos {
		assert browser_downloads_shortcut(.j, .super)
		assert !browser_downloads_shortcut(.j, .super | .shift)
	} $else {
		assert browser_downloads_shortcut(.j, .ctrl)
	}
	assert !browser_downloads_shortcut(.j, .alt | .ctrl)
}
