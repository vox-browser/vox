module css

import dom
import os
import platform
import sync.stdatomic
import time

const single_local_sheet_worker = os.getenv('VOX_SINGLE_LOCAL_SHEET_WORKER') == '1'
const wait_for_queued_sheets = os.getenv('VOX_WAIT_FOR_QUEUED_SHEETS') == '1'

const serial_small_local_sheets = os.getenv('VOX_SERIAL_SMALL_LOCAL_SHEETS') == '1'
const serial_local_stylesheet_syntax = os.getenv('VOX_SERIAL_LOCAL_STYLESHEET_SYNTAX') == '1'

// Local batches already have a worker and a bounded four-sheet window.
// Smaller inputs can use that window without scheduling extra fetch workers.
const local_sheet_worker_minimum_bytes = if os.getenv('VOX_RETAIN_LOCAL_SHEET_THRESHOLD') == '1' {
	stylesheet_syntax_minimum_bytes
} else {
	2048
}

const single_large_local_sheet = os.getenv('VOX_SINGLE_LARGE_LOCAL_SHEET') == '1'

// Reserve a worker for the largest response with earlier sheets to overlap.
fn local_stylesheet_candidate(sources []DocumentStyleSource) ?string {
	mut largest := ''
	for index, source in sources {
		if index == 0 { continue }
		key := source.cache_key
		text := key.css_text
		if text.len <= small_preloaded_stylesheet_source_bytes || text.len <= largest.len
			|| text.len > large_preloaded_stylesheet_source_bytes || !key.location.starts_with('file:') {
			continue
		}
		// The installer decodes UTF-16 responses before consulting staging.
		if (text[0] == 0xff && text[1] == 0xfe) || (text[0] == 0xfe && text[1] == 0xff) { continue }
		largest = text
	}
	if largest == '' { return none }
	return largest
}

fn local_stylesheet_needs_preparation(document &dom.Document, text string) bool {
	if !preloaded_stylesheet_syntax_eligible(text) || !platform.is_main_thread()
		|| stylesheet_rule_cache_.contains(text) { return false }
	if compiled_stylesheets_.directory != '' {
		key := compiled_stylesheet_key(text, compiled_stylesheets_.abi, document.font_rendering_policy().str())
		if key in compiled_stylesheets_.files || os.is_file(compiled_stylesheets_.path(key)) { return false }
	}
	return true
}

fn install_fallback_link_sheets(document &dom.Document, sources []DocumentStyleSource) []&CSSStyleSheet {
	$if macos && prealloc {
		if !serial_local_stylesheet_syntax && sources.len > 1 && document.url.scheme() == 'file' {
			if text := local_stylesheet_candidate(sources) {
				if local_stylesheet_needs_preparation(document, text) {
					// Only immutable syntax is prepared off-thread. Keep the
					// source alive until the worker finishes and always install
					// CSSOM objects in document order on the calling thread.
					worker := spawn prepare_preloaded_stylesheet_syntax(text, PreloadedStylesheetSyntaxOptions{})
					defer { worker.wait() }
					return install_link_sheets_in_order(document, sources, text)
				}
			}
		}
	}
	return install_link_sheets_in_order(document, sources, '')
}

struct SmallSheetJob {
	index int
	text  string
}

@[heap]
struct SmallSheetQueue {
mut:
	next u64
}

// Both consumers visit sheet indices in order. Only the winner may parse
// this sheet. A worker that dequeues an already installed sheet skips it
// without emitting a completion for the next sheet.
fn (queue &SmallSheetQueue) claim(index int) bool {
	return stdatomic.compare_and_swap_u64(&queue.next, u64(index), u64(index + 1))
}

fn prepare_small_local_sheets(queue &SmallSheetQueue, jobs chan SmallSheetJob, ready chan bool) {
	for {
		job := <-jobs or { break }
		if !wait_for_queued_sheets && !queue.claim(job.index) {
			continue
		}
		prepare_staged_stylesheet_syntax(job.text, prefer_worker_selectors: true)
		ready <- true
	}
}

// Share the bounded queue with medium sheets. Keep room for the dedicated
// worker in the large staging cache even when the installer claims jobs.
fn queued_local_sheet_indices(document &dom.Document, sources []DocumentStyleSource, largest string) []int {
	mut remaining := concurrent_stylesheet_max_bytes - largest.len
	if largest == '' || single_large_local_sheet || single_staged_sheet
		|| (fixed_stylesheet_worker_budget && largest.len > stylesheet_worker_share) {
		remaining = 0
	}
	mut batch := []string{}
	mut indices := []int{}
	for index, source in sources {
		text := source.cache_key.css_text
		if index == 0 || text.len < local_sheet_worker_minimum_bytes
			|| text.len > stylesheet_worker_share
			|| !source.cache_key.location.starts_with('file:')
			|| (text[0] == 0xff && text[1] == 0xfe) || (text[0] == 0xfe && text[1] == 0xff) {
			continue
		}
		large := text.len > small_preloaded_stylesheet_source_bytes
		if large && (text.len > remaining || batch.len >= preloaded_stylesheet_syntax_slots - 1
			|| text == largest || text in batch) { continue }
		if !local_stylesheet_needs_preparation(document, text) { continue }
		if large {
			batch << text
			remaining -= text.len
		}
		indices << index
	}
	return indices
}

fn install_link_sheets_in_order(document &dom.Document, sources []DocumentStyleSource, largest string) []&CSSStyleSheet {
	$if macos && prealloc {
		if !serial_local_stylesheet_syntax && !serial_small_local_sheets
			&& sources.len >= local_sheet_read_threshold && platform.is_main_thread() {
			if document.url.scheme() == 'file' {
				indices := queued_local_sheet_indices(document, sources, largest)
				if indices.len >= 8 {
					return install_with_small_sheet_worker(sources, indices)
				}
			}
		}
	}
	mut parsed := []&CSSStyleSheet{cap: sources.len}
	for source in sources {
		parsed << install_one_link_sheet(source)
	}
	return parsed
}

struct LocalSheetWorker {
	queue &SmallSheetQueue
	jobs  chan SmallSheetJob
	ready chan bool
}

// Alternate jobs between independent FIFO queues. Each worker races the
// installer only on its own sequence number, so a fast later completion
// cannot release an earlier link. Keep four outstanding jobs in total.
fn install_with_small_sheet_worker(sources []DocumentStyleSource, indices []int) []&CSSStyleSheet {
	window := 4
	count := if !single_local_sheet_worker && indices.len >= local_sheet_read_threshold { 2 } else { 1 }
	capacity := window / count
	mut lanes := []LocalSheetWorker{cap: count}
	mut workers := []thread{cap: count}
	for _ in 0 .. count {
		lane := LocalSheetWorker{
			queue: &SmallSheetQueue{}
			jobs: chan SmallSheetJob{cap: capacity}
			ready: chan bool{cap: capacity}
		}
		lanes << lane
		workers << spawn prepare_small_local_sheets(lane.queue, lane.jobs, lane.ready)
	}
	defer {
		for lane in lanes { lane.jobs.close() }
		workers.wait()
		for lane in lanes { lane.ready.close() }
	}
	mut parsed := []&CSSStyleSheet{cap: sources.len}
	mut sent := 0
	mut consumed := 0
	mut claimed := 0
	mut wait_ns := u64(0)
	for index, source in sources {
		// Only this thread sends jobs. If stale jobs fill the channel,
		// keep installing and retry submission at the next link.
		for sent < indices.len && sent - consumed < window {
			lane := lanes[sent % count]
			if !wait_for_queued_sheets && lane.jobs.len >= capacity { break }
			lane.jobs <- SmallSheetJob{sent / count, sources[indices[sent]].cache_key.css_text}
			sent++
		}
		if consumed < indices.len && indices[consumed] == index {
			lane := lanes[consumed % count]
			if !wait_for_queued_sheets && lane.queue.claim(consumed / count) {
				claimed++
			} else {
				start := if preloaded_stylesheet_syntax_diagnostics { time.sys_mono_now() } else { u64(0) }
				_ := <-lane.ready
				if preloaded_stylesheet_syntax_diagnostics {
					wait_ns += time.sys_mono_now() - start
				}
			}
			consumed++
			if sent < consumed { sent = consumed }
		}
		parsed << install_one_link_sheet(source)
	}
	if preloaded_stylesheet_syntax_diagnostics {
		eprintln('VOX_LOCAL_SHEET_QUEUE total=${consumed} claimed_by_installer=${claimed} wait_us=${wait_ns / 1000} workers=${count}')
	}
	return parsed
}

fn install_one_link_sheet(source DocumentStyleSource) &CSSStyleSheet {
	return install_link_style_sheet_with_base(unsafe { &dom.HTMLLinkElement(source.owner) },
		source.cache_key.css_text, source.cache_key.location, source.alternate, source.cache_key.response_url)
}
