// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const code_cache_module_source = 'import { base } from "./dep.js";
export let total = base;
export function add(n) { total += n; return total; }
export function describe() { return "total=" + total; }
export class Counter { count = 1; handler = () => "h"; static ready = "yes"; static { Counter.blocks = 1; } step() { return ++this.count + total; } }
export function make() { const c = new Counter(); return c.step() + ":" + Counter.ready + Counter.blocks + c.handler() + c.handler.name; }
export function never(x) { return [x, total].join("/"); }
export default function namedDefault() { return "default" }
/*' + 'x'.repeat(syntax_arena_minimum_bytes) + '*/'

@[heap]
struct CodeCacheFixture {
mut:
	vm      &VM
	modules map[string]&SourceTextModule
}

fn code_cache_fixture(mut vm VM) &CodeCacheFixture {
	mut fixture := &CodeCacheFixture{vm: vm}
	owner := fixture
	vm.host_load_imported_module = fn [owner] (referrer ImportedModuleReferrer, request ModuleRequest, _ voidptr, payload ImportedModulePayload) {
		key := '/' + request.module_specifier.str().all_after_last('/')
		result := if target := owner.modules[key] { ModuleLoadResult.from_module(Module(target)) } else {
			ModuleLoadResult.from_error(owner.vm.throw_error(.syntax_error, 'Missing fixture module ${key}'))
		}
		finish_loading_imported_module(referrer, request, payload, result)
	}
	return fixture
}

fn (mut fixture CodeCacheFixture) run(filename string) !&SourceTextModule {
	mut entry := fixture.modules[filename] or { return error('Missing ${filename}') }
	capability := entry.load_requested_modules(mut fixture.vm, unsafe { nil })
	if capability.promise.state == .rejected { return throw_completion(capability.promise.result) }
	entry.link(mut fixture.vm)!
	assert entry.evaluate(mut fixture.vm)!.promise.state == .fulfilled
	return entry
}

fn code_cache_call(mut vm VM, module_record &SourceTextModule, name string, arguments []Value) string {
	function := module_record.export_value(mut vm, utf16_string(name)) or { return 'missing ${name}' }
	result := call(mut vm, function, js_undefined(), arguments) or { return 'error' }
	return result.to_primitive_string(mut vm) or { return 'error' }.utf16.str()
}

fn test_a_released_module_runs_from_the_code_cache_without_parsing() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	if keep_parse_syntax { return }
	// First process: parse, run and compile some functions, then release.
	mut first := VM.create()
	create_simple_execution_context(mut first)
	first.enable_code_cache(directory)!
	mut a := code_cache_fixture(mut first)
	a.modules['/dep.js'] = SourceTextModule.parse('export const base = 10;', first.realm(), '/dep.js', unsafe { nil })!
	a.modules['/main.js'] = SourceTextModule.parse_with_options(code_cache_module_source, first.realm(), '/main.js',
		unsafe { nil }, ParseOptions{})!
	main := a.run('/main.js')!
	assert code_cache_call(mut first, main, 'add', [Value.from_i32(5)]) == '15'
	assert code_cache_call(mut first, main, 'describe', []) == 'total=15'
	assert code_cache_call(mut first, main, 'make', []) == '17:yes1hhandler'
	first.syntax_idle_ns = 0
	assert first.release_idle_syntax(i64(1) << 62) >= 1
	// Second process: the same text loads from the cache file.
	mut second := VM.create()
	create_simple_execution_context(mut second)
	second.enable_code_cache(directory)!
	parsed := second.load_code_cache(code_cache_module_source, ParseOptions{}) or { panic('no code cache file was loaded') }
	assert parsed.is_from_code_cache() && parsed.syntax_is_released()
	mut b := code_cache_fixture(mut second)
	b.modules['/dep.js'] = SourceTextModule.parse('export const base = 10;', second.realm(), '/dep.js', unsafe { nil })!
	b.modules['/main.js'] = &SourceTextModule{module_realm: second.realm(), module_filename: '/main.js', parsed: parsed}
	cached := b.run('/main.js')!
	assert code_cache_call(mut second, cached, 'add', [Value.from_i32(2)]) == '12'
	assert code_cache_call(mut second, cached, 'describe', []) == 'total=12'
	// Class field initializers and static blocks are stored too.
	assert code_cache_call(mut second, cached, 'make', []) == '14:yes1hhandler'
	// Linking, evaluation and the cached functions needed no syntax.
	assert parsed.syntax_is_released()
	// A function the first process never compiled parses the source again.
	assert code_cache_call(mut second, cached, 'never', [Value.from_i32(7)]) == '7/12'
	assert code_cache_call(mut second, cached, 'default', []) == 'default'
	assert !parsed.syntax_is_released()
}

fn test_a_changed_source_misses_the_code_cache() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-miss-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_code_cache(directory)!
	assert vm.load_code_cache(code_cache_module_source + ' ', ParseOptions{}) == none
	assert !vm.has_code_cache(code_cache_module_source, .module, ParseOptions{})
}

const code_cache_merge_source = 'export function a() { return "a"; }
export function b() { return "b"; }
export function c() { return "c"; }
export function field(name) { const K = class { [name] = () => 1; }; return new K()[name].name; }
/*' + 'x'.repeat(syntax_arena_minimum_bytes) + '*/'

// Runs the module in a new VM, calls `names`, then releases its syntax so the
// cache is written.
fn code_cache_visit(directory string, names []string) (&VM, &SourceTextModule) {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_code_cache(directory) or { panic(err) }
	mut fixture := code_cache_fixture(mut vm)
	parsed := vm.load_code_cache(code_cache_merge_source, ParseOptions{}) or {
		parse_source_releasable(code_cache_merge_source, .module, ParseOptions{})
	}
	fixture.modules['/main.js'] = &SourceTextModule{module_realm: vm.realm(), module_filename: '/main.js', parsed: parsed}
	main := fixture.run('/main.js') or { panic(err) }
	for name in names { assert code_cache_call(mut vm, main, name, []) == name }
	return vm, main
}

fn test_a_rewrite_keeps_the_functions_this_process_did_not_use() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-merge-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	if keep_parse_syntax { return }
	mut first, _ := code_cache_visit(directory, ['a', 'b'])
	first.syntax_idle_ns = 0
	assert first.release_idle_syntax(i64(1) << 62) >= 1
	// Fewer functions than the file stores, one of them new.
	mut second, _ := code_cache_visit(directory, ['c'])
	second.syntax_idle_ns = 0
	assert second.release_idle_syntax(i64(1) << 62) >= 1
	_, third := code_cache_visit(directory, ['a', 'b', 'c'])
	assert third.parsed.is_from_code_cache() && third.parsed.syntax_is_released()
}

// The name of the anonymous function in the field that `name` computes.
fn code_cache_field_function_name(mut vm VM, module_record &SourceTextModule, name string) string {
	return code_cache_call(mut vm, module_record, 'field', [Value.from_string(vm.create_string_from_str(name))])
}

fn test_a_named_initializer_is_not_reused_for_another_field_name() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-name-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	if keep_parse_syntax { return }
	mut first, main := code_cache_visit(directory, [])
	assert code_cache_field_function_name(mut first, main, 'one') == 'one'
	first.syntax_idle_ns = 0
	assert first.release_idle_syntax(i64(1) << 62) >= 1
	mut second, cached := code_cache_visit(directory, [])
	// 'two' compiles from syntax; the stored code is still for 'one'.
	for name in ['two', 'one', 'two'] {
		assert code_cache_field_function_name(mut second, cached, name) == name
		second.syntax_idle_ns = 0
		second.release_idle_syntax(i64(1) << 62)
	}
	mut third, again := code_cache_visit(directory, [])
	for name in ['two', 'one'] { assert code_cache_field_function_name(mut third, again, name) == name }
}

fn test_a_module_without_compiled_functions_is_stored() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-empty-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	if keep_parse_syntax { return }
	mut first, _ := code_cache_visit(directory, [])
	first.syntax_idle_ns = 0
	assert first.release_idle_syntax(i64(1) << 62) >= 1
	assert first.has_code_cache(code_cache_merge_source, .module, ParseOptions{})
	_, second := code_cache_visit(directory, [])
	assert second.parsed.is_from_code_cache() && second.parsed.syntax_is_released()
}
