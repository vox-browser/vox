module libjs

fn literal_eval(source string) !Value {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source, vm.realm(), 'literal-properties.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 200000 })
}

fn test_literal_property_fast_path_preserves_definition_semantics() {
	defer { set_literal_property_fast_path_for_testing(true) }
	for enabled in [false, true] {
		set_literal_property_fast_path_for_testing(enabled)
		for source in [
			'var o={a:1,b:2,a:3};JSON.stringify(o)=="{\\"a\\":3,\\"b\\":2}"&&Object.keys(o).join()=="a,b"',
			'var o={get a(){return 1},a:2};var d=Object.getOwnPropertyDescriptor(o,"a");d.value===2&&d.writable&&d.enumerable&&d.configurable',
			'var o={a:1,get a(){return 5}};o.a===5&&Object.getOwnPropertyDescriptor(o,"a").set===undefined',
			'var o={b:1,2:"x",a:2,1:"y"};Object.keys(o).join()=="1,2,b,a"',
			'var s=Symbol("k");var o={[s]:1,x:2};o[s]===1&&Object.getOwnPropertySymbols(o).length===1',
			'var log=[];var k={toString(){log.push("k");return "z"}};var o={[k]:(log.push("v"),1)};o.z===1&&log.join()=="k,v"',
			'var o={__proto__:{p:1},q:2};o.p===1&&!Object.prototype.hasOwnProperty.call(o,"__proto__")',
			'var o={"__proto__":null,x:1};Object.getPrototypeOf(o)===null&&o.x===1',
			'var o={["__proto__"]:5};Object.getOwnPropertyDescriptor(o,"__proto__").value===5',
			'var a=[1,...[2,3],4];a.length===4&&a.join()=="1,2,3,4"',
			'var o={...{a:1,b:2},b:3};JSON.stringify(o)=="{\\"a\\":1,\\"b\\":3}"',
			'var o={1.5:1,"01":2,1e3:3};Object.keys(o).join()=="1000,1.5,01"',
			'var o={a:1};Object.preventExtensions(o);try{Object.defineProperty(o,"b",{value:1});false}catch(e){e instanceof TypeError}',
			'var o={length:3,0:"a"};Array.prototype.join.call(o,"-")=="a--"',
		] {
			assert literal_eval(source)!.as_bool(), '${enabled}: ${source}'
		}
	}
}

fn test_literal_constant_keys_skip_key_conversion() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('function f(k){return {a:1,"b":2,3:3,[k]:4}}var o=f("c");o.a+o.b+o[3]+o.c===10', vm.realm(), 'literal-keys.js', unsafe { nil })!
	assert vm.run(mut script)!.as_bool()
	global := script.realm.global_object or { panic('Missing global') }
	value := global.internal_get(mut vm, PropertyName.from_str('f'), Value.from_object(global))!
	callable := value.as_object().callable() or { panic('Missing function') }
	if callable is ECMAScriptFunction {
		executable := callable.executable
		assert executable != unsafe { nil }
		// Only the computed key is converted before its value is evaluated.
		assert executable.instructions.filter(it.op == .to_property_key).len == 1
		assert executable.instructions.filter(it.op == .define_property).len == 4
	} else {
		assert false
	}
}

fn test_fresh_literal_names_skip_only_provably_new_keys() {
	defer { set_literal_property_fast_path_for_testing(true) }
	for enabled in [false, true] {
		set_literal_property_fast_path_for_testing(enabled)
		for source in [
			'var o={a:1,b:2,a:3};o.a===3&&Object.keys(o).join()==="a,b"',
			'var o={a:1,"a":2};o.a===2&&Object.keys(o).length===1',
			'var o={a:1,...{a:2},a:3,b:4};o.a===3&&Object.keys(o).join()==="a,b"',
			'var o={a:1,["a"]:2,a:3};o.a===3&&Object.keys(o).length===1',
			'var o={get a(){return 1},a:2};var d=Object.getOwnPropertyDescriptor(o,"a");d.value===2&&d.writable',
			'var o={"1":1,1:2,"01":3};o[1]===2&&o["01"]===3&&Object.keys(o).join()==="1,01"',
			'var o={};var src="";for(var i=0;i<60;i++)src+="k"+i+":"+i+",";var big=Function("return {"+src+"k0:99}")();big.k0===99&&big.k59===59&&Object.keys(big).length===60',
			'var o={x:1,y:2,z:3,w:4,v:5,u:6,t:7,s:8,r:9};Object.keys(o).join()==="x,y,z,w,v,u,t,s,r"&&o.r===9',
		] {
			assert literal_eval(source)!.as_bool(), '${enabled}: ${source}'
		}
	}
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('function f(k,s){return {a:1,b:2,a:3,[k]:4,c:5,...s,d:6}}f("z",{})', vm.realm(), 'fresh-literal.js', unsafe { nil })!
	vm.run(mut script)!
	global := script.realm.global_object or { panic('Missing global') }
	value := global.internal_get(mut vm, PropertyName.from_str('f'), Value.from_object(global))!
	callable := value.as_object().callable() or { panic('Missing function') }
	if callable is ECMAScriptFunction {
		executable := callable.executable
		assert executable != unsafe { nil }
		flags := executable.instructions.filter(it.op == .define_property).map(it.annex_b)
		// a, b fresh; the repeated a, the computed key and everything after it are checked.
		assert flags == [true, true, false, false, false, false], '${flags}'
	} else {
		assert false
	}
}

// Array literal elements append to the array new_array created; holes, the
// length, element attributes and later growth keep the generic results.
fn test_array_literal_elements_append_in_order() {
	defer { set_literal_property_fast_path_for_testing(true) }
	for enabled in [false, true] {
		set_literal_property_fast_path_for_testing(enabled)
		for source in [
			'var a=[1,2,3];a.length===3&&a.join()==="1,2,3"&&Object.keys(a).join()==="0,1,2"',
			'var a=[1,,3,,];a.length===4&&!(1 in a)&&!(3 in a)&&a[2]===3&&Object.keys(a).join()==="0,2"',
			'var a=[,];a.length===1&&!(0 in a)',
			'var d=Object.getOwnPropertyDescriptor([7],"0");d.value===7&&d.writable&&d.enumerable&&d.configurable',
			'var a=[1,2];a.push(3);a[5]=6;a.x=1;a.length===6&&a.join()==="1,2,3,,,6"&&Object.keys(a).join()==="0,1,2,5,x"',
			'var log=[];var a=[(log.push(1),"a"),(log.push(2),"b")];log.join()==="1,2"&&a[1]==="b"',
			'var a=[[1,[2]],{k:[3]}];JSON.stringify(a)==="[[1,[2]],{\\"k\\":[3]}]"',
			'Object.defineProperty(Array.prototype,"0",{set(v){throw 1},configurable:true});var a=[5];delete Array.prototype[0];a[0]===5',
		] {
			assert literal_eval(source)!.as_bool(), '${enabled}: ${source}'
		}
	}
}

fn test_reserved_literal_properties_keep_packed_values_and_fallback_order() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	vm.diagnose_native_code(true)!
	mut script := Script.parse('
		function build(n) { return { x:n, y:n+1, x:n+2, get z(){return this.x} } }
		let a=build(1), b=build(8);
		let d=Object.getOwnPropertyDescriptor(a,"y");
		Object.keys(a).join()==="x,y,z" && a.z===3 && b.z===10 && a.y===2 &&
			d.writable && d.configurable && d.enumerable
	', vm.realm(), 'reserved-properties.js', unsafe { nil })!
	assert vm.run(mut script)!.as_bool()
	stats := vm.diagnose_native_code(false)!
	assert (stats.reserved_literal_properties > 0) == (reserved_literal_properties && fast_literal_data_definitions)
}

fn test_reserved_literal_property_rejects_full_and_nonextensible_storage() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut object := Object.create(vm.realm(), none)
	object.reserve_properties(1)
	key := PropertyName.from_str('first')
	object.extensible = false
	assert !object.append_reserved_literal_property(key, Value.from_i32(1))
	assert object.properties.len == 0
	object.extensible = true
	assert object.append_reserved_literal_property(key, Value.from_i32(2))
	assert !object.append_reserved_literal_property(PropertyName.from_str('second'), Value.from_i32(3))
	assert object.properties.len == 1
	assert object.get(mut vm, key)!.as_i32() == 2
}
