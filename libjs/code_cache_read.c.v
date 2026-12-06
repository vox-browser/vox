// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const code_cache_map_open_file = os.getenv('VOX_LIBJS_CODE_CACHE_MAP_OPEN_FILE') != '0'

$if macos || linux {
	#include "@VMODROOT/libjs/code_cache_read.h"

	fn C.vox_open_code_cache(&char, &voidptr, &uint, &i32) i32
	fn C.vox_discard_code_cache(voidptr, uint, i32)
	fn C.futimens(i32, voidptr) i32
}

struct CodeCacheReadView {
	bytes  []u8
	fd     i32 = -1
	mapped i32
}

fn open_code_cache_view(path string) ?CodeCacheReadView {
	$if macos || linux {
		mut bytes := voidptr(0)
		mut length := uint(0)
		mut mapped := i32(0)
		fd := C.vox_open_code_cache(&char(path.str), &bytes, &length, &mapped)
		if fd < 0 { return none }
		return CodeCacheReadView{
			bytes: unsafe { bytes.vbytes(int(length)) }
			fd: fd
			mapped: mapped
		}
	} $else {
		return none
	}
}

fn (view CodeCacheReadView) discard() {
	$if macos || linux {
		if view.fd >= 0 {
			C.vox_discard_code_cache(view.bytes.data, uint(view.bytes.len), view.mapped)
		}
	}
}

fn (view CodeCacheReadView) close() {
	$if macos || linux {
		if view.fd >= 0 { C.close(view.fd) }
	}
}

fn (view CodeCacheReadView) touch() {
	$if macos || linux {
		C.futimens(view.fd, unsafe { nil })
	}
}
