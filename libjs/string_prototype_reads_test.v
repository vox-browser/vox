module libjs

import os

const string_prototype_reads_source = '
globalThis.readAll = function(rounds) {
	var s = "abc", out = [];
	for (var round = 0; round < rounds; round++) {
		out.push(s.length, s[1], s["2"], typeof s.charCodeAt, s.charCodeAt(0), s.x, s.y, s.acc, s.slice(1));
		if (round == 1) String.prototype.x = "proto-x";
		if (round == 2) Object.prototype.y = "object-y";
		if (round == 3) Object.defineProperty(String.prototype, "acc", { get: function() { return "getter:" + this.length; }, configurable: true });
		if (round == 4) String.prototype.slice = function() { return "patched-slice"; };
		if (round == 5) { delete String.prototype.x; delete Object.prototype.y; delete String.prototype.acc; }
	}
	return out.join("|");
};
'

fn string_prototype_reads_run(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'string-prototype-reads.js', unsafe { nil })!
	return vm.run(mut script)
}

fn string_prototype_reads_results(native bool) string {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	if native {
		vm.use_immutable_compiler_executables(true) or { panic(err) }
		vm.profile_native_code() or { panic(err) }
	}
	string_prototype_reads_run(mut vm, string_prototype_reads_source) or { panic(err) }
	if native {
		// Profile on a fresh realm state, then compile and run the same reads.
		string_prototype_reads_run(mut vm, 'readAll(1)') or { panic(err) }
		cache := os.join_path(os.temp_dir(), 'vox-string-prototype-reads-${os.getpid()}')
		os.rmdir_all(cache) or {}
		vm.compile_native_code(cache, '/usr/bin/clang', 1) or { panic(err) }
		vm.use_native_code(true) or { panic(err) }
	}
	return string_prototype_reads_run(mut vm, 'readAll(8)') or { panic(err) }.str()
}

// Method reads on primitive strings take String.prototype's hinted slot in
// interpreted and compiled code, and still observe properties added,
// replaced, deleted or turned into accessors after the site cached a slot.
fn test_string_prototype_reads_follow_prototype_changes() {
	expected := '"' + ['3|b|c|function|97||||bc', '3|b|c|function|97||||bc',
		'3|b|c|function|97|proto-x|||bc', '3|b|c|function|97|proto-x|object-y||bc',
		'3|b|c|function|97|proto-x|object-y|getter:3|bc',
		'3|b|c|function|97|proto-x|object-y|getter:3|patched-slice',
		'3|b|c|function|97||||patched-slice', '3|b|c|function|97||||patched-slice'].join('|') + '"'
	shaped_string_prototype_reads_for_test = 0
	interpreted := string_prototype_reads_results(false)
	assert interpreted == expected, interpreted
	if os.getenv('VOX_LIBJS_SHAPED_STRING_PROTOTYPE_READS') != '0' {
		assert shaped_string_prototype_reads_for_test > 10
	}
	$if macos {
		compiled := string_prototype_reads_results(true)
		assert compiled == interpreted, compiled
	}
}
