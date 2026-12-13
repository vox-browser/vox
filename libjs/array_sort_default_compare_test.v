module libjs

fn sort_default_eval(source string) !string {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source, vm.realm(), 'sort-default.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 200000 })!.to_primitive_string(mut vm)!.str()
}

// The default sort order without a captured comparator keeps the same
// results, holes and undefined placement as the closure.
fn test_default_sort_order_without_a_closure() {
	cases := [
		['["b","a","c","aa"].sort().join()', 'a,aa,b,c'],
		['[10,9,1,undefined,2].sort().join("|")', '1|10|2|9|'],
		['var a=[3,,1];a.sort();a.length+":"+(1 in a)+":"+(2 in a)+":"+a[0]+a[1]', '3:true:false:13'],
		['[3,1,2].toSorted().join()+[,"b","a"].toSorted().join("|")', '1,2,3a|b|'],
		['var o={toString(){return "m"}};[o,"z","a"].sort().map(String).join()', 'a,m,z'],
		['[3,1,2].sort((x,y)=>y-x).join()', '3,2,1'],
		['var a={length:3,0:"c",1:"a",2:"b"};Array.prototype.sort.call(a);a[0]+a[1]+a[2]', 'abc'],
	]
	for item in cases {
		for closure in [true, false] {
			closure_default_sort_compare_for_test = closure
			result := sort_default_eval(item[0]) or { panic('${item[0]} ${closure}: ${err}') }
			closure_default_sort_compare_for_test = false
			assert result == item[1], '${item[0]} ${closure}: ${result}'
		}
	}
}
