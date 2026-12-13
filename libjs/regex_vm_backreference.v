module libjs

// LibRegex/Rust/src/vm.rs::match_backref. Register lookup uses optional reads;
// any missing/unmatched capture succeeds without consuming input.
pub fn (mut vm RegexVm) match_backref(index u32) bool {
	start_index := uint(index) * 2
	end_index := start_index + 1
	start := if start_index < uint(vm.scratch.registers.len) {
		vm.scratch.registers[int(start_index)]
	} else {
		i32(-1)
	}
	end := if end_index < uint(vm.scratch.registers.len) {
		vm.scratch.registers[int(end_index)]
	} else {
		i32(-1)
	}
	if start < 0 || end < 0 { return true }
	cap_start := uint(start)
	cap_end := uint(end)
	if vm.program.unicode { return vm.match_backref_unicode(cap_start, cap_end) }
	length := cap_end - cap_start
	if vm.backward {
		if vm.pos < length { return false }
		if vm.modifiers.ignore_case {
			for offset := uint(0); offset < length; offset++ {
				if !regex_case_fold_eq(u32(vm.input_code_unit(cap_start + offset)), u32(vm.input_code_unit(
					vm.pos - length + offset)), false) {
					return false
				}
			}
		} else if !vm.input.ranges_equal(cap_start, vm.pos - length, length) {
			return false
		}
		vm.pos -= length
	} else {
		if vm.pos + length > vm.input_len() { return false }
		if vm.modifiers.ignore_case {
			for offset := uint(0); offset < length; offset++ {
				if !regex_case_fold_eq(u32(vm.input_code_unit(cap_start + offset)), u32(vm.input_code_unit(
					vm.pos + offset)), false) {
					return false
				}
			}
		} else if !vm.input.ranges_equal(cap_start, vm.pos, length) {
			return false
		}
		vm.pos += length
	}
	return true
}

// Compare code points. A backwards reference first walks back by the capture's
// code-point count, then compares forwards using the same decoder on each side.
pub fn (mut vm RegexVm) match_backref_unicode(cap_start uint,cap_end uint) bool {
	mut match_start := vm.pos
	match_limit := if vm.backward { vm.pos } else { vm.input_len() }
	if vm.backward {
		mut capture_length := u32(0)
		for position := cap_start; position < cap_end; capture_length++ { position += regex_code_point_len(true,vm.input,position) }
		match_start = vm.retreat_n_chars(vm.pos,capture_length) or { return false }
	}
	mut captured_position := cap_start
	mut input_position := match_start
	for captured_position < cap_end {
		if input_position >= match_limit { return false }
		captured,captured_length := regex_code_point_and_len(true,vm.input,captured_position)
		current,current_length := regex_code_point_and_len(true,vm.input,input_position)
		equal := if vm.modifiers.ignore_case { regex_case_fold_eq(captured,current,true) } else { captured == current }
		if !equal { return false }
		captured_position += captured_length
		input_position += current_length
	}
	vm.pos = if vm.backward { match_start } else { input_position }
	return true
}

pub fn (mut vm RegexVm) match_backref_named(name string) bool {
	mut captured_index := ?u32(none)
	mut any_group_exists := false
	for group in vm.program.named_groups {
		if group.name == name {
			any_group_exists = true
			start_index := uint(group.index) * 2
			end_index := start_index + 1
			start := if start_index < uint(vm.scratch.registers.len) {
				vm.scratch.registers[int(start_index)]
			} else {
				i32(-1)
			}
			end := if end_index < uint(vm.scratch.registers.len) {
				vm.scratch.registers[int(end_index)]
			} else {
				i32(-1)
			}
			if start >= 0 && end >= 0 {
				captured_index = group.index
				break
			}
		}
	}
	if !any_group_exists { return true }
	if index := captured_index { return vm.match_backref(index) }
	return true
}
