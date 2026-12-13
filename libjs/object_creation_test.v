module libjs

import platform

$if gcboehm ? {
	fn C.GC_gcollect()
}

// Object.create() allocates a zeroed record and sets the non-zero defaults;
// it must equal the struct literal's defaults in every other byte.
fn test_object_create_matches_struct_literal_defaults() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	prototype := vm.realm().object_prototype_record()
	created := Object.create(vm.realm(), prototype)
	reference := Object{
		prototype: prototype
	}
	assert created.extensible == reference.extensible && created.class_name == reference.class_name
	assert created.properties.len == 0 && created.properties.cap == 0
	assert created.properties.data == unsafe { nil }
	assert voidptr(created.slots) == voidptr(empty_object_slots)
	assert voidptr(created.exotic_object_slots()) == voidptr(empty_exotic_object_slots)
	mut copy := *created
	copy.property_shape = reference.property_shape
	copy.class_name = reference.class_name
	assert unsafe { vmemcmp(&copy, &reference, int(sizeof(Object))) } == 0
	mut object := Object.create(vm.realm(), none)
	assert object.prototype == none
	object.define_direct_property(PropertyName.from_str('a'), Value.from_i32(1), 0)
	assert object.properties.len == 1 && object.stored_own_value(0).as_double() == 1
}

fn test_compact_property_header_preserves_growth_and_dictionary_mutations() {
	assert sizeof(ObjectPropertyStorage) < sizeof([]OwnProperty)
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut object := Object.create(vm.realm(), none)
	anchor := PropertyName.from_str('anchor')
	removed := PropertyName.from_str('removed')
	object.define_direct_property(anchor, Value.from_object(Object.create(vm.realm(), none)), 7)
	object.define_direct_property(removed, Value.from_i32(-1), 7)
	assert object.internal_delete(removed)
	assert object.property_shape == unsafe { nil }

	capacity := object.properties.cap
	for index in 0 .. capacity + 1 {
		object.define_direct_property(PropertyName.from_number(u32(index)), Value.from_i32(i32(index)), 7)
	}
	assert object.properties.cap > capacity
	assert object.get(mut vm, PropertyName.from_number(u32(capacity)))!.as_i32() == capacity
	assert object.internal_delete(PropertyName.from_number(0))
	assert object.get(mut vm, PropertyName.from_number(0))!.is_undefined()
	assert object.get(mut vm, removed)!.is_undefined()
	$if gcboehm ? { C.GC_gcollect() }
	assert object.get(mut vm, anchor)!.as_object().class_name == 'Object'
}

fn test_callable_metadata_is_local_to_functions() {
	assert sizeof(Object) <= 384
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	realm := vm.realm()
	mut ordinary := Object.create(realm, none)
	other := Object.create(realm, none)
	assert voidptr(ordinary.function_slots) == voidptr(other.function_slots)
	assert ordinary.callable() == none && ordinary.constructor() == none

	native := NativeFunction.create(mut vm, realm, realm.function_prototype,
		fn (mut vm VM) !Value { return Value.from_i32(42) }, 0, PropertyName.from_str('answer'), none)
	object := native.object
	assert uint(voidptr(object.function_slots)) - uint(voidptr(object)) == sizeof(Object)
	assert voidptr(object.exotic_object_slots()) == voidptr(ordinary.exotic_object_slots())
	assert object.function_slots.native_callable && object.constructor() == none
	assert (*object.function_slots.native_initial_name?).str() == 'answer'

	work := platform.begin_thread_scratch('temporary callable installation')
	ordinary.set_callable(object.callable()?)
	work.finish()
	churn := platform.begin_thread_scratch('overwrite temporary callable installation')
	_ := []u8{len: 8192, init: 0xa5}
	churn.finish()
	$if gcboehm ? { C.GC_gcollect() }
	assert voidptr(ordinary.function_slots) != voidptr(other.function_slots)
	assert other.callable() == none && other.constructor() == none
	assert call(mut vm, Value.from_object(ordinary), js_undefined(), [])!.as_i32() == 42
	assert call(mut vm, Value.from_object(object), js_undefined(), [])!.as_i32() == 42
}

fn retain_ecmascript_callable(mut vm VM) &Object {
	mut script := Script.parse('function make(x){return function closure(y){return x+y}}make(39)',
		vm.realm(), 'retained-closure.js', unsafe { nil }) or { panic(err) }
	value := vm.run(mut script) or { panic(err) }
	object := value.as_object()
	callable := object.callable() or { panic('missing closure') }
	assert callable is ECMAScriptFunction
	if pack_closure_records {
		assert uint(voidptr(callable)) - uint(voidptr(object)) == __offsetof(ECMAScriptFunctionStorage, function)
	}
	// The host retains only the FunctionObject interface, without the original
	// JavaScript object as a property or argument.
	mut alias := Object.create(vm.realm(), none)
	alias.set_callable(callable)
	return alias
}

fn test_ecmascript_callable_and_captured_environment_survive_collection() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	owner := retain_ecmascript_callable(mut vm)
	$if gcboehm ? { C.GC_gcollect() }
	if platform.js_heap_enabled() { platform.js_heap_collect() }
	callable := owner.callable() or { panic('missing retained closure') }
	assert callable.name_for_call_stack().str() == 'closure'
	assert call(mut vm, Value.from_object(owner), js_undefined(), [Value.from_i32(3)])!.as_i32() == 42
}

fn test_exotic_payloads_belong_to_their_objects() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	realm := vm.realm()
	prototype := realm.object_prototype_record()
	target := Object.create(realm, prototype)
	first := StringObject.create(realm, vm.create_string_from_str('first'), prototype)
	second := StringObject.create(realm, vm.create_string_from_str('second'), prototype)
	proxy := ProxyObject.create(realm, target, Object.create(realm, prototype))
	assert voidptr(target.exotic_object_slots()) == voidptr(empty_exotic_object_slots)
	assert voidptr(first.object.exotic_object_slots()) != voidptr(second.object.exotic_object_slots())
	assert voidptr(first.object.exotic_object_slots().string_object?) == voidptr(first)
	assert voidptr(second.object.exotic_object_slots().string_object?) == voidptr(second)
	assert voidptr(proxy.object.exotic_object_slots().proxy_object?) == voidptr(proxy)
	assert proxy.object.exotic_object_slots().string_object == none
}

fn object_creation_eval(source string) !string {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source, vm.realm(), 'object-creation.js', unsafe { nil })!
	value := vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 200000 })!
	assert value.is_string(), source
	return value.as_string().str()
}

// Literals reserve storage for their definitions; later additions still grow it.
fn test_literals_reserve_property_storage_without_changing_semantics() {
	for source, expected in {
		'var o={a:1,b:2,c:3};o.d=4;o.e=5;delete o.b;Object.keys(o).join()+":"+o.e':                  'a,c,d,e:5'
		'var o={a:1,...{b:2,c:3},a:4,get g(){return 9}};JSON.stringify(o)+o.g':                         '{"a":4,"b":2,"c":3,"g":9}9'
		'var a=[1,2,3];a.push(4);a[9]=10;a.length+":"+a.join()':                                         '10:1,2,3,4,,,,,,10'
		'var a=[,1,,];a.length+":"+(0 in a)+(1 in a)':                                                   '3:falsetrue'
		'var big={};for(var i=0;i<50;i++){big["k"+i]=i}var o={x:1,y:2};Object.keys(o).length+":"+big.k49': '2:49'
	} {
		assert object_creation_eval(source)! == expected, source
	}
}

// Constructors reserve their last instance's property count; instances with
// fewer, more or different properties keep ordinary semantics.
fn test_constructors_reserve_their_instances_property_storage() {
	for source, expected in {
		'function P(n){this.a=n;if(n>1){this.b=n;this.c=n}}var r=[];for(var i=0;i<4;i++){r.push(Object.keys(new P(i)).join(""))}r.join()': 'a,a,abc,abc'
		'class C{x=1;constructor(v){this.v=v}}var o=[new C(1),new C(2)];o.map(c=>c.x+c.v+Object.keys(c).join("")).join()':               '2xv,3xv'
		'function R(){return {r:1}}var a=new R,b=new R;(a.r+b.r)+":"+Object.keys(a).join()':                                             '2:r'
		'class B{constructor(){this.p=1}}class D extends B{constructor(){super();this.q=2}}var d=new D;Object.keys(d).join()+new D().q':   'p,q2'
	} {
		assert object_creation_eval(source)! == expected, source
	}
}

fn assert_empty_slots_unchanged() {
	empty := empty_object_slots
	assert empty.private_elements.len == 0 && empty.error_data == none
	assert empty.keyed_collection == none && empty.keyed_iterator == none && empty.weak_map == none
	assert empty.weak_set == none && empty.weak_ref == none && empty.date_object == none
	assert empty.boolean_object == none && empty.number_object == none && empty.bigint_object == none
	assert empty.symbol_object == none && empty.string_iterator == none
	assert empty.bound_function == none && empty.data_view == none && empty.regexp_string_iterator == none
	assert empty.intl_locale == none && empty.intl_collator == none && empty.intl_number_format == none
}

// Ordinary objects and functions share the empty slots record; an object that
// gains a rare internal slot gets its own record and leaves the shared one empty.
fn test_rare_internal_slots_are_allocated_per_object() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut first := Object.create(vm.realm(), none)
	second := Object.create(vm.realm(), none)
	assert voidptr(first.slots) == voidptr(second.slots)
	first.mut_slots().private_elements << PrivateElement{ kind: .field, value: Value.from_i32(1) }
	assert voidptr(first.slots) != voidptr(empty_object_slots) && first.slots.private_elements.len == 1
	assert voidptr(second.slots) == voidptr(empty_object_slots)
	slots := first.slots
	first.mut_slots().private_elements[0].value = Value.from_i32(2)
	assert voidptr(first.slots) == voidptr(slots) && first.slots.private_elements[0].value.as_double() == 2
	assert_empty_slots_unchanged()
	for source, expected in {
		'var o={a:1},f=function(){};[typeof o,typeof f].join()':                                                       'object,function'
		'var d=new Date(0),r=/a(b)/g,m=new Map([[1,2]]),s=new Set([3]);[d.getTime(),r.exec("ab")[1],m.get(1),s.has(3)].join()': '0,b,2,true'
		'var w=new WeakMap,k={};w.set(k,5);var ws=new WeakSet;ws.add(k);[w.get(k),ws.has(k),new WeakRef(k).deref()===k].join()': '5,true,true'
		'var e=new TypeError("x"),b=Object(true),n=Object(4),i=Object(5n),y=Object(Symbol("q"));[e.message,b.valueOf(),n+1,i+1n,y.description].join()': 'x,true,5,6,q'
		'class C{#p=1;get p(){return this.#p}set p(v){this.#p=v}}var c=new C;c.p=7;var it="ab"[Symbol.iterator]();it.next();[c.p,it.next().value].join()': '7,b'
		'function t(){return this.v}var g=t.bind({v:8});var x;[x]=[9];var out=[];for(var key in {u:1})out.push(key);[g(),x,out].join()': '8,9,u'
		'var dv=new DataView(new ArrayBuffer(4));dv.setInt8(1,3);class A{m(){return 1}}class B extends A{m(){return super.m()+1}}[dv.getInt8(1),new B().m()].join()': '3,2'
	} {
		assert object_creation_eval(source)! == expected, source
	}
	assert_empty_slots_unchanged()
	mut script := Script.parse('var plain={a:1};function fn(){}', vm.realm(), 'slots.js', unsafe { nil })!
	vm.run(mut script)!
	global := script.realm.global_object or { panic('Missing global') }
	for name in ['plain', 'fn'] {
		value := global.internal_get(mut vm, PropertyName.from_str(name), Value.from_object(global))!
		assert voidptr(value.as_object().slots) == voidptr(empty_object_slots), name
	}
}

// New functions append length, name and prototype into reserved storage
// without lookups; their order, attributes and later additions are unchanged.
fn test_function_creation_appends_its_own_properties_in_order() {
	for source, expected in {
		'Reflect.ownKeys(function f(){}).join()+"|"+Reflect.ownKeys(()=>1).join()':                                       'length,name,prototype|length,name'
		'Reflect.ownKeys(function*(){}).join()+"|"+Reflect.ownKeys(async function(){}).join()':                            'length,name,prototype|length,name'
		'Reflect.ownKeys(async function*(){}).join()+"|"+Reflect.ownKeys(({m(){}}).m).join()':                              'length,name,prototype|length,name'
		'class C{static s(){}}Reflect.ownKeys(C).join()+"|"+Reflect.ownKeys(Math.max).join()':                             'length,name,prototype,s|length,name'
		'function f(a,b){}var d=Object.getOwnPropertyDescriptor;[f.length,d(f,"length").writable,d(f,"name").configurable,d(f,"prototype").writable,d(f,"prototype").configurable].join()': '2,false,true,true,false'
		'function f(){}f.x=1;f.y=2;delete f.name;f.name2=3;Reflect.ownKeys(f).join()+":"+(f.prototype.constructor===f)': 'length,prototype,x,y,name2:true'
		'function f(){}var p=f.prototype;p.a=1;p.b=2;Reflect.ownKeys(p).join()+":"+Object.keys(new f).length':            'constructor,a,b:0'
		'var fs=[];for(var i=0;i<3;i++)fs.push(function(){return i});fs.map(g=>g.name+g.length).join()+fs[0]()':          '0,0,03'
	} {
		assert object_creation_eval(source)! == expected, source
	}
}
