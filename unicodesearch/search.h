// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause
#ifndef VOX_UNICODE_SEARCH_H
#define VOX_UNICODE_SEARCH_H
#include <stdlib.h>
#include <string.h>
#include <unicode/ucol.h>
#include <unicode/usearch.h>
#include <unicode/ubrk.h>
#include <unicode/unorm2.h>
#include <unicode/uscript.h>
#include <unicode/utf16.h>

typedef struct {
    UCollator *collator;
    UStringSearch *search;
    UBreakIterator *graphemes;
    UChar *needle;
    const UChar *text;
    int32_t length;
} VoxUnicodeSearch;

static void vox_unicode_search_destroy(void *handle) {
    VoxUnicodeSearch *s = (VoxUnicodeSearch *)handle;
    if (!s) return;
    if (s->search) usearch_close(s->search);
    if (s->graphemes) ubrk_close(s->graphemes);
    if (s->collator) ucol_close(s->collator);
    free(s->needle);
    free(s);
}

static void *vox_unicode_search_create(const uint16_t *needle, int length, int sensitive) {
    static const UChar placeholder = '\n';
    if (!needle || length <= 0) return NULL;
    VoxUnicodeSearch *s = (VoxUnicodeSearch *)calloc(1, sizeof(*s));
    if (!s) return NULL;
    UErrorCode error = U_ZERO_ERROR;
    s->collator = ucol_open("root@collation=search", &error);
    if (U_FAILURE(error)) goto failed;
    ucol_setStrength(s->collator, sensitive ? UCOL_TERTIARY : UCOL_PRIMARY);
    ucol_setAttribute(s->collator, UCOL_NORMALIZATION_MODE, UCOL_ON, &error);
    ucol_setAttribute(s->collator, UCOL_CASE_LEVEL, UCOL_OFF, &error);
    ucol_setAttribute(s->collator, UCOL_NUMERIC_COLLATION, UCOL_OFF, &error);
    ucol_setAttribute(s->collator, UCOL_ALTERNATE_HANDLING, UCOL_NON_IGNORABLE, &error);
    if (U_FAILURE(error)) goto failed;
    s->needle = (UChar *)malloc((size_t)length * sizeof(UChar));
    if (!s->needle) goto failed;
    memcpy(s->needle, needle, (size_t)length * sizeof(UChar));
    s->search = usearch_openFromCollator(s->needle, length, &placeholder, 1,
        s->collator, NULL, &error);
    s->graphemes = ubrk_open(UBRK_CHARACTER, "root", &placeholder, 1, &error);
    if (U_FAILURE(error)) goto failed;
    return s;
failed:
    vox_unicode_search_destroy(s);
    return NULL;
}

// ICU borrows this buffer; the V owner retains it until the next set_text/close.
static int vox_unicode_search_set_text(void *handle, const uint16_t *text, int length) {
    static const UChar placeholder = '\n';
    VoxUnicodeSearch *s = (VoxUnicodeSearch *)handle;
    if (!s) return 0;
    s->text = NULL;
    s->length = 0;
    UErrorCode error = U_ZERO_ERROR;
    const UChar *buffer = length > 0 ? (const UChar *)text : &placeholder;
    usearch_setText(s->search, buffer, length > 0 ? length : 1, &error);
    ubrk_setText(s->graphemes, buffer, length > 0 ? length : 1, &error);
    if (U_FAILURE(error)) return 0;
    s->text = text;
    s->length = length;
    return 1;
}

static int vox_unicode_search_find(void *handle, int offset, int *end) {
    VoxUnicodeSearch *s = (VoxUnicodeSearch *)handle;
    if (!s || !s->text || offset < 0 || offset >= s->length) return -1;
    int32_t search_offset = offset;
    while (search_offset < s->length) {
        UErrorCode error = U_ZERO_ERROR;
        usearch_setOffset(s->search, search_offset, &error);
        int32_t start = usearch_next(s->search, &error);
        int32_t length = usearch_getMatchedLength(s->search);
        if (U_FAILURE(error) || start == USEARCH_DONE || length <= 0) return -1;
        // ICU can rewind an offset inside a surrogate pair or contraction.
        if (start >= offset) { *end = start + length; return start; }
        U16_FWD_1(s->text, search_offset, s->length);
    }
    return -1;
}

static int vox_unicode_search_grapheme_end(void *handle, int end) {
    VoxUnicodeSearch *s = (VoxUnicodeSearch *)handle;
    if (!s || end <= 0 || end >= s->length || ubrk_isBoundary(s->graphemes, end)) return end;
    int32_t boundary = ubrk_following(s->graphemes, end);
    return boundary == UBRK_DONE ? s->length : boundary;
}

static int vox_unicode_search_nfkd(const uint16_t *input, int length, uint16_t *output, int capacity) {
    UErrorCode error = U_ZERO_ERROR;
    const UNormalizer2 *normalizer = unorm2_getNFKDInstance(&error);
    if (U_FAILURE(error)) return -1;
    int32_t needed = unorm2_normalize(normalizer, (const UChar *)input, length,
        (UChar *)output, capacity, &error);
    return U_SUCCESS(error) || error == U_BUFFER_OVERFLOW_ERROR ? needed : -1;
}

static int vox_unicode_search_is_kana(int codepoint) {
    int8_t category = u_charType(codepoint);
    return (category == U_OTHER_LETTER || category == U_MODIFIER_LETTER)
        && (uscript_hasScript(codepoint, USCRIPT_HIRAGANA) || uscript_hasScript(codepoint, USCRIPT_KATAKANA));
}

static int vox_unicode_search_extends_cluster(int codepoint) {
    int value = u_getIntPropertyValue(codepoint, UCHAR_GRAPHEME_CLUSTER_BREAK);
    return value == U_GCB_EXTEND || value == U_GCB_SPACING_MARK || value == U_GCB_ZWJ;
}
#endif
