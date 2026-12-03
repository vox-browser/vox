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
	assert cache.batch_receipt(first) == none
	publish_native_batch_receipt(directory, abi, library, digest, [second, first])!
	first_record := cache.batch_receipt(first) or { panic('missing published entry') }
	second_record := cache.batch_receipt(second) or { panic('missing published entry') }
	assert first_record.symbol == 1
	assert second_record.symbol == 0
	assert cache.batch_receipt(third) == none
	publish_native_batch_receipt(directory, abi, library, digest, [third])!
	third_record := cache.batch_receipt(third) or { panic('missing sibling entry') }
	assert third_record.symbol == 0
	assert cache.batch_files.len == 2
	assert cache.batch_records.len == 3
	scratch := platform.begin_thread_scratch('overwrite receipt input buffers')
	_ := []u8{len: 1024 * 1024, init: 0xa5}
	scratch.finish()
	restored := cache.batch_receipt(first) or { panic('missing retained entry') }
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
	assert cache.batch_receipt(key) == none
	assert cache.batch_receipt(wrong_key) == none
	assert cache.batch_records.len == 0
	publish_native_batch_receipt(directory, abi, library, digest, [key])!
	assert cache.batch_receipt(key) != none
}
