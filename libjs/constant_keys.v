module libjs

import os

// Same-binary control: route constant operands through general ToPropertyKey.
const convert_constant_keys = os.getenv('VOX_LIBJS_CONVERT_CONSTANT_KEYS') != ''
const reuse_string_constant_operands = os.getenv('VOX_LIBJS_REUSE_STRING_CONSTANT_OPERANDS') != '0'

$if test {
	__global constant_key_hits u64
}

// String constants already own their UTF-16 headers. Build the key from the
// operand itself so a property read needs no table for the body's constants.
@[inline]
fn (mut vm VM) operand_property_key(operand Operand, value Value) !PropertyName {
	if operand.raw >> 29 == u32(OperandType.constant) && value.is_string() && !convert_constant_keys {
		$if test { constant_key_hits++ }
		return PropertyName.from_primitive_string(value.as_string())
	}
	return value.to_property_key(mut vm)
}

// Use only code units to select a slot so the same source emits the same
// register layout in a different VM or process. A collision requires an
// exact comparison. Only property names populate the table, so a body with
// only string literals does not build a cache for them.
fn (mut generator BytecodeGenerator) string_constant(mut vm VM, text Utf16String, property_name bool) Operand {
	if !reuse_string_constant_operands || (!property_name && !generator.string_operands_started)
		|| text.storage_ != unsafe { nil } {
		return generator.constant(Value.from_string(vm.create_string(text)))
	}
	mut fingerprint := u32(text.count)
	if text.count != 0 {
		unsafe {
			fingerprint = (fingerprint * 31 + u32(text.units[0])) * 31 + u32(text.units[text.count - 1])
		}
	}
	slot := unsafe { &(&u32(&generator.string_operand_indices[0]))[fingerprint & 15] }
	previous := *slot
	if previous != 0 {
		cached := unsafe { &PrimitiveString((&Value(generator.executable.constants.data))[previous - 1].bits) }
		if cached.utf16 == text {
			if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.reused_string_constant_operands++ }
			}
			return Operand.constant(previous - 1)
		}
	}
	operand := generator.constant(Value.from_string(vm.create_string(text)))
	if property_name {
		generator.string_operands_started = true
		unsafe { *slot = operand.index() + 1 }
	}
	return operand
}
