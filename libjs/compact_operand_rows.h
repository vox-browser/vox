/* SPDX-License-Identifier: BSD-2-Clause */
#ifndef VOX_COMPACT_OPERAND_ROWS_H
#define VOX_COMPACT_OPERAND_ROWS_H

#include <stdint.h>
#include <stddef.h>
#include <string.h>

#if defined(__aarch64__) && defined(__ARM_NEON)
#include <arm_neon.h>
#endif

static inline uint32_t vox_operand_slot(uint32_t operand, const uint32_t *bases)
{
    uint32_t kind = operand >> 29;
    return kind < 4 ? bases[kind] + (operand & 0x1fffffff) : UINT32_MAX;
}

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

/* Match the compact call span used by the scalar writer. A call can only
 * borrow a contiguous slice before the frame's incoming arguments. */
static inline uint16_t vox_compact_call_span(const uint8_t *range,
                                            const uint32_t *bases,
                                            const uint8_t *operands,
                                            size_t operand_count,
                                            uint32_t max_arguments)
{
    uint32_t offset, count;
    memcpy(&offset, range, sizeof(offset));
    memcpy(&count, range + sizeof(offset), sizeof(count));
    if (count == 0 || count > max_arguments || (uint64_t)offset + count > operand_count)
        return 0;
    const uint8_t *start = operands + (size_t)offset * sizeof(uint32_t);
    uint32_t raw;
    memcpy(&raw, start, sizeof(raw));
    uint32_t first = vox_operand_slot(raw, bases);
    if (first >= UINT16_MAX || (uint64_t)first + count > bases[3])
        return 0;
    for (uint32_t i = 1; i < count; ++i) {
        memcpy(&raw, start + (size_t)i * sizeof(raw), sizeof(raw));
        if (vox_operand_slot(raw, bases) != first + i)
            return 0;
    }
    return (uint16_t)(first + 1);
}

/* The V caller verifies the 40-byte Instruction and 8-byte OperandSlots
 * layouts before using this batch. Only the serialized copy needs padding
 * cleared. Hoist the operand and frame tables out of the row loop. */
static inline void vox_compact_operand_batch(const uint8_t *instructions,
                                             const uint32_t *bases,
                                             uint8_t *slots, uint8_t *copies,
                                             size_t count,
                                             const uint8_t *arguments,
                                             size_t argument_count,
                                             uint32_t call_opcode,
                                             uint32_t max_arguments)
{
    for (size_t i = 0; i < count; ++i) {
        const uint8_t *instruction = instructions + i * 40;
        uint8_t *row = slots + i * 8;
        uint32_t opcode;
        memcpy(&opcode, instruction, sizeof(opcode));
        vox_compact_operand_row(instruction + 4, bases, row);
        if (opcode == call_opcode) {
            uint16_t span = vox_compact_call_span(instruction + 32, bases, arguments,
                                                  argument_count, max_arguments);
            memcpy(row + 6, &span, sizeof(span));
        }
        if (copies != NULL) {
            uint8_t *padding = copies + i * 40 + 30;
            padding[0] = 0;
            padding[1] = 0;
        }
    }
}

#endif
