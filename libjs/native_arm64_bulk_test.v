// SPDX-License-Identifier: BSD-2-Clause
module libjs

import dl
import os
import rand
import strings

fn test_arm64_bulk_object_preserves_arguments_guards_resume_and_fallback() {
	$if macos && arm64 {
		tmp := os.getenv_opt('TMPDIR') or { os.temp_dir() }
		directory := os.join_path(tmp, 'vox arm64 bulk ' + rand.uuid_v4())
		job := os.join_path(directory, 'job')
		os.mkdir_all(job)!
		defer { os.rmdir_all(directory) or {} }
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.use_immutable_compiler_executables(true)!
		vm.profile_native_code()!
		defer { vm.close_native_code() or {} }
		mut script := Script.parse('function small(a) { return a; }
		function read(o, a, b, c, d, e, f, g, h) {
		  try {
		    if (typeof o !== "object") throw 88;
		    return small(a) + b + c + d + e + f + g + h + o.length + o[0] + o.x;
		  }
		  catch (reason) { return reason; }
		}
		function* sequence(o) { var x = o[0] + 2; yield x; return x + 1; }
		var array = [2]; array.x = 3;
		var iterator = sequence(array);
		[read(array,1,2,3,4,5,6,7,8),read({get length(){throw 77}},1,2,3,4,5,6,7,8),
		 read(new Proxy(small, {}),1,2,3,4,5,6,7,8),
		 iterator.next().value,iterator.next().value].join(":");', vm.realm(), 'arm64-bulk.js', unsafe { nil })!
		expected := vm.run(mut script)!.as_string().str()
		if expected != '42:77:88:4:5' { panic('Unexpected interpreter result: ${expected}') }
		mut tier := vm.native_tier or { panic('missing native tier') }
		selected := tier.observed
		if !selected.any(it.instructions.len < native_bulk_function_minimum) {
			panic('Expected a short body in the assembly batch')
		}
		mut preamble := strings.new_builder(16384)
		write_native_preamble(mut preamble, true, true)
		mut tables := NativeBulkTables{binary: true}
		entries, fast_count := native_arm64_operand_tables(selected, mut tables)!
		mut copied := NativeBulkTables{binary: true}
		mut copied_fast_count := 0
		for index, executable in selected {
			mut steps := [][6]u32{len: executable.instructions.len}
			plan := lower_native_bulk_function(executable, mut steps, false)!
			mut direct_steps := [][6]u32{len: executable.instructions.len}
			direct := lower_native_bulk_function(executable, mut direct_steps, true)!
			assert direct.steps == plan.steps && direct.properties == plan.properties
			assert direct.fast_count == plan.fast_count
			entry := entries[index]
			assert entry.length == u32(plan.steps.len) && entry.steps_offset == copied.data.len
			copied.append_words(&plan.steps[0][0], plan.steps.len, 6, false)
			if plan.properties.len > 0 {
				assert entry.property_offset == copied.data.len
				copied.append_words(&plan.properties[0][0], plan.properties.len, native_property_plan_words, false)
			} else {
				assert entry.property_offset == -1
			}
			copied_fast_count += plan.fast_count
		}
		assert tables.data == copied.data && tables.offsets == copied.offsets
		assert fast_count == copied_fast_count
		c_source, assembly := native_arm64_bulk_text(entries, tables.data.len, preamble.str())
		if fast_count == 0 { panic('Expected directly lowered instructions') }
		table_file := os.join_path(job, native_table_file)
		assembly_file := os.join_path(job, 'code.s')
		object_file := os.join_path(job, 'code.o')
		os.write_file_array(table_file, tables.data)!
		os.write_file_array(object_file, native_arm64_bulk_object(entries, tables.data)!)!
		os.write_file(assembly_file, assembly + tables.assembly_storage_source(table_file))!
		os.write_file(os.join_path(job, 'code.c'), c_source + tables.storage_source(table_file))!
		runner_source := os.join_path(directory, 'runner.c')
		runner := os.join_path(directory, write_native_bulk_runner_source(runner_source)!)
		run_native_compiler(['/usr/bin/clang', '-O2', '-std=c11', '-fno-strict-aliasing', '-c',
			runner_source, '-o', runner])!
		build := NativeLibraryBuild{
			compiler: '/usr/bin/clang'
			job: job
			stats: NativeCodeStats{compiled_executables: selected.len, library: os.join_path(directory, 'object.dylib')}
			optimization: .fast_isel
			runner_object: runner
			assembly: true
			object_file: true
		}
		if !build.link_native_object(build.stats.library) { panic('Failed to link the emitted native object') }
		compiled := build.load(0)!
		tier.handle = compiled.handle
		tier.profiling = false
		for index, executable in selected { tier.set_native_entry(executable, compiled.entries[index]) }
		mut results := [][]string{}
		for enabled in [false, true] {
			vm.use_native_code(enabled)!
			vm.diagnose_native_code(true)!
			actual := vm.run(mut script)!.as_string().str()
			if actual != expected { panic('Unexpected result with native=${enabled}: ${actual}') }
			mut bounded := []string{}
			for limit in 1 .. 245 {
				if value := vm.run_with_limits(mut script, ExecutionLimits{max_instructions: u64(limit)}) {
					bounded << value.str()
				} else {
					if !is_throw_completion(err) { panic(err) }
					bounded << (thrown_value(err).as_object().error_message() or { '' })
				}
			}
			results << bounded
			activity := vm.diagnose_native_code(false)!
			if (activity.fast_steps > 20 && activity.specialized_property_steps > 0) != enabled {
				panic('Unexpected native activity with native=${enabled}')
			}
			assert activity.generic_fallbacks.any(it.opcode == 'typeof_op') == (enabled && !native_object_typeof)
		}
		if results[0] != results[1] { panic('The native object and interpreter produced different bounded results') }
		os.write_file(object_file, 'invalid object')!
		assembly_fallback := NativeLibraryBuild{...build, stats: NativeCodeStats{...build.stats,
			library: os.join_path(directory, 'assembly.dylib')}}
		if assembly_fallback.link_native_object(assembly_fallback.stats.library) {
			panic('The linker accepted an invalid object')
		}
		if !assembly_fallback.compile_as_assembly(assembly_fallback.stats.library) {
			panic('Failed to assemble the fallback')
		}
		assembled := assembly_fallback.load(0)!
		for index, executable in selected { tier.set_native_entry(executable, assembled.entries[index]) }
		dl.close(tier.handle)
		tier.handle = assembled.handle
		if vm.run(mut script)!.as_string().str() != expected { panic('Unexpected result from the assembly fallback') }
		os.write_file(assembly_file, 'invalid assembly')!
		fallback := NativeLibraryBuild{...build, stats: NativeCodeStats{...build.stats,
			library: os.join_path(directory, 'fallback.dylib')}}
		loaded := fallback.load(fallback.compile()!)!
		for index, executable in selected { tier.set_native_entry(executable, loaded.entries[index]) }
		dl.close(tier.handle)
		tier.handle = loaded.handle
		if vm.run(mut script)!.as_string().str() != expected { panic('Unexpected result from the C fallback') }

		// A mapping failure can construct the object from the saved operands.
		os.mkdir_all(job)!
		mapping_fallback := NativeLibraryBuild{
			...build
			arm64_runner: runner
			arm64_image: encode_native_arm64_image(entries, tables.data)!
			arm64_preamble: preamble.str()
			object_file: false
			assembly: false
			stats: NativeCodeStats{...build.stats, library: os.join_path(directory, 'mapping-fallback.dylib')}
		}
		assert os.ls(job)!.len == 0
		linked := mapping_fallback.compile_prepared()!
		defer { linked.close() }
		assert linked.mapping == unsafe { nil }
		for index, executable in selected { tier.set_native_entry(executable, linked.entries[index]) }
		assert vm.run(mut script)!.as_string().str() == expected
	}
}

fn test_native_bulk_opcode_table_matches_primitive_lists() {
	for index in 0 .. opcode_count {
		op := unsafe { OpCode(index) }
		assert native_bulk_primitive_kind(op, true) == native_bulk_primitive_kind(op, false)
	}
}

fn test_native_bulk_step_output_overwrites_each_word_and_preserves_errors() {
	executable := &Executable{registers_and_locals_count: 8}
	reg := Operand.register(1)
	for instruction in [Instruction{op: .nop}, Instruction{op: .get_argument, dst: reg, identifier: 5},
		Instruction{op: .add, dst: reg, lhs: reg, rhs: reg}, Instruction{op: .jump_if_true, lhs: reg, target: 7},
		Instruction{op: .jump_if_false, lhs: reg, target: 1}, Instruction{op: .not_op, lhs: reg, dst: reg}] {
		for branches in [false, true] {
			mut row := [u32(99), 99, 99, 99, 99, 99]!
			write_native_bulk_step_record(&instruction, executable, 0, branches, mut row)!
			assert row == native_bulk_step_record(instruction, executable, 0, branches)!
			if instruction.op == .nop || (!branches && instruction.op in [.jump_if_true, .jump_if_false, .not_op]) {
				assert row == [6]u32{}
			}
		}
	}
	mut row := [6]u32{}
	malformed := Instruction{op: .add, dst: Operand.register(8), lhs: reg, rhs: reg}
	if _ := write_native_bulk_step_record(&malformed, executable, 0, true, mut row) {
		assert false, 'Expected the invalid destination to reject lowering'
	}
}

fn test_arm64_operand_tables_leave_previous_rows_intact_on_a_lowering_error() {
	mut tables := NativeBulkTables{binary: true, data: [u8(1), 2, 3, 4], offsets: [0]}
	malformed := &Executable{
		instructions: [Instruction{op: .jump, target: 1}]
		bytecode_length: 1
	}
	if _, _ := native_arm64_operand_tables([malformed], mut tables) {
		assert false, 'Expected an out-of-range jump to reject native lowering'
	}
	assert tables.data == [u8(1), 2, 3, 4] && tables.offsets == [0]

	valid := &Executable{
		instructions: [Instruction{op: .nop}, Instruction{op: .jump, target: 0}]
		bytecode_length: 2
	}
	entries, fast_count := native_arm64_operand_tables([valid, valid], mut tables)!
	assert fast_count == 4 && entries.len == 2
	assert entries[0].steps_offset == 4 && entries[1].steps_offset == 4 + 2 * native_arm64_step_row_size
	assert entries[0].property_offset == -1 && entries[1].property_offset == -1
	assert tables.offsets == [0, entries[0].steps_offset, entries[1].steps_offset]
	assert tables.data.len == 4 + 4 * native_arm64_step_row_size
	assert tables.data[..4] == [u8(1), 2, 3, 4]
	assert tables.data[entries[0].steps_offset .. entries[1].steps_offset] == tables.data[entries[1].steps_offset..]
}
