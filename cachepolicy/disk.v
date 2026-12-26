// SPDX-License-Identifier: BSD-2-Clause
@[has_globals]
module cachepolicy

import fastsha256
import json2
import os
import strconv
import sync.stdatomic
import time

const disk_response_parts = ['', '.url', '.headers.json', '.status', '.timing.json']!
const probe_cache_directories = os.getenv('VOX_PROBE_CACHE_DIRECTORIES') == '1'
__global disk_preparation_id stdatomic.AtomicVal[u64]

// A verified snapshot of the response body and the metadata that describes it.
// An entry is readable only after its atomic commit record has been published.
pub struct DiskEntry {
pub:
	final_url string
	body      string
	response  Response
}

// Keep the version-one receipt's string fields and sorted JSON key order.
// Encoding this fixed schema avoids json2's map-key ownership cleanup; FastC
// with -gc none otherwise frees each cloned string key twice.
struct DiskTimingRecord {
	integrity     string
	request_time  string
	response_time string
	version       string = '1'
}

fn init() {
	$if prealloc {
		// json2 publishes each struct's field metadata once for the process, in
		// the arena current at first use. Cache publication encodes inside a
		// thread scratch scope that is freed right after; build it at startup.
		_ = json2.encode([Header{}], escape_unicode: true)
		_ = json2.encode(DiskTimingRecord{})
	}
}

fn disk_integrity(final_url string, status string, encoded_headers string, body string) string {
	// Fixed-length digests make the field boundaries unambiguous without
	// constructing another complete copy of a potentially large image body.
	return fastsha256.hexhash(final_url) + fastsha256.hexhash(status) +
		fastsha256.hexhash(encoded_headers) + fastsha256.hexhash(body)
}

fn read_disk_part(path string, limit int) ?string {
	// Read type and size together. An invalidated part is an ordinary
	// cache miss, even if it disappears while a reader is looking it up.
	if probe_cache_directories {
		if !os.is_file(path) || os.file_size(path) > u64(limit) { return none }
	} else {
		info := os.stat(path) or { return none }
		if info.get_filetype() != .regular || info.size == 0 || info.size > u64(limit) { return none }
	}
	contents := os.read_file(path) or { return none }
	if contents.len == 0 || contents.len > limit { return none }
	return contents
}

// Invalidation removes the commit record first. Readers that already hold a
// record still verify its exact response bytes before using them.
pub fn discard_disk_entry(path string) {
	for suffix in ['.timing.json', '.status', '.url', '.headers.json', ''] {
		os.rm(path + suffix) or {}
	}
}

// Temporary siblings allow independent responses to write in parallel. Only
// publication needs the caller's cancellation gate. Dispose after committing
// or abandoning a prepared response.
pub struct PreparedDiskResponse {
	remove_previous bool
mut:
	path string
	temporary_prefix string
}

// The parent normally exists. Let the first write check it, then retry
// once after mkdir_all (another writer may also have created it).
fn write_disk_part(name string, part string, first bool) ! {
	os.write_file(name, part) or {
		if !first || probe_cache_directories { return err }
		os.mkdir_all(os.dir(name))!
		os.write_file(name, part)!
	}
}

pub fn prepare_disk_response(path string, final_url string, body string, received_response Response, limit int) PreparedDiskResponse {
	response := Response{ ...received_response, headers: storage_headers(received_response.headers) }
	if forbids_storage(response.headers) || has_header(received_response.headers, 'Set-Cookie') {
		return PreparedDiskResponse{path: path, remove_previous: true}
	}
	empty := PreparedDiskResponse{path: path}
	if body.len == 0 || body.len > limit || final_url.len == 0 || final_url.len > limit
		|| response.status < 100 || response.status > 599 { return empty }
	timing := response.timing or { return empty }
	encoded_headers := json2.encode(response.headers, escape_unicode: true)
	status := response.status.str()
	// Decimal strings preserve exact millisecond timestamps in every JSON
	// decoder and avoid generic struct decoding's mutable field metadata.
	record := DiskTimingRecord{
		integrity:     disk_integrity(final_url, status, encoded_headers, body)
		request_time:  timing.request_time.str()
		response_time: timing.response_time.str()
	}
	parts := [body, final_url, encoded_headers, status, json2.encode(record)]!
	if parts.any(it.len == 0 || it.len > limit) { return empty }
	if probe_cache_directories {
		os.mkdir_all(os.dir(path)) or { return empty }
	}
	id := disk_preparation_id.add(1)
	mut prepared := PreparedDiskResponse{
		path: path
		temporary_prefix: '${path}.${os.getpid()}.${time.sys_mono_now()}.${id}.tmp'
	}
	for index, part in parts {
		name := prepared.temporary_prefix + disk_response_parts[index]
		write_disk_part(name, part, index == 0) or {
			prepared.dispose()
			return empty
		}
	}
	return prepared
}

pub fn (mut prepared PreparedDiskResponse) dispose() {
	prepared.path = ''
	if prepared.temporary_prefix == '' { return }
	for suffix in disk_response_parts {
		os.rm(prepared.temporary_prefix + suffix) or {}
	}
	prepared.temporary_prefix = ''
}

pub fn (mut prepared PreparedDiskResponse) publish() bool {
	path := prepared.path
	if path == '' { return false }
	prepared.path = ''
	if prepared.remove_previous {
		discard_disk_entry(path)
		return false
	}
	os.rm(path + '.timing.json') or {}
	os.rm(path + '.status') or {}
	if prepared.temporary_prefix == '' { return false }
	// Commit the receipt last. Concurrent writers can cause a cache miss;
	// readers still reject any body and metadata from different responses.
	for suffix in disk_response_parts {
		// These are siblings with exact file names. A general move probes
		// each destination and can move the file *inside* a directory.
		target := path + suffix
		// A directory at any companion path must never receive a temporary file,
		// regardless of whether directory probing is enabled elsewhere.
		if os.is_dir(target) { return false }
		os.rename(prepared.temporary_prefix + suffix, target) or { return false }
	}
	prepared.temporary_prefix = ''
	return true
}

// Keep the existing on-disk schema and companion names. Only measured
// responses can publish a receipt.
pub fn store_disk_response(path string, final_url string, body string, received_response Response, limit int) bool {
	mut prepared := prepare_disk_response(path, final_url, body, received_response, limit)
	defer { prepared.dispose() }
	return prepared.publish()
}

fn disk_record_fields(encoded string) ?map[string]string {
	value := json2.decode[json2.Any](encoded) or { return none }
	if value !is map[string]json2.Any { return none }
	fields := value as map[string]json2.Any
	mut strings := map[string]string{}
	for key in ['version', 'request_time', 'response_time', 'integrity'] {
		field := fields[key] or { return none }
		if field !is string { return none }
		strings[key] = field as string
	}
	return strings
}

fn disk_headers(encoded string) ?[]Header {
	value := json2.decode[json2.Any](encoded) or { return none }
	if value !is []json2.Any { return none }
	items := value as []json2.Any
	mut headers := []Header{cap: items.len}
	for item in items {
		if item !is map[string]json2.Any { return none }
		fields := item as map[string]json2.Any
		name := fields['name'] or { return none }
		field_value := fields['value'] or { return none }
		if name !is string || field_value !is string { return none }
		headers << Header{ name: name as string, value: field_value as string }
	}
	return headers
}

// A concurrent replacement may yield a cache miss. It must never pair a fresh
// header/timing record with another request's body, status or redirect target.
pub fn read_disk_entry(path string, limit int) ?DiskEntry {
	if limit <= 0 { return none }
	record := disk_record_fields(read_disk_part(path + '.timing.json', limit) or { return none }) or { return none }
	if record['version'] != '1' { return none }
	request_time := strconv.parse_int(record['request_time'], 10, 64) or { return none }
	response_time := strconv.parse_int(record['response_time'], 10, 64) or { return none }
	status := read_disk_part(path + '.status', limit) or { return none }
	code := strconv.parse_int(status, 10, 32) or { return none }
	if code < 100 || code > 599 { return none }
	final_url := read_disk_part(path + '.url', limit) or { return none }
	encoded_headers := read_disk_part(path + '.headers.json', limit) or { return none }
	body := read_disk_part(path, limit) or { return none }
	if record['integrity'] != disk_integrity(final_url, status, encoded_headers, body) {
		return none
	}
	// Validate the original receipt before filtering. Older entries may still
	// contain connection-specific fields, which must not be replayed either.
	received_headers := disk_headers(encoded_headers) or { return none }
	// Preserve the disk cache's refusal of cookie-bearing legacy responses.
	if has_header(received_headers, 'Set-Cookie') { return none }
	headers := storage_headers(received_headers)
	return DiskEntry{
		final_url: final_url
		body:      body
		response:  Response{
			status:  u32(code)
			headers: headers
			timing:  Timing{ request_time: request_time, response_time: response_time }
		}
	}
}
