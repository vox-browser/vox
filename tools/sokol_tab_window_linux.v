// Run under a native Wayland compositor with -d sokol_wayland, or under X11
// without it. Exercise the tab host decision with a live Sokol window.
module main

import sokol.sapp

#include "@VMODROOT/native/include/native_browser_tab_process_linux.h"

fn C.vox_tab_x11_available(voidptr, uint) i32
fn C.vox_tab_x11_frame(voidptr, uint, &f64)

struct Probe {
mut:
	checked bool
}

fn check_tab_window(mut probe Probe) {
	assert sapp.isvalid()
	display := sapp.x11_get_display()
	window := uint(sapp.x11_get_window())
	available := C.vox_tab_x11_available(display, window) != 0
	mut frame := [4]f64{}
	C.vox_tab_x11_frame(display, window, &frame[0])
	$if sokol_wayland ? {
		assert !available
		assert frame[2] == 0 && frame[3] == 0
	} $else {
		assert available
		assert frame[2] > 0 && frame[3] > 0
	}
	probe.checked = true
	println('Sokol tab window checked, X11 available: ${available}')
	sapp.quit()
}

fn main() {
	mut probe := Probe{}
	sapp.run(
		width:             320
		height:            200
		frame_userdata_cb: check_tab_window
		user_data:         &probe
	)
	assert probe.checked
}
