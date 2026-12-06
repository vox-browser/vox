module browserjs

import libjs
import os
import platform
import processmetrics
import time

// The helper that completes LibJS code-cache files (libjs/
// code_cache_completion.v): this browser's executable in a private role,
// started by a page that left a job. A lock allows one low-priority helper
// per cache. It processes a bounded batch before replacing its process image.

const code_cache_role = '--vox-complete-code-cache-v1'
const code_cache_inherited_lock_argument = '--inherited-lock'
// Resolve before loading a document or starting worker threads. On macOS the
// executable lookup takes dyld's loader lock, which is shared with dlopen.
const code_cache_executable = os.executable()
// A source that takes longer ends its helper, and its job is not retried.
const code_cache_helper_seconds = 120
const code_cache_helper_batch_size = 16
const code_cache_helper_batch_bytes = u64(128 << 20)
const coalesce_code_cache_helper_jobs = os.getenv('VOX_LIBJS_COALESCE_CODE_CACHE_HELPER_JOBS') != '0'
const code_cache_helper_idle_grace = 120 * time.millisecond
const diagnose_code_cache_helper_batches = os.getenv('VOX_LIBJS_CODE_CACHE_HELPER_DIAGNOSTICS') == '1'

fn C.nice(increment i32) i32
fn C.alarm(seconds u32) u32

pub fn run_code_cache_process_role(arguments []string) ?int {
	if arguments.len < 2 || arguments[1] != code_cache_role { return none }
	$if windows {
		return 2
	} $else {
		inherited_lock := arguments.len == 4 && arguments[3] == code_cache_inherited_lock_argument
		if (arguments.len != 3 && !inherited_lock) || !os.is_dir(arguments[2]) { return 2 }
		return complete_code_cache_directory(arguments[0], arguments[2], inherited_lock)
	}
}

$if !windows {
	#include <sys/file.h>
	#include <fcntl.h>
	#include <unistd.h>
	#include "@DIR/code_cache_process.h"

	fn C.open(&char, i32, ...int) i32
	fn C.flock(i32, i32) i32
	fn C.close(i32) i32
	fn C.vox_code_cache_spawn(&char, &char, &char, &char, i32) i32
	fn C.vox_code_cache_verify_inherited_lock(&char) i32
	fn C.vox_code_cache_wait(i32) i32

	fn code_cache_helper_lock_path(directory string) string {
		return os.join_path(directory, 'helper-work.lock')
	}

	fn try_code_cache_helper_lock(directory string) i32 {
		path := code_cache_helper_lock_path(directory)
		// The file remains in place, so producers and workers lock the same inode
		// even when they open the path concurrently with a worker's exit.
		fd := C.open(&char(path.str), C.O_CREAT | C.O_RDWR | C.O_CLOEXEC, 0o600)
		if fd < 0 { return -1 }
		if C.flock(fd, C.LOCK_EX | C.LOCK_NB) == 0 { return fd }
		C.close(fd)
		return -1
	}

	fn complete_code_cache_helper_job(mut batch libjs.CodeCacheCompletionBatch, allow_wait bool) !bool {
		if batch.complete_next()! { return true }
		if !allow_wait { return false }
		batch.refresh_jobs()
		if batch.complete_next()! { return true }
		// A burst of source completions can leave the queue briefly empty.
		// Keep the lock and compiler for the next arrival in this batch.
		time.sleep(code_cache_helper_idle_grace)
		batch.refresh_jobs()
		return batch.complete_next()
	}

	fn complete_code_cache_directory(executable string, directory string, inherited_lock bool) int {
		// The next image keeps this one's priority.
		if os.getenv('VOX_LIBJS_CODE_CACHE_HELPER') == '' {
			C.nice(10)
			os.setenv('VOX_LIBJS_CODE_CACHE_HELPER', '1', true)
		}
		fd := if inherited_lock {
			path := code_cache_helper_lock_path(directory)
			C.vox_code_cache_verify_inherited_lock(&char(path.str))
		} else {
			try_code_cache_helper_lock(directory)
		}
		if fd < 0 { return if inherited_lock { 2 } else { 0 } }
		C.alarm(code_cache_helper_seconds)
		mut batch := libjs.new_code_cache_completion_batch(directory)
		mut processed := 0
		mut footprint := u64(0)
		for _ in 0 .. code_cache_helper_batch_size {
			C.alarm(code_cache_helper_seconds)
			worked := complete_code_cache_helper_job(mut batch, coalesce_code_cache_helper_jobs && processed > 0) or {
				C.close(fd)
				return 1
			}
			if !worked { break }
			processed++
			// Registry entries keep their source and mappings until exec.
			// An unavailable sample retains one-job memory behavior.
			memory := processmetrics.memory_snapshot()
			if memory.available { footprint = memory.bytes }
			if !memory.available || memory.bytes >= code_cache_helper_batch_bytes { break }
		}
		if diagnose_code_cache_helper_batches {
			eprintln('Vox LibJS bytecode helper batch: ${processed} jobs, ${footprint} B footprint')
		}
		C.close(fd)
		// Check after unlocking. A producer that enqueued work while the lock
		// was held may have skipped spawning its own helper.
		if !libjs.code_cache_completion_has_jobs(directory) { return 0 }
		C.alarm(0)
		path := if code_cache_executable == '' { executable } else { code_cache_executable }
		os.execvp(path, [code_cache_role, directory]) or { return 1 }
		return 1
	}
}

// Starts the helper; one that already runs takes the new jobs too.
fn start_code_cache_helper(directory string) {
	$if windows {
		return
	} $else {
		mut scratch := platform.begin_thread_scratch('LibJS code cache helper lock')
		fd := try_code_cache_helper_lock(directory)
		scratch.finish()
		if fd < 0 { return }
		pid := C.vox_code_cache_spawn(&char(code_cache_executable.str), &char(code_cache_role.str),
			&char(directory.str), &char(code_cache_inherited_lock_argument.str), fd)
		C.close(fd)
		if pid < 0 { return }
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		spawn reap_code_cache_helper(pid)
	}
}

fn reap_code_cache_helper(pid i32) {
	$if !windows { C.vox_code_cache_wait(pid) }
}

fn (mut runtime Runtime) enable_document_code_cache(directory string) ! {
	mut vm := unsafe { &libjs.VM(runtime.agent_vm) }
	vm.enable_code_cache(directory)!
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	owned := directory.clone()
	vm.host_wants_code_cache_completion = fn [owned] () { start_code_cache_helper(owned) }
}
