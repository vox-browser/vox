module libjs

fn arguments_var_eval(source string, enabled bool) !(string, int) {
	set_arguments_var_registers_for_testing(enabled)
	defer { set_arguments_var_registers_for_testing(true) }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('var f=${source};var r=f(1,2);f(1,2);String(r)', vm.realm(), 'arguments-vars.js', unsafe { nil })!
	result := vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 200000 })!.to_primitive_string(mut vm)!.str()
	mut lookup := Script.parse('f', vm.realm(), 'arguments-vars-lookup.js', unsafe { nil })!
	value := vm.run_with_limits(mut lookup, ExecutionLimits{ max_instructions: 1000 })!
	mut function := value.as_object().callable() or { panic('Missing callable') }
	mut locals := -1
	if mut function is ECMAScriptFunction {
		if function.executable != unsafe { nil } { locals = function.executable.local_variable_names.len }
	}
	return result, locals
}

// A function that observes its arguments object keeps its parameters, a var
// spelled like a parameter, and `arguments` itself in the environment. Its
// other vars use registers, with the same results as environment bindings.
fn test_vars_of_functions_with_arguments_use_registers_with_unchanged_results() {
	cases := [
		['function(a){var x=10;arguments[0]=5;return a+x}', '15'],
		['function(a){a=3;var y=arguments[0];return y}', '3'],
		['function(a){var a;var z=arguments[0]===a;return z}', 'true'],
		['function(a){var a=7;return arguments[0]}', '7'],
		['function(){var arguments;var t=typeof arguments;return t}', 'object'],
		['function(){var arguments=4;var t=arguments;return t}', '4'],
		['function(a){"use strict";var x=2;arguments[0]=9;return a+x}', '3'],
		['function(){var n=arguments.length,d=Array(n);for(var c=0;c<n;c++)d[c]=arguments[c];return d.join()}', '1,2'],
		['function(){var x=1;var g=()=>arguments[1]+x;return g()}', '3'],
		['function(){var x=1;with({y:1}){x+=arguments[0]+y}return x}', '3'],
		['function(){var s="";for(var k in {p:1,q:2})s+=k+arguments.length;return s}', 'p2q2'],
		['function(){var g=1;function h(){return g}return h()+arguments.length}', '3'],
		['function(a,b){var t=a;try{throw arguments[1]}catch(a){t+=a}return t+a}', '4'],
		['function(){var e=[],i;for(var o=arguments.length;o--;)e.push(arguments[o]);i=e;return i.join()}', '2,1'],
	]
	for item in cases {
		expected_without, environment_locals := arguments_var_eval(item[0], false) or { panic('${item[0]} without: ${err}') }
		actual, locals := arguments_var_eval(item[0], true) or { panic('${item[0]} with: ${err}') }
		assert expected_without == item[1], '${item[0]}: ${expected_without}'
		assert actual == item[1], '${item[0]}: ${actual}'
		assert locals >= environment_locals, item[0]
	}
	// The vars of a function that reads arguments are registers.
	_, without := arguments_var_eval(cases[7][0], false)!
	_, with := arguments_var_eval(cases[7][0], true)!
	assert without == 0 && with == 3, '${without} ${with}'
	// Parameters, a var redeclaring one, and `arguments` are not.
	_, redeclared := arguments_var_eval(cases[2][0], true)!
	assert redeclared == 1
	_, named := arguments_var_eval(cases[5][0], true)!
	assert named == 1
}
