module browserjs

import libjs
import os
import os.filelock
import platform

// The helper that completes LibJS code-cache files (libjs/
// code_cache_completion.v): this browser's executable in a private role,
// started by a page that left a job. It handles one source and then replaces
// itself for the next, so that no process keeps the memory of several. A lock
// allows one helper per cache at a time, at a low priority.

const code_cache_role = '--vox-complete-code-cache-v1'
// A source that takes longer ends its helper, and its job is not retried.
const code_cache_helper_seconds = 120

fn C.nice(increment i32) i32
fn C.alarm(seconds u32) u32

pub fn run_code_cache_process_role(arguments []string) ?int {
	if arguments.len < 2 || arguments[1] != code_cache_role { return none }
	$if windows {
		return 2
	} $else {
		if arguments.len != 3 || !os.is_dir(arguments[2]) { return 2 }
		return complete_code_cache_directory(arguments[0], arguments[2])
	}
}

$if !windows {
	fn complete_code_cache_directory(executable string, directory string) int {
		// The next image keeps this one's priority.
		if os.getenv('VOX_LIBJS_CODE_CACHE_HELPER') == '' {
			C.nice(10)
			os.setenv('VOX_LIBJS_CODE_CACHE_HELPER', '1', true)
		}
		C.alarm(code_cache_helper_seconds)
		mut lock_file := filelock.new(os.join_path(directory, 'helper.lock'))
		if !lock_file.try_acquire() { return 0 }
		completed := libjs.complete_next_code_cache_job(directory) or { false }
		lock_file.release()
		if !completed { return 0 }
		C.alarm(0)
		os.execvp(platform_executable_path(executable), [code_cache_role, directory]) or { return 1 }
		return 1
	}
}

fn platform_executable_path(fallback string) string {
	path := os.executable()
	return if path == '' { fallback } else { path }
}

// Starts the helper; one that already runs takes the new jobs too.
fn start_code_cache_helper(directory string) {
	$if windows {
		return
	} $else {
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		mut child := os.new_process(platform_executable_path(''))
		child.set_args([code_cache_role, directory])
		child.run()
		if child.status == .aborted { return }
		spawn reap_code_cache_helper(mut child)
	}
}

fn reap_code_cache_helper(mut child os.Process) {
	child.wait()
	child.close()
}

fn (mut runtime Runtime) enable_document_code_cache(directory string) ! {
	mut vm := unsafe { &libjs.VM(runtime.agent_vm) }
	vm.enable_code_cache(directory)!
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	owned := directory.clone()
	vm.host_wants_code_cache_completion = fn [owned] () { start_code_cache_helper(owned) }
}
