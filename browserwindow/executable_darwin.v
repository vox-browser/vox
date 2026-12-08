module browserwindow

#include <mach-o/dyld.h>

fn C._NSGetExecutablePath(&char, &u32) i32

// launch_executable_path follows the path used to start the main executable.
// A bundle update can move and unlink the running image while a replacement
// remains at this path. The path also stays independent of injected libraries.
pub fn launch_executable_path() !string {
	mut size := u32(0)
	C._NSGetExecutablePath(unsafe { nil }, &size)
	if size == 0 { return error('could not determine the Vox launch path') }
	mut path := []u8{len: int(size)}
	if C._NSGetExecutablePath(&char(path.data), &size) != 0 {
		return error('could not read the Vox launch path')
	}
	return unsafe { cstring_to_vstring(&char(path.data)) }
}
