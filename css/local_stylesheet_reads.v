module css

import dom
import math
import os
import platform
import runtime
import time

const serial_local_sheet_reads = os.getenv('VOX_SERIAL_LOCAL_SHEET_READS') == '1'
const retain_three_sheet_readers = os.getenv('VOX_RETAIN_THREE_SHEET_READERS') == '1'
const trace_local_sheet_reads = os.getenv('VOX_TRACE_LOCAL_SHEET_READS') == '1'
const local_sheet_read_threshold = 96
const seek_local_sheets = os.getenv('VOX_SEEK_LOCAL_SHEETS') == '1'
const local_sheet_worker_max_bytes = 65536

struct LocalSheetRead {
	index int
	path  string
}

struct LocalSheetResult {
	text string
	ok   bool
}

struct LocalSheetBatch {
	results []LocalSheetResult
mut:
	storage platform.DetachedThreadScratch
}

// The worker already has the size from its regular-file check. Request
// one extra byte to detect growth without seeking. A changed size, short
// read or I/O error leaves this slot for the synchronous fallback.
fn read_sized_local_sheet(path string, size int) ?string {
	if size < 0 || size > local_sheet_worker_max_bytes { return none }
	mut file := os.open(path) or { return none }
	defer { file.close() }
	text, count := os.fd_read(file.fd, size + 1)
	if count != size { return none }
	return text
}

// Only the paths cross into workers. DOM policy and installation stay on the
// caller. Defer large or special files to the ordinary synchronous reader.
fn read_local_sheet_batch(requests []LocalSheetRead) LocalSheetBatch {
	scratch := platform.begin_thread_scratch('local stylesheet reads')
	mut results := []LocalSheetResult{len: requests.len}
	for i, request in requests {
		info := os.stat(request.path) or { continue }
		if info.get_filetype() != .regular || info.size > local_sheet_worker_max_bytes { continue }
		text := if seek_local_sheets {
			os.read_file(request.path) or { continue }
		} else {
			read_sized_local_sheet(request.path, int(info.size)) or { continue }
		}
		results[i] = LocalSheetResult{text, true}
	}
	return LocalSheetBatch{results, scratch.detach()}
}

fn read_local_sheet_sources(mut sources []DocumentStyleSource, requests []LocalSheetRead) {
	if requests.len == 0 { return }
	// Bound temporary file data and join every worker before returning.
	mut missing := false
	for start := 0; start < requests.len; start += 384 {
		started := if trace_local_sheet_reads { time.sys_mono_now() } else { u64(0) }
		part := requests[start..math.min(start + 384, requests.len)]
		mut workers := []thread LocalSheetBatch{}
		// Large exports spend much of each read waiting for file opens.
		// Split the same bounded batch more ways on hosts with spare cores.
		readers := if part.len >= local_sheet_read_threshold * 3
			&& !retain_three_sheet_readers && runtime.nr_cpus() >= 12 { 6 } else { 3 }
		stride := (part.len + readers - 1) / readers
		if part.len >= local_sheet_read_threshold {
			for i := 0; i < part.len; i += stride {
				workers << spawn read_local_sheet_batch(part[i..math.min(i + stride, part.len)])
			}
		}
		mut copied := 0
		for lane := 0; lane < math.max(1, workers.len); lane++ {
			mut batch := if workers.len == 0 { LocalSheetBatch{} } else { workers[lane].wait() }
			lo := lane * stride
			hi := if workers.len == 0 { part.len } else { lo + batch.results.len }
			for i in lo .. hi {
				request := part[i]
				index := request.index
				source := sources[index]
				text := if workers.len > 0 && batch.results[i - lo].ok {
					copied++
					batch.results[i - lo].text.clone()
				} else {
					os.read_file(request.path) or {
						sources[index] = DocumentStyleSource{}
						missing = true
						continue
					}
				}
				sources[index] = DocumentStyleSource{
					...source
					cache_key: LinkStyleSourceKey{ ...source.cache_key, css_text: text }
				}
			}
			batch.storage.discard('local stylesheet reads')
		}
		if trace_local_sheet_reads {
			eprintln('Vox local sheet reads: paths=${part.len} workers=${workers.len} copied=${copied} seek=${seek_local_sheets} elapsed_us=${(time.sys_mono_now() - started) / 1000}')
		}
	}
	// Compact once so many missing files cannot cause quadratic shifts.
	if missing {
		mut kept := 0
		for i in 0 .. sources.len {
			if sources[i].owner == unsafe { nil } { continue }
			if kept != i { sources[kept] = sources[i] }
			kept++
		}
		sources.trim(kept)
	}
}

const reread_initial_sheets = os.getenv('VOX_REREAD_INITIAL_SHEETS') == '1'

pub struct InitialSheetReads {
	holder &DocumentAuthorStyleSheets = unsafe { nil }
}

// One synchronous first layout can discover fonts, then images, then build
// geometry. Only the outer caller owns the snapshot, including on early exits.
// A deferred layout starts fresh when control returns from the event loop.
pub fn begin_initial_sheet_reads(document &dom.Document) InitialSheetReads {
	if reread_initial_sheets || document == unsafe { nil } || document.layout_root != unsafe { nil }
		|| document.url.scheme() != 'file' || document.is_scripting_enabled_by_embedder() {
		return InitialSheetReads{}
	}
	mut allocations := document.enter_native_storage()
	defer { allocations.finish() }
	mut holder := css_author_style_sheets_for(document)
	if holder.initial_reads_active { return InitialSheetReads{} }
	holder.initial_reads_active = true
	return InitialSheetReads{ holder: holder }
}

pub fn (scope InitialSheetReads) finish() {
	if scope.holder == unsafe { nil } { return }
	mut holder := scope.holder
	holder.initial_reads_ready = false
	holder.initial_reads_active = false
}
