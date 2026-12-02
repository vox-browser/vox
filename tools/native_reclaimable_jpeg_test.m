#include <assert.h>
#include <mach/mach.h>
#include <mach/mach_vm.h>
#include "../native/include/native_jpeg_darwin.h"

static void force_purge(NativePaintJpeg *entry)
{
    native_make_paint_jpegs_idle();
    assert(entry->idle);
    int state = VM_PURGABLE_EMPTY;
    assert(mach_vm_purgable_control(mach_task_self(), (mach_vm_address_t)entry->pixels,
        VM_PURGABLE_SET_STATE, &state) == KERN_SUCCESS);
}

int main(void)
{
    native_load_jpeg_decoder();
    Dl_info library_info;
    assert(tj_decompress && dladdr((const void *)tj_decompress, &library_info));
    void *library = dlopen(library_info.dli_fname, RTLD_LAZY | RTLD_LOCAL);
    assert(library);
    void *(*init_compress)(void) = dlsym(library, "tjInitCompress");
    int (*compress)(void *, const unsigned char *, int, int, int, int,
        unsigned char **, unsigned long *, int, int, int) = dlsym(library, "tjCompress2");
    void (*free_encoded)(unsigned char *) = dlsym(library, "tjFree");
    assert(init_compress && compress && free_encoded);

    const int width = 1024, height = 1025;
    const size_t size = (size_t)width * height * 4;
    uint8_t *source = malloc(size);
    assert(source);
    for (int y = 0; y < height; ++y) {
        for (int x = 0; x < width; ++x) {
            uint8_t *pixel = source + ((size_t)y * width + x) * 4;
            pixel[0] = x % 251;
            pixel[1] = y % 241;
            pixel[2] = (x + y) % 237;
            pixel[3] = 255;
        }
    }
    unsigned char *encoded = NULL;
    unsigned long encoded_size = 0;
    void *compressor = init_compress();
    assert(compressor && compress(compressor, source, width, width * 4, height, 7,
        &encoded, &encoded_size, 2, 90, 0) == 0);
    tj_destroy(compressor);
    free(source);

    int w, h, pitch, cached;
    uint8_t *expected = native_decode_jpeg_rgba(encoded, encoded_size, &w, &h, &pitch);
    assert(expected && w == width && h == height && pitch == width * 4);
    assert(setenv("VOX_DISABLE_RECLAIMABLE_JPEG", "1", 1) == 0);
    uint8_t *ordinary = native_decode_jpeg_rgba_with_owner(encoded, encoded_size,
        &w, &h, &pitch, &cached);
    assert(ordinary && !cached && memcmp(ordinary, expected, size) == 0);
    native_free_jpeg_pixels(ordinary);
    assert(unsetenv("VOX_DISABLE_RECLAIMABLE_JPEG") == 0);

    uint8_t *pixels = native_decode_jpeg_rgba_with_owner(encoded, encoded_size,
        &w, &h, &pitch, &cached);
    assert(pixels && cached && w == width && h == height && pitch == width * 4);
    assert(memcmp(pixels, expected, size) == 0);
    free_encoded(encoded);
    NativePaintJpeg *entry = native_find_paint_jpeg(pixels);
    assert(entry && native_paint_jpeg_encoded_bytes == encoded_size);

    CGColorSpaceRef color = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGDataProviderRef provider = native_paint_pixel_provider(pixels, size);
    assert(provider);
    CGImageRef image = CGImageCreate(width, height, 8, 32, pitch, color,
        kCGImageAlphaLast | kCGBitmapByteOrder32Big, provider, NULL, false,
        kCGRenderingIntentDefault);
    assert(image);
    CGDataProviderRelease(provider);
    CGImageRef crop = CGImageCreateWithImageInRect(image, CGRectMake(12, 14, 100, 120));
    assert(crop);
    CGImageRelease(image);
    native_make_paint_jpegs_idle();
    assert(atomic_load(&entry->readers) == 1 && !entry->idle);
    CGImageRelease(crop);

    native_make_paint_jpegs_idle();
    assert(atomic_load(&entry->readers) == 0 && entry->idle);
    assert(native_prepare_paint_jpeg(pixels, size));
    assert(!entry->idle && memcmp(pixels, expected, size) == 0);

    force_purge(entry);
    assert(native_prepare_paint_jpeg(pixels, size));
    assert(!entry->idle && memcmp(pixels, expected, size) == 0);
    force_purge(entry);
    provider = native_paint_pixel_provider(pixels, size);
    assert(provider && !entry->idle && memcmp(pixels, expected, size) == 0);
    CGDataProviderRelease(provider);
    CGColorSpaceRelease(color);

    assert(atomic_load(&entry->readers) == 0);
    free(entry->encoded);
    assert(mach_vm_deallocate(mach_task_self(), (mach_vm_address_t)pixels, size) == KERN_SUCCESS);
    native_free_jpeg_pixels(expected);
    dlclose(library);
    puts("JPEG cache preserves exact pixels across Quartz readers, idle reuse, and kernel purge");
    return 0;
}
