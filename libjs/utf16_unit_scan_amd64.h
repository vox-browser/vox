#ifndef VOX_UTF16_UNIT_SCAN_AMD64_H
#define VOX_UTF16_UNIT_SCAN_AMD64_H

#include <stdint.h>

#if !defined(__x86_64__) && !defined(_M_X64)

// Defensive: this header is only reached through an amd64 file, but an older
// compiler that ignores architecture suffixes must still see valid C.
static inline int vox_utf16_find_unit_avx2_available(void) {
    return 0;
}

static inline int vox_utf16_find_unit(const uint16_t *units, int start, int end, uint16_t needle) {
    for (int index = start; index < end; index++) {
        if (units[index] == needle) return index;
    }
    return -1;
}

#else

#if defined(_MSC_VER)
#include <intrin.h>
#else
#include <immintrin.h>
#endif

// Ordered scalar tail. It also serves as the fallback for the last units a
// vector block cannot cover.
static inline int vox_utf16_find_unit_tail(const uint16_t *units, int start, int end, uint16_t needle) {
    for (int index = start; index < end; index++) {
        if (units[index] == needle) return index;
    }
    return -1;
}

// SSE2 is part of the x86-64 baseline, so this path needs no target flags.
static inline int vox_utf16_find_unit_sse2(const uint16_t *units, int start, int end, uint16_t needle) {
    const __m128i value = _mm_set1_epi16((short)needle);
    int index = start;
    for (; index + 8 <= end; index += 8) {
        const __m128i chunk = _mm_loadu_si128((const __m128i *)(units + index));
        const unsigned mask = (unsigned)_mm_movemask_epi8(_mm_cmpeq_epi16(chunk, value));
        if (mask != 0) {
            // The mask only proves a hit in this block; find the first lane.
            for (int lane = 0; lane < 8; lane++) {
                if (units[index + lane] == needle) return index + lane;
            }
        }
    }
    return vox_utf16_find_unit_tail(units, index, end, needle);
}

#if defined(__GNUC__) || defined(__clang__)
__attribute__((target("avx2")))
static inline int vox_utf16_find_unit_avx2(const uint16_t *units, int start, int end, uint16_t needle) {
    const __m256i value = _mm256_set1_epi16((short)needle);
    int index = start;
    for (; index + 16 <= end; index += 16) {
        const __m256i chunk = _mm256_loadu_si256((const __m256i *)(units + index));
        const unsigned mask = (unsigned)_mm256_movemask_epi8(_mm256_cmpeq_epi16(chunk, value));
        if (mask != 0) {
            for (int lane = 0; lane < 16; lane++) {
                if (units[index + lane] == needle) return index + lane;
            }
        }
    }
    return vox_utf16_find_unit_sse2(units, index, end, needle);
}

// Cached CPUID result: 1 when AVX2 is usable. Atomics keep concurrent VMs
// from racing on the cache word; both writers store the same value.
static inline int vox_utf16_find_unit_avx2_available(void) {
    static int cached = -1;
    int value = __atomic_load_n(&cached, __ATOMIC_RELAXED);
    if (value < 0) {
        value = __builtin_cpu_supports("avx2") ? 1 : 0;
        __atomic_store_n(&cached, value, __ATOMIC_RELAXED);
    }
    return value;
}
#else
static inline int vox_utf16_find_unit_avx2_available(void) {
    return 0;
}
#endif

static inline int vox_utf16_find_unit(const uint16_t *units, int start, int end, uint16_t needle) {
    if (units == 0 || start >= end) return -1;
#if defined(__GNUC__) || defined(__clang__)
    if (vox_utf16_find_unit_avx2_available()) return vox_utf16_find_unit_avx2(units, start, end, needle);
#endif
    return vox_utf16_find_unit_sse2(units, start, end, needle);
}

#endif

#endif
