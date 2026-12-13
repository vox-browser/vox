// libVoxSnapshotDeflate.dylib: the snapshot PNG compression service.
//
// native/include/native_snapshot_png_opaque_darwin.h loads this library on
// its first opaque snapshot and looks up both entry points. The repeated-pixel
// codec covers typical page captures; libdeflate's zlib stream covers the rest
// when the parallel zlib bands decline. libdeflate is linked statically from
// tools/build_snapshot_deflate.py and none of its symbols are exported.
#include <cstdlib>
#include <libdeflate.h>
#include "include/native_snapshot_pixel_runs.h"

extern "C" __attribute__((visibility("default")))
size_t ladybird_v_snapshot_compress_zlib(void const* input, size_t size,
    void* output, size_t capacity)
{
    if (!input || !output || !size || size > 64 * 1024 * 1024 || !capacity) return 0;
    if (!std::getenv("VOX_DISABLE_PIXEL_RUN_PNG")) {
        if (size_t written = vox_snapshot_pixel_runs::compress(input, size, output, capacity)) return written;
    }
    auto* compressor = libdeflate_alloc_compressor(1);
    if (!compressor) return 0;
    size_t written = libdeflate_zlib_compress(compressor, input, size, output, capacity);
    libdeflate_free_compressor(compressor);
    return written;
}

// The same repeated-pixel stream for PNG rows with filter type zero, read
// from a pitched image. Returns 0 when that codec declines.
extern "C" __attribute__((visibility("default")))
size_t ladybird_v_snapshot_compress_png_rows(void const* image, size_t row_bytes, size_t height,
    size_t pitch, void* output, size_t capacity)
{
    if (std::getenv("VOX_DISABLE_PIXEL_RUN_PNG")) return 0;
    return vox_snapshot_pixel_runs::compress_rows(image, row_bytes, height, pitch, output, capacity);
}
