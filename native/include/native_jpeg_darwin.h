#ifndef VOX_NATIVE_JPEG_DARWIN_H
#define VOX_NATIVE_JPEG_DARWIN_H

#include <CoreGraphics/CoreGraphics.h>
#include <dispatch/dispatch.h>
#include <dlfcn.h>
#include <limits.h>
#include <mach/mach.h>
#include <mach/mach_vm.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../../platform/native_state.h"

// Chromium decodes JPEG through libjpeg-turbo with its default islow IDCT and
// fancy chroma upsampling. TurboJPEG's default decompression uses the same
// settings, so Chromium-policy documents decode JPEG pixels with it instead of
// stb_image, whose integer IDCT and upsampling differ by a few levels.
typedef void *(*VoxTjInitDecompress)(void);
typedef int (*VoxTjDecompressHeader3)(void *, const unsigned char *, unsigned long,
    int *, int *, int *, int *);
typedef int (*VoxTjDecompress2)(void *, const unsigned char *, unsigned long,
    unsigned char *, int, int, int, int, int);
typedef int (*VoxTjDestroy)(void *);
typedef int (*VoxTjDecompressToYUVPlanes)(void *, const unsigned char *, unsigned long,
    unsigned char **, int, int *, int, int);

VOX_NATIVE_STATE VoxTjInitDecompress tj_init_decompress;
VOX_NATIVE_STATE VoxTjDecompressHeader3 tj_decompress_header;
VOX_NATIVE_STATE VoxTjDecompress2 tj_decompress;
VOX_NATIVE_STATE VoxTjDestroy tj_destroy;
VOX_NATIVE_STATE VoxTjDecompressToYUVPlanes tj_decompress_to_yuv_planes;
VOX_NATIVE_STATE dispatch_once_t native_jpeg_decoder_once;

static void native_load_jpeg_decoder(void)
{
    dispatch_once(&native_jpeg_decoder_once, ^{
        const char *names[] = { "@rpath/libturbojpeg.0.dylib", "libturbojpeg.0.dylib",
            "/opt/homebrew/opt/jpeg-turbo/lib/libturbojpeg.0.dylib",
            "/usr/local/opt/jpeg-turbo/lib/libturbojpeg.0.dylib" };
        for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); ++i) {
            void *library = dlopen(names[i], RTLD_LAZY | RTLD_LOCAL);
            if (!library) continue;
            tj_init_decompress = (VoxTjInitDecompress)dlsym(library, "tjInitDecompress");
            tj_decompress_header = (VoxTjDecompressHeader3)dlsym(library, "tjDecompressHeader3");
            tj_decompress = (VoxTjDecompress2)dlsym(library, "tjDecompress2");
            tj_destroy = (VoxTjDestroy)dlsym(library, "tjDestroy");
            tj_decompress_to_yuv_planes = (VoxTjDecompressToYUVPlanes)dlsym(library,
                "tjDecompressToYUVPlanes");
            if (tj_init_decompress && tj_decompress_header && tj_decompress && tj_destroy) break;
            dlclose(library);
            tj_init_decompress = NULL;
            tj_decompress_header = NULL;
            tj_decompress = NULL;
            tj_destroy = NULL;
        }
    });
}

// An embedded ICC profile needs the existing color-managed decoder.
static int native_jpeg_has_color_profile(const uint8_t *bytes, size_t length)
{
    size_t offset = 2;
    while (offset + 4 <= length && bytes[offset] == 0xFF) {
        uint8_t marker = bytes[offset + 1];
        if (marker == 0xDA || marker == 0xD9) break;
        size_t segment = ((size_t)bytes[offset + 2] << 8) | bytes[offset + 3];
        if (segment < 2 || offset + 2 + segment > length) break;
        if (marker == 0xE2 && segment >= 14 && !memcmp(bytes + offset + 4, "ICC_PROFILE", 12))
            return 1;
        offset += 2 + segment;
    }
    return 0;
}

static void *native_open_jpeg_rgba(const uint8_t *bytes, size_t length,
    int *width, int *height)
{
    if (!bytes || length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8 || bytes[2] != 0xFF
        || length > ULONG_MAX || native_jpeg_has_color_profile(bytes, length)) return NULL;
    native_load_jpeg_decoder();
    if (!tj_init_decompress) return NULL;
    void *handle = tj_init_decompress();
    if (!handle) return NULL;
    int w = 0, h = 0, subsampling = 0, colorspace = 0;
    // TJCS_RGB = 0, TJCS_YCbCr = 1, TJCS_GRAY = 2; CMYK and YCCK stay native.
    if (!tj_decompress_header(handle, bytes, (unsigned long)length, &w, &h, &subsampling,
            &colorspace) && w > 0 && h > 0 && colorspace <= 2 && w <= INT_MAX / 4
        && (size_t)w * h <= INT_MAX / 4) {
        *width = w;
        *height = h;
        return handle;
    }
    tj_destroy(handle);
    return NULL;
}

static bool native_read_jpeg_rgba(void *handle, const uint8_t *bytes, size_t length,
    uint8_t *pixels, int width, int height)
{
    // TJPF_RGBA = 7 with default flags: no fast upsampling or fast IDCT.
    return tj_decompress(handle, bytes, (unsigned long)length, pixels, width,
        width * 4, height, 7, 0) == 0;
}

// Image cache IDs can keep these addresses as long as the native window lives.
// Bound the extra compressed storage and keep decoded addresses stable across
// kernel eviction. Quartz providers pin the rows even after the draw returns.
enum {
    NATIVE_PAINT_JPEG_SLOTS = 16,
    NATIVE_PAINT_JPEG_MIN_BYTES = 4 * 1024 * 1024,
    NATIVE_PAINT_JPEG_MAX_BYTES = 64 * 1024 * 1024,
    NATIVE_PAINT_JPEG_ENCODED_BUDGET = 8 * 1024 * 1024,
};

typedef struct NativePaintJpeg {
    uint8_t *pixels;
    uint8_t *encoded;
    size_t encoded_size;
    int width, height;
    bool idle, valid;
    _Atomic unsigned readers;
} NativePaintJpeg;

VOX_NATIVE_STATE NativePaintJpeg native_paint_jpegs[NATIVE_PAINT_JPEG_SLOTS];
VOX_NATIVE_STATE size_t native_paint_jpeg_count, native_paint_jpeg_encoded_bytes;

static NativePaintJpeg *native_find_paint_jpeg(const uint8_t *pixels)
{
    for (size_t i = 0; i < native_paint_jpeg_count; ++i) {
        if (native_paint_jpegs[i].pixels == pixels) return &native_paint_jpegs[i];
    }
    return NULL;
}

// Returns tightly packed, top-down, opaque RGBA rows. Paint callers can take
// the registered rows directly. Other callers keep the ordinary malloc ABI.
static uint8_t *native_decode_jpeg_rgba_limited(const uint8_t *bytes, size_t length,
    int *width, int *height, int *pitch, int *cached, size_t decoded_limit)
{
    *width = *height = *pitch = 0;
    if (cached) *cached = 0;
    int w, h;
    void *handle = native_open_jpeg_rgba(bytes, length, &w, &h);
    if (!handle) return NULL;

    size_t size = (size_t)w * h * 4;
    if (size > decoded_limit) {
        tj_destroy(handle);
        return NULL;
    }
    uint8_t *pixels = NULL;
    mach_vm_address_t mapping = 0;
    uint8_t *encoded = NULL;
    if (cached && pthread_main_np() && size >= NATIVE_PAINT_JPEG_MIN_BYTES
        && size <= NATIVE_PAINT_JPEG_MAX_BYTES
        && native_paint_jpeg_count < NATIVE_PAINT_JPEG_SLOTS
        && length <= NATIVE_PAINT_JPEG_ENCODED_BUDGET - native_paint_jpeg_encoded_bytes
        && !getenv("VOX_DISABLE_RECLAIMABLE_JPEG")) {
        encoded = malloc(length);
        if (encoded && mach_vm_allocate(mach_task_self(), &mapping, size,
                VM_FLAGS_ANYWHERE | VM_FLAGS_PURGABLE) == KERN_SUCCESS) {
            pixels = (uint8_t *)(uintptr_t)mapping;
        } else {
            free(encoded);
            encoded = NULL;
        }
    }
    if (!pixels) pixels = malloc(size);
    bool decoded = pixels && native_read_jpeg_rgba(handle, bytes, length, pixels, w, h);
    tj_destroy(handle);
    if (!decoded) {
        if (encoded) {
            mach_vm_deallocate(mach_task_self(), mapping, size);
            free(encoded);
        } else {
            free(pixels);
        }
        return NULL;
    }

    if (encoded) {
        memcpy(encoded, bytes, length);
        NativePaintJpeg *entry = &native_paint_jpegs[native_paint_jpeg_count++];
        entry->pixels = pixels;
        entry->encoded = encoded;
        entry->encoded_size = length;
        entry->width = w;
        entry->height = h;
        entry->valid = true;
        atomic_init(&entry->readers, 0);
        native_paint_jpeg_encoded_bytes += length;
        *cached = 1;
    }
    *width = w; *height = h; *pitch = w * 4;
    return pixels;
}

static uint8_t *native_decode_jpeg_rgba_with_owner(const uint8_t *bytes, size_t length,
    int *width, int *height, int *pitch, int *cached)
{
    return native_decode_jpeg_rgba_limited(bytes, length, width, height, pitch, cached, SIZE_MAX);
}

static uint8_t *native_decode_jpeg_thumbnail(const uint8_t *bytes, size_t length,
    int *width, int *height, int *pitch, size_t decoded_limit)
{
    return native_decode_jpeg_rgba_limited(bytes, length, width, height, pitch, NULL, decoded_limit);
}

static uint8_t *native_decode_jpeg_rgba(const uint8_t *bytes, size_t length,
    int *width, int *height, int *pitch)
{
    return native_decode_jpeg_rgba_with_owner(bytes, length, width, height, pitch, NULL);
}

static bool native_activate_paint_jpeg(NativePaintJpeg *entry)
{
    if (entry->idle) {
        int state = VM_PURGABLE_NONVOLATILE;
        if (mach_vm_purgable_control(mach_task_self(), (mach_vm_address_t)entry->pixels,
                VM_PURGABLE_SET_STATE, &state) != KERN_SUCCESS) return false;
        entry->idle = false;
        if ((state & VM_PURGABLE_STATE_MASK) == VM_PURGABLE_EMPTY) entry->valid = false;
    }
    if (entry->valid) return true;

    int width, height;
    void *handle = native_open_jpeg_rgba(entry->encoded, entry->encoded_size, &width, &height);
    if (!handle) return false;
    entry->valid = width == entry->width && height == entry->height
        && native_read_jpeg_rgba(handle, entry->encoded, entry->encoded_size,
            entry->pixels, width, height);
    tj_destroy(handle);
    if (entry->valid && getenv("VOX_RECLAIMABLE_JPEG_DIAGNOSTICS"))
        fprintf(stderr, "VOX_RECLAIMABLE_JPEG restored width=%d height=%d\n", width, height);
    return entry->valid;
}

static int native_prepare_paint_jpeg(const uint8_t *pixels, size_t size)
{
    NativePaintJpeg *entry = size >= NATIVE_PAINT_JPEG_MIN_BYTES
        ? native_find_paint_jpeg(pixels) : NULL;
    return !entry || native_activate_paint_jpeg(entry);
}

static void native_release_paint_jpeg_reader(void *info, const void *data, size_t size)
{
    (void)data;
    (void)size;
    NativePaintJpeg *entry = info;
    atomic_fetch_sub_explicit(&entry->readers, 1, memory_order_release);
}

static CGDataProviderRef native_paint_pixel_provider(uint8_t *pixels, size_t size)
{
    NativePaintJpeg *entry = native_find_paint_jpeg(pixels);
    if (!entry) return CGDataProviderCreateWithData(NULL, pixels, size, NULL);
    if (!native_activate_paint_jpeg(entry)) return NULL;

    atomic_fetch_add_explicit(&entry->readers, 1, memory_order_relaxed);
    CGDataProviderRef provider = CGDataProviderCreateWithData(entry, pixels, size,
        native_release_paint_jpeg_reader);
    if (!provider) native_release_paint_jpeg_reader(entry, pixels, size);
    return provider;
}

static void native_make_paint_jpegs_idle(void)
{
    for (size_t i = 0; i < native_paint_jpeg_count; ++i) {
        NativePaintJpeg *entry = &native_paint_jpegs[i];
        if (entry->idle || atomic_load_explicit(&entry->readers, memory_order_acquire)) continue;
        int state = VM_PURGABLE_VOLATILE;
        if (mach_vm_purgable_control(mach_task_self(), (mach_vm_address_t)entry->pixels,
                VM_PURGABLE_SET_STATE, &state) != KERN_SUCCESS) continue;
        entry->idle = true;
        if (getenv("VOX_RECLAIMABLE_JPEG_DIAGNOSTICS")) {
            fprintf(stderr, "VOX_RECLAIMABLE_JPEG idle bytes=%zu encoded=%zu\n",
                (size_t)entry->width * entry->height * 4, entry->encoded_size);
        }
    }
}

// Chromium hands YCbCr JPEGs, baseline or progressive, to the GPU as Y, Cb
// and Cr planes and converts them with full-range BT.601 while sampling the
// chroma planes bilinearly. Supports 4:2:0 (chroma_subsampling 2) and 4:4:4
// (chroma_subsampling 0). Returns the packed planes, or NULL for any other
// stream.
static uint8_t *native_decode_jpeg_yuv(const uint8_t *bytes, size_t length,
    int *width, int *height, int *size, int *chroma_subsampling)
{
    *width = *height = *size = *chroma_subsampling = 0;
    if (!bytes || length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8 || bytes[2] != 0xFF
        || length > ULONG_MAX || native_jpeg_has_color_profile(bytes, length)) return NULL;
    native_load_jpeg_decoder();
    if (!tj_init_decompress || !tj_decompress_to_yuv_planes) return NULL;
    void *handle = tj_init_decompress();
    if (!handle) return NULL;
    int w = 0, h = 0, subsampling = 0, colorspace = 0;
    uint8_t *planes = NULL;
    size_t y_size = 0, uv_size = 0;
    // TJSAMP_444 = 0, TJSAMP_420 = 2, TJCS_YCbCr = 1.
    if (!tj_decompress_header(handle, bytes, (unsigned long)length, &w, &h, &subsampling,
            &colorspace) && w > 0 && h > 0 && (subsampling == 0 || subsampling == 2)
        && colorspace == 1 && (size_t)w * h <= INT_MAX / 4) {
        int halved = subsampling == 2;
        int uv_width = halved ? (w + 1) / 2 : w, uv_height = halved ? (h + 1) / 2 : h;
        // TurboJPEG pads the luma plane to the even 4:2:0 dimensions.
        int padded_width = halved ? uv_width * 2 : w, padded_height = halved ? uv_height * 2 : h;
        size_t padded_y_size = (size_t)padded_width * padded_height;
        y_size = (size_t)w * h;
        uv_size = (size_t)uv_width * uv_height;
        planes = malloc(padded_y_size + 2 * uv_size);
        unsigned char *destinations[3] = { planes, planes + padded_y_size,
            planes + padded_y_size + uv_size };
        int strides[3] = { padded_width, uv_width, uv_width };
        if (planes && tj_decompress_to_yuv_planes(handle, bytes, (unsigned long)length,
                destinations, w, strides, h, 0)) {
            free(planes);
            planes = NULL;
        }
        if (planes && padded_y_size != y_size) {
            // Pack the luma rows and both chroma planes for the painter.
            for (int row = 1; row < h; ++row)
                memmove(planes + (size_t)row * w, planes + (size_t)row * padded_width, (size_t)w);
            memmove(planes + y_size, planes + padded_y_size, 2 * uv_size);
        }
    }
    tj_destroy(handle);
    if (!planes) return NULL;
    *width = w; *height = h; *size = (int)(y_size + 2 * uv_size);
    *chroma_subsampling = subsampling;
    return planes;
}

static void native_free_jpeg_pixels(uint8_t *pixels) { free(pixels); }

#endif
