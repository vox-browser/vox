module libjs

fn test_regex_specialized_unit_scans_agree_with_general_vm() {
	for pattern in [r'\s+',r'\S+',r'\d{2,3}',r'\D+',r'\w+',r'\W+',r'[a-c]{2,4}',r'[^0-9]+',r'a{2,3}',r'.{2,4}'] {
		mut engine := RegexEngine.compile(pattern.runes(),RegexAstFlags{})!
		input := RegexInput(RegexUtf16Input{units:utf16('  aabb12XYZ\n_!? 333 aa')})
		mut fast := []i32{len:100,init:-1}
		mut slow := []i32{len:100,init:-1}
		count := engine.find_all(input,0,mut fast)
		mut scratch := RegexVmScratch.new()
		control := regex_find_all_with_scratch(engine.program,input,0,RegexPatternHints{},mut slow,mut scratch)
		assert count == control
		assert fast[..int(count)*2] == slow[..int(count)*2]
	}
	for pattern in [r'\s(x)',r'\S(x)',r'\d(x)',r'\D(x)',r'\w(x)',r'\W(x)',r'[a-c](x)',r'[^0-9](x)',r'.(x)'] {
		mut engine := RegexEngine.compile(pattern.runes(),RegexAstFlags{})!
		input := RegexInput(RegexAsciiInput{bytes:'---22 abx !x'.bytes()})
		mut fast := []i32{len:4,init:-1}
		mut slow := []i32{len:4,init:-1}
		result := engine.exec(input,0,mut fast)
		mut scratch := RegexVmScratch.new()
		control := regex_execute_into_with_scratch(engine.program,input,0,RegexPatternHints{},mut slow,mut scratch)
		assert result == control
		assert fast == slow
	}
}
