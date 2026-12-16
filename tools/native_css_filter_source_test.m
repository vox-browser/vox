#import <Cocoa/Cocoa.h>
#import <CoreImage/CoreImage.h>
#include <assert.h>
#include <mach/mach.h>
#include "native/include/native_layer_presentation_darwin.h"
#include "native/include/native_bitmap_snapshot_darwin.h"
typedef struct { uint8_t r, g, b, a; } gg__Color;
typedef struct { int unused; } gg__Image;
static CGContextRef native_font_compositing_context;
static int native_font_compositing_transparency_depth;
static CGFloat native_svg_mask_backing_scale(void) { return 2; }
#define VOX_TEST_CSS_DROP_SHADOW_DRAW_CLIP 1
#include "native_document_canvas_entry_points.inc"

static NSData *pack_pixels(CGImageRef image) {
    CFDataRef bytes = CGDataProviderCopyData(CGImageGetDataProvider(image));
    size_t width = CGImageGetWidth(image), height = CGImageGetHeight(image);
    size_t pitch = CGImageGetBytesPerRow(image);
    NSMutableData *packed = [NSMutableData dataWithLength:width * height * 4];
    for (size_t y = 0; y < height; ++y)
        memcpy((uint8_t *)packed.mutableBytes + y * width * 4,
            CFDataGetBytePtr(bytes) + y * pitch, width * 4);
    CFRelease(bytes);
    return packed;
}

static NSData *render_pixels(CIImage *input, CGRect bounds) {
    CIImage *blurred = native_apply_css_blur(input, 1.25);
    CGImageRef image = [native_css_filter_ci_context createCGImage:blurred
        fromRect:bounds format:kCIFormatRGBA8 colorSpace:native_css_filter_color_space];
    assert(image);
    NSData *pixels = pack_pixels(image);
    CGImageRelease(image);
    return pixels;
}

static void check_formats_and_ownership(void) {
    int comparisons = 0;
    for (int format = 0; format < 5; ++format) for (int wide = 0; wide < 2; ++wide) {
        CIImage *candidate;
        NSData *expected;
        CGRect bounds = CGRectMake(0, 0, 63 + wide, 49);
        @autoreleasepool {
            size_t width = bounds.size.width, height = bounds.size.height;
            size_t pitch = width * 4 + 16;
            NSMutableData *pixels = [NSMutableData dataWithLength:height * pitch];
            for (size_t y = 0; y < height; ++y) for (size_t x = 0; x < width; ++x) {
                uint8_t *p = (uint8_t *)pixels.mutableBytes + y * pitch + x * 4;
                uint8_t alpha = (x * 13 + y * 19) % 256;
                p[0] = (x * 3 + y * 7) % (alpha + 1);
                p[1] = (x * 11 + y * 5) % (alpha + 1);
                p[2] = (x * 17 + y * 3) % (alpha + 1);
                p[3] = alpha;
                if (format == 1) { uint8_t r = p[0]; p[0] = p[2]; p[2] = r; }
            }
            CGColorSpaceRef color = CGColorSpaceCreateWithName(wide ? kCGColorSpaceDisplayP3 : kCGColorSpaceSRGB);
            CGBitmapInfo info = format == 1
                ? kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little
                : (format == 2 ? kCGImageAlphaLast : format == 4 ? kCGImageAlphaNoneSkipLast
                    : kCGImageAlphaPremultipliedLast) | kCGBitmapByteOrder32Big;
            CGFloat decode[] = {1, 0, 0, 1, 0, 1};
            CGDataProviderRef provider = CGDataProviderCreateWithCFData((__bridge CFDataRef)pixels);
            CGImageRef image = CGImageCreate(width, height, 8, 32, pitch, color, info,
                provider, format == 3 ? decode : NULL, false, kCGRenderingIntentDefault);
            assert(image);
            expected = render_pixels([CIImage imageWithCGImage:image], bounds);
            candidate = native_css_filter_source_image(image);
            CGImageRelease(image);
            CGDataProviderRelease(provider);
            CGColorSpaceRelease(color);
        }
        // Only the new CIImage and expected output survive the source owners.
        @autoreleasepool {
            NSMutableData *churn = [NSMutableData dataWithLength:4 * 1024 * 1024];
            memset(churn.mutableBytes, 0xa7, churn.length);
            assert([expected isEqualToData:render_pixels(candidate, bounds)]);
        }
        ++comparisons;
    }
    [native_css_filter_ci_context clearCaches];
    fprintf(stderr, "PASS %d exact padded RGBA/BGRA, opaque, straight-alpha, decode-array and source-lifetime comparisons\n", comparisons);
}

static void check_backdrop_snapshot_blocks(void) {
    const size_t block = 16384;
    for (size_t tail = 0; tail <= 7; tail += 7) {
        size_t length = 32 * block + tail;
        UInt8 *bytes = calloc(length, 1);
        assert(bytes);
        for (int mode = 0; mode < 3; ++mode) {
            memset(bytes, mode == 2 ? 0xab : 0, length);
            if (mode == 1) {
                bytes[block - 1] = 9;
                bytes[3 * block] = 12;
                bytes[4 * block + 1] = 42;
                bytes[length - 1] = 81;
            }
            CFDataRef dense = CFDataCreate(NULL, bytes, length);
            CFDataRef snapshot = native_snapshot_backdrop_bytes(bytes, length);
            memset(bytes, 0xff, length);
            assert(snapshot && CFEqual(dense, snapshot));
            CFRelease(snapshot);
            CFRelease(dense);
        }
        free(bytes);
    }
}

static void check_backdrop_snapshot_ownership(void) {
    const size_t width = 64, height = 40, pitch = width * 4 + 32;
    CGColorSpaceRef color = CGColorSpaceCreateWithName(kCGColorSpaceDisplayP3);
    CGContextRef context = CGBitmapContextCreate(NULL, width, height, 8, pitch, color,
        kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    assert(context);
    CGContextSetRGBFillColor(context, 0.8, 0.31, 0.15, 0.76);
    CGContextFillEllipseInRect(context, CGRectMake(3, 2, 55, 31));
    CGImageRef reference = CGBitmapContextCreateImage(context);
    assert(reference);
    CGRect area = CGRectMake(0, 0, width, height);
    NSData *expected = render_pixels(native_css_filter_source_image(reference), area);
    CGImageRelease(reference);

    NativeCSSBackdropBitmap bitmap = native_copy_css_backdrop_bitmap(context);
    assert(bitmap.bytes && bitmap.width == width && bitmap.height == height && bitmap.pitch == pitch);
    CGContextClearRect(context, area);
    CGContextRelease(context);
    CGColorSpaceRelease(color);

    CIImage *input = [CIImage imageWithBitmapData:(__bridge NSData *)bitmap.bytes
        bytesPerRow:bitmap.pitch size:area.size format:bitmap.format colorSpace:bitmap.color_space];
    CFRelease(bitmap.bytes);
    CGColorSpaceRelease(bitmap.color_space);
    assert([expected isEqualToData:render_pixels(input, area)]);
}

static void check_completed_bitmap_ownership(void) {
    const size_t width = 61, height = 47, pitch = width * 4 + 28;
    CGRect bounds = CGRectMake(0, 0, width, height);
    for (int bgra = 0; bgra <= 1; ++bgra) for (int wide = 0; wide <= 1; ++wide) {
        CIImage *candidate;
        NSData *expected;
        @autoreleasepool {
            CGColorSpaceRef color = CGColorSpaceCreateWithName(wide
                ? kCGColorSpaceDisplayP3 : kCGColorSpaceSRGB);
            CGBitmapInfo info = bgra ? kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little
                : kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big;
            CGContextRef context = CGBitmapContextCreate(NULL, width, height, 8, pitch, color, info);
            assert(context);
            CGContextSetRGBFillColor(context, .15, .78, .42, .73);
            CGContextFillEllipseInRect(context, CGRectMake(1.25, 2.5, 53, 42));
            CGContextSetRGBFillColor(context, .84, .55, .36, .61);
            CGContextFillRect(context, CGRectMake(9, 10.5, 17, 25));
            CGImageRef old_source = native_take_bitmap_image(CGContextRetain(context));
            assert(old_source);
            expected = render_pixels(native_css_filter_source_image(old_source), bounds);
            CGImageRelease(old_source);
            candidate = native_css_filter_completed_bitmap(context);
            assert(candidate && CGRectEqualToRect(candidate.extent, bounds));
            CGContextRelease(context);
            CGColorSpaceRelease(color);
        }
        @autoreleasepool {
            assert([expected isEqualToData:render_pixels(candidate, bounds)]);
        }
    }
    fprintf(stderr, "PASS completed bitmap pixels and lifetime for padded RGBA/BGRA in sRGB and P3\n");
}

static void check_shared_spatial_source(void) {
    CGRect bounds = CGRectMake(0, 0, 127, 73);
    NSData *expected;
    CIImage *shared;
    @autoreleasepool {
        CGColorSpaceRef color = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        NativeCSSFilterLayer layer = {0};
        CGContextRef context = native_create_css_filter_surface_context(127, 73, color,
            &layer.source_surface);
        CGColorSpaceRelease(color);
        assert(context && layer.source_surface && layer.source_surface->locked);
        NativeCSSFilterOperation operation = {.kind = 0};
        layer.context = context;
        layer.destination = context;
        layer.operation_count = 1;
        layer.operations = &operation;
        CGContextSetRGBFillColor(context, .37, .81, .16, .7);
        CGContextFillEllipseInRect(context, CGRectMake(3.5, -7.25, 118, 61));
        expected = render_pixels(native_css_filter_completed_bitmap(context), bounds);
        shared = native_css_filter_spatial_bitmap(&layer);
        assert(shared && !layer.source_surface->locked);
        CGContextRelease(context);
    }
    assert([expected isEqualToData:render_pixels(shared, bounds)]);
    fprintf(stderr, "PASS shared spatial input lifetime after Quartz context release\n");
}

static void check_simple_drop_shadow_graph(void) {
    const float radii[] = {0, .375, 1.25, 4, 8, 16, 32, 65};
    unsigned comparisons = 0;
    for (int large = 0; large < 2; ++large)
    for (int format = 0; format < 3; ++format)
    for (int position = 0; position < 4; ++position) @autoreleasepool {
        const size_t width = large ? 2048 : 255, height = large ? 1760 : 293;
        CGColorSpaceRef color = CGColorSpaceCreateWithName(format == 2
            ? kCGColorSpaceDisplayP3 : kCGColorSpaceSRGB);
        NativeCSSFilterOperation op = {
            .kind = 1,
            .first = position & 1 ? 0 : 3.375,
            .second = position & 2 ? -4.125 : 0,
            .red = position & 2 ? .47 : 0,
            .green = position & 2 ? .21 : 0,
            .blue = position & 2 ? .9 : 0,
            .alpha = position & 1 ? 1 : .67,
        };
        NativeCSSFilterLayer layer = {.operation_count = 1, .operations = &op, .scale = large ? 2 : 1.25};
        CGContextRef bitmap = format == 1
            ? native_create_css_filter_surface_context(width, height, color, &layer.source_surface)
            : CGBitmapContextCreate(NULL, width, height, 8, width * 4 + 16, color,
                format == 0 ? kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big
                    : kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
        assert(bitmap);
        CGColorSpaceRelease(color);
        const size_t x0 = position & 1 ? 0 : (width - 127) / 2;
        const size_t y0 = position & 2 ? height - 130 : (height - 130) / 3;
        uint8_t *bytes = CGBitmapContextGetData(bitmap);
        const size_t pitch = CGBitmapContextGetBytesPerRow(bitmap);
        for (size_t y = 0; y < 130; ++y) for (size_t x = 0; x < 127; ++x) {
            uint8_t *p = bytes + (y0 + y) * pitch + (x0 + x) * 4;
            uint8_t alpha = (x * 13 + y * 19 + position) % 256;
            p[0] = (x * 7 + y * 3) % (alpha + 1);
            p[1] = (x * 11 + y * 5) % (alpha + 1);
            p[2] = (x * 17 + y * 7) % (alpha + 1);
            p[3] = alpha;
        }
        layer.context = layer.destination = bitmap;
        CIImage *source = native_css_filter_spatial_bitmap(&layer);
        CGContextRelease(bitmap);
        assert(source && CGRectEqualToRect(source.extent, CGRectMake(0, 0, width, height)));
        for (int i = 0; i < sizeof(radii) / sizeof(radii[0]); ++i) @autoreleasepool {
            op.third = radii[i];
            setenv("VOX_USE_LEGACY_CSS_DROP_SHADOW_GRAPH", "1", 1);
            CGImageRef expected = native_render_css_filter_image(&layer, NULL, source, source.extent, NO);
            unsetenv("VOX_USE_LEGACY_CSS_DROP_SHADOW_GRAPH");
            CGImageRef actual = native_render_css_filter_image(&layer, NULL, source, source.extent, NO);
            assert(expected && actual && [pack_pixels(expected) isEqualToData:pack_pixels(actual)]);
            CGImageRelease(actual);
            CGImageRelease(expected);
            ++comparisons;
        }
    }
    [native_css_filter_ci_context clearCaches];
    fprintf(stderr, "PASS %u exact isolated drop-shadow graph comparisons\n", comparisons);
}

static void check_svg_turbulence(void) {
    const size_t width = 317;
    const int32_t height = 257;
    const size_t bytes = width * height * 4;
    NSMutableData *serial = [NSMutableData dataWithLength:bytes];
    NSMutableData *parallel = [NSMutableData dataWithLength:bytes];
    int original_rounding = fegetround();

    for (int mode = 0; mode <= 1; ++mode) {
        assert(fesetround(mode == 0 ? FE_TONEAREST : FE_DOWNWARD) == 0);
        NativeSVGFilterNode node = {.first = .018, .second = .037, .third = 3,
            .fourth = -17, .mode = mode};
        setenv("VOX_SERIAL_CPU_RASTER", "1", 1);
        native_svg_render_turbulence_pixels(serial.mutableBytes, width, height,
            node.first, node.second, node.third, node.fourth, mode, 1.25);
        unsetenv("VOX_SERIAL_CPU_RASTER");
        memset(parallel.mutableBytes, 0xff, bytes);
        native_svg_render_turbulence_pixels(parallel.mutableBytes, width, height,
            node.first, node.second, node.third, node.fourth, mode, 1.25);
        assert([parallel isEqualToData:serial]);
        assert(fegetround() == (mode == 0 ? FE_TONEAREST : FE_DOWNWARD));
        assert(fesetround(original_rounding) == 0);

        CGRect bounds = CGRectMake(-5, 13, width, height);
        setenv("VOX_SERIAL_CPU_RASTER", "1", 1);
        CIImage *before = native_apply_svg_turbulence(bounds, &node, 1.25);
        unsetenv("VOX_SERIAL_CPU_RASTER");
        CIImage *after = native_apply_svg_turbulence(bounds, &node, 1.25);
        assert(before && after && CGRectEqualToRect(before.extent, bounds)
            && CGRectEqualToRect(after.extent, bounds));
        assert([render_pixels(before, bounds) isEqualToData:render_pixels(after, bounds)]);
    }
    fprintf(stderr, "PASS serial and parallel SVG turbulence pixels, rounding, and image extent\n");
}

static void paint_filtered_frame(id view, SEL selector, NSRect rect) {
    (void)view; (void)selector; (void)rect;
    native_begin_font_compositing_layer(1280, 900);
    BOOL independent = getenv("VOX_TEST_INDEPENDENT_FILTER_INPUT") != NULL;
    if (independent) native_begin_css_filter_layer(1280, 900);
    CGContextRef context = NSGraphicsContext.currentContext.CGContext;
    CGContextSetRGBFillColor(context, .2, .6, .3, .7);
    CGContextFillEllipseInRect(context, CGRectMake(20.25, 10.75, 1200, 850));
    native_begin_svg_filter_graph(0, 1, 0, 0, 1280, 900, 1, 0, 0, 1, 0, 0, 0, 0);
    native_add_svg_filter_node(0, 4, 1.25, .75, 0, 0, 0, 0, (gg__Color){0}, 0, 0, 0);
    if (independent) native_end_css_filter_layer();
    native_end_font_compositing_layer();
}

static int spatial_filter_kind;
static BOOL spatial_filter_empty;

static void paint_spatial_filtered_frame(id view, SEL selector, NSRect rect) {
    (void)selector; (void)rect;
    NSSize size = ((NSView *)view).bounds.size;
    CGContextRef destination = NSGraphicsContext.currentContext.CGContext;
    CGContextSaveGState(destination);
    CGContextClipToRect(destination, CGRectMake(21, 22, 710, 681));
    native_begin_spatial_css_filter_layer(size.width, size.height);
    BOOL expect_shared = !getenv("VOX_DISABLE_SHARED_SPATIAL_FILTER_INPUT")
        && !getenv("VOX_DISABLE_DIRECT_CSS_FILTER_BITMAP");
    assert((native_css_filter_stack[native_css_filter_stack_depth - 1].source_surface != NULL)
        == expect_shared);
    CGContextRef context = NSGraphicsContext.currentContext.CGContext;
    if (!spatial_filter_empty) {
        CGContextSetRGBFillColor(context, .28, .64, .31, .78);
        CGContextFillEllipseInRect(context, CGRectMake(19.25, 10.75, 750, 601));
    }
    native_add_css_filter_operation(spatial_filter_kind, 2.5, -1.75, 1.25,
        (gg__Color){104, 39, 222, 177});
    native_end_css_filter_layer();
    CGContextRestoreGState(destination);
}

static void check_spatial_filter_pixels(NSView *view) {
    for (int empty = 0; empty <= 1; ++empty)
    for (spatial_filter_kind = 0; spatial_filter_kind <= 1; ++spatial_filter_kind) @autoreleasepool {
        spatial_filter_empty = empty;
        setenv("VOX_DISABLE_DIRECT_CSS_FILTER_BITMAP", "1", 1);
        CGImageRef expected = native_layer_raster_frame(view, 2, (IMP)paint_spatial_filtered_frame);
        unsetenv("VOX_DISABLE_DIRECT_CSS_FILTER_BITMAP");
        setenv("VOX_DISABLE_SHARED_SPATIAL_FILTER_INPUT", "1", 1);
        CGImageRef bitmap = native_layer_raster_frame(view, 2, (IMP)paint_spatial_filtered_frame);
        unsetenv("VOX_DISABLE_SHARED_SPATIAL_FILTER_INPUT");
        CGImageRef actual = native_layer_raster_frame(view, 2, (IMP)paint_spatial_filtered_frame);
        assert(actual && bitmap && expected);
        NSData *reference = pack_pixels(expected);
        assert([pack_pixels(actual) isEqualToData:reference]);
        assert([pack_pixels(bitmap) isEqualToData:reference]);
        CGImageRelease(actual);
        CGImageRelease(bitmap);
        CGImageRelease(expected);
    }
    spatial_filter_empty = NO;
    fprintf(stderr, "PASS exact shared, bitmap and copied publication for clipped and empty spatial filters\n");
}

static IOSurfaceID begin_spatial_surface_test(float width, float height) {
    native_begin_spatial_css_filter_layer(width, height);
    native_add_css_filter_operation(1, 0, 3, 4, (gg__Color){0, 0, 0, 128});
    NativeCSSFilterLayer *layer = &native_css_filter_stack[native_css_filter_stack_depth - 1];
    assert(layer->source_surface);
    return IOSurfaceGetID(layer->source_surface->surface);
}

static void paint_spatial_surface_reuse(id view, SEL selector, NSRect rect) {
    (void)view; (void)selector; (void)rect;
    const BOOL reuse = !getenv("VOX_DISABLE_EMPTY_CSS_FILTER_SURFACE_REUSE");
    const float width = 800, height = 600;
    native_begin_font_compositing_layer(width, height);

    IOSurfaceID held = begin_spatial_surface_test(width, height);
    CGContextRef retained = CGContextRetain(native_css_filter_stack[native_css_filter_stack_depth - 1].context);
    native_end_css_filter_layer();
    assert(!native_empty_css_filter_surface);

    IOSurfaceID empty = begin_spatial_surface_test(width, height);
    assert(empty != held);
    CGContextRef empty_bitmap = native_css_filter_stack[native_css_filter_stack_depth - 1].context;
    CGContextTranslateCTM(empty_bitmap, 41, 37);
    CGContextClipToRect(empty_bitmap, CGRectMake(0, 0, 1, 1));
    native_end_css_filter_layer();
    assert((native_empty_css_filter_surface != NULL) == reuse);
    if (reuse) assert(IOSurfaceGetID(native_empty_css_filter_surface) == empty);
    CGContextRelease(retained);

    IOSurfaceID painted = begin_spatial_surface_test(width, height);
    assert((painted == empty) == reuse);
    CGContextRef bitmap = NSGraphicsContext.currentContext.CGContext;
    assert(CGRectEqualToRect(CGContextGetClipBoundingBox(bitmap), CGRectMake(0, 0, width, height)));
    CGContextSetRGBFillColor(bitmap, .29, .5, .75, .7);
    CGContextFillEllipseInRect(bitmap, CGRectMake(50.5, 40.5, 133, 97));
    native_end_css_filter_layer();
    assert(!native_empty_css_filter_surface);

    IOSurfaceID last = begin_spatial_surface_test(width, height);
    assert(last != painted);
    native_end_css_filter_layer();
    assert((native_empty_css_filter_surface != NULL) == reuse);
    native_end_font_compositing_layer();
    assert(!native_empty_css_filter_surface && !native_empty_css_filter_surface_frame);
}

static void check_empty_spatial_surface_reuse(void) {
    NSView *view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 800, 600)];
    setenv("VOX_DISABLE_EMPTY_CSS_FILTER_SURFACE_REUSE", "1", 1);
    CGImageRef original = native_layer_raster_frame(view, 2, (IMP)paint_spatial_surface_reuse);
    unsetenv("VOX_DISABLE_EMPTY_CSS_FILTER_SURFACE_REUSE");
    CGImageRef reused = native_layer_raster_frame(view, 2, (IMP)paint_spatial_surface_reuse);
    assert(original && reused && [pack_pixels(original) isEqualToData:pack_pixels(reused)]);
    CGImageRelease(reused);
    CGImageRelease(original);
    fprintf(stderr, "PASS empty spatial surface reuse with retained owners, fresh clips and exact pixels\n");
}

static int drop_shadow_clip_case;

static void paint_sparse_drop_shadow(id view, SEL selector, NSRect rect) {
    (void)selector; (void)rect;
    NSSize size = ((NSView *)view).bounds.size;
    native_begin_font_compositing_layer(size.width, size.height);
    CGContextRef destination = NSGraphicsContext.currentContext.CGContext;
    CGContextSetRGBFillColor(destination, .16, .24, .72, 1);
    CGContextFillRect(destination, CGRectMake(0, 0, size.width, size.height));
    CGContextSaveGState(destination);
    if (drop_shadow_clip_case == 3) CGContextTranslateCTM(destination, .25, .125);
    if (drop_shadow_clip_case == 4) {
        // An enclosing effect may use a blend that changes invisible pixels.
        CGContextSetBlendMode(destination, kCGBlendModeDestinationIn);
        ++native_font_compositing_transparency_depth;
    }
    if (drop_shadow_clip_case == 1)
        CGContextClipToRect(destination, CGRectMake(18, 47.25, 127, 624.5));
    native_begin_spatial_css_filter_layer(size.width, size.height);
    CGContextRef input = NSGraphicsContext.currentContext.CGContext;
    CGContextSetRGBFillColor(input, .35, .6, .85, .7);
    CGRect artwork = CGRectMake(41.375, 66.25, 65.5, 64.75);
    if (drop_shadow_clip_case == 2) artwork = CGRectMake(-16, 826, 75.75, 62.25);
    if (drop_shadow_clip_case == 5) artwork = CGRectMake(10, 10, 970, 820);
    CGContextFillEllipseInRect(input, artwork);
    if (drop_shadow_clip_case == 1) {
        // A faint second component still widens the retained output bounds.
        CGContextSetRGBFillColor(input, .9, .8, .4, .035);
        CGContextFillRect(input, CGRectMake(110.25, 404.5, 8.5, 15));
    }
    native_add_css_filter_operation(1, 0, 3, 4, (gg__Color){11, 20, 28, 171});
    native_end_css_filter_layer();
    if (drop_shadow_clip_case == 4) --native_font_compositing_transparency_depth;
    CGContextRestoreGState(destination);
    native_end_font_compositing_layer();
}

static void check_sparse_drop_shadow_output_bounds(void) {
    NSView *view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 1024, 880)];
    for (drop_shadow_clip_case = 0; drop_shadow_clip_case < 6; ++drop_shadow_clip_case) @autoreleasepool {
        native_test_css_drop_shadow_draw_clips = 0;
        setenv("VOX_DRAW_FULL_CSS_DROP_SHADOW_OUTPUT", "1", 1);
        CGImageRef reference = native_layer_raster_frame(view, 2, (IMP)paint_sparse_drop_shadow);
        assert(native_test_css_drop_shadow_draw_clips == 0);
        unsetenv("VOX_DRAW_FULL_CSS_DROP_SHADOW_OUTPUT");
        CGImageRef clipped = native_layer_raster_frame(view, 2, (IMP)paint_sparse_drop_shadow);
        assert(native_test_css_drop_shadow_draw_clips == (drop_shadow_clip_case < 3));
        assert(reference && clipped && [pack_pixels(reference) isEqualToData:pack_pixels(clipped)]);
        CGImageRelease(clipped);
        CGImageRelease(reference);
    }
    fprintf(stderr, "PASS exact sparse shadow output and fractional, effect and wide-output fallbacks\n");
}

static uint64_t resident_bytes(void) {
    task_vm_info_data_t info = {0};
    mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
    assert(task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&info, &count) == KERN_SUCCESS);
    return info.resident_size;
}

static void check_repeated_frames(NSView *view, IMP paint, const char *label) {
    uint64_t warm = 0, peak = 0;
    for (int frame = 0; frame < 200; ++frame) {
        @autoreleasepool {
            spatial_filter_kind = frame % 2;
            CGImageRef image = native_layer_raster_frame(view, 2, paint);
            assert(image);
            CGImageRelease(image);
        }
        uint64_t bytes = resident_bytes();
        if (bytes > peak) peak = bytes;
        if (frame == 60) warm = bytes;
        if (frame >= 60) assert(bytes <= warm + 64ull * 1024 * 1024);
    }
    assert(peak < 1024ull * 1024 * 1024);
    fprintf(stderr, "PASS 200 %s Retina frames: warm=%llu peak=%llu final=%llu bytes RSS\n",
        label, (unsigned long long)warm, (unsigned long long)peak, (unsigned long long)resident_bytes());
}

int main(void) { @autoreleasepool {
    native_initialize_css_filter_renderer();
    check_formats_and_ownership();
    check_backdrop_snapshot_blocks();
    check_backdrop_snapshot_ownership();
    check_completed_bitmap_ownership();
    check_shared_spatial_source();
    check_simple_drop_shadow_graph();
    check_svg_turbulence();
    NSView *view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 1280, 900)];
    check_spatial_filter_pixels(view);
    NSView *odd = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 607, 433)];
    check_spatial_filter_pixels(odd);
    check_repeated_frames(view, (IMP)paint_filtered_frame, "SVG-filtered");
    check_repeated_frames(view, (IMP)paint_spatial_filtered_frame, "spatial CSS-filtered");
    check_empty_spatial_surface_reuse();
    check_sparse_drop_shadow_output_bounds();
    return 0;
} }
