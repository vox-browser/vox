// SPDX-License-Identifier: BSD-2-Clause
@[has_globals]
module libjs

import crypto.sha256
import os
import platform
import processmetrics
import time

// Persistent compiled-code cache. When the syntax of a large module or classic
// script is released, its released function records, a module's import/export
// summary and the executables this process compiled from it are written to a
// file named by the source text's digest. A later process that receives the
// same text builds a released ParsedSource from that file instead of parsing:
// a module links from its summary, the top level and functions decode their
// cached executables on first use, and only a function no earlier process
// compiled parses the source again (ensure_syntax()), as after a release.
//
// Code is encoded when it compiles, into a buffer that is freed once the file
// is written: the process-wide registry holds no executables, whose constants
// belong to a VM that can close first.
//
// Classic scripts are stored only when they start on line 1, as external
// scripts do; inline scripts are often generated anew for every visit.
//
// The files are bound to this browser executable and to the LibJS settings in
// its environment. VOX_LIBJS_CODE_CACHE=0 disables the cache;
// VOX_LIBJS_CODE_CACHE_LIMIT_MB bounds its directory, oldest use first.

const code_cache_magic = 'VOXJSCC9'
const code_cache_disabled = os.getenv('VOX_LIBJS_CODE_CACHE') == '0'
const code_cache_covered_write = os.getenv('VOX_LIBJS_CODE_CACHE_COVERED_WRITE') != '0'
const code_cache_legacy_file_writer = os.getenv('VOX_LIBJS_CODE_CACHE_LEGACY_FILE_WRITER') == '1'
const code_cache_reuse_function_records = os.getenv('VOX_LIBJS_CODE_CACHE_REUSE_FUNCTION_RECORDS') != '0'
const code_cache_reuse_loaded_function_records = os.getenv('VOX_LIBJS_CODE_CACHE_REUSE_LOADED_FUNCTION_RECORDS') != '0'
const code_cache_compact_rewrite = os.getenv('VOX_LIBJS_CODE_CACHE_COMPACT_REWRITE') != '0'
const code_cache_reserve_initial_payload = os.getenv('VOX_LIBJS_CODE_CACHE_RESERVE_INITIAL_PAYLOAD') != '0'
const code_cache_copy_function_spans = os.getenv('VOX_LIBJS_CODE_CACHE_COPY_FUNCTION_SPANS') != '0'
const code_cache_direct_rewrite_offsets = os.getenv('VOX_LIBJS_CODE_CACHE_DIRECT_REWRITE_OFFSETS') != '0'
const code_cache_group_pending_spans = os.getenv('VOX_LIBJS_CODE_CACHE_GROUP_PENDING_SPANS') != '0'
const code_cache_default_limit_mb = 256
const code_cache_hash_seed = u64(0x564f58)
const code_cache_executable_header_size = 16

struct CodeSpan {
	offset int
	len    int
}

// What the cache knows about one ParsedSource, shared by every VM that
// uses it. Executables are decoded per VM: their constants are VM strings.
@[heap]
struct CodeCacheSource {
	// Keeps the registry's key address from being reused.
	parsed &ParsedSource
mut:
	key       string
	text_digest string
	from_file bool
	// The mapped file, and the offsets of the executables in it.
	bytes               []u8
	top_level_offset    int = -1
	// The UTF-16 units of a source that is not ASCII; none otherwise.
	units_offset        int
	units_count         int
	units_hash          u64
	// Offset of the file's table of executable offsets, by function index; 0
	// where it has none. Entries found unusable are dropped here.
	code_table          int = -1
	// The mapped publication path retains the exact bytes and order we wrote.
	// A file reopened by name has no such guarantee.
	own_function_layout bool
	// End of the ordinary function records in the current cache mapping.
	function_records_end int
	dropped             map[int]bool
	// Every function that can be stored is (code_cache_completion.v).
	complete            bool
	complete_written    bool
	synthesized_offsets map[int]int
	module_body_start   u32
	summary             ?&ModuleSummary
	// Encoded by this process and not written yet: one malloc buffer.
	pending             &u8 = unsafe { nil }
	pending_len         int
	pending_cap         int
	top_level_pending   CodeSpan
	function_pending    map[int]CodeSpan
	synthesized_pending map[int]CodeSpan
	// A write failed; this process stores nothing more from the source.
	failed bool
	// Class field initializers and static blocks -> their index among the
	// source's synthesized records. An initializer whose code embeds its
	// field's name (an anonymous function) is stored with that name and
	// reused only for the same name.
	synthesized_index map[voidptr]int
	synthesized_names map[int]Utf16String
}

// Main thread only: sources are registered, decoded and written there.
__global code_cache_registry map[voidptr]&CodeCacheSource

// Bytes in each cache directory, counted at this process's first write.
__global code_cache_directory_bytes map[string]i64

fn code_cache_entry(parsed &ParsedSource) ?&CodeCacheSource {
	if parsed == unsafe { nil } { return none }
	return code_cache_registry[voidptr(parsed)] or { return none }
}

fn (source &CodeCacheSource) function_index(parsed &ParsedSource, data &JsFunctionData) ?int {
	index := int(data.table_index)
	if index < 0 || index >= parsed.function_table.entries.len { return none }
	record := parsed.function_table.entries[index] or { return none }
	if voidptr(record) != voidptr(data) { return none }
	return index
}

// Settings that change what the compiler emits. Directories and diagnostics
// do not, and later visits of a profile can name another cache directory.
fn code_cache_settings_identity() string {
	mut settings := []string{}
	for name, value in os.environ() {
		if !name.starts_with('VOX_LIBJS_') { continue }
		// The native tier works from bytecode; paths, caches and reports name
		// files or switch outputs, not what the compiler emits.
		// These controls change implementation paths without changing output.
		if name in ['VOX_LIBJS_STACK_ARGUMENT_SNAPSHOTS', 'VOX_LIBJS_HINTED_ACCESSOR_DISPATCH',
			'VOX_LIBJS_REUSE_SHAPE_APPEND', 'VOX_LIBJS_SINGLE_CALL_ARGUMENT_SLOT',
			'VOX_LIBJS_REUSE_TWO_SHAPE_APPENDS',
			'VOX_LIBJS_DIRECT_TWO_CALL_ARGUMENTS',
			'VOX_LIBJS_BORROW_PACKED_APPLY_ARGUMENTS',
			'VOX_LIBJS_MAP_STACK_ARGUMENTS',
			'VOX_LIBJS_DIRECT_BODY_FRAME_RELEASE',
			'VOX_LIBJS_INLINE_SHORT_FRAME_CLEARS',
			'VOX_LIBJS_DIRECT_VIRTUAL_LENGTH_READS',
			'VOX_LIBJS_BULK_INITIALIZED_FRAME_COPY',
			'VOX_LIBJS_INLINE_INTERPRETED_BINDING_HINTS', 'VOX_LIBJS_FILTER_BYTECODE_COMPLETION_CHECKS',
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
			'VOX_LIBJS_DIRECT_SYNC_ITERATOR_DISPATCH',
			'VOX_LIBJS_DIRECT_FUNCTION_BODY_ENTRY',
			'VOX_LIBJS_FUSE_FUNCTION_BODY_BINDINGS',
			'VOX_LIBJS_DIRECT_NATIVE_PROPERTY_WRITES',
			'VOX_LIBJS_DIRECT_THIS_DISPATCH',
			'VOX_LIBJS_DIRECT_IN_DISPATCH',
			'VOX_LIBJS_FUSE_SHORT_ASCII_FLY_SCAN',
			'VOX_LIBJS_NATIVE_OBJECT_TYPEOF',
			'VOX_LIBJS_SHARED_NATIVE_CACHE_ABI',
			'VOX_LIBJS_REUSE_PROMISE_PROPERTY_READS',
			'VOX_LIBJS_DIRECT_PRIMITIVE_AWAIT',
			'VOX_LIBJS_DIRECT_PROMISE_SPECIES_READS',
			'VOX_LIBJS_DEFER_PROMISE_RESOLUTION_STATE',
			'VOX_LIBJS_PACK_PROMISE_RECORDS',
			'VOX_LIBJS_DIRECT_LITERAL_ALLOCATIONS',
			'VOX_LIBJS_DIRECT_LITERAL_DEFINITIONS',
			'VOX_LIBJS_DIRECT_CALL_CONTEXT_PUSH',
			'VOX_LIBJS_SPECIALIZE_ORDINARY_FUNCTION_CALLS',
			'VOX_LIBJS_SPECIALIZE_ORDINARY_INTERFACE_CALLS',
			'VOX_LIBJS_DIRECT_EXECUTABLE_ENTRY',
			'VOX_LIBJS_NATIVE_SLOW_HANDLER_TABLE',
			'VOX_LIBJS_DIRECT_ADDITION_DISPATCH',
			'VOX_LIBJS_DIRECT_COMPILER_STACK_CHECK',
			'VOX_LIBJS_INLINE_INTERPRETED_SHAPED_READS',
			'VOX_LIBJS_DIRECT_SIMPLE_BYTECODE_DECLARATIONS',
			'VOX_LIBJS_DIRECT_STRICT_VALUE_EQUALITY',
			'VOX_LIBJS_INLINE_LOOSE_EQUALITY',
			'VOX_LIBJS_COMPACT_DENSE_PARAMETER_PLANS',
			'VOX_LIBJS_SKIP_EMPTY_PARAMETER_INITIALIZATION',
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
			'VOX_LIBJS_VALIDATE_ENCODED_OPERAND_LIMITS',
			'VOX_LIBJS_VALIDATE_PACKED_OPCODE_FACTS',
			'VOX_LIBJS_COMPACT_CALL_DISPATCH',
			'VOX_LIBJS_REUSE_CALL_ENVIRONMENT_RECYCLE_DECISION',
			'VOX_LIBJS_BORROW_BOUND_CALL_ARGUMENTS',
			'VOX_LIBJS_MATCH_LIVE_VALIDATION_SHAPE', 'VOX_LIBJS_DIRECT_NATIVE_INVOCATION',
			'VOX_LIBJS_SPECIALIZE_LIMITED_RUNNER',
			'VOX_LIBJS_SOURCE_TEXT_BYTE_SCAN', 'VOX_LIBJS_UTF16_LOOKUP_ARRAY_WALK',
			'VOX_LIBJS_PARSER_NAME_ARRAY_WALK', 'VOX_LIBJS_KEYWORDS_BY_INITIAL',
			'VOX_LIBJS_NAIVE_STRING_SEARCH',
			'VOX_LIBJS_RETAIN_JSON_PARSE_ALLOCATIONS',
			'VOX_LIBJS_FUNCTION_PROFILE',
			'VOX_LIBJS_LEGACY_NAMED_FULL_ORDER',
			'VOX_LIBJS_MAP_EMPTY_ARGUMENTS',
			'VOX_LIBJS_GENERIC_DESCRIPTOR_OBJECTS',
			'VOX_LIBJS_CLOSURE_DEFAULT_SORT_COMPARE',
			'VOX_LIBJS_GENERIC_LEGACY_INDEXED_READS',
			'VOX_LIBJS_KEEP_GLOBAL_HINT_LOOKUP_KEYS',
			'VOX_LIBJS_GLOBAL_READ_SITES',
			'VOX_LIBJS_DIRECT_PROPERTY_NAME_ITERATION',
			'VOX_LIBJS_NATIVE_ENTRY_MEMO',
			'VOX_LIBJS_DIRECT_NATIVE_BODY_ENTRY',
			'VOX_LIBJS_LEAN_BINDING_READS',
			'VOX_LIBJS_INLINE_FIRST_SCOPE_IDENTIFIER',
			'VOX_LIBJS_LEAF_SINGLE_UNIT_BINDING_SCAN',
			'VOX_LIBJS_DIRECT_INTERPRETED_MOVES',
			'VOX_LIBJS_FILTER_SHAPED_STRING_LOOKUPS',
			'VOX_LIBJS_SHAPED_HINT_ACCESSOR_METADATA',
			'VOX_LIBJS_CODE_CACHE_PACK_EXECUTABLE_FIELDS',
			'VOX_LIBJS_CODE_CACHE_REUSE_LOADED_FUNCTION_RECORDS',
			'VOX_LIBJS_NATIVE_ADAPTIVE_ENTRY_CACHE',
			'VOX_LIBJS_USE_COMPLETE_FUNCTION_HOIST_PLAN',
			'VOX_LIBJS_PACK_RELEASED_IDENTIFIERS',
			'VOX_LIBJS_NATIVE_CACHE_EAGER_AT_SCRIPT_BOUNDARY',
			'VOX_LIBJS_REUSE_FORM_NAMED_CONTROL_ASSOCIATIONS',
			'VOX_LIBJS_INTERPRETED_SHAPED_PROPERTY_WRITES', 'VOX_LIBJS_FAST_CALL_ARGUMENT_ACCESS',
			'VOX_LIBJS_DIRECT_STRING_ADD', 'VOX_LIBJS_DIRECT_THIS_BINDING',
			'VOX_LIBJS_DIRECT_CALL_THIS_INITIALIZATION',
			'VOX_LIBJS_FAST_LITERAL_DATA_DEFINITIONS',
			'VOX_LIBJS_DIRECT_ITERATOR_VALUE_STEPS',
			'VOX_LIBJS_PACKED_ARRAY_ITERATOR_WITHOUT_FRAME',
			'VOX_LIBJS_SHORT_UTF16_COMPARE',
			'VOX_LIBJS_SCAN_CALL_ARGUMENT_SUFFIXES',
			'VOX_LIBJS_COPY_ASSIGNMENT_NODES',
			'VOX_LIBJS_DEFER_KEYED_COLLECTION_INDEX',
			'VOX_LIBJS_COMPACT_KEYED_COLLECTION_INDEX',
			'VOX_LIBJS_COMPACT_BYTECODE_BINDING_REFERENCES',
			'VOX_LIBJS_GENERIC_ARRAY_PUSH',
			'VOX_LIBJS_GENERIC_ARRAY_INCLUDES']
			|| name.starts_with('VOX_LIBJS_NATIVE_')
			|| ['DIAGNOSTIC', 'PATH', 'DIR', 'AUDIT', 'CACHE',
			'COMPILER', 'REPORT', 'LOG'].any(name.contains(it)) {
			continue
		}
		settings << '${name}=${value}'
	}
	settings.sort()
	return settings.join('\n')
}

// Cached code is valid only for the executable that compiled it. Its path,
// size, modification time and inode identify a build without reading it.
fn code_cache_abi() !string {
	executable := native_cache_executable()!
	info := os.stat(executable)!
	return sha256.hexhash('${code_cache_magic}:${executable}:${info.size}:${info.mtime}:${info.inode}:${code_cache_settings_identity()}')
}

// Enables the cache in `directory`, which is created on the first write.
pub fn (mut vm VM) enable_code_cache(directory string) ! {
	if code_cache_disabled || directory == '' { return }
	vm.code_cache_abi = code_cache_abi()!
	vm.code_cache_directory = directory
}

pub fn (vm &VM) code_cache_enabled() bool {
	return vm.code_cache_directory != ''
}

// Hashes a view of the text: sha256.hexhash() copies its input, and arenas
// keep copies of whole sources.
fn code_cache_source_digest(source string) string {
	mut scratch := platform.begin_thread_scratch('LibJS code cache digest')
	digest := native_cache_digest_bytes(unsafe { source.str.vbytes(source.len) })
	scratch.suspend()
	result := digest.clone()
	scratch.finish()
	return result
}

fn code_cache_key(abi string, source string, kind SourceType, depth u32) string {
	return code_cache_digest_key(abi, code_cache_source_digest(source), kind, depth)
}

fn code_cache_digest_key(abi string, digest string, kind SourceType, depth u32) string {
	return sha256.hexhash('${abi}:${int(kind)}:${depth}:${digest}')
}

fn (vm &VM) code_cache_path(key string) string {
	return os.join_path(vm.code_cache_directory, key[..2], key + '.jscc')
}

// Whether a cache file exists for this text; a background parse can skip it.
pub fn (vm &VM) has_code_cache(source string, kind SourceType, options ParseOptions) bool {
	if !vm.code_cache_enabled() || keep_parse_syntax || source.len < syntax_arena_minimum_bytes { return false }
	return os.is_file(vm.code_cache_path(code_cache_key(vm.code_cache_abi, source, kind, options.max_recursion_depth)))
}

// Whether `parsed` came from a cache file rather than from parsing.
pub fn (parsed &ParsedSource) is_from_code_cache() bool {
	source := code_cache_entry(parsed) or { return false }
	return source.from_file
}

// A table's entry, 0 if there is none; decoding checked the table's extent.
fn code_table_entry(bytes []u8, table int, index int) int {
	position := table + 4 * index
	if position < 0 || position + 4 > bytes.len { return 0 }
	return int(unsafe { *(&u32(voidptr(&u8(bytes.data) + position))) })
}

fn (source &CodeCacheSource) function_offset(index int) int {
	if source.code_table < 0 || index in source.dropped { return -1 }
	offset := code_table_entry(source.bytes, source.code_table, index)
	return if offset == 0 { -1 } else { offset }
}

fn (source &CodeCacheSource) has_function(index int) bool {
	return source.function_offset(index) >= 0 || index in source.function_pending
}

// The current visit can already have produced every recorded body. A cache
// revisit can also have function records that have not been materialized.
fn (source &CodeCacheSource) has_all_bytecode() bool {
	table := source.parsed.function_table
	for index, record in table.entries {
		if record == none
			&& (table.stored == unsafe { nil } || table.stored.offset(index) == 0) {
			continue
		}
		if !source.has_function(index) { return false }
	}
	for index in 0 .. source.parsed.synthesized_records.len {
		if index !in source.synthesized_offsets && index !in source.synthesized_pending {
			return false
		}
	}
	return true
}

// Encoded code this process has not written yet.
fn (source &CodeCacheSource) pending_bytes() int {
	return source.pending_len
}

fn (source &CodeCacheSource) is_dirty() bool {
	return source.pending_len > 0
}

fn (mut source CodeCacheSource) drop_pending() {
	unsafe { C.free(source.pending) }
	source.pending = unsafe { nil }
	source.pending_len = 0
	source.pending_cap = 0
	source.top_level_pending = CodeSpan{}
	source.function_pending.clear()
	source.synthesized_pending.clear()
}

const code_cache_copy_pending = os.getenv('VOX_LIBJS_CODE_CACHE_COPY_PENDING') == '1'
const code_cache_lazy_entry_scratch = os.getenv('VOX_LIBJS_CODE_CACHE_LAZY_ENTRY_SCRATCH') != '0'

// Encode directly into the unused end of the pending buffer when it fits.
// The cache owns that allocation. If the writer outgrows its borrowed view,
// the V array moves to scratch and we copy the completed record back.
fn (mut source CodeCacheSource) encode_pending(executable &Executable, share_operand_slots bool) ?CodeSpan {
	stage := processmetrics.begin_thread_instruction_substage('libjs_bytecode_cache_encode')
	defer { stage.finish() }
	synthesized := source.synthesized_records()
	offset := if code_cache_copy_pending {
		source.pending_len
	} else {
		(source.pending_len + 7) & ~7
	}
	borrow := if !code_cache_copy_pending && offset < source.pending_cap {
		unsafe { source.pending + offset }
	} else {
		unsafe { &u8(nil) }
	}
	mut w := CodeWriter{share_operand_slots: share_operand_slots, lazy_entry_scratch: true}
	defer { w.entry_scratch.finish() }
	if !code_cache_lazy_entry_scratch || borrow == unsafe { nil } {
		w.start_entry_scratch()
	}
	if borrow != unsafe { nil } {
		w.bytes = array{
			data: borrow
			cap: source.pending_cap - offset
			element_size: 1
			flags: .nofree
		}
	}
	w.sized_executable(executable, synthesized) or {
		if report_syntax_release { eprintln('LibJS code cache: not stored: ${err.msg()}') }
		return none
	}
	needed := offset + w.bytes.len
	needs_copy := w.bytes.data != voidptr(borrow)
	if needed > source.pending_cap {
		capacity := if needed > 2 * source.pending_cap { needed + 4096 } else { 2 * source.pending_cap }
		grown := unsafe { &u8(C.realloc(source.pending, uint(capacity))) }
		if grown == unsafe { nil } { return none }
		source.pending = grown
		source.pending_cap = capacity
	}
	span := CodeSpan{offset, w.bytes.len}
	if code_cache_group_pending_spans && source.code_table < 0 && offset > source.pending_len {
		// A first publication can copy adjacent pending records together.
		// Their intervening bytes must match the file writer's alignment.
		unsafe { vmemset(source.pending + source.pending_len, 0, offset - source.pending_len) }
	}
	if needs_copy {
		unsafe { C.memcpy(source.pending + offset, w.bytes.data, span.len) }
	}
	source.pending_len = needed
	if report_syntax_release && w.lazy_entry_scratch {
		eprintln('LibJS code cache: encoded directly without entry scratch')
	}
	return span
}

// The compiled top level of a module or script, and for a module its first
// body instruction and summary; registers the source for writing.
fn (mut vm VM) note_code_cache_top_level(parsed &ParsedSource, executable &Executable, body_start u32, summary ?&ModuleSummary) {
	if !vm.code_cache_enabled() || parsed == unsafe { nil } { return }
	if parsed.syntax_type == .script && executable.starting_line != 1 { return }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut source := code_cache_entry(parsed) or {
		if !parsed.syntax_attached { return }
		digest := code_cache_source_digest(parsed.source_text)
		created := &CodeCacheSource{
			parsed: parsed
			key: code_cache_digest_key(vm.code_cache_abi, digest, parsed.syntax_type, parsed.syntax_recursion_depth)
			text_digest: digest
		}
		code_cache_registry[voidptr(parsed)] = created
		created
	}
	if source.summary == none { source.summary = summary }
	if source.failed || source.top_level_offset >= 0 || source.top_level_pending.len > 0 { return }
	source.top_level_pending = source.encode_pending(executable, false) or { return }
	source.module_body_start = body_start
}

fn (mut source CodeCacheSource) synthesized_records() map[voidptr]int {
	records := source.parsed.synthesized_records
	if source.synthesized_index.len < records.len {
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		for index in source.synthesized_index.len .. records.len {
			source.synthesized_index[voidptr(records[index])] = index
		}
	}
	return source.synthesized_index
}

// A class field initializer or static block: a record the class compiler
// synthesized, outside the function table.
fn (function &ECMAScriptFunction) is_class_element() bool {
	parsed := function.parsed_source() or { return false }
	mut source := code_cache_entry(parsed) or { return false }
	return voidptr(function.data) in source.synthesized_records()
}

// `field_name` is the field whose name the initializer's code embeds.
fn (mut vm VM) note_code_cache_function(parsed &ParsedSource, data &JsFunctionData, executable &Executable, field_name ?Utf16String, live_body bool) {
	mut source := code_cache_entry(parsed) or { return }
	if source.failed { return }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	// Template-only compilation avoids allocating an execution table for an
	// uncalled function. The interpreter can only use slots for compact frames.
	share_slots := live_body && code_cache_share_operand_slots && inline_interpreter_dispatch
		&& u64(executable.registers_and_locals_count) + u64(executable.constants.len) <= compact_operand_slot_count
	// A stored entry stays: an initializer stored for one field name must not
	// be replaced by another name's code.
	if index := source.function_index(parsed, data) {
		if source.has_function(index) { return }
		span := source.encode_pending(executable, share_slots) or { return }
		source.function_pending[index] = span
	} else {
		index := source.synthesized_records()[voidptr(data)] or { return }
		if index in source.synthesized_offsets || index in source.synthesized_pending { return }
		span := source.encode_pending(executable, share_slots) or { return }
		source.synthesized_pending[index] = span
		if name := field_name { source.synthesized_names[index] = name.clone() } else { source.synthesized_names.delete(index) }
	}
	if share_slots {
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.shared_code_cache_operand_rows += u64(executable.instructions.len) }
		}
	}
}

fn (source &CodeCacheSource) stored_count() int {
	mut functions := source.function_pending.len
	for index in 0 .. source.parsed.function_table.entries.len {
		if source.function_offset(index) >= 0 { functions++ }
	}
	return functions + source.synthesized_offsets.len + source.synthesized_pending.len
}

// A clean file mapping costs no footprint, and the system can drop its pages.
// The mapping stays for the process: a rewrite renames a new file over the
// path and eviction unlinks it, and both leave the mapping intact.
fn map_code_cache_file(path string) ![]u8 {
	if mapping := os.mmap_open(path, .read_only) { return unsafe { mapping.bytes() } }
	return os.read_bytes(path)!
}

// After `parsed` released its syntax its records are in released form.
// Writes when this process compiled code the file lacks, then uses the file.
fn (mut vm VM) write_code_cache(parsed &ParsedSource) {
	if !vm.code_cache_enabled() { return }
	mut source := code_cache_entry(parsed) or { return }
	if source.failed || (!source.is_dirty() && !(source.complete && !source.complete_written)) || (source.top_level_offset < 0 && source.top_level_pending.len == 0) { return }
	// A helper completed the file meanwhile; this process knows less.
	if !source.complete && code_cache_file_is_complete(vm.code_cache_path(source.key)) {
		source.failed = true
		source.drop_pending()
		return
	}
	if !source.complete && code_cache_covered_write && source.has_all_bytecode() {
		source.complete = true
	}
	source.write(vm.code_cache_directory, vm.code_cache_path(source.key)) or {
		if report_syntax_release { eprintln('LibJS code cache: not written: ${err.msg()}') }
		source.failed = true
		source.drop_pending()
		return
	}
	vm.note_incomplete_code_cache(source)
}

fn (mut vm VM) note_incomplete_code_cache(source &CodeCacheSource) {
	if source.complete || source.failed { return }
	for known in vm.code_cache_incomplete { if voidptr(known) == voidptr(source) { return } }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	vm.code_cache_incomplete << unsafe { &CodeCacheSource(source) }
}

fn code_cache_file_is_complete(path string) bool {
	mut file := os.open(path) or { return false }
	defer { file.close() }
	mut head := []u8{len: 256}
	count := file.read(mut head) or { return false }
	mut r := CodeReader{bytes: unsafe { head[..count] }}
	return read_code_cache_completeness(mut r) or { false }
}

fn read_code_cache_completeness(mut r CodeReader) !bool {
	read_code_cache_prefix(mut r)!
	digest_size := r.count(1)!
	r.offset += digest_size
	r.u32()!
	for _ in 0 .. 3 { r.bool()! }
	return r.bool()!
}

fn (mut source CodeCacheSource) write(directory string, path string) ! {
	stage := processmetrics.begin_thread_instruction_substage('libjs_bytecode_cache_write')
	defer { stage.finish() }
	mut scratch := platform.begin_thread_scratch('LibJS code cache record')
	defer { scratch.finish() }
	source.write_in_workspace(directory, path) or {
		scratch.suspend()
		return error(err.msg().clone())
	}
}

fn (mut source CodeCacheSource) write_in_workspace(directory string, path string) ! {
	publish_mapped := $if macos || linux { code_cache_publish_mapped } $else { false }
	encoded := encode_code_cache_file(source, publish_mapped && code_cache_gather_payload)!
	mut mapped := []u8{}
	mut replaced := i64(0)
	if publish_mapped {
		mapped, replaced = publish_encoded_code_cache(path, encoded)!
	} else {
		os.mkdir_all(os.dir(path))!
		temporary := path + '.${os.getpid()}.tmp'
		os.write_file_array(temporary, encoded.bytes)!
		replaced = if info := os.stat(path) { i64(info.size) } else { i64(0) }
		os.rename(temporary, path) or {
			os.rm(temporary) or {}
			return err
		}
	}
	if report_syntax_release {
		eprintln('LibJS code cache: wrote ${encoded.size} B with ${source.stored_count()} functions for ${source.parsed.source_text.len} B of source')
		if encoded.spans.len > 0 {
			eprintln('LibJS code cache: published ${encoded.size - encoded.bytes.len} borrowed payload bytes')
		}
	}
	{
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		if mapped.len == 0 {
			mapped = if publish_mapped { encoded.materialize() } else { map_code_cache_file(path)! }
		}
		if mapped.len != encoded.size { return error('a written file changed') }
		source.bytes = mapped
		source.top_level_offset = encoded.top_level
		source.code_table = encoded.code_table
		source.own_function_layout = publish_mapped
		// Direct publication maps our own file. The reopen path still needs
		// its header check in case another writer replaced the path.
		prefix_size := 4 + code_cache_magic.len + 16
		source.function_records_end = if publish_mapped || unsafe {
			vmemcmp(mapped.data, encoded.bytes.data, prefix_size) == 0
		} { encoded.function_records_end } else { 0 }
		source.units_offset = encoded.units_offset
		source.units_count = encoded.units_count
		source.units_hash = encoded.units_hash
		source.dropped.clear()
		for index, offset in encoded.synthesized { source.synthesized_offsets[index] = offset }
		source.drop_pending()
		source.complete_written = source.complete
		account_code_cache_write(directory, i64(encoded.size) - replaced)
	}
}

fn code_cache_limit_bytes() i64 {
	value := os.getenv('VOX_LIBJS_CODE_CACHE_LIMIT_MB')
	megabytes := if value.len > 0 && value.i64() > 0 { value.i64() } else { i64(code_cache_default_limit_mb) }
	return megabytes << 20
}

fn account_code_cache_write(directory string, added i64) {
	limit := code_cache_limit_bytes()
	if known := code_cache_directory_bytes[directory] {
		code_cache_directory_bytes[directory] = known + added
		if known + added <= limit { return }
	}
	mut scratch := platform.begin_thread_scratch('LibJS code cache files')
	total := prune_code_cache(directory, limit)
	scratch.finish()
	code_cache_directory_bytes[directory] = total
}

fn prune_code_cache(directory string, limit i64) i64 {
	return platform.prune_cache_files(directory, '.jscc', 64, limit)
}

fn (mut w CodeWriter) module_request(request ModuleRequest) {
	w.units(request.module_specifier)
	w.u32(u32(request.attributes.len))
	for attribute in request.attributes {
		w.units(attribute.key)
		w.units(attribute.value)
	}
}

fn (mut r CodeReader) module_request() !ModuleRequest {
	specifier := r.units()!
	mut attributes := []ImportAttribute{cap: r.count(8)!}
	for _ in 0 .. attributes.cap { attributes << ImportAttribute{key: r.units()!, value: r.units()!} }
	return ModuleRequest{module_specifier: specifier, attributes: attributes}
}

fn (mut w CodeWriter) optional_name(name ?Utf16String) {
	if value := name {
		w.bool(true)
		w.units(value)
	} else {
		w.bool(false)
	}
}

fn (mut w CodeWriter) module_summary(summary &ModuleSummary) {
	w.u32(u32(summary.statements.len))
	for statement in summary.statements {
		w.bool(statement.is_import)
		if request := statement.module_request {
			w.bool(true)
			w.module_request(request)
		} else {
			w.bool(false)
		}
		w.u32(u32(statement.imports.len))
		for entry in statement.imports {
			w.optional_name(entry.import_name)
			w.units(entry.local_name)
		}
		w.u32(u32(statement.exports.len))
		for entry in statement.exports {
			w.u8(u8(int(entry.kind)))
			w.optional_name(entry.export_name)
			w.optional_name(entry.local_or_import_name)
		}
	}
}

fn (mut r CodeReader) module_summary() !&ModuleSummary {
	mut statements := []ModuleStatementSummary{cap: r.count(10)!}
	for _ in 0 .. statements.cap {
		is_import := r.bool()!
		request := if r.bool()! { ?ModuleRequest(r.module_request()!) } else { ?ModuleRequest(none) }
		mut imports := []ImportEntry{cap: r.count(5)!}
		for _ in 0 .. imports.cap {
			import_name := if r.bool()! { ?Utf16String(r.units()!) } else { ?Utf16String(none) }
			imports << ImportEntry{import_name: import_name, local_name: r.units()!}
		}
		mut exports := []ExportEntry{cap: r.count(3)!}
		for _ in 0 .. exports.cap {
			kind := r.u8()!
			if kind > u8(int(ExportEntryKind.empty_named_export)) { return error('invalid LibJS code cache export') }
			export_name := if r.bool()! { ?Utf16String(r.units()!) } else { ?Utf16String(none) }
			local_name := if r.bool()! { ?Utf16String(r.units()!) } else { ?Utf16String(none) }
			exports << ExportEntry{kind: unsafe { ExportEntryKind(int(kind)) }, export_name: export_name,
				local_or_import_name: local_name}
		}
		statements << ModuleStatementSummary{
			is_import: is_import
			module_request: request
			imports: imports
			exports: exports
			export_positions: module_export_positions(exports)
		}
	}
	return new_module_summary(statements)
}

// Executables carry a length prefix so a loaded file is indexed without
// decoding them.
fn (mut w CodeWriter) sized_executable(executable &Executable, synthesized map[voidptr]int) ! {
	original_length := w.bytes.len
	w.align_to(8)
	header := w.bytes.len
	if code_cache_pack_executable_fields && !code_cache_generic_scalar_writer {
		zeros := [code_cache_executable_header_size]u8{}
		w.append_fixed(&zeros[0], zeros.len)
	} else {
		w.u32(0)
		w.u32(0)
		w.u64(0)
	}
	// The header's 16 bytes keep what follows aligned like the entry itself.
	start := w.bytes.len
	w.executable(executable, synthesized) or {
		w.bytes.trim(original_length)
		return err
	}
	length := w.bytes.len - start
	digest := code_cache_checksum(unsafe { &u8(w.bytes.data) + start }, u64(length))
	$if little_endian {
		if code_cache_pack_executable_fields && !code_cache_generic_scalar_writer && !code_cache_legacy_file_writer {
			fields := [u32(length), 0, u32(digest), u32(digest >> 32)]!
			unsafe { C.memcpy(&u8(w.bytes.data) + header, &fields[0], sizeof(fields)) }
			return
		}
	}
	w.put_u32(header, u32(length))
	w.put_u32(header + 8, u32(digest))
	w.put_u32(header + 12, u32(digest >> 32))
}

// Copies an entry from the file, or from what this process encoded.
fn (mut w CodeWriter) stored_or_pending(source &CodeCacheSource, offset int, pending CodeSpan) ! {
	if offset >= 0 {
		if !code_cache_legacy_file_writer {
			end := stored_executable_end(source.bytes, offset)!
			w.append_span(unsafe { &u8(source.bytes.data) + offset }, end - offset)
			return
		}
		mut r := CodeReader{bytes: source.bytes, offset: offset}
		length := r.count(1)!
		r.u32()!
		r.u64()!
		r.need(length)!
		w.bytes << source.bytes[offset..r.offset + length]
		return
	}
	if pending.len == 0 { return error('LibJS code cache: missing executable') }
	w.append_span(unsafe { source.pending + pending.offset }, pending.len)
}

struct EncodedCodeCache {
mut:
	bytes       []u8
	size        int
	spans       []CodeCachePayloadSpan
	top_level   int
	code_table  int
	function_records_end int
	units_offset int
	units_count  int
	units_hash   u64
	synthesized map[int]int
}

// Layout: magic, total length, head length, head hash; then the head: the
// source's identity, the record and code offset tables, the records, the
// module summary and the class elements; then the executables. The head is
// checked as a whole when the file loads, because records are created from it
// later, where nothing can fail. Every executable carries its own hash.
fn read_code_cache_prefix(mut r CodeReader) !(int, u64, int) {
	fields_offset := 4 + code_cache_magic.len
	prefix_size := fields_offset + 16
	r.need(prefix_size)!
	bytes := unsafe { &u8(r.bytes.data) + r.offset }
	if code_cache_read_u32_le(bytes) != u32(code_cache_magic.len)
		|| unsafe { vmemcmp(bytes + 4, code_cache_magic.str, code_cache_magic.len) } != 0 {
		return error('format')
	}
	sizes := code_cache_read_u64_le(unsafe { bytes + fields_offset })
	expected := code_cache_read_u64_le(unsafe { bytes + fields_offset + 8 })
	r.offset += prefix_size
	return int(sizes >> 32), expected, int(u32(sizes))
}

fn (mut w CodeWriter) put_u32(offset int, value u32) {
	$if little_endian {
		if !code_cache_legacy_file_writer && offset >= 0 && offset <= w.bytes.len - 4 {
			// Callers patch a field already reserved in the output record.
			unsafe { C.memcpy(&u8(w.bytes.data) + offset, &value, sizeof(value)) }
			return
		}
	}
	for index in 0 .. 4 { w.bytes[offset + index] = u8(value >> (8 * index)) }
}

fn (mut w CodeWriter) reserve_table(count int) int {
	w.align_to(4)
	start := w.bytes.len
	if code_cache_legacy_file_writer {
		for _ in 0 .. count { w.u32(0) }
	} else if count > 0 {
		size := count * 4
		unsafe {
			w.bytes.grow_len(size)
			vmemset(&u8(w.bytes.data) + start, 0, size)
		}
	}
	return start
}

fn encode_code_cache(source &CodeCacheSource) !EncodedCodeCache {
	return encode_code_cache_file(source, false)
}

fn encode_code_cache_file(source &CodeCacheSource, gather_payload bool) !EncodedCodeCache {
	mut result := EncodedCodeCache{}
	parsed := source.parsed
	count := parsed.function_table.entries.len
	gather := gather_payload && !code_cache_legacy_file_writer
		&& parsed.source_text.len + source.pending_len + source.bytes.len >= code_cache_minimum_gather_size
	mut w := CodeCacheFileWriter{gather_payload: gather}
	if gather {
		w.bytes.ensure_cap(4096 + count * 8)
	} else if !code_cache_legacy_file_writer {
		// Reserve the known data before emitting headers. In the common
		// first write the text and pending code account for most of the file.
		mut base := parsed.source_text.len
		if code_cache_compact_rewrite && source.dropped.len == 0 && source.bytes.len > base
			&& source.bytes.len <= 0x7fffffff - source.pending_len {
			// A growing file also carries its stored records and metadata.
			base = source.bytes.len
			if report_syntax_release {
				eprintln('LibJS code cache: reserved ${base + source.pending_len} B for rewrite')
			}
		}
		w.bytes.ensure_cap(base + source.pending_len)
	}
	w.string(code_cache_magic)
	prefix := w.bytes.len
	w.u32(0)
	w.u32(0)
	w.u64(0)
	start := w.bytes.len
	text_digest := if code_cache_legacy_file_writer || source.text_digest == '' {
		code_cache_source_digest(parsed.source_text)
	} else { source.text_digest }
	w.string(text_digest)
	w.u32(u32(parsed.source_text.len))
	w.bool(parsed.syntax_type == .module)
	w.bool(parsed.is_strict_mode)
	w.bool(parsed.has_top_level_await)
	w.bool(source.complete)
	w.u32(u32(count))
	record_table := w.reserve_table(count)
	result.code_table = w.reserve_table(count)
	w.write_function_records(source, record_table, result.code_table)!
	result.function_records_end = w.bytes.len
	w.u32(u32(parsed.synthesized_records.len))
	for record in parsed.synthesized_records { w.function_record(record)! }
	if parsed.syntax_type == .module {
		summary := source.summary or { return error('LibJS code cache: module without a summary') }
		w.module_summary(summary)
	}
	w.u32(source.module_body_start)
	top_level_position := w.bytes.len
	w.u32(0)
	text_position := w.bytes.len
	w.u32(0)
	// The mapping is retained and its source text and unit hash were checked
	// when it loaded. A rewrite can copy those units directly into the new file.
	use_mapped_units := !source_text_byte_scan && source.bytes.len > 0
	units := if use_mapped_units {
		source.mapped_source_units().as_slice()
	} else if source_text_is_ascii(parsed.source_text) {
		[]u16{}
	} else {
		utf16_string(parsed.source_text).as_slice()
	}
	result.units_hash = if use_mapped_units { source.units_hash } else {
		code_cache_checksum(&u8(units.data), u64(units.len) * 2)
	}
	units_position := w.bytes.len
	w.u32(0)
	w.u32(u32(units.len))
	w.u64(result.units_hash)
	mut class_elements := source.synthesized_offsets.keys()
	class_elements << source.synthesized_pending.keys()
	class_elements.sort()
	mut element_positions := []int{cap: class_elements.len}
	w.u32(u32(class_elements.len))
	for index in class_elements {
		w.u32(u32(index))
		if name := source.synthesized_names[index] {
			w.bool(true)
			w.units(name)
		} else {
			w.bool(false)
		}
		element_positions << w.bytes.len
		w.u32(0)
	}
	head := w.bytes.len
	if code_cache_reserve_initial_payload && !code_cache_legacy_file_writer && !gather
		&& source.bytes.len == 0 && parsed.source_text.len + source.pending_len >= 64 * 1024 {
		// The first estimate omitted the header and UTF-16 copy. Grow
		// before appending the large payload so only the header moves.
		// Reordering pending records can add up to seven padding bytes
		// per executable, even when the pending buffer already has padding.
		executables := 1 + source.function_pending.len + source.synthesized_pending.len
		needed := i64(head) + parsed.source_text.len + 2 + i64(units.len) * 2
			+ source.pending_len + i64(executables) * 7
		if needed <= 0x7fffffff {
			w.bytes.ensure_cap(int(needed))
		}
	}
	w.put_u32(text_position, u32(w.file_position()))
	w.append_payload(parsed.source_text.str, parsed.source_text.len)
	w.u8(0)
	if units.len > 0 {
		w.align_payload(2)
		result.units_offset = w.file_position()
		result.units_count = units.len
		w.put_u32(units_position, u32(result.units_offset))
		w.append_payload(unsafe { &u8(units.data) }, units.len * 2)
	}
	result.top_level = w.place(source, source.top_level_offset, source.top_level_pending, top_level_position)!
	w.write_function_executables(source, result.code_table, count)!
	for position, index in class_elements {
		result.synthesized[index] = w.place(source, source.synthesized_offsets[index] or { -1 },
			source.synthesized_pending[index] or { CodeSpan{} }, element_positions[position])!
	}
	result.size = w.file_position()
	if u64(result.size) > 0x7fffffff { return error('LibJS code cache: too large') }
	w.put_u32(prefix, u32(result.size))
	w.put_u32(prefix + 4, u32(head))
	// Last: the tables in the head hold every position by now.
	digest := code_cache_checksum(unsafe { &u8(w.bytes.data) + start }, u64(head - start))
	w.put_u32(prefix + 8, u32(digest))
	w.put_u32(prefix + 12, u32(digest >> 32))
	result.bytes = w.bytes
	result.spans = w.payload_spans
	return result
}

fn (mut w CodeCacheFileWriter) write_function_executables(source &CodeCacheSource, table int, count int) ! {
	if !code_cache_compact_rewrite || code_cache_legacy_file_writer {
		for index in 0 .. count {
			if !source.has_function(index) { continue }
			w.place(source, source.function_offset(index), source.function_pending[index] or { CodeSpan{} }, table + 4 * index)!
		}
		return
	}
	if code_cache_copy_function_spans && source.own_function_layout && source.dropped.len == 0 {
		return w.write_function_spans(source, table, count)
	}
	if code_cache_group_pending_spans && !code_cache_copy_pending && source.code_table < 0 {
		w.write_pending_function_spans(source, table, count)
		return
	}
	for index in 0 .. count {
		// A stored body is authoritative until its offset is dropped. Only
		// a missing body needs the pending map, including during a rewrite.
		offset := source.function_offset(index)
		position := table + 4 * index
		if offset >= 0 {
			w.place(source, offset, CodeSpan{}, position)!
		} else if pending := source.function_pending[index] {
			w.place(source, -1, pending, position)!
		}
	}
}

// The first publication has no file offsets. Copy pending records together
// only when their physical order agrees with the function table and the
// pending gap is exactly the zero padding the file would have written.
fn (mut w CodeCacheFileWriter) write_pending_function_spans(source &CodeCacheSource, table int, count int) {
	mut first := -1
	mut end := 0
	mut displacement := 0
	mut copied := 0
	for index in 0 .. count {
		span := source.function_pending[index] or { continue }
		if first < 0 || span.offset != ((end + 7) & ~7) {
			if first >= 0 {
				w.append_payload(unsafe { source.pending + first }, end - first)
				copied++
			}
			w.align_payload(8)
			first = span.offset
			displacement = w.file_position() - first
		}
		end = span.offset + span.len
		w.put_u32(table + 4 * index, u32(span.offset + displacement))
	}
	if first >= 0 {
		w.append_payload(unsafe { source.pending + first }, end - first)
		copied++
	}
	if report_syntax_release && copied > 0 {
		eprintln('LibJS code cache: copied ${source.function_pending.len} pending function executables in ${copied} spans')
	}
}

// The previous publication wrote bodies in index order with zero padding.
// Copy a run up to the last record's end. A new body splits the run and is
// aligned separately, even if its index had no bytes in the previous file.
fn (mut w CodeCacheFileWriter) write_function_spans(source &CodeCacheSource, table int, count int) ! {
	// Both tables cover the entire function range. Check their bounds once
	// before relocating each entry of an owned layout.
	direct := $if little_endian {
		code_cache_direct_rewrite_offsets && source.code_table >= 0 && source.code_table <= source.bytes.len
			&& table >= 0 && table <= w.bytes.len && count <= (source.bytes.len - source.code_table) / 4
			&& count <= (w.bytes.len - table) / 4
	} $else { false }
	has_pending := !direct || source.function_pending.len > 0
	previous := if direct { unsafe { &u8(source.bytes.data) + source.code_table } } else { unsafe { &u8(nil) } }
	mut first := -1
	mut last := -1
	mut displacement := 0
	mut copied := 0
	for index in 0 .. count {
		offset := if direct {
			int(code_cache_read_u32_le(unsafe { previous + 4 * index }))
		} else {
			code_table_entry(source.bytes, source.code_table, index)
		}
		position := table + 4 * index
		if offset > 0 {
			if first < 0 {
				w.align_payload(8)
				first = offset
				displacement = w.file_position() - offset
			}
			last = offset
			relocated := u32(offset + displacement)
			if direct {
				// Appending payload may move the writer's backing array.
				unsafe { C.memcpy(&u8(w.bytes.data) + position, &relocated, sizeof(relocated)) }
			} else {
				w.put_u32(position, relocated)
			}
		} else if has_pending {
			if pending := source.function_pending[index] {
				if first >= 0 {
					w.append_function_span(source.bytes, first, last)!
					first = -1
					copied++
				}
				w.place(source, -1, pending, position)!
			}
		}
	}
	if first >= 0 {
		w.append_function_span(source.bytes, first, last)!
		copied++
	}
	if report_syntax_release && copied > 0 {
		eprintln('LibJS code cache: copied function executables in ${copied} spans')
		if direct { eprintln('LibJS code cache: used bounded offset tables for ${count} function slots') }
	}
}

fn (mut w CodeCacheFileWriter) append_function_span(bytes []u8, first int, last int) ! {
	if first > last {
		return error('truncated LibJS code cache record')
	}
	end := stored_executable_end(bytes, last)!
	w.append_payload(unsafe { &u8(bytes.data) + first }, end - first)
}

@[inline]
fn stored_executable_end(bytes []u8, offset int) !int {
	remaining := bytes.len - offset
	if remaining < code_cache_executable_header_size {
		return error('truncated LibJS code cache record')
	}
	length := int(code_cache_read_u32_le(unsafe { &u8(bytes.data) + offset }))
	if length > remaining - code_cache_executable_header_size {
		return error('truncated LibJS code cache record')
	}
	return offset + code_cache_executable_header_size + length
}

fn (mut w CodeWriter) write_function_records(source &CodeCacheSource, record_table int, code_table int) ! {
	start := w.bytes.len
	end := source.function_records_end
	table := &source.parsed.function_table
	// The same source and parser options fix ordinary function metadata and
	// its offsets. Later writes add code or synthesized class elements.
	if code_cache_reuse_function_records && !code_cache_legacy_file_writer
		&& code_table == source.code_table && end > start && end <= source.bytes.len
		&& (!source.from_file || table.stored.has_ordered_offsets(source.bytes, start, end, table.entries.len)) {
		previous := &u8(source.bytes.data)
		unsafe {
			C.memcpy(&u8(w.bytes.data) + record_table, previous + record_table, code_table - record_table)
			w.append_span(previous + start, end - start)
		}
		if report_syntax_release {
			eprintln('LibJS code cache: reused ${end - start} B of function records for ${source.parsed.source_text.len} B of source')
		}
		return
	}
	for index in 0 .. table.entries.len {
		w.align()
		position := w.bytes.len
		if record := table.entries[index] {
			w.function_record(record)!
		} else if table.stored == unsafe { nil } {
			continue
		} else {
			// Never created: copy it. Its names stay aligned at an even offset.
			stored := table.stored.span(index) or { continue }
			w.append_span(unsafe { &u8(table.stored.bytes.data) + stored.offset }, stored.len)
		}
		w.put_u32(record_table + 4 * index, u32(position))
	}
}

// Appends an executable and records where in the head's table.
fn (mut w CodeCacheFileWriter) place(source &CodeCacheSource, offset int, pending CodeSpan, table_position int) !int {
	w.align_payload(8)
	position := w.file_position()
	if !w.gather_payload {
		w.stored_or_pending(source, offset, pending)!
	} else if offset >= 0 {
		end := stored_executable_end(source.bytes, offset)!
		w.append_payload(unsafe { &u8(source.bytes.data) + offset }, end - offset)
	} else {
		if pending.len == 0 { return error('LibJS code cache: missing executable') }
		w.append_payload(unsafe { source.pending + pending.offset }, pending.len)
	}
	w.put_u32(table_position, u32(position))
	return position
}

// The records of a loaded source, in its mapped file.
@[heap]
struct StoredFunctionRecords {
	bytes []u8
	table int
}

fn (stored &StoredFunctionRecords) offset(index int) int {
	return code_table_entry(stored.bytes, stored.table, index)
}

// The head checksum protects the bytes. Check the loaded table's layout
// before transferring its offsets as a block. Record decoding on use still
// performs the usual field and length checks.
fn (stored &StoredFunctionRecords) has_ordered_offsets(bytes []u8, start int, end int, count int) bool {
	if stored == unsafe { nil } { return false }
	mut previous := start - 1
	for index in 0 .. count {
		offset := code_table_entry(bytes, stored.table, index)
		if offset == 0 { continue }
		if offset <= previous || offset >= end || offset & 1 != 0 { return false }
		previous = offset
	}
	return previous >= start
}

// The head's hash was checked when the file loaded, so this decodes.
fn (stored &StoredFunctionRecords) create(index int) ?&JsFunctionData {
	offset := stored.offset(index)
	if offset == 0 { return none }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut r := CodeReader{bytes: stored.bytes, offset: offset, views: true, stored: stored}
	mut record := r.function_record() or { return none }
	record.table_index = i32(index)
	return record
}

// Where the record ends; decoded in scratch, as it is created on use.
fn (stored &StoredFunctionRecords) span_end(index int) ?int {
	mut scratch := platform.begin_thread_scratch('LibJS code cache span')
	defer { scratch.finish() }
	span := stored.span(index) or { return none }
	return span.offset + span.len
}

fn (stored &StoredFunctionRecords) span(index int) ?CodeSpan {
	offset := stored.offset(index)
	if offset == 0 { return none }
	mut r := CodeReader{bytes: stored.bytes, offset: offset, views: true}
	r.function_record() or { return none }
	return CodeSpan{offset, r.offset - offset}
}

// A released source from the cache file for `source`, or none. Its
// executables decode on use; a missing function parses the source again.
pub fn (mut vm VM) load_code_cache(source string, kind SourceType, options ParseOptions) ?&ParsedSource {
	return vm.load_code_cache_for_key(source, kind, options, '')
}

// A completion job can supply the source text or reference the text in the
// file named by its key. Both paths verify source identity and the browser ABI.
fn (mut vm VM) load_code_cache_for_key(source ?string, kind ?SourceType, options ParseOptions, job_key string) ?&ParsedSource {
	if !vm.code_cache_enabled() || keep_parse_syntax { return none }
	stage := processmetrics.begin_thread_instruction_substage('libjs_bytecode_cache_lookup')
	defer { stage.finish() }
	depth := options.max_recursion_depth
	mut digest := ''
	mut key := job_key
	if text := source {
		if text.len < syntax_arena_minimum_bytes { return none }
		requested := kind or { return none }
		digest = code_cache_source_digest(text)
		key = code_cache_digest_key(vm.code_cache_abi, digest, requested, depth)
		if job_key != '' && job_key != key { return none }
	} else if job_key == '' {
		return none
	}
	path := vm.code_cache_path(key)
	map_open_file := $if macos || linux { code_cache_map_open_file } $else { false }
	if !map_open_file && !os.is_file(path) { return none }
	mut view := if map_open_file { open_code_cache_view(path) or { return none } } else { CodeCacheReadView{} }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	if !map_open_file {
		view = CodeCacheReadView{bytes: map_code_cache_file(path) or { return none }}
	}
	defer { view.close() }
	parsed, entry := decode_code_cache(view.bytes, source, digest, kind, depth, key, vm.code_cache_abi) or {
		view.discard()
		if report_syntax_release { eprintln('LibJS code cache: rejected: ${err.msg()}') }
		return none
	}
	code_cache_registry[voidptr(parsed)] = entry
	vm.note_incomplete_code_cache(entry)
	// Eviction deletes the files used longest ago.
	if map_open_file {
		view.touch()
	} else {
		now := int(time.now().unix())
		os.utime(path, now, now) or {}
	}
	if report_syntax_release {
		eprintln('LibJS code cache: loaded ${entry.stored_count()} functions for ${parsed.source_text.len} B of source')
	}
	return parsed
}

fn decode_code_cache(bytes []u8, source ?string, source_digest string, requested ?SourceType, depth u32, key string, abi string) !(&ParsedSource, &CodeCacheSource) {
	mut r := CodeReader{bytes: bytes, views: true}
	head, expected, total := read_code_cache_prefix(mut r)!
	if total != bytes.len { return error('length') }
	start := r.offset
	if head < start || head > total { return error('head') }
	if code_cache_checksum(unsafe { &u8(bytes.data) + start }, u64(head - start)) != expected {
		return error('damaged')
	}
	digest := if source != none {
		if !r.string_matches(source_digest)! { return error('source') }
		source_digest
	} else {
		r.string()!
	}
	source_length := int(r.u32()!)
	if source_length < syntax_arena_minimum_bytes { return error('source length') }
	kind := if r.bool()! { SourceType.module } else { SourceType.script }
	if expected_kind := requested {
		if kind != expected_kind { return error('source type') }
	}
	strict := r.bool()!
	top_level_await := r.bool()!
	complete := r.bool()!
	count := r.count(8)!
	for r.offset % 4 != 0 { r.u8()! }
	record_table := r.offset
	code_table := record_table + 4 * count
	r.need(8 * count)!
	mut last := code_table + 4 * count
	stored := &StoredFunctionRecords{bytes: bytes, table: record_table}
	// Records follow the tables in index order; the last one leads past them.
	for index := count - 1; index >= 0; index-- {
		if span := stored.span_end(index) {
			last = span
			break
		}
	}
	r.offset = last
	mut synthesized := []&JsFunctionData{cap: r.count(1)!}
	for _ in 0 .. synthesized.cap { synthesized << r.function_record()! }
	summary := if kind == .module { ?&ModuleSummary(r.module_summary()!) } else { ?&ModuleSummary(none) }
	body_start := r.u32()!
	top_offset := int(r.u32()!)
	text_offset := int(r.u32()!)
	units_offset := int(r.u32()!)
	units_count := int(r.u32()!)
	units_hash := r.u64()!
	if text_offset < head || source_length >= total - text_offset {
		return error('text')
	}
	// A normal visit verifies against the response text. The helper hashes
	// the mapped text instead, then verifies the ABI, source kind and depth
	// encoded in the job key.
	text := unsafe { tos(&u8(bytes.data) + text_offset, source_length) }
	if expected_source := source {
		if expected_source.len != text.len || unsafe { vmemcmp(text.str, expected_source.str, text.len) } != 0 {
			return error('text')
		}
	} else if code_cache_source_digest(text) != digest || code_cache_digest_key(abi, digest, kind, depth) != key {
		return error('source')
	}
	if units_count > 0 && (units_offset < head || units_offset % 2 != 0 || units_offset + units_count * 2 > total
		|| code_cache_checksum(unsafe { &u8(bytes.data) + units_offset }, u64(units_count) * 2) != units_hash) {
		return error('units')
	}
	mut class_element_offsets := map[int]int{}
	mut class_element_names := map[int]Utf16String{}
	for _ in 0 .. r.count(9)! {
		index := int(r.u32()!)
		if index >= synthesized.len { return error('class element index') }
		if r.bool()! { class_element_names[index] = r.units()! }
		class_element_offsets[index] = int(r.u32()!)
	}
	if r.offset != head { return error('trailing data') }
	parsed := &ParsedSource{
		source_text: text
		function_table: FunctionTable{entries: []?&JsFunctionData{len: count, init: ?&JsFunctionData(none)}, stored: stored}
		is_strict_mode: strict
		has_top_level_await: top_level_await
		syntax_released: true
		syntax_type: kind
		syntax_recursion_depth: depth
		synthesized_records: synthesized
	}
	return parsed, &CodeCacheSource{
		parsed: parsed
		key: key
		text_digest: digest.clone()
		from_file: true
		bytes: bytes
		top_level_offset: top_offset
		units_offset: units_offset
		units_count: units_count
		units_hash: units_hash
		module_body_start: body_start
		code_table: code_table
		function_records_end: if code_cache_reuse_loaded_function_records { last } else { 0 }
		complete: complete
		complete_written: complete
		synthesized_offsets: class_element_offsets
		synthesized_names: class_element_names
		summary: summary
	}
}

fn (source &CodeCacheSource) mapped_source_units() Utf16String {
	if source.units_count == 0 { return Utf16String{} }
	units := unsafe { &u16(voidptr(&u8(source.bytes.data) + source.units_offset)) }
	return Utf16String{units: units, count: source.units_count}
}

// Shared by every executable of a loaded source, as compiling shares the
// defining executable's: an ASCII source's text, or its mapped UTF-16 units.
fn (source &CodeCacheSource) source_code(filename Utf16String) &SourceCode {
	if source.units_count == 0 { return &SourceCode{filename: filename, ascii_text: source.parsed.source_text} }
	return SourceCode.create(filename, source.mapped_source_units())
}

fn read_code_cache_executable_payload(bytes []u8, offset int) ?[]u8 {
	if offset < 0 || offset > bytes.len - code_cache_executable_header_size { return none }
	header := unsafe { &u8(bytes.data) + offset }
	// The upper word is reserved and must stay zero. The span check
	// rejects both nonzero reserved bits and an oversized payload.
	length := code_cache_read_u64_le(header)
	start := offset + code_cache_executable_header_size
	if length > u64(0xffffffff) || length > u64(bytes.len - start) { return none }
	expected := code_cache_read_u64_le(unsafe { header + 8 })
	if code_cache_checksum(unsafe { &u8(bytes.data) + start }, length) != expected {
		if report_syntax_release { eprintln('LibJS code cache: executable damaged') }
		return none
	}
	// The checked span still belongs to the retained cache mapping.
	return unsafe { bytes[start..start + int(length)] }
}

fn (mut vm VM) decode_cached_executable(source &CodeCacheSource, offset int, source_code ?&SourceCode) ?&Executable {
	payload := read_code_cache_executable_payload(source.bytes, offset) or { return none }
	mut inner := CodeReader{bytes: payload, views: true}
	parsed := source.parsed
	context := CodeCacheContext{parsed_source: parsed, source_code: source_code, synthesized: parsed.synthesized_records}
	executable := inner.executable(mut vm, context) or {
		if report_syntax_release { eprintln('LibJS code cache: executable not decoded: ${err.msg()}') }
		return none
	}
	if inner.offset != payload.len {
		if report_syntax_release { eprintln('LibJS code cache: executable has trailing data') }
		return none
	}
	executable.validate(0) or {
		if report_syntax_release { eprintln('LibJS code cache: executable not valid: ${err.msg()}') }
		return none
	}
	vm.remember_compiler_validation(executable)
	return executable
}

// A stored top level and, for a module, its first body instruction.
fn (mut vm VM) cached_top_level(parsed &ParsedSource, filename string, starting_line u32) ?(&Executable, u32) {
	mut source := code_cache_entry(parsed) or { return none }
	if source.top_level_offset < 0 { return none }
	name := utf16_string(filename)
	mut executable := vm.decode_cached_executable(source, source.top_level_offset, source.source_code(name)) or {
		// Unusable: the next write replaces it with what compiles from syntax.
		source.top_level_offset = -1
		return none
	}
	if executable.starting_line != starting_line { return none }
	executable.name = name
	return executable, source.module_body_start
}

// Compiles a classic script, or takes its top level from the cache.
fn (mut vm VM) compile_or_load_script(mut script Script) !&Executable {
	stage := processmetrics.begin_thread_instruction_substage('libjs_script_prepare_executable')
	defer { stage.finish() }
	if script.parsed != unsafe { nil } && script.cached_executable == none {
		if cached, _ := vm.cached_top_level(script.parsed, script.filename, script.starting_line) {
			script.cached_executable = cached
		}
	}
	executable := script.compile(mut vm)!
	vm.note_code_cache_top_level(script.parsed, executable, 0, none)
	return executable
}

// A stored function's executable, or none when it compiles from syntax.
fn (mut vm VM) cached_function_executable(function &ECMAScriptFunction) ?&Executable {
	parsed := function.parsed_source() or { return none }
	mut source := code_cache_entry(parsed) or { return none }
	if source.bytes.len == 0 { return none }
	table_index := source.function_index(parsed, function.data) or { -1 }
	class_element := if table_index >= 0 { -1 } else { source.synthesized_records()[voidptr(function.data)] or { return none } }
	offset := if table_index >= 0 {
		stored := source.function_offset(table_index)
		if stored < 0 { return none }
		stored
	} else {
		if name := source.synthesized_names[class_element] {
			// Its code embeds this field name; reuse it only for the same one.
			if !function.has_field_initializer_name || function.field_initializer_name.is_symbol()
				|| function.field_initializer_name.as_string() != name {
				return none
			}
		}
		source.synthesized_offsets[class_element] or { return none }
	}
	mut executable := vm.decode_cached_executable(source, offset, function.source.source_code) or {
		// Unusable: what compiles from syntax replaces it in the next write.
		if table_index >= 0 { source.dropped[table_index] = true } else { source.synthesized_offsets.delete(class_element) }
		return none
	}
	if executable.starting_line != function.source.starting_line { return none }
	executable.name = function.name_for_call_stack()
	return executable
}
