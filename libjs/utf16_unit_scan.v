module libjs

// First-match scan for one UTF-16 code unit, shared by the string search,
// split and replace paths. Code-unit spans include lone surrogates, so the
// scan compares raw units and never decodes.
//
// The block loop compares eight units at a time and folds the equalities
// into a bit mask. Its fast path has one branch per block instead of one per
// unit, and the fixed inner loop is a straight-line integer compare and
// reduction that compilers auto-vectorize (clang emits pcmpeqw/pmovmskb for
// x86-64 and cmeq/addv for aarch64). The mask only proves that the block
// contains a hit; the ordered re-scan finds the first one.
@[direct_array_access]
fn utf16_find_unit_block(units &u16, start int, end int, needle u16) int {
	mut index := start
	for index + 8 <= end {
		mut hits := u32(0)
		for lane in 0 .. 8 {
			equal := if unsafe { units[index + lane] } == needle { u32(1) } else { u32(0) }
			hits |= equal << lane
		}
		if hits != 0 {
			for lane in 0 .. 8 {
				if unsafe { units[index + lane] } == needle { return index + lane }
			}
		}
		index += 8
	}
	for index < end {
		if unsafe { units[index] } == needle { return index }
		index++
	}
	return -1
}

// Element-at-a-time reference kept for the differential tests.
@[direct_array_access]
fn utf16_find_unit_naive(units &u16, start int, end int, needle u16) int {
	for index := start; index < end; index++ {
		if unsafe { units[index] } == needle { return index }
	}
	return -1
}

// x86-64 uses the SSE2/AVX2 scan from utf16_unit_scan_amd64.h. Other
// architectures keep the element-at-a-time loop: without vectorization the
// block loop measured about 3x slower than this loop on x64 with gcc, and no
// arm64 runtime measurement exists yet. Revisit when the block loop is
// measured on the target.
fn utf16_find_unit(units &u16, start int, end int, needle u16) int {
	$if amd64 {
		if units != unsafe { nil } {
			return C.vox_utf16_find_unit(units, start, end, needle)
		}
	}
	return utf16_find_unit_naive(units, start, end, needle)
}
