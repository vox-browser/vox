module libjs

import os
import platform
import rand
import time

@[heap]
struct NativeCompletionProbe {
mut:
	calls   int
	thread  u64
	failure string
}

fn test_native_batch_completion_installs_on_the_origin_thread_without_polling() {
	$if macos || linux || windows {
		check_native_batch_notification(false)!
	}
}

fn test_cancelled_native_batch_notification_leaves_the_result_available_to_polling() {
	$if macos || linux || windows {
		check_native_batch_notification(true)!
	}
}

fn check_native_batch_notification(cancel bool) ! {
	tmp := os.getenv('TMPDIR')
	directory := os.join_path(if tmp == '' { os.temp_dir() } else { tmp }, 'vox-native-notification-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_native_code_cache(directory, 'clang')!
	defer { vm.close_native_code() or {} }
	mut script := Script.parse('function add(a,b){return a+b} add(40,2)', vm.realm(),
		'native-notification.js', unsafe { nil })!
	assert vm.run(mut script)!.as_i32() == 42
	assert vm.native_code_cache_stats().compiled_executables == 0
	origin := platform.native_thread_identity()
	// The callback can run without making another call through the VM's
	// public polling API on the test thread.
	owner := vm
	mut probe := &NativeCompletionProbe{}
	callback := fn [owner, probe] () {
		mut ready_vm := unsafe { &VM(owner) }
		mut result := unsafe { &NativeCompletionProbe(probe) }
		result.calls++
		result.thread = platform.native_thread_identity()
		finished := ready_vm.poll_background_native_cache_batch() or {
			result.failure = err.msg().clone()
			return
		}
		if !finished { result.failure = 'Batch was not ready' }
	}
	vm.start_background_native_cache_batch(on_ready: callback)!
	assert vm.has_background_native_cache_batch()
	defer {
		if !cancel {
			vm.cancel_native_cache_batch_notification()
			platform.release_closure(voidptr(callback))
		}
	}
	deadline := time.sys_mono_now() + 6 * time.second
	if cancel {
		vm.cancel_native_cache_batch_notification()
		platform.release_closure(voidptr(callback))
		for time.sys_mono_now() < deadline {
			platform.pump_native_events(0.01)
			if vm.poll_background_native_cache_batch()! { break }
		}
		assert probe.calls == 0
	} else {
		for probe.calls == 0 && time.sys_mono_now() < deadline {
			platform.pump_native_events(0.01)
		}
		assert probe.calls == 1 && probe.thread == origin && probe.failure == ''
	}
	assert !vm.has_background_native_cache_batch()
	assert vm.native_code_cache_stats().compiled_executables > 0
	vm.diagnose_native_code(true)!
	assert vm.run(mut script)!.as_i32() == 42
	activity := vm.diagnose_native_code(false)!
	assert activity.entries > 0 && activity.fast_steps > 0
}
