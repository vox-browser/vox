module browserjs

import libjs
import os
import platform
import processmetrics

// The helper that completes LibJS code-cache files (libjs/
// code_cache_completion.v): this browser's executable in a private role,
// started by a page that left a job. A lock allows one low-priority helper
// per cache. It processes a bounded batch before replacing its process image.

const code_cache_role = '--vox-complete-code-cache-v1'
// A source that takes longer ends its helper, and its job is not retried.
const code_cache_helper_seconds = 120
const code_cache_helper_batch_size = 16
const code_cache_helper_batch_bytes = u64(128 << 20)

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
	#include <sys/file.h>
	#include <fcntl.h>
	#include <unistd.h>

	fn C.open(&char, i32, ...int) i32
	fn C.flock(i32, i32) i32
	fn C.close(i32) i32

	fn try_code_cache_helper_lock(directory string) i32 {
		path := os.join_path(directory, 'helper-work.lock')
		// The file remains in place, so probes and workers lock the same inode
		// even when they open the path concurrently with a worker's exit.
		fd := C.open(&char(path.str), C.O_CREAT | C.O_RDWR | C.O_CLOEXEC, 0o600)
		if fd < 0 { return -1 }
		if C.flock(fd, C.LOCK_EX | C.LOCK_NB) == 0 { return fd }
		C.close(fd)
		return -1
	}

	fn complete_code_cache_directory(executable string, directory string) int {
		// The next image keeps this one's priority.
		if os.getenv('VOX_LIBJS_CODE_CACHE_HELPER') == '' {
			C.nice(10)
			os.setenv('VOX_LIBJS_CODE_CACHE_HELPER', '1', true)
		}
		fd := try_code_cache_helper_lock(directory)
		if fd < 0 { return 0 }
		C.alarm(code_cache_helper_seconds)
		mut batch := libjs.new_code_cache_completion_batch(directory)
		for _ in 0 .. code_cache_helper_batch_size {
			C.alarm(code_cache_helper_seconds)
			worked := batch.complete_next() or {
				C.close(fd)
				return 1
			}
			if !worked { break }
			// Registry entries keep their source and mappings until exec.
			// An unavailable sample retains one-job memory behavior.
			memory := processmetrics.memory_snapshot()
			if !memory.available || memory.bytes >= code_cache_helper_batch_bytes { break }
		}
		C.close(fd)
		// Check after unlocking. A producer that enqueued work while the lock
		// was held may have skipped spawning its own helper.
		if !libjs.code_cache_completion_has_jobs(directory) { return 0 }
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
		mut scratch := platform.begin_thread_scratch('LibJS code cache helper lock probe')
		fd := try_code_cache_helper_lock(directory)
		scratch.finish()
		if fd < 0 { return }
		C.close(fd)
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
