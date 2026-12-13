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

/* The cache writer verifies the 40-byte row layout before calling this on
 * little-endian hosts. Copy the flags and zero padding in the same store. */
static inline void vox_copy_cache_instruction_row(const uint8_t *source,
                                                  uint8_t *destination)
{
#if defined(__aarch64__) && defined(__ARM_NEON)
    const uint8x16_t mask = vreinterpretq_u8_u64(vcombine_u64(
        vdup_n_u64(UINT64_MAX), vdup_n_u64(UINT64_C(0x0000ffffffffffff))));
    vst1q_u8(destination, vld1q_u8(source));
    vst1q_u8(destination + 16, vandq_u8(vld1q_u8(source + 16), mask));
    vst1_u8(destination + 32, vld1_u8(source + 32));
#else
    memcpy(destination, source, 30);
    destination[30] = 0;
    destination[31] = 0;
    memcpy(destination + 32, source + 32, 8);
#endif
}

static inline void vox_copy_cache_instruction_rows(const uint8_t *source,
                                                   uint8_t *destination, size_t count)
{
    for (size_t i = 0; i < count; ++i) {
        vox_copy_cache_instruction_row(source, destination);
        source += 40;
        destination += 40;
    }
}

static inline void vox_resolve_compact_instruction(const uint8_t *instruction,
                                                   const uint32_t *bases, uint8_t *row,
                                                   const uint8_t *arguments, size_t argument_count,
                                                   uint32_t call_opcode, uint32_t max_arguments,
                                                   uint32_t move_opcode, size_t remaining_rows)
{
    uint32_t opcode;
    memcpy(&opcode, instruction, sizeof(opcode));
    vox_compact_operand_row(instruction + 4, bases, row);
    if (opcode == call_opcode) {
        uint16_t span = vox_compact_call_span(instruction + 32, bases, arguments,
                                              argument_count, max_arguments);
        memcpy(row + 6, &span, sizeof(span));
    } else if (opcode == move_opcode && move_opcode != UINT32_MAX) {
        /* The interpreter uses this unused source slot as a pairing hint.
         * A terminal move must never read the next buffer's first opcode. */
        uint32_t next_opcode = UINT32_MAX;
        if (remaining_rows > 1)
            memcpy(&next_opcode, instruction + 40, sizeof(next_opcode));
        uint16_t hint = next_opcode == move_opcode ? 0 : UINT16_MAX;
        memcpy(row + 6, &hint, sizeof(hint));
    }
}

static inline void vox_copy_cache_instruction_batch(const uint8_t *instructions,
                                                     const uint32_t *bases,
                                                     uint8_t *slots, uint8_t *copies,
                                                     size_t count, const uint8_t *arguments,
                                                     size_t argument_count, uint32_t call_opcode,
                                                     uint32_t max_arguments, uint32_t move_opcode)
{
    for (size_t i = 0; i < count; ++i) {
        const uint8_t *instruction = instructions + i * 40;
        vox_copy_cache_instruction_row(instruction, copies + i * 40);
        vox_resolve_compact_instruction(instruction, bases, slots + i * 8, arguments,
                                        argument_count, call_opcode, max_arguments,
                                        move_opcode, count - i);
    }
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
                                             uint32_t max_arguments,
                                             uint32_t move_opcode)
{
    for (size_t i = 0; i < count; ++i) {
        const uint8_t *instruction = instructions + i * 40;
        vox_resolve_compact_instruction(instruction, bases, slots + i * 8, arguments,
                                        argument_count, call_opcode, max_arguments,
                                        move_opcode, count - i);
        if (copies != NULL) {
            uint8_t *padding = copies + i * 40 + 30;
            padding[0] = 0;
            padding[1] = 0;
        }
    }
}

/* Native cache keys widen the flags and include each row's operand values,
 * without the bytecode range offset. The V caller verifies the record layout
 * and byte order. Zero reports that the reserved suffix could not be used. */
static inline size_t vox_write_native_key_instruction_rows(uint8_t *output,
                                                           size_t capacity,
                                                           const uint8_t *instructions,
                                                           size_t count,
                                                           const uint8_t *operands,
                                                           size_t operand_count)
{
    if (count > capacity / 40)
        return 0;
    size_t fixed_bytes = count * 40;
    size_t operand_room = (capacity - fixed_bytes) / sizeof(uint32_t);
    size_t remaining_operands = operand_room;
    for (size_t i = 0; i < count; ++i) {
        uint32_t length;
        memcpy(&length, instructions + 36, sizeof(length));
        memcpy(output, instructions, 28);
        uint32_t suffix[] = { instructions[28], instructions[29], length };
        memcpy(output + 28, suffix, sizeof(suffix));
        output += 40;
        if (length != 0) {
            uint32_t offset;
            memcpy(&offset, instructions + 32, sizeof(offset));
            if (length > remaining_operands || offset > operand_count || length > operand_count - offset)
                return 0;
            size_t operand_bytes = (size_t)length * sizeof(uint32_t);
            memcpy(output, operands + (size_t)offset * sizeof(uint32_t), operand_bytes);
            output += operand_bytes;
            remaining_operands -= length;
        }
        instructions += 40;
    }
    return fixed_bytes + (operand_room - remaining_operands) * sizeof(uint32_t);
}

#endif
