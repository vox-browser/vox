module main

import browsernet
import dom
import net.urllib
import os
import platform
import time

struct BrowserMediaLocalResource {
	directory string
	url       string
}

fn browser_media_requires_browser_transport(source dom.URL) bool {
	return source.scheme() in ['http', 'https'] && browsernet.has_proxy_policy()
}

// AVFoundation's URL loader does not consult the browser's proxy settings.
// Fetch proxied progressive resources through the ordinary browser transport,
// then retain their local file until the asynchronous native player closes.
fn browser_stage_native_media_resource(source dom.URL, document_url string) !BrowserMediaLocalResource {
	scope := browsernet.new_request_scope()
	defer { scope.release() }
	return stage_scoped_media(source, document_url, scope)
}

fn stage_scoped_media(source dom.URL, document_url string, scope &browsernet.RequestScope) !BrowserMediaLocalResource {
	mut scratch := platform.begin_thread_scratch('Proxied native media response')
	defer { scratch.finish() }
	return browser_stage_native_media_response(source, document_url, scope) or {
		// Failure callbacks inspect this interface after the response workspace
		// has retired, just as playback retains the successful local URL.
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		return error_with_code(err.msg().clone(), err.code())
	}
}

fn browser_stage_native_media_response(source dom.URL, document_url string, scope &browsernet.RequestScope) !BrowserMediaLocalResource {
	response := fetch_browser_resource_with_scope(source.serialize(), '', document_url, 'media', scope)!
	mime := browser_response_mime_essence(response.response_headers)
	if mime in ['application/vnd.apple.mpegurl', 'application/x-mpegurl', 'audio/mpegurl',
		'audio/x-mpegurl']
		|| response.body.trim_space().starts_with('#EXTM3U') {
		return error('Proxied media playlists require a streaming resource loader')
	}
	if response.body.len == 0 { return error('Empty media response') }
	mut extension := match mime {
		'video/mp4', 'audio/mp4' { '.mp4' }
		'video/quicktime' { '.mov' }
		'audio/x-m4a' { '.m4a' }
		'audio/aac' { '.aac' }
		'audio/mpeg', 'audio/mp3' { '.mp3' }
		'audio/wav', 'audio/x-wav' { '.wav' }
		'audio/flac' { '.flac' }
		else { os.file_ext(response.final_url.all_before('#').all_before('?')) }
	}
	if extension.len > 16 || extension.bytes().any(it != `.` && !it.is_alnum()) {
		extension = ''
	}
	directory := os.join_path(os.temp_dir(), 'vox-media-${os.getpid()}-${time.sys_mono_now()}')
	os.mkdir(directory)!
	mut retained := false
	defer { if !retained { os.rmdir_all(directory) or {} } }
	path := os.join_path(directory, 'resource${extension}')
	os.write_file_array(path, response.body.bytes())!
	local_url := urllib.URL{ scheme: 'file', path: path }.str()
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	result := BrowserMediaLocalResource{ directory: directory.clone(), url: local_url.clone() }
	retained = true
	return result
}

// Workers retain only detached URLs and a request scope. The document thread
// owns the player and opens the staged file on its next playback poll.
struct MediaStageResult {
	resource BrowserMediaLocalResource
	failure string
}

@[heap]
struct MediaStage {
	source string
	document_url string
	scope &browsernet.RequestScope
	results chan MediaStageResult
mut:
	started bool
}

fn new_media_stage(source string, document_url string) &MediaStage {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	return &MediaStage{
		source: source.clone()
		document_url: document_url.clone()
		scope: browsernet.new_request_scope()
		results: chan MediaStageResult{cap: 1}
	}
}

fn (mut stage MediaStage) start() {
	stage.started = true
	stage.scope.retain()
	spawn fetch_media_stage(stage.source, stage.document_url, stage.scope, stage.results)
}

fn fetch_media_stage(source string, document_url string, scope &browsernet.RequestScope,
	results chan MediaStageResult) {
	defer { scope.release() }
	platform.retain_thread_allocations()
	mut result := MediaStageResult{}
	if resource := stage_scoped_media(dom.URL{value: source}, document_url, scope) {
		result = MediaStageResult{resource: resource}
	} else {
		result = MediaStageResult{failure: err.msg()}
	}
	scope.begin_publication() or {
		if result.resource.directory != '' { os.rmdir_all(result.resource.directory) or {} }
		return
	}
	results <- result
	scope.end_publication()
	$if macos { C.native_wake_browser() }
}

fn (mut player BrowserMediaPlayback) cancel_stage() {
	stage := player.pending_stage or { return }
	player.pending_stage = none
	// After cancel, a worker either published already or owns cleanup itself.
	stage.scope.cancel()
	if stage.results.len > 0 {
		result := <-stage.results
		if result.resource.directory != '' { os.rmdir_all(result.resource.directory) or {} }
	}
	stage.scope.release()
}
