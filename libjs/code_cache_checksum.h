// SPDX-License-Identifier: BSD-2-Clause
#ifndef VOX_LIBJS_CODE_CACHE_CHECKSUM_H
#define VOX_LIBJS_CODE_CACHE_CHECKSUM_H

#include <stdint.h>
#include <string.h>

static inline uint64_t vox_libjs_fold_code_cache_word(uint64_t state, const uint8_t* bytes)
{
    uint64_t word;
    memcpy(&word, bytes, sizeof(word));
    uint64_t mixed = (state ^ word) * UINT64_C(0xa0761d6478bd642f);
    return mixed ^ (mixed >> 29);
}

// Preserve the VOXJSCC9 checksum (V's hash.wyhash_c). The caller guarantees
// a little-endian target and at least eight bytes.
static inline uint64_t vox_libjs_code_cache_checksum(const uint8_t* bytes, uint64_t length, uint64_t seed)
{
    uint64_t state = seed ^ UINT64_C(0x2d358dccaa6c78a5)
        ^ (length * UINT64_C(0x9e3779b97f4a7c15));
    const uint8_t* cursor = bytes;
    for (uint64_t blocks = length / 32; blocks != 0; --blocks, cursor += 32) {
        state = vox_libjs_fold_code_cache_word(state, cursor);
        state = vox_libjs_fold_code_cache_word(state, cursor + 8);
        state = vox_libjs_fold_code_cache_word(state, cursor + 16);
        state = vox_libjs_fold_code_cache_word(state, cursor + 24);
    }
    for (uint64_t words = (length % 32) / 8; words != 0; --words, cursor += 8)
        state = vox_libjs_fold_code_cache_word(state, cursor);
    uint64_t tail = length % 8;
    if (tail != 0) {
        // The overlapping load stays in bounds, including for an unaligned
        // span. Drop the bytes the full-word loop already consumed.
        uint64_t word;
        memcpy(&word, bytes + length - 8, sizeof(word));
        word >>= (8 - tail) * 8;
        state = (state ^ word) * UINT64_C(0xe7037ed1a0b428db);
        state ^= state >> 29;
    }
    state *= UINT64_C(0x8ebc6af09c88c6e3);
    state ^= state >> 32;
    state *= UINT64_C(0x589965cc75374cc3);
    return state ^ (state >> 29);
}

#endif
