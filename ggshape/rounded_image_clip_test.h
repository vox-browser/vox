#include "../native/include/native_rounded_image_clip.h"
static int vox_test_corner_clip(uint8_t *pixels, int size, int scale, float *radii, int image) {
    CGColorSpaceRef space=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef context=CGBitmapContextCreate(pixels,size,size,8,size*4,space,
        kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(space);
    if (!context) return 0;
    CGContextSetRGBFillColor(context,1,1,1,1);
    CGContextFillRect(context,CGRectMake(0,0,size,size));
    if (image) CGContextTranslateCTM(context,0,size);
    CGContextScaleCTM(context,scale,image ? -scale : scale);
    CGRect rect=CGRectMake(0,0,16,16);
    int applied=image ? vox_apply_rounded_image_clip(context,rect,radii)
                      : vox_apply_rounded_overflow_clip(context,rect,radii);
    CGContextSetRGBFillColor(context,0,0,0,1);
    CGContextFillRect(context,CGRectMake(0,0,16,16));
    CGContextRelease(context);
    return applied;
}

static int vox_test_rounded_image_clip(uint8_t *pixels, int size, int scale) {
    float radii[8]={8,8,8,8,8,8,8,8};
    return vox_test_corner_clip(pixels,size,scale,radii,1);
}

static int vox_test_overflow_clip(uint8_t *pixels, float x, float width, float scale_y) {
    CGColorSpaceRef space=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef context=CGBitmapContextCreate(pixels,16,16,8,64,space,
        kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(space);
    if (!context) return -1;
    CGContextSetRGBFillColor(context,1,1,1,1);
    CGContextFillRect(context,CGRectMake(0,0,16,16));
    CGContextScaleCTM(context,1,scale_y);
    float radii[8]={1,1,1,1,1,1,1,1};
    int applied=vox_apply_rounded_overflow_clip(context,CGRectMake(x,1,width,14),radii);
    CGContextSetRGBFillColor(context,0,0,0,1);
    CGContextFillRect(context,CGRectMake(0,0,16,16));
    CGContextRelease(context);
    return applied;
}
