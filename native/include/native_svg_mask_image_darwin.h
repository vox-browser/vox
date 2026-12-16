#ifndef VOX_NATIVE_SVG_MASK_IMAGE_DARWIN_H
#define VOX_NATIVE_SVG_MASK_IMAGE_DARWIN_H

#include <CoreGraphics/CoreGraphics.h>
#include "native_svg_mask_pixels.h"

static inline CGImageRef native_snapshot_svg_rgba_mask_for_placement(CGContextRef context, int is_luminance, CGRect *rect)
{
	CGContextFlush(context);
	size_t width = CGBitmapContextGetWidth(context), height = CGBitmapContextGetHeight(context);
	// Small alpha masks can use their existing coverage. Large clips apply
	// faster in Quartz when the RGB channels have been made white.
	if (!is_luminance && width * height <= 128u * 1024u) {
		return CGBitmapContextCreateImage(context);
	}
	uint8_t *pixels = CGBitmapContextGetData(context);
	if (pixels == NULL) {
		return NULL;
	}
	size_t pitch = CGBitmapContextGetBytesPerRow(context);
	size_t rows = native_convert_rgba_svg_mask_pixels(pixels, pitch, pixels, pitch,
		width, height, is_luminance);
	CGImageRef image = CGBitmapContextCreateImage(context);
	if (!image || !rect || CGRectIsEmpty(*rect) || rows >= height / 2 || getenv("VOX_FULL_MASK_PLACEMENT"))
		return image;

	// The conversion scan already proved the trailing rows transparent.
	// Keep four logical pixels for filtering and only crop at an exact
	// device scale. Image rows start at the top, canvas coordinates at
	// the bottom, so preserve the upper edge when placing the image.
	CGFloat scale = width / rect->size.width;
	if ((scale != 1 && scale != 2) || rect->size.width * scale != width
		|| rect->size.height * scale != height || !CGRectEqualToRect(*rect, CGRectIntegral(*rect)))
		return image;
	size_t kept = ((rows + (size_t)scale - 1) / (size_t)scale + 4) * (size_t)scale;
	if (kept >= height) return image;
	CGImageRef cropped = CGImageCreateWithImageInRect(image, CGRectMake(0, 0, width, kept));
	if (!cropped) return image;
	CGImageRelease(image);
	rect->origin.y += (height - kept) / scale;
	rect->size.height = kept / scale;
	if (getenv("VOX_MASK_ROWS_TRACE"))
		fprintf(stderr, "Vox mask placement %zu %zu %zu\n", width, height, kept);
	return cropped;
}

// Shared raster entries retain their full coordinates for future placements.
static inline CGImageRef native_snapshot_svg_rgba_mask_bitmap(CGContextRef context, int is_luminance)
{
	return native_snapshot_svg_rgba_mask_for_placement(context, is_luminance, NULL);
}

static inline CGImageRef native_copy_svg_mask_bitmap(CGContextRef context, int is_color,
	int is_luminance)
{
	size_t width = CGBitmapContextGetWidth(context);
	size_t height = CGBitmapContextGetHeight(context);
	size_t source_stride = CGBitmapContextGetBytesPerRow(context);
	CGContextFlush(context);
	const uint8_t *source = CGBitmapContextGetData(context);
	if (source == NULL) {
		return NULL;
	}
	CGColorSpaceRef color_space = CGColorSpaceCreateDeviceRGB();
	CGContextRef mask_context = CGBitmapContextCreate(NULL, width, height, 8,
		width * 4, color_space,
		kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
	CGColorSpaceRelease(color_space);
	if (mask_context == NULL) {
		return NULL;
	}
	CGImageRef image = NULL;
	uint8_t *mask = CGBitmapContextGetData(mask_context);
	if (mask != NULL) {
		native_convert_svg_mask_pixels(source, source_stride, mask,
			CGBitmapContextGetBytesPerRow(mask_context), width, height, is_color, is_luminance);
		image = CGBitmapContextCreateImage(mask_context);
	}
	CGContextRelease(mask_context);
	return image;
}

#endif
