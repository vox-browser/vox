module libjs

fn test_regex_growing_match_pairs_and_fixed_buffers_share_results() {
	for pattern in ['a',r'\d+',r'(a)(b)?',r'(?:)'] {
		mut engine := RegexEngine.compile(pattern.runes(),RegexAstFlags{})!
		input := RegexInput(RegexUtf16Input{units:utf16('a12ab34')})
		pairs := engine.find_all_pairs(input,0)?
		mut fixed := []i32{len:pairs.len*2}
		assert engine.find_all(input,0,mut fixed) == pairs.len
		for index,pair in pairs { assert regex_capture_pair(fixed,uint(index))? == pair }
		mut short := []i32{len:1}
		assert engine.find_all(input,0,mut short) == -1
	}
	assert regex_capture_pair([i32(0),-1],0) == none
	assert regex_capture_pair([i32(-1),0],0) == none
	assert regex_capture_pair([i32(0),0],1) == none
	assert regex_capture_pair([i32(0),0],0)? == RegexMatchPair{start:0,end:0}
}

fn test_global_regexp_bulk_match_preserves_flags_exec_lastindex_and_captures() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	for source in [
		'var r=/(a)(b)?/g;r.lastIndex=99;"a ab a".match(r).join(",")==="a,ab,a"&&r.lastIndex===0',
		'"ab".match(/(?:)/g).length===3&&"😀".match(/(?:)/gu).length===2&&"abc".match(/z/g)===null',
		'var calls=0,r=/a/g,exec=r.exec;r.exec=function(s){calls++;return exec.call(this,s)};"aba".match(r).join(",")==="a,a"&&calls===3',
		'var calls=0,rx={get flags(){calls++;return "g"},exec(){return calls++===1?{0:"x"}:null}};RegExp.prototype[Symbol.match].call(rx,"abc").join(",")==="x"&&calls===3',
		'var r=/a/g;Object.defineProperty(r,"flags",{value:""});"aa".match(r).length===1&&r.lastIndex===1',
		'var r=/a/g;Object.defineProperty(r,"lastIndex",{writable:false});var threw=false;try{"aa".match(r)}catch(e){threw=e instanceof TypeError}threw',
		'var r=/(?<a>a)(b)?/d,m=r.exec("a");m[1]==="a"&&m[2]===undefined&&m.indices[2]===undefined&&m.indices.groups.a.join(",")==="0,1"',
	] {
		mut script := Script.parse(source,vm.realm(),'regexp-bulk-match.js',unsafe { nil })!
		assert vm.run_with_limits(mut script,ExecutionLimits{max_instructions:100000})!.as_bool(),source
	}
	plain := create_regexp_object(mut vm,utf16_string('a'),utf16_string('g'))!
	assert regexp_can_bulk_match(mut vm,plain)
}
