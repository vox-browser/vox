// Downloads manager: a session-wide list fed by the page clients, the
// `vox://downloads` page that lists it, and saving finished files to disk.
//
// Scope notes:
// - Pause/resume is a follow-up: fetch.FetchController exposes stop_fetch (used
//   for cancel) but no resume, so only cancel is offered.
// - Tabs in other browser processes keep their own list until download records
//   are forwarded over IPC.
// - Request-server-backed navigation downloads never deliver their bytes to
//   this process; they are listed as failed with an explicit message.
module main

import browsersettings
import css
import dom
import gg
import os
import page
import platform
import time
import url

const browser_downloads_url = 'vox://downloads'

enum BrowserDownloadState {
	in_progress
	finished
	failed
	canceled
}

// BrowserDownloadEntry is one user-visible download. source_page and
// source_download_id tie it to the page client record that produced it; they
// are process-local identities and are never shown.
struct BrowserDownloadEntry {
mut:
	id                 u64
	source_page        voidptr
	source_download_id u64
	url                string
	file_name          string
	saved_path         string
	state              BrowserDownloadState = .in_progress
	received_bytes     u64
	total_bytes        u64
	started_at         i64
	error              string
}

// BrowserDownloads is the session-wide list shared by every tab in this
// browser process. It owns its strings so they survive a frame's heap scope.
struct BrowserDownloads {
mut:
	entries []BrowserDownloadEntry
	next_id u64 = 1
	version u64
}

// One per process, like the settings and update panels: tabs in the same
// process must see the same list.
const browser_downloads = &BrowserDownloads{}

@[heap]
struct BrowserDownloadsPage {
mut:
	version u64
}

fn browser_downloads_escape(value string) string {
	return html_escape(value).replace('"', '&quot;').replace("'", '&#39;')
}

fn is_browser_downloads_url(address string) bool {
	return address.trim_right('/') in ['about:downloads', browser_downloads_url, 'chrome://downloads']
}

fn browser_downloads_shortcut(key gg.KeyCode, modifier gg.Modifier) bool {
	if modifier.has(.alt) { return false }
	$if macos {
		return modifier.has(.super) && !modifier.has(.ctrl) && !modifier.has(.shift) && key == .j
	} $else {
		return modifier.has(.ctrl) && !modifier.has(.super) && !modifier.has(.shift) && key == .j
	}
}

fn browser_default_download_directory() string {
	return os.join_path(os.home_dir(), 'Downloads')
}

// browser_download_directory_for resolves an explicit setting and otherwise
// falls back to the platform Downloads folder.
fn browser_download_directory_for(configured string) string {
	value := configured.trim_space()
	if value != '' { return value }
	return browser_default_download_directory()
}

fn browser_download_directory() string {
	return browser_download_directory_for(browsersettings.current().download_directory)
}

// unique_download_path never overwrites an existing file: it adds a numeric
// suffix before the extension, like other browsers.
fn unique_download_path(directory string, file_name string) string {
	path := os.join_path(directory, file_name)
	if !os.exists(path) { return path }
	extension := os.file_ext(file_name)
	stem := if extension == '' { file_name } else { file_name[..file_name.len - extension.len] }
	for index := 1; index < 10_000; index++ {
		candidate := os.join_path(directory, '${stem} (${index})${extension}')
		if !os.exists(candidate) { return candidate }
	}
	return os.join_path(directory, '${stem}-${time.now().unix()}${extension}')
}

fn browser_download_size(bytes u64) string {
	if bytes < 1024 { return '${bytes} B' }
	units := ['KB', 'MB', 'GB', 'TB']
	mut value := f64(bytes) / 1024.0
	mut unit := 0
	for value >= 1024 && unit < units.len - 1 {
		value /= 1024.0
		unit++
	}
	return '${value:.1f} ${units[unit]}'
}

fn browser_download_percent(entry BrowserDownloadEntry) int {
	if entry.total_bytes == 0 { return 0 }
	percent := int(entry.received_bytes * 100 / entry.total_bytes)
	return if percent > 100 { 100 } else { percent }
}

fn (downloads &BrowserDownloads) index_of(source_page voidptr, source_download_id u64) int {
	for index, entry in downloads.entries {
		if entry.source_page == source_page && entry.source_download_id == source_download_id {
			return index
		}
	}
	return -1
}

fn (downloads &BrowserDownloads) entry(id u64) ?BrowserDownloadEntry {
	for entry in downloads.entries {
		if entry.id == id { return entry }
	}
	return none
}

fn (mut downloads BrowserDownloads) add(source_page voidptr, source_download_id u64, address string,
	file_name string, total_size ?u64, started_at i64) u64 {
	id := downloads.next_id
	downloads.next_id++
	downloads.entries << BrowserDownloadEntry{
		id:                 id
		source_page:        source_page
		source_download_id: source_download_id
		url:                address.clone()
		file_name:          file_name.clone()
		state:              .in_progress
		total_bytes:        total_size or { u64(0) }
		started_at:         started_at
	}
	downloads.version++
	return id
}

fn (mut downloads BrowserDownloads) update_progress(id u64, received u64) {
	for index, entry in downloads.entries {
		if entry.id != id || entry.received_bytes == received { continue }
		mut updated := entry
		updated.received_bytes = received
		downloads.entries[index] = updated
		downloads.version++
		return
	}
}

fn (mut downloads BrowserDownloads) finish(id u64, saved_path string) {
	for index, entry in downloads.entries {
		if entry.id != id || entry.state != .in_progress { continue }
		mut updated := entry
		updated.state = .finished
		updated.saved_path = saved_path.clone()
		updated.source_page = voidptr(0)
		updated.source_download_id = 0
		downloads.entries[index] = updated
		downloads.version++
		return
	}
}

fn (mut downloads BrowserDownloads) fail(id u64, message string) {
	for index, entry in downloads.entries {
		if entry.id != id || entry.state != .in_progress { continue }
		mut updated := entry
		updated.state = .failed
		updated.error = message.clone()
		updated.source_page = voidptr(0)
		updated.source_download_id = 0
		downloads.entries[index] = updated
		downloads.version++
		return
	}
}

fn (mut downloads BrowserDownloads) cancel(id u64) {
	for index, entry in downloads.entries {
		if entry.id != id || entry.state != .in_progress { continue }
		mut updated := entry
		updated.state = .canceled
		updated.source_page = voidptr(0)
		updated.source_download_id = 0
		downloads.entries[index] = updated
		downloads.version++
		return
	}
}

// forget_source settles entries whose page client is being destroyed. Their
// pointer can be reused by a later tab, so it must not identify stale entries.
fn browser_downloads_forget_source(source_page voidptr) {
	if source_page == voidptr(0) { return }
	mut downloads := unsafe { browser_downloads }
	for index, entry in downloads.entries {
		if entry.source_page != source_page || entry.state != .in_progress { continue }
		mut updated := entry
		updated.state = .canceled
		updated.source_page = voidptr(0)
		updated.source_download_id = 0
		downloads.entries[index] = updated
		downloads.version++
	}
}

fn (mut downloads BrowserDownloads) remove(id u64) {
	mut kept := []BrowserDownloadEntry{cap: downloads.entries.len}
	for entry in downloads.entries {
		if entry.id != id { kept << entry }
	}
	if kept.len == downloads.entries.len { return }
	downloads.entries = kept
	downloads.version++
}

fn (mut downloads BrowserDownloads) clear_finished() {
	mut kept := []BrowserDownloadEntry{cap: downloads.entries.len}
	for entry in downloads.entries {
		if entry.state == .in_progress { kept << entry }
	}
	if kept.len == downloads.entries.len { return }
	downloads.entries = kept
	downloads.version++
}

// complete saves a finished download's bytes. It runs on the frame that first
// observes the finished status; large files block that frame.
fn (mut downloads BrowserDownloads) complete(id u64, download page.DownloadState, directory string) {
	entry := downloads.entry(id) or { return }
	if entry.state != .in_progress { return }
	os.mkdir_all(directory) or {
		downloads.fail(id, 'Could not create the download folder: ${err.msg()}')
		return
	}
	path := unique_download_path(directory, entry.file_name)
	os.write_file_array(path, download.data) or {
		downloads.fail(id, 'Could not save the file: ${err.msg()}')
		return
	}
	downloads.finish(id, path)
}

// sync_client mirrors one page client's download records into the list. The
// page client remains the owner of the bytes until a terminal state is copied
// out, so the archive is discarded afterwards.
fn (mut downloads BrowserDownloads) sync_client(client &page.PageClient, directory string) {
	for download_id in client.download_ids() {
		download := client.download(download_id) or { continue }
		mut index := downloads.index_of(voidptr(client), download_id)
		if index < 0 {
			if download.canceled {
				// Canceled before it was ever listed: release it silently.
				mut mutable_client := unsafe { &page.PageClient(client) }
				mutable_client.discard_download(download_id)
				continue
			}
			downloads.add(voidptr(client), download_id, download.request.url,
				download.request.suggested_filename, download.request.total_size, time.now().unix())
			index = downloads.entries.len - 1
			// Request-server navigation downloads hand the body to the UI
			// process upstream; this process never receives bytes or a reader.
			if download.request.request_server_request_id != none && !download.controller_registered
				&& !download.reader_registered {
				downloads.fail(downloads.entries[index].id,
					'This file was transferred by the request server, which has no download-to-disk path yet.')
			}
		}
		id := downloads.entries[index].id
		downloads.update_progress(id, u64(download.data.len))
		if download.canceled {
			downloads.cancel(id)
		} else {
			match download.status {
				.in_progress {}
				.finished { downloads.complete(id, download, directory) }
				.failed {
					if entry := downloads.entry(id) {
						if entry.state == .in_progress { downloads.fail(id, download.error) }
					}
				}
			}
		}
		if entry := downloads.entry(id) {
			if entry.state != .in_progress {
				mut mutable_client := unsafe { &page.PageClient(client) }
				mutable_client.discard_download(download_id)
			}
		}
	}
}

// poll_browser_downloads runs for the active tab in draw() and for every
// background tab, so a download is saved even when the user switched away.
fn (mut app BrowserApp) poll_browser_downloads() {
	if app.page_model == unsafe { nil } || app.page_model.client().download_count() == 0 {
		return
	}
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut downloads := unsafe { browser_downloads }
	downloads.sync_client(app.page_model.client(), browser_download_directory())
}

fn (downloads &BrowserDownloads) item_markup(entry BrowserDownloadEntry) string {
	state_label := match entry.state {
		.in_progress { 'Downloading' }
		.finished { 'Done' }
		.failed { 'Failed' }
		.canceled { 'Canceled' }
	}
	mut actions := ''
	if entry.state == .in_progress {
		actions += '<button class="text-button" data-download-action="cancel" data-download="${entry.id}">Cancel</button>'
	}
	if entry.saved_path != '' {
		actions += '<button class="text-button" data-download-action="open" data-download="${entry.id}">Open</button><button class="text-button" data-download-action="reveal" data-download="${entry.id}">Show in folder</button>'
	}
	actions += '<button class="icon-button" data-download-action="remove" data-download="${entry.id}" aria-label="Remove download">&#10005;</button>'
	progress := if entry.state == .in_progress && entry.total_bytes > 0 {
		'<div class="progress" role="progressbar" aria-valuemin="0" aria-valuemax="100" aria-valuenow="${browser_download_percent(entry)}"><span style="width: ${browser_download_percent(entry)}%"></span></div>'
	} else {
		''
	}
	detail := if entry.error != '' {
		entry.error
	} else if entry.total_bytes > 0 {
		'${browser_download_size(entry.received_bytes)} of ${browser_download_size(entry.total_bytes)}'
	} else if entry.received_bytes > 0 {
		browser_download_size(entry.received_bytes)
	} else {
		''
	}
	status_suffix := if detail != '' { ' - ' + browser_downloads_escape(detail) } else { '' }
	return '<div class="download-row" data-download-row="${entry.id}"><div class="download-icon" aria-hidden="true">&#8595;</div><div class="download-main"><div class="download-name" dir="auto">${browser_downloads_escape(entry.file_name)}</div><div class="download-url" dir="auto">${browser_downloads_escape(entry.url)}</div><div class="download-status">${state_label}${status_suffix}</div>${progress}</div><div class="download-actions">${actions}</div></div>'
}

fn (downloads &BrowserDownloads) list_markup() string {
	if downloads.entries.len == 0 {
		return '<div class="empty"><h2>No downloads yet</h2><p>Files you download will appear here.</p></div>'
	}
	mut rows := []string{cap: downloads.entries.len}
	// Newest first, matching other browsers' download pages.
	for index := downloads.entries.len - 1; index >= 0; index-- {
		rows << downloads.item_markup(downloads.entries[index])
	}
	return rows.join('')
}

fn (downloads &BrowserDownloads) summary_markup() string {
	if downloads.entries.len == 0 { return '' }
	mut finished := 0
	for entry in downloads.entries {
		if entry.state != .in_progress { finished++ }
	}
	mut result := '<p class="summary">${downloads.entries.len} downloads'
	if finished > 0 {
		result += ' - <button class="text-button" data-download-action="clear">Clear finished</button>'
	}
	return result + '</p>'
}

fn (mut app BrowserApp) browser_downloads_markup() string {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut downloads := unsafe { browser_downloads }
	app.downloads_page = &BrowserDownloadsPage{ version: downloads.version }
	return '<!doctype html><html><head><meta charset="utf-8"><meta name="color-scheme" content="light dark"><title>Downloads</title><style>${browser_downloads_css}</style></head><body><header class="downloads-header"><h1>Downloads</h1><div id="downloads-summary">${downloads.summary_markup()}</div></header><main id="downloads-list">${downloads.list_markup()}</main></body></html>'
}

fn (app &BrowserApp) is_browser_downloads_document() bool {
	return app.source_label == browser_downloads_url && app.document != unsafe { nil }
		&& app.document.url_string() == browser_downloads_url && app.downloads_page != unsafe { nil }
}

fn (mut app BrowserApp) open_browser_downloads() {
	app.initialize_browser_tabs()
	if app.process_tabs() {
		for index, tab in app.tabs.session.state.tabs {
			if is_browser_downloads_url(tab.url) {
				app.activate_tab_chrome('tab-select:${index}')
				return
			}
		}
		app.activate_tab_chrome('tab-open:${browser_downloads_url}')
		return
	}
	for index, tab in app.tabs.pages {
		if is_browser_downloads_url(tab.source_label) {
			app.activate_tab_chrome('tab-select:${index}')
			return
		}
	}
	app.activate_tab_chrome('tab-open:${browser_downloads_url}')
}

fn (mut app BrowserApp) install_browser_downloads_listeners() {
	if !app.is_browser_downloads_document() { return }
	mut allocations := app.browser_history_document_storage()
	defer { allocations.finish() }
	owner := voidptr(app)
	document := app.document
	listener := dom.IDLEventListener.create(&dom.CallbackType{
		handle_event: fn [owner, document] (event &dom.Event, _ ?&dom.EventTarget) dom.JSValue {
			mut app := unsafe { &BrowserApp(owner) }
			if voidptr(app.document) != voidptr(document) || !app.is_browser_downloads_document() {
				return dom.js_undefined()
			}
			app.handle_browser_downloads_event(event)
			return dom.js_undefined()
		}
	})
	unsafe { &dom.EventTarget(document) }.add_event_listener_without_options('click', listener)
	app.blur_address_bar()
}

fn (app &BrowserApp) browser_download_client(source_page voidptr) ?&page.PageClient {
	if app.tabs != unsafe { nil } {
		for tab in app.tabs.pages {
			if tab.page_model != unsafe { nil } && voidptr(tab.page_model.client()) == source_page {
				return tab.page_model.client()
			}
		}
	}
	if app.page_model != unsafe { nil } && voidptr(app.page_model.client()) == source_page {
		return app.page_model.client()
	}
	return none
}

fn (mut app BrowserApp) cancel_browser_download(id u64) {
	mut downloads := unsafe { browser_downloads }
	entry := downloads.entry(id) or { return }
	mut client := app.browser_download_client(entry.source_page) or { return }
	client.cancel_download(entry.source_download_id)
}

fn browser_downloaded_file_url(path string) string {
	normalized := path.replace('\\', '/')
	prefix := if normalized.starts_with('/') { 'file://' } else { 'file:///' }
	return prefix + url.percent_encode(normalized, .path, false)
}

fn browser_open_downloaded_file(path string) {
	if path == '' { return }
	os.open_uri(browser_downloaded_file_url(path)) or {}
}

fn browser_reveal_downloaded_file(path string) {
	if path == '' { return }
	$if macos {
		_ := os.exec(['open', '-R', path])
	} $else {
		// Other platforms open the containing folder; selecting the file is
		// platform-specific and a follow-up.
		os.open_uri(browser_downloaded_file_url(os.dir(path))) or {}
	}
}

fn (mut app BrowserApp) handle_browser_downloads_event(event &dom.Event) {
	if !app.is_browser_downloads_document() || event.type_name() != 'click' { return }
	target := event.target() or { return }
	if target.data.kind != .node { return }
	mut element := unsafe { &dom.Node(target) }.as_element() or { return }
	for element.get_attribute_value('data-download-action') == '' {
		element = element.as_node().parent_element() or { return }
	}
	action := element.get_attribute_value('data-download-action')
	id := element.get_attribute_value('data-download').u64()
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	match action {
		'cancel' { app.cancel_browser_download(id) }
		'open', 'reveal' {
			mut downloads := unsafe { browser_downloads }
			if entry := downloads.entry(id) {
				if action == 'open' {
					browser_open_downloaded_file(entry.saved_path)
				} else {
					browser_reveal_downloaded_file(entry.saved_path)
				}
			}
		}
		'remove' {
			mut downloads := unsafe { browser_downloads }
			if entry := downloads.entry(id) {
				// A live record would be re-added by the next poll, so stop and
				// release it before forgetting the list entry.
				if entry.state == .in_progress {
					if mut client := app.browser_download_client(entry.source_page) {
						client.cancel_download(entry.source_download_id)
						client.discard_download(entry.source_download_id)
					}
				}
			}
			downloads.remove(id)
		}
		'clear' {
			mut downloads := unsafe { browser_downloads }
			downloads.clear_finished()
		}
		else { return }
	}
	app.refresh_browser_downloads_page()
}

fn (mut app BrowserApp) refresh_browser_downloads_page() {
	if !app.is_browser_downloads_document() { return }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	// Preserve keyboard position when replacing rows after an action.
	focused := app.document.focused_area() or { unsafe { nil } }
	mut focus_selector := ''
	if focused != unsafe { nil } {
		if element := focused.as_element() {
			action := element.get_attribute_value('data-download-action')
			if action != '' {
				focus_selector = '[data-download-action="${action}"]'
				id := element.get_attribute_value('data-download')
				if id != '' { focus_selector += '[data-download="${id}"]' }
			}
		}
	}
	mut allocations := app.browser_history_document_storage()
	defer { allocations.finish() }
	mut downloads := unsafe { browser_downloads }
	for id, markup in {
		'downloads-list':    downloads.list_markup()
		'downloads-summary': downloads.summary_markup()
	} {
		if mut element := app.document.get_element_by_id(id) {
			element.set_inner_html(markup) or {}
		}
	}
	app.downloads_page.version = downloads.version
	if focus_selector != '' {
		if element := css.query_selector(app.document.as_node(), focus_selector) {
			dom.run_focusing_steps_for_node(element.as_node(), none, .other)
		}
	}
	request_browser_frame()
}

fn (mut app BrowserApp) poll_browser_downloads_page() {
	if !app.is_browser_downloads_document() { return }
	mut downloads := unsafe { browser_downloads }
	if downloads.version == app.downloads_page.version { return }
	app.refresh_browser_downloads_page()
}

const browser_downloads_css = '
* { box-sizing: border-box; }
html { color-scheme: light dark; }
body { margin: 0; background: #fff; color: #202124; font-family: Arial, sans-serif; }
.downloads-header { display: flex; align-items: center; justify-content: space-between; gap: 16px; padding: 24px 32px 12px; }
h1 { margin: 0; font-size: 24px; font-weight: 600; }
.summary { margin: 0; color: #5f6368; font-size: 13px; }
#downloads-list { padding: 0 32px 32px; }
.download-row { display: flex; align-items: flex-start; gap: 12px; padding: 14px 0; border-bottom: 1px solid #e8eaed; }
.download-icon { display: flex; align-items: center; justify-content: center; width: 32px; height: 32px; flex-shrink: 0; border-radius: 50%; background: #f1f3f4; font-size: 16px; }
.download-main { min-width: 0; flex: 1; }
.download-name { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font-size: 14px; font-weight: 500; }
.download-url { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; color: #5f6368; font-size: 12px; }
.download-status { margin-top: 2px; color: #5f6368; font-size: 12px; }
.download-actions { display: flex; align-items: center; gap: 6px; flex-shrink: 0; }
.progress { height: 4px; margin-top: 6px; border-radius: 2px; background: #e8eaed; overflow: hidden; }
.progress span { display: block; height: 100%; background: #1a73e8; }
button { font: inherit; color: #1a73e8; background: none; border: 0; border-radius: 4px; padding: 4px 8px; cursor: pointer; }
button:hover { background: #f1f3f4; }
button:focus-visible { outline: 2px solid #1a73e8; outline-offset: 1px; }
.icon-button { color: #5f6368; }
.empty { padding: 64px 0; text-align: center; color: #5f6368; }
.empty h2 { margin: 0 0 6px; font-size: 18px; font-weight: 500; color: #202124; }
.empty p { margin: 0; font-size: 13px; }
@media (prefers-color-scheme: dark) {
body { background: #202124; color: #e8eaed; }
.download-row { border-color: #3c4043; }
.download-icon, button:hover { background: #303134; }
.download-url, .download-status, .summary, .icon-button, .empty { color: #bdc1c6; }
.empty h2 { color: #e8eaed; }
.progress { background: #3c4043; }
button { color: #8ab4f8; }
button:focus-visible { outline-color: #8ab4f8; }
}
'
