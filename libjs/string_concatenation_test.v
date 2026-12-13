module libjs

import os
import platform
import rand

$if gcboehm ? {
	fn C.GC_gcollect()
}

fn concatenation_eval(source string) !string {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source, vm.realm(), 'string-concatenation.js', unsafe { nil })!
	value := vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 500000 })!
	assert value.is_string(), source
	return value.as_string().str()
}

// The + operator's string branch: empty sides, short (cached) and long
// results, non-ASCII code units, lone surrogates and converted operands.
fn test_string_concatenation_keeps_values() {
	for source, expected in {
		'var a="",b="xyz";[a+b,b+a,a+a,"x"+"",""+1].join("|")':                               'xyz|xyz||x|1'
		'var s="";for(var i=0;i<40;i++)s=s+(i%10);s.length+":"+s.slice(28)':                   '40:890123456789'
		'var s="ab";var t=s+"cdefg";var u=t+"h";[t,u,t.length,u.length,t===s+"cdefg"].join()': 'abcdefg,abcdefgh,7,8,true'
		'var s="é"+"😀"+"x";[s.length,s.charCodeAt(0),s.codePointAt(1),s[3]].join()':          '4,233,128512,x'
		'var s="\\ud800"+"\\udc00";[s.length,s.codePointAt(0)].join()':                         '2,65536'
		'var o={toString(){return "o"}};[o+"k","k"+o,1+"2",null+"",[1,2]+"",true+"!"].join()':  'ok,ko,12,null,1,2,true!'
		'var big="";for(var j=0;j<300;j++)big=big+"<li>"+j+"</li>";big.length+":"+big.slice(-12)': '3490:<li>299</li>'
	} {
		assert concatenation_eval(source)! == expected, source
	}
}

// Short ASCII results still come from the string cache.
fn test_short_concatenations_share_cached_strings() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	a := vm.create_string(utf16_string('ab'))
	b := vm.create_string(utf16_string('cd'))
	first := vm.concatenate_strings(a, b)
	second := vm.concatenate_strings(a, b)
	assert first.utf16.str() == 'abcd' && voidptr(first) == voidptr(second)
	long := vm.concatenate_strings(vm.create_string(utf16_string('abcdef')), b)
	assert long.utf16.str() == 'abcdefcd' && long.utf16.as_slice().cap == long.utf16.len()
	empty := vm.create_string(Utf16String.new())
	assert voidptr(vm.concatenate_strings(long, empty)) == voidptr(long)
	assert voidptr(vm.concatenate_strings(empty, long)) == voidptr(long)
}

fn test_string_add_keeps_object_coercion_order_and_throws_on_symbols() {
	assert concatenation_eval('
		let order = "";
		let left = { [Symbol.toPrimitive](hint) { order += "L:" + hint; return "x" } };
		let right = { [Symbol.toPrimitive](hint) { order += "R:" + hint; return 1 } };
		let result = left + right;
		let stringLeft = "a" + right;
		let stringRight = left + "b";
		try { result += Symbol("x") } catch (error) { order += ":" + error.name }
		try { Symbol("x") + result } catch (error) { order += ":" + error.name }
		[result, stringLeft, stringRight, order].join("/")
	')! == 'x1/a1/xb/L:defaultR:defaultR:defaultL:default:TypeError:TypeError'
}

@[heap]
struct ConcatenatedStringSpan {
	text Utf16String
}

@[noinline]
fn keep_only_concatenated_utf16_span(mut vm VM) &ConcatenatedStringSpan {
	left := vm.create_string(Utf16String.from_slice([u16(0x61), 0, 0xd800, 0x62]))
	right := vm.create_string(Utf16String.from_slice([u16(0x63), 0xdc00, 0, 0x64]))
	entered := platform.js_heap_enter()
	result := vm.concatenate_strings(left, right)
	platform.js_heap_leave(entered)
	text := result.utf16_string()
	assert uint(text.units) - uint(result) == sizeof(PrimitiveString)
	assert result.value_tag == .string && text.storage_ == unsafe { nil }
	return &ConcatenatedStringSpan{text: text}
}

fn test_long_concatenation_can_outlive_its_primitive_string_reference() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	span := keep_only_concatenated_utf16_span(mut vm)
	$if gcboehm ? { C.GC_gcollect() }
	$if vox_js_heap ? { platform.js_heap_collect() }
	assert span.text.code_units() == [u16(0x61), 0, 0xd800, 0x62, 0x63, 0xdc00, 0, 0x64]
}

fn test_concatenation_preserves_unchecked_byte_projection_only_for_concat_identity() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	text := &PrimitiveString{utf16: utf16_string_from_ascii_without_validation([u8(0xfe), 0, 1, 2, 3, 4, 5, 6])}
	empty := vm.empty_string()
	assert voidptr(concatenate_primitive_strings(mut vm, empty, text)) == voidptr(text)
	assert voidptr(concatenate_primitive_strings(mut vm, text, empty)) == voidptr(text)
	for flat in [vm.concatenate_strings(text, empty), vm.concatenate_strings(empty, text)] {
		assert flat.utf16.storage_ == unsafe { nil }
		assert flat.utf16.code_units() == text.utf16.code_units()
	}
}

fn test_append_storage_preserves_older_prefixes_when_forking_and_growing() {
	mut vm := VM.create()
	left := vm.create_string(utf16_string('x'.repeat(string_append_min_length)))
	letter := vm.create_single_code_unit_string(u16(`a`))
	first := vm.concatenate_strings(left, letter)
	lone := vm.create_single_code_unit_string(0xd800)
	mut latest := vm.concatenate_strings(first, lone)
	second := latest
	assert voidptr(first.utf16.units) == voidptr(second.utf16.units)
	assert first.utf16.has_ascii_storage() && !second.utf16.has_ascii_storage()
	assert first.length_in_utf16_code_units() == string_append_min_length + 1
	assert first.utf16.as_slice().cap == first.utf16.len()
	assert second.utf16.as_slice().last() == u16(0xd800)
	assert second.utf16.clone().storage_ == unsafe { nil }
	assert second.utf16.clone() == second.utf16
	assert voidptr(vm.concatenate_strings(second, vm.empty_string())) == voidptr(second)

	fork := vm.concatenate_strings(first, letter)
	assert voidptr(fork.utf16.units) != voidptr(first.utf16.units)
	assert fork.utf16.str() == left.utf16.str() + 'aa'
	assert first.utf16.str() == left.utf16.str() + 'a'
	for _ in 0 .. 400 { latest = vm.concatenate_strings(latest, letter) }
	assert voidptr(latest.utf16.units) != voidptr(second.utf16.units)
	assert latest.utf16.as_slice()[..second.utf16.len()] == second.utf16.as_slice()
	assert latest.utf16.as_slice()[second.utf16.len()..] == []u16{len: 400, init: u16(`a`)}
	assert second.utf16.as_slice().last() == u16(0xd800)
}

fn test_short_string_tails_preserve_older_prefixes_and_utf16_units() {
	assert sizeof(PrimitiveString) == sizeof(Utf16String) + sizeof(voidptr)
	mut vm := VM.create()
	prefix := utf16_string('x'.repeat(string_append_min_length))
	units := [u16(0xd800), 0, u16(`Z`)]
	suffix := vm.create_string(Utf16String.from_slice(units))
	first := vm.concatenate_strings(vm.create_string(prefix), suffix)
	second := vm.concatenate_strings(first, suffix)
	mut latest := vm.concatenate_strings(second, suffix)
	assert first.utf16.storage_ == unsafe { nil }
	assert (voidptr(latest.utf16.units) == voidptr(second.utf16.units)) == append_short_string_tails
	assert first.utf16.as_slice()[prefix.len()..] == units
	assert second.utf16.as_slice()[prefix.len()..] == [u16(0xd800), 0, u16(`Z`), 0xd800, 0, u16(`Z`)]
	other := vm.concatenate_strings(first, vm.create_string(utf16_string('other')))
	assert voidptr(other.utf16.units) != voidptr(first.utf16.units)
	assert other.utf16.storage_ == unsafe { nil }
	assert other.utf16.as_slice()[first.utf16.len()..] == utf16('other')
	if append_short_string_tails {
		letter := vm.create_single_code_unit_string(u16(`a`))
		mut near_capacity := latest
		for near_capacity.utf16.len() + 1 < near_capacity.utf16.storage_.append_capacity {
			near_capacity = vm.concatenate_strings(near_capacity, letter)
		}
		latest = vm.concatenate_strings(near_capacity, letter)
		assert voidptr(latest.utf16.units) == voidptr(near_capacity.utf16.units)
		overflowing_fork := vm.concatenate_strings(near_capacity, suffix)
		assert overflowing_fork.utf16.storage_ == unsafe { nil }
		assert overflowing_fork.utf16.as_slice()[near_capacity.utf16.len()..] == units
	}
	for _ in 0 .. 130 { latest = vm.concatenate_strings(latest, suffix) }
	assert voidptr(latest.utf16.units) != voidptr(second.utf16.units)
	assert latest.utf16.as_slice()[..second.utf16.len()] == second.utf16.as_slice()
	assert latest.utf16.as_slice()[latest.utf16.len() - units.len..] == units
}

@[noinline]
fn keep_only_appended_utf16_span(mut vm VM) &ConcatenatedStringSpan {
	entered := platform.js_heap_enter()
	mut result := vm.create_string(utf16_string('x'.repeat(string_append_min_length)))
	letter := vm.create_single_code_unit_string(0xd800)
	for _ in 0 .. 140 { result = vm.concatenate_strings(result, letter) }
	text := result.utf16_string()
	platform.js_heap_leave(entered)
	return &ConcatenatedStringSpan{text: text}
}

fn test_append_storage_outlives_its_primitive_string() {
	mut vm := VM.create()
	span := keep_only_appended_utf16_span(mut vm)
	$if gcboehm ? { C.GC_gcollect() }
	$if vox_js_heap ? { platform.js_heap_collect() }
	assert span.text.as_slice()[..string_append_min_length] == []u16{len: string_append_min_length, init: u16(`x`)}
	assert span.text.as_slice()[string_append_min_length..] == []u16{len: 140, init: u16(0xd800)}
}

fn test_compiled_string_append_retains_saved_prefixes_and_utf16() {
	directory := os.join_path(os.vtmp_dir(), 'vox-string-append-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	source := 'function decode() {
		let text = "", fork = "";
		for (let i = 0; i < 410; ++i) {
			if (i === 173) fork = text;
			text += String.fromCharCode(i % 2 ? 0xd800 : i);
		}
		let chunks = "", saved = "";
		for (let i = 0; i < 215; ++i) {
			if (i === 81) saved = chunks;
			chunks += String.fromCharCode(0xd800, i);
		}
		return [text.length, fork.length, fork.charCodeAt(172), text.charCodeAt(409),
			(fork + "Z").charCodeAt(173), text.charCodeAt(173), (text + "") === text,
			chunks.length, saved.length, saved.charCodeAt(160), saved.charCodeAt(161),
			(saved + "ok").charCodeAt(162), chunks.charCodeAt(162)].join("/");
	} decode();'
	for visit in 0 .. 2 {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		compiler := if visit == 0 { '/usr/bin/clang' } else { '/usr/bin/false' }
		vm.enable_native_code_cache(directory, compiler)!
		vm.diagnose_native_code(true)!
		mut script := Script.parse(source, vm.realm(), 'string-append.js', unsafe { nil })!
		value := vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 100000 })!
		assert value.as_string().str() == '410/173/172/55296/90/55296/true/430/162/55296/80/111/55296'
		activity := vm.diagnose_native_code(false)!
		stats := vm.flush_native_code_cache()!
		if visit == 0 {
			assert stats.compiler_invocations == 1
		} else {
			assert stats.cache_hits >= 2 && stats.compiler_invocations == 0
			assert activity.entries >= 2 && activity.fast_steps > 0
			assert (activity.primitive_string_additions >= 410) == direct_string_add
			assert (activity.reused_short_string_appends > 0) == append_short_string_tails
		}
		vm.close_native_code()!
	}
}
