module libjs

fn atomic_class_execute(pattern string, text string, flags RegexAstFlags) (RegexVmResult, []i32) {
	mut engine := RegexEngine.compile(pattern.runes(), flags) or { panic(err) }
	mut output := []i32{len: int(engine.program.capture_count + 1) * 2, init: -1}
	result := engine.exec(RegexUtf16Input{units: utf16(text)}, 0, mut output)
	return result, output
}

fn test_overlapping_unicode_set_classes_do_not_exhaust_backtracking() {
	flags := RegexAstFlags{unicode_sets:true}
	result, capture := atomic_class_execute(r'^([[^a][^b]])*$', 'x'.repeat(40) + 'a', flags)
	assert result == .match && capture == [i32(0),41,40,41]
	with_suffix, suffix_capture := atomic_class_execute(r'([[^a][^b]])*[c]*z', 'x'.repeat(40) + 'z', flags)
	assert with_suffix == .match && suffix_capture == [i32(0),41,39,40]
	failed, _ := atomic_class_execute(r'([[^a-b][^a-b]])*(?<=\n)', 'x'.repeat(40), flags)
	assert failed == .no_match
	digits, _ := atomic_class_execute(r'^[\q{1|2}\d]*$', '1'.repeat(40) + '!', flags)
	assert digits == .no_match
}

fn test_atomic_unicode_set_classes_preserve_lengths_directions_and_case_folding() {
	backwards, capture := atomic_class_execute(r'(?<=^[[^a][^b]]+)z', 'xyz', RegexAstFlags{unicode_sets:true})
	assert backwards == .match && capture == [i32(2),3]
	lengths, lengths_capture := atomic_class_execute(r'[\q{abc|ab|a}]+d', 'abcabcd', RegexAstFlags{unicode_sets:true})
	assert lengths == .match && lengths_capture == [i32(0),7]
	caseless, _ := atomic_class_execute(r'^[\q{ab|AB}[c-d]]+$', 'aBcD', RegexAstFlags{unicode_sets:true,ignore_case:true})
	assert caseless == .match
	intersect, _ := atomic_class_execute(r'^[[\q{1|2}\d]&&[0-9]]*$', '1'.repeat(40) + '!', RegexAstFlags{unicode_sets:true})
	assert intersect == .no_match
}
