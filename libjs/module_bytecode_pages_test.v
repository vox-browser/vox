// SPDX-License-Identifier: BSD-2-Clause
module libjs

import strings

$if prealloc && (macos || linux) {
	#include "@VMODROOT/platform/arena_page_retirement_test.h"
	fn C.vox_arena_test_unused_resident_bytes(start voidptr, bytes uint) uint
}

fn test_finished_module_returns_owned_bytecode_pages_and_keeps_live_exports() {
	mut source := strings.new_builder(160000)
	source.write_string('export let total = 0;\nexport const label = "retained constant";\n')
	source.write_string('export function read() { return total + ":" + label; }\n')
	for _ in 0 .. 10000 {
		source.write_string('total += 2;\n')
	}

	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut module_record := SourceTextModule.parse(source.str(), vm.realm(), 'finished.mjs',
		unsafe { nil })!
	module_record.link(mut vm)!
	body := module_record.module_executable?

	$if prealloc && (macos || linux) {
		address := body.instructions.data
		bytes := uint(body.instructions.cap) * uint(sizeof(Instruction))
		assert C.vox_arena_test_unused_resident_bytes(address, bytes) >= 65536
		assert module_record.evaluate(mut vm)!.promise.state == .fulfilled
		if !keep_evaluated_module_pages {
			assert C.vox_arena_test_unused_resident_bytes(address, bytes) == 0
		}
	} $else {
		assert module_record.evaluate(mut vm)!.promise.state == .fulfilled
	}
	assert body.instructions.cap == 0
	assert body.constants.cap == 0
	assert body.bytecode_source_positions.cap == 0
	assert body.operand_slots.cap == 0
	read := module_record.export_value(mut vm, utf16_string('read'))!
	assert call(mut vm, read, js_undefined(), [])!.as_string().str() == '20000:retained constant'
}
