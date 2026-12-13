module libjs

fn descriptor_objects_eval(source string) !string {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source, vm.realm(), 'descriptor-objects.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 200000 })!.to_primitive_string(mut vm)!.str()
}

// Descriptor objects appended directly have the same keys, order, values and
// attributes as ones built through CreateDataPropertyOrThrow, even when
// Object.prototype has setters or is frozen.
fn test_descriptor_objects_match_create_data_property() {
	cases := [
		['var d=Object.getOwnPropertyDescriptor({a:1},"a");Object.keys(d).join()+"|"+d.value+d.writable+d.enumerable+d.configurable', 'value,writable,enumerable,configurable|1truetruetrue'],
		['var g=function(){},o={};Object.defineProperty(o,"x",{get:g});var d=Object.getOwnPropertyDescriptor(o,"x");Object.keys(d).join()+"|"+(d.get===g)+d.set+d.enumerable+d.configurable', 'get,set,enumerable,configurable|trueundefinedfalsefalse'],
		['var d=Object.getOwnPropertyDescriptor({a:1},"a"),e=Object.getOwnPropertyDescriptor(d,"value");[e.writable,e.enumerable,e.configurable,Object.getPrototypeOf(d)===Object.prototype].join()', 'true,true,true,true'],
		['var hit=0;Object.defineProperty(Object.prototype,"value",{set(v){hit++},configurable:true});var d=Object.getOwnPropertyDescriptor({a:5},"a");hit+"|"+d.hasOwnProperty("value")+d.value', '0|true5'],
		['Object.freeze(Object.prototype);var d=Object.getOwnPropertyDescriptor({a:2},"a");d.value+","+Object.isExtensible(d)', '2,true'],
		['var p=new Proxy({},{getOwnPropertyDescriptor(){return {value:3,configurable:true}}});var d=Object.getOwnPropertyDescriptor(p,"q");Object.keys(d).join()+"|"+d.value+d.writable', 'value,writable,enumerable,configurable|3false'],
		['var ds=Object.getOwnPropertyDescriptors({a:1,get b(){return 2}});Object.keys(ds.a).join()+";"+Object.keys(ds.b).join()', 'value,writable,enumerable,configurable;get,set,enumerable,configurable'],
		['var d=Reflect.getOwnPropertyDescriptor([7],"length");d.value+","+d.writable+d.enumerable+d.configurable', '1,truefalsefalse'],
	]
	for item in cases {
		for generic in [true, false] {
			generic_descriptor_objects_for_test = generic
			result := descriptor_objects_eval(item[0]) or { panic('${item[0]} ${generic}: ${err}') }
			generic_descriptor_objects_for_test = false
			assert result == item[1], '${item[0]} ${generic}: ${result}'
		}
	}
}
