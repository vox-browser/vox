// SPDX-License-Identifier: BSD-2-Clause
module libjs

import dl
import os
import platform
import rand

fn test_native_batch_receipts_preserve_symbol_order_and_refresh_after_publication() {
	if !use_native_batch_receipts() { return }
	directory := os.join_path(os.temp_dir(), 'vox-native-receipts-' + rand.uuid_v4())
	os.mkdir_all(directory)!
	defer { os.rmdir_all(directory) or {} }
	abi := 'a'.repeat(64)
	digest := 'd'.repeat(64)
	library := 'e'.repeat(64) + dl.dl_ext
	first := '1'.repeat(64)
	second := '2'.repeat(64)
	third := '3'.repeat(64)
	mut cache := NativeCodeCache{directory: directory, abi: abi}
	mut lookup := NativeBatchReceiptLookup{}
	assert cache.batch_receipt_in_lookup(first, mut lookup) == none
	publish_native_batch_receipt(directory, abi, library, digest, [second, first])!
	lookup = NativeBatchReceiptLookup{}
	first_record := cache.batch_receipt_in_lookup(first, mut lookup) or { panic('missing published entry') }
	second_record := cache.batch_receipt_in_lookup(second, mut lookup) or { panic('missing published entry') }
	assert first_record.symbol == 1
	assert second_record.symbol == 0
	assert cache.batch_receipt_in_lookup(third, mut lookup) == none
	publish_native_batch_receipt(directory, abi, library, digest, [third])!
	if !native_cache_probe_each_key {
		for lookup.remaining_misses > 0 {
			assert cache.batch_receipt_in_lookup(third, mut lookup) == none
		}
	}
	third_record := cache.batch_receipt_in_lookup(third, mut lookup) or { panic('missing sibling entry') }
	assert third_record.symbol == 0
	assert cache.batch_files.len == 2
	assert cache.batch_records.len == 3
	scratch := platform.begin_thread_scratch('overwrite receipt input buffers')
	_ := []u8{len: 1024 * 1024, init: 0xa5}
	scratch.finish()
	restored := cache.batch_receipt_in_lookup(first, mut lookup) or { panic('missing retained entry') }
	assert restored.key == first && restored.library == library && restored.library_sha256 == digest
}

fn test_native_batch_receipts_ignore_truncation_wrong_identity_and_partial_publish() {
	if !use_native_batch_receipts() { return }
	directory := os.join_path(os.temp_dir(), 'vox-native-receipts-' + rand.uuid_v4())
	root := os.join_path(directory, native_batch_receipt_directory)
	os.mkdir_all(root)!
	defer { os.rmdir_all(directory) or {} }
	abi := 'a'.repeat(64)
	digest := 'd'.repeat(64)
	library := 'e'.repeat(64) + dl.dl_ext
	key := '1'.repeat(64)
	contents := '${native_batch_receipt_header}\n${abi}\n${library}\n${digest}\n${key}\n'
	name := native_cache_digest_string(contents) + '.batch'
	wrong_key := '2'.repeat(64)
	publish_native_batch_receipt(directory, 'b'.repeat(64), library, digest, [wrong_key])!
	os.write_file(os.join_path(root, name + '.tmp'), contents)!
	os.write_file(os.join_path(root, name), contents[..contents.len - 8])!
	mut cache := NativeCodeCache{directory: directory, abi: abi}
	mut lookup := NativeBatchReceiptLookup{}
	assert cache.batch_receipt_in_lookup(key, mut lookup) == none
	assert cache.batch_receipt_in_lookup(wrong_key, mut lookup) == none
	assert cache.batch_records.len == 0
	publish_native_batch_receipt(directory, abi, library, digest, [key])!
	lookup = NativeBatchReceiptLookup{}
	assert cache.batch_receipt_in_lookup(key, mut lookup) != none
}

fn test_individual_native_receipt_lookup_handles_missing_files_and_directories() {
	directory := os.join_path(os.temp_dir(), 'vox-native-individual-' + rand.uuid_v4())
	os.mkdir_all(directory)!
	defer { os.rmdir_all(directory) or {} }
	key := '1'.repeat(64)
	path := os.join_path(directory, key + '.json')
	assert !native_cache_record_exists(directory, key)
	os.mkdir(path)!
	assert !native_cache_record_exists(directory, key)
	os.rmdir(path)!
	os.write_file(path, '{}')!
	assert native_cache_record_exists(directory, key)
	assert native_cache_record_exists(directory + os.path_separator, key)
	$if !windows {
		alias := '2'.repeat(64)
		os.symlink(path, os.join_path(directory, alias + '.json'))!
		assert native_cache_record_exists(directory, alias)
		os.rm(path)!
		assert !native_cache_record_exists(directory, alias)
	}
}

fn test_empty_individual_record_snapshot_expires_and_detects_sibling_publication() {
	directory := os.join_path(os.temp_dir(), 'vox-native-legacy-snapshot-' + rand.uuid_v4())
	os.mkdir_all(directory)!
	defer { os.rmdir_all(directory) or {} }
	key := '1'.repeat(64)
	mut cache := NativeCodeCache{directory: directory}
	mut lookup := NativeIndividualRecordLookup{}
	assert !cache.individual_record_in_lookup(key, mut lookup)

	temporary := os.join_path(directory, key + '.tmp')
	path := os.join_path(directory, key + '.json')
	os.write_file(temporary, '{}')!
	os.mv(temporary, path)!
	if native_record_directory_snapshot && !native_cache_probe_each_key && use_native_batch_receipts() {
		for _ in 1 .. cold_native_cache_key_batch_size {
			assert !cache.individual_record_in_lookup(key, mut lookup)
		}
		assert cache.stats.individual_probes_skipped == cold_native_cache_key_batch_size
		mut next_slice := NativeIndividualRecordLookup{}
		assert cache.individual_record_in_lookup(key, mut next_slice)
		assert cache.individual_records_seen
		os.mv(path, os.join_path(directory, key + '.JSON'))!
		mut uncached := NativeCodeCache{directory: directory}
		assert !uncached.individual_record_directory_is_empty()
		assert uncached.individual_records_seen
		os.mv(os.join_path(directory, key + '.JSON'), path)!
	} else {
		assert cache.stats.individual_probes_skipped == 0
	}
	assert cache.individual_record_in_lookup(key, mut lookup)
}
