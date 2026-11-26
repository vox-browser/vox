#ifndef VOX_NATIVE_STATIONARY_RASTER_DARWIN_H
#define VOX_NATIVE_STATIONARY_RASTER_DARWIN_H
#import <Cocoa/Cocoa.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../../cpuraster/scan_workers.h"
#include "native_frame_snapshot_darwin.h"
#include "native_scroll_tile_presentation_darwin.h"

// A single bounded viewport. Engine preparation still runs on every frame;
// this cache only replaces replay of the same committed document pixels.
typedef struct {
    uint64_t owner, revision, generation;
    double scroll, page_top, zoom, scrollbar_opacity;
} VoxStationaryRasterKey;
typedef struct {
    uint8_t *pixels;
    size_t bytes, width, height, pitch;
    CGAffineTransform transform;
    VoxStationaryRasterKey key;
    CGContextRef context;
    CGImageRef image;
    int valid, active, independent, allow_snapshot;
    // This frame's scroll differs from the previous frame's: see end.
    int moving;
} VoxStationaryRaster;
static VoxStationaryRaster native_stationary_raster;

static void native_discard_stationary_raster(void) {
    free(native_stationary_raster.pixels);
    if (native_stationary_raster.image) CGImageRelease(native_stationary_raster.image);
    native_stationary_raster = (VoxStationaryRaster){0};
}
static void native_stationary_raster_independent_content(void) {
    if (native_stationary_raster.active) native_stationary_raster.independent = 1;
}
static int native_stationary_raster_same_key(VoxStationaryRasterKey a,
    VoxStationaryRasterKey b) {
    return a.owner == b.owner && a.revision == b.revision && a.generation == b.generation
        && a.scroll == b.scroll && a.page_top == b.page_top && a.zoom == b.zoom
        && a.scrollbar_opacity == b.scrollbar_opacity;
}

typedef struct {
    uint8_t *destination;
    const uint8_t *source;
    size_t pitch;
} VoxStationaryRasterCopy;

static void native_stationary_raster_copy_rows(void *context, int32_t first, int32_t end) {
    const VoxStationaryRasterCopy *copy = (const VoxStationaryRasterCopy *)context;
    size_t offset = (size_t)first * copy->pitch;
    memcpy(copy->destination + offset, copy->source + offset, (size_t)(end - first) * copy->pitch);
}

// The bitmaps stay owned by the caller until the copy finishes. Borrowing
// complete pitched rows keeps the fallback identical to the full byte copy.
static void native_stationary_raster_copy(const VoxStationaryRaster *cache,
    uint8_t *destination, const uint8_t *source) {
    size_t lanes = cache->bytes / (2u * 1024u * 1024u);
    if (lanes > VOX_SCAN_WORKERS_MAX) lanes = VOX_SCAN_WORKERS_MAX;
    if (lanes > cache->height) lanes = cache->height;
    if (lanes > 1 && !vox_scan_workers_disabled()) {
        VoxStationaryRasterCopy copy = {destination, source, cache->pitch};
        vox_scan_workers_run(&copy, (int32_t)cache->height, (int32_t)lanes,
            native_stationary_raster_copy_rows);
    } else {
        memcpy(destination, source, cache->bytes);
    }
}

static int native_stationary_raster_copy_image(VoxStationaryRaster *cache, uint8_t *pixels) {
    if (!cache->image) return 0;
    CFDataRef data = CGDataProviderCopyData(CGImageGetDataProvider(cache->image));
    int valid = data && CFDataGetLength(data) == (CFIndex)cache->bytes;
    if (valid) native_stationary_raster_copy(cache, pixels, CFDataGetBytePtr(data));
    if (data) CFRelease(data);
    return valid;
}
static int native_begin_stationary_raster_snapshot(uint64_t owner, uint64_t revision,
    uint64_t generation, double scroll, double page_top, double zoom,
    double scrollbar_opacity, int eligible, int allow_snapshot) {
    VoxStationaryRaster *cache = &native_stationary_raster;
    CGContextRef context = NSGraphicsContext.currentContext.CGContext;
    if (!eligible || native_scroll_tiles_accept(context)
        || getenv("VOX_DISABLE_STATIONARY_RASTER_REUSE") || !context
        || !owner || !isfinite(scroll) || !isfinite(page_top)
        || !isfinite(zoom) || zoom <= 0 || !isfinite(scrollbar_opacity)) {
        native_discard_stationary_raster();
        return 0;
    }
    size_t width = CGBitmapContextGetWidth(context), height = CGBitmapContextGetHeight(context);
    size_t pitch = CGBitmapContextGetBytesPerRow(context);
    uint8_t *pixels = CGBitmapContextGetData(context);
    CGRect clip = CGContextConvertRectToDeviceSpace(context, CGContextGetClipBoundingBox(context));
    CGColorSpaceRef srgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGColorSpaceRef color = CGBitmapContextGetColorSpace(context);
    int same_color = srgb && color && CFEqual(srgb, color);
    if (srgb) CGColorSpaceRelease(srgb);
    if (!pixels || !width || !height || width > SIZE_MAX / 4 || pitch < width * 4
        || height > 64 * 1024 * 1024 / pitch || !same_color
        || !CGRectEqualToRect(clip, CGRectMake(0, 0, width, height))
        || CGBitmapContextGetBitsPerComponent(context) != 8
        || CGBitmapContextGetBitsPerPixel(context) != 32
        || CGBitmapContextGetBitmapInfo(context)
            != (kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big)) {
        native_discard_stationary_raster();
        return 0;
    }
    CGAffineTransform transform = CGContextGetCTM(context);
    VoxStationaryRasterKey key = {owner, revision, generation, scroll, page_top, zoom,
        scrollbar_opacity};
    size_t bytes = pitch * height;
    int snapshot = allow_snapshot && !getenv("VOX_COPY_STATIONARY_RASTER_PIXELS");
    int reuse = cache->valid && native_stationary_raster_same_key(cache->key, key)
        && cache->width == width && cache->height == height && cache->pitch == pitch
        && cache->allow_snapshot == snapshot
        && CGAffineTransformEqualToTransform(cache->transform, transform);
    // A scrolled frame is not repeated: the next frame has moved again or,
    // once scrolling stops, is itself the frame worth keeping.
    int moving = !reuse && cache->key.owner == owner && cache->key.scroll != scroll
        && !getenv("VOX_SNAPSHOT_MOVING_STATIONARY_FRAMES");
    if (!reuse && cache->image) {
        CGImageRelease(cache->image);
        cache->image = NULL;
    }
    if (cache->bytes != bytes || (snapshot && !reuse)) {
        free(cache->pixels);
        cache->pixels = NULL;
        reuse = 0;
    }
    // Snapshot-capable frames keep only their immutable image. Allocate a
    // byte backing for the copy path, or later if snapshot creation fails.
    if (!snapshot && !cache->pixels) {
        uint8_t *replacement = realloc(cache->pixels, bytes);
        if (!replacement) { native_discard_stationary_raster(); return 0; }
        cache->pixels = replacement;
        reuse = 0;
    }
    cache->bytes = bytes;
    cache->key = key;
    cache->width = width; cache->height = height; cache->pitch = pitch;
    cache->transform = transform;
    cache->context = context;
    cache->active = !reuse;
    cache->independent = 0;
    cache->valid = reuse;
    cache->allow_snapshot = snapshot;
    cache->moving = moving;
    if (reuse) {
        if (cache->allow_snapshot && cache->image
            && vox_frame_snapshot_select(context, cache->image)) {
            if (getenv("VOX_STATIONARY_SNAPSHOT_DIAGNOSTICS"))
                fprintf(stderr, "Vox stationary raster: retained immutable frame\n");
        } else {
            CGContextFlush(context);
            if (cache->pixels) native_stationary_raster_copy(cache, pixels, cache->pixels);
            else if (!native_stationary_raster_copy_image(cache, pixels)) {
                // The caller can repaint a complete fresh frame if a provider
                // cannot expose its exact bytes. Never publish partial reuse.
                cache->valid = 0;
                cache->active = 1;
                reuse = 0;
            }
        }
        if (reuse && getenv("VOX_STATIONARY_RASTER_DIAGNOSTICS"))
            fprintf(stderr, "Vox stationary raster: reused\n");
    }
    return reuse;
}
static int native_begin_stationary_raster(uint64_t owner, uint64_t revision,
    uint64_t generation, double scroll, double page_top, double zoom,
    double scrollbar_opacity, int eligible) {
    return native_begin_stationary_raster_snapshot(owner, revision, generation,
        scroll, page_top, zoom, scrollbar_opacity, eligible, 0);
}

static void native_stationary_raster_retain_completed_frame(CGContextRef context, CGImageRef image) {
    VoxStationaryRaster *cache = &native_stationary_raster;
    // A nested draw may have discarded or replaced this cache while the
    // outer frame was still preparing its immutable image.
    if (cache->active || cache->context != context) return;
    cache->context = NULL;
    if (!image) return;
    cache->image = CGImageRetain(image);
    cache->valid = 1;
    if (getenv("VOX_STATIONARY_SNAPSHOT_DIAGNOSTICS"))
        fprintf(stderr, "Vox stationary raster: shared completed frame\n");
}

static void native_end_stationary_raster(void) {
    VoxStationaryRaster *cache = &native_stationary_raster;
    if (!cache->active) return;
    CGContextRef context = cache->context;
    if (cache->image) CGImageRelease(cache->image);
    cache->image = NULL;
    // Retaining a moving frame copied the whole bitmap (a protected snapshot
    // or a byte copy) only for the next frame to discard it. While scrolling
    // that was a full-frame copy and release per frame.
    if (cache->moving) {
        cache->valid = 0;
    } else if (!cache->independent && context == NSGraphicsContext.currentContext.CGContext) {
        // UI2 draws the chrome in other views. The native layer can supply
        // this exact bitmap's immutable output, including its pool ownership.
        if (cache->allow_snapshot && !getenv("VOX_KEEP_STATIONARY_IMAGE_COPY")
            && vox_frame_snapshot_observe_completion(context, native_stationary_raster_retain_completed_frame)) {
            cache->active = 0;
            return;
        }
        CGContextFlush(context);
        uint8_t *pixels = CGBitmapContextGetData(context);
        if (pixels) {
            if (cache->allow_snapshot) cache->image = CGBitmapContextCreateImage(context);
            if (cache->image) {
                free(cache->pixels);
                cache->pixels = NULL;
                cache->valid = 1;
            } else {
                if (!cache->pixels) cache->pixels = malloc(cache->bytes);
                if (cache->pixels) {
                    native_stationary_raster_copy(cache, cache->pixels, pixels);
                    cache->valid = 1;
                }
            }
        }
    }
    cache->active = 0;
    cache->context = NULL;
}
#endif
