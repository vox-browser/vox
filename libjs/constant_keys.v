module libjs

import os

// Same-binary control: route constant operands through general ToPropertyKey.
const convert_constant_keys = os.getenv('VOX_LIBJS_CONVERT_CONSTANT_KEYS') != ''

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
