module main

import os
import platform

const block_document_capture_on_favicons = os.getenv('VOX_BLOCK_DOCUMENT_CAPTURE_ON_FAVICONS') == '1'

@[params]
struct BackgroundImageUse {
	tab_favicon bool
}

fn (mut app BrowserApp) request_background_resource(image_url string) {
	mut jobs := []ResourceFetchJob{}
	app.enqueue_background_resource(image_url, mut jobs)
	app.start_background_resource_batch(jobs)
}

// Reserve the URL as soon as a scan finds it. Later discoveries in the same
// scan and the paint replay share that pending request.
fn (mut app BrowserApp) enqueue_background_resource(image_url string, mut jobs []ResourceFetchJob,
	use BackgroundImageUse) {
	if app.state == .retired || image_url in app.resource_cache {
		return
	}
	// The ordinary ICO fallback only serves browser chrome until a document
	// consumer also asks for the URL. Declared icons use the ordinary path,
	// including SVGs that can change the document's layout resources.
	document_resource := block_document_capture_on_favicons || !use.tab_favicon
	if pending_document_resource := app.background_resource_pending[image_url] {
		if document_resource && !pending_document_resource {
			app.background_resource_pending[image_url] = true
		}
		return
	}
	persistent := platform.enter_persistent()
	owned_url := image_url.clone()
	app.background_resource_pending[owned_url] = document_resource
	platform.leave_persistent(persistent)
	jobs << ResourceFetchJob{url: owned_url, request_type: 'image'}
}

fn (app &BrowserApp) has_capture_blocking_background_resources() bool {
	if app.background_resource_pending.len == 0 { return false }
	$if macos {
		if os.getenv('VOX_CAPTURE_DOCUMENT_ONLY') == '1' {
			for _, document_resource in app.background_resource_pending {
				if document_resource { return true }
			}
			return false
		}
	}
	return true
}

// A discovery pass shares the existing fetch pool, including cancellation and
// completion wakeups, instead of retaining a separate thread for every URL.
fn (mut app BrowserApp) start_background_resource_batch(jobs []ResourceFetchJob) {
	if jobs.len == 0 { return }
	source_url := if app.document != unsafe { nil } { app.document.url.serialize() } else { app.address }
	app.background_resource_jobs += jobs.len
	scope := app.resource_request_scope()
	spawn_resource_fetch_workers_with_scope(jobs, source_url, true, app.background_resource_results, scope)
}
