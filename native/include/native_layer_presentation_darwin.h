#ifndef VOX_NATIVE_LAYER_PRESENTATION_DARWIN_H
#define VOX_NATIVE_LAYER_PRESENTATION_DARWIN_H
#import <Cocoa/Cocoa.h>
#include "native_document_color_darwin.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <IOSurface/IOSurface.h>
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include "native_document_submission_darwin.h"
#include "native_frame_publication_darwin.h"
#include "native_initial_document_clear.h"
#include "native_frame_snapshot_darwin.h"
#include "../../platform/native_state.h"
#include "native_load_stages.h"
#if defined(__aarch64__)
#include <arm_neon.h>
#endif

static IMP native_layer_original_draw;
static IMP native_layer_original_move;
static IMP native_layer_original_backing;
static IMP native_layer_original_frame_size;
static IMP native_layer_original_parent_draw;
static IMP native_layer_original_parent_update;
static IMP native_layer_original_parent_wants_update;
static CGFloat native_layer_capture_scale;
static BOOL native_layer_presenting;
static BOOL native_layer_document_work_active;
static BOOL native_layer_copying_capture;
static BOOL native_layer_updates_offscreen;
// Main-thread redraw deliveries, distinct from merely servicing the run loop.
static uint64_t native_layer_redraw_generation;
static uint64_t native_layer_paint_generation;
static uint64_t native_layer_last_prepared_generation;
static BOOL native_layer_paint_started;
// Navigation work suppresses document frames while V services native input
// (browserwindow.pump_pending_events); the generation shows whether that
// servicing delivered a redraw.
static void vox_set_navigation_work_active(int active) {
	native_layer_document_work_active = active != 0;
}
static int vox_native_frame_consumed_redraws(void) {
	return native_layer_presenting && native_layer_paint_started
		&& native_layer_paint_generation == native_layer_redraw_generation;
}
static uint64_t vox_native_layer_redraw_generation(void) {
	return native_layer_redraw_generation;
}
// Only completed preparation covers work due at its start. Cached image
// copies leave this boundary unchanged.
VOX_NATIVE_STATE double native_layer_preparation_started;
VOX_NATIVE_STATE double native_layer_last_preparation_started;
VOX_NATIVE_STATE uintptr_t native_layer_preparation_view;
VOX_NATIVE_STATE uintptr_t native_layer_last_preparation_view;
// VOX_FRAME_TIMELINE_DIAGNOSTICS: timestamped display passes and in-process
// Core Animation animations, on the CLOCK_UPTIME_RAW base of CACurrentMediaTime.
#include <execinfo.h>
#include <time.h>
static int native_frame_timeline_enabled(void) {
	static int enabled = -1;
	if (enabled < 0) {
		const char *value = getenv("VOX_FRAME_TIMELINE_DIAGNOSTICS");
		enabled = value && *value;
	}
	return enabled;
}
static double native_frame_timeline_now(void) {
	return (double)clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1e9;
}
static IMP native_timeline_original_add_animation;
static void native_timeline_add_animation(id self, SEL command, CAAnimation *animation, NSString *key) {
	fprintf(stderr, "VOX_TIMELINE animation t=%.6f layer=%s key=%s class=%s duration=%g\n",
		native_frame_timeline_now(), object_getClassName(self), key ? key.UTF8String : "",
		object_getClassName(animation), (double)animation.duration);
	void *frames[10];
	int count = backtrace(frames, 10);
	backtrace_symbols_fd(frames, count, STDERR_FILENO);
	((void (*)(id, SEL, CAAnimation *, NSString *))native_timeline_original_add_animation)(self, command, animation, key);
}
static char native_layer_frame_generation_key;
static char native_layer_frame_bounds_key;
static char native_layer_frame_image_key;

// This surface exists only during one native frame callback. The enclosing
// document canvas claims it before any pixels are painted; nested canvases
// and later layers retain ordinary source-over compositing.
static CGContextRef native_layer_document_bitmap;
static BOOL native_layer_document_bitmap_claimed;
static VoxInitialDocumentClear native_layer_initial_document_clear;

// V opts in only for callbacks that replace the whole frame before completing:
// an opaque background plus replay, a restored scroll frame, or a snapshot.
// Callbacks that return before completing retain the last presented frame.
static BOOL native_layer_opaque_frames;
static CGContextRef native_layer_opaque_frame_context;
static BOOL native_layer_opaque_frame_complete;

static void native_set_opaque_browser_frames(int enabled) {
    native_layer_opaque_frames = enabled != 0;
}

static void vox_browser_frame_completed(void) {
    if (native_layer_opaque_frame_context
        && NSGraphicsContext.currentContext.CGContext == native_layer_opaque_frame_context)
        native_layer_opaque_frame_complete = YES;
}

static BOOL native_layer_claim_document_bitmap(CGContextRef context) {
    if (!context || context != native_layer_document_bitmap
        || native_layer_document_bitmap_claimed) return NO;
    native_layer_document_bitmap_claimed = YES;
    return YES;
}

// The enclosing document layer claims this private frame before its first
// paint. Its destination retains the initial full clip and graphics state;
// only the separate source canvas is painted while that claim is active.
// Fuse format conversion and publication when image drawing would be an
// aligned, full-bitmap copy. Filters and all other placements use Quartz.
static BOOL native_layer_copy_document_bitmap(CGContextRef source,
    CGContextRef destination, CGFloat canvas_width, CGFloat canvas_height) {
    if (!source || !destination || source == destination
        || destination != native_layer_document_bitmap
        || !native_layer_document_bitmap_claimed) return NO;
    size_t width = CGBitmapContextGetWidth(destination);
    size_t height = CGBitmapContextGetHeight(destination);
    CGAffineTransform ctm = CGContextGetCTM(destination);
    if (!width || !height || !isfinite(canvas_width) || !isfinite(canvas_height)
        || canvas_width <= 0 || canvas_height <= 0
        || ctm.a <= 0 || ctm.d <= 0 || ctm.b != 0 || ctm.c != 0
        || ctm.tx != 0 || ctm.ty != 0
        || canvas_width * ctm.a != (CGFloat)width
        || canvas_height * ctm.d != (CGFloat)height
        || CGBitmapContextGetWidth(source) != width
        || CGBitmapContextGetHeight(source) != height
        || CGBitmapContextGetBitsPerComponent(source) != 8
        || CGBitmapContextGetBitsPerPixel(source) != 32
        || CGBitmapContextGetBitmapInfo(source) !=
            (kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big)
        || CGBitmapContextGetBitsPerComponent(destination) != 8
        || CGBitmapContextGetBitsPerPixel(destination) != 32
        || CGBitmapContextGetBitmapInfo(destination) !=
            (kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little)) return NO;
    CGColorSpaceRef source_color = CGBitmapContextGetColorSpace(source);
    CGColorSpaceRef destination_color = CGBitmapContextGetColorSpace(destination);
    if (!source_color || !destination_color || !CFEqual(source_color, destination_color)) return NO;
    CGRect clip = CGContextGetClipBoundingBox(destination);
    if (!CGRectEqualToRect(clip, CGRectMake(0, 0, canvas_width, canvas_height))) return NO;
    size_t source_pitch = CGBitmapContextGetBytesPerRow(source);
    size_t destination_pitch = CGBitmapContextGetBytesPerRow(destination);
    if (width > SIZE_MAX / 4 || source_pitch < width * 4
        || destination_pitch < width * 4 || source_pitch > SIZE_MAX / height
        || destination_pitch > SIZE_MAX / height) return NO;
    CGContextFlush(source);
    CGContextFlush(destination);
    const uint8_t *input = (const uint8_t *)CGBitmapContextGetData(source);
    uint8_t *output = (uint8_t *)CGBitmapContextGetData(destination);
    if (!input || !output) return NO;
#if defined(__aarch64__)
    const uint8_t indices[] = {2, 1, 0, 3, 6, 5, 4, 7, 10, 9, 8, 11, 14, 13, 12, 15};
    uint8x16_t order = vld1q_u8(indices);
#endif
    for (size_t y = 0; y < height; ++y) {
        const uint8_t *row = input + y * source_pitch;
        uint8_t *target = output + y * destination_pitch;
        size_t x = 0;
#if defined(__aarch64__)
        for (; width - x >= 16; x += 16) {
            uint8x16_t a = vld1q_u8(row + x * 4);
            uint8x16_t b = vld1q_u8(row + x * 4 + 16);
            uint8x16_t c = vld1q_u8(row + x * 4 + 32);
            uint8x16_t d = vld1q_u8(row + x * 4 + 48);
            vst1q_u8(target + x * 4, vqtbl1q_u8(a, order));
            vst1q_u8(target + x * 4 + 16, vqtbl1q_u8(b, order));
            vst1q_u8(target + x * 4 + 32, vqtbl1q_u8(c, order));
            vst1q_u8(target + x * 4 + 48, vqtbl1q_u8(d, order));
        }
        for (; width - x >= 4; x += 4)
            vst1q_u8(target + x * 4, vqtbl1q_u8(vld1q_u8(row + x * 4), order));
#endif
        for (; x < width; ++x) {
            target[x * 4] = row[x * 4 + 2];
            target[x * 4 + 1] = row[x * 4 + 1];
            target[x * 4 + 2] = row[x * 4];
            target[x * 4 + 3] = row[x * 4 + 3];
        }
    }
    return YES;
}

// Only the enclosing document may borrow the fresh, unpainted frame. Its
// initial state must match the separate RGBA canvas that would be allocated.
static BOOL native_layer_begin_document_canvas(CGContextRef context,
    CGFloat canvas_width, CGFloat canvas_height, CGFloat scale) {
    if (!context || context != native_layer_document_bitmap
        || !native_layer_document_bitmap_claimed || !isfinite(scale) || scale <= 0
        || !isfinite(canvas_width) || !isfinite(canvas_height)
        || canvas_width <= 0 || canvas_height <= 0) return NO;
    size_t width = CGBitmapContextGetWidth(context);
    size_t height = CGBitmapContextGetHeight(context);
    CGAffineTransform ctm = CGContextGetCTM(context);
    if (!width || !height || canvas_width * scale != (CGFloat)width
        || canvas_height * scale != (CGFloat)height
        || ctm.a != scale || ctm.d != scale || ctm.b != 0 || ctm.c != 0
        || ctm.tx != 0 || ctm.ty != 0
        || CGBitmapContextGetBitsPerComponent(context) != 8
        || CGBitmapContextGetBitsPerPixel(context) != 32
        || CGBitmapContextGetBitmapInfo(context) !=
            (kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big)
        || !CGRectEqualToRect(CGContextGetClipBoundingBox(context),
            CGRectMake(0, 0, canvas_width, canvas_height))) return NO;
    CGColorSpaceRef color = native_copy_document_render_space();
    BOOL same_color = color && CGBitmapContextGetColorSpace(context)
        && CFEqual(color, CGBitmapContextGetColorSpace(context));
    if (color) CGColorSpaceRelease(color);
    if (!same_color) return NO;
    CGContextSaveGState(context);
    CGContextSetShouldAntialias(context, true);
    CGContextSetInterpolationQuality(context, kCGInterpolationHigh);
    native_layer_initial_document_clear = (VoxInitialDocumentClear){
        .context = context, .width = canvas_width, .height = canvas_height};
    return YES;
}

static void native_layer_draw_document_image(CGContextRef context, CGRect rect,
    CGImageRef image, int fresh_destination) {
    if (fresh_destination) {
        CGContextSaveGState(context);
        CGContextSetBlendMode(context, kCGBlendModeCopy);
    }
    CGContextDrawImage(context, rect, image);
    if (fresh_destination) CGContextRestoreGState(context);
}


static int vox_browser_has_paint_context(void) {
    NSGraphicsContext *context = NSGraphicsContext.currentContext;
    return context != nil && context.CGContext != NULL;
}

// Preparation consumes callbacks, resources and layout before pixels are
// replayed. Requests serviced there belong to this frame; requests delivered
// after this boundary still invalidate it.
static void vox_browser_frame_prepared(void) {
    native_layer_paint_generation = native_layer_redraw_generation;
    native_layer_last_prepared_generation = native_layer_redraw_generation;
    native_layer_paint_started = YES;
    native_layer_last_preparation_started = native_layer_preparation_started;
    native_layer_last_preparation_view = native_layer_preparation_view;
}

static BOOL native_layer_is_browser_view(NSView *view) {
    Class browser = NSClassFromString(@"MyView2");
    return browser && [view isKindOfClass:browser];
}

// UI2/AppKit controls invalidate themselves when their model changes. A
// document-frame wake only needs the native canvas and its Sokol host tick.
// Preserve independently dirty sibling views without redrawing every control.
static NSUInteger native_layer_invalidate_canvases(NSView *view) {
    if (!view) return 0;
    NSUInteger count = 0;
    if (native_layer_is_browser_view(view)) {
        view.needsDisplay = YES;
        view.superview.needsDisplay = YES;
        count++;
    }
    for (NSView *child in view.subviews) count += native_layer_invalidate_canvases(child);
    return count;
}

static NSUInteger native_layer_request_canvas_frames(NSView *root) {
    NSUInteger count = native_layer_invalidate_canvases(root);
    if (!count) root.needsDisplay = YES;
    return count;
}

static BOOL native_layer_has_browser_child(NSView *view) {
    for (NSView *child in view.subviews) {
        if (native_layer_is_browser_view(child) || native_layer_has_browser_child(child))
            return YES;
    }
    return NO;
}

static CGFloat native_layer_effective_scale(NSView *view) {
    if (native_layer_capture_scale > 0) return native_layer_capture_scale;
    // Capture documents already expose this density as devicePixelRatio.
    // Use it for their presented frames too, rather than supersampling at the
    // display's Retina scale and repainting at the requested scale for capture.
    if (getenv("LADYBIRD_SCREENSHOT_DELAY_SECONDS") != NULL) {
        const char *value = getenv("LADYBIRD_SCREENSHOT_SCALE");
        double requested = value ? strtod(value, NULL) : 1;
        return isfinite(requested) && requested > 1 ? requested : 1;
    }
    CGFloat scale = view.window.backingScaleFactor;
    return isfinite(scale) && scale > 0 ? scale : 1;
}

// Every frame paints a fresh, privately owned bitmap. Allocating it anew made
// each frame fault in and zero every page again (29 MB for a 1708x1065 window
// at 2x), mostly inside the scroll ring's copy into it. Keep a few buffers
// mapped instead: a buffer is reused only after the image that owns it has
// been released. Generic callbacks start transparent; V's opaque-frame
// contract can defer that clear until an incomplete callback returns.
#define VOX_LAYER_FRAME_BUFFERS 3
#define VOX_LAYER_FRAME_BUFFER_CAPACITY 6
typedef struct {
    void *pixels;
    size_t bytes, width, height, pitch;
    IOSurfaceRef surface;
    CGDataProviderRef provider;
    BOOL locked;
    // Atomic: an image's last release can run on another thread. Builtins keep
    // this header usable from Objective-C++ alongside <atomic>.
    int busy;
} VoxLayerFrameBuffer;
static VoxLayerFrameBuffer native_layer_frame_buffers[VOX_LAYER_FRAME_BUFFER_CAPACITY];

// The GPU canvas may finish damage directly in this frame's shared storage.
// Borrow only the currently locked document buffer; ordinary and nested
// bitmaps keep the existing readback path.
static void *native_layer_frame_surface(CGContextRef context) {
    if (!context || context != native_layer_document_bitmap) return NULL;
    for (int index=0; index<VOX_LAYER_FRAME_BUFFER_CAPACITY; ++index) {
        VoxLayerFrameBuffer *buffer = &native_layer_frame_buffers[index];
        if (buffer->surface && buffer->locked && __atomic_load_n(&buffer->busy, __ATOMIC_ACQUIRE)
            && CGBitmapContextGetData(context) == buffer->pixels
            && CGBitmapContextGetWidth(context) == buffer->width
            && CGBitmapContextGetHeight(context) == buffer->height
            && CGBitmapContextGetBytesPerRow(context) == buffer->pitch) return buffer->surface;
    }
    return NULL;
}
#ifdef VOX_TEST_LAYER_FRAME_BUFFERS
static unsigned native_test_frame_buffer_reuses, native_test_frame_buffer_maps;
static unsigned native_test_frame_buffer_deferred_clears;
#endif

static void native_layer_release_frame_buffer(void *info, const void *data, size_t size) {
    (void)data;
    (void)size;
    VoxLayerFrameBuffer *buffer = (VoxLayerFrameBuffer *)info;
    __atomic_store_n(&buffer->provider, NULL, __ATOMIC_RELEASE);
    __atomic_store_n(&buffer->busy, 0, __ATOMIC_RELEASE);
}

static void native_layer_unlock_frame_buffer(VoxLayerFrameBuffer *buffer) {
    if (buffer && buffer->locked) {
        IOSurfaceUnlock(buffer->surface, 0, NULL);
        buffer->locked = NO;
    }
}

// The main thread owns pool storage. The provider's final release can run
// off-thread and publishes that the slot is available through busy.
static void native_layer_discard_frame_storage(VoxLayerFrameBuffer *buffer) {
    if (buffer->surface) CFRelease(buffer->surface);
    else if (buffer->pixels) munmap(buffer->pixels, buffer->bytes);
    buffer->pixels = NULL;
    buffer->surface = NULL;
    buffer->bytes = buffer->width = buffer->height = buffer->pitch = 0;
}

static void native_layer_discard_idle_frame_buffers(void) {
    for (int index = 0; index < VOX_LAYER_FRAME_BUFFER_CAPACITY; ++index) {
        VoxLayerFrameBuffer *buffer = &native_layer_frame_buffers[index];
        if (!buffer->pixels || buffer->locked) continue;
        int idle = 0;
        if (!__atomic_compare_exchange_n(&buffer->busy, &idle, 1, false,
                __ATOMIC_ACQUIRE, __ATOMIC_RELAXED)) continue;
        // Core Animation may still be reading a surface after its CGImage
        // releases the slot. Keep that storage until the read fence clears.
        if (!buffer->surface || !IOSurfaceIsInUse(buffer->surface)) {
            native_layer_discard_frame_storage(buffer);
        }
        __atomic_store_n(&buffer->busy, 0, __ATOMIC_RELEASE);
    }
}

// Shared IOSurface frames grow on demand. At 120 Hz Core Animation can still
// hold three published surfaces when the next frame starts, and a frame without
// a pooled surface becomes a CGImage that Core Animation copies in full while
// committing. A slot is mapped only when every earlier one is busy, so a slower
// display keeps using three. VOX_SHARED_FRAME_BUFFERS=N caps the pool.
static int native_layer_shared_frame_buffer_limit(void) {
    const char *value = getenv("VOX_SHARED_FRAME_BUFFERS");
    int limit = value && *value ? atoi(value) : VOX_LAYER_FRAME_BUFFER_CAPACITY;
    // The readiness mailbox keeps pending, in-flight and completed output
    // alongside the installed frame.
    if ((getenv("VOX_EXTRA_FRAME_BUFFER") || getenv("VOX_GPU_FRAME_READINESS_QUEUE")) && limit < 4)
        limit = 4;
    if (limit < 1) limit = 1;
    return limit > VOX_LAYER_FRAME_BUFFER_CAPACITY ? VOX_LAYER_FRAME_BUFFER_CAPACITY : limit;
}

static VoxLayerFrameBuffer *native_layer_acquire_frame_buffer(size_t width, size_t height,
    BOOL defer_clear, BOOL shared) {
    static int disabled = -1;
    if (disabled < 0) {
        const char *value = getenv("VOX_DISABLE_LAYER_FRAME_BUFFER_POOL");
        disabled = value && *value;
    }
    if (disabled || !width || !height || width > SIZE_MAX / 4 / height) return NULL;
    size_t bytes = width * 4 * height;
    VoxLayerFrameBuffer *spare = NULL;
    int count = shared ? native_layer_shared_frame_buffer_limit() : VOX_LAYER_FRAME_BUFFERS;
    for (int index = 0; index < count; ++index) {
        VoxLayerFrameBuffer *buffer = &native_layer_frame_buffers[index];
        if (buffer->surface && IOSurfaceIsInUse(buffer->surface)) continue;
        int idle = 0;
        if (buffer->pixels && buffer->width == width && buffer->height == height
            && (buffer->surface != NULL) == shared
            && __atomic_compare_exchange_n(&buffer->busy, &idle, 1, false,
                __ATOMIC_ACQUIRE, __ATOMIC_RELAXED)) {
            if (buffer->surface) {
                if (IOSurfaceLock(buffer->surface, 0, NULL) != kIOReturnSuccess) {
                    __atomic_store_n(&buffer->busy, 0, __ATOMIC_RELEASE);
                    continue;
                }
                buffer->locked = YES;
            }
            if (!defer_clear) {
                const size_t parallel_clear_min_bytes = 3840u * 2160u * 4u;
                if (buffer->bytes >= parallel_clear_min_bytes) {
                    // The slot stays reserved and the IOSurface stays locked
                    // until every row, including padding, is transparent.
                    vox_fill_frame_rows((uint8_t *)buffer->pixels, buffer->pitch, buffer->pitch,
                        buffer->height, 0);
                } else {
                    memset(buffer->pixels, 0, buffer->bytes);
                }
            }
#ifdef VOX_TEST_LAYER_FRAME_BUFFERS
            ++native_test_frame_buffer_reuses;
            if (defer_clear) ++native_test_frame_buffer_deferred_clears;
#endif
            return buffer;
        }
        if (!spare && !__atomic_load_n(&buffer->busy, __ATOMIC_ACQUIRE)) spare = buffer;
    }
    int idle = 0;
    if (!spare || !__atomic_compare_exchange_n(&spare->busy, &idle, 1, false,
            __ATOMIC_ACQUIRE, __ATOMIC_RELAXED)) return NULL;
    native_layer_discard_frame_storage(spare);
    spare->pitch = width * 4;
    if (shared) {
        NSDictionary *properties = @{
            (__bridge id)kIOSurfaceWidth: @(width), (__bridge id)kIOSurfaceHeight: @(height),
            (__bridge id)kIOSurfaceBytesPerElement: @4,
            (__bridge id)kIOSurfacePixelFormat: @((uint32_t)'RGBA'),
        };
        spare->surface = IOSurfaceCreate((__bridge CFDictionaryRef)properties);
        if (spare->surface) {
            CGColorSpaceRef color = native_copy_document_render_space();
            CFPropertyListRef profile = color ? CGColorSpaceCopyPropertyList(color) : NULL;
            BOOL tagged = profile != NULL;
            if (profile) { IOSurfaceSetValue(spare->surface, kIOSurfaceColorSpace, profile); CFRelease(profile); }
            if (color) CGColorSpaceRelease(color);
            if (tagged && IOSurfaceLock(spare->surface, 0, NULL) == kIOReturnSuccess) {
                spare->locked = YES;
                spare->pixels = IOSurfaceGetBaseAddress(spare->surface);
                spare->pitch = IOSurfaceGetBytesPerRow(spare->surface);
                bytes = spare->pitch * height;
            }
        }
    } else {
        void *pixels = mmap(NULL, bytes, PROT_READ | PROT_WRITE, MAP_ANON | MAP_PRIVATE, -1, 0);
        if (pixels != MAP_FAILED) spare->pixels = pixels;
    }
    if (!spare->pixels) {
        native_layer_unlock_frame_buffer(spare);
        if (spare->surface) CFRelease(spare->surface);
        spare->surface = NULL;
        __atomic_store_n(&spare->busy, 0, __ATOMIC_RELEASE);
        return NULL;
    }
    spare->bytes = bytes;
    spare->width = width;
    spare->height = height;
#ifdef VOX_TEST_LAYER_FRAME_BUFFERS
    ++native_test_frame_buffer_maps;
#endif
    return spare;
}

// The finished frame's image takes ownership of its pooled buffer and
// returns it when released. A frame that publishes a selected immutable
// snapshot instead leaves its buffer unowned.
static CGImageRef native_layer_pooled_frame_image(CGContextRef bitmap,
    VoxLayerFrameBuffer *buffer, BOOL *owned) {
    *owned = NO;
    if (bitmap == vox_frame_snapshot.context && vox_frame_snapshot.image)
        return CGImageRetain(vox_frame_snapshot.image);
    CGContextFlush(bitmap);
    CGDataProviderRef provider = CGDataProviderCreateWithData(buffer, buffer->pixels,
        buffer->bytes, native_layer_release_frame_buffer);
    if (!provider) return NULL;
    __atomic_store_n(&buffer->provider, provider, __ATOMIC_RELEASE);
    *owned = YES;
    // Match CGBitmapContextCreateImage's interpolation preference.
    CGImageRef image = CGImageCreate(buffer->width, buffer->height, 8, 32, buffer->pitch,
        CGBitmapContextGetColorSpace(bitmap), CGBitmapContextGetBitmapInfo(bitmap), provider,
        NULL, true, kCGRenderingIntentDefault);
    // Without an image the provider's release returns the buffer.
    CGDataProviderRelease(provider);
    return image;
}

static IOSurfaceRef native_layer_surface_for_image(CGImageRef image) {
    CGDataProviderRef provider = image ? CGImageGetDataProvider(image) : NULL;
    if (!provider) return NULL;
    for (int index = 0; index < VOX_LAYER_FRAME_BUFFER_CAPACITY; ++index) {
        VoxLayerFrameBuffer *buffer = &native_layer_frame_buffers[index];
        if (__atomic_load_n(&buffer->provider, __ATOMIC_ACQUIRE) == provider)
            return buffer->surface;
    }
    return NULL;
}

// The image keeps the presented bytes immutable for capture and stationary
// snapshots, while Core Animation can consume their shared storage directly.
static CGImageRef native_layer_frame_image(NSView *view) {
    VoxScrollTileFrame *tiles = objc_getAssociatedObject(view, &native_scroll_tile_frame_key);
    if (tiles) {
        IOSurfaceRef surface = native_layer_surface_for_image(tiles->base);
        id contents = surface ? (__bridge id)surface : (__bridge id)tiles->base;
        return view.layer.contents == contents ? native_scroll_tiles_flatten(tiles) : NULL;
    }
    id contents = view.layer.contents;
    if (!contents) return NULL;
    CFTypeID type = CFGetTypeID((__bridge CFTypeRef)contents);
    if (type == CGImageGetTypeID()) return (__bridge CGImageRef)contents;
    if (type != IOSurfaceGetTypeID()) return NULL;
    CGImageRef image = (__bridge CGImageRef)objc_getAssociatedObject(view, &native_layer_frame_image_key);
    return image && (__bridge id)native_layer_surface_for_image(image) == contents ? image : NULL;
}

// The image owns its bitmap storage after the temporary CGContext is released.
// A complete immutable frame becomes one Core Animation image, avoiding Quartz
// uploading and retaining a separate texture for each Skia primitive.
static CGImageRef native_layer_raster_frame_with_submission(NSView *view, CGFloat scale, IMP draw,
    NativeDocumentSubmissionFrame *submission, VoxScrollTileFrame **tiles) {
    VoxNativeLoadStage stage = native_begin_load_stage("native_frame_bitmap");
    @try {
    NSRect bounds = view.bounds;
    if (!draw || !isfinite(scale) || scale <= 0
        || !isfinite(bounds.size.width) || !isfinite(bounds.size.height)
        || bounds.size.width <= 0 || bounds.size.height <= 0) return NULL;
    double pixel_width = ceil(bounds.size.width * scale);
    double pixel_height = ceil(bounds.size.height * scale);
    if (pixel_width > 16384 || pixel_height > 16384) return NULL;
    size_t width = (size_t)pixel_width, height = (size_t)pixel_height;
    if (!width || !height || width > SIZE_MAX / 4 / height) return NULL;
    const char *force_clear = getenv("VOX_CLEAR_OPAQUE_FRAME_BUFFERS");
    BOOL opaque_frame = native_layer_opaque_frames && native_layer_is_browser_view(view);
    BOOL defer_clear = opaque_frame && !(force_clear && *force_clear);
    const char *disable_surface = getenv("VOX_DISABLE_IOSURFACE_FRAMES");
    BOOL shared = !(disable_surface && *disable_surface) && native_layer_is_browser_view(view)
        && width * 4 * height <= 64 * 1024 * 1024;
    VoxLayerFrameBuffer *pooled = native_layer_acquire_frame_buffer(width, height, defer_clear, shared);
    BOOL pooled_owned = NO;
    CGColorSpaceRef color = native_copy_document_render_space();
    CGContextRef bitmap = CGBitmapContextCreate(pooled ? pooled->pixels : NULL, width, height,
        8, pooled ? pooled->pitch : width * 4, color, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(color);
    if (!bitmap) {
        if (pooled) {
            native_layer_unlock_frame_buffer(pooled);
            __atomic_store_n(&pooled->busy, 0, __ATOMIC_RELEASE);
        }
        return NULL;
    }
    CGContextScaleCTM(bitmap, scale, scale);
    CGContextTranslateCTM(bitmap, -bounds.origin.x, -bounds.origin.y);
    NSGraphicsContext *previous = NSGraphicsContext.currentContext;
    CGImageRef image = NULL;
    CGContextRef previous_bitmap = native_layer_document_bitmap;
    BOOL previous_claimed = native_layer_document_bitmap_claimed;
    VoxInitialDocumentClear previous_initial_clear = native_layer_initial_document_clear;
    CGContextRef previous_opaque_context = native_layer_opaque_frame_context;
    BOOL previous_opaque_complete = native_layer_opaque_frame_complete;
    NativeDocumentSubmissionFrame frame = { .bitmap = bitmap,
        .token = ++native_document_submission_sequence };
    NativeDocumentSubmissionFrame *previous_submission = native_document_submission_current;
    VoxFrameSnapshot previous_snapshot = vox_frame_snapshot_begin(bitmap);
    CGContextRef previous_tile_destination = native_scroll_tile_destination;
    BOOL previous_tile_sparse = native_scroll_tile_sparse;
    VoxScrollTileFrame *previous_tile_pending = native_scroll_tile_pending;
    native_scroll_tile_pending = nil;
    native_scroll_tile_destination = tiles && defer_clear && native_layer_is_browser_view(view)
        && !native_layer_copying_capture ? bitmap : NULL;
    native_scroll_tile_sparse = NO;
    @try {
        native_document_submission_current = &frame;
        native_layer_document_bitmap = bitmap;
        native_layer_document_bitmap_claimed = NO;
        native_layer_initial_document_clear = (VoxInitialDocumentClear){0};
        // Completion governs publication even with clearing forced, the pool
        // disabled, or every pooled surface retained by Core Animation.
        native_layer_opaque_frame_context = opaque_frame ? bitmap : NULL;
        native_layer_opaque_frame_complete = NO;
        NSGraphicsContext.currentContext = [NSGraphicsContext
            graphicsContextWithCGContext:bitmap flipped:view.isFlipped];
        ((void (*)(id, SEL, NSRect))draw)(view, @selector(drawRect:), bounds);
        if (!opaque_frame || native_layer_opaque_frame_complete) {
            // The stationary cache can outlive the pool's idle deadline.
            // Publish one Quartz snapshot for both owners so the pool can
            // discard this frame's scratch surface after painting settles.
            if (vox_frame_snapshot.completion || !pooled)
                image = vox_frame_snapshot_copy(bitmap);
            if (!image && pooled)
                image = native_layer_pooled_frame_image(bitmap, pooled, &pooled_owned);
        }
        if (image && tiles && native_scroll_tile_pending && native_layer_opaque_frame_complete) {
            VoxScrollTileFrame *result = native_scroll_tile_pending;
            result->base = CGImageRetain(image);
            result->width = width; result->height = height;
            *tiles = result;
            native_scroll_tile_pending = nil;
        }
    } @finally {
        native_scroll_tiles_drop_pending();
        native_scroll_tile_pending = previous_tile_pending;
        native_scroll_tile_destination = previous_tile_destination;
        native_scroll_tile_sparse = previous_tile_sparse;
        vox_frame_snapshot_complete(image);
        vox_frame_snapshot_restore(previous_snapshot);
        native_document_submission_current = previous_submission;
        native_layer_document_bitmap = previous_bitmap;
        native_layer_document_bitmap_claimed = previous_claimed;
        native_layer_initial_document_clear = previous_initial_clear;
        native_layer_opaque_frame_context = previous_opaque_context;
        native_layer_opaque_frame_complete = previous_opaque_complete;
        NSGraphicsContext.currentContext = previous;
        CGContextRelease(bitmap);
        native_layer_unlock_frame_buffer(pooled);
        if (pooled && !pooled_owned) __atomic_store_n(&pooled->busy, 0, __ATOMIC_RELEASE);
    }
    if (image && submission) *submission = frame;
    return image;
    } @finally { native_finish_load_stage(stage); }
}

static CGImageRef native_layer_raster_frame(NSView *view, CGFloat scale, IMP draw) {
    return native_layer_raster_frame_with_submission(view, scale, draw, NULL, NULL);
}

static BOOL native_layer_can_complete_frame(void) {
    // Only immutable frames without a borrowed V callback enter the mailbox.
    // A cooperative paint can service the main queue while its private bitmap
    // is unfinished: installing an older completed scene neither touches that
    // bitmap nor reenters the document. Waiting for paint to become idle can
    // starve publication while successive display passes keep doing work.
    return YES;
}
static void native_layer_preserve_pending_redraw(NSView *view, uint64_t generation) {
    if (native_layer_presenting || generation == native_layer_redraw_generation
        || native_frame_publication_covers(view,native_layer_redraw_generation,
            native_layer_effective_scale(view))) return;
    // Supplying contents consumes CALayer's display bit. An asynchronous old
    // frame must not consume a newer input's request when no replacement has
    // been prepared. Restore the layer bit even if NSView already looks dirty.
    view.needsDisplay = YES;
    [view.layer setNeedsDisplay];
}
static void native_layer_complete_frame(NSView *view, VoxNativePreparedFrame *frame, BOOL ready) {
    if (!ready) {
        // Preserve the old coherent frame. CPU recovery supersedes other GPU
        // output, including a pending frame prepared before this failure.
        native_frame_publication_cancel(view);
        native_scroll_gpu_tile_failed = YES;
        native_scroll_gpu_tile_frame_failed = YES;
        ++native_layer_redraw_generation;
        view.needsDisplay = YES;
        return;
    }
    if (!NSEqualRects(frame->bounds, view.bounds)) return;
    CGImageRef image = frame->image;
    VoxScrollTileFrame *tiles = (__bridge VoxScrollTileFrame *)frame->tiles;
    CGFloat scale = frame->scale;
    NSRect bounds = frame->bounds;
    uint64_t generation = frame->generation;
    // Disable implicit content/scale animations: an old frame must not be
    // retained for a cross-fade when navigation, selection or scrolling paints.
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    view.layer.opaque = YES;
    view.layer.contentsGravity = kCAGravityResize;
    view.layer.contentsScale = scale;
    IOSurfaceRef surface = native_layer_surface_for_image(image);
    objc_setAssociatedObject(view, &native_layer_frame_image_key,
        surface ? (__bridge id)image : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    view.layer.contents = surface ? (__bridge id)surface : (__bridge id)image;
    if (tiles) native_scroll_tiles_present(view, tiles);
    else native_scroll_tiles_unpresent(view);
    [CATransaction commit];
    if (getenv("VOX_FRAME_SURFACE_DIAGNOSTICS")) {
        int slot=-1;
        for(int index=0;surface && index<VOX_LAYER_FRAME_BUFFER_CAPACITY;++index)
            if(native_layer_frame_buffers[index].surface==surface) { slot=index;break; }
        fprintf(stderr, "Vox frame storage: %s %zux%zu pitch=%zu slot=%d\n",
            surface ? "IOSurface" : "CGImage", CGImageGetWidth(image),
            CGImageGetHeight(image), CGImageGetBytesPerRow(image),slot);
    }
    objc_setAssociatedObject(view, &native_layer_frame_generation_key,
        @(generation), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(view, &native_layer_frame_bounds_key,
        [NSValue valueWithRect:bounds], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    native_layer_preserve_pending_redraw(view,generation);
    native_frame_publication_notify(view,frame->submission.token,native_layer_presenting);
    native_document_submission_acknowledge(&frame->submission);
}

static BOOL native_layer_present_frame(NSView *view, CGFloat scale, IMP draw) {
    VoxNativeLoadStage stage = native_begin_load_stage("native_frame_presentation");
    @try {
    uint64_t generation = native_layer_redraw_generation;
    NSRect bounds = view.bounds;
    BOOL previous_started = native_layer_paint_started;
    uint64_t previous_generation = native_layer_paint_generation;
    double previous_preparation_started = native_layer_preparation_started;
    uintptr_t previous_preparation_view = native_layer_preparation_view;
    native_layer_paint_started = NO;
    double started = native_layer_preparation_started = CACurrentMediaTime();
    native_layer_preparation_view = (uintptr_t)(__bridge void *)view;
    CGImageRef image = NULL;
    NativeDocumentSubmissionFrame submission = {0};
    VoxScrollTileFrame *tiles = nil;
    @try {
        image = native_layer_raster_frame_with_submission(view, scale, draw, &submission, &tiles);
        if (native_layer_paint_started) generation = native_layer_paint_generation;
    } @finally {
        native_layer_paint_started = previous_started;
        native_layer_paint_generation = previous_generation;
        native_layer_preparation_started = previous_preparation_started;
        native_layer_preparation_view = previous_preparation_view;
    }
    if (!image) return NO;
    VoxNativePreparedFrame *frame = [[VoxNativePreparedFrame alloc] init];
    frame->image = image;
    frame->tiles = tiles ? CFRetain((__bridge CFTypeRef)tiles) : NULL;
    frame->submission = submission;
    frame->bounds = bounds;
    frame->scale = scale;
    frame->generation = generation;
    frame->preparation_started = started;
    if (native_frame_prepared_observer)
        native_frame_prepared_observer((__bridge void *)view, submission.token, started);
    @try {
        // First-document submission callbacks carry a borrowed V target. Keep
        // those synchronous; later immutable frames have no application owner
        // pointer and can safely outlive window/navigation work.
        if (tiles && native_scroll_tiles_have_fences(tiles) && !submission.callback && !native_layer_capture_scale
            && getenv("VOX_GPU_FRAME_READINESS_QUEUE")) {
            native_frame_publication_enqueue(view,frame,native_layer_complete_frame,
                native_layer_can_complete_frame);
        } else {
            native_frame_publication_cancel(view);
            native_layer_complete_frame(view,frame,!tiles || native_scroll_tiles_ready(tiles,"publication"));
        }
    } @finally {
#if !__has_feature(objc_arc)
        [frame release];
        [tiles release];
#endif
    }
    return YES;
    } @finally { native_finish_load_stage(stage); }
}

static void native_layer_restore_frame_scale(NSView *view) {
    // A capture at the presentation density has nothing to restore. Preserve
    // existing invalidation, but do not schedule a redundant post-capture frame.
    if (view.layer.contentsScale != native_layer_effective_scale(view))
        view.needsDisplay = YES;
}

static BOOL native_layer_frame_matches_input(NSView *view, CGFloat scale) {
    NSNumber *generation = objc_getAssociatedObject(view, &native_layer_frame_generation_key);
    NSValue *bounds = objc_getAssociatedObject(view, &native_layer_frame_bounds_key);
    VoxScrollTileFrame *tiles = objc_getAssociatedObject(view, &native_scroll_tile_frame_key);
    CGImageRef image = tiles ? tiles->base : native_layer_frame_image(view);
    if (tiles) {
        IOSurfaceRef surface = native_layer_surface_for_image(image);
        if (view.layer.contents != (surface ? (__bridge id)surface : (__bridge id)image)) return NO;
    }
    if (!generation || !bounds || !image
        || generation.unsignedLongLongValue != native_layer_redraw_generation
        || !NSEqualRects(bounds.rectValue, view.bounds) || view.layer.contentsScale != scale) return NO;
    return CGImageGetWidth(image) == ceil(view.bounds.size.width * scale)
        && CGImageGetHeight(image) == ceil(view.bounds.size.height * scale);
}

static BOOL native_layer_frame_is_current(NSView *view, CGFloat scale) {
    return !view.needsDisplay && native_layer_frame_matches_input(view, scale);
}

static void native_layer_draw(id self, SEL command, NSRect rect) {
    NSView *view = self;
    if (native_layer_copying_capture
        && native_layer_frame_matches_input(view, native_layer_effective_scale(view))) {
        CGContextRef context = NSGraphicsContext.currentContext.CGContext;
        if (context) {
            CGContextSaveGState(context);
            if (view.isFlipped) {
                CGContextTranslateCTM(context, 0, NSMinY(view.bounds) + NSMaxY(view.bounds));
                CGContextScaleCTM(context, 1, -1);
            }
            CGContextSetBlendMode(context, kCGBlendModeCopy);
            CGContextDrawImage(context, view.bounds, native_layer_frame_image(view));
            CGContextRestoreGState(context);
            if (getenv("VOX_PROFILE_INSTRUCTIONS")) fprintf(stderr, "Vox capture draw: copied presented raster\n");
            return;
        }
    }
    if (native_layer_original_draw)
        ((void (*)(id, SEL, NSRect))native_layer_original_draw)(self, command, rect);
}

static BOOL native_layer_wants_update(id self, SEL command) {
    (void)self; (void)command;
    return YES;
}

static void native_layer_queue_offscreen_frame(NSView *view);

static void native_layer_update(id self, SEL command) {
    (void)command;
    if (native_frame_timeline_enabled())
        fprintf(stderr, "VOX_TIMELINE update t=%.6f presenting=%d work=%d dirty=%d\n", native_frame_timeline_now(),
            native_layer_presenting, native_layer_document_work_active, ((NSView *)self).needsDisplay);
    if (native_layer_presenting || native_layer_document_work_active) return;
    // AppKit may dirty layers as part of cacheDisplayInRect:. Their document
    // input has not changed; keep the immutable pixels prepared for this copy.
    if (native_layer_copying_capture
        && native_layer_frame_matches_input(self, native_layer_effective_scale(self))) {
        if (getenv("VOX_PROFILE_INSTRUCTIONS")) fprintf(stderr, "Vox capture update: retained presented raster\n");
        return;
    }
    native_layer_presenting = YES;
    BOOL prepared = NO;
    @try {
    @autoreleasepool {
        prepared = native_layer_present_frame(self, native_layer_effective_scale(self),
            native_layer_original_draw);
    }
    } @finally {
        native_layer_presenting = NO;
        native_frame_publication_flush_notifications();
    }
    // Loading throttles schedule their own deadline. Retaining an older frame
    // must not turn its stale generation into an immediate redraw loop.
    if (!prepared) return;
    if (native_frame_timeline_enabled())
        fprintf(stderr, "VOX_TIMELINE updated t=%.6f\n", native_frame_timeline_now());
    // AppKit clears needsDisplay after updateLayer returns. Input or timers
    // serviced during replay can dirty this very layer, then lose that dirty
    // bit at the end of the current display pass. Deliver the retained request
    // once the pass has finished rather than waiting for an unrelated timer.
    NSView *view = self;
    NSNumber *painted = objc_getAssociatedObject(view, &native_layer_frame_generation_key);
    if (painted && painted.unsignedLongLongValue != native_layer_redraw_generation
        && !native_frame_publication_covers(view, native_layer_redraw_generation,
            native_layer_effective_scale(view))) {
        dispatch_async(dispatch_get_main_queue(), ^{
            // Another display pass can finish before this delivery runs. Its
            // completed preparation already covers the retained request; do
            // not dirty that fresh frame again. Leave an existing dirty bit
            // intact, and keep requests without a matching preparation/view.
            if (!getenv("VOX_DISABLE_COVERED_LAYER_REDRAWS")
                && native_layer_last_preparation_view == (uintptr_t)(__bridge void *)view
                && native_layer_last_prepared_generation == native_layer_redraw_generation
                && native_layer_frame_matches_input(view, native_layer_effective_scale(view))) {
                if (getenv("VOX_LAYER_REDRAW_DELIVERY_DIAGNOSTICS"))
                    fprintf(stderr, "VOX_LAYER_REDRAW_DELIVERY skipped=1 generation=%llu\n",
                        (unsigned long long)native_layer_redraw_generation);
                return;
            }
            view.needsDisplay = YES;
            if (native_layer_updates_offscreen) native_layer_queue_offscreen_frame(view);
        });
    }
}

static void native_layer_moved_to_window(id self, SEL command) {
    native_frame_publication_cancel(self);
    if (native_layer_original_move)
        ((void (*)(id, SEL))native_layer_original_move)(self, command);
    NSView *view = self;
    // Frames are rasterized in sRGB. Matching the window's color space lets the
    // window server color-match on the GPU; otherwise Core Animation converts
    // every complete frame to the display's space on the CPU before commit.
    if (view.window) view.window.colorSpace = NSColorSpace.sRGBColorSpace;
    view.wantsLayer = YES;
    view.layer.opaque = YES;
    view.layer.contentsGravity = kCAGravityResize;
    view.layerContentsRedrawPolicy = NSViewLayerContentsRedrawOnSetNeedsDisplay;
    view.needsDisplay = YES;
}

static void native_layer_backing_changed(id self, SEL command) {
    native_frame_publication_cancel(self);
    if (native_layer_original_backing)
        ((void (*)(id, SEL))native_layer_original_backing)(self, command);
    ++native_layer_redraw_generation;
    [(NSView *)self setNeedsDisplay:YES];
}

static void native_layer_frame_size_changed(id self, SEL command, NSSize size) {
    NSSize previous = [(NSView *)self frame].size;
    if (native_layer_original_frame_size)
        ((void (*)(id, SEL, NSSize))native_layer_original_frame_size)(self, command, size);
    if (!NSEqualSizes(previous, size)) {
        native_frame_publication_cancel(self);
        ++native_layer_redraw_generation;
        [(NSView *)self setNeedsDisplay:YES];
    }
}

static BOOL native_layer_parent_wants_update(id self, SEL command) {
    if (native_layer_has_browser_child(self)) return YES;
    return native_layer_original_parent_wants_update
        ? ((BOOL (*)(id, SEL))native_layer_original_parent_wants_update)(self, command)
        : NO;
}

static void native_layer_parent_update(id self, SEL command) {
    if (native_frame_timeline_enabled())
        fprintf(stderr, "VOX_TIMELINE parent_update t=%.6f child=%d\n", native_frame_timeline_now(),
            native_layer_has_browser_child(self));
    if (!native_layer_has_browser_child(self)) {
        if (native_layer_original_parent_update)
            ((void (*)(id, SEL))native_layer_original_parent_update)(self, command);
        return;
    }
    // The Sokol parent still owns display timing and pending window closure.
    // Its native branch skips the V frame; only the Cocoa child paints it.
    NSGraphicsContext *previous = NSGraphicsContext.currentContext;
    @try {
        NSGraphicsContext.currentContext = nil;
        if (native_layer_original_parent_draw)
            ((void (*)(id, SEL, NSRect))native_layer_original_parent_draw)(self,
                @selector(drawRect:), [(NSView *)self bounds]);
    } @finally {
        NSGraphicsContext.currentContext = previous;
    }
}

static IMP native_layer_replace_method(Class klass, SEL selector, IMP replacement,
    const char *fallback_encoding) {
    Method method = class_getInstanceMethod(klass, selector);
    IMP previous = method ? method_getImplementation(method) : NULL;
    const char *encoding = method ? method_getTypeEncoding(method) : fallback_encoding;
    if (!class_addMethod(klass, selector, replacement, encoding))
        class_replaceMethod(klass, selector, replacement, encoding);
    return previous;
}

static void native_install_browser_layer_presentation(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Class browser = NSClassFromString(@"MyView2");
        Class parent = NSClassFromString(@"_sapp_macos_view");
        if (!browser || !parent) return;
        native_layer_original_draw = native_layer_replace_method(browser,
            @selector(drawRect:), (IMP)native_layer_draw, "v@:{CGRect={CGPoint=dd}{CGSize=dd}}");
        native_layer_original_move = native_layer_replace_method(browser,
            @selector(viewDidMoveToWindow), (IMP)native_layer_moved_to_window, "v@:");
        native_layer_original_backing = native_layer_replace_method(browser,
            @selector(viewDidChangeBackingProperties), (IMP)native_layer_backing_changed, "v@:");
        native_layer_original_frame_size = native_layer_replace_method(browser,
            @selector(setFrameSize:), (IMP)native_layer_frame_size_changed, "v@:{CGSize=dd}");
        native_layer_replace_method(browser, @selector(wantsUpdateLayer),
            (IMP)native_layer_wants_update, "B@:");
        native_layer_replace_method(browser, @selector(updateLayer),
            (IMP)native_layer_update, "v@:");
        native_layer_original_parent_draw = method_getImplementation(
            class_getInstanceMethod(parent, @selector(drawRect:)));
        native_layer_original_parent_wants_update = native_layer_replace_method(parent,
            @selector(wantsUpdateLayer), (IMP)native_layer_parent_wants_update, "B@:");
        native_layer_original_parent_update = native_layer_replace_method(parent,
            @selector(updateLayer), (IMP)native_layer_parent_update, "v@:");
        if (native_frame_timeline_enabled()) {
            Method add = class_getInstanceMethod(CALayer.class, @selector(addAnimation:forKey:));
            native_timeline_original_add_animation = method_setImplementation(add,
                (IMP)native_timeline_add_animation);
        }
    });
}

static void native_layer_prepare_capture(NSView *view, BOOL render) {
    if (native_layer_is_browser_view(view)) {
        if (render) {
            // Capture the current presented pixels without delivering another
            // V frame. Dirty, resized, superseded or differently scaled frames
            // still take the ordinary draw path.
            if (!native_layer_frame_is_current(view, native_layer_effective_scale(view))) {
                if (getenv("VOX_PROFILE_INSTRUCTIONS")) {
                    NSNumber *generation = objc_getAssociatedObject(view, &native_layer_frame_generation_key);
                    fprintf(stderr, "Vox capture stale frame: dirty=%d generation=%llu/%llu scale=%g/%g\n",
                        view.needsDisplay, generation.unsignedLongLongValue,
                        (unsigned long long)native_layer_redraw_generation,
                        (double)view.layer.contentsScale, (double)native_layer_effective_scale(view));
                }
                native_layer_update(view, @selector(updateLayer));
                if (getenv("VOX_PROFILE_INSTRUCTIONS")) fprintf(stderr, "Vox capture frame: rasterized\n");
            } else if (getenv("VOX_PROFILE_INSTRUCTIONS")) {
                fprintf(stderr, "Vox capture frame: reused\n");
            }
        }
        else native_layer_restore_frame_scale(view);
    }
    for (NSView *child in view.subviews) native_layer_prepare_capture(child, render);
}

// Cooperative document work can service main-queue timers while an old frame
// remains presented. Capture only after that work and any layer draw finish,
// so the logical-resolution redraw below cannot reuse a backing-scale image.
static void native_when_document_work_idle(dispatch_block_t capture) {
    if (native_layer_document_work_active || native_layer_presenting) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_MSEC),
            dispatch_get_main_queue(), ^{
                native_when_document_work_idle(capture);
            });
        return;
    }
    capture();
}

// AppKit only schedules display passes for ordered windows. Use the same
// canvas update on the main queue for a hidden screenshot host.
// AppKit's display pass skips a window without a window-server device, which
// the hidden capture host defers. Its canvas can then keep a stale
// needsDisplay over a current frame, and capture falls back to re-rendering
// the view tree. Run the update that display pass would, as the queued
// offscreen frame does.
static void native_layer_display_offscreen_if_needed(NSView *view) {
    if (!native_layer_updates_offscreen || !view) return;
    if (!native_layer_is_browser_view(view)) {
        for (NSView *child in view.subviews) native_layer_display_offscreen_if_needed(child);
        return;
    }
    if (!view.needsDisplay || !view.window) return;
    view.needsDisplay = NO;
    native_layer_update(view, @selector(updateLayer));
    // Like AppKit's pass, clear the bit after the update too: a request made
    // during replay can dirty the canvas again, and the update re-delivers any
    // newer input its frame did not cover. A frame behind the input stays dirty.
    BOOL redirtied = view.needsDisplay;
    BOOL current = native_layer_frame_matches_input(view, native_layer_effective_scale(view));
    if (current) view.needsDisplay = NO;
    if (getenv("VOX_PROFILE_INSTRUCTIONS"))
        fprintf(stderr, "Vox capture offscreen display: redirtied=%d current=%d\n", redirtied, current);
}

static void native_layer_queue_offscreen_frame(NSView *view) {
    if (!native_layer_is_browser_view(view)) {
        for (NSView *child in view.subviews) native_layer_queue_offscreen_frame(child);
        return;
    }
    static BOOL queued;
    if (queued) return;
    queued = YES;
    dispatch_async(dispatch_get_main_queue(), ^{
        native_when_document_work_idle(^{
            queued = NO;
            if (!view.window) return;
            view.needsDisplay = NO;
            native_layer_update(view, @selector(updateLayer));
        });
    });
}

// Both screenshot entry points use this scoped override. AppKit's ordinary
// NSView capture API remains unchanged for every other application/view.
static void native_cache_display_in_bitmap(NSView *view, NSRect bounds,
    NSBitmapImageRep *bitmap) {
    CGFloat previous = native_layer_capture_scale;
    CGFloat scale_x = bounds.size.width > 0 ? bitmap.pixelsWide / bounds.size.width : 1;
    CGFloat scale_y = bounds.size.height > 0 ? bitmap.pixelsHigh / bounds.size.height : 1;
    native_layer_capture_scale = fmax(scale_x, scale_y);
    @try {
        native_layer_prepare_capture(view, YES);
        BOOL previous_copying = native_layer_copying_capture;
        native_layer_copying_capture = YES;
        @try {
            [view cacheDisplayInRect:bounds toBitmapImageRep:bitmap];
        } @finally {
            native_layer_copying_capture = previous_copying;
        }
    } @finally {
        native_layer_capture_scale = previous;
        native_layer_prepare_capture(view, NO);
    }
}
#endif
