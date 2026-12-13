module libjs

// Vox requires Windows 10. MSYS2's MINGW64 headers default to Windows 7
// (0x601), which hides Windows 8's GetCurrentThreadStackLimits.
#flag windows -D_WIN32_WINNT=0x0A00 -DWINVER=0x0A00
#include <windows.h>

fn C.GetCurrentThreadStackLimits(low &uint, high &uint)

fn native_stack_bounds() (uint, uint) {
	mut low := uint(0)
	mut high := uint(0)
	C.GetCurrentThreadStackLimits(&low, &high)
	return low, high - low
}
