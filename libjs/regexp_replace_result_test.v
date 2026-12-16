module libjs

fn replacement_result_eval(source string, budget u64) !Value {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source, vm.realm(), 'replace-results.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{max_instructions: budget})
}

fn test_internal_regexp_replace_results_preserve_captures_groups_and_callbacks() {
	defer { set_internal_regexp_replace_results_for_testing(true) }
	for enabled in [false, true] {
		set_internal_regexp_replace_results_for_testing(enabled)
		for source, expected in {
			'"abc".replace(/(b)/g,"[$1]-$&")': 'a[b]-bc'
			'"b".replace(/(a)?b/,"$1x")': 'x'
			'"abc".replace(/(?<part>b)/dg,"[$<part>]")': 'a[b]c'
			'"ab".replace(/(?<part>.)/g,function(m,p,i,s,g){return g.part+i})': 'a0b1'
			'"ab".replace(/(?:)/g,"x")': 'xaxbx'
			'"abab".replace(/(a)(b)(c)?/g,"$2$1$3")': 'baba'
			'"abcd".replace(/(a)(b)(c)(d)/,"$4$3$2$1")': 'dcba'
			'"ab".replace(/(a)|(b)()/g,(m,a,b,c)=>[a,b,c].join("-"))': 'a---b-'
			'"abc".replace(/z/g,"x")': 'abc'
			'var r=/x/y;r.lastIndex={valueOf(){r.lastIndex=0;RegExp.prototype.exec.call(r,"x");return 0}};RegExp.prototype[Symbol.replace].call(r,"x","y")': 'y'
		} {
			assert replacement_result_eval(source, 100000)!.as_string().utf16.str() == expected, source
		}
		order := replacement_result_eval('var log=[];var match={get length(){log.push("length");return 2},get 0(){log.push("0");return "x"},get index(){log.push("index");return 0},get 1(){log.push("1");return "y"},get groups(){log.push("groups");return undefined}};RegExp.prototype[Symbol.replace].call({flags:"",exec(){log.push("exec");return match}},"x","$1");log.join(",")', 100000)!
		assert order.as_string().utf16.str() == 'exec,length,0,index,1,groups'
	}
}

fn test_internal_regexp_replace_results_preserve_exact_budget_boundaries() {
	defer { set_internal_regexp_replace_results_for_testing(true) }
	for source, expected in {
		'"abab".replace(/(a)(b)/g,"$2$1")': 'baba'
		'"abab".replace(/(a)(b)/g,"xy")': 'xyxy'
	} {
		check_replace_budget(source, expected)
	}
}

fn check_replace_budget(source string, expected string) {
	for budget in 1 .. 100 {
		mut completed := []bool{}
		for enabled in [false, true] {
			set_internal_regexp_replace_results_for_testing(enabled)
			if value := replacement_result_eval(source, u64(budget)) {
				assert value.as_string().utf16.str() == expected
				completed << true
			} else {
				assert is_throw_completion(err)
				message := thrown_value(err).as_object().error_message() or { panic('missing error message') }
				assert message.contains('budget')
				completed << false
			}
		}
		assert completed[0] == completed[1], 'Budget ${budget}'
	}
}

fn test_replace_exec_frame_survives_nested_last_index_conversion_and_throw() {
	defer { set_native_frame_slots_for_testing(true) }
	for enabled in [false, true] {
		set_native_frame_slots_for_testing(enabled)
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.profile_native_code()!
		vm.diagnose_native_code(true)!
		mut script := Script.parse('
			var re = /y/y, log = [];
			re.lastIndex = { valueOf() {
				log.push("aa".replace(/a/g, "b"));
				throw 42;
			} };
			try { "xy".replace(re, "z"); } catch (e) { log.push(e); }
			re.lastIndex = 1;
			log.push("xy".replace(re, "z"), re.lastIndex);
			log.join(",")
		', vm.realm(), 'replace-frame.js', unsafe { nil })!
		assert vm.run(mut script)!.as_string().utf16.str() == 'bb,42,xz,2'
		assert vm.interpreter_stack().depth() == 0
		assert vm.interpreter_stack().native_frame_depth == 0
		stats := vm.diagnose_native_code(false)!
		assert (stats.regexp_replace_native_frames > 0) == (enabled && !pooled_replace_exec)
	}
}

fn test_literal_replace_preserves_empty_unicode_matches_and_custom_result_access() {
	defer { set_internal_regexp_replace_results_for_testing(true) }
	for enabled in [false, true] {
		set_internal_regexp_replace_results_for_testing(enabled)
		for source, expected in {
			'var r=/(?:)/gu;"😀".replace(r,"xy")+r.lastIndex': 'xy😀xy0'
			'"abab".replace(/(a)(b)(c)?(d)?/g,"ab")': 'abab'
			'"a-b-a".replace(/(a)|(b)/g,"a")': 'a-a-a'
			'"a-b-a".replace(/(a)|(b)/g,"")': '--'
			'var r=/a/g;r.exec=null;"aba".replace(r,"Z")+r.lastIndex': 'ZbZ0'
			'var n=0,r=/a/g;Object.defineProperty(r,"exec",{get(){return ++n===1?RegExp.prototype.exec:()=>n===2?{0:"b",index:1,length:2,get 1(){n++;return 1},get groups(){n++;return undefined}}:null}});"abc".replace(r,"X")+n': 'XXc5'
		} {
			assert replacement_result_eval(source, 100000)!.as_string().utf16.str() == expected, source
		}
	}
}

fn test_regexp_last_index_clamps_and_observes_reentrant_descriptor_changes() {
	for source, expected in {
		'var r=/a/y;r.lastIndex=-3;r.exec("a").index+":"+r.lastIndex': '0:1'
		'var r=/a/g;r.lastIndex=7;String(r.exec("a"))+":"+r.lastIndex': 'null:0'
		'var r=/a/;r.lastIndex=-3;r.test("a")+":"+r.lastIndex': 'true:-3'
		'var r=/a/y;r.lastIndex=1.7;r.exec("ba").index+":"+r.lastIndex': '1:2'
		'var r=/a/g;r.extra=42;r.test("a")+":"+r.lastIndex+":"+r.extra': 'true:1:42'
		'var n=0,r=/a/;r.lastIndex={valueOf(){n++;return 7}};r.test("a")+":"+n': 'true:1'
		'var r=/a/g;Object.defineProperty(r,"lastIndex",{writable:false});try{r.test("b")}catch(e){e.name}': 'TypeError'
		'var r=/a/y;r.lastIndex={valueOf(){Object.defineProperty(r,"lastIndex",{writable:false});return 0}};try{r.exec("a")}catch(e){e.name}': 'TypeError'
	} {
		assert replacement_result_eval(source, 100000)!.as_string().utf16.str() == expected, source
	}
}

fn test_global_replace_resets_last_index_after_coercions_and_observes_setters() {
	for source, expected in {
		'var r=/x/g;r.lastIndex=99;"xx".replace(r,"y")+":"+r.lastIndex': 'yy:0'
		'var r=/x/g;r.lastIndex=2;Object.preventExtensions(r);"abc".replace(r,"y")+":"+r.lastIndex': 'abc:0'
		'var r=/x/g;r.lastIndex={valueOf(){throw 42}};"x".replace(r,"y")': 'y'
		'var r=/x/g;try{"x".replace(r,{toString(){Object.defineProperty(r,"lastIndex",{writable:false});return "y"}})}catch(e){e instanceof TypeError?"threw":"wrong"}': 'threw'
		'var r=/x/g;Object.defineProperty(RegExp.prototype,"flags",{get(){Object.defineProperty(r,"lastIndex",{writable:false});return "g"}});try{"x".replace(r,"y")}catch(e){e instanceof TypeError?"threw":"wrong"}': 'threw'
		'var log=[];RegExp.prototype[Symbol.replace].call({get flags(){log.push("flags");return "g"},set lastIndex(v){log.push(v)},exec(){log.push("exec");return null}},"x","y");log.join(",")': 'flags,0,exec'
		'var r=/x/;r.lastIndex=9;"x".replace(r,"y")+":"+r.lastIndex': 'y:9'
	} {
		assert replacement_result_eval(source, 100000)!.as_string().utf16.str() == expected, source
	}
}

fn test_replace_reads_flags_after_coercion_and_observes_modified_getters() {
	for source, expected in {
		'"😀".replace(/(?:)/gu,"x")': 'x😀x'
		'"😀".replace(/(?:)/gv,"x")': 'x😀x'
		'"aa".replace(/a/y,"b")': 'ba'
		'var r=/a/g,n=0;Object.defineProperty(r,"flags",{get(){n++;return ""}});"aa".replace(r,"b")+n': 'ba1'
		'var r=/a/g,n=0;Object.defineProperty(RegExp.prototype,"global",{get(){n++;return false}});"aa".replace(r,"b")+n': 'ba1'
		'var r=/a/g,log="";"aa".replace(r,{toString(){log+="r";Object.defineProperty(RegExp.prototype,"flags",{get(){log+="f";return ""}});return "b"}})+log': 'barf'
		'var r=/a/g;Object.defineProperty(RegExp.prototype,"flags",{get(){throw 42}});try{"aa".replace(r,"b")}catch(e){String(e)}': '42'
	} {
		assert replacement_result_eval(source, 100000)!.as_string().utf16.str() == expected, source
	}
}

fn test_replace_retains_first_custom_match_until_collection_finishes() {
	// Later exec calls can mutate the first result before substitution.
	value := replacement_result_eval('
		var first = {0:"a", index:0, length:2, 1:"old"}, count=0, events=[];
		var matcher = {flags:"g", exec(){
			events.push("exec");
			if (++count === 1) return first;
			first[1]="new";
			return count === 2 ? {0:"b", index:1, length:2, 1:"next"} : null;
		}};
		var text=RegExp.prototype[Symbol.replace].call(matcher,"abc",function(m,c){
			events.push(m);
			return c.replace(/e/,"E");
		});
		text+" "+events.join(",")
	', 100000)!
	assert value.as_string().utf16.str() == 'nEwnExtc exec,exec,exec,a,b'
}

fn test_replace_single_result_survives_final_exec_and_reentrant_callback() {
	value := replacement_result_eval('
		var r=/(b)/g;
		"abc".replace(r,function(m,c,i,s){
			if (r.lastIndex!==0 || i!==1 || s!=="abc") throw 1;
			return "bb".replace(r,"x")+c;
		})
	', 100000)!
	assert value.as_string().utf16.str() == 'axxbc'
}
