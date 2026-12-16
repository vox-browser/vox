module browserwindow

import sokol.sapp

#flag windows -lcomctl32
#include "@VMODROOT/browserwindow/frame_windows.h"

fn C.vox_current_virtual_key() u32
fn C.VkKeyScanW(u16) i16

pub fn current_key_is_plus(shift bool) bool {
	return windows_plus_key(C.vox_current_virtual_key(), C.VkKeyScanW(u16(`+`)), shift)
}

fn C.vox_install_frame(voidptr, i32)
fn C.vox_update_frame(voidptr, f64, f64, f64, f64) bool

pub fn install_frame(min_width int) {
	C.vox_install_frame(sapp.win32_get_hwnd(), i32(min_width))
}

pub fn update_frame(left f64, right f64, height f64, width f64) bool {
	if !sapp.isvalid() { return false }
	return C.vox_update_frame(sapp.win32_get_hwnd(), left, right, height, width)
}
