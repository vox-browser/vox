module unicodesearch

fn units(text string) []u16 {
	mut result := []u16{}
	for c in text.runes() {
		if c <= 0xffff { result << u16(c) } else { result << u16(0xd800 + ((u32(c) - 0x10000) >> 10)); result << u16(0xdc00 + ((u32(c) - 0x10000) & 0x3ff)) }
	}
	return result
}

fn matches(text string, needle string, sensitive bool) []Match {
	mut searcher := create(units(needle), sensitive) or { panic(err) }
	defer { searcher.close() }
	searcher.set_text(units(text))
	mut result := []Match{}
	mut offset := 0
	for {
		found := searcher.find_from(offset) or { break }
		result << found
		offset = found.end
	}
	return result
}

fn test_unicode_search_case_accents_width_and_expansion_offsets() {
	assert matches('Straße STRASSE', 'strasse', false) == [Match{0, 6}, Match{7, 14}]
	assert matches('café café ＣＡＦＥ', 'CAFE', false) == [Match{0, 4}, Match{5, 10}, Match{11, 15}]
	assert matches('café Cafe CAFE', 'Cafe', true) == [Match{5, 9}]
	assert matches('é é', 'é', true) == [Match{0, 1}, Match{2, 4}]
	assert matches('abc abc', 'abc', false) == [Match{0, 3}, Match{4, 7}]
}

fn test_unicode_search_keeps_kana_size_and_voicing() {
	assert matches('あぁアァ', 'あ', false) == [Match{0, 1}, Match{2, 3}]
	assert matches('はばぱハバパﾊﾞ', 'ば', false) == [Match{1, 2}, Match{4, 5}, Match{6, 8}]
	assert matches('ばは', 'は', false) == [Match{1, 2}]
}

fn test_unicode_search_reuses_needle_and_does_not_rewind_inside_surrogates() {
	mut searcher := create(units('😀'), true) or { panic(err) }
	defer { searcher.close() }
	searcher.set_text(units('😀😀'))
	assert searcher.find_from(0)? == Match{0, 2}
	assert searcher.find_from(1)? == Match{2, 4}
	searcher.set_text([]u16{})
	assert searcher.find_from(0) == none
	searcher.set_text(units('x😀'))
	assert searcher.find_from(0)? == Match{1, 3}
}

fn test_unicode_search_extends_match_to_grapheme_end() {
	assert matches('á', 'a', false) == [Match{0, 2}]
	assert matches('x\u200d', 'x', false) == [Match{0, 2}]
}
