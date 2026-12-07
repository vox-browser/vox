// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const code_cache_publish_mapped = os.getenv('VOX_LIBJS_CODE_CACHE_PUBLISH_MAPPED') != '0'
const code_cache_create_publish_directory_on_miss = os.getenv('VOX_LIBJS_CODE_CACHE_LAZY_PUBLISH_DIRECTORY') != '0'

$if macos || linux {
	#include "@VMODROOT/libjs/code_cache_publish.h"

	fn C.vox_publish_mapped_code_cache(&char, &char, voidptr, uint, &i64, &voidptr) i32
}

// Map the file while it still has its private name. The mapping follows
// the inode through publication and remains valid after a later replacement.
fn publish_mapped_code_cache(path string, bytes []u8) !([]u8, i64) {
	$if macos || linux {
		if !code_cache_create_publish_directory_on_miss {
			os.mkdir_all(os.dir(path))!
			return publish_mapped_code_cache_once(path, bytes)
		}
		if mapped, replaced := publish_mapped_code_cache_once(path, bytes) {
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
		return publish_mapped_code_cache_once(path, bytes)
	} $else {
		return error('mapped code cache publication is unavailable')
	}
}

$if macos || linux {
	fn publish_mapped_code_cache_once(path string, bytes []u8) !([]u8, i64) {
		temporary := path + '.XXXXXX.tmp'
		mut replaced := i64(0)
		mut mapping := voidptr(0)
		status := C.vox_publish_mapped_code_cache(&char(path.str), &char(temporary.str),
			bytes.data, uint(bytes.len), &replaced, &mapping)
		if status != 0 {
			return error_with_code('publishing code cache: ' + os.posix_get_error_msg(status), status)
		}
		return if mapping == unsafe { nil } { []u8{} } else {
			unsafe { mapping.vbytes(bytes.len) }
		}, replaced
	}
}
