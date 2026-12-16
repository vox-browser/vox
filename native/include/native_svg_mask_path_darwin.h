#ifndef VOX_NATIVE_SVG_MASK_PATH_DARWIN_H
#define VOX_NATIVE_SVG_MASK_PATH_DARWIN_H

#include <CoreGraphics/CoreGraphics.h>
#include <math.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include "native_graphite_bridge.h"

typedef int (*VoxMaskPathRaster)(uint8_t *, int, int, int, int, VoxGraphitePath *);

// Use the GG raster's top-down pixel coordinates. Keep a transparent fringe
// and restrict rebasing to rectangles whose device edges are exactly integral.
static CGRect native_svg_mask_path_raster_bounds(CGPathRef outline, const float *matrix,
    CGRect canvas)
{
    CGRect rect;
    if (matrix[1] != 0 || matrix[3] != 0 || !CGPathIsRect(outline, &rect)) return canvas;
    double x0 = CGRectGetMinX(rect) * matrix[0], x1 = CGRectGetMaxX(rect) * matrix[0];
    double y0 = CGRectGetMinY(rect) * matrix[4], y1 = CGRectGetMaxY(rect) * matrix[4];
    // Match both fused and separate multiply-adds in the device transform.
    if ((float)x0 != x0 || (float)x1 != x1 || (float)y0 != y0 || (float)y1 != y1)
        return canvas;
    double left = fmin(x0, x1) + matrix[2], right = fmax(x0, x1) + matrix[2];
    double top = fmin(y0, y1) + matrix[5], bottom = fmax(y0, y1) + matrix[5];
    if (!(left >= 0 && right <= canvas.size.width && right > left
        && top >= 0 && bottom <= canvas.size.height && bottom > top)
        || left != floor(left) || right != floor(right)
        || top != floor(top) || bottom != floor(bottom)) return canvas;
    CGRect ink = CGRectMake(left, top, right - left, bottom - top);
    CGRect bounds = CGRectIntersection(CGRectInset(ink, -1, -1), canvas);
    double shift_x = (double)matrix[2] - bounds.origin.x;
    double shift_y = (double)matrix[5] - bounds.origin.y;
    if ((float)shift_x != shift_x || (float)shift_y != shift_y) return canvas;
    return bounds;
}

// A filled Bezier stays inside the hull of its endpoints and controls.
// Keep the device origin fixed so trimming trailing rows and columns does
// not change subpixel coverage. Leave two pixels for rounding and AA.
static CGRect native_mask_fill_extent(const VoxGraphitePath *path, const float *m, CGRect canvas)
{
    if (!path->segments || path->segment_count <= 0 || path->segments[0] != 0
        || m[1] != 0 || m[3] != 0 || fabs(m[2]) > 65536 || fabs(m[5]) > 65536)
        return canvas;
    double right = 0, bottom = 0;
    const float *s = path->segments;
    for (int i = 0; i < path->segment_count; i++, s += 12) {
        if (s[0] == 5) continue;
        int points = s[0] == 0 || s[0] == 1 ? 1 : s[0] == 2 ? 2 : s[0] == 3 ? 3 : 0;
        if (!points) return canvas;
        for (int j = 1; j <= points * 2; j += 2) {
            double x = (double)s[j] * m[0] + m[2];
            double y = (double)s[j + 1] * m[4] + m[5];
            if (!(fabs(x) <= 65536 && fabs(y) <= 65536)) return canvas;
            right = fmax(right, x);
            bottom = fmax(bottom, y);
        }
    }
    return CGRectMake(0, 0, fmin(canvas.size.width, ceil(right) + 2),
        fmin(canvas.size.height, ceil(bottom) + 2));
}

// Bound the same top-down device path before allocating the Quartz mask.
// A zero result requires full storage. Keep the original top edge and a
// four-CSS-pixel transparent fringe beyond the antialiased path bounds.
static int32_t native_mask_fill_rows(CGRect rect, double scale, float canvas_height,
    const float *data, int32_t count, const float *transform,
    float page_x, float page_y, float scroll_y)
{
    if ((scale != 1 && scale != 2) || CGRectIsEmpty(rect)
        || !CGRectEqualToRect(rect, CGRectIntegral(rect))
        || rect.size.width * scale > 16384 || rect.size.height * scale > 16384
        || rect.size.width * rect.size.height * scale * scale <= 128 * 1024
        || transform[1] != 0 || transform[2] != 0) return 0;
    float tx = page_x + transform[4];
    float ty = canvas_height - page_y + scroll_y - transform[5];
    float matrix[9] = {transform[0] * scale, 0, (tx - CGRectGetMinX(rect)) * scale,
        0, transform[3] * scale, (CGRectGetMaxY(rect) - ty) * scale, 0, 0, 1};
    VoxGraphitePath path = {.segments = data, .segment_count = count};
    CGRect canvas = CGRectMake(0, 0, rect.size.width * scale, rect.size.height * scale);
    CGRect ink = native_mask_fill_extent(&path, matrix, canvas);
    CGFloat rows = ceil(ink.size.height / scale) + 4;
    return rows * 2 < rect.size.height ? (int32_t)rows : 0;
}

// Cache only the uncomposited GG image. The caller owns one ring per frame,
// bounded to 1 MiB of RGBA pixels plus the copied path descriptors.
enum { VoxMaskPathSlots = 16, VoxMaskPathSegments = 64 };
typedef struct {
    VoxGraphitePath draw;
    float segments[12 * VoxMaskPathSegments];
    CGImageRef image;
} VoxMaskPathEntry;

typedef struct {
    VoxMaskPathEntry entries[VoxMaskPathSlots];
    unsigned next;
} VoxMaskPathCache;

static void native_clear_mask_paths(VoxMaskPathCache *cache)
{
    for (unsigned i = 0; i < VoxMaskPathSlots; i++) {
        if (cache->entries[i].image) CGImageRelease(cache->entries[i].image);
        cache->entries[i].image = NULL;
    }
    cache->next = 0;
}

static CGImageRef native_mask_path_image(VoxMaskPathCache *cache, CGColorSpaceRef space,
    size_t width, size_t height, VoxGraphitePath *draw, VoxMaskPathRaster raster)
{
    if (width > 128 || height > 128 || draw->gradient || draw->stops || !draw->segments
        || draw->segment_count <= 0 || draw->segment_count > VoxMaskPathSegments) cache = NULL;
    // Neither address identifies the content. Compare all paint parameters,
    // including the rebased device matrix, then the serialized segment bytes.
    VoxGraphitePath key = *draw;
    key.segments = NULL;
    size_t bytes = cache ? draw->segment_count * 12 * sizeof(float) : 0;
    if (cache) {
        for (unsigned i = 0; i < VoxMaskPathSlots; i++) {
            VoxMaskPathEntry *entry = &cache->entries[i];
            if (entry->image && CGImageGetWidth(entry->image) == width
                && CGImageGetHeight(entry->image) == height
                && CGImageGetColorSpace(entry->image) == space
                && !memcmp(&entry->draw, &key, sizeof(key))
                && !memcmp(entry->segments, draw->segments, bytes)) {
                if (getenv("VOX_MASK_PATH_TRACE")) fprintf(stderr, "Vox mask path hit\n");
                return CGImageRetain(entry->image);
            }
        }
    }
    if (getenv("VOX_MASK_PATH_TRACE")) fprintf(stderr, "Vox mask path raster %zu %zu %d\n",
        width, height, draw->segment_count);
    CGContextRef staging = CGBitmapContextCreate(NULL, width, height, 8, width * 4,
        space, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    if (!staging) return NULL;
    uint8_t *pixels = CGBitmapContextGetData(staging);
    int drawn = pixels && raster(pixels, (int)width, (int)height, (int)(width * 4), 0, draw);
    CGImageRef image = drawn ? CGBitmapContextCreateImage(staging) : NULL;
    CGContextRelease(staging);
    if (image && cache) {
        VoxMaskPathEntry *entry = &cache->entries[cache->next++ % VoxMaskPathSlots];
        if (entry->image) CGImageRelease(entry->image);
        entry->image = CGImageRetain(image);
        entry->draw = key;
        memcpy(entry->segments, draw->segments, bytes);
    }
    return image;
}

// Mask paths use the same V/GG coverage as document SVGs. Quartz still owns
// the bitmap, its clip and group opacity; publish an uncomposited path image
// through that context rather than bypassing its graphics state.
static int native_raster_svg_mask_path(CGContextRef context,
    const VoxGraphitePath *path, CGPathRef outline, VoxMaskPathRaster raster, VoxMaskPathCache *cache)
{
    if (!context || !path || !raster || !CGBitmapContextGetData(context)
        || CGBitmapContextGetBitsPerComponent(context) != 8
        || CGBitmapContextGetBitsPerPixel(context) != 32) return 0;
    size_t width = CGBitmapContextGetWidth(context), height = CGBitmapContextGetHeight(context);
    if (!width || !height || width > 16384 || height > 16384
        || width * height > 8u * 1024u * 1024u) return 0;
    CGAffineTransform ctm = CGContextGetCTM(context);
    if (!isfinite(ctm.a) || !isfinite(ctm.b) || !isfinite(ctm.c)
        || !isfinite(ctm.d) || !isfinite(ctm.tx) || !isfinite(ctm.ty)
        || ctm.a * ctm.d == ctm.b * ctm.c) return 0;
    // Offscreen masks can still own a 1x1 backing store. Only a proven
    // empty clip makes the draw a no-op, regardless of bitmap dimensions.
    if (!getenv("VOX_FORCE_EMPTY_MASK_PATHS") && CGRectIsEmpty(CGContextGetClipBoundingBox(context))) {
        if (getenv("VOX_MASK_PATH_TRACE")) fprintf(stderr, "Vox mask path clipped\n");
        return 1;
    }
    CGColorSpaceRef space = CGBitmapContextGetColorSpace(context);
    if (!space || CGColorSpaceGetModel(space) != kCGColorSpaceModelRGB) return 0;
    CGRect bounds = CGRectMake(0, 0, width, height);
    VoxGraphitePath draw = *path;
    float matrix[9] = {ctm.a, ctm.c, ctm.tx, -ctm.b, -ctm.d, height - ctm.ty, 0, 0, 1};
    if (!path->stroke) bounds = native_svg_mask_path_raster_bounds(outline, matrix, bounds);
    if (!path->stroke && (width > 128 || height > 128)
        && bounds.size.width == width && bounds.size.height == height
        && !getenv("VOX_FULL_MASK_FILL")) {
        bounds = native_mask_fill_extent(path, matrix, bounds);
    }
    matrix[2] -= bounds.origin.x;
    matrix[5] -= bounds.origin.y;
    memcpy(draw.matrix, matrix, sizeof(matrix));
    size_t raster_width = (size_t)bounds.size.width, raster_height = (size_t)bounds.size.height;
    CGImageRef image = native_mask_path_image(cache, space, raster_width, raster_height, &draw, raster);
    if (image) {
        CGContextSaveGState(context);
        CGContextConcatCTM(context, CGAffineTransformInvert(ctm));
        CGContextSetInterpolationQuality(context, kCGInterpolationNone);
        CGRect device = CGRectMake(bounds.origin.x, height - CGRectGetMaxY(bounds),
            bounds.size.width, bounds.size.height);
        CGContextDrawImage(context, device, image);
        CGContextRestoreGState(context);
        CGImageRelease(image);
    }
    return image != NULL;
}

#endif
