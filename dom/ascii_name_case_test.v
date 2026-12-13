module dom

fn test_ascii_name_folding_borrows_lowercase_and_preserves_non_ascii() {
	lower := 'data-name-café'
	assert to_ascii_lowercase(lower).str == lower.str
	assert to_ascii_lowercase('DATA-CafÉ') == 'data-cafÉ'
	assert to_ascii_lowercase('ÉK') == 'ÉK'
	assert to_ascii_lowercase('') == ''
	name := QualifiedName.new('DATA-CafÉ', none, none)
	assert name.local_name == 'DATA-CafÉ'
	assert name.lowercased_local_name == 'data-cafÉ'
}

fn test_qualified_name_hash_keeps_existing_utf8_byte_hash() {
	assert qualified_name_hash_string('') == u64(1469598103934665603)
	assert qualified_name_hash_string('hello') == u64(25347132070217633)
	assert qualified_name_hash_string('é') == u64(11062259058118930795)
}

fn test_tag_history_reuses_ascii_name_and_keeps_unicode_folding() {
	lower := 'custom-element'
	assert tag_history_key(lower).str == lower.str
	assert tag_history_key('CUSTOM-ELEMENT') == lower
	assert tag_history_key('ÉLÈVE') == 'élève'
	$if prealloc {
		mut document := Document.create(url_about_blank())
		document.enable_native_storage()
		defer { document.finalize(); document.release_native_storage() }
		mut scope := document.enter_native_storage()
		defer { scope.finish() }
		document.note_element_attribute_name(lower, 'data-flag')
		owner := document.native_storage()
		before := owner.arena.usage().used
		for _ in 0 .. 512 {
			document.note_element_attribute_name(lower, 'DATA-FLAG')
		}
		after := owner.arena.usage().used
		if retain_repeated_tag_history_updates {
			assert after >= before + 512 * lower.len
		} else {
			assert after == before
		}
		assert document.may_have_tag_attribute(lower, 'data-flag')
	}
}
