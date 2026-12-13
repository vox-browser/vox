// SPDX-License-Identifier: BSD-2-Clause
module libjs

import crypto.rand
import os
import platform

const native_batch_receipt_directory = 'batches-v1'
const native_batch_receipt_header = 'vox-libjs-native-batch-v1'
const native_batch_receipt_limit = 128
const native_batch_receipt_max_bytes = 16384
const native_batch_receipts_disabled = os.getenv('VOX_LIBJS_NATIVE_BATCH_RECEIPTS') == '0'
const native_cache_probe_each_key = os.getenv('VOX_LIBJS_NATIVE_PROBE_EACH_KEY') == '1'
const native_record_directory_snapshot = os.getenv('VOX_LIBJS_NATIVE_RECORD_DIRECTORY_SNAPSHOT') != '0'
const direct_native_receipt_decode = os.getenv('VOX_LIBJS_DIRECT_NATIVE_RECEIPT_DECODE') != '0'

struct NativeBatchReceiptLookup {
mut:
	remaining_misses int
	individual NativeIndividualRecordLookup
}

struct NativeIndividualRecordLookup {
mut:
	remaining_probes int
	empty_directory bool
}

$if test {
	__global native_batch_receipts_disabled_for_test bool
}

fn use_native_batch_receipts() bool {
	$if windows { return false }
	$if test { if native_batch_receipts_disabled_for_test { return false } }
	return !native_batch_receipts_disabled
}

// The publisher installs a whole set of entries at once. The key order is
// also the symbol order in the library, including when another publisher has
// generated an overlapping batch.
fn publish_native_batch_receipt(directory string, abi string, library string, digest string, keys []string) ! {
	if keys.len == 0 || keys.len > native_batch_receipt_limit {
		return error('Invalid native batch receipt size')
	}
	root := os.join_path(directory, native_batch_receipt_directory)
	os.mkdir_all(root)!
	contents := '${native_batch_receipt_header}\n${abi}\n${library}\n${digest}\n${keys.join('\n')}\n'
	path := os.join_path(root, native_cache_digest_string(contents) + '.batch')
	temporary := path + '.' + rand.bytes(16)!.hex() + '.tmp'
	os.write_file(temporary, contents) or {
		os.rm(temporary) or {}
		return err
	}
	os.mv(temporary, path) or {
		os.rm(temporary) or {}
		return err
	}
}

fn (mut cache NativeCodeCache) batch_receipt(key string) ?NativeCacheRecord {
	mut lookup := NativeBatchReceiptLookup{}
	return cache.batch_receipt_in_lookup(key, mut lookup)
}

fn (mut cache NativeCodeCache) batch_receipt_in_lookup(key string, mut lookup NativeBatchReceiptLookup) ?NativeCacheRecord {
	if !use_native_batch_receipts() { return none }
	if record := cache.batch_records[key] { return record }
	// Consecutive idle lookups share the directory check. Start each slice
	// with a fresh lookup and bound even an explicit synchronous flush.
	if lookup.remaining_misses == 0 || native_cache_probe_each_key {
		cache.refresh_batch_receipts()
		lookup.remaining_misses = cold_native_cache_key_batch_size
	}
	lookup.remaining_misses--
	return cache.batch_records[key] or { return none }
}

fn (mut cache NativeCodeCache) individual_record_in_lookup(key string, mut lookup NativeIndividualRecordLookup) bool {
	$if !windows {
		if !cache.individual_records_seen && native_record_directory_snapshot
			&& !native_cache_probe_each_key && use_native_batch_receipts() && key.len == 64 {
			// A legacy publisher can add a record at any time. Recognize the
			// new directory state at the next slice or after 128 probes.
			if lookup.remaining_probes == 0 {
				lookup.empty_directory = cache.individual_record_directory_is_empty()
				lookup.remaining_probes = cold_native_cache_key_batch_size
			}
			lookup.remaining_probes--
			if lookup.empty_directory {
				cache.stats.individual_probes_skipped++
				return false
			}
		}
	}
	return native_cache_record_exists(cache.directory, key)
}

fn (mut cache NativeCodeCache) individual_record_directory_is_empty() bool {
	$if !windows {
		path := &char(cache.directory.str)
		mut before := [7]u64{}
		if C.vox_libjs_native_file_identity(path, &before[0]) != 0 { return false }
		if known := cache.individual_empty_identity {
			if known == before { return true }
		}
		result := C.vox_libjs_native_directory_has_records(path)
		if result == 1 { cache.individual_records_seen = true }
		if result != 0 { return false }
		// An enumeration that races publication cannot establish absence.
		mut after := [7]u64{}
		if C.vox_libjs_native_file_identity(path, &after[0]) != 0 || before != after { return false }
		cache.individual_empty_identity = after
		return true
	}
	return false
}

fn (mut cache NativeCodeCache) refresh_batch_receipts() {
	$if !windows {
		if cache.batch_directory == '' {
			persistent := platform.enter_persistent()
			cache.batch_directory = os.join_path(cache.directory, native_batch_receipt_directory)
			platform.leave_persistent(persistent)
		}
		root := cache.batch_directory
		mut identity := [7]u64{}
		if C.vox_libjs_native_file_identity(&char(root.str), &identity[0]) != 0
			|| identity == cache.batch_identity { return }
		scratch := platform.begin_thread_scratch('LibJS native batch receipts')
		defer { scratch.finish() }
		mut names := os.ls(root) or { return }
		names.sort()
		for name in names {
			if name in cache.batch_files { continue }
			lines := read_native_batch_receipt(root, cache.abi, name) or { continue }
			persistent := platform.enter_persistent()
			library := lines[2].clone()
			digest := lines[3].clone()
			for index, entry in lines[4..] {
				owned_key := entry.clone()
				cache.batch_records[owned_key] = NativeCacheRecord{
					key: owned_key
					abi: cache.abi
					library: library
					library_sha256: digest
					symbol: index
				}
			}
			cache.batch_files[name.clone()] = true
			platform.leave_persistent(persistent)
		}
		cache.batch_identity = identity
	}
}

fn read_native_batch_receipt(directory string, abi string, filename string) ?[]string {
	if !filename.ends_with('.batch') { return none }
	expected := filename.all_before_last('.batch')
	if !valid_native_digest(expected) { return none }
	path := os.join_path(directory, filename)
	if os.file_size(path) > native_batch_receipt_max_bytes { return none }
	contents := os.read_file(path) or { return none }
	return decode_native_batch_receipt(contents, abi, expected)
}

fn decode_native_batch_receipt(contents string, abi string, expected string) ?[]string {
	if contents.len > native_batch_receipt_max_bytes
		|| native_cache_digest_string(contents) != expected { return none }
	lines := if direct_native_receipt_decode {
		native_batch_receipt_lines(contents) or { return none }
	} else {
		contents.split_into_lines()
	}
	if lines.len < 5 || lines.len > 4 + native_batch_receipt_limit
		|| lines[0] != native_batch_receipt_header || lines[1] != abi
		|| !native_lookup_library_name(lines[2]) || !valid_native_digest(lines[3])
		|| !lines[4..].all(valid_native_digest(it)) { return none }
	return lines
}

fn native_batch_receipt_lines(contents string) ?[]string {
	// Keep one writable buffer per receipt. Terminate each line in the copy;
	// the cache still copies retained fields out of the parser's workspace.
	buffer := contents.clone()
	mut bytes := buffer.str
	mut lines := []string{cap: 4 + contents.len / 65}
	mut start := 0
	for end := 0; end < buffer.len; end++ {
		byte := unsafe { bytes[end] }
		if byte != `\n` && byte != `\r` { continue }
		if lines.len == 4 + native_batch_receipt_limit { return none }
		unsafe {
			bytes[end] = 0
			lines << tos(bytes + start, end - start)
			// Consume CRLF as one delimiter, including in mixed input.
			if byte == `\r` && end + 1 < buffer.len && bytes[end + 1] == `\n` { end++ }
		}
		start = end + 1
	}
	if start < buffer.len {
		if lines.len == 4 + native_batch_receipt_limit { return none }
		lines << unsafe { tos(bytes + start, buffer.len - start) }
	}
	return lines
}
