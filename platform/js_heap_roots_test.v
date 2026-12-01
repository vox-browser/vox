module platform

$if vox_js_heap ? {
	#include "@VMODROOT/platform/js_heap_roots_test.h"

	fn C.vox_js_heap_root_ranges() i64
	fn C.vox_js_heap_roots_test_load() int
	fn C.vox_js_heap_roots_test_keep(value voidptr)
	fn C.vox_js_heap_roots_test_kept() voidptr
}

// libgc aborts at 2048 ranges of static data. A browser process has about a
// thousand from system libraries alone, and AppKit loads more on demand:
// focusing a text field added enough to end the process.
fn test_system_libraries_do_not_fill_the_root_table() {
	$if vox_js_heap ? {
		if js_heap_enter() != 0 { js_heap_leave(1) }
		if !js_heap_enabled() { return }
		before := C.vox_js_heap_root_ranges()
		assert before > 0 && before < 400
		$if macos {
			assert C.vox_js_heap_roots_test_load() > 100
			assert C.vox_js_heap_root_ranges() - before < 40
		}
		assert js_heap_collect() >= 0
	}
}

@[noinline]
fn js_heap_roots_test_allocate() voidptr {
	entered := js_heap_enter()
	mut values := []u64{len: 4096}
	js_heap_leave(entered)
	values[0] = 0x1234567890abcdef
	C.vox_js_heap_roots_test_keep(values.data)
	return js_heap_weak_cell_new(values.data)
}

@[noinline]
fn js_heap_roots_test_clear_stack(depth int) u64 {
	mut words := [512]u64{}
	words[depth % 512] = u64(depth)
	return if depth == 0 { words[0] } else { words[depth % 512] + js_heap_roots_test_clear_stack(depth - 1) }
}

fn test_this_programs_static_data_is_still_scanned() {
	$if vox_js_heap ? {
		if js_heap_enter() != 0 { js_heap_leave(1) }
		if !js_heap_enabled() { return }
		cell := js_heap_roots_test_allocate()
		assert js_heap_roots_test_clear_stack(40) > 0
		js_heap_collect()
		kept := C.vox_js_heap_roots_test_kept()
		assert kept != unsafe { nil } && js_heap_weak_cell_read(cell) == kept
		assert unsafe { *(&u64(kept)) } == 0x1234567890abcdef
	}
}
