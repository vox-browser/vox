module libjs

fn test_regex_vm_can_complete_past_the_previous_ten_million_step_limit() {
	mut program := RegexProgram{instructions: [RegexInstruction(RegexMatch{})]}
	mut scratch := RegexVmScratch.new()
	mut vm := RegexVm.new(&program, RegexAsciiInput{}, 0, mut scratch)
	vm.steps = 10_000_000
	assert vm.run() == .match
}

fn test_regex_vm_still_stops_at_the_raised_match_limit() {
	mut program := RegexProgram{instructions: [RegexInstruction(RegexJump{target:0})]}
	mut scratch := RegexVmScratch.new()
	mut vm := RegexVm.new(&program, RegexAsciiInput{}, 0, mut scratch)
	vm.steps = 99_999_998
	assert vm.run() == .limit_exceeded
	assert vm.steps == 100_000_000
}
