module layout

// The word test matches splitting the computed alignment text on spaces.
fn test_alignment_text_words_match_split() {
	for text in ['', 'safe', 'unsafe', 'safe center', 'unsafe center', 'center safe', 'last baseline',
		'first baseline', 'safety', 'unsafe end', 'normal', 'a safe b'] {
		assert alignment_text_has_word(text, 'safe') == ('safe' in text.split(' ')), text
		assert text.all_after_last(' ') == text.split(' ').last(), text
		assert text.all_before(' ') == text.split(' ')[0], text
	}
}
