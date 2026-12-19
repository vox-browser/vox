// SPDX-License-Identifier: BSD-2-Clause
// Chained inline-handler dispatch runs several instructions in one outer
// iteration, so every chained instruction must still be charged exactly like
// the loop header charged it. A loop is run under many budgets with chaining
// and the dispatch fusions on and off: an off-by-one in charging would make one
// configuration complete where another exhausts the budget, change the result,
// or move the error to a different bytecode position (visible in the stack).
module libjs

fn chaining_outcome(chaining bool, fusion bool, budget u64) string {
	set_inline_handler_chaining_for_testing(chaining)
	set_compare_branch_fusion_for_testing(fusion)
	set_increment_jump_fusion_for_testing(fusion)
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('var i = 0; var s = 0; while (i < 20) { i++; s += i } String(s)',
		vm.realm(), 'chaining-budget.js', unsafe { nil }) or { panic(err) }
	result := vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: budget }) or {
		if is_throw_completion(err) {
			value := thrown_value(err)
			if value.is_object() {
				if data := value.as_object().slots.error_data {
					return 'throw ' + data.stack_string(false)
				}
			}
			return 'throw ' + value.str()
		}
		return 'error ' + err.msg()
	}
	return result.as_string().str()
}

fn test_chaining_preserves_instruction_budget() {
	for budget in [u64(1), 2, 3, 4, 5, 8, 16, 32, 64, 128, 256, 512, 1024, 0] {
		expected := chaining_outcome(false, false, budget)
		for chaining in [false, true] {
			for fusion in [false, true] {
				actual := chaining_outcome(chaining, fusion, budget)
				assert actual == expected, 'chaining ${chaining} fusion ${fusion} budget ${budget}: ${actual} != ${expected}'
			}
		}
	}
	// Restore the defaults for the rest of the suite.
	set_inline_handler_chaining_for_testing(true)
	set_compare_branch_fusion_for_testing(true)
	set_increment_jump_fusion_for_testing(true)
}

// The opcode-pair profile records one dispatch per outer iteration, so fewer
// recorded pairs means chained instructions stopped being dispatched
// separately. A workload that stays inline-handled for its whole run reports no
// pairs at all with chaining on.
fn recorded_opcode_pairs(chaining bool) u64 {
	set_inline_handler_chaining_for_testing(chaining)
	reset_opcode_pair_counts()
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('var s = 0; for (var i = 0; i < 10; i++) s += i; String(s)',
		vm.realm(), 'chaining-pairs.js', unsafe { nil }) or { panic(err) }
	vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 1_000_000 }) or { panic(err) }
	mut pairs := u64(0)
	for count in opcode_pair_counts {
		pairs += count
	}
	return pairs
}

fn test_chaining_merges_separately_dispatched_opcodes() {
	separate := recorded_opcode_pairs(false)
	chained := recorded_opcode_pairs(true)
	assert separate > 0
	assert chained < separate, 'chained ${chained} separate ${separate}'
	// Restore the default for the rest of the suite.
	set_inline_handler_chaining_for_testing(true)
}
