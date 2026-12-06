// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const code_cache_publish_mapped = os.getenv('VOX_LIBJS_CODE_CACHE_PUBLISH_MAPPED') != '0'

$if macos || linux {
	#include "@VMODROOT/libjs/code_cache_publish.h"

	fn C.vox_publish_mapped_code_cache(&char, &char, voidptr, uint, &i64, &voidptr) i32
}

// Map the file while it still has its private name. The mapping follows
// the inode through publication and remains valid after a later replacement.
fn publish_mapped_code_cache(path string, bytes []u8) !([]u8, i64) {
	$if macos || linux {
		temporary := path + '.XXXXXX.tmp'
		mut replaced := i64(0)
		mut mapping := voidptr(0)
		status := C.vox_publish_mapped_code_cache(&char(path.str), &char(temporary.str),
			bytes.data, uint(bytes.len), &replaced, &mapping)
		if status != 0 {
			return error('publishing code cache: ' + os.posix_get_error_msg(status))
		}
		return if mapping == unsafe { nil } { []u8{} } else {
			unsafe { mapping.vbytes(bytes.len) }
		}, replaced
	} $else {
		return error('mapped code cache publication is unavailable')
	}
}
