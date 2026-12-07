// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const code_cache_publish_mapped = os.getenv('VOX_LIBJS_CODE_CACHE_PUBLISH_MAPPED') != '0'
const code_cache_create_publish_directory_on_miss = os.getenv('VOX_LIBJS_CODE_CACHE_LAZY_PUBLISH_DIRECTORY') != '0'
const code_cache_gather_payload = os.getenv('VOX_LIBJS_CODE_CACHE_GATHER_PAYLOAD') != '0'

$if macos || linux {
	#include "@VMODROOT/libjs/code_cache_publish.h"

	@[typedef]
	struct C.VoxCodeCachePart {
		data &u8
		size uint
	}

	fn C.vox_publish_mapped_code_cache(&char, &char, &C.VoxCodeCachePart, uint, uint, &i64, &voidptr) i32
}

// Map the file while it still has its private name. The mapping follows
// the inode through publication and remains valid after a later replacement.
fn publish_mapped_code_cache(path string, bytes []u8) !([]u8, i64) {
	return publish_encoded_code_cache(path, &EncodedCodeCache{bytes: bytes, size: bytes.len})
}

fn publish_encoded_code_cache(path string, encoded &EncodedCodeCache) !([]u8, i64) {
	$if macos || linux {
		if encoded.spans.len == 0 {
			part := C.VoxCodeCachePart{data: unsafe { &u8(encoded.bytes.data) }, size: uint(encoded.size)}
			return publish_code_cache_parts(path, &part, 1, encoded.size)
		}
		parts := encoded.file_parts()
		mut chunks := []C.VoxCodeCachePart{cap: parts.len}
		for part in parts {
			chunks << C.VoxCodeCachePart{data: unsafe { &u8(part.data) }, size: uint(part.len)}
		}
		return publish_code_cache_parts(path, unsafe { &C.VoxCodeCachePart(chunks.data) }, chunks.len, encoded.size)
	} $else {
		return error('mapped code cache publication is unavailable')
	}
}

$if macos || linux {
	fn publish_code_cache_parts(path string, parts &C.VoxCodeCachePart, count int, size int) !([]u8, i64) {
		if !code_cache_create_publish_directory_on_miss {
			os.mkdir_all(os.dir(path))!
			return publish_mapped_code_cache_once(path, parts, count, size)
		}
		if mapped, replaced := publish_mapped_code_cache_once(path, parts, count, size) {
			return mapped, replaced
		} else {
			if !os.is_not_exist(err) { return err }
		}
		// A missing shard usually has an existing parent. Use the same
		// pathname as publication, and create ancestors if the root is new.
		shard := os.dir(path)
		if report_syntax_release { eprintln('LibJS code cache: creating a missing publication directory') }
		if unsafe { C.mkdir(&char(shard.str), 0o777) } != 0 && C.errno != os.error_code_exist {
			os.mkdir_all(shard)!
		}
		return publish_mapped_code_cache_once(path, parts, count, size)
	}

	fn publish_mapped_code_cache_once(path string, parts &C.VoxCodeCachePart, count int, size int) !([]u8, i64) {
		temporary := path + '.XXXXXX.tmp'
		mut replaced := i64(0)
		mut mapping := voidptr(0)
		status := C.vox_publish_mapped_code_cache(&char(path.str), &char(temporary.str),
			parts, uint(count), uint(size), &replaced, &mapping)
		if status != 0 {
			return error_with_code('publishing code cache: ' + os.posix_get_error_msg(status), status)
		}
		return if mapping == unsafe { nil } { []u8{} } else {
			unsafe { mapping.vbytes(size) }
		}, replaced
	}
}
