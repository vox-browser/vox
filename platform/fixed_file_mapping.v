module platform

#include "@DIR/fixed_file_mapping.h"

fn C.vox_map_file_at(path &char, address u64, size &u64) voidptr
fn C.vox_unmap_file(start voidptr, size u64)

// Maps a whole file at `address`, so that records in it can point to each
// other. Its clean pages belong to the system's file cache, and a write would
// only change this process's copy of a page. Empty when the file or the
// address is unavailable.
pub fn map_file_at(path string, address u64) []u8 {
	mut size := u64(0)
	start := C.vox_map_file_at(&char(path.str), address, &size)
	if start == unsafe { nil } { return []u8{} }
	return unsafe { (&u8(start)).vbytes(int(size)) }
}

pub fn unmap_file(bytes []u8) {
	if bytes.len > 0 { C.vox_unmap_file(bytes.data, u64(bytes.len)) }
}
