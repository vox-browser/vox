module libjs

fn regexp_at(mut vm VM, array &Object, index int) &RegExpObject {
	value := array.get(mut vm, PropertyName.from_str(index.str())) or { panic(err) }
	return value.as_object().regexp_object() or { panic('Missing RegExp ${index}') }
}

fn test_runtime_regexp_reuses_engine_with_independent_match_state() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('
		var source = "(a+)" + "([0-9]+)";
		var first = new RegExp(source, "gi"), second = new RegExp(source, "gi");
		var match = first.exec("xx AA73");
		if (first.lastIndex !== 7 || second.lastIndex !== 0 || match[1] !== "AA") {
			throw "Runtime RegExp objects must have independent match state";
		}
		if (second.exec("a8")[2] !== "8" || second.lastIndex !== 2 || first.lastIndex !== 7
			|| first.exec("xx AA73 A29")[2] !== "29") {
			throw "A shared engine must preserve each result and index";
		}
		if (first.source !== source || first.flags !== "gi" || new RegExp(source, "g").ignoreCase) {
			throw "Each object keeps its own source and flags";
		}
		var failures = 0;
		for (var i = 0; i < 2; i++) {
			try { new RegExp("(", "g"); } catch (error) { if (error instanceof SyntaxError) failures++; }
		}
		if (failures !== 2) throw "An invalid pattern must throw every time";
		[first, second, new RegExp(source, "g"), new RegExp(source + "x", "gi")];
	', vm.realm(), 'regexp-engine-cache.js', unsafe { nil })!
	result := vm.run_with_limits(mut script, ExecutionLimits{max_instructions: 100_000})!
	array := result.as_object()
	first := regexp_at(mut vm, array, 0)
	second := regexp_at(mut vm, array, 1)
	other_flags := regexp_at(mut vm, array, 2)
	other_source := regexp_at(mut vm, array, 3)
	assert voidptr(first.engine) == voidptr(second.engine)
	assert voidptr(first.engine) != voidptr(other_flags.engine)
	assert voidptr(first.engine) != voidptr(other_source.engine)
}

fn test_regexp_engine_cache_replaces_colliding_slot() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	first := vm.cached_regexp_engine(utf16_string('a+'), utf16_string('g'))!
	assert voidptr(vm.cached_regexp_engine(utf16_string('a+'), utf16_string('g'))!) == voidptr(first)
	// Overwrite the slot with an entry for another pattern, as a collision would.
	slot := int(regexp_engine_cache_hash(utf16_string('a+'), utf16_string('g')) % u64(regexp_engine_cache_slots))
	other := vm.cached_regexp_engine(utf16_string('b+'), utf16_string(''))!
	vm.regexp_engine_cache[slot] = RegexEngineCacheEntry{
		hash: vm.regexp_engine_cache[slot].hash
		pattern: utf16_string('b+')
		flags: utf16_string('')
		engine: other
	}
	again := vm.cached_regexp_engine(utf16_string('a+'), utf16_string('g'))!
	assert voidptr(again) != voidptr(other)
	assert again.flags.global
}
