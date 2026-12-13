module libjs

import platform

fn test_short_string_cache_preserves_utf16_and_owns_input_bytes() {
	mut vm := VM.create()
	malformed := [u8(0xed), 0xa0, 0x80, 0xff].bytestr()
	for text in ['', 'a', 'comtr noshow', 'Привет', '😀', 'a\x00b', malformed, 'a'.repeat(64), 'a'.repeat(65)] {
		first := vm.create_string_from_str(text)
		second := vm.create_string_from_str(text)
		assert first.utf16 == utf16_string(text) && second.utf16 == first.utf16
	}
	mut bytes := 'mutable'.bytes()
	value := vm.create_string_from_str(bytes.bytestr())
	bytes[0] = `X`
	assert value.str() == 'mutable'
	assert vm.create_string_from_str('mutable').str() == 'mutable'
}

fn test_short_utf8_slots_preserve_colliding_keys_and_discard_roots_on_rollover() {
	if !use_short_utf8_slots { return }
	mut vm := VM.create()
	first := 'same-candidate-1000-tail'
	mask := short_utf8_slot_count - 1
	target := short_utf8_hash(first) & u64(mask)
	mut collisions := []string{}
	for number in 1001 .. 4000 {
		name := 'same-candidate-${number}-tail'
		if short_utf8_hash(name) & u64(mask) == target {
			collisions << name
			if collisions.len == 2 { break }
		}
	}
	assert collisions.len == 2
	second, third := collisions[0], collisions[1]
	one := vm.create_string_from_str(first)
	two := vm.create_string_from_str(second)
	assert two.str() == second
	assert voidptr(vm.create_string_from_str(first)) == voidptr(one)
	three := vm.create_string_from_str(third)
	assert three.str() == third
	mut roots := HeapRoots{}
	vm.gather_roots(mut roots)
	assert roots.contains(voidptr(one))
	assert roots.contains(voidptr(two))
	assert roots.contains(voidptr(three))
	assert voidptr(vm.create_string_from_str(second)) == voidptr(two)
	for index in 0 .. short_utf8_capacity {
		vm.create_string_from_str('cache rollover value ${index}')
	}
	roots = HeapRoots{}
	vm.gather_roots(mut roots)
	assert !roots.contains(voidptr(one))
	assert !roots.contains(voidptr(two))
	assert !roots.contains(voidptr(three))
	assert two.str() == second
	assert vm.create_string_from_str(second).str() == second
}

fn test_short_string_cache_bound_and_testing_control() {
	mut vm := VM.create()
	for index in 0 .. 1024 { vm.create_string_from_str('entry-${index}') }
	if use_short_utf8_slots {
		assert vm.short_utf8_cache.count <= short_utf8_capacity
	} else {
		assert vm.short_utf8_strings.len <= short_utf8_capacity
	}
	for enabled in [false, true] {
		set_short_string_cache_for_testing(enabled)
		diagnose_short_string_cache_for_testing(true)
		vm.create_string_from_str('repeat');vm.create_string_from_str('repeat')
		assert (diagnose_short_string_cache_for_testing(false) > 0) == enabled
	}
	set_short_string_cache_for_testing(true)
}

fn test_short_string_cache_values_are_reported_as_heap_roots() {
	mut vm := VM.create()
	cached := vm.create_string_from_str('retained cached text')
	mut roots := HeapRoots{}
	vm.gather_roots(mut roots)
	assert roots.contains(voidptr(cached))
}

fn test_fresh_utf8_strings_keep_one_decoded_buffer() {
	mut vm := VM.create()
	mut bytes := 'a'.repeat(512).bytes()
	text := unsafe { tos(&u8(bytes.data), bytes.len) }
	before := platform.thread_arena_usage().used
	for _ in 0 .. 256 {
		assert vm.create_string_from_str(text).length_in_utf16_code_units() == 512
	}
	$if prealloc {
		growth := platform.thread_arena_usage().used - before
		assert growth < 256 * 1536, 'Decoding retained ${growth} bytes'
	}
	value := vm.create_string_from_str(text)
	bytes[0] = `X`
	assert value.str() == 'a'.repeat(512)
	assert vm.create_string_from_str(text).str().starts_with('X')
}
