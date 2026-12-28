module libjs

import os
import rand

struct DeferredGraphImport {
	referrer ImportedModuleReferrer
	request ModuleRequest
	payload ImportedModulePayload
}

@[heap]
struct ModuleGraphFixture {
mut:
	vm &VM
	realm &Realm
	sources map[string]string
	modules map[string]&SourceTextModule
	requests map[string]int
	pending []DeferredGraphImport
	deferred bool
}

fn new_module_graph_fixture(sources map[string]string) !&ModuleGraphFixture {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut fixture := &ModuleGraphFixture{vm:vm,realm:vm.realm(),sources:sources}
	for filename,source in sources {
		fixture.modules[filename]=SourceTextModule.parse(source,fixture.realm,filename,unsafe { nil })!
	}
	vm.host_load_imported_module=fn [fixture] (referrer ImportedModuleReferrer,request ModuleRequest,_ voidptr,payload ImportedModulePayload) {
		mut owner := unsafe { &ModuleGraphFixture(fixture) }
		key := os.clean_path(os.join_path(os.dir(referrer.filename()),request.module_specifier.str()))
		owner.requests[key]=(owner.requests[key] or { 0 })+1
		operation := DeferredGraphImport{referrer,request,payload}
		if owner.deferred { owner.pending << operation } else { owner.complete(operation) }
	}
	return fixture
}

fn (mut fixture ModuleGraphFixture) complete(operation DeferredGraphImport) {
	key := os.clean_path(os.join_path(os.dir(operation.referrer.filename()),operation.request.module_specifier.str()))
	result := if target := fixture.modules[key] { ModuleLoadResult.from_module(Module(target)) } else {
		ModuleLoadResult.from_error(fixture.vm.throw_error(.syntax_error,'Missing fixture module ${key}'))
	}
	finish_loading_imported_module(operation.referrer,operation.request,operation.payload,result)
}

fn (mut fixture ModuleGraphFixture) load_and_link(filename string) !&SourceTextModule {
	mut entry := fixture.modules[filename] or { return error('Missing entry') }
	capability := entry.load_requested_modules(mut fixture.vm,unsafe { nil })
	if capability.promise.state==.rejected { return throw_completion(capability.promise.result) }
	assert capability.promise.state==.fulfilled
	entry.link(mut fixture.vm)!
	return entry
}

fn test_top_level_await_keeps_the_frame_and_delays_dependents() {
	mut fixture := new_module_graph_fixture({
		'/main.js': 'import {n} from "./dep.js"; export default n+1;'
		'/dep.js': 'export let n; {let base=40;try{await Promise.reject(1)}catch(e){n=base+e;}}'
	})!
	mut entry := fixture.load_and_link('/main.js')!
	dep := fixture.modules['/dep.js']!
	evaluation := entry.evaluate(mut fixture.vm)!
	assert evaluation.promise.state == .pending
	assert dep.execution_snapshot().status == 'evaluating_async'
	assert dep.module_executable?.instructions.len > 0
	assert fixture.vm.interpreter_stack().depth() == 0
	$if gcboehm ? { gc_collect() }
	fixture.vm.run_queued_promise_jobs()
	assert evaluation.promise.state == .fulfilled
	assert entry.export_value(mut fixture.vm, utf16_string('default'))!.as_double() == 42
	assert dep.module_executable?.instructions.len == 0
	assert fixture.vm.interpreter_stack().depth() == 0
	assert fixture.vm.take_promise_job_errors().len == 0
}

fn test_async_cycle_and_dynamic_import_share_the_cycle_root_result() {
	mut fixture := new_module_graph_fixture({
		'/main.js': 'import "./cycle.js"; export const n=await 42;'
		'/cycle.js': 'import "./main.js"; export const marker=1;'
		'/bootstrap.js': 'const ns=await import("./cycle.js"); export default ns.marker;'
	})!
	mut entry := fixture.load_and_link('/main.js')!
	evaluation := entry.evaluate(mut fixture.vm)!
	mut cycle := fixture.modules['/cycle.js']!
	assert voidptr(cycle.evaluate(mut fixture.vm)!) == voidptr(evaluation)
	mut bootstrap := fixture.load_and_link('/bootstrap.js')!
	boot := bootstrap.evaluate(mut fixture.vm)!
	assert boot.promise.state == .pending
	fixture.vm.run_queued_promise_jobs()
	assert evaluation.promise.state == .fulfilled
	assert boot.promise.state == .fulfilled
	assert bootstrap.export_value(mut fixture.vm, utf16_string('default'))!.as_double() == 1
	assert fixture.vm.take_promise_job_errors().len == 0
}

fn test_unblocked_sync_failure_rejects_transitive_async_dependents() {
	mut fixture := new_module_graph_fixture({
		'/main.js': 'import "./mid.js"; throw 99;'
		'/mid.js': 'import "./dep.js"; throw 42;'
		'/dep.js': 'await 0;'
		'/bootstrap.js': 'export default await import("./main.js").catch(reason=>reason);'
	})!
	mut entry := fixture.load_and_link('/main.js')!
	evaluation := entry.evaluate(mut fixture.vm)!
	assert evaluation.promise.state == .pending
	mut bootstrap := fixture.load_and_link('/bootstrap.js')!
	assert evaluation.promise.state == .pending
	boot := bootstrap.evaluate(mut fixture.vm)!
	fixture.vm.run_queued_promise_jobs()
	assert evaluation.promise.state == .rejected
	assert evaluation.promise.result.as_double() == 42
	assert boot.promise.state == .fulfilled
	assert bootstrap.export_value(mut fixture.vm, utf16_string('default'))!.as_double() == 42
}

fn test_rejected_async_cycle_keeps_its_other_suspended_body_executable() {
	mut fixture := new_module_graph_fixture({
		'/main.js': 'import "./a.js"; import "./b.js";'
		'/a.js': 'import "./main.js"; await 0; throw 42;'
		'/b.js': 'import "./main.js"; export const witness=await new Promise(r=>globalThis.release=r);'
	})!
	mut entry := fixture.load_and_link('/main.js')!
	evaluation := entry.evaluate(mut fixture.vm)!
	fixture.vm.run_queued_promise_jobs()
	assert evaluation.promise.state == .rejected
	assert evaluation.promise.result.as_double() == 42
	b := fixture.modules['/b.js']!
	assert b.module_executable?.instructions.len > 0
	mut release_script := Script.parse('release(7)', fixture.realm, '/release.js', unsafe { nil })!
	fixture.vm.run(mut release_script)!
	fixture.vm.run_queued_promise_jobs()
	assert b.export_value(mut fixture.vm, utf16_string('witness'))!.as_double() == 7
	assert b.module_executable?.instructions.len == 0
	assert fixture.vm.take_promise_job_errors().len == 0
}

fn test_evaluated_module_releases_bytecode_and_keeps_lazy_exports() {
	mut fixture := new_module_graph_fixture({
		'/a.js': 'export class Counter { value=40; } export function current(){return new Counter().value+2}'
		'/b.js': 'export {current as read} from "./a.js";'
	})!
	mut original := fixture.load_and_link('/a.js')!
	assert original.module_executable?.instructions.len > 0
	first := original.evaluate(mut fixture.vm)!
	assert first.promise.state == .fulfilled
	assert original.module_executable?.instructions.cap == 0
	assert original.module_executable?.operand_slots.cap == 0
	assert voidptr(original.evaluate(mut fixture.vm)!) == voidptr(first)
	$if gcboehm ? { gc_collect() }
	mut reexport := fixture.load_and_link('/b.js')!
	assert reexport.evaluate(mut fixture.vm)!.promise.state == .fulfilled
	function := reexport.export_value(mut fixture.vm, utf16_string('read'))!
	assert function.as_object().source_text()?.str() == 'function current(){return new Counter().value+2}'
	assert call(mut fixture.vm, function, js_undefined(), [])!.as_double() == 42
}

fn test_module_graph_imports_and_reexports_retain_live_binding_identity() {
	mut fixture := new_module_graph_fixture({
		'/a.js':'export let n=1;export function inc(){n++}'
		'/bridge.js':'export {n as value,inc} from "./a.js";export * from "./a.js";'
		'/main.js':'import {value,inc} from "./bridge.js";export function current(){return value}inc();export default value;'
	})!
	mut entry := fixture.load_and_link('/main.js')!
	assert entry.evaluate(mut fixture.vm)!.promise.state==.fulfilled
	assert entry.export_value(mut fixture.vm,utf16_string('default'))!.as_double()==2
	function := entry.export_value(mut fixture.vm,utf16_string('current'))!
	assert call(mut fixture.vm,function,js_undefined(),[])!.as_double()==2
	a := fixture.modules['/a.js']!
	call(mut fixture.vm,a.export_value(mut fixture.vm,utf16_string('inc'))!,js_undefined(),[])!
	assert call(mut fixture.vm,function,js_undefined(),[])!.as_double()==3
	assert entry.export_value(mut fixture.vm,utf16_string('default'))!.as_double()==2
	assert fixture.requests['/a.js']==1
	assert fixture.vm.execution_context_stack().len==1
	assert fixture.vm.interpreter_stack().depth()==0
}

fn test_module_graph_cycles_hoist_functions_and_preserve_lexical_tdz() {
	mut fixture := new_module_graph_fixture({
		'/a.js':'import {readB} from "./b.js";export let a=1;export function readA(){return a}export const total=readB();'
		'/b.js':'import {readA} from "./a.js";export function readB(){return 2}export const seen=typeof readA;'
	})!
	mut entry := fixture.load_and_link('/a.js')!
	assert entry.evaluate(mut fixture.vm)!.promise.state==.fulfilled
	assert entry.export_value(mut fixture.vm,utf16_string('total'))!.as_double()==2
	b := fixture.modules['/b.js']!
	assert b.export_value(mut fixture.vm,utf16_string('seen'))!.as_string().str()=='function'
	mut failure := new_module_graph_fixture({
		'/a.js':'import {b} from "./b.js";export const a=1;'
		'/b.js':'import {a} from "./a.js";globalThis.attempts=(globalThis.attempts||0)+1;export const b=a;'
	})!
	mut root := failure.load_and_link('/a.js')!
	first := root.evaluate(mut failure.vm)!
	assert first.promise.state==.rejected
	assert first.promise.result.as_object().error_kind()?==.reference_error
	assert voidptr(root.evaluate(mut failure.vm)!)==voidptr(first)
	mut failed_child := failure.modules['/b.js']!
	assert failed_child.evaluate(mut failure.vm)!.promise.state==.rejected
	mut global := failure.realm.global_object_record()
	assert global.get(mut failure.vm,PropertyName.from_str('attempts'))!.as_double()==1
}

fn test_module_graph_namespace_reads_are_live_readonly_and_have_stable_identity() {
	mut fixture := new_module_graph_fixture({
		'/a.js':'let ten=10,two=2;export {ten as "10",two as "2"};export let n=1;export function inc(){n++}'
		'/bridge.js':'export * as bag from "./a.js";export {n as alias} from "./a.js";'
		'/main.js':'import * as ns from "./a.js";import {bag} from "./bridge.js";export function current(){return ns.n+bag.n}export function ownsExports(){return Object.hasOwn(ns,"n") && Object.prototype.hasOwnProperty.call(bag,"10") && !Object.hasOwn(ns,"missing")}export {ns};'
	})!
	mut entry := fixture.load_and_link('/main.js')!
	mut a := fixture.modules['/a.js']!
	mut bridge := fixture.modules['/bridge.js']!
	mut namespace := a.get_module_namespace(mut fixture.vm)!
	mut bridge_namespace := bridge.get_module_namespace(mut fixture.vm)!
	if _ := bridge_namespace.get(mut fixture.vm,PropertyName.from_str('alias')) {
		assert false,'Namespace getter must observe the uninitialized binding'
	} else {
		assert thrown_value(err).as_object().error_kind()?==.reference_error
	}
	assert entry.evaluate(mut fixture.vm)!.promise.state==.fulfilled
	assert voidptr(namespace)==voidptr(a.get_module_namespace(mut fixture.vm)!)
	assert namespace.internal_get_prototype_of()==none
	assert !namespace.internal_is_extensible()
	assert namespace.has_own_property(PropertyName.from_str('n'))
	assert namespace.has_own_property(PropertyName.from_str('10'))
	assert !namespace.has_own_property(PropertyName.from_str('missing'))
	keys := namespace.own_property_keys()
	assert keys[0].equals(PropertyName.from_str('10'))
	assert keys[1].equals(PropertyName.from_str('2'))
	assert namespace.get(mut fixture.vm,PropertyName.from_str('n'))!.as_double()==1
	assert bridge_namespace.get(mut fixture.vm,PropertyName.from_str('alias'))!.as_double()==1
	assert voidptr(bridge_namespace.get(mut fixture.vm,PropertyName.from_str('bag'))!.as_object())==voidptr(namespace)
	assert !namespace.internal_set(mut fixture.vm,PropertyName.from_str('n'),Value.from_i32(9),Value.from_object(namespace))!
	call(mut fixture.vm,a.export_value(mut fixture.vm,utf16_string('inc'))!,js_undefined(),[])!
	assert namespace.get(mut fixture.vm,PropertyName.from_str('n'))!.as_double()==2
	assert bridge_namespace.get(mut fixture.vm,PropertyName.from_str('alias'))!.as_double()==2
	assert call(mut fixture.vm,entry.export_value(mut fixture.vm,utf16_string('current'))!,js_undefined(),[])!.as_double()==4
	assert voidptr(entry.export_value(mut fixture.vm,utf16_string('ns'))!.as_object())==voidptr(namespace)
	assert call(mut fixture.vm, entry.export_value(mut fixture.vm, utf16_string('ownsExports'))!, js_undefined(), [])!.as_bool()
}

fn test_large_module_namespace_indexes_live_exports_by_exact_property_key() {
	mut source := 'export let live=1; export function change(){live++}' +
		'export {live as "10",live as "2",live as "02",live as "é"};'
	for index in 0 .. 24 {
		source += 'export const item${index}=${index};'
	}
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut entry := SourceTextModule.parse(source, vm.realm(), 'namespace.js', unsafe { nil })!
	entry.link(mut vm)!
	mut namespace := entry.get_module_namespace(mut vm)!
	owner := namespace.exotic_object_slots().host_properties?
	if owner is ModuleNamespaceProperties {
		assert (owner.positions.count > 0) == index_module_namespace_properties
	} else {
		assert false
	}
	key := PropertyName.from_number(2)
	if _ := namespace.get(mut vm, key) {
		assert false, 'A namespace getter must observe the TDZ'
	} else {
		assert thrown_value(err).as_object().error_kind()? == .reference_error
	}
	evaluation := entry.evaluate(mut vm)!
	assert evaluation.promise.state == .fulfilled
	keys := namespace.own_property_keys()
	assert keys[0].equals(PropertyName.from_str('02'))
	assert keys[1].equals(PropertyName.from_number(10))
	assert keys[2].equals(key)
	assert namespace.get(mut vm, PropertyName.from_str('item23'))!.as_double() == 23
	assert !namespace.has_own_property(PropertyName.from_str('item24'))
	tag := PropertyName.from_symbol(vm.well_known_symbol_to_string_tag())
	assert namespace.get(mut vm, tag)!.as_string().str() == 'Module'
	change := namespace.get(mut vm, PropertyName.from_str('change'))!
	call(mut vm, change, js_undefined(), [])!
	for name in [key, PropertyName.from_str('02'), PropertyName.from_str('é')] {
		assert namespace.get(mut vm, name)!.as_double() == 2
	}
}

fn test_namespace_inherited_reads_keep_live_getter_and_missing_key_semantics() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut entry := SourceTextModule.parse('export let live=1; export function change(){live=42}',
		vm.realm(), 'inherited.js', unsafe { nil })!
	entry.link(mut vm)!
	namespace := entry.get_module_namespace(mut vm)!
	child := Object.create(vm.realm(), namespace)
	key := PropertyName.from_str('live')
	descriptor := namespace.get_own_property_checked(mut vm, key)!.descriptor?
	getter := descriptor.getter?
	if _ := child.get(mut vm, key) {
		assert false, 'Uninitialized inherited export must throw'
	} else {
		assert thrown_value(err).as_object().error_kind()? == .reference_error
	}
	evaluation := entry.evaluate(mut vm)!
	assert evaluation.promise.state == .fulfilled
	assert child.get(mut vm, key)!.as_double() == 1
	call(mut vm, namespace.get(mut vm, PropertyName.from_str('change'))!, js_undefined(), [])!
	assert child.get(mut vm, key)!.as_double() == 42
	assert call(mut vm, getter, js_undefined(), [])!.as_double() == 42
	assert child.get(mut vm, PropertyName.from_str('missing'))!.is_undefined()
}

fn test_module_namespace_lookup_handles_a_colliding_position() {
	key := PropertyName.from_str('present')
	alias := PropertyName.from_str('other')
	mut properties := &ModuleNamespaceProperties{properties: [
		ModuleNamespaceProperty{key: key, getter: Value.from_i32(1)},
		ModuleNamespaceProperty{key: alias, getter: Value.from_i32(2)},
	]}
	// Model a hash shared by two keys by retaining the other key's row.
	properties.positions.set(property_lookup_hash(key), 1)
	descriptor := properties.get_own_property(key)?
	assert descriptor.getter?.as_double() == 1
	missing := PropertyName.from_str('missing')
	properties.positions.set(property_lookup_hash(missing), 1)
	assert properties.get_own_property(missing) == none
}

fn test_module_graph_ambiguous_stars_are_omitted_and_named_imports_fail_before_evaluation() {
	for source in ['import {x} from "./barrel.js";', 'export {x} from "./barrel.js";'] {
		mut fixture := new_module_graph_fixture({
			'/a.js':'export const x=1;'
			'/b.js':'export const x=2;'
			'/barrel.js':'export * from "./a.js";export * from "./b.js";'
			'/main.js':source
		})!
		fixture.load_and_link('/main.js') or {
			assert thrown_value(err).as_object().error_kind()?==.syntax_error
			assert fixture.modules['/main.js']!.module_status==.unlinked
			continue
		}
		assert false,'Ambiguous named exports must fail during linking'
	}
	mut fixture := new_module_graph_fixture({
		'/a.js':'export const x=1;'
		'/b.js':'export const x=2;'
		'/barrel.js':'export * from "./a.js";export * from "./b.js";'
		'/main.js':'import * as ns from "./barrel.js";export default ns.x;'
	})!
	mut root := fixture.load_and_link('/main.js')!
	assert root.evaluate(mut fixture.vm)!.promise.state==.fulfilled
	assert root.export_value(mut fixture.vm,utf16_string('default'))!.is_undefined()
}

fn test_module_export_resolution_continues_after_a_cyclic_star_branch() {
	mut fixture := new_module_graph_fixture({
		'/entry.js': 'import {value as local} from "./relay.js"; export {local as value};'
		'/relay.js': 'import "./leaf.js"; export * from "./cycle.js"; export * from "./leaf.js";'
		'/cycle.js': 'export * from "./relay.js";'
		'/leaf.js': 'export let value=41; export function increment(){value++}'
	})!
	mut entry := fixture.load_and_link('/entry.js')!
	evaluation := entry.evaluate(mut fixture.vm)!
	assert evaluation.promise.state == .fulfilled
	before := entry.export_value(mut fixture.vm, utf16_string('value'))!
	assert before.as_double() == 41
	leaf := fixture.modules['/leaf.js']!
	increment := leaf.export_value(mut fixture.vm, utf16_string('increment'))!
	call(mut fixture.vm, increment, js_undefined(), [])!
	after := entry.export_value(mut fixture.vm, utf16_string('value'))!
	assert after.as_double() == 42
	assert entry.resolve_module_export(utf16_string('missing'), []) == none
}

fn test_module_graph_loading_can_complete_asynchronously_and_rejects_once() {
	mut fixture := new_module_graph_fixture({
		'/a.js':'import "./b.js";import "./c.js";'
		'/b.js':'import "./d.js";'
		'/c.js':'import "./d.js";'
		'/d.js':'globalThis.sharedRuns=(globalThis.sharedRuns||0)+1;'
	})!
	fixture.deferred=true
	mut root := fixture.modules['/a.js']!
	loading := root.load_requested_modules(mut fixture.vm,unsafe { nil })
	assert loading.promise.state==.pending
	for fixture.pending.len>0 { operation := fixture.pending[0];fixture.pending.delete(0);fixture.complete(operation) }
	assert loading.promise.state==.fulfilled
	root.link(mut fixture.vm)!
	assert root.evaluate(mut fixture.vm)!.promise.state==.fulfilled
	mut globals := fixture.realm.global_object_record()
	assert globals.get(mut fixture.vm,PropertyName.from_str('sharedRuns'))!.as_double()==1
	mut failed := new_module_graph_fixture({'/main.js':'import "./missing.js";import "./late.js";','/late.js':'export const x=1;'})!
	failed.deferred=true
	mut entry := failed.modules['/main.js']!
	result := entry.load_requested_modules(mut failed.vm,unsafe { nil })
	for failed.pending.len>0 { operation := failed.pending[0];failed.pending.delete(0);failed.complete(operation) }
	assert result.promise.state==.rejected
	assert result.promise.result.as_object().error_kind()?==.syntax_error
}

fn test_failed_graph_load_keeps_transitive_dependencies_retryable() {
	mut fixture := new_module_graph_fixture({
		'/start.js': 'import { answer } from "./shared.js"; export default answer;'
		'/shared.js': 'import { value } from "./deferred.js"; export const answer = value + 1;'
		'/other.js': 'export { answer } from "./shared.js";'
	})!
	fixture.deferred = true
	mut start := fixture.modules['/start.js']!
	shared := fixture.modules['/shared.js']!
	failed := start.load_requested_modules(mut fixture.vm, unsafe { nil })
	fixture.complete(fixture.pending.pop())
	assert failed.promise.state == .pending
	assert !shared.graph_load_complete
	fixture.complete(fixture.pending.pop())
	assert failed.promise.state == .rejected
	assert !start.graph_load_complete
	assert !shared.graph_load_complete

	fixture.modules['/deferred.js'] = SourceTextModule.parse('export const value = 41;',
		fixture.realm, '/deferred.js', unsafe { nil })!
	retry := start.load_requested_modules(mut fixture.vm, unsafe { nil })
	assert retry.promise.state == .pending
	assert fixture.pending.len == 1
	fixture.complete(fixture.pending.pop())
	assert retry.promise.state == .fulfilled
	assert start.graph_load_complete == skip_loaded_module_graphs
	assert shared.graph_load_complete == skip_loaded_module_graphs

	mut other := fixture.modules['/other.js']!
	later := other.load_requested_modules(mut fixture.vm, unsafe { nil })
	assert later.promise.state == .pending
	fixture.complete(fixture.pending.pop())
	assert later.promise.state == .fulfilled
	assert fixture.pending.len == 0
	assert fixture.requests['/deferred.js'] == 2
	start.link(mut fixture.vm)!
	other.link(mut fixture.vm)!
	evaluation := other.evaluate(mut fixture.vm)!
	assert evaluation.promise.state == .fulfilled
	assert other.export_value(mut fixture.vm, utf16_string('answer'))!.as_double() == 42
}

fn test_module_graph_uses_one_execution_budget_for_all_dependency_bodies() {
	mut fixture := new_module_graph_fixture({
		'/b.js':'for(var i=0;i<60;i++){}export const n=1;'
		'/main.js':'import {n} from "./b.js";for(var i=0;i<60;i++){}globalThis.finished=n;'
	})!
	mut root := fixture.load_and_link('/main.js')!
	result := root.evaluate_with_limits(mut fixture.vm,ExecutionLimits{max_instructions:1000})!
	assert result.promise.state==.rejected
	assert result.promise.result.as_object().error_message()?.contains('instruction budget')
	mut later := Script.parse('6*7',fixture.realm,'later.js',unsafe { nil })!
	assert fixture.vm.run(mut later)!.as_double()==42
}

fn test_import_bindings_reject_assignment_without_changing_the_exporter() {
    mut fixture := new_module_graph_fixture({
        '/a.js':'export let n=1;'
        '/main.js':'import {n} from "./a.js";n=9;'
    })!
    mut root := fixture.load_and_link('/main.js')!
    result := root.evaluate(mut fixture.vm)!
    assert result.promise.state==.rejected
    assert result.promise.result.as_object().error_kind()?==.type_error
    assert fixture.modules['/a.js']!.export_value(mut fixture.vm,utf16_string('n'))!.as_double()==1
}

fn test_module_requests_deduplicate_attribute_sets_without_requiring_key_order() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	module_record := SourceTextModule.parse('import "./a.js" with {type:"json",mode:"x"};' +
		'import "./b.js";export * from "./a.js" with {mode:"x",type:"json"};' +
		'import "./a.js" with {mode:"y",type:"json"};', vm.realm(), '/main.js', unsafe { nil })!
	mut requests := module_record.requested_module_requests()
	assert requests.map(it.module_specifier.str()) == ['./a.js', './b.js', './a.js']
	assert requests[0].attributes[0].key.str() == 'type'
	assert requests[2].attributes[0].value.str() == 'y'
	requests[0].attributes[0].value = utf16_string('edited')
	requests.delete(1)
	retained := module_record.requested_module_requests()
	assert retained.len == 3
	assert retained[0].attributes[0].value.str() == 'json'
}

fn test_graph_requests_are_isolated_from_host_edits_to_cached_module_attributes() {
	mut fixture := new_module_graph_fixture({
		'/source.js': 'export let value=42;'
		'/entry.js': 'import {value} from "./source.js" with {mode:"x"};' +
			'export const answer=value;import "./source.js" with {mode:"x"};'
	})!
	mut entry := fixture.modules['/entry.js']!
	summary := entry.module_summary()?
	mut writer := CodeWriter{}
	writer.module_summary(summary)
	mut reader := CodeReader{bytes: writer.bytes, views: true}
	entry.summary_ = reader.module_summary()!
	source := fixture.modules['/source.js']!
	fixture.vm.host_load_imported_module = fn [source] (referrer ImportedModuleReferrer,
		request ModuleRequest, _ voidptr, payload ImportedModulePayload) {
		original := own_module_request(request)
		mut attrs := unsafe { request.attributes }
		attrs[0].value = utf16_string('host edit')
		finish_loading_imported_module(referrer, original, payload,
			ModuleLoadResult.from_module(Module(source)))
	}
	loading := entry.load_requested_modules(mut fixture.vm, unsafe { nil })
	assert loading.promise.state == .fulfilled
	assert entry.loaded.len == 1
	requests := entry.requested_module_requests()
	assert requests[0].attributes[0].value.str() == 'x'
	entry.link(mut fixture.vm)!
	result := entry.evaluate(mut fixture.vm)!
	assert result.promise.state == .fulfilled
	answer := entry.export_value(mut fixture.vm, utf16_string('answer'))!
	assert answer.as_double() == 42
}

// Hinted module reads see live import bindings, namespace imports, local
// lexical bindings and their TDZ, and imports of re-exports, on every call.
fn test_module_binding_hints_follow_live_imports_and_locals() {
	mut fixture := new_module_graph_fixture({
		'/a.js':'export let n=1;export function inc(){n++}export const k=10;'
		'/re.js':'export {n as m} from "./a.js";'
		'/main.js':'import {n,inc,k} from "./a.js";import * as ns from "./a.js";import {m} from "./re.js";' +
			'const base=100;let late;function read(){return n+k+base+ns.n+m}' +
			'function readLate(){try{return early}catch(e){return e.name}}' +
			'export function run(){var s=[];for(var i=0;i<3;i++){s.push(read());inc()}return s.join()+":"+readLate()}' +
			'export const first=readLate();const early=5;'
	})!
	mut entry := fixture.load_and_link('/main.js')!
	assert entry.evaluate(mut fixture.vm)!.promise.state==.fulfilled
	assert entry.export_value(mut fixture.vm,utf16_string('first'))!.as_string().str()=='ReferenceError'
	run := entry.export_value(mut fixture.vm,utf16_string('run'))!
	assert call(mut fixture.vm,run,js_undefined(),[])!.as_string().str()=='113,116,119:5'
	assert call(mut fixture.vm,run,js_undefined(),[])!.as_string().str()=='122,125,128:5'
}

fn test_compiled_module_binding_reads_follow_live_exports() {
	temporary := os.getenv_opt('TMPDIR') or { os.temp_dir() }
	cache := os.join_path(temporary, 'vox-native-module-binding-' + rand.uuid_v4())
	defer { os.rmdir_all(cache) or {} }
	defer { set_native_scoped_binding_reads_for_testing(true) }
	mut fixture := new_module_graph_fixture({
		'/origin.js': 'export let n=1;export function increment(){n++}'
		'/relay.js': 'export {n as live,increment} from "./origin.js";'
		'/main.js': 'import {live,increment} from "./relay.js";let local=40;' +
			'export function read(){increment();return local+live}'
	})!
	fixture.vm.use_immutable_compiler_executables(true)!
	fixture.vm.profile_native_code()!
	defer { fixture.vm.close_native_code() or {} }
	mut entry := fixture.load_and_link('/main.js')!
	mut environment := entry.module_environment?
	name := utf16_string('live')
	mut coordinate := no_binding_hint
	assert fixture.vm.native_binding_value(&name, &coordinate, Environment(environment)).is_special_empty_value()
	assert coordinate == no_binding_hint
	if _ := environment.get_binding_value(mut fixture.vm, name, true) {
		assert false
	} else {
		assert thrown_value(err).as_object().error_kind()? == .reference_error
	}
	assert entry.evaluate(mut fixture.vm)!.promise.state == .fulfilled
	read := entry.export_value(mut fixture.vm, utf16_string('read'))!
	assert call(mut fixture.vm, read, js_undefined(), [])!.as_i32() == 42
	fixture.vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	for index, enabled in [false, true] {
		set_native_scoped_binding_reads_for_testing(enabled)
		fixture.vm.diagnose_native_code(true)!
		for offset in 0 .. 3 {
			assert call(mut fixture.vm, read, js_undefined(), [])!.as_i32() == 43 + index * 3 + offset
		}
		activity := fixture.vm.diagnose_native_code(false)!
		assert activity.entries >= 3
		assert (activity.native_binding_steps >= 9) == enabled
		assert (activity.native_binding_hint_hits >= 9) == enabled
		assert (activity.native_module_binding_steps >= 9) == enabled
		assert (activity.native_direct_hinted_import_steps >= 6) == (enabled && direct_hinted_import_reads)
	}
}

fn test_indexed_module_import_names_preserve_live_bindings_and_exact_lookup() {
	mut fixture := new_module_graph_fixture({
		'/origin.js': 'export let n=1;export function increment(){n++}export const k=2;'
		'/relay.js': 'export {n as live,k} from "./origin.js";'
		'/main.js': 'import {live,k as c,k as d,k as e,k as f,k as g,k as h,k as i} from "./relay.js";' +
			'import {increment} from "./origin.js";let local=18;' +
			'export function run(){increment();local++;return live+c+d+e+f+g+h+i+local}' +
			'export function fail(){live=100}'
	})!
	mut entry := fixture.load_and_link('/main.js')!
	assert entry.evaluate(mut fixture.vm)!.promise.state == .fulfilled
	mut environment := entry.module_environment?
	assert environment.import_positions.count == 9
	live := utf16_string('live')
	local := utf16_string('local')
	assert environment.find_import_binding(local) == -1
	position := environment.find_import_binding(live)
	assert position >= 0
	hint := u32(position) | module_import_hint
	assert environment.hinted_binding_matches(hint, &live)
	live_copy := utf16_string_from_code_units(live.code_units())
	assert environment.hinted_binding_matches(hint, &live_copy)
	slot := environment.native_hinted_import_binding(hint, &live_copy)
	assert slot != unsafe { nil } && slot.value.as_i32() == 1
	wrong_name := utf16_string('lived')
	assert !environment.hinted_binding_matches(hint, &wrong_name)
	wrong_unit := utf16_string('lime')
	assert !environment.hinted_binding_matches(hint, &wrong_unit)
	assert environment.native_hinted_import_binding(hint, &wrong_unit) == unsafe { nil }
	out_of_range := u32(environment.imports.len) | module_import_hint
	assert environment.native_hinted_import_binding(out_of_range, &live) == unsafe { nil }
	other := environment.find_import_binding(utf16_string('c'))
	assert other >= 0 && other != position
	// Model colliding names by pointing a populated hash at another import.
	environment.import_positions.set(binding_lookup_hash(live), other)
	environment.import_positions.set(binding_lookup_hash(local), other)
	assert environment.find_import_binding(live) == position
	assert environment.find_import_binding(local) == -1
	run := entry.export_value(mut fixture.vm, utf16_string('run'))!
	assert call(mut fixture.vm, run, js_undefined(), [])!.as_double() == 35
	assert call(mut fixture.vm, run, js_undefined(), [])!.as_double() == 37
	fail := entry.export_value(mut fixture.vm, utf16_string('fail'))!
	if _ := call(mut fixture.vm, fail, js_undefined(), []) {
		assert false
	}
	assert fixture.modules['/origin.js']!.export_value(mut fixture.vm, utf16_string('n'))!.as_double() == 3
}

fn test_large_named_export_lists_resolve_live_aliases_after_cache_decode() {
	mut declarations := 'export let value=40;export function advance(){value++}'
	mut aliases := []string{}
	for index in 0 .. 18 {
		declarations += 'export const constant${index}=${index};'
		aliases << 'constant${index}'
	}
	aliases << 'value as "λ"'
	aliases << 'value as ""'
	aliases << 'advance'
	mut fixture := new_module_graph_fixture({
		'/source.js': declarations
		'/relay.js': 'export {${aliases.join(',')}} from "./source.js";'
		'/other.js': 'export default 100;export const constant0=900;export const additional=42;'
		'/mixed.js': 'export {${aliases.join(',')}} from "./source.js";export * from "./other.js";'
		'/main.js': 'import {"λ" as live, constant17, advance} from "./relay.js";' +
			'export function read(){advance();return live+constant17}'
	})!
	mut relay := fixture.modules['/relay.js']!
	summary := relay.module_summary()?
	mut writer := CodeWriter{}
	writer.module_summary(summary)
	mut reader := CodeReader{bytes: writer.bytes, views: true}
	decoded := reader.module_summary()!
	mut round_trip := CodeWriter{}
	round_trip.module_summary(decoded)
	assert round_trip.bytes == writer.bytes
	relay.summary_ = decoded
	statement := decoded.statements[0]
	lambda := utf16_string('λ')
	relay_names := relay.module_export_names([])
	assert relay_names.len == aliases.len
	assert relay_names[0] == utf16_string('constant0')
	assert relay_names[18] == lambda
	assert relay_names[19] == utf16_string('')
	assert relay_names[20] == utf16_string('advance')
	if index_module_export_lists {
		assert decoded.indexed_export_names()? == relay_names
	}
	assert statement.named_export_position(lambda) == 18
	assert statement.named_export_position(utf16_string('')) == 19
	missing := utf16_string('δ')
	assert statement.named_export_position(missing) == -1
	if index_module_export_lists {
		mut positions := unsafe { statement.export_positions }
		assert positions != unsafe { nil }
		assert positions.count == aliases.len
		// Pretend the hash belongs to another row. Compare the full UTF-16
		// spelling on a hit, including when the requested name is absent.
		positions.set(utf16_lookup_hash(lambda), 17)
		positions.set(utf16_lookup_hash(missing), 17)
		assert statement.named_export_position(lambda) == 18
		assert statement.named_export_position(missing) == -1
	}
	mut main := fixture.load_and_link('/main.js')!
	assert main.evaluate(mut fixture.vm)!.promise.state == .fulfilled
	read := main.export_value(mut fixture.vm, utf16_string('read'))!
	assert call(mut fixture.vm, read, js_undefined(), [])!.as_double() == 58
	assert relay.export_value(mut fixture.vm, utf16_string(''))!.as_double() == 41
	assert call(mut fixture.vm, read, js_undefined(), [])!.as_double() == 59
	assert relay.export_value(mut fixture.vm, lambda)!.as_double() == 42

	mut mixed := fixture.load_and_link('/mixed.js')!
	mixed_summary := mixed.module_summary()?
	assert mixed_summary.indexed_export_names() == none
	mixed_names := mixed.module_export_names([])
	assert mixed_names.len == relay_names.len + 1
	assert mixed_names[..relay_names.len] == relay_names
	assert mixed_names.last() == utf16_string('additional')
	evaluation := mixed.evaluate(mut fixture.vm)!
	assert evaluation.promise.state == .fulfilled
	original := mixed.export_value(mut fixture.vm, utf16_string('constant0'))!
	assert original.as_double() == 0
}

fn test_module_export_binding_validation_checks_exact_names_before_environment_setup() {
	mut declarations := 'export const λ=42;'
	for index in 0 .. 64 {
		declarations += 'export const binding${index}=${index};'
	}
	mut fixture := new_module_graph_fixture({'/entry.js': declarations})!
	mut entry := fixture.modules['/entry.js']!
	mut executable := entry.compile_module(mut fixture.vm)!
	name := utf16_string('λ')
	absent := utf16_string('δ')
	mut positions := index_export_binding_names(executable.global_bindings)
	wanted := positions.get(utf16_lookup_hash(name))?
	other := positions.get(utf16_lookup_hash(utf16_string('binding0')))?
	positions.set(utf16_lookup_hash(name), other)
	positions.set(utf16_lookup_hash(absent), other)
	assert export_binding_exists(executable.global_bindings, name, &positions)
	assert !export_binding_exists(executable.global_bindings, absent, &positions)
	entry.validate_module_exports(mut fixture.vm, executable)!
	executable.global_bindings.delete(wanted)
	if _ := fixture.load_and_link('/entry.js') {
		assert false, 'An export missing from the executable must fail during linking'
	} else {
		assert thrown_value(err).as_object().error_kind()? == .syntax_error
		assert entry.module_status == .unlinked
		assert entry.module_environment == none
	}
}

fn test_module_export_import_index_keeps_live_names_and_namespaces_across_cache_decode() {
	mut aliases := []string{}
	mut exports := []string{}
	for index in 0 .. 24 {
		aliases << if index == 0 { 'spare as alias0' } else { 'value as alias${index}' }
		exports << 'alias${index}'
	}
	aliases << 'value as λ'
	aliases << 'advance'
	exports << 'λ as "Ω"'
	exports << 'advance'
	exports << 'ns'
	mut fixture := new_module_graph_fixture({
		'/source.js': 'export let value=40;export const spare=1;export function advance(){value++}'
		'/relay.js': 'import {${aliases.join(',')}} from "./source.js";' +
			'import * as ns from "./source.js";export {${exports.join(',')}};'
		'/entry.js': 'import {"Ω" as live, alias23, advance, ns} from "./relay.js";' +
			'export function read(){advance();return live+alias23+ns.value}'
	})!
	mut relay := fixture.modules['/relay.js']!
	summary := relay.module_summary()?
	mut writer := CodeWriter{}
	writer.module_summary(summary)
	mut reader := CodeReader{bytes: writer.bytes, views: true}
	decoded := reader.module_summary()!
	mut round_trip := CodeWriter{}
	round_trip.module_summary(decoded)
	assert round_trip.bytes == writer.bytes
	relay.summary_ = decoded
	lambda := utf16_string('λ')
	missing := utf16_string('Λ')
	if index_module_export_imports {
		assert decoded.imported_locals != unsafe { nil }
		mut positions := decoded.imported_locals.positions
		other := positions.get(utf16_lookup_hash(utf16_string('alias0')))?
		positions.set(utf16_lookup_hash(lambda), other)
		positions.set(utf16_lookup_hash(missing), other)
		relay.summary_ = &ModuleSummary{
			statements: decoded.statements
			imported_locals: &ModuleImportedLocals{decoded.imported_locals.locations, positions}
		}
	}
	active := relay.module_summary()?
	assert active.find_local_import(missing) == none
	binding := active.find_local_import(lambda)?
	assert binding.import_name? == utf16_string('value')
	assert active.find_local_import(utf16_string('ns'))?.import_name == none
	mut entry := fixture.load_and_link('/entry.js')!
	evaluation := entry.evaluate(mut fixture.vm)!
	assert evaluation.promise.state == .fulfilled
	read := entry.export_value(mut fixture.vm, utf16_string('read'))!
	first := call(mut fixture.vm, read, js_undefined(), [])!
	second := call(mut fixture.vm, read, js_undefined(), [])!
	assert first.as_double() == 123
	assert second.as_double() == 126
}

fn test_large_namespace_lookup_follows_utf16_order_and_preserves_distinct_keys() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	// UTF-16 sorts a leading surrogate before the private-use BMP character.
	names := ['', '\x00', '02', '10', '2', 'a', 'a\x00', 'aa', 'ab', 'b', 'c', 'd', 'e',
		'f', 'g', 'h', 'i', 'j', 'é', '😀', '\ue000']
	mut source := ''
	for i := names.len - 1; i >= 0; i-- {
		label := names[i].replace('\x00', r'\u0000')
		source += 'const x${i}=${i};export {x${i} as "${label}"};'
	}
	mut entry := SourceTextModule.parse(source, vm.realm(), 'ordered.js', unsafe { nil })!
	entry.link(mut vm)!
	assert entry.evaluate(mut vm)!.promise.state == .fulfilled
	mut namespace := entry.get_module_namespace(mut vm)!
	keys := namespace.own_property_keys()
	for i, text in names {
		key := PropertyName.from_str(text)
		assert keys[i].equals(key), text
		assert namespace.get(mut vm, key)!.as_double() == f64(i), text
	}
	for missing in ['\x00a', '01', '1', 'a\x00a', 'z', '😁', '\ue001'] {
		assert !namespace.has_own_property(PropertyName.from_str(missing)), missing
	}
}

fn test_namespace_getter_revalidates_position_when_module_environment_changes() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut entry := SourceTextModule.parse('export let x=7', vm.realm(), 'slot.js', unsafe { nil })!
	entry.link(mut vm)!
	namespace := entry.get_module_namespace(mut vm)!
	key := PropertyName.from_str('x')
	assert entry.evaluate(mut vm)!.promise.state == .fulfilled
	assert namespace.get(mut vm, key)!.as_double() == 7
	entry.module_environment = none
	if _ := namespace.get(mut vm, key) {
		assert false, 'A cached slot cannot outlive its environment'
	} else {
		assert thrown_value(err).as_object().error_kind()? == .reference_error
	}
	mut replacement := ModuleEnvironment.create(vm.realm())
	entry.module_environment = replacement
	other := utf16_string('other')
	x := utf16_string('x')
	replacement.create_mutable_binding(mut vm, other, false)!
	replacement.initialize_binding(mut vm, other, Value.from_i32(99), .normal)!
	replacement.create_mutable_binding(mut vm, x, false)!
	if _ := namespace.get(mut vm, key) {
		assert false, 'The replacement binding is still uninitialized'
	} else {
		assert thrown_value(err).as_object().error_kind()? == .reference_error
	}
	replacement.initialize_binding(mut vm, x, Value.from_i32(42), .normal)!
	assert namespace.get(mut vm, key)!.as_double() == 42
	replacement.set_mutable_binding(mut vm, x, Value.from_i32(43), true)!
	assert namespace.get(mut vm, key)!.as_double() == 43
}

fn test_namespace_value_read_respects_getter_stack_limit_and_live_alias() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut entry := SourceTextModule.parse('let x=1; export {x as value}; export function clear(){x=undefined}',
		vm.realm(), 'alias.js', unsafe { nil })!
	entry.link(mut vm)!
	namespace := entry.get_module_namespace(mut vm)!
	assert entry.evaluate(mut vm)!.promise.state == .fulfilled
	key := PropertyName.from_str('value')
	mut stack := vm.interpreter_stack()
	limit := stack.limit
	stack.limit = stack.top_ + frame_size_in_bytes(0) - 1
	if _ := namespace.get(mut vm, key) {
		assert false, 'expected stack exhaustion'
	} else {
		assert is_throw_completion(err)
	}
	stack.limit = limit
	before := stack.next_frame_id
	assert namespace.get(mut vm, key)!.as_double() == 1
	if direct_namespace_getters && direct_namespace_values && namespace_binding_hints
		&& !native_function_profile_enabled {
		assert stack.next_frame_id == before
	}
	call(mut vm, namespace.get(mut vm, PropertyName.from_str('clear'))!, js_undefined(), [])!
	assert namespace.get(mut vm, key)!.is_undefined()
}
