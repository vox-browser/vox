module libjs

fn empty_arguments_map_eval(source string, mapped bool) !string {
	map_empty_arguments_for_test = mapped
	defer { map_empty_arguments_for_test = false }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source, vm.realm(), 'empty-arguments-map.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 200000 })!.to_primitive_string(mut vm)!.str()
}

// When no argument aliases a parameter, the sloppy arguments object has an
// empty parameter map and needs no link to its call environment.
fn test_sloppy_arguments_without_mapped_parameters_keep_their_behavior() {
	cases := [
		['function f(){arguments[0]=5;return arguments[0]+arguments.length}String(f(1,2))', '7'],
		['function f(a){arguments[0]=9;return String(a)+arguments[0]+arguments.length}f()', 'undefined90'],
		['function f(a){arguments[0]=9;return a}String(f(1))', '9'],
		['function f(){return arguments.callee===f}String(f(1))', 'true'],
		['function f(){return Object.prototype.toString.call(arguments)}f()', '[object Arguments]'],
		['function f(){return arguments}var a=f(3,4);a[1]=8;[...a].join()+a.length', '3,82'],
		['function f(){var g=function(){return arguments.length};return g.apply(null,arguments)}String(f(1,2,3))', '3'],
		['function f(){delete arguments[0];return Object.keys(arguments).join()}f(1,2)', '1'],
		['function f(){Object.defineProperty(arguments,"0",{value:4,writable:false});arguments[0]=6;return arguments[0]}String(f(1))', '4'],
	]
	for item in cases {
		for mapped in [true, false] {
			result := empty_arguments_map_eval(item[0], mapped) or { panic('${item[0]} ${mapped}: ${err}') }
			assert result == item[1], '${item[0]} ${mapped}: ${result}'
		}
	}
}
