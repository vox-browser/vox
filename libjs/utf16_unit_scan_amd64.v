module libjs

// x86-64 code-unit scans: SSE2 is the x86-64 baseline and AVX2 is selected
// once at runtime when the CPU supports it. The header keeps its own scalar
// tail, so the V-side block loop remains the fallback on every other
// architecture.
#include "@DIR/utf16_unit_scan_amd64.h"

fn C.vox_utf16_find_unit(units &u16, start int, end int, needle u16) int

fn C.vox_utf16_find_unit_avx2_available() int
