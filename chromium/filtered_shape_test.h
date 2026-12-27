#import <Cocoa/Cocoa.h>

// Borrow the test buffer only while the caller replays the filter scope.
static void *vox_test_begin_filtered_shape(uint8_t *pixels) {
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef target = CGBitmapContextCreate(pixels, 16, 16, 8, 64, space,
        kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(space);
    if (!target) return NULL;
    [NSGraphicsContext saveGraphicsState];
    [NSGraphicsContext setCurrentContext:[NSGraphicsContext
        graphicsContextWithCGContext:target flipped:NO]];
    return target;
}

static int vox_test_end_filtered_shape(void *target) {
    int restored = NSGraphicsContext.currentContext.CGContext == target;
    CGContextFlush(target);
    [NSGraphicsContext restoreGraphicsState];
    CGContextRelease(target);
    return restored;
}
