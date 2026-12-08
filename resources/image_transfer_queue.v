module main

import browsernet
import dom
import os
import platform
import sync

const max_browser_image_fetches = 8
const refill_image_queue_after_decode = os.getenv('VOX_REFILL_IMAGE_QUEUE_AFTER_DECODE') != ''
const refill_image_queue_on_main = refill_image_queue_after_decode
	|| os.getenv('VOX_REFILL_IMAGE_QUEUE_ON_MAIN') != ''
const disable_worker_jpeg_thumbnail_decode = os.getenv('VOX_DISABLE_WORKER_JPEG_THUMBNAIL_DECODE') == '1'
const worker_jpeg_thumbnail_diagnostics = os.getenv('VOX_WORKER_JPEG_THUMBNAIL_DIAGNOSTICS') == '1'
const max_worker_jpeg_encoded_bytes = 64 * 1024
const max_worker_jpeg_decoded_bytes = 128 * 1024

struct BrowserImageFetchJob {
	url string
	source_url string
}

struct BrowserImageTransferResult {
	resource PreloadedResource
	jpeg BrowserJPEGThumbnail
}

// Transfer workers share this queue and can decode a bounded JPEG before
// publishing its response. Image models and callbacks stay on the document thread.
@[heap]
struct BrowserImageTransferQueue {
mut:
	mutex sync.Mutex
	jobs []BrowserImageFetchJob
	active int
	cors_waiting bool
	cancelled bool
}

fn new_browser_image_transfer_queue() &BrowserImageTransferQueue {
	// In a superseded navigation a worker may still be leaving its transport
	// after the document's storage has retired.
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut queue := &BrowserImageTransferQueue{}
	queue.mutex.init()
	return queue
}

fn (mut queue BrowserImageTransferQueue) enqueue(job BrowserImageFetchJob) {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	queue.mutex.lock()
	defer { queue.mutex.unlock() }
	if queue.cancelled { return }
	queue.jobs << BrowserImageFetchJob{url: job.url.clone(), source_url: job.source_url.clone()}
}

// The caller holds the mutex while checking eligibility and taking the job.
fn (mut queue BrowserImageTransferQueue) take_job() ?BrowserImageFetchJob {
	if queue.cancelled || queue.cors_waiting || queue.jobs.len == 0
		|| queue.active >= max_browser_image_fetches { return none }
	job := queue.jobs[0]
	queue.jobs.delete(0)
	queue.active++
	return job
}

fn (mut queue BrowserImageTransferQueue) claim_job() ?BrowserImageFetchJob {
	queue.mutex.lock()
	defer { queue.mutex.unlock() }
	return queue.take_job()
}

fn (mut queue BrowserImageTransferQueue) set_cors_waiting() {
	queue.mutex.lock()
	queue.cors_waiting = true
	queue.mutex.unlock()
}

fn (mut queue BrowserImageTransferQueue) claim_cors(last bool) bool {
	queue.mutex.lock()
	defer { queue.mutex.unlock() }
	if queue.cancelled || queue.active >= max_browser_image_fetches { return false }
	queue.active++
	queue.cors_waiting = !last
	return true
}

fn (mut queue BrowserImageTransferQueue) finish_transfer() {
	queue.mutex.lock()
	queue.active--
	queue.mutex.unlock()
}

fn (mut queue BrowserImageTransferQueue) finish_and_refill() ?BrowserImageFetchJob {
	queue.mutex.lock()
	defer { queue.mutex.unlock() }
	queue.active--
	return queue.take_job()
}

fn (mut queue BrowserImageTransferQueue) cancel() {
	queue.mutex.lock()
	queue.cancelled = true
	queue.jobs.clear()
	queue.mutex.unlock()
}

fn fetch_queued_browser_images(first BrowserImageFetchJob, mut queue BrowserImageTransferQueue,
	results chan BrowserImageTransferResult, scope &browsernet.RequestScope) {
	defer { scope.release() }
	platform.retain_thread_allocations()
	mut job := first
	for !scope.is_cancelled() {
		resource := fetch_resource_job(ResourceFetchJob{url: job.url, request_type: 'image'},
			job.source_url, scope)
		jpeg := if scope.is_cancelled() { BrowserJPEGThumbnail{} } else { prepare_worker_jpeg_thumbnail(resource) }
		if !browsernet.publish_result(BrowserImageTransferResult{resource, jpeg}, results, scope) {
			jpeg.release()
			break
		}
		next := if refill_image_queue_on_main {
			?BrowserImageFetchJob(none)
		} else {
			queue.finish_and_refill()
		}
		$if macos {
			C.native_wake_browser()
		}
		job = next or { return }
	}
	queue.finish_transfer()
}

fn prepare_worker_jpeg_thumbnail(resource PreloadedResource) BrowserJPEGThumbnail {
	$if macos {
		if !disable_worker_jpeg_thumbnail_decode && resource.error == ''
			&& resource.body.len >= 4 && resource.body.len <= max_worker_jpeg_encoded_bytes
			&& resource.body[0] == 0xff && resource.body[1] == 0xd8 && resource.body[2] == 0xff
			&& browser_response_mime_essence(resource.response_headers) != 'image/svg+xml'
			&& !browser_image_resource_is_svg(dom.URL{value: resource.url}) {
			bytes := unsafe { resource.body.str.vbytes(resource.body.len) }
			return decode_browser_jpeg_thumbnail(bytes, uint(max_worker_jpeg_decoded_bytes))
		}
	} $else {
		_ = resource
	}
	return BrowserJPEGThumbnail{}
}
