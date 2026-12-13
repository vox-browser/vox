module libjs

import os
import rand

const bulk_string_reads_source = 'function read(s) {
	var a = typeof s.charCodeAt, b = s.x, c = s.y, d = s.acc, e = s.slice(1), f = s.length, g = s[1];
	return [a, b, c, d, e, f, g].join("|");
}
var originalSlice = String.prototype.slice;
var out = [];
for (var round = 0; round < 8; round++) {
	out.push(read("abc"));
	if (round == 1) String.prototype.x = "proto-x";
	if (round == 2) Object.prototype.y = "object-y";
	if (round == 3) Object.defineProperty(String.prototype, "acc", { get: function() { return "getter:" + this.length; }, configurable: true });
	if (round == 4) String.prototype.slice = function() { return "patched"; };
	if (round == 5) { delete String.prototype.x; delete Object.prototype.y; delete String.prototype.acc; }
}
String.prototype.slice = originalSlice;
out.join(",")'

const bulk_string_reads_expected = '"function||||bc|3|b,function||||bc|3|b,function|proto-x|||bc|3|b,function|proto-x|object-y||bc|3|b,function|proto-x|object-y|getter:3|bc|3|b,function|proto-x|object-y|getter:3|patched|3|b,function||||patched|3|b,function||||patched|3|b"'

// Compiled bulk reads of a primitive string's String.prototype properties
// take the packed slot read and still follow later prototype changes.
fn test_bulk_string_receiver_reads_use_the_prototype_slot() {
	if !native_bulk_functions_enabled || !use_native_word_literals() || !use_native_primitive_ops() { return }
	native_bulk_functions_for_test = true
	defer { native_bulk_functions_for_test = false }
	directory := os.join_path(os.temp_dir(), 'vox-bulk-string-${rand.uuid_v4()}')
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	mut script := Script.parse(bulk_string_reads_source, vm.realm(), 'bulk-string-reads.js', unsafe { nil })!
	assert vm.run(mut script)!.str() == bulk_string_reads_expected
	mut tier := vm.native_tier or { panic('Missing native tier') }
	selected := tier.observed.filter(it.name.str() == 'read')
	assert selected.len == 1
	build := prepare_native_library(selected, directory, '/usr/bin/clang', true)!
	compiled := build.load(build.compile()!)!
	tier.handle = compiled.handle
	tier.profiling = false
	tier.set_native_entry(selected[0], compiled.entries[0])
	vm.use_native_code(true)!
	vm.diagnose_native_code(true)!
	// The script restores String.prototype.slice, so the run starts alike.
	result := vm.run(mut script)!.str()
	activity := vm.diagnose_native_code(false)!
	assert result == bulk_string_reads_expected, result
	if native_packed_string_reads && os.getenv('VOX_LIBJS_SHAPED_STRING_PROTOTYPE_READS') != '0' {
		assert activity.native_packed_named_hits > 0
	}
}
