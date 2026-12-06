/* SPDX-License-Identifier: BSD-2-Clause */
#ifndef VOX_COMPACT_OPERAND_ROWS_H
#define VOX_COMPACT_OPERAND_ROWS_H

#include <stdint.h>
#include <string.h>

#if defined(__aarch64__) && defined(__ARM_NEON)
#include <arm_neon.h>
#endif

/* Operands and bases each have four consecutive 32-bit words. The low
 * 16 bits of raw + base contain the slot, since the tag is above bit 16. */
static inline void vox_compact_operand_row(const uint8_t *operands,
                                          const uint32_t *bases,
                                          uint8_t *slots)
{
#if defined(__aarch64__) && defined(__ARM_NEON)
    uint32x4_t raw = vreinterpretq_u32_u8(vld1q_u8(operands));
    uint32x4_t table_offset = vandq_u32(vshrq_n_u32(raw, 27), vdupq_n_u32(12));
    /* Pick the four bytes of the base for each lane. */
    uint32x4_t byte_index = vmlaq_u32(vdupq_n_u32(0x03020100), table_offset,
                                    vdupq_n_u32(0x01010101));
    uint32x4_t base = vreinterpretq_u32_u8(vqtbl1q_u8(
        vreinterpretq_u8_u32(vld1q_u32(bases)), vreinterpretq_u8_u32(byte_index)));
    /* The top bit distinguishes the four invalid tags. */
    uint32x4_t invalid = vreinterpretq_u32_s32(vshrq_n_s32(vreinterpretq_s32_u32(raw), 31));
    vst1_u8(slots, vreinterpret_u8_u16(vmovn_u32(vorrq_u32(vaddq_u32(raw, base), invalid))));
#else
    for (unsigned i = 0; i < 4; ++i) {
        uint32_t raw;
        memcpy(&raw, operands + sizeof(raw) * i, sizeof(raw));
        uint32_t kind = raw >> 29;
        uint16_t slot = kind < 4 ? (uint16_t)(bases[kind] + raw) : UINT16_MAX;
        memcpy(slots + sizeof(slot) * i, &slot, sizeof(slot));
    }
#endif
}

#endif
