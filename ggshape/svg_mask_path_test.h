#include "../native/include/native_svg_mask_path_darwin.h"

extern int vox_test_mask_raster(uint8_t *, int, int, int, int, VoxGraphitePath *);

static int vox_test_mask_path(uint8_t *pixels, int size, const float *segments,
    int count, float x, float y, float scale, int stroke, int clipped)
{
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef context = CGBitmapContextCreate(pixels, size, size, 8, size * 4,
        space, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(space);
    if (!context) return 0;
    CGContextSetRGBFillColor(context, 1, 1, 1, 1);
    CGContextFillRect(context, CGRectMake(0, 0, size, size));
    if (clipped) {
        CGContextClipToRect(context, CGRectMake(0, 0, 24, size));
        CGContextSetAlpha(context, .5);
    }
    CGContextTranslateCTM(context, x, size - y);
    CGContextScaleCTM(context, scale, -scale);
    VoxGraphitePath path = {0};
    path.segments = segments; path.segment_count = count; path.even_odd = 1;
    path.red = path.green = path.blue = 12; path.alpha = 255;
    path.opacity = 1; path.stroke = stroke; path.stroke_width = 3;
    path.line_cap = 1; path.line_join = 1; path.miter_limit = 4;
    // Disable rectangle recognition for these coverage checks. The native mask
    // layer tests exercise the bounded rectangle path with its actual outline.
    CGMutablePathRef outline = CGPathCreateMutable();
    if (!outline) {
        CGContextRelease(context);
        return 0;
    }
    int drawn = native_raster_svg_mask_path(context, &path, outline, vox_test_mask_raster, NULL);
    CGPathRelease(outline);
    CGContextRelease(context);
    return drawn;
}

static int vox_check_mask_cache(void) {
    VoxMaskPathCache cache = {0};
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    float segments[24] = {0};
    segments[12] = 1;
    segments[13] = 4;
    VoxGraphitePath draw = {0};
    draw.segments = segments;
    draw.segment_count = 2;
    draw.matrix[0] = draw.matrix[4] = draw.matrix[8] = draw.opacity = 1;
    draw.alpha = 255;
    draw.stroke = 1;
    draw.stroke_width = 1;
    int ok = 1;
    for (int i = 0; i < 7; ++i) {
        if (i == 2) segments[13] = 7;
        if (i == 3) draw.matrix[5] = 1;
        if (i == 4) draw.alpha = 128;
        if (i == 6) native_clear_mask_paths(&cache);
        CGImageRef image = native_mask_path_image(&cache, space, i >= 5 ? 10 : 8, 8,
            &draw, vox_test_mask_raster);
        if (!image) { ok = 0; break; }
        CGImageRelease(image);
        if (cache.next != (i == 0 || i == 6 ? 1 : i)) { ok = 0; break; }
    }
    native_clear_mask_paths(&cache);
    CGColorSpaceRelease(space);
    return ok;
}
