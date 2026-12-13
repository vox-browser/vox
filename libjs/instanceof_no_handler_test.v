module libjs

fn test_instanceof_without_has_instance_uses_the_right_constructor() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('function C(){};var object=new C();Object.setPrototypeOf(C,null);object instanceof C && !((()=>{}) instanceof C)', vm.realm(), 'instanceof-no-handler.js', unsafe { nil })!
	assert vm.run_with_limits(mut script, ExecutionLimits{max_instructions:100000})!.as_bool()
}
