// SPDX-License-Identifier: BSD-2-Clause
// The dispatch fusions skip instructions, so they must still charge the same
// execution budget. A loop is run under many budgets with fusion on and off:
// an off-by-one in charging would make one mode complete where the other
// exhausts the budget, or return a different value.
module libjs

fn fused_loop_outcome(fusion bool, budget u64) string {
	set_compare_branch_fusion_for_testing(fusion)
	set_increment_jump_fusion_for_testing(fusion)
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('var i = 0; var s = 0; while (i < 20) { i++; s += i } String(s)',
		vm.realm(), 'fusion-budget.js', unsafe { nil }) or { panic(err) }
	result := vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: budget }) or {
		return 'budget exhausted'
	}
	return result.as_string().str()
}

fn test_fusion_preserves_instruction_budget() {
	for budget in [u64(1), 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 0] {
		assert fused_loop_outcome(true, budget) == fused_loop_outcome(false, budget), 'budget ${budget}'
	}
	// Restore the defaults for the rest of the suite.
	set_compare_branch_fusion_for_testing(true)
	set_increment_jump_fusion_for_testing(true)
}
