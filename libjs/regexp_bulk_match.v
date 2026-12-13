module libjs

import platform

fn regexp_can_bulk_match(mut vm VM,object &Object) bool {
	$if test { if regexp_profile_enabled || builtin_profile_enabled { return false } }
	regex := object.regexp_object() or { return false }
	if !regex.flags.has(.global) || regex.flags.has(.sticky) || regex.flags.has(.unicode) || regex.flags.has(.unicode_sets) { return false }
	prototype := vm.realm().regexp_prototype or { return false }
	actual_prototype := object.prototype or { return false }
	if actual_prototype != prototype { return false }
	last_index := object.internal_get_own_property(regexp_last_index_key) or { return false }
	if !last_index.is_data_descriptor() || !(last_index.writable or { false }) { return false }
	for name in ['exec','flags','hasIndices','global','ignoreCase','multiline','dotAll','unicode','unicodeSets','sticky'] {
		key := PropertyName.from_str(name)
		if object.has_own_property(key) { return false }
		descriptor := prototype.internal_get_own_property(key) or { return false }
		value := if name == 'exec' { descriptor.value or { return false } } else { descriptor.getter or { return false } }
		if !value.is_function() { return false }
		function := value.as_function()
		if function !is NativeFunction { return false }
		if function.realm_ != vm.realm() { return false }
		if name == 'exec' { if !function.intrinsic_regexp_exec { return false }; continue }
		if name == 'flags' { if !function.intrinsic_regexp_flags { return false }; continue }
		expected := match name {
			'hasIndices' { RegExpFlags.has_indices } 'global' { RegExpFlags.global }
			'ignoreCase' { RegExpFlags.ignore_case } 'multiline' { RegExpFlags.multiline }
			'dotAll' { RegExpFlags.dot_all } 'unicode' { RegExpFlags.unicode }
			'unicodeSets' { RegExpFlags.unicode_sets } else { RegExpFlags.sticky }
		}
		actual_flag := function.intrinsic_regexp_flag or { return false }
		if actual_flag != expected { return false }
	}
	return true
}

fn (regex &RegExpObject) find_all_matches(mut vm VM,text &PrimitiveString) ?[]RegexMatchPair {
	persistent := platform.enter_persistent_if(platform.transient_arena_entered())
	defer { platform.leave_persistent(persistent) }
	if vm.regexp_match_scratch == unsafe { nil } { vm.regexp_match_scratch = RegexVmScratch.new() }
	mut scratch := vm.regexp_match_scratch
	return regex.compiled().find_all_pairs_with_scratch(RegexUtf16Input{units:text.utf16.as_slice()},0,mut scratch)
}
