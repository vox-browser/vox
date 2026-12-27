#ifndef VOX_NATIVE_ROUNDED_IMAGE_CLIP_H
#define VOX_NATIVE_ROUNDED_IMAGE_CLIP_H
#include <CoreGraphics/CoreGraphics.h>
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
extern int32_t vox_document_rounded_image_clip_mask(uint8_t *, int32_t, int32_t, float *);

// A device-aligned rounded clip. V supplies its alpha coverage; this
// boundary installs that coverage into the platform image drawing context.
static int vox_apply_corner_clip_mask(CGContextRef context, CGRect rect, const float *radii,
    CGFloat scale, int flipped, int max_pixels) {
    if (!radii || !isfinite(scale) || scale <= 0) return 0;
    // Quartz installs the mask in user space. The image painter flips its
    // y axis, so exchange top and bottom corners for that context.
    float corners[8];
    int rounded=0;
    for (int i=0; i<4; ++i) {
        int src=2*(flipped ? 3-i : i);
        float rx=(float)(radii[src]*scale), ry=(float)(radii[src+1]*scale);
        if (!isfinite(rx) || !isfinite(ry) || rx < 0 || ry < 0) return 0;
        if (rx > 0 && ry > 0) rounded=1;
        corners[2*i]=rx;
        corners[2*i+1]=ry;
    }
    if (!rounded) return 0;
    CGRect device=CGRectStandardize(CGContextConvertRectToDeviceSpace(context,rect));
    if (!isfinite(device.origin.x) || !isfinite(device.origin.y)
        || !isfinite(device.size.width) || !isfinite(device.size.height)
        || device.size.width<=0 || device.size.height<=0
        || device.size.width>1024 || device.size.height>1024) return 0;
    double values[]={device.origin.x,device.origin.y,device.size.width,device.size.height};
    for (int i=0;i<4;++i) if (fabs(values[i]-round(values[i]))>1e-6) return 0;
    int width=(int)llround(device.size.width), height=(int)llround(device.size.height);
    if (width < 1 || height < 1 || width * height > max_pixels) return 0;
    uint8_t *mask=malloc((size_t)width*height);
    if (!mask) return 0;
    int drawn=vox_document_rounded_image_clip_mask(mask,width,height,corners);
    if (!drawn) { free(mask); return 0; }
    CFDataRef data=CFDataCreate(NULL,mask,(CFIndex)width*height);
    free(mask);
    if (!data) return 0;
    CGDataProviderRef provider=CGDataProviderCreateWithCFData(data);
    CFRelease(data);
    if (!provider) return 0;
    const CGFloat decode[2]={1,0};
    CGImageRef image=CGImageMaskCreate(width,height,8,8,width,provider,decode,false);
    CGDataProviderRelease(provider);
    if (!image) return 0;
    CGContextClipToMask(context,rect,image);
    CGImageRelease(image);
    return 1;
}

static int vox_apply_rounded_image_clip(CGContextRef context, CGRect rect, const float *radii) {
    if (!context) return 0;
    CGAffineTransform matrix=CGContextGetCTM(context);
    if (matrix.b != 0 || matrix.c != 0 || matrix.a <= 0 || matrix.d >= 0
        || fabs(matrix.a + matrix.d)>1e-6) return 0;
    return vox_apply_corner_clip_mask(context,rect,radii,matrix.a,1,1024*1024);
}

// Overflow is expressed in the unflipped canvas.
static int vox_apply_rounded_overflow_clip(CGContextRef context, CGRect rect, const float *radii) {
    if (!context) return 0;
    CGAffineTransform matrix=CGContextGetCTM(context);
    if (matrix.b != 0 || matrix.c != 0 || matrix.a <= 0 || matrix.d <= 0
        || fabs(matrix.a - matrix.d)>1e-6) return 0;
    // Each descendant may replay this clip. Only use cacheable mask sizes.
    return vox_apply_corner_clip_mask(context,rect,radii,matrix.a,0,4096);
}
#endif
