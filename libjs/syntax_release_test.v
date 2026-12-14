module libjs

import platform

// Releasing a large source's syntax keeps compiled code running and parses the
// source again for a function first compiled afterwards (syntax_release.v).
const release_probe_source = '
var log = [];
function outer(a, b = 2, {c, d: [e] = [5]} = {}, ...rest) {
	var captured = a + b;
	let block = "x";
	function inner(y) { return captured + y + block.length + arguments.length; }
	const arrow = (z) => inner(z) + rest.length + (c || 0) + e;
	return arrow;
}
class Base { #secret = 7; static count = 0; constructor(n) { this.n = n; Base.count++; }
	get value() { return this.n + this.#secret; } method(x) { return `m\${x}:\${this.value}`; }
	static make(n) { return new this(n); } }
class Derived extends Base { constructor(n) { super(n * 2); this.extra = [1, 2, 3]; }
	method(x) { return super.method(x) + "!" + this.extra.map(v => v * 2).join(","); } }
function tag(strings, ...values) { return strings.raw.join("|") + values.join("+"); }
function templates(v) { return tag`a\${v}b\${v + 1}c` + `plain \${v}`; }
function regex(s) { return /a(b+)c/g.test(s) + "|" + s.replace(/b/g, "B"); }
function* gen(n) { for (let i = 0; i < n; i++) yield i * i; }
function loops(o) { var out = []; for (var k in o) out.push(k); for (const v of [3, 4]) out.push(v);
	label: for (let i = 0; i < 3; i++) { for (let j = 0; j < 3; j++) { if (j == 1) continue label; if (i == 2) break label; out.push(i + "" + j); } }
	switch (out.length) { case 3: out.push("three"); break; default: out.push("n" + out.length); } return out.join(","); }
function errors(x) { try { if (x) throw new TypeError("boom " + x); return "ok"; } catch ({ message }) { return message; } finally { log.push(x); } }
function objects(k) { var o = { [k]: 1, f() { return this[k]; }, get g() { return k; }, ...{ s: 2 } }; return o.f() + o.g + o.s + (o?.missing?.x ?? "none"); }
var api = {
	closure: outer(1, undefined, {c: 3}, 9, 9),
	run() {
		var results = [];
		results.push(this.closure(4));
		var d = Derived.make(5); results.push(d.method(1), Base.count, d instanceof Base);
		results.push(templates(3), regex("abbc"), [...gen(4)].join(","), loops({p: 1, q: 2}));
		results.push(errors(0), errors(2), objects("key"), log.length);
		return results.join(";");
	}
};
api.run();
'

const release_probe_late = '
function lateDeclared(a, {b} = {b: 2}) { var inner = (x) => x + a + b; return inner(1) + arguments.length; }
class LateClass { #p = 3; static s = 4; m(v = 1) { return this.#p + v + LateClass.s; } }
var lateArrow = (...xs) => xs.reduce((s, x) => s + x, 0);
api.late = function () { return lateDeclared(5) + "/" + new LateClass().m() + "/" + lateArrow(1, 2, 3) + "/" + templates(9); };
'

fn release_probe_eval(mut vm VM, source string) string {
	mut script := Script.parse(source, vm.realm(), 'again.js', unsafe { nil }) or { return 'parse error' }
	value := vm.run(mut script) or {
		message := if is_throw_completion(err) { thrown_value(err).as_object().error_message() or { 'thrown' } } else { err.msg() }
		return 'error=\${message}'
	}
	return value.str()
}

fn release_probe_padding() string {
	return '/*' + 'x'.repeat(syntax_arena_minimum_bytes) + '*/'
}

fn test_released_script_syntax_keeps_compiled_code_and_parses_again_for_new_functions() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	parsed := parse_source_releasable(release_probe_source + release_probe_late + release_probe_padding(), .script,
		ParseOptions{max_recursion_depth: 256})
	assert !parsed.has_errors() && (parsed.syntax_attached || keep_parse_syntax)
	mut script := &Script{realm: vm.realm(), filename: 'probe.js', parsed: parsed, is_strict_mode: parsed.is_strict_mode}
	vm.run(mut script)!
	expected := '19;m1:17!2,4,6;COUNT;true;a|b|c3+4plain 3;true|aBBc;0,1,4,9;p,q,3,4,00,10,n6;ok;boom 2;1key2none;LOG'
	mut count := 2
	assert release_probe_eval(mut vm, 'api.run()') == '"' + expected.replace('COUNT', '2').replace('LOG', '4') + '"'
	for cycle in 0 .. 3 {
		parsed.release_syntax()
		assert parsed.syntax_is_released() || keep_parse_syntax
		count++
		assert release_probe_eval(mut vm, 'api.run()') == '"' + expected.replace('COUNT', count.str()).replace('LOG', (count * 2).str()) + '"'
		// The first late call compiles functions that were never compiled.
		assert release_probe_eval(mut vm, 'api.late()') == '"9/8/6/a|b|c9+10plain 9"'
		if cycle == 0 { assert !parsed.syntax_is_released() }
	}
}

fn test_released_module_syntax_compiles_uncalled_exports_and_reads_its_program() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	source := 'export function called(x) { return x * 2; }
export function uncalled(a, ...rest) { const inner = () => a + rest.length; return inner() + helper(); }
function helper() { return 100; }
export const value = called(21);
' + release_probe_padding()
	mut module_record := SourceTextModule.parse_with_options(source, vm.realm(), 'release.mjs', unsafe { nil },
		ParseOptions{max_recursion_depth: 256})!
	module_record.link(mut vm) or {
		if is_throw_completion(err) { panic(thrown_value(err).as_object().error_message() or { 'thrown' }) }
		panic(err)
	}
	evaluation := module_record.evaluate(mut vm) or {
		if is_throw_completion(err) { panic(thrown_value(err).as_object().error_message() or { 'thrown' }) }
		panic(err)
	}
	assert evaluation.promise.state == .fulfilled
	module_record.parsed.release_syntax()
	assert module_record.parsed.syntax_is_released() || keep_parse_syntax
	assert module_record.export_value(mut vm, utf16_string('value'))!.as_double() == 42
	called := module_record.export_value(mut vm, utf16_string('called'))!
	assert call(mut vm, called, js_undefined(), [Value.from_i32(5)])!.as_double() == 10
	uncalled := module_record.export_value(mut vm, utf16_string('uncalled'))!
	assert call(mut vm, uncalled, js_undefined(), [Value.from_i32(1), Value.from_i32(2), Value.from_i32(3)])!.as_double() == 103
	assert !module_record.parsed.syntax_is_released()
	assert module_record.requested_module_requests().len == 0
}

fn test_runtime_constructs_of_compiled_bodies_survive_release() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	source := 'function makeClass(base) {
	return class extends base { #own = 1; static tag = "t"; constructor(v) { super(v); this.w = v * 2; }
		get both() { return this.v + this.w + this.#own; } [Symbol.iterator]() { return [this.v][Symbol.iterator](); } };
}
function makeObject(k) { return { [k + "x"]: 1, m() { return k; }, get g() { return k.length; }, async a() { return 1; }, *gen() { yield k; } }; }
function makeRegExp() { return /q(u+)x/y.exec("quux")[1]; }
function Base(v) { this.v = v; }
var made = makeClass(Base); makeObject("w"); makeRegExp();
' + release_probe_padding()
	parsed := parse_source_releasable(source, .script, ParseOptions{max_recursion_depth: 256})
	mut script := &Script{realm: vm.realm(), filename: 'constructs.js', parsed: parsed, is_strict_mode: parsed.is_strict_mode}
	vm.run(mut script)!
	parsed.release_syntax()
	assert release_probe_eval(mut vm, 'var C = makeClass(Base); var c = new C(3); [c.both, C.tag, [...c].join()].join("|")') == '"10|t|3"'
	assert release_probe_eval(mut vm, 'var o = makeObject("key"); [o.keyx, o.m(), o.g, [...o.gen()].join()].join("|")') == '"1|key|3|key"'
	assert release_probe_eval(mut vm, 'makeRegExp() + new made(1).both') == '"uu4"'
	// A new class compiles its field initializers again, from parsed syntax.
	assert !parsed.syntax_is_released()
}

fn test_cached_constructor_call_plan_owns_parameter_names_after_syntax_release() {
	if keep_parse_syntax || keep_call_binding_allocations { return }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	source := 'function Fixture(first = 40, {nested: [second]} = {nested: [2]}) {
		this.total = first + second;
	}
	new Fixture().total;
	' + release_probe_padding()
	parsed := parse_source_releasable(source, .script, ParseOptions{})
	mut script := &Script{realm: vm.realm(), filename: 'constructor.js', parsed: parsed, is_strict_mode: parsed.is_strict_mode}
	assert vm.run(mut script)!.as_double() == 42
	global := vm.global_object()
	value := global.internal_get(mut vm, PropertyName.from_str('Fixture'), Value.from_object(global))!
	callable := value.as_object().callable() or { panic('Missing constructor') }
	assert callable is ECMAScriptFunction
	executable := (callable as ECMAScriptFunction).executable
	plan := executable.call_plan?
	parameters := parsed.function_table.get(FunctionId{id: 0}).parameter_list()
	mut syntax_names := []Utf16String{}
	syntax_names << *((parameters[0].binding as IdentifierBinding).identifier.name)
	collect_pattern_names((parameters[1].binding as BindingPatternBinding).pattern, mut syntax_names)
	assert plan.parameter_names.map(it.str()) == ['first', 'second']
	for index, name in syntax_names {
		assert plan.parameter_names[index].as_slice().data != name.as_slice().data
	}
	parsed.release_syntax()
	assert parsed.syntax_is_released()
	assert release_probe_eval(mut vm, 'new Fixture(21, {nested: [22]}).total') == '43'
	assert voidptr(executable.call_plan?) == voidptr(plan)
	assert parsed.syntax_is_released()
}

fn test_released_identifiers_own_their_names_and_keep_binding_metadata() {
	if keep_parse_syntax { return }
	parsed := parse_source_releasable('function résumé(𐐀, café = 1) { return 𐐀 + café; }'
		+ release_probe_padding(), .script, ParseOptions{})
	assert !parsed.has_errors()
	data := parsed.function_table.get(FunctionId{id: 0})
	parameter := (data.parameters[0].binding as IdentifierBinding).identifier
	original_units := voidptr(parameter.name.units)
	original_position := parameter.position
	original_local_index := parameter.local_index
	original_local_type := parameter.local_type
	parsed.release_syntax()
	assert parsed.syntax_is_released()
	function_name := data.name or { panic('Missing released function name') }
	assert (*function_name.name).str() == 'résumé'
	copied := (data.parameters[0].binding as IdentifierBinding).identifier
	assert (*copied.name).str() == '𐐀'
	assert voidptr(copied.name.units) != original_units
	assert copied.position == original_position
	assert copied.local_index == original_local_index
	assert copied.local_type == original_local_type
	assert data.released_bound_names.map(it.str()) == ['𐐀', 'café']

	// A name with explicit byte storage keeps the clone path.
	name := utf16_string_from_ascii_without_validation([u8(0xff), 0])
	retained := copy_released_identifier(&Identifier{name: &name})
	bytes := retained.name.retained_ascii_bytes() or { panic('Missing retained bytes') }
	assert bytes == [u8(0xff), 0]
	assert retained.name.code_units() == name.code_units()
}

fn test_simple_call_plan_retains_mapped_parameter_names() {
	if keep_parse_syntax || !use_simple_parameter_plan { return }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	source := 'function Fixture(first, second) {
		arguments[0] += second;
		return first;
	}
	Fixture(40, 2);
	' + release_probe_padding()
	parsed := parse_source_releasable(source, .script, ParseOptions{})
	mut script := &Script{realm: vm.realm(), filename: 'simple-parameters.js', parsed: parsed, is_strict_mode: parsed.is_strict_mode}
	assert vm.run(mut script)!.as_double() == 42
	global := vm.global_object()
	value := global.internal_get(mut vm, PropertyName.from_str('Fixture'), Value.from_object(global))!
	callable := value.as_object().callable() or { panic('Missing function') }
	assert callable is ECMAScriptFunction
	executable := (callable as ECMAScriptFunction).executable
	plan := executable.call_plan?
	assert plan.simple_bindings.map(it.name.str()) == ['first', 'second']
	for index, parameter in parsed.function_table.get(FunctionId{id: 0}).parameter_list() {
		name := (parameter.binding as IdentifierBinding).identifier.name
		assert plan.simple_bindings[index].name.as_slice().data != name.as_slice().data
	}
	parsed.release_syntax()
	assert parsed.syntax_is_released()
	assert release_probe_eval(mut vm, 'Fixture(41, 2)') == '43'
	assert voidptr(executable.call_plan?) == voidptr(plan)
	assert parsed.syntax_is_released()
}

fn test_small_and_invalid_sources_keep_their_syntax() {
	small := parse_source_releasable('function f() { return 1 }', .script, ParseOptions{})
	assert !small.syntax_attached
	small.release_syntax()
	assert !small.syntax_is_released()
	invalid := parse_source_releasable('function (' + release_probe_padding(), .script, ParseOptions{})
	assert invalid.has_errors() && !invalid.syntax_attached
}

fn parse_worker_syntax(source string, options ParseOptions) ?&ParsedSource {
	platform.retain_thread_allocations()
	return preparse_source_releasable(source, .script, options)
}

fn test_worker_syntax_transfers_to_the_vm_and_rejects_invalid_or_deep_sources() {
	if keep_parse_syntax { return }
	padding := release_probe_padding()
	source := 'function later() { return 42; }' + padding
	job := spawn parse_worker_syntax(source, ParseOptions{})
	parsed := job.wait() or { panic('Worker rejected valid syntax') }
	assert parsed.source_text == source && parsed.syntax_attached

	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := &Script{realm: vm.realm(), filename: 'worker.js', parsed: parsed}
	vm.run(mut script)!
	parsed.release_syntax()
	assert parsed.syntax_is_released()
	assert release_probe_eval(mut vm, 'later()') == '42'

	bad := spawn parse_worker_syntax('const = ;' + padding, ParseOptions{})
	assert bad.wait() == none
	deep := spawn parse_worker_syntax('('.repeat(40) + '42' + ')'.repeat(40) + padding,
		ParseOptions{max_recursion_depth: 16})
	assert deep.wait() == none
}

fn test_idle_release_waits_for_the_last_compile() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	parsed := parse_source_releasable('var f = function () { return 7 };' + release_probe_padding(), .script, ParseOptions{})
	mut script := &Script{realm: vm.realm(), filename: 'idle.js', parsed: parsed, is_strict_mode: parsed.is_strict_mode}
	vm.run(mut script)!
	if keep_parse_syntax { return }
	due := vm.next_idle_syntax_release_ns() or { panic('An attached source must have a release time') }
	assert due == parsed.syntax_last_use + syntax_release_idle_ns
	assert vm.release_idle_syntax(due - 1) == 0
	assert vm.release_idle_syntax(due) == 1
	assert parsed.syntax_is_released()
	assert vm.next_idle_syntax_release_ns() == none
	assert release_probe_eval(mut vm, 'f()') == '7'
}

// An embedder shortens the idle period while a document loads.
fn test_shorter_idle_period_releases_sooner() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	parsed := parse_source_releasable('var g = function () { return 8 };' + release_probe_padding(), .script, ParseOptions{})
	mut script := &Script{realm: vm.realm(), filename: 'loading.js', parsed: parsed, is_strict_mode: parsed.is_strict_mode}
	vm.run(mut script)!
	if keep_parse_syntax { return }
	vm.syntax_idle_ns = syntax_release_idle_ns / 3
	due := vm.next_idle_syntax_release_ns() or { panic('An attached source must have a release time') }
	assert due == parsed.syntax_last_use + syntax_release_idle_ns / 3
	assert vm.release_idle_syntax(due - 1) == 0
	assert vm.release_idle_syntax(due) == 1
	assert release_probe_eval(mut vm, 'g()') == '8'
}

@[heap]
struct ReleaseGraphFixture {
mut:
	vm      &VM
	modules map[string]&SourceTextModule
}

fn (mut fixture ReleaseGraphFixture) add(filename string, source string) ! {
	fixture.modules[filename] = SourceTextModule.parse(source + release_probe_padding(), fixture.vm.realm(), filename,
		unsafe { nil })!
}

fn (mut fixture ReleaseGraphFixture) evaluate(filename string) !&SourceTextModule {
	mut entry := fixture.modules[filename] or { return error('Missing ${filename}') }
	capability := entry.load_requested_modules(mut fixture.vm, unsafe { nil })
	if capability.promise.state == .rejected { return throw_completion(capability.promise.result) }
	entry.link(mut fixture.vm)!
	assert entry.evaluate(mut fixture.vm)!.promise.state == .fulfilled
	return entry
}

fn test_modules_link_against_released_dependencies() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut fixture := &ReleaseGraphFixture{vm: vm}
	owner := fixture
	vm.host_load_imported_module = fn [owner] (referrer ImportedModuleReferrer, request ModuleRequest, _ voidptr, payload ImportedModulePayload) {
		key := '/' + request.module_specifier.str().all_after_last('/')
		result := if target := owner.modules[key] { ModuleLoadResult.from_module(Module(target)) } else {
			ModuleLoadResult.from_error(owner.vm.throw_error(.syntax_error, 'Missing fixture module ${key}'))
		}
		finish_loading_imported_module(referrer, request, payload, result)
	}
	fixture.add('/a.js', 'export let count = 1; export function bump() { count++; return count; }
export function later(x) { return [x, count].join(":"); } export default class Thing { size() { return count * 10; } }')!
	fixture.add('/main.js', 'import Thing, { bump, count } from "./a.js"; export { later } from "./a.js";
export function now() { return count; } bump(); export const thing = new Thing();')!
	main := fixture.evaluate('/main.js')!
	a := fixture.modules['/a.js'] or { panic('missing a') }
	a.parsed.release_syntax()
	main.parsed.release_syntax()
	assert a.parsed.syntax_is_released() && main.parsed.syntax_is_released()
	// A module linked afterwards resolves exports of both released modules.
	fixture.add('/late.js', 'import * as ns from "./a.js"; import { later, now, thing } from "./main.js";
export const summary = [later("x"), now(), thing.size(), ns.bump(), Object.keys(ns).join(",")].join("|");')!
	late := fixture.evaluate('/late.js')!
	assert late.export_value(mut vm, utf16_string('summary'))!.as_string().str() == 'x:2|2|20|3|bump,count,default,later'
}

// Linking reads import and export entries from the module summary, so
// resolving exports of released modules does not parse them again.
fn test_linking_against_released_modules_keeps_them_released() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut fixture := &ReleaseGraphFixture{vm: vm}
	owner := fixture
	vm.host_load_imported_module = fn [owner] (referrer ImportedModuleReferrer, request ModuleRequest, _ voidptr, payload ImportedModulePayload) {
		key := '/' + request.module_specifier.str().all_after_last('/')
		result := if target := owner.modules[key] { ModuleLoadResult.from_module(Module(target)) } else {
			ModuleLoadResult.from_error(owner.vm.throw_error(.syntax_error, 'Missing fixture module ${key}'))
		}
		finish_loading_imported_module(referrer, request, payload, result)
	}
	fixture.add('/a.js', 'export let count = 4; export function unused() { return count; }')!
	fixture.add('/main.js', 'export { count as total } from "./a.js"; export * from "./a.js"; export const ready = true;')!
	fixture.evaluate('/main.js')!
	a := fixture.modules['/a.js'] or { panic('missing a') }
	main := fixture.modules['/main.js'] or { panic('missing main') }
	a.parsed.release_syntax()
	main.parsed.release_syntax()
	if keep_parse_syntax { return }
	fixture.add('/late.js', 'import { total, count, ready } from "./main.js"; import * as ns from "./main.js";
export const summary = [total, count, ready, Object.keys(ns).join(",")].join("|");')!
	late := fixture.evaluate('/late.js')!
	assert late.export_value(mut vm, utf16_string('summary'))!.as_string().str() == '4|4|true|count,ready,total,unused'
	assert a.parsed.syntax_is_released() && main.parsed.syntax_is_released()
}

fn parse_releasable_on_worker(source string) &ParsedSource {
	// Parse workers keep their base allocations for the process lifetime.
	platform.retain_thread_allocations()
	return parse_source_releasable(source, .script, ParseOptions{max_recursion_depth: 256})
}

fn test_syntax_parsed_on_a_worker_is_released_and_parsed_again_here() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	handle := spawn parse_releasable_on_worker('var first = function () { return 5 }; var later = function (x) { return x * 3 };'
		+ release_probe_padding())
	parsed := handle.wait()
	assert parsed.syntax_attached || keep_parse_syntax
	mut script := &Script{realm: vm.realm(), filename: 'worker.js', parsed: parsed, is_strict_mode: parsed.is_strict_mode}
	vm.run(mut script)!
	assert release_probe_eval(mut vm, 'first()') == '5'
	parsed.release_syntax()
	assert release_probe_eval(mut vm, 'first() + later(4)') == '17'
}

fn released_names(realm &Realm) []string {
	mut names := []string{}
	for _, first in realm.function_executable_cache {
		mut entry := first
		for {
			names << entry.executable.name.str() + '/'
				+ entry.executable.local_variable_names.map(it.str()).join(',')
			if entry.alternate == unsafe { nil } { break }
			entry = *entry.alternate
		}
	}
	names.sort()
	return names
}

// Executables keep names after release: a capture audit read a pending native
// executable's class name from a freed scope.
fn test_compiled_function_names_survive_release() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	source := 'var o = { "quoted-key": function () { return 1 }, plain: function () { return 2 }, [`computed` + 1]: () => 3,
	method() { return 4 }, get getter() { return 5 }, 7: function () { return 6 } };
var assigned = function () { return 7 }; let arrow = () => 8; const named = function inner(p) { var q = p; return 9 };
class K { static s = () => 10; field = function () { return 11 }; m() { return 12 } static "q-s"() { return 13 } }
var k = new K();
var all = [o["quoted-key"](), o.plain(), o.computed1(), o.method(), o.getter, o[7](), assigned(), arrow(), named(),
	K.s(), k.field(), k.m(), K["q-s"]()];
' + release_probe_padding()
	parsed := parse_source_releasable(source, .script, ParseOptions{max_recursion_depth: 256})
	mut script := &Script{realm: vm.realm(), filename: 'names.js', parsed: parsed, is_strict_mode: parsed.is_strict_mode}
	vm.run(mut script)!
	before := released_names(vm.realm())
	assert before.len > 0
	parsed.release_syntax()
	assert released_names(vm.realm()) == before
	assert release_probe_eval(mut vm, 'all.join()') == '"1,2,3,4,5,6,7,8,9,10,11,12,13"'
	assert released_names(vm.realm()) == before
}

@[heap]
struct SyntaxReleaseRequests {
mut:
	count int
}

// The embedder schedules releases; a source parsed again after the last one
// asks for another.
fn test_parsing_a_released_source_again_asks_for_another_release() {
	if keep_parse_syntax { return }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut requests := &SyntaxReleaseRequests{}
	vm.host_wants_syntax_release = fn [mut requests] () { requests.count++ }
	parsed := parse_source_releasable('var later = function () { return 7 };' + release_probe_padding(), .script, ParseOptions{})
	mut script := &Script{realm: vm.realm(), filename: 'again.js', parsed: parsed, is_strict_mode: parsed.is_strict_mode}
	vm.run(mut script)!
	assert requests.count == 1
	due := vm.next_idle_syntax_release_ns() or { panic('An attached source must have a release time') }
	assert vm.release_idle_syntax(due) == 1
	assert vm.next_idle_syntax_release_ns() == none
	// The first call compiles the function body from parsed syntax again.
	assert release_probe_eval(mut vm, 'later()') == '7'
	assert !parsed.syntax_is_released()
	assert requests.count == 2
	assert release_probe_eval(mut vm, 'later()') == '7'
	assert requests.count == 2
}

fn test_demand_compiled_modules_keep_syntax_until_the_function_deadline() {
	if keep_parse_syntax { return }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.syntax_idle_ns = 100
	mut fixture := &ReleaseGraphFixture{vm: vm}
	fixture.add('/active.js', 'function start() { return 7 } export const value = start(); export function later() { return value + 1 }')!
	fixture.add('/unused.js', 'export function unused() { return 1 }')!
	unused := fixture.evaluate('/unused.js')!
	active := fixture.evaluate('/active.js')!
	assert active.parsed.syntax_last_function_use > 0
	assert unused.parsed.syntax_last_function_use == 0
	// A template compile advances the ordinary deadline only.
	demand := active.parsed.syntax_last_function_use
	vm.note_syntax_use_for_compile(active.parsed, false)
	assert active.parsed.syntax_last_function_use == demand
	vm.module_function_idle_ns = active.parsed.syntax_last_use - demand + 300
	first_due := vm.next_idle_syntax_release_ns() or { panic('missing first deadline') }
	assert first_due == unused.parsed.syntax_last_use + vm.syntax_idle_ns
	assert vm.release_idle_syntax(first_due) == 1
	assert unused.parsed.syntax_is_released()
	assert !active.parsed.syntax_is_released()
	last_due := vm.next_idle_syntax_release_ns() or { panic('missing last deadline') }
	assert last_due == demand + vm.module_function_idle_ns
	assert vm.release_idle_syntax(last_due - 1) == 0
	assert vm.release_idle_syntax(last_due) == 1
	assert active.parsed.syntax_last_function_use == 0
	assert vm.next_idle_syntax_release_ns() == none
}

fn test_module_syntax_budget_keeps_only_fitting_demand_arenas_for_a_second_interval() {
	if keep_parse_syntax { return }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut fixture := &ReleaseGraphFixture{vm: vm}
	for path in ['/first.js', '/second.js'] {
		fixture.add(path, 'function start() { return 7 } export const value = start(); export function later() { return value + 1 }')!
	}
	first := fixture.evaluate('/first.js')!
	second := fixture.evaluate('/second.js')!
	interval := i64(3_000_000_000)
	vm.syntax_idle_ns = interval
	vm.module_function_idle_ns = interval
	capacity := first.parsed.syntax_scope.capacity()
	first_due := first.parsed.syntax_last_function_use + interval
	second_due := second.parsed.syntax_last_function_use + interval
	vm.module_function_grace_bytes = capacity - 1
	assert (vm.next_idle_syntax_release_ns() or { panic("missing deadline") }) == first_due
	vm.module_function_grace_bytes = capacity
	if capacity == 0 {
		assert (vm.next_idle_syntax_release_ns() or { panic("missing deadline") }) == first_due
		assert vm.release_idle_syntax(second_due) == 2
		return
	}
	assert (vm.next_idle_syntax_release_ns() or { panic("missing deadline") }) == second_due
	assert vm.release_idle_syntax(second_due) == 1
	assert second.parsed.syntax_is_released()
	assert !first.parsed.syntax_is_released()
	assert (vm.next_idle_syntax_release_ns() or { panic("missing deadline") }) == first_due + interval
	assert vm.release_idle_syntax(first_due + interval - 1) == 0
	assert vm.release_idle_syntax(first_due + interval) == 1
	assert vm.next_idle_syntax_release_ns() == none
}
