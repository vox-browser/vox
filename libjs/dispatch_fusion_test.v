// SPDX-License-Identifier: BSD-2-Clause
// The dispatch fusions skip instructions, so they must still charge the same
// execution budget. Loops are run under many budgets with fusion on and off:
// an off-by-one in charging would make one mode complete where the other
// exhausts the budget, or return a different value.
module libjs

fn fused_outcome(source string, fusion bool, budget u64) string {
	set_compare_branch_fusion_for_testing(fusion)
	set_increment_jump_fusion_for_testing(fusion)
	set_move_consumer_fusion_for_testing(fusion)
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source, vm.realm(), 'fusion-budget.js', unsafe { nil }) or { panic(err) }
	result := vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: budget }) or {
		return 'budget exhausted'
	}
	return result.as_string().str()
}

fn test_fusion_preserves_instruction_budget() {
	sources := [
		'var i = 0; var s = 0; while (i < 20) { i++; s += i } String(s)',
		'var i = 0; var s = 0; while (i < 20) { var o = {a: i}; o.b = i; s += o.a + o.b; i++ } String(s)',
	]
	for source in sources {
		for budget in [u64(1), 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 0] {
			assert fused_outcome(source, true, budget) == fused_outcome(source, false, budget), '${source} budget ${budget}'
		}
	}
	// Restore the defaults for the rest of the suite.
	set_compare_branch_fusion_for_testing(true)
	set_increment_jump_fusion_for_testing(true)
	set_move_consumer_fusion_for_testing(true)
}

fn dispatched_pair(previous OpCode, current OpCode) u64 {
	return opcode_pair_counts[int(previous) * opcode_count + int(current)]
}

struct MovePairCounts {
	define u64
	put    u64
}

fn count_move_pairs(fusion bool, source string) MovePairCounts {
	set_move_consumer_fusion_for_testing(fusion)
	reset_opcode_pair_counts()
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source, vm.realm(), 'fusion-pairs.js', unsafe { nil }) or { panic(err) }
	vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 1_000_000 }) or { panic(err) }
	return MovePairCounts{
		define: dispatched_pair(.mov, .define_property)
		put:    dispatched_pair(.mov, .put_property)
	}
}

// A fused consumer is executed by the move's dispatch, so it no longer appears
// as a dispatched opcode pair.
fn test_move_consumer_fusion_removes_the_dispatched_pair() {
	if !fuse_move_consumers || !inline_interpreter_dispatch || !direct_interpreted_moves { return }
	define_fused := inline_handlers_by_opcode[int(OpCode.define_property)] == u8(InlineHandler.literal_definition)
	put_fused := inline_handlers_by_opcode[int(OpCode.put_property)] == u8(InlineHandler.property_write)
	if !define_fused && !put_fused { return }
	source := 'String((() => { var i = 1; var o = {a: i, b: i}; o.c = i; return o.a + o.b + o.c; })())'
	off := count_move_pairs(false, source)
	on := count_move_pairs(true, source)
	top := top_opcode_pairs(12).join(' ')
	if define_fused {
		assert off.define > 0, 'off define=${off.define} put=${off.put}'
		assert on.define == 0, 'on define=${on.define} put=${on.put} pairs: ${top}'
	}
	if put_fused {
		assert off.put > 0, 'off define=${off.define} put=${off.put}'
		assert on.put == 0, 'on define=${on.define} put=${on.put} pairs: ${top}'
	}
	// Restore the default for the rest of the suite.
	set_move_consumer_fusion_for_testing(true)
}
