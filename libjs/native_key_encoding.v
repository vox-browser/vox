module libjs

import os

const native_packed_key_rows = os.getenv('VOX_LIBJS_NATIVE_PACKED_KEY_ROWS') != '0'
const native_batched_key_rows = os.getenv('VOX_LIBJS_NATIVE_BATCHED_KEY_ROWS') != '0'
const native_instruction_key_row_bytes = 10 * int(sizeof(u32))

enum NativeInstructionKeyEncoding {
	scalar
	packed
	batched
}

$if test {
	__global native_key_encoding_disabled bool
	pub fn set_native_key_encoding_for_testing(enabled bool) { native_key_encoding_disabled = !enabled }
}

fn use_native_key_encoding() bool {
	$if test { if native_key_encoding_disabled { return false } }
	return true
}

fn native_key_words(mut bytes []u8, words &u32, count int) {
	$if little_endian {
		if use_native_key_encoding() {
			// Fixed-width fields already have the cache key's byte order.
			unsafe { bytes.push_many(words, count * int(sizeof(u32))) }
			return
		}
	}
	for index in 0 .. count {
		native_key_u32(mut bytes, unsafe { words[index] })
	}
}

fn native_key_u32(mut bytes []u8, value u32) {
	if use_native_key_encoding() {
		// The key builder owns this vector and creates no views while encoding.
		// grow_len bounds the four stores and handles capacity/length overflow.
		start := bytes.len
		unsafe {
			bytes.grow_len(4)
			mut output := &u8(bytes.data)
			output[start] = u8(value)
			output[start + 1] = u8(value >> 8)
			output[start + 2] = u8(value >> 16)
			output[start + 3] = u8(value >> 24)
		}
	} else {
		bytes << [u8(value), u8(value >> 8), u8(value >> 16), u8(value >> 24)]
	}
}

@[inline]
fn native_instruction_key_words(instruction &Instruction) [10]u32 {
	return [u32(instruction.op), instruction.dst.raw, instruction.lhs.raw,
		instruction.rhs.raw, instruction.src.raw, instruction.identifier, instruction.target,
		u32(instruction.strict), u32(instruction.annex_b), instruction.arguments.len]!
}

// Both native caches encode the same records. The range offset and any
// unused operand storage are deliberately excluded from the key.
fn append_native_instruction_keys(mut bytes []u8, executable &Executable) NativeInstructionKeyEncoding {
	$if little_endian {
		if native_packed_key_rows && use_native_key_encoding() && sizeof(Operand) == sizeof(u32) {
			if native_batched_key_rows && code_cache_has_bulk_instruction_layout()
				&& __offsetof(Operand, raw) == 0 && try_append_native_key_batch(mut bytes, executable) {
				return .batched
			}
			append_packed_native_instruction_keys(mut bytes, executable)
			return .packed
		}
	}
	for instruction in executable.instructions {
		fields := native_instruction_key_words(&instruction)
		native_key_words(mut bytes, &fields[0], fields.len)
		for argument in executable.arguments_of(instruction.arguments) { native_key_u32(mut bytes, argument.raw) }
	}
	return .scalar
}

// If repeated argument ranges exceed the reservation, the batch leaves len
// alone. The growing writer can then encode the entire suffix in order.
fn try_append_native_key_batch(mut bytes []u8, executable &Executable) bool {
	available := bytes.cap - bytes.len
	if executable.instructions.len == 0 || available < native_instruction_key_row_bytes {
		return false
	}
	written := unsafe {
		C.vox_write_native_key_instruction_rows(&u8(bytes.data) + bytes.len, uint(available),
			&u8(executable.instructions.data), uint(executable.instructions.len),
			&u8(executable.argument_operands.data), uint(executable.argument_operands.len))
	}
	if written == 0 { return false }
	unsafe { bytes.len += int(written) }
	return true
}

// The caller owns the destination and the executable has validated argument
// ranges. memcpy also supports text prefixes that leave rows unaligned.
fn append_packed_native_instruction_keys(mut bytes []u8, executable &Executable) {
	instructions := unsafe { &Instruction(executable.instructions.data) }
	operands := unsafe { &Operand(executable.argument_operands.data) }
	for index in 0 .. executable.instructions.len {
		instruction := unsafe { instructions + index }
		fields := native_instruction_key_words(instruction)
		fixed_size := int(sizeof(fields))
		count := instruction.arguments.len
		if u64(count) > u64((max_int - fixed_size) / int(sizeof(u32))) {
			panic('Native key row exceeds array capacity')
		}
		operand_size := int(count) * int(sizeof(u32))
		size := fixed_size + operand_size
		start := bytes.len
		unsafe {
			if size > bytes.cap - start { bytes.grow_len(size) } else { bytes.len += size }
			output := &u8(bytes.data) + start
			C.memcpy(output, &fields[0], sizeof(fields))
			if operand_size != 0 {
				C.memcpy(output + fixed_size, operands + instruction.arguments.offset, uint(operand_size))
			}
		}
	}
}
