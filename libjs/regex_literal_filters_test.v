module libjs

fn test_regex_literal_filters_preserve_alternative_order_case_and_shortest_bound() {
	for fixture in [
		['<script|<style|<link','<div><section><STYLE>', '14','20'],
		['<link|<linker','<LINKER>','0','5'],
		['abc|b','--B','2','3'],
		['x|xyz','XYZ','0','1'],
		['=a|=b','--=B','2','4'],
	] {
		mut engine := RegexEngine.compile(fixture[0].runes(),RegexAstFlags{ignore_case:true})!
		for input in [RegexInput(RegexUtf16Input{units:utf16(fixture[1])}),RegexAsciiInput{bytes:fixture[1].bytes()}] {
			mut slots := [i32(-1),-1]
			assert engine.exec(input,0,mut slots) == .match
			assert slots == [fixture[2].i32(),fixture[3].i32()]
		}
	}
	for pattern in ['ab|ac','αβ|γδ','a|ab'] {
		mut engine := RegexEngine.compile(pattern.runes(),RegexAstFlags{})!
		mut slots := [i32(-1),-1]
		assert engine.exec(RegexUtf16Input{units:utf16('---'+pattern.split('|')[0])},0,mut slots) == .match
		assert slots[0] == 3
	}
	mut words := RegexEngine.compile(r'\bword\b'.runes(),RegexAstFlags{})!
	assert words.literal_fast_path?.kind == .word_boundary
	mut literal := RegexEngine.compile('😀'.runes(),RegexAstFlags{unicode:true})!
	assert literal.is_single_non_bmp_literal()
	assert regex_contains_ascii_case_insensitive_u16_from(RegexAsciiInput{bytes:'<div><SCRIPT>'.bytes()},0,utf16('<script'))
	assert !regex_contains_ascii_case_insensitive_u16_from(RegexUtf16Input{units:utf16('<div><scrip')},0,utf16('<script'))
}
