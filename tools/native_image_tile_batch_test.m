#import <Cocoa/Cocoa.h>
#include <assert.h>
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

enum { image_size = 40, canvas_size = 36 };
enum batch_transform { translated, scaled, skewed };

typedef struct {
	uint8_t *data;
	int width;
	int height;
	struct { int len; } path;
} gg__Image;

static int sources_created;
static int providers_released;

static void release_provider(void *info, const void *data, size_t size) {
	(void)info;
	(void)data;
	(void)size;
	providers_released++;
}

static CGImageRef native_copy_cg_image(gg__Image *image) {
	sources_created++;
	CGDataProviderRef provider = CGDataProviderCreateWithData(NULL, image->data,
		image_size * image_size * 4, release_provider);
	CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	CGImageRef source = CGImageCreate(image_size, image_size, 8, 32, image_size * 4,
		space, kCGImageAlphaLast | kCGBitmapByteOrder32Big, provider, NULL, false,
		kCGRenderingIntentDefault);
	CGColorSpaceRelease(space);
	CGDataProviderRelease(provider);
	assert(source);
	return source;
}

#define native_try_v_rounded_image(...) (0)
#define vox_apply_rounded_image_clip(...) (0)
static CGPathRef native_create_corner_rounded_rect_path(CGFloat x, CGFloat y,
	CGFloat width, CGFloat height, CGFloat radius_x, CGFloat radius_y,
	CGFloat upper_right_x, CGFloat upper_right_y, CGFloat lower_right_x,
	CGFloat lower_right_y, CGFloat lower_left_x, CGFloat lower_left_y) {
	assert(radius_x == upper_right_x && radius_x == lower_right_x && radius_x == lower_left_x);
	assert(radius_y == upper_right_y && radius_y == lower_right_y && radius_y == lower_left_y);
	return CGPathCreateWithRoundedRect(CGRectMake(x, y, width, height), radius_x, radius_y, NULL);
}

// The fixture does not link the V pixel accelerator.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-parameter"
#include "native_image_tile_batch.inc"
#pragma clang diagnostic pop

static void draw_batch(gg__Image *image, uint8_t *pixels, int reuse_enabled,
	int clip_cull_enabled, enum batch_transform transform, int nearest, int expected_sources) {
	static const float tiles[] = {
		0, 0, 0, 12, 0, 0, 8, 8,
		1, 1, 13, 12, 0, 0, 5, 6,
		13, 4, 11, 16, 3, 1, 5, 7,
		7, 16, 14, 10, 1, 2, 6, 5,
		27, 0, 5, 10, 0, 0, 5, 8,
		64, 0, 12, 10, 0, 0, 8, 8,
	};
	static const float radii[] = { 3, 4, 3, 4, 3, 4, 3, 4 };
	static const float matrices[][4] = {
		[translated] = { 1, 0, 0, 1 },
		[scaled] = { .5f, 0, 0, .5f },
		[skewed] = { 1.05f, .2f, -.1f, .95f },
	};
	if (reuse_enabled) {
		assert(unsetenv("VOX_DISABLE_QUARTZ_SOURCE_REUSE") == 0);
	} else {
		assert(setenv("VOX_DISABLE_QUARTZ_SOURCE_REUSE", "1", 1) == 0);
	}
	if (clip_cull_enabled) {
		assert(unsetenv("VOX_DISABLE_QUARTZ_TILE_CLIP_CULL") == 0);
	} else {
		assert(setenv("VOX_DISABLE_QUARTZ_TILE_CLIP_CULL", "1", 1) == 0);
	}
	sources_created = 0;
	providers_released = 0;
	CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	CGContextRef context = CGBitmapContextCreate(pixels, canvas_size, canvas_size,
		8, canvas_size * 4, space, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
	CGColorSpaceRelease(space);
	assert(context);
	CGContextClipToRect(context, CGRectMake(0, 0, 29, canvas_size));
	[NSGraphicsContext saveGraphicsState];
	[NSGraphicsContext setCurrentContext:[NSGraphicsContext graphicsContextWithCGContext:context flipped:NO]];
	const float *matrix = matrices[transform];
	native_draw_image_tiles_transformed(image, tiles,
		sizeof(tiles) / (8 * sizeof(tiles[0])), 2, 2, 30, 24,
		matrix[0], matrix[1], matrix[2], matrix[3], .5f, 1.5f, 3, 4, 2,
		canvas_size, canvas_size, .7f, nearest, radii);
	[NSGraphicsContext restoreGraphicsState];
	CGContextRelease(context);
	assert(sources_created == expected_sources);
	assert(providers_released == expected_sources);
}

int main(void) {
	@autoreleasepool {
		uint8_t image_pixels[image_size * image_size * 4];
		for (size_t i = 0; i < sizeof(image_pixels); i++) {
			image_pixels[i] = (uint8_t)(i * 7);
		}
		gg__Image image = { image_pixels, image_size, image_size, { 0 } };
		uint8_t control[canvas_size * canvas_size * 4] = { 0 };
		uint8_t candidate[sizeof(control)] = { 0 };
		uint8_t blank[sizeof(control)] = { 0 };
		for (int nearest = 0; nearest < 3; nearest++) {
			memset(control, 0, sizeof(control));
			memset(candidate, 0, sizeof(candidate));
			draw_batch(&image, control, 0, 0, skewed, nearest, 5);
			draw_batch(&image, candidate, 1, 0, skewed, nearest, 1);
			assert(memcmp(candidate, blank, sizeof(candidate)) != 0);
			assert(memcmp(candidate, control, sizeof(candidate)) == 0);
			image_pixels[3] ^= 255;
			memset(candidate, 0, sizeof(candidate));
			draw_batch(&image, candidate, 1, 0, skewed, nearest, 1);
			assert(memcmp(candidate, control, sizeof(candidate)) != 0);
			for (enum batch_transform transform = translated; transform <= scaled; transform++) {
				memset(control, 0, sizeof(control));
				memset(candidate, 0, sizeof(candidate));
				draw_batch(&image, control, 0, 0, transform, nearest, 5);
				draw_batch(&image, candidate, 0, 1, transform, nearest, 4);
				assert(memcmp(candidate, blank, sizeof(candidate)) != 0);
				assert(memcmp(candidate, control, sizeof(candidate)) == 0);
			}
		}
		draw_batch(&image, candidate, 0, 1, skewed, 0, 5);
		image.path.len = 1;
		draw_batch(&image, candidate, 1, 1, translated, 0, 5);
		puts("Quartz tile batches preserve pixels, skip clipped tiles and release every source");
	}
	return 0;
}
