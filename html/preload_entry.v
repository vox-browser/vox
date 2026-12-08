// Copyright (c) 2026, Ladybird contributors
//
// SPDX-License-Identifier: BSD-2-Clause

// Translation of Libraries/LibWeb/HTML/PreloadEntry.{h,cpp}.
module html

import dom

pub type PreloadedResponseAvailable = fn (?LinkResourceResponse)

@[heap]
pub struct PreloadEntry {
pub mut:
	integrity_metadata    string
	response              ?LinkResourceResponse
	on_response_available ?PreloadedResponseAvailable
	cancelled             bool
}

pub fn create_a_preload_key(request PotentialCORSRequest) PreloadKey {
	return PreloadKey.create(request)
}

// https://html.spec.whatwg.org/multipage/links.html#translate-a-preload-destination
// `none` is the algorithm's null result; a present empty string represents
// Fetch's empty destination for the "fetch" keyword.
pub fn translate_a_preload_destination(destination string) ?string {
	if destination !in ['fetch', 'font', 'image', 'script', 'style', 'track'] {
		return none
	}
	return if destination == 'fetch' { '' } else { destination }
}

fn preload_key_storage_key(key PreloadKey) string {
	url := key.url.serialize()
	destination := if value := key.destination { value.str() } else { '-' }
	return '${url.len}:${url}|${destination}|${key.mode}|${key.credentials_mode}'
}

pub fn store_preloaded_resource(document &dom.Document, key PreloadKey, entry &PreloadEntry) {
	mut mutable_document := unsafe { &dom.Document(document) }
	mutable_document.set_preloaded_resource_entry(preload_key_storage_key(key), voidptr(entry))
}

pub fn (mut entry PreloadEntry) set_response(response LinkResourceResponse) {
	if entry.cancelled { return }
	entry.response = response
	if callback := entry.on_response_available {
		entry.on_response_available = none
		callback(response)
	}
}

// A cancelled preload has no response to deliver. Wake an existing consumer
// with none so it can fetch independently, and refuse later consumption.
pub fn (mut entry PreloadEntry) cancel() {
	if entry.response != none || entry.cancelled { return }
	entry.cancelled = true
	if callback := entry.on_response_available {
		entry.on_response_available = none
		callback(none)
	}
}

// https://html.spec.whatwg.org/multipage/links.html#consume-a-preloaded-resource
pub fn consume_a_preloaded_resource(document &dom.Document, url dom.URL, destination ?RequestDestination, mode PotentialCORSRequestMode, credentials_mode CredentialsMode, integrity_metadata string, on_response_available PreloadedResponseAvailable) bool {
	key := PreloadKey{
		url: url
		destination: destination
		mode: mode
		credentials_mode: credentials_mode
	}
	mut mutable_document := unsafe { &dom.Document(document) }
	handle := mutable_document.take_preloaded_resource_entry(preload_key_storage_key(key)) or {
		return false
	}
	mut entry := unsafe { &PreloadEntry(handle) }
	if entry.cancelled { return false }

	// FIXME: Parse and compare consumer and preload integrity metadata per SRI.
	_ = integrity_metadata
	if response := entry.response {
		on_response_available(response)
	} else {
		entry.on_response_available = on_response_available
	}
	return true
}
