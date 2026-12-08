module libjs

fn test_regex_vm_fuses_forward_capture_writes_and_retains_general_steps() {
	for unicode in [false,true] {
		program := &RegexProgram{unicode:unicode,capture_count:1,register_count:4,instructions:[
			RegexInstruction(RegexSave{reg:0}),RegexSave{reg:2},RegexClearRegister{reg:3},RegexSave{reg:1},RegexMatch{},
		]}
		mut scratch := RegexVmScratch.new()
		mut vm := RegexVm.new(program,RegexAsciiInput{},0,mut scratch)
		assert vm.run() == .match
		assert scratch.registers == [i32(0),0,0,-1]
		assert vm.steps == if unicode { u64(5) } else { u64(2) }
	}
}

fn test_regex_combined_decoder_preserves_lone_surrogates_and_pairs() {
	input := RegexInput(RegexUtf16Input{units:[u16(0xd800),0x61,0xdc00,0xd83d,0xde00,0xdbff]})
	for index,expected in [u32(0xd800),0x61,0xdc00,0x1f600,0xde00,0xdbff] {
		point,length := regex_code_point_and_len(true,input,uint(index))
		assert point == expected
		assert length == if index == 3 { uint(2) } else { uint(1) }
	}
}
