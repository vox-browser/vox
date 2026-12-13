// SPDX-License-Identifier: BSD-2-Clause
module libjs

import hash
import os

#include "@DIR/code_cache_checksum.h"

fn C.vox_libjs_code_cache_checksum(bytes &u8, length u64, seed u64) u64

const batch_code_cache_checksum = os.getenv('VOX_LIBJS_CODE_CACHE_BATCH_CHECKSUM') != '0'

fn code_cache_checksum(bytes &u8, length u64) u64 {
	$if little_endian {
		if batch_code_cache_checksum && length >= 8 {
			return C.vox_libjs_code_cache_checksum(bytes, length, code_cache_hash_seed)
		}
	}
	return hash.wyhash_c(bytes, length, code_cache_hash_seed)
}
