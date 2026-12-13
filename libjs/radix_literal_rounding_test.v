module libjs

import math

fn test_long_radix_number_literals_round_only_once() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('[
  0x10000000000000801 === Number(0x10000000000000801n),
  0x1_0000_0000_0000_0801 === Number(0x10000000000000801n),
  0o2000000000000000004001 === Number(0o2000000000000000004001n),
  02000000000000000004001 === Number(0o2000000000000000004001n),
  0b10000000000000000000000000000000000000000000000000000100000000001 ===
      Number(0b10000000000000000000000000000000000000000000000000000100000000001n),
  0x10000000000000800 === 18446744073709551616,
  0x10000000000001800 === 18446744073709559808
].every(function(value) { return value; })', vm.realm(), 'radix-rounding.js', unsafe { nil })!
	assert vm.run_with_limits(mut script, ExecutionLimits{max_instructions:100000})!.as_bool()
	assert parse_numeric_value(utf16('0x' + 'f'.repeat(256))) == math.inf(1)
	assert parse_numeric_value(utf16('0x' + '0'.repeat(256))) == 0
}
