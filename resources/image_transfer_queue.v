module main

import browsernet
import os
import platform
import sync

const max_browser_image_fetches = 8
const refill_image_queue_after_decode = os.getenv('VOX_REFILL_IMAGE_QUEUE_AFTER_DECODE') != ''
const refill_image_queue_on_main = refill_image_queue_after_decode
	|| os.getenv('VOX_REFILL_IMAGE_QUEUE_ON_MAIN') != ''

struct BrowserImageFetchJob {
	url string
	source_url string
}

// Transfer workers share only this queue. Image models, decoding and
// completion callbacks stay on the document thread.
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
	results chan PreloadedResource, scope &browsernet.RequestScope) {
	defer { scope.release() }
	platform.retain_thread_allocations()
	mut job := first
	for !scope.is_cancelled() {
		resource := fetch_resource_job(ResourceFetchJob{url: job.url, request_type: 'image'},
			job.source_url, scope)
		if !publish_resource_result(resource, results, scope) { break }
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
