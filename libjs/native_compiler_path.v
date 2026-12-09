// SPDX-License-Identifier: BSD-2-Clause
@[has_globals]
module libjs

import os
import platform
import sync

// Same-binary control: every native batch searches PATH for its compiler.
const native_compiler_path_lookup_uncached = os.getenv('VOX_LIBJS_NATIVE_COMPILER_PATH_UNCACHED') == '1'

__global native_compiler_paths_lock = sync.new_mutex()
__global native_compiler_paths = map[string]string{}

// The absolute path of `compiler` as found on PATH, or '' when it is not
// there. Each native cache batch asks for it, and the search stats every PATH
// directory; PATH and the compiler do not change while the process runs, so
// the answer for each spelling is remembered.
fn resolved_native_compiler_path(compiler string) string {
	if native_compiler_path_lookup_uncached {
		return os.find_abs_path_of_executable(compiler) or { '' }
	}
	native_compiler_paths_lock.lock()
	defer { native_compiler_paths_lock.unlock() }
	if path := native_compiler_paths[compiler] { return path }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	resolved := (os.find_abs_path_of_executable(compiler) or { '' }).clone()
	native_compiler_paths[compiler.clone()] = resolved
	return resolved
}
