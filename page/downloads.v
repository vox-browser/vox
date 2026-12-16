// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause

// Services/WebContent/PageClient.cpp's live download controller/reader
// registrations. DownloadState retains the embedder's observable archive.
module page

import fetch
import streams

pub enum DownloadStatus {
	in_progress
	finished
	failed
}

pub struct DownloadRequest {
pub:
	navigable_id              ?u64
	navigation_id             ?string
	url                       string
	suggested_filename        string
	total_size                ?u64
	request_server_client_id  ?int
	request_server_request_id ?u64
	initial_data              []u8
}

pub struct DownloadState {
pub:
	request DownloadRequest
pub mut:
	data                  []u8
	status                DownloadStatus
	error                 string
	canceled              bool
	controller_registered bool
	reader_registered     bool
}

pub fn (mut client PageClient) page_did_start_download(request DownloadRequest) ?u64 {
	download_id := client.next_download_id_
	client.next_download_id_++
	client.downloads_[download_id] = DownloadState{
		request: request
		data: request.initial_data.clone()
	}
	client.record('start-download', '${download_id}:${request.url}:${request.suggested_filename}')
	return download_id
}

pub fn (mut client PageClient) page_did_start_download_from_url(url string, suggested_filename string, total_size ?u64) ?u64 {
	return client.page_did_start_download(DownloadRequest{
		url: url
		suggested_filename: suggested_filename
		total_size: total_size
	})
}

pub fn (mut client PageClient) page_did_receive_download_data(download_id u64, data []u8) {
	mut download := client.downloads_[download_id] or { return }
	if download.status != .in_progress || download.canceled {
		return
	}
	download.data << data
	client.downloads_[download_id] = download
	client.record('receive-download-data', '${download_id}:${data.len}')
}

pub fn (mut client PageClient) page_did_finish_download(download_id u64) {
	client.page_did_unregister_download(download_id)
	mut download := client.downloads_[download_id] or { return }
	if download.status != .in_progress {
		return
	}
	download.status = .finished
	client.downloads_[download_id] = download
	client.record('finish-download', download_id.str())
}

pub fn (mut client PageClient) page_did_fail_download(download_id u64, error_message string) {
	client.page_did_unregister_download(download_id)
	mut download := client.downloads_[download_id] or { return }
	if download.status != .in_progress {
		return
	}
	download.status = .failed
	download.error = error_message
	client.downloads_[download_id] = download
	client.record('fail-download', '${download_id}:${error_message}')
}

pub fn (mut client PageClient) page_did_register_download_controller(download_id u64, controller &fetch.FetchController) {
	client.download_controllers_[download_id] = controller
	mut download := client.downloads_[download_id] or { return }
	download.controller_registered = true
	client.downloads_[download_id] = download
	client.record('register-download-controller', download_id.str())
}

pub fn (mut client PageClient) page_did_register_download_reader(download_id u64, reader &streams.ReadableStreamDefaultReader) {
	client.download_readers_[download_id] = reader
	mut download := client.downloads_[download_id] or { return }
	download.reader_registered = true
	client.downloads_[download_id] = download
	client.record('register-download-reader', download_id.str())
}

pub fn (mut client PageClient) cancel_download(download_id u64) {
	controller := client.download_controllers_[download_id] or { unsafe { &fetch.FetchController(nil) } }
	reader := client.download_readers_[download_id] or { unsafe { &streams.ReadableStreamDefaultReader(nil) } }
	client.download_controllers_.delete(download_id)
	client.download_readers_.delete(download_id)
	if controller == unsafe { nil } && reader == unsafe { nil } { return }
	client.canceled_downloads_[download_id] = true
	if download_id in client.downloads_ {
		mut download := client.downloads_[download_id]
		download.canceled = true
		client.downloads_[download_id] = download
	}
	if controller != unsafe { nil } {
		mut actual_controller := unsafe { &fetch.FetchController(controller) }
		actual_controller.stop_fetch()
	}
	if reader != unsafe { nil } {
		mut actual_reader := unsafe { &streams.ReadableStreamDefaultReader(reader) }
		fetch.cancel_incremental_read(mut actual_reader)
	}
	client.record('cancel-download', download_id.str())
}

pub fn (client &PageClient) page_is_download_canceled(download_id u64) bool {
	return download_id in client.canceled_downloads_
}

pub fn (client &PageClient) download(download_id u64) ?DownloadState {
	download := client.downloads_[download_id] or { return none }
	return download
}

pub fn (mut client PageClient) page_did_unregister_download(download_id u64) {
	client.download_controllers_.delete(download_id)
	client.download_readers_.delete(download_id)
	client.canceled_downloads_.delete(download_id)
	client.record('unregister-download', download_id.str())
}

// download_ids returns every download this page client retains, lowest id
// first, so an embedder can publish them without reaching the private map.
pub fn (client &PageClient) download_ids() []u64 {
	mut ids := []u64{cap: client.downloads_.len}
	for id in client.downloads_.keys() {
		ids << id
	}
	ids.sort()
	return ids
}

// download_count reports whether an embedder has any download to publish.
pub fn (client &PageClient) download_count() int {
	return client.downloads_.len
}

// discard_download releases a terminal download's archive and live handles.
// Later data or status callbacks for the id become no-ops.
pub fn (mut client PageClient) discard_download(download_id u64) {
	client.page_did_unregister_download(download_id)
	client.downloads_.delete(download_id)
}
