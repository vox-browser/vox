#include <CoreText/CoreText.h>
#include <stdatomic.h>
#include <copyfile.h>
#include <unistd.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// Count exact strike copies made by the cache under test.
static atomic_int exact_copies;
static CTFontRef counted_copy(CTFontRef font, CGFloat size, const CGAffineTransform* matrix,
    CTFontDescriptorRef attributes) {
    atomic_fetch_add(&exact_copies, 1);
    return CTFontCreateCopyWithAttributes(font, size, matrix, attributes);
}
static int advance_calls;
static double counted_advances(CTFontRef font, CTFontOrientation orientation,
    const CGGlyph* glyphs, CGSize* advances, CFIndex count) {
    ++advance_calls;
    return CTFontGetAdvancesForGlyphs(font, orientation, glyphs, advances, count);
}

#define CTFontGetAdvancesForGlyphs counted_advances
#define CTFontCreateCopyWithAttributes counted_copy
#include "../glyph_coretext.h"
#undef CTFontCreateCopyWithAttributes
#undef CTFontGetAdvancesForGlyphs

#define CHECK(test) do { if (!(test)) { fprintf(stderr, "line %d: %s\n", __LINE__, #test); return 1; } } while (0)

static int expected_width(const char* path, float size, CGGlyph glyph, float* width) {
    int flags = 0;
    CTFontRef base = (CTFontRef)cpuraster_ct_font_for_face(path, 0, &flags);
    if (!base) return 0;
    CTFontRef copy = (CTFontRef)cpuraster_ct_exact_copy(base, size);
    CFRelease(base);
    if (!copy) return 0;
    CGSize advance;
    CTFontGetAdvancesForGlyphs(copy, kCTFontOrientationHorizontal, &glyph, &advance, 1);
    CFRelease(copy);
    *width = (float)advance.width;
    return 1;
}

static int check_run_widths(const char* key) {
    // Mix spaces, repeated letters and the missing glyph across chunk boundaries.
    CTFontRef font = cpuraster_ct_exact_strike_for_face(key, 0, 13.375f);
    CHECK(font);
    UniChar text[] = {'A', ' ', 'V', 'i', 'i', 'W'};
    CGGlyph ids[6], glyphs[137];
    float expected[137], actual[138];
    CHECK(CTFontGetGlyphsForCharacters(font, text, ids, 6));
    for (int i = 0; i < 137; ++i) {
        glyphs[i] = i % 7 == 6 ? 0 : ids[i % 7];
        CGSize value;
        CTFontGetAdvancesForGlyphs(font, kCTFontOrientationHorizontal, glyphs + i, &value, 1);
        expected[i] = (float)value.width;
    }
    CFRelease(font);
    const int lengths[] = {1, 2, 63, 64, 65, 128, 137};
    for (int scalar = 0; scalar <= 1; ++scalar) {
        setenv("VOX_SCALAR_GLYPH_ADVANCES", scalar ? "1" : "", 1);
        for (size_t i = 0; i < sizeof(lengths) / sizeof(*lengths); ++i) {
            int n = lengths[i];
            actual[n] = -1;
            advance_calls = 0;
            CHECK(cpuraster_ct_advances(key, 0, 13.375f, glyphs, n, actual));
            CHECK(advance_calls == (scalar ? n : (n + 63) / 64));
            CHECK(!memcmp(expected, actual, n * sizeof(float)) && actual[n] == -1);
        }
    }
    unsetenv("VOX_SCALAR_GLYPH_ADVANCES");
    return 0;
}

int main(int argc, char** argv) {
    CHECK(argc == 4);
    const char* path = argv[1];
    CFURLRef url = CFURLCreateFromFileSystemRepresentation(NULL, (const UInt8*)path, (CFIndex)strlen(path), false);
    CFArrayRef descriptors = url ? CTFontManagerCreateFontDescriptorsFromURL(url) : NULL;
    CHECK(descriptors && CFArrayGetCount(descriptors) > 0);
    CTFontDescriptorRef descriptor = CFArrayGetValueAtIndex(descriptors, 0);
    CFStringRef name = CTFontDescriptorCopyAttribute(descriptor, kCTFontNameAttribute);
    char postscript[256];
    CHECK(name && CFStringGetCString(name, postscript, sizeof(postscript), kCFStringEncodingUTF8));
    const char* key = "exact-strike-cache-test";
    CHECK(cpuraster_ct_register_face(key, path, postscript, NULL, NULL, 0));
    CTFontRef probe = CTFontCreateWithFontDescriptor(descriptor, 16, NULL);
    UniChar letter = 'A';
    CGGlyph glyph = 0;
    CHECK(probe && CTFontGetGlyphsForCharacters(probe, &letter, &glyph, 1) && glyph);
    uint16_t glyphs[1] = {glyph};

    // A registered face reuses its exact copy for the same size.
    int before = atomic_load(&exact_copies);
    float first = 0, second = 0, larger = 0, expected = 0;
    CHECK(cpuraster_ct_advances(key, 0, 16, glyphs, 1, &first));
    CHECK(atomic_load(&exact_copies) == before + 1);
    CHECK(cpuraster_ct_advances(key, 0, 16, glyphs, 1, &second));
    CHECK(atomic_load(&exact_copies) == before + 1);
    CHECK(first == second && first > 0);
    CHECK(expected_width(key, 16, glyph, &expected) && expected == first);
    CHECK(cpuraster_ct_advances(key, 0, 24, glyphs, 1, &larger));
    CHECK(expected_width(key, 24, glyph, &expected) && expected == larger && larger > first);

    CHECK(check_run_widths(key) == 0);
    CHECK(check_run_widths(path) == 0);

    // Only a stable revision may be reused. Work with disposable copies.
    const char* file = argv[2];
    const char* replacement = argv[3];
    CHECK(copyfile(path, file, NULL, COPYFILE_DATA | COPYFILE_EXCL) == 0);
    CHECK(copyfile(path, replacement, NULL, COPYFILE_DATA | COPYFILE_EXCL) == 0);
    before = atomic_load(&exact_copies);
    float file_width = 0;
    CHECK(cpuraster_ct_advances(file, 0, 16, glyphs, 1, &file_width));
    CHECK(cpuraster_ct_advances(file, 0, 16, glyphs, 1, &file_width));
    CHECK(atomic_load(&exact_copies) == before + 1 && file_width == first);
    CHECK(cpuraster_ct_advances(file, 0, 24, glyphs, 1, &file_width) && file_width == larger);
    CHECK(atomic_load(&exact_copies) == before + 2);
    CHECK(!cpuraster_ct_advances(file, -1, 16, glyphs, 1, &file_width));
    CHECK(rename(replacement, file) == 0);
    CHECK(cpuraster_ct_advances(file, 0, 16, glyphs, 1, &file_width) && file_width == first);
    CHECK(atomic_load(&exact_copies) == before + 3);

    setenv("VOX_REOPEN_FILE_STRIKES", "1", 1);
    CHECK(cpuraster_ct_advances(file, 0, 16, glyphs, 1, &file_width) && file_width == first);
    CHECK(atomic_load(&exact_copies) == before + 4);
    unsetenv("VOX_REOPEN_FILE_STRIKES");

    // A registered key takes precedence over a still-valid file cache entry.
    CHECK(cpuraster_ct_register_face(file, path, postscript, NULL, NULL, 0));
    CHECK(cpuraster_ct_advances(file, 0, 16, glyphs, 1, &file_width) && file_width == first);
    CHECK(atomic_load(&exact_copies) == before + 5);
    CHECK(cpuraster_ct_advances(file, 0, 16, glyphs, 1, &file_width));
    CHECK(atomic_load(&exact_copies) == before + 5);

    CHECK(rename(file, replacement) == 0);
    CHECK(cpuraster_ct_advances(replacement, 0, 16, glyphs, 1, &file_width));
    FILE* truncated = fopen(replacement, "wb");
    CHECK(truncated && fclose(truncated) == 0);
    CHECK(!cpuraster_ct_advances(replacement, 0, 16, glyphs, 1, &file_width));
    CHECK(unlink(replacement) == 0);
    CHECK(!cpuraster_ct_advances(replacement, 0, 16, glyphs, 1, &file_width));

    // The switch restores a copy for each read.
    setenv("VOX_DISABLE_EXACT_STRIKE_CACHE", "1", 1);
    before = atomic_load(&exact_copies);
    CHECK(cpuraster_ct_advances(key, 0, 16, glyphs, 1, &second));
    CHECK(cpuraster_ct_advances(key, 0, 16, glyphs, 1, &second));
    CHECK(atomic_load(&exact_copies) == before + 2 && second == first);
    unsetenv("VOX_DISABLE_EXACT_STRIKE_CACHE");

    // More sizes than slots evict the oldest copy but keep widths exact.
    for (int size = 30; size < 30 + 2 * CPURASTER_CT_EXACT_STRIKE_SLOTS; ++size) {
        float width = 0;
        CHECK(cpuraster_ct_advances(key, 0, (float)size, glyphs, 1, &width));
        CHECK(expected_width(key, (float)size, glyph, &expected) && expected == width);
    }
    before = atomic_load(&exact_copies);
    CHECK(cpuraster_ct_advances(key, 0, 16, glyphs, 1, &second) && second == first);
    CHECK(atomic_load(&exact_copies) == before + 1);
    CFRelease(probe);
    CFRelease(name);
    CFRelease(descriptors);
    CFRelease(url);
    printf("PASS exact strike reuse for registered and file faces\n");
    return 0;
}
