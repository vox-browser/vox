// SPDX-License-Identifier: BSD-2-Clause
module libjs

import hash
import os

fn test_implementation_controls_keep_the_bytecode_cache_identity() {
	for flag in ['VOX_LIBJS_SINGLE_CALL_ARGUMENT_SLOT', 'VOX_LIBJS_DIRECT_TWO_CALL_ARGUMENTS',
		'VOX_LIBJS_REUSE_TWO_SHAPE_APPENDS',
		'VOX_LIBJS_MAP_STACK_ARGUMENTS',
		'VOX_LIBJS_SOURCE_TEXT_BYTE_SCAN', 'VOX_LIBJS_FAST_LITERAL_DATA_DEFINITIONS',
		'VOX_LIBJS_DIRECT_LITERAL_DEFINITIONS',
		'VOX_LIBJS_DIRECT_ITERATOR_VALUE_STEPS',
		'VOX_LIBJS_PACKED_ARRAY_ITERATOR_WITHOUT_FRAME',
		'VOX_LIBJS_CODE_CACHE_DIRECT_SPANS',
		'VOX_LIBJS_CODE_CACHE_COPY_CANONICAL_INSTRUCTIONS',
		'VOX_LIBJS_CODE_CACHE_MAP_OPEN_FILE',
		'VOX_LIBJS_CODE_CACHE_PUBLISH_MAPPED',
		'VOX_LIBJS_CODE_CACHE_LAZY_PUBLISH_DIRECTORY',
		'VOX_LIBJS_CODE_CACHE_COMPACT_REWRITE',
		'VOX_LIBJS_CODE_CACHE_RESERVE_INITIAL_PAYLOAD',
		'VOX_LIBJS_CODE_CACHE_SHARE_OPERAND_SLOTS',
		'VOX_LIBJS_CODE_CACHE_PACK_UTF16',
		'VOX_LIBJS_CODE_CACHE_PACK_EXECUTABLE_FIELDS',
		'VOX_LIBJS_CODE_CACHE_REUSE_LOADED_FUNCTION_RECORDS',
		'VOX_LIBJS_NATIVE_ADAPTIVE_ENTRY_CACHE',
		'VOX_LIBJS_USE_COMPLETE_FUNCTION_HOIST_PLAN',
		'VOX_LIBJS_PACK_RELEASED_IDENTIFIERS',
		'VOX_LIBJS_CODE_CACHE_READ_SPANS',
		'VOX_LIBJS_VALIDATE_PACKED_OPCODE_FACTS',
		'VOX_LIBJS_COMPACT_CALL_DISPATCH',
		'VOX_LIBJS_DIRECT_VIRTUAL_LENGTH_READS',
		'VOX_LIBJS_BULK_INITIALIZED_FRAME_COPY',
		'VOX_LIBJS_INLINE_INTERPRETED_BINDING_HINTS',
		'VOX_LIBJS_DIRECT_BINDING_WRITE_DISPATCH',
		'VOX_LIBJS_DIRECT_BINDING_REFERENCES',
		'VOX_LIBJS_DIRECT_VARIABLE_WRITE_DISPATCH',
		'VOX_LIBJS_CODE_CACHE_COPY_FUNCTION_SPANS',
		'VOX_LIBJS_CODE_CACHE_LAZY_ENTRY_SCRATCH',
		'VOX_LIBJS_CODE_CACHE_GATHER_PAYLOAD',
		'VOX_LIBJS_CODE_CACHE_GROUP_PENDING_SPANS',
		'VOX_LIBJS_NATIVE_TEMPLATE_STACK_BOUNDS',
		'VOX_LIBJS_BORROW_COMPILER_STATEMENTS',
		'VOX_LIBJS_SKIP_UNUSED_BYTECODE_ASSIGNMENT_SCANS',
		'VOX_LIBJS_DIRECT_NATIVE_PROPERTY_WRITES',
		'VOX_LIBJS_DIRECT_THIS_DISPATCH',
		'VOX_LIBJS_DIRECT_IN_DISPATCH',
		'VOX_LIBJS_FUSE_SHORT_ASCII_FLY_SCAN',
		'VOX_LIBJS_NATIVE_OBJECT_TYPEOF',
		'VOX_LIBJS_SHARED_NATIVE_CACHE_ABI',
		'VOX_LIBJS_REUSE_PROMISE_PROPERTY_READS',
		'VOX_LIBJS_DIRECT_PRIMITIVE_AWAIT',
		'VOX_LIBJS_GENERIC_ARRAY_PUSH',
		'VOX_LIBJS_GENERIC_ARRAY_INCLUDES',
		'VOX_LIBJS_DIRECT_PROMISE_SPECIES_READS',
		'VOX_LIBJS_DEFER_PROMISE_RESOLUTION_STATE',
		'VOX_LIBJS_PACK_PROMISE_RECORDS',
		'VOX_LIBJS_DIRECT_LITERAL_ALLOCATIONS',
		'VOX_LIBJS_DIRECT_CALL_CONTEXT_PUSH',
		'VOX_LIBJS_SPECIALIZE_ORDINARY_FUNCTION_CALLS',
		'VOX_LIBJS_SPECIALIZE_ORDINARY_INTERFACE_CALLS',
		'VOX_LIBJS_DIRECT_EXECUTABLE_ENTRY',
		'VOX_LIBJS_NATIVE_SLOW_HANDLER_TABLE',
		'VOX_LIBJS_DIRECT_ADDITION_DISPATCH',
		'VOX_LIBJS_DIRECT_COMPILER_STACK_CHECK',
		'VOX_LIBJS_INLINE_INTERPRETED_SHAPED_READS',
		'VOX_LIBJS_FILTER_BYTECODE_COMPLETION_CHECKS',
		'VOX_LIBJS_DIRECT_SIMPLE_BYTECODE_DECLARATIONS',
		'VOX_LIBJS_DIRECT_STRICT_VALUE_EQUALITY',
		'VOX_LIBJS_INLINE_LOOSE_EQUALITY',
		'VOX_LIBJS_COMPACT_DENSE_PARAMETER_PLANS',
		'VOX_LIBJS_SKIP_EMPTY_PARAMETER_INITIALIZATION',
		'VOX_LIBJS_NATIVE_CACHE_EAGER_AT_SCRIPT_BOUNDARY',
		'VOX_LIBJS_REUSE_FORM_NAMED_CONTROL_ASSOCIATIONS',
		'VOX_LIBJS_DIRECT_PROPERTY_MEMBERSHIP',
		'VOX_LIBJS_RESERVE_COMPILER_OUTPUT_BUFFERS',
		'VOX_LIBJS_INLINE_INSTRUCTION_APPEND',
		'VOX_LIBJS_RETAINED_BINDING_SLOTS',
		'VOX_LIBJS_RECYCLED_CAPACITY_DISTANCE',
		'VOX_LIBJS_PACK_CLOSURE_RECORDS',
		'VOX_LIBJS_BATCH_COMPACT_OPERAND_SLOTS',
		'VOX_LIBJS_VECTOR_COMPACT_OPERAND_SLOTS',
		'VOX_LIBJS_BATCH_VECTOR_OPERAND_ROWS',
		'VOX_LIBJS_DIRECT_COMPILER_PARAMETER_LOOKUP',
		'VOX_LIBJS_INDEX_FUNCTION_VAR_NAMES',
		'VOX_LIBJS_INDEX_MODULE_EXPORT_LISTS',
		'VOX_LIBJS_COLLECT_INDEXED_EXPORT_NAMES',
		'VOX_LIBJS_INDEX_MODULE_EXPORT_BINDINGS',
		'VOX_LIBJS_INDEX_MODULE_EXPORT_IMPORTS',
		'VOX_LIBJS_DEFER_EXPORT_RESOLVE_PATH',
		'VOX_LIBJS_INDEX_MODULE_NAMESPACE_PROPERTIES',
		'VOX_LIBJS_ORDERED_MODULE_NAMESPACE',
		'VOX_LIBJS_DIRECT_REGEXP_LAST_INDEX',
		'VOX_LIBJS_GENERIC_REPLACE_RESET',
		'VOX_LIBJS_REUSE_MODULE_REQUEST_LIST',
		'VOX_LIBJS_SKIP_LOADED_MODULE_GRAPHS',
		'VOX_LIBJS_INTERPRETED_CALL_ARGUMENT_SPANS',
		'VOX_LIBJS_COMPACT_LEXICAL_CANDIDATES',
		'VOX_LIBJS_SHORT_UTF16_COMPARE',
		'VOX_LIBJS_SPECIALIZE_LIMITED_RUNNER',
		'VOX_LIBJS_SCAN_CALL_ARGUMENT_SUFFIXES',
		'VOX_LIBJS_COPY_ASSIGNMENT_NODES',
		'VOX_LIBJS_UTF16_LOOKUP_ARRAY_WALK', 'VOX_LIBJS_PARSER_NAME_ARRAY_WALK',
		'VOX_LIBJS_INLINE_FIRST_SCOPE_IDENTIFIER',
		'VOX_LIBJS_KEYWORDS_BY_INITIAL',
		'VOX_LIBJS_LEAF_SINGLE_UNIT_BINDING_SCAN',
		'VOX_LIBJS_DIRECT_INTERPRETED_MOVES',
		'VOX_LIBJS_DIRECT_SYNC_ITERATOR_DISPATCH',
		'VOX_LIBJS_DIRECT_FUNCTION_BODY_ENTRY',
		'VOX_LIBJS_FUSE_FUNCTION_BODY_BINDINGS',
		'VOX_LIBJS_FILTER_SHAPED_STRING_LOOKUPS',
		'VOX_LIBJS_SHAPED_HINT_ACCESSOR_METADATA',
		'VOX_LIBJS_INTERPRETED_SHAPED_PROPERTY_WRITES',
		'VOX_LIBJS_INLINE_SHORT_FRAME_CLEARS',
		'VOX_LIBJS_DIRECT_CALL_THIS_INITIALIZATION',
		'VOX_LIBJS_DEFER_KEYED_COLLECTION_INDEX', 'VOX_LIBJS_COMPACT_KEYED_COLLECTION_INDEX'] {
		assert_code_cache_control_keeps_identity(flag)
	}
}

fn assert_code_cache_control_keeps_identity(flag string) {
	previous := os.getenv_opt(flag)
	defer {
		if value := previous { os.setenv(flag, value, true) }
		else { os.unsetenv(flag) }
	}
	os.unsetenv(flag)
	identity := code_cache_settings_identity()
	os.setenv(flag, '0', true)
	assert code_cache_settings_identity() == identity
	os.setenv(flag, '1', true)
	assert code_cache_settings_identity() == identity
}

fn test_code_cache_scalar_writer_preserves_little_endian_layout_at_unaligned_offsets() {
	expected := [
		u8(1), 0xef, 0xcd, 0xab, 0x89,
		0x08, 0x07, 0x06, 0x05, 0x04, 0x03, 0x02, 0x01,
		0x78, 0x56, 0x34, 0x12, 0xef, 0xbe, 0xad, 0xde, 0x0d, 0xd0, 0xfe, 0xca,
	]
	// Exercise growth before a wide field and writes into reserved capacity.
	for capacity in [0, 6, 32] {
		mut writer := CodeWriter{bytes: []u8{cap: capacity}}
		writer.bool(true)
		writer.u32(0x89abcdef)
		writer.u64(0x0102030405060708)
		writer.position(Position{line: 0x12345678, column: 0xdeadbeef, offset: 0xcafed00d})
		assert writer.bytes == expected
	}
}

fn test_instruction_cache_rows_clear_only_padding_and_preserve_operand_slots() {
	if !code_cache_has_bulk_instruction_layout() { return }
	executable := &Executable{
		instructions: [
			Instruction{op: .call, dst: Operand.register(6), lhs: Operand.register(7),
				rhs: Operand.register(8), arguments: InstructionArguments{offset: 1, len: 2}},
			Instruction{op: .put_binding_reference, lhs: Operand.register(8),
				identifier: 3, target: 9, strict: true, annex_b: true},
			Instruction{op: .mov, lhs: Operand.register(7), dst: Operand.register(8)},
			Instruction{op: .mov, lhs: Operand.register(8), dst: Operand.register(9), src: Operand.register(0)},
		]
		argument_operands: [Operand.register(5), Operand.register(7), Operand.register(8)]
		registers_and_locals_count: 12
	}
	count := executable.instructions.len
	size := int(sizeof(Instruction))
	expected_slots := executable.compute_operand_slots(executable.operand_bases())
	if interpreted_move_pairs && direct_interpreted_moves {
		assert expected_slots[count - 2].src == compact_move_pair_tag
		assert expected_slots[count - 1].src == 0xffff
	}
	for index in 0 .. count {
		unsafe {
			mut padding := &u8(executable.instructions.data) + index * size + code_cache_instruction_padding
			padding[0] = 0xa5
			padding[1] = 0x5a
		}
	}
	for prepared in [false, true] {
		mut writer := CodeWriter{share_operand_slots: prepared}
		writer.instructions(executable)
		assert writer.bytes.len == 8 + count * (size + int(sizeof(OperandSlots)))
		for index in 0 .. count {
			row := 8 + index * size
			slot := unsafe { (&OperandSlots(&u8(writer.bytes.data) + 8 + count * size))[index] }
			assert slot == expected_slots[index]
			for offset in 0 .. size {
				source := unsafe { (&u8(executable.instructions.data))[index * size + offset] }
				if offset == code_cache_instruction_padding || offset == code_cache_instruction_padding + 1 {
					assert source != 0
					assert writer.bytes[row + offset] == 0
				} else {
					assert writer.bytes[row + offset] == source
				}
			}
		}
	}
}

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
	parsed := second.load_code_cache(code_cache_module_source, .module, ParseOptions{}) or { panic('no code cache file was loaded') }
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
	assert vm.load_code_cache(code_cache_module_source + ' ', .module, ParseOptions{}) == none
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
	parsed := vm.load_code_cache(code_cache_merge_source, .module, ParseOptions{}) or {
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

fn test_cache_rewrite_keeps_stored_and_pending_bodies_but_drops_invalid_offsets() {
	if keep_parse_syntax { return }
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-rewrite-dropped-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	mut vm, main := code_cache_visit(directory, ['a', 'b'])
	vm.syntax_idle_ns = 0
	assert vm.release_idle_syntax(i64(1) << 62) >= 1
	mut entry := code_cache_entry(main.parsed) or { panic('stored entry') }
	b := main.export_value(mut vm, utf16_string('b'))!.as_function() as ECMAScriptFunction
	index := int(b.data.table_index)
	assert entry.function_offset(index) >= 0
	assert code_cache_call(mut vm, main, 'c', []) == 'c'
	entry.dropped[index] = true
	assert entry.is_dirty()
	main.parsed.release_syntax()
	entry.write(directory, code_cache_file(directory))!
	assert entry.function_offset(index) == -1
	mut reopened, cached := code_cache_visit(directory, ['a', 'c'])
	assert cached.parsed.is_from_code_cache() && cached.parsed.syntax_is_released()
	assert code_cache_call(mut reopened, cached, 'b', []) == 'b'
	assert !cached.parsed.syntax_is_released()
}

fn test_reusing_written_function_records_preserves_a_growing_cache() {
	if keep_parse_syntax { return }
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-record-reuse-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	mut vm, main := code_cache_visit(directory, ['a', 'c'])
	vm.syntax_idle_ns = 0
	assert vm.release_idle_syntax(i64(1) << 62) >= 1
	parsed := main.parsed
	mut entry := code_cache_entry(parsed) or { panic('missing cache entry') }
	assert entry.function_records_end > entry.code_table + 4 * parsed.function_table.entries.len
	assert code_cache_call(mut vm, main, 'b', []) == 'b'
	assert code_cache_field_function_name(mut vm, main, 'réponse') == 'réponse'
	assert !parsed.syntax_is_released()
	parsed.release_syntax()
	assert entry.is_dirty()
	// Compare the mapped metadata path against regenerating every record,
	// including newly discovered class elements and newly compiled bodies.
	regenerate := CodeCacheSource{...*entry, function_records_end: 0, own_function_layout: false}
	expected := encode_code_cache(&regenerate)!
	entry.write(directory, code_cache_file(directory))!
	assert entry.bytes == expected.bytes
	mut reopened, cached := code_cache_visit(directory, ['a', 'b', 'c'])
	assert code_cache_field_function_name(mut reopened, cached, 'réponse') == 'réponse'
	assert cached.parsed.is_from_code_cache() && cached.parsed.syntax_is_released()
}

fn test_reusing_loaded_function_records_preserves_a_growing_cache() {
	if keep_parse_syntax { return }
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-loaded-records-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	mut first, _ := code_cache_visit(directory, ['a'])
	assert code_cache_release(mut first) >= 1
	mut later, main := code_cache_visit(directory, ['b'])
	parsed := main.parsed
	mut entry := code_cache_entry(parsed) or { panic('missing loaded cache entry') }
	assert entry.from_file
	start := entry.code_table + 4 * parsed.function_table.entries.len
	if code_cache_reuse_loaded_function_records {
		assert entry.function_records_end > start
		assert parsed.function_table.stored.has_ordered_offsets(entry.bytes, start,
			entry.function_records_end, parsed.function_table.entries.len)
	} else {
		assert entry.function_records_end == 0
	}
	assert code_cache_field_function_name(mut later, main, 'réponse') == 'réponse'
	parsed.release_syntax()
	regenerate := CodeCacheSource{...*entry, function_records_end: 0}
	expected := encode_code_cache(&regenerate)!
	entry.write(directory, code_cache_file(directory))!
	assert entry.bytes == expected.bytes
	mut revisit, cached := code_cache_visit(directory, ['a', 'b'])
	assert code_cache_field_function_name(mut revisit, cached, 'réponse') == 'réponse'
	assert cached.parsed.is_from_code_cache() && cached.parsed.syntax_is_released()
}

fn test_loaded_function_record_offsets_must_be_ordered_in_the_record_region() {
	mut writer := CodeWriter{bytes: []u8{len: 64}}
	stored := StoredFunctionRecords{table: 4}
	writer.put_u32(4, 24)
	writer.put_u32(12, 40)
	assert stored.has_ordered_offsets(writer.bytes, 24, 48, 3)
	for invalid in [u32(22), 24, 39, 48] {
		writer.put_u32(12, invalid)
		assert !stored.has_ordered_offsets(writer.bytes, 24, 48, 3)
	}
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

const code_cache_script_source = 'var total = 1; const unit = "u";
function grow(n) { total += n; return total + unit; }
function later() { return "later" + total; }
grow(2);
/*' + 'x'.repeat(syntax_arena_minimum_bytes) + '*/'

// Runs the script in a new VM; a repeat visit finds it in the cache.
fn code_cache_script_visit(directory string, filename string, line u32) (&VM, &ParsedSource, string) {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_code_cache(directory) or { panic(err) }
	parsed := vm.load_code_cache(code_cache_script_source, .script, ParseOptions{}) or {
		parse_source_releasable(code_cache_script_source, .script, ParseOptions{})
	}
	mut script := &Script{realm: vm.realm(), filename: filename, starting_line: line, parsed: parsed, is_strict_mode: parsed.is_strict_mode}
	value := vm.run(mut script) or { panic(err) }
	if cached := script.cached_executable {
		assert cached.name.str() == filename && cached.starting_line == line
	}
	return vm, parsed, value.as_string().str()
}

fn code_cache_release(mut vm VM) int {
	vm.syntax_idle_ns = 0
	return vm.release_idle_syntax(i64(1) << 62)
}

fn test_large_unicode_first_publication_preserves_source_and_code() {
	if keep_parse_syntax { return }
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-initial-payload-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	source := 'function twice(n) { return n * 2; } twice(21); /*'
		+ '名前'.repeat(16 << 10) + '*/'
	for visit in 0 .. 2 {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.enable_code_cache(directory)!
		parsed := vm.load_code_cache(source, .script, ParseOptions{}) or {
			parse_source_releasable(source, .script, ParseOptions{})
		}
		assert parsed.is_from_code_cache() == (visit == 1)
		mut script := &Script{realm: vm.realm(), filename: '/large.js', starting_line: 1, parsed: parsed}
		assert vm.run(mut script)!.as_double() == 42
		if visit == 0 { assert code_cache_release(mut vm) == 1 }
		assert parsed.syntax_is_released()
		entry := code_cache_entry(parsed) or { panic('missing cache entry') }
		assert parsed.source_text == source
		assert entry.mapped_source_units().as_slice() == utf16_string(source).as_slice()
	}
}

fn test_a_classic_script_runs_from_the_code_cache_without_parsing() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-script-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	if keep_parse_syntax { return }
	mut first, _, value := code_cache_script_visit(directory, '/a.js', 1)
	assert value == '3u'
	assert code_cache_release(mut first) >= 1
	// Another URL serves the same text: the name is the new script's.
	mut second, parsed, again := code_cache_script_visit(directory, '/b.js', 1)
	assert again == '3u' && parsed.is_from_code_cache() && parsed.syntax_is_released()
	mut probe := Script.parse('grow(4) + later()', second.realm(), 'probe.js', unsafe { nil })!
	assert second.run(mut probe)!.as_string().str() == '7ulater7'
	// `later` was never compiled, so it parsed the source.
	assert !parsed.syntax_is_released()
	// A script is not stored or used when it starts on another line.
	_, moved, third := code_cache_script_visit(directory, '/a.js', 9)
	assert third == '3u' && moved.is_from_code_cache() && !moved.syntax_is_released()
}

fn test_a_written_source_keeps_no_compiled_code_in_memory_and_reuses_its_file() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-memory-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	if keep_parse_syntax { return }
	mut first, parsed, _ := code_cache_script_visit(directory, '/a.js', 1)
	entry := code_cache_entry(parsed) or { panic('the script registered') }
	assert entry.pending_bytes() > 0
	assert code_cache_release(mut first) >= 1
	assert entry.pending_bytes() == 0
	// The same parsed source in another VM decodes what the file holds.
	mut second := VM.create()
	create_simple_execution_context(mut second)
	second.enable_code_cache(directory)!
	mut script := &Script{realm: second.realm(), filename: '/a.js', parsed: parsed, is_strict_mode: parsed.is_strict_mode}
	assert second.run(mut script)!.as_string().str() == '3u'
	assert parsed.syntax_is_released() && entry.pending_bytes() == 0
	// Loading encodes nothing again.
	mut third, loaded, _ := code_cache_script_visit(directory, '/a.js', 1)
	again := code_cache_entry(loaded) or { panic('the script registered') }
	assert again.pending_bytes() == 0 && code_cache_release(mut third) == 0
}

fn test_mapped_cache_publication_keeps_the_written_bytes_after_replacement() {
	$if macos || linux {
		directory := os.join_path(os.temp_dir(), 'vox-code-cache-publication-${os.getpid()}')
		os.mkdir_all(directory)!
		defer { os.rmdir_all(directory) or {} }
		path := os.join_path(directory, 'record.jscc')
		first, first_replaced := publish_mapped_code_cache(path, [u8(1), 2, 3])!
		second, second_replaced := publish_mapped_code_cache(path, [u8(4), 5])!
		assert first_replaced == 0
		assert second_replaced == 3
		assert first == [u8(1), 2, 3] && second == [u8(4), 5]
		assert os.read_bytes(path)! == second
		assert os.ls(directory)! == ['record.jscc']
		os.rm(path)!
		os.mkdir(path)!
		if _, _ := publish_mapped_code_cache(path, [u8(6)]) {
			assert false, 'Publishing over a directory must fail'
		}
		assert os.is_dir(path)
		assert os.ls(directory)! == ['record.jscc']
		assert first == [u8(1), 2, 3] && second == [u8(4), 5]
	}
}

fn test_mapped_cache_publication_recreates_a_missing_shard() {
	$if macos || linux {
		directory := os.join_path(os.temp_dir(), 'vox-code-cache-missing-shard-${os.getpid()}')
		defer { os.rmdir_all(directory) or {} }
		shard := os.join_path(directory, 'ab')
		path := os.join_path(shard, 'record.jscc')
		first, first_replaced := publish_mapped_code_cache(path, [u8(1), 2, 3])!
		assert first_replaced == 0
		assert os.ls(shard)! == ['record.jscc']
		os.rmdir_all(shard)!
		second, second_replaced := publish_mapped_code_cache(path, [u8(4), 5])!
		assert second_replaced == 0
		assert first == [u8(1), 2, 3] && second == [u8(4), 5]
		assert os.read_bytes(path)! == second
		assert os.ls(shard)! == ['record.jscc']
	}
}

fn test_code_cache_view_reads_and_updates_the_open_file_after_rename() {
	$if macos || linux {
		directory := os.join_path(os.temp_dir(), 'vox-code-cache-view-${os.getpid()}')
		os.mkdir_all(directory)!
		defer { os.rmdir_all(directory) or {} }
		path := os.join_path(directory, 'current.jscc')
		old_path := os.join_path(directory, 'older.jscc')
		assert open_code_cache_view(directory) == none
		assert open_code_cache_view(path) == none
		os.write_file(path, '')!
		assert open_code_cache_view(path) == none

		initial_time := 1_600_000_000
		os.write_file(path, 'older bytes')!
		os.utime(path, initial_time, initial_time)!
		view := open_code_cache_view(path) or { panic('cannot open the cache file') }
		defer {
			view.discard()
			view.close()
		}
		os.rename(path, old_path)!
		os.write_file(path, 'new bytes')!
		os.utime(path, initial_time, initial_time)!
		view.touch()
		assert view.bytes == 'older bytes'.bytes()
		assert os.stat(old_path)!.mtime > initial_time
		assert os.stat(path)!.mtime == initial_time
	}
}

fn test_the_code_cache_evicts_the_least_recently_used_files() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-prune-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	os.mkdir_all(os.join_path(directory, 'aa'))!
	foreign := os.join_path(directory, 'aa', 'notes.txt')
	os.write_file(foreign, 'x'.repeat(4000))!
	// The oldest file, with the cache's extension but not its naming.
	similar := os.join_path(directory, 'aa', 'notes.jscc')
	os.write_file(similar, 'x'.repeat(1000))!
	os.utime(similar, 1, 1)!
	mut paths := []string{}
	for index in 0 .. 4 {
		path := os.join_path(directory, 'aa', 'aa' + '${index}'.repeat(62) + '.jscc')
		os.write_file(path, 'x'.repeat(1000))!
		os.utime(path, 1000 + index, 1000 + index)!
		paths << path
	}
	os.utime(paths[0], 2000, 2000)!
	assert prune_code_cache(directory, 4000) == 4000
	assert paths.all(os.exists(it))
	// Over the limit: down to three quarters, oldest first.
	assert prune_code_cache(directory, 3999) == 2000
	assert os.exists(paths[0]) && os.exists(paths[3])
	assert !os.exists(paths[1]) && !os.exists(paths[2])
	assert os.exists(foreign) && os.exists(similar)
}

const code_cache_complete_source = 'export function used() { return "used"; }
export function unused(a, { b } = { b: 2 }) { const inner = () => a + b; return inner() + ":" + nested(); function nested() { return "n"; } }
export function* items() { yield 1; yield 2; }
export async function later() { return 3; }
export class Late { count = 4; #hidden = 5; named = () => 1; static ready = "r"; static { Late.block = 6; } sum() { return this.count + this.#hidden + Late.block; } get label() { return Late.ready; } }
export function lateUse() { const late = new Late(); return late.sum() + late.label + late.named.name + [...items()].join(""); }
export function usedAgain(mark) { throw mark; }
/*' + 'x'.repeat(syntax_arena_minimum_bytes) + '*/'

fn code_cache_complete_visit(directory string) (&VM, &SourceTextModule, &ParsedSource) {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_code_cache(directory) or { panic(err) }
	mut fixture := code_cache_fixture(mut vm)
	parsed := vm.load_code_cache(code_cache_complete_source, .module, ParseOptions{}) or {
		parse_source_releasable(code_cache_complete_source, .module, ParseOptions{})
	}
	fixture.modules['/main.js'] = &SourceTextModule{module_realm: vm.realm(), module_filename: '/main.js', parsed: parsed}
	return vm, fixture.run('/main.js') or { panic(err) }, parsed
}

fn test_writing_all_function_bytecode_leaves_no_completion_job() {
	if keep_parse_syntax || !code_cache_covered_write { return }
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-covered-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	source := 'export function value() { return 42; }\n/*' + 'x'.repeat(syntax_arena_minimum_bytes) + '*/'
	mut first := VM.create()
	create_simple_execution_context(mut first)
	first.enable_code_cache(directory)!
	first.host_wants_code_cache_completion = fn () { panic('all bodies were already compiled') }
	parsed := parse_source_releasable(source, .module, ParseOptions{})
	mut fixture := code_cache_fixture(mut first)
	fixture.modules['/main.js'] = &SourceTextModule{module_realm: first.realm(), module_filename: '/main.js', parsed: parsed}
	main := fixture.run('/main.js')!
	assert code_cache_call(mut first, main, 'value', []) == '42'
	assert code_cache_release(mut first) >= 1
	assert !code_cache_completion_has_jobs(directory)
	assert code_cache_file_is_complete(code_cache_file(directory))

	mut later := VM.create()
	create_simple_execution_context(mut later)
	later.enable_code_cache(directory)!
	loaded := later.load_code_cache(source, .module, ParseOptions{}) or { panic('load') }
	mut same := code_cache_fixture(mut later)
	same.modules['/main.js'] = &SourceTextModule{module_realm: later.realm(), module_filename: '/main.js', parsed: loaded}
	revisit := same.run('/main.js')!
	assert code_cache_call(mut later, revisit, 'value', []) == '42'
	assert loaded.syntax_is_released()
}

fn test_missing_class_initializer_still_queues_completion_without_ordinary_functions() {
	if keep_parse_syntax { return }
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-pending-field-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	source := 'export class Remaining { value = 7; }\n/*' + 'x'.repeat(syntax_arena_minimum_bytes) + '*/'
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_code_cache(directory)!
	vm.host_wants_code_cache_completion = fn () {}
	parsed := parse_source_releasable(source, .module, ParseOptions{})
	mut fixture := code_cache_fixture(mut vm)
	fixture.modules['/main.js'] = &SourceTextModule{module_realm: vm.realm(), module_filename: '/main.js', parsed: parsed}
	fixture.run('/main.js')!
	assert parsed.synthesized_records.len > 0
	assert code_cache_release(mut vm) >= 1
	assert !code_cache_file_is_complete(code_cache_file(directory))
	assert code_cache_completion_has_jobs(directory)
	assert complete_next_code_cache_job(directory)!
	assert code_cache_file_is_complete(code_cache_file(directory))
}

fn test_a_completed_source_never_parses_on_a_later_visit() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-complete-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	if keep_parse_syntax { return }
	mut requested := 0
	counter := unsafe { &requested }
	mut first, main, _ := code_cache_complete_visit(directory)
	first.host_wants_code_cache_completion = fn [counter] () { unsafe { (*counter)++ } }
	assert code_cache_call(mut first, main, 'used', []) == 'used'
	assert code_cache_release(mut first) >= 1
	assert requested == 1
	// The helper process: it runs none of the source.
	assert code_cache_completion_has_jobs(directory)
	job_dir := os.join_path(directory, 'jobs')
	job_name := os.ls(job_dir)![0]
	job_text := os.read_file(os.join_path(job_dir, job_name))!
	assert (job_text.count('\n') == 2) == code_cache_job_source_reference
	assert complete_next_code_cache_job(directory)!
	assert !code_cache_completion_has_jobs(directory)
	assert !complete_next_code_cache_job(directory)!
	mut second, again, parsed := code_cache_complete_visit(directory)
	second.host_wants_code_cache_completion = fn [counter] () { unsafe { (*counter)++ } }
	assert code_cache_call(mut second, again, 'unused', [Value.from_i32(1)]) == '3:n'
	assert code_cache_call(mut second, again, 'used', []) == 'used'
	assert parsed.syntax_is_released()
	// An initializer that embeds its field's name is stored by the visit that
	// runs it, so this one function parses once.
	assert code_cache_call(mut second, again, 'lateUse', []) == '15rnamed12'
	assert code_cache_release(mut second) == 1
	mut third, last, loaded := code_cache_complete_visit(directory)
	assert code_cache_call(mut third, last, 'lateUse', []) == '15rnamed12'
	assert code_cache_call(mut third, last, 'unused', [Value.from_i32(1)]) == '3:n'
	assert loaded.syntax_is_released()
	// A complete source asks for nothing more.
	assert requested == 1
}

fn test_an_interrupted_completion_is_not_retried_and_is_requested_by_a_later_visit_otherwise() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-retry-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	if keep_parse_syntax { return }
	jobs := os.join_path(directory, 'jobs')
	mut first, _, _ := code_cache_complete_visit(directory)
	assert code_cache_release(mut first) >= 1
	// No host starts helpers: the page leaves no job behind.
	assert os.ls(jobs) or { [] } == []
	// The file is incomplete, so a later visit asks again when it is idle.
	mut requested := 0
	counter := unsafe { &requested }
	mut second, _, _ := code_cache_complete_visit(directory)
	second.host_wants_code_cache_completion = fn [counter] () { unsafe { (*counter)++ } }
	second.release_idle_syntax(i64(1) << 62)
	assert requested == 1
	entries := os.ls(jobs)!
	assert entries.len == 1 && entries[0].ends_with('.job')
	mut waiting, _, _ := code_cache_complete_visit(directory)
	waiting.host_wants_code_cache_completion = fn [counter] () { unsafe { (*counter)++ } }
	waiting.release_idle_syntax(i64(1) << 62)
	assert requested == 2 && os.ls(jobs)! == entries
	// A helper that died leaves its marker, and no visit asks again.
	os.mv(os.join_path(jobs, entries[0]), os.join_path(jobs, entries[0].replace('.job', '.run')))!
	mut third, _, _ := code_cache_complete_visit(directory)
	third.host_wants_code_cache_completion = fn [counter] () { unsafe { (*counter)++ } }
	third.release_idle_syntax(i64(1) << 62)
	assert requested == 2 && !complete_next_code_cache_job(directory)!
}

fn test_a_job_that_does_not_match_its_name_is_dropped() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-job-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	if keep_parse_syntax { return }
	mut vm, _, parsed := code_cache_complete_visit(directory)
	assert code_cache_release(mut vm) >= 1
	cache := code_cache_file(directory)
	original := os.read_bytes(cache)!
	jobs := os.join_path(directory, 'jobs')
	os.mkdir_all(jobs)!
	// This job names a different key but has the exact source of an existing
	// incomplete cache entry. That entry must remain untouched.
	os.write_file(os.join_path(jobs, 'a'.repeat(64) + '.job'),
		'module\n${parsed.syntax_recursion_depth}\n${parsed.source_text}')!
	os.write_file(os.join_path(jobs, 'notes.job'), 'module\n256\n/x.js\n')!
	assert complete_next_code_cache_job(directory)!
	assert !complete_next_code_cache_job(directory)!
	assert os.ls(jobs)! == ['notes.job']
	assert os.read_bytes(cache)! == original
}

fn test_reference_completion_validates_the_cache_key_and_mapped_source() {
	if keep_parse_syntax { return }
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-job-reference-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	mut vm, _, parsed := code_cache_complete_visit(directory)
	assert code_cache_release(mut vm) >= 1
	options := ParseOptions{max_recursion_depth: parsed.syntax_recursion_depth}
	key := code_cache_key(vm.code_cache_abi, parsed.source_text, .module, options.max_recursion_depth)
	cache := vm.code_cache_path(key)
	mut payload := os.read_bytes(cache)!
	wrong_key := 'a'.repeat(64)
	wrong_path := vm.code_cache_path(wrong_key)
	os.mkdir_all(os.dir(wrong_path))!
	os.write_file_array(wrong_path, payload)!
	assert vm.load_code_cache_for_key(none, .module, options, wrong_key) == none
	assert vm.load_code_cache_for_key(none, none, options, wrong_key) == none
	assert vm.load_code_cache_for_key(none, .module, ParseOptions{
		max_recursion_depth: options.max_recursion_depth + 1
	}, key) == none
	matches := vm.load_code_cache_for_key(none, .module, options, key) or { panic('reference must load') }
	assert matches.source_text == parsed.source_text

	// Change the mapped source while leaving its digest, length and header
	// intact. Publish a replacement so any retained mapping stays valid.
	text_offset := payload.bytestr().index(parsed.source_text) or { panic('missing source text') }
	payload[text_offset] ^= 1
	temporary := cache + '.tmp'
	os.write_file_array(temporary, payload)!
	os.rename(temporary, cache)!
	assert vm.load_code_cache_for_key(none, .module, options, key) == none
}

fn test_completion_batch_claims_existing_jobs_and_leaves_new_jobs_for_the_next_listing() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-batch-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	jobs := os.join_path(directory, 'jobs')
	os.mkdir_all(jobs)!
	first := os.join_path(jobs, 'a'.repeat(64) + '.job')
	disappearing := os.join_path(jobs, 'b'.repeat(64) + '.job')
	later := os.join_path(jobs, 'c'.repeat(64) + '.job')
	os.write_file(first, '')!
	os.write_file(disappearing, '')!
	mut batch := new_code_cache_completion_batch(directory)
	os.rm(disappearing)!
	os.write_file(later, '')!
	assert batch.complete_next()!
	assert !batch.complete_next()!
	assert !os.exists(first) && os.is_file(later)
	assert code_cache_completion_has_jobs(directory)
	assert complete_next_code_cache_job(directory)!
	assert !code_cache_completion_has_jobs(directory)
}

fn test_completion_batch_reuses_worker_vm_for_newly_published_sources() {
	if keep_parse_syntax { return }
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-shared-worker-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	options := ParseOptions{max_recursion_depth: 256}
	mut sources := []string{}
	mut batch := new_code_cache_completion_batch(directory)
	mut first_worker := ?&VM(none)
	for number in [21, 42] {
		source := 'globalThis.effects = 0; export function late(arg = ${number}) {
			effects++; return (() => arg * 2)();
		} /*' + 'x'.repeat(syntax_arena_minimum_bytes) + '*/'
		sources << source
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.enable_code_cache(directory)!
		vm.host_wants_code_cache_completion = fn () {}
		mut fixture := code_cache_fixture(mut vm)
		parsed := parse_source_releasable(source, .module, options)
		fixture.modules['/main.js'] = &SourceTextModule{
			module_realm: vm.realm()
			module_filename: '/main.js'
			parsed: parsed
		}
		fixture.run('/main.js')!
		assert code_cache_release(mut vm) >= 1
		assert !batch.complete_next()!
		batch.refresh_jobs()
		assert batch.entries.len == 1
		job := os.read_file(os.join_path(batch.jobs, batch.entries[0]))!
		assert (job.len == 0) == (empty_cache_jobs && code_cache_job_source_reference)
		assert batch.complete_next()!
		if number == 21 { first_worker = batch.vm }
	}

	assert !batch.complete_next()!
	assert !code_cache_completion_has_jobs(directory)
	if code_cache_fresh_job_vm {
		assert batch.vm == none
	} else {
		first := first_worker or { panic('missing worker VM') }
		second := batch.vm or { panic('missing worker VM') }
		assert voidptr(first) == voidptr(second)
		assert second.execution_context_stack().len == 0
	}

	for index, source in sources {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.enable_code_cache(directory)!
		loaded := vm.load_code_cache(source, .module, options) or { panic('load') }
		mut fixture := code_cache_fixture(mut vm)
		fixture.modules['/main.js'] = &SourceTextModule{
			module_realm: vm.realm()
			module_filename: '/main.js'
			parsed: loaded
		}
		main := fixture.run('/main.js')!
		assert vm.global_object().get(mut vm, PropertyName.from_str('effects'))!.as_i32() == 0
		assert code_cache_call(mut vm, main, 'late', []) == (42 * (index + 1)).str()
		assert vm.global_object().get(mut vm, PropertyName.from_str('effects'))!.as_i32() == 1
		assert loaded.syntax_is_released()
	}
}

fn test_a_page_does_not_replace_a_file_that_was_completed_meanwhile() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-race-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	if keep_parse_syntax { return }
	mut first, main, parsed := code_cache_complete_visit(directory)
	first.host_wants_code_cache_completion = fn () {}
	assert code_cache_release(mut first) >= 1
	assert complete_next_code_cache_job(directory)!
	// The same page compiles more, and would store only what it knows.
	assert code_cache_call(mut first, main, 'unused', [Value.from_i32(1)]) == '3:n'
	assert code_cache_release(mut first) == 1
	entry := code_cache_entry(parsed) or { panic('registered') }
	assert entry.pending_bytes() == 0 && code_cache_release(mut first) == 0
	assert os.ls(os.join_path(directory, 'jobs'))! == []
	mut second, again, loaded := code_cache_complete_visit(directory)
	assert code_cache_call(mut second, again, 'lateUse', []) == '15rnamed12'
	assert (code_cache_entry(loaded) or { panic('registered') }).complete
}

fn test_decoded_names_are_views_of_the_mapped_file() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-views-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	if keep_parse_syntax { return }
	mut first, main, _ := code_cache_complete_visit(directory)
	first.host_wants_code_cache_completion = fn () {}
	assert code_cache_call(mut first, main, 'used', []) == 'used'
	assert code_cache_release(mut first) >= 1
	assert complete_next_code_cache_job(directory)!
	mut second, again, parsed := code_cache_complete_visit(directory)
	assert code_cache_call(mut second, again, 'lateUse', []) == '15rnamed12'
	entry := code_cache_entry(parsed) or { panic('registered') }
	low := u64(voidptr(entry.bytes.data))
	mut names := 0
	for index in 0 .. parsed.function_table.entries.len {
		offset := entry.function_offset(index)
		if offset < 0 { continue }
		executable := second.decode_cached_executable(entry, offset, none) or { panic('decode') }
		high := low + u64(entry.bytes.len)
		assert executable.mapped
		for data in [voidptr(executable.instructions.data), executable.operand_slots.data, executable.bytecode_source_positions.data] {
			assert u64(data) >= low && u64(data) < high && u64(data) % 4 == 0
		}
		assert executable.operand_slots.len == executable.instructions.len
		// What the interpreter asks for is what the file holds.
		assert voidptr(executable.operand_slots_for(executable.operand_bases())) == executable.operand_slots.data
		expected := executable.compute_operand_slots(executable.operand_bases())
		for slot, value in expected { assert executable.operand_slots[slot] == value }
		mut texts := executable.identifier_table.clone()
		texts << executable.local_variable_names
		for binding in executable.function_register_bindings { texts << binding.name }
		for text in texts {
			if text.count == 0 { continue }
			address := u64(voidptr(text.units))
			assert address >= low && address + u64(text.count) * 2 <= low + u64(entry.bytes.len)
			assert address % 2 == 0
			names++
		}
	}
	assert names >= 10
}

fn code_cache_records(parsed &ParsedSource) int {
	mut count := 0
	for entry in parsed.function_table.entries { if entry != none { count++ } }
	return count
}

// The only cache file in `directory`.
fn code_cache_file(directory string) string {
	for part in os.ls(directory) or { panic(err) } {
		if part.len != 2 { continue }
		for name in os.ls(os.join_path(directory, part)) or { panic(err) } {
			if name.ends_with('.jscc') { return os.join_path(directory, part, name) }
		}
	}
	panic('no cache file')
}

fn code_cache_completed(directory string) {
	mut first, _, _ := code_cache_complete_visit(directory)
	first.host_wants_code_cache_completion = fn () {}
	assert code_cache_release(mut first) >= 1
	assert complete_next_code_cache_job(directory) or { panic(err) }
}

fn test_loading_creates_only_the_records_a_visit_uses() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-lazy-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	if keep_parse_syntax { return }
	code_cache_completed(directory)
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_code_cache(directory)!
	parsed := vm.load_code_cache(code_cache_complete_source, .module, ParseOptions{}) or { panic('load') }
	assert parsed.function_table.entries.len > 8 && code_cache_records(parsed) == 0
	mut fixture := code_cache_fixture(mut vm)
	fixture.modules['/main.js'] = &SourceTextModule{module_realm: vm.realm(), module_filename: '/main.js', parsed: parsed}
	main := fixture.run('/main.js')!
	// Linking creates the module's own functions, not the ones inside them.
	linked := code_cache_records(parsed)
	assert linked > 0 && linked < parsed.function_table.entries.len
	assert code_cache_call(mut vm, main, 'unused', [Value.from_i32(1)]) == '3:n'
	assert code_cache_records(parsed) > linked
	// A record is created once: function objects compare by it.
	assert voidptr(parsed.function_table.get(FunctionId{id: 0})) == voidptr(parsed.function_table.get(FunctionId{id: 0}))
	// Parsing again attaches a body to every record, used before or not.
	parsed.ensure_syntax()!
	assert code_cache_records(parsed) == parsed.function_table.entries.len
	for entry in parsed.function_table.entries { assert !(entry or { panic('record') }).released }
}

fn test_a_rewrite_copies_records_that_were_never_created() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-raw-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	if keep_parse_syntax { return }
	code_cache_completed(directory)
	path := code_cache_file(directory)
	before := os.read_bytes(path)!
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_code_cache(directory)!
	parsed := vm.load_code_cache(code_cache_complete_source, .module, ParseOptions{}) or { panic('load') }
	mut entry := code_cache_entry(parsed) or { panic('entry') }
	entry.write(directory, path)!
	assert code_cache_records(parsed) == 0
	assert os.read_bytes(path)! == before
}

fn test_unicode_source_units_round_trip_through_a_mapped_file_rewrite() {
	if keep_parse_syntax { return }
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-units-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	source := 'var greeting = "hé𐐀"; greeting; /*' + 'x'.repeat(syntax_arena_minimum_bytes) + '*/'
	mut first := VM.create()
	create_simple_execution_context(mut first)
	first.enable_code_cache(directory)!
	parsed := parse_source_releasable(source, .script, ParseOptions{})
	mut script := &Script{realm: first.realm(), filename: '/unicode.js', starting_line: 1, parsed: parsed}
	assert first.run(mut script)!.as_string().str() == 'hé𐐀'
	assert code_cache_release(mut first) >= 1
	path := code_cache_file(directory)
	before := os.read_bytes(path)!
	mut written := code_cache_entry(parsed) or { panic('entry') }
	assert written.mapped_source_units().as_slice() == utf16(source)
	written.write(directory, path)!
	assert os.read_bytes(path)! == before

	mut later := VM.create()
	create_simple_execution_context(mut later)
	later.enable_code_cache(directory)!
	loaded := later.load_code_cache(source, .script, ParseOptions{}) or { panic('load') }
	mut mapped := code_cache_entry(loaded) or { panic('entry') }
	assert mapped.mapped_source_units().as_slice() == utf16(source)
	mapped.write(directory, path)!
	assert os.read_bytes(path)! == before
	mut revisit := &Script{realm: later.realm(), filename: '/unicode.js', starting_line: 1, parsed: loaded}
	assert later.run(mut revisit)!.as_string().str() == 'hé𐐀'
	assert loaded.syntax_is_released()
}

fn test_pending_records_survive_in_place_writes_growth_and_rollback() {
	mut source := CodeCacheSource{parsed: parse_source_releasable('0', .script, ParseOptions{})}
	defer { source.drop_pending() }
	value := Instruction{op: .end, lhs: Operand.constant(0)}
	small := &Executable{
		constants: [js_undefined()]
		instructions: [value]
		bytecode_length: 1
		native_cache_scope: 'short'
	}
	invalid := &Executable{...small, class_field_initializers: [&JsFunctionData{}]}
	large := &Executable{...small, instructions: []Instruction{len: 256, init: value}, bytecode_length: 256}
	first := source.encode_pending(small, true) or { panic('first record') }
	initial_capacity := source.pending_cap
	initial_end := source.pending_len
	invalid_span := source.encode_pending(invalid, false)
	assert invalid_span == none
	assert source.pending_len == initial_end
	second := source.encode_pending(small, false) or { panic('second record') }
	assert second.offset >= initial_end
	assert source.pending_cap == initial_capacity
	third := source.encode_pending(large, true) or { panic('large record') }
	assert source.pending_cap > initial_capacity
	fourth := source.encode_pending(small, true) or { panic('record after growth') }
	for index, span in [first, second, third, fourth] {
		mut reference := CodeWriter{}
		reference.sized_executable(if index == 2 { large } else { small }, map[voidptr]int{})!
		assert span.len == reference.bytes.len
		assert unsafe { vmemcmp(source.pending + span.offset, reference.bytes.data, span.len) } == 0
	}
	source.drop_pending()
	assert small.operand_slots == [instruction_operand_slots(&value, small.operand_bases(), small.argument_operands)]
	assert large.operand_slots == large.compute_operand_slots(large.operand_bases())
}

fn test_first_cache_write_preserves_pending_order_alignment_and_gaps() {
	mut source := CodeCacheSource{parsed: parse_source_releasable('0', .script, ParseOptions{})}
	defer { source.drop_pending() }
	end := Instruction{op: .end, lhs: Operand.constant(0)}
	for index in [1, 2, 4, -1, 5, 0, 6] {
		size := if index == 5 { 256 } else { 1 }
		executable := &Executable{
			constants: [Value.from_i32(i32(index))]
			instructions: []Instruction{len: size, init: end}
			bytecode_length: u32(size)
			native_cache_scope: 'pending'
		}
		span := source.encode_pending(executable, false) or { panic('pending record') }
		// Another record occupies the gap between functions 4 and 5.
		if index >= 0 { source.function_pending[index] = span }
	}

	mut expected := CodeCacheFileWriter{}
	mut actual := CodeCacheFileWriter{}
	count := 8
	table := expected.reserve_table(count)
	assert actual.reserve_table(count) == table
	expected.u8(0x5a)
	actual.u8(0x5a)
	for index in 0 .. count {
		if span := source.function_pending[index] {
			expected.place(&source, -1, span, table + 4 * index)!
		}
	}
	actual.write_function_executables(&source, table, count)!
	assert actual.bytes == expected.bytes
	assert code_table_entry(actual.bytes, table, 3) == 0
	assert code_table_entry(actual.bytes, table, 7) == 0
}

fn test_borrowed_cache_payload_preserves_bytes_and_offsets_across_publications() {
	if code_cache_legacy_file_writer { return }
	mut text := '/*' + '名前'.repeat(16 << 10) + '*/'
	for index in 0 .. 28 { text += 'function f${index}() {}\n' }
	parsed := parse_source_releasable(text, .script, ParseOptions{})
	mut source := CodeCacheSource{parsed: parsed}
	defer { source.drop_pending() }
	end := Instruction{op: .end, lhs: Operand.constant(0)}
	small := &Executable{
		constants: [Value.from_i32(42)]
		instructions: [end]
		bytecode_length: 1
	}
	large := &Executable{...small, instructions: []Instruction{len: 256, init: end}, bytecode_length: 256}
	source.top_level_pending = source.encode_pending(small, false) or { panic('missing top level') }
	for index := parsed.function_table.entries.len - 1; index > 0; index-- {
		if index == 3 || index == 7 { continue }
		executable := if index % 2 == 0 { large } else { small }
		span := source.encode_pending(executable, false) or { panic('missing function') }
		source.function_pending[index] = span
	}
	parsed.release_syntax()
	flat := encode_code_cache(&source)!
	gathered := encode_code_cache_file(&source, true)!
	assert gathered.file_parts().len > 16
	if gathered.materialize() != flat.bytes { panic('gathered bytecode differs from flat encoding') }
	assert gathered.size == flat.bytes.len && gathered.top_level == flat.top_level
	assert gathered.units_offset == flat.units_offset && gathered.code_table == flat.code_table
	$if macos || linux {
		directory := os.join_path(os.temp_dir(), 'vox-cache-gathered-${os.getpid()}')
		defer { os.rmdir_all(directory) or {} }
		path := os.join_path(directory, 'cache.jscc')
		mapped, replaced := publish_encoded_code_cache(path, gathered)!
		assert replaced == 0
		if mapped != flat.bytes { panic('publication bytes differ from flat encoding') }
		source.write(directory, path)!
		span := source.encode_pending(large, false) or { panic('missing function for rewrite') }
		source.function_pending[0] = span
		source.function_pending[3] = source.encode_pending(small, false) or { panic('missing function inside stored range') }
		rewrite := encode_code_cache_file(&source, true)!
		// Relocating stored runs must produce the same offsets and bytes as
		// copying each function independently, including untouched gaps.
		owned_layout := source.own_function_layout
		source.own_function_layout = false
		expected := encode_code_cache(&source)!
		source.own_function_layout = owned_layout
		assert rewrite.spans.len > 0
		if rewrite.materialize() != expected.bytes { panic('gathered rewrite differs from flat encoding') }
		assert code_table_entry(expected.bytes, expected.code_table, 3) > 0
		assert code_table_entry(expected.bytes, expected.code_table, 7) == 0
		new_mapping, old_size := publish_encoded_code_cache(path, rewrite)!
		assert old_size == flat.bytes.len
		if new_mapping != expected.bytes || mapped != flat.bytes { panic('publication changed a mapped cache') }
	}
}

fn test_executable_header_bounds_content_and_unaligned_offset() {
	payload := [u8(1), 2, 3]
	mut writer := CodeWriter{}
	writer.u8(0xaa)
	writer.u32(u32(payload.len))
	writer.u32(0)
	writer.u64(hash.sum64(payload, code_cache_hash_seed))
	writer.bytes << payload
	end := writer.bytes.len
	writer.u8(0xbb)
	view := read_code_cache_executable_payload(writer.bytes, 1) or { panic('valid executable record') }
	assert view == payload
	assert view.data == unsafe { voidptr(&u8(writer.bytes.data) + 1 + code_cache_executable_header_size) }
	assert read_code_cache_executable_payload(writer.bytes, -1) == none
	assert read_code_cache_executable_payload(writer.bytes, 0x7fffffff) == none
	for length in 0 .. end {
		assert read_code_cache_executable_payload(unsafe { writer.bytes[..length] }, 1) == none
	}
	for position in [1, 5, 9, 17] {
		mut damaged := writer.bytes.clone()
		damaged[position] ^= 0x80
		assert read_code_cache_executable_payload(damaged, 1) == none
	}
}

fn test_copying_stored_code_cache_records_checks_the_mapped_span() {
	mut encoded := CodeWriter{}
	encoded.u8(0xaa)
	encoded.u32(3)
	encoded.u32(0)
	encoded.u64(42)
	encoded.bytes << [u8(1), 2, 3]
	parsed := parse_source_releasable('0', .script, ParseOptions{})
	for end in 1 .. encoded.bytes.len {
		source := CodeCacheSource{parsed: parsed, bytes: encoded.bytes[..end]}
		mut writer := CodeWriter{}
		if _ := writer.stored_or_pending(&source, 1, CodeSpan{}) {
			assert false, 'copied a truncated stored executable'
		}
		assert writer.bytes.len == 0
	}
	source := CodeCacheSource{parsed: parsed, bytes: encoded.bytes}
	mut writer := CodeWriter{}
	writer.stored_or_pending(&source, 1, CodeSpan{})!
	assert writer.bytes == encoded.bytes[1..]
}

fn test_cache_prefix_reads_packed_header_at_an_unaligned_offset() {
	mut writer := CodeWriter{}
	writer.u8(0xa1)
	writer.string(code_cache_magic)
	writer.u32(0x12345678)
	writer.u32(0x23456789)
	writer.u64(0xfedcba9876543210)
	end := writer.bytes.len
	writer.u8(0x55)
	mut reader := CodeReader{bytes: writer.bytes, offset: 1}
	head, digest, total := read_code_cache_prefix(mut reader)!
	assert head == 0x23456789
	assert total == 0x12345678
	assert digest == 0xfedcba9876543210
	assert reader.offset == end
	for length in 0 .. end {
		mut truncated := CodeReader{bytes: unsafe { writer.bytes[..length] }, offset: 1}
		if _, _, _ := read_code_cache_prefix(mut truncated) {
			assert false, 'accepted a ${length}-byte cache prefix'
		}
	}
	for offset in [1, 5] {
		mut bad := writer.bytes.clone()
		bad[offset] ^= 0x80
		mut malformed := CodeReader{bytes: bad, offset: 1}
		if _, _, _ := read_code_cache_prefix(mut malformed) {
			assert false, 'accepted damaged cache magic'
		}
	}
}

fn test_damaged_files_are_rejected_or_parsed_and_never_misread() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-damage-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	if keep_parse_syntax { return }
	code_cache_completed(directory)
	path := code_cache_file(directory)
	good := os.read_bytes(path)!
	mut rejected, mut parsed_again := 0, 0
	for step in 0 .. 800 {
		position := good.len * step / 800
		mut bad := good.clone()
		bad[position] ^= 0x41
		// Another inode: the loads before this one keep their mapping.
		os.rm(path)!
		os.write_file_array(path, bad)!
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.enable_code_cache(directory)!
		parsed := vm.load_code_cache(code_cache_complete_source, .module, ParseOptions{}) or {
			rejected++
			continue
		}
		// What loads has intact records; damaged code fails its own checks.
		for index in 0 .. parsed.function_table.entries.len { parsed.function_table.get(FunctionId{id: u32(index)}) }
		entry := code_cache_entry(parsed) or { panic('entry') }
		for index in 0 .. parsed.function_table.entries.len {
			offset := entry.function_offset(index)
			if offset < 0 { continue }
			vm.decode_cached_executable(entry, offset, none) or {
				parsed_again++
				continue
			}
			mut r := CodeReader{bytes: entry.bytes, offset: offset}
			end := int(r.u32()!) + offset + 16
			assert entry.bytes[offset..end] == good[offset..end]
		}
	}
	assert rejected > 20 && parsed_again > 5
	for length in [0, 1, 40, good.len / 2, good.len - 1] {
		os.rm(path)!
		os.write_file_array(path, good[..length])!
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.enable_code_cache(directory)!
		assert vm.load_code_cache(code_cache_complete_source, .module, ParseOptions{}) == none
	}
}

const code_cache_artifacts_source = 'export function match(text) { return /(b+)c/.exec(text)[1]; }
export function literals() { const list = []; for (let i = 0; i < 3; i++) list.push(/x(y)/g); return list; }
export function unmatched() { return /never(matched)/; }
export function add(first, second = 2, ...rest) { return first + second + rest.length; }
export function argumentsOf(a, b) { arguments[0] = 9; return a + b; }
export function read(o) { return o.x + o.y; }
export const word = "naïve — ünïcode";
/*' + 'x'.repeat(syntax_arena_minimum_bytes) + '*/'

fn code_cache_artifacts_visit(directory string) (&VM, &SourceTextModule, &ParsedSource) {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_code_cache(directory) or { panic(err) }
	mut fixture := code_cache_fixture(mut vm)
	parsed := vm.load_code_cache(code_cache_artifacts_source, .module, ParseOptions{}) or {
		parse_source_releasable(code_cache_artifacts_source, .module, ParseOptions{})
	}
	fixture.modules['/main.js'] = &SourceTextModule{module_realm: vm.realm(), module_filename: '/main.js', parsed: parsed}
	return vm, fixture.run('/main.js') or { panic(err) }, parsed
}

fn code_cache_artifacts(directory string) (&VM, &SourceTextModule, &ParsedSource) {
	mut first, _, _ := code_cache_artifacts_visit(directory)
	first.host_wants_code_cache_completion = fn () {}
	assert code_cache_release(mut first) >= 1
	assert complete_next_code_cache_job(directory) or { panic(err) }
	return code_cache_artifacts_visit(directory)
}

fn code_cache_call_value(mut vm VM, module_record &SourceTextModule, name string, arguments []Value) Value {
	function := module_record.export_value(mut vm, utf16_string(name)) or { panic(name) }
	return call(mut vm, function, js_undefined(), arguments) or { panic(name) }
}

fn test_cached_regexp_literals_share_one_program_compiled_on_first_match() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-regexp-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	if keep_parse_syntax { return }
	mut vm, main, parsed := code_cache_artifacts(directory)
	list := code_cache_call_value(mut vm, main, 'literals', []).as_object()
	mut regexps := []&RegExpObject{}
	for index in 0 .. 3 {
		value := list.get(mut vm, PropertyName.from_str('${index}'))!
		regexps << value.as_object().regexp_object() or { panic('regexp') }
	}
	for regexp in regexps { assert regexp.engine == unsafe { nil } }
	assert voidptr(regexps[0].literal) == voidptr(regexps[1].literal)
	program := regexps[1].compiled()
	for regexp in regexps { assert voidptr(regexp.compiled()) == voidptr(program) }
	assert program.program.capture_count == 1
	assert code_cache_call(mut vm, main, 'match', [Value.from_string(vm.create_string_from_str('abbc'))]) == 'bb'
	unmatched := code_cache_call_value(mut vm, main, 'unmatched', []).as_object().regexp_object() or { panic('regexp') }
	assert unmatched.literal.engine == unsafe { nil }
	assert parsed.syntax_is_released()
}

fn test_a_loaded_source_uses_the_text_in_the_mapped_file() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-text-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	if keep_parse_syntax { return }
	mut vm, main, parsed := code_cache_artifacts(directory)
	entry := code_cache_entry(parsed) or { panic('entry') }
	low := u64(voidptr(entry.bytes.data))
	high := low + u64(entry.bytes.len)
	assert parsed.source_text == code_cache_artifacts_source
	assert u64(voidptr(parsed.source_text.str)) >= low && u64(voidptr(parsed.source_text.str)) + u64(parsed.source_text.len) < high
	// The source is not ASCII: its UTF-16 units, which source ranges index, are mapped too.
	function := main.export_value(mut vm, utf16_string('add'))!.as_function() as ECMAScriptFunction
	code := function.source.source_code or { panic('source code') }
	units := code.code.as_slice()
	assert utf16_string(code_cache_artifacts_source).as_slice() == units
	assert u64(voidptr(units.data)) >= low && u64(voidptr(units.data)) + u64(units.len) * 2 <= high
	assert function.source_text()?.str() == 'function add(first, second = 2, ...rest) { return first + second + rest.length; }'
}

fn test_a_file_with_another_text_is_rejected() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-other-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	if keep_parse_syntax { return }
	_, _, stored := code_cache_artifacts(directory)
	units_offset := (code_cache_entry(stored) or { panic('entry') }).units_offset
	path := code_cache_file(directory)
	good := os.read_bytes(path)!
	mut bad := good.clone()
	marker := 'never(matched)'.bytes()
	mut flipped := 0
	for index in 0 .. bad.len - marker.len {
		if bad[index..index + marker.len] == marker {
			bad[index] = `N`
			flipped++
		}
	}
	assert flipped >= 1
	os.rm(path)!
	os.write_file_array(path, bad)!
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_code_cache(directory)!
	assert vm.load_code_cache(code_cache_artifacts_source, .module, ParseOptions{}) == none
	// The UTF-16 units are checked by their own hash.
	mut other := good.clone()
	other[units_offset + 20] ^= 1
	os.rm(path)!
	os.write_file_array(path, other)!
	assert vm.load_code_cache(code_cache_artifacts_source, .module, ParseOptions{}) == none
	os.rm(path)!
	os.write_file_array(path, good)!
	assert vm.load_code_cache(code_cache_artifacts_source, .module, ParseOptions{}) != none
}

fn test_stored_records_decode_parameters_when_their_function_is_called() {
	directory := os.join_path(os.temp_dir(), 'vox-code-cache-parameters-${os.getpid()}')
	defer { os.rmdir_all(directory) or {} }
	if keep_parse_syntax { return }
	mut vm, main, parsed := code_cache_artifacts(directory)
	function := main.export_value(mut vm, utf16_string('add'))!.as_function() as ECMAScriptFunction
	assert function.data.parameters.len == 0 && function.data.parameters_stored()
	assert code_cache_call_value(mut vm, main, 'add', [Value.from_i32(1)]).as_double() == 3
	assert function.data.parameter_list().len == 3 && !function.data.parameters_stored()
	assert code_cache_call_value(mut vm, main, 'add', [Value.from_i32(1), Value.from_i32(5), Value.from_i32(0)]).as_double() == 7
	assert code_cache_call_value(mut vm, main, 'argumentsOf', [Value.from_i32(1), Value.from_i32(5)]).as_double() == 6
	assert parsed.syntax_is_released()
	// A rewrite keeps them, decoded or not, and so does parsing again.
	mut entry := code_cache_entry(parsed) or { panic('entry') }
	before := os.read_bytes(code_cache_file(directory))!
	entry.write(directory, code_cache_file(directory))!
	assert os.read_bytes(code_cache_file(directory))! == before
	parsed.ensure_syntax()!
	assert function.data.parameter_list().len == 3
	parsed.release_syntax()
	assert function.data.parameter_list().len == 3
}
