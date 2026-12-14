#include "native/include/native_svg_mask_pixels.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static uint32_t random_state = 0x5c31e297;
static uint8_t random_byte(void)
{
    random_state ^= random_state << 13;
    random_state ^= random_state >> 17;
    random_state ^= random_state << 5;
    return (uint8_t)random_state;
}

static void check(size_t width, size_t height, size_t padding, size_t offset,
    int color, int luminance)
{
    size_t source_stride = width * (color ? 4 : 1) + padding;
    size_t mask_stride = width * 4 + padding;
    size_t source_size = source_stride * height + offset + 16;
    size_t mask_size = mask_stride * height + offset + 16;
    uint8_t *source = malloc(source_size);
    uint8_t *before = malloc(source_size);
    uint8_t *expected = malloc(mask_size);
    uint8_t *actual = malloc(mask_size);
    assert(source && before && expected && actual);
    for (size_t i = 0; i < source_size; ++i) {
        source[i] = random_byte();
    }
    memcpy(before, source, source_size);
    memset(expected, 0xa5, mask_size);
    memset(actual, 0xa5, mask_size);
    for (size_t y = 0; y < height; ++y) {
        for (size_t x = 0; x < width; ++x) {
            const uint8_t *pixel = source + offset + y * source_stride + x * (color ? 4 : 1);
            uint8_t alpha = color ? luminance
                ? (uint8_t)((54u * pixel[0] + 183u * pixel[1] + 19u * pixel[2]) >> 8)
                : pixel[3] : pixel[0];
            memset(expected + offset + y * mask_stride + x * 4, alpha, 4);
        }
    }
    native_convert_svg_mask_pixels(source + offset, source_stride,
        actual + offset, mask_stride, width, height, color, luminance);
    assert(memcmp(expected, actual, mask_size) == 0);
    assert(memcmp(source, before, source_size) == 0);
    if (color) {
        native_convert_rgba_svg_mask_pixels(before + offset, source_stride,
            before + offset, source_stride, width, height, luminance);
        assert(memcmp(source, before, offset) == 0);
        for (size_t y = 0; y < height; ++y) {
            size_t row = offset + y * source_stride;
            assert(memcmp(expected + row, before + row, width * 4) == 0);
            assert(memcmp(source + row + width * 4, before + row + width * 4, padding) == 0);
        }
        size_t tail = source_stride * height + offset;
        assert(memcmp(source + tail, before + tail, source_size - tail) == 0);
    }
    free(actual);
    free(expected);
    free(before);
    free(source);
}

static void check_all_colors(void)
{
    // Every RGB triple, including channels greater than alpha, checks the
    // exact truncating luminance formula rather than a floating approximation.
    uint8_t source[256 * 4], output[256 * 4], in_place[256 * 4];
    for (unsigned r = 0; r < 256; ++r) {
        for (unsigned g = 0; g < 256; ++g) {
            for (unsigned b = 0; b < 256; ++b) {
                source[b * 4] = (uint8_t)r;
                source[b * 4 + 1] = (uint8_t)g;
                source[b * 4 + 2] = (uint8_t)b;
                source[b * 4 + 3] = (uint8_t)(r ^ g ^ b);
            }
            native_convert_svg_mask_pixels(source, sizeof(source), output,
                sizeof(output), 256, 1, 1, 1);
            memcpy(in_place, source, sizeof(source));
            native_convert_rgba_svg_mask_pixels(in_place, sizeof(in_place), in_place,
                sizeof(in_place), 256, 1, 1);
            assert(memcmp(output, in_place, sizeof(output)) == 0);
            for (unsigned b = 0; b < 256; ++b) {
                uint8_t alpha = (uint8_t)((54u * r + 183u * g + 19u * b) >> 8);
                for (unsigned channel = 0; channel < 4; ++channel) {
                    assert(output[b * 4 + channel] == alpha);
                }
            }
        }
    }
    // Exhaust every alpha value in both source formats and both flag states.
    for (unsigned x = 0; x < 256; ++x) source[x] = (uint8_t)x;
    for (int luminance = 0; luminance < 2; ++luminance) {
        native_convert_svg_mask_pixels(source, 256, output, 1024, 256, 1, 0, luminance);
        for (unsigned x = 0; x < 256; ++x)
            for (unsigned c = 0; c < 4; ++c) assert(output[x * 4 + c] == x);
    }
    for (unsigned x = 0; x < 256; ++x) source[x * 4 + 3] = (uint8_t)x;
    native_convert_svg_mask_pixels(source, 1024, output, 1024, 256, 1, 1, 0);
    native_convert_rgba_svg_mask_pixels(source, 1024, source, 1024, 256, 1, 0);
    assert(memcmp(output, source, sizeof(output)) == 0);
    for (unsigned x = 0; x < 256; ++x)
        for (unsigned c = 0; c < 4; ++c) assert(output[x * 4 + c] == x);
}

static void check_overlapping_rgba_rows(void)
{
    const size_t width = 1027, height = 1025, pitch = width * 4 + 7;
    const size_t size = pitch * (height + 1);
    uint8_t *actual = malloc(size), *expected = malloc(size);
    assert(actual && expected);
    for (size_t i = 0; i < size; ++i) actual[i] = random_byte();
    memcpy(expected, actual, size);
    for (size_t row = 0; row < height; ++row)
        native_convert_rgba_svg_mask_pixels(expected + row * pitch, pitch,
            expected + (row + 1) * pitch, pitch, width, 1, 1);
    native_convert_rgba_svg_mask_pixels(actual, pitch, actual + pitch, pitch, width, height, 1);
    assert(memcmp(actual, expected, size) == 0);
    free(expected);
    free(actual);
}

static void check_overlapping_rgba_pixels(void)
{
    enum {width = 37, height = 3, pitch = width * 4 + 7, margin = 65};
    const int offsets[] = {-65, -5, -4, -1, 1, 4, 5, 63, 64, 65};
    uint8_t actual[pitch * height + 2 * margin], expected[sizeof(actual)];
    for (size_t trial = 0; trial < sizeof(offsets) / sizeof(offsets[0]); ++trial) {
        int destination = margin + offsets[trial];
        for (int luminance = 0; luminance < 2; ++luminance) {
            for (size_t i = 0; i < sizeof(actual); ++i) actual[i] = random_byte();
            memcpy(expected, actual, sizeof(actual));
            for (size_t y = 0; y < height; ++y) {
                for (size_t x = 0; x < width; ++x) {
                    const uint8_t *pixel = expected + margin + y * pitch + x * 4;
                    uint8_t alpha = luminance
                        ? (uint8_t)((54u * pixel[0] + 183u * pixel[1] + 19u * pixel[2]) >> 8)
                        : pixel[3];
                    memset(expected + destination + y * pitch + x * 4, alpha, 4);
                }
            }
            native_convert_rgba_svg_mask_pixels(actual + margin, pitch, actual + destination, pitch,
                width, height, luminance);
            assert(memcmp(actual, expected, sizeof(actual)) == 0);
        }
    }
}

static void check_sparse_mask_rows(void)
{
    enum { width = 1265, height = 480, pitch = width * 4, bytes = pitch * height };
    uint8_t *pixels = malloc(bytes), *expected = malloc(bytes);
    assert(pixels && expected);
    memset(pixels, 0, bytes);
    assert(native_svg_mask_rows_to_convert(pixels, pitch, height) <= 1);
    // A single set bit in any SIMD lane must retain the entire block.
    for (size_t j = 0; j < 4096; ++j) {
        pixels[bytes - 4096 + j] = 1u << (j % 8);
        assert(native_svg_mask_rows_to_convert(pixels, pitch, height) == height);
        pixels[bytes - 4096 + j] = 0;
    }
    const size_t ends[] = {0, 1, pitch * 41, bytes - 4096, bytes - 4095, bytes};
    for (int luminance = 0; luminance <= 1; ++luminance) {
        for (size_t i = 0; i < sizeof(ends) / sizeof(ends[0]); ++i) {
            memset(pixels, 0, bytes);
            for (size_t j = 0; j < ends[i]; ++j) pixels[j] = (uint8_t)(1 + j % 251);
            size_t rows = native_svg_mask_rows_to_convert(pixels, pitch, height);
            assert(rows * pitch >= ends[i] && rows <= height);
            if (ends[i] == pitch * 41) assert(rows <= 42);
            native_convert_svg_mask_pixels(pixels, pitch, expected, pitch, width, height,
                1, luminance);
            native_convert_rgba_svg_mask_pixels(pixels, pitch, pixels, pitch, width, height,
                luminance);
            assert(memcmp(pixels, expected, bytes) == 0);
        }
    }
    free(expected);
    free(pixels);
}

int main(void)
{
    const size_t widths[] = {0, 1, 2, 7, 15, 16, 17, 31, 32, 33, 63, 65, 257, 1476, 1492};
    size_t cases = 0;
    for (size_t i = 0; i < sizeof(widths) / sizeof(widths[0]); ++i) {
        for (size_t padding = 0; padding < 4; ++padding) {
            for (int mode = 0; mode < 4; ++mode) {
                check(widths[i], 9, padding, padding, mode / 2, mode % 2);
                ++cases;
            }
        }
    }
    for (int mode = 0; mode < 4; ++mode) {
        check(1024, 1024, 5, 3, mode / 2, mode % 2);
        check(1492, 1696, 13, 3, mode / 2, mode % 2);
        check(1476, 1461, 7, 1, mode / 2, mode % 2);
        cases += 3;
    }
    native_convert_svg_mask_pixels(NULL, 0, NULL, 0, 0, 12, 1, 1);
    native_convert_svg_mask_pixels(NULL, 0, NULL, 0, 12, 0, 1, 1);
    check_sparse_mask_rows();
    check_all_colors();
    check_overlapping_rgba_rows();
    check_overlapping_rgba_pixels();
    printf("SVG mask pixels: %zu stride/tail/guard scenes, overlap, all 16777216 RGB triples and all alpha values passed\n", cases);
    return 0;
}
