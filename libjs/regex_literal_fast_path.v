module libjs

enum RegexLiteralFastPathKind { literal word_boundary alternatives }

struct RegexLiteralFastPath {
	kind RegexLiteralFastPathKind
	literals [][]u16
}

fn regex_engine_literal_fast_path(pattern RegexPatternAst,flags RegexAstFlags) ?RegexLiteralFastPath {
	if literal := regex_engine_literal(pattern,flags) { return RegexLiteralFastPath{kind:.literal,literals:[literal]} }
	if literal := regex_engine_word_literal(pattern,flags) { return RegexLiteralFastPath{kind:.word_boundary,literals:[literal]} }
	if alternatives := regex_engine_alternatives(pattern,flags) { return RegexLiteralFastPath{kind:.alternatives,literals:alternatives} }
	return none
}

fn (engine &RegexEngine) literal_fast_search(input RegexInput,start uint,path RegexLiteralFastPath,mut output []i32) bool {
	return match path.kind {
		.literal { engine.literal_search(input,start,path.literals[0],false,mut output) }
		.word_boundary { engine.literal_search(input,start,path.literals[0],true,mut output) }
		.alternatives { engine.alternative_search(input,start,path.literals,mut output) }
	}
}

fn regex_ascii_letter(unit u16) bool { return (unit >= 65 && unit <= 90) || (unit >= 97 && unit <= 122) }
