// SPDX-License-Identifier: BSD-2-Clause
@[has_globals]
module libjs

import crypto.sha256
import os
import platform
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

const code_cache_magic = 'VOXJSCC5'
const code_cache_disabled = os.getenv('VOX_LIBJS_CODE_CACHE') == '0'
const code_cache_default_limit_mb = 256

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
	from_file bool
	// The mapped file, and the offsets of the executables in it.
	bytes               []u8
	top_level_offset    int = -1
	// By function table index; -1 where the file has none.
	function_offsets    []i32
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
	// JsFunctionData -> function table index.
	index_of map[voidptr]int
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

fn (mut source CodeCacheSource) function_index(parsed &ParsedSource, data &JsFunctionData) ?int {
	if source.index_of.len == 0 {
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		for index, entry in parsed.function_table.entries {
			if record := entry { source.index_of[voidptr(record)] = index }
		}
	}
	return source.index_of[voidptr(data)] or { return none }
}

// Settings that change what the compiler emits. Directories and diagnostics
// do not, and later visits of a profile can name another cache directory.
fn code_cache_settings_identity() string {
	mut settings := []string{}
	for name, value in os.environ() {
		if !name.starts_with('VOX_LIBJS_') { continue }
		// The native tier works from bytecode; paths, caches and reports name
		// files or switch outputs, not what the compiler emits.
		if name.starts_with('VOX_LIBJS_NATIVE_') || ['DIAGNOSTIC', 'PATH', 'DIR', 'AUDIT', 'CACHE',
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

fn code_cache_key(abi string, source string, kind SourceType, depth u32) string {
	return sha256.hexhash('${abi}:${int(kind)}:${depth}:${sha256.hexhash(source)}')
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

fn (source &CodeCacheSource) function_offset(index int) int {
	return if index < source.function_offsets.len { int(source.function_offsets[index]) } else { -1 }
}

fn (source &CodeCacheSource) has_function(index int) bool {
	return source.function_offset(index) >= 0 || index in source.function_pending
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

// Encodes an executable into the pending buffer.
fn (mut source CodeCacheSource) encode_pending(executable &Executable) ?CodeSpan {
	synthesized := source.synthesized_records()
	mut scratch := platform.begin_thread_scratch('LibJS code cache entry')
	defer { scratch.finish() }
	mut w := CodeWriter{}
	w.sized_executable(executable, synthesized) or {
		if report_syntax_release { eprintln('LibJS code cache: not stored: ${err.msg()}') }
		return none
	}
	needed := source.pending_len + w.bytes.len
	if needed > source.pending_cap {
		capacity := if needed > 2 * source.pending_cap { needed + 4096 } else { 2 * source.pending_cap }
		grown := unsafe { &u8(C.realloc(source.pending, uint(capacity))) }
		if grown == unsafe { nil } { return none }
		source.pending = grown
		source.pending_cap = capacity
	}
	span := CodeSpan{source.pending_len, w.bytes.len}
	unsafe { C.memcpy(source.pending + span.offset, w.bytes.data, span.len) }
	source.pending_len = needed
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
		created := &CodeCacheSource{
			parsed: parsed
			key: code_cache_key(vm.code_cache_abi, parsed.source_text, parsed.syntax_type, parsed.syntax_recursion_depth)
		}
		code_cache_registry[voidptr(parsed)] = created
		created
	}
	if source.summary == none { source.summary = summary }
	if source.failed || source.top_level_offset >= 0 || source.top_level_pending.len > 0 { return }
	source.top_level_pending = source.encode_pending(executable) or { return }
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
fn note_code_cache_function(parsed &ParsedSource, data &JsFunctionData, executable &Executable, field_name ?Utf16String) {
	mut source := code_cache_entry(parsed) or { return }
	if source.failed { return }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	// A stored entry stays: an initializer stored for one field name must not
	// be replaced by another name's code.
	if index := source.function_index(parsed, data) {
		if source.has_function(index) { return }
		span := source.encode_pending(executable) or { return }
		source.function_pending[index] = span
	} else {
		index := source.synthesized_records()[voidptr(data)] or { return }
		if index in source.synthesized_offsets || index in source.synthesized_pending { return }
		span := source.encode_pending(executable) or { return }
		source.synthesized_pending[index] = span
		if name := field_name { source.synthesized_names[index] = name.clone() } else { source.synthesized_names.delete(index) }
	}
}

fn (source &CodeCacheSource) stored_count() int {
	return source.function_offsets.filter(it >= 0).len + source.function_pending.len + source.synthesized_offsets.len + source.synthesized_pending.len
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
	if r.string()! != code_cache_magic { return error('format') }
	r.string()!
	r.u32()!
	for _ in 0 .. 3 { r.bool()! }
	return r.bool()!
}

fn (mut source CodeCacheSource) write(directory string, path string) ! {
	mut scratch := platform.begin_thread_scratch('LibJS code cache record')
	defer { scratch.finish() }
	encoded := encode_code_cache(source.parsed, source)!
	os.mkdir_all(os.dir(path))!
	temporary := path + '.${os.getpid()}.tmp'
	os.write_file_array(temporary, encoded.bytes)!
	replaced := i64(os.file_size(path))
	os.rename(temporary, path) or {
		os.rm(temporary) or {}
		return err
	}
	if report_syntax_release {
		eprintln('LibJS code cache: wrote ${encoded.bytes.len} B with ${source.stored_count()} functions for ${source.parsed.source_text.len} B of source')
	}
	{
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		mapped := map_code_cache_file(path)!
		if mapped.len != encoded.bytes.len { return error('a written file changed') }
		source.bytes = mapped
		source.top_level_offset = encoded.top_level
		if source.function_offsets.len == 0 {
			source.function_offsets = []i32{len: source.parsed.function_table.entries.len, init: i32(-1)}
		}
		for index, offset in encoded.functions { source.function_offsets[index] = i32(offset) }
		for index, offset in encoded.synthesized { source.synthesized_offsets[index] = offset }
		source.drop_pending()
		source.complete_written = source.complete
		account_code_cache_write(directory, i64(encoded.bytes.len) - replaced)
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

struct CodeCacheFile {
	path string
	size i64
	used i64
}

fn is_code_cache_file_name(name string) bool {
	digest := name.all_before('.')
	return digest.len == 64 && digest.bytes().all((it >= `0` && it <= `9`) || (it >= `a` && it <= `f`))
}

// Deletes the least recently used files when the directory holds more than
// `limit` bytes, down to three quarters of it, and interrupted writes over an
// hour old. Only the cache's own file names are touched. Returns what is left.
fn prune_code_cache(directory string, limit i64) i64 {
	mut files := []CodeCacheFile{}
	mut total := i64(0)
	now := time.now().unix()
	for part in os.ls(directory) or { return 0 } {
		if part.len != 2 { continue }
		for name in os.ls(os.join_path(directory, part)) or { continue } {
			if !is_code_cache_file_name(name) { continue }
			path := os.join_path(directory, part, name)
			info := os.lstat(path) or { continue }
			if info.get_filetype() != .regular { continue }
			if name.ends_with('.tmp') {
				if now - info.mtime > 3600 { os.rm(path) or {} }
				continue
			}
			if !name.ends_with('.jscc') { continue }
			files << CodeCacheFile{path, i64(info.size), info.mtime}
			total += i64(info.size)
		}
	}
	if total <= limit { return total }
	files.sort(a.used < b.used)
	for file in files {
		if total <= limit / 4 * 3 { break }
		os.rm(file.path) or { continue }
		total -= file.size
	}
	return total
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
		statements << ModuleStatementSummary{is_import: is_import, module_request: request, imports: imports, exports: exports}
	}
	return &ModuleSummary{statements: statements}
}

// Executables carry a length prefix so a loaded file is indexed without
// decoding them.
fn (mut w CodeWriter) sized_executable(executable &Executable, synthesized map[voidptr]int) ! {
	mut inner := CodeWriter{}
	inner.executable(executable, synthesized)!
	// The entry starts at an even offset, so names aligned in it stay aligned.
	w.align()
	w.u32(u32(inner.bytes.len))
	w.bytes << inner.bytes
}

// Copies an entry from the file, or from what this process encoded.
fn (mut w CodeWriter) stored_or_pending(source &CodeCacheSource, offset int, pending CodeSpan) ! {
	if offset >= 0 {
		mut r := CodeReader{bytes: source.bytes, offset: offset}
		length := r.count(1)!
		w.bytes << source.bytes[offset..r.offset + length]
		return
	}
	if pending.len == 0 { return error('LibJS code cache: missing executable') }
	unsafe { w.bytes.push_many(source.pending + pending.offset, pending.len) }
}

fn (mut r CodeReader) skip_sized() !int {
	r.align()!
	start := r.offset
	length := r.count(1)!
	r.offset += length
	return start
}

struct EncodedCodeCache {
mut:
	bytes       []u8
	top_level   int
	functions   map[int]int
	synthesized map[int]int
}

fn encode_code_cache(parsed &ParsedSource, source &CodeCacheSource) !EncodedCodeCache {
	mut result := EncodedCodeCache{}
	mut w := CodeWriter{}
	w.string(code_cache_magic)
	w.string(sha256.hexhash(parsed.source_text))
	w.u32(u32(parsed.source_text.len))
	w.bool(parsed.syntax_type == .module)
	w.bool(parsed.is_strict_mode)
	w.bool(parsed.has_top_level_await)
	w.bool(source.complete)
	w.u32(u32(parsed.function_table.entries.len))
	for entry in parsed.function_table.entries {
		if record := entry {
			w.bool(true)
			w.function_record(record)!
		} else {
			w.bool(false)
		}
	}
	w.u32(u32(parsed.synthesized_records.len))
	for record in parsed.synthesized_records { w.function_record(record)! }
	if parsed.syntax_type == .module {
		summary := source.summary or { return error('LibJS code cache: module without a summary') }
		w.module_summary(summary)
	}
	w.u32(source.module_body_start)
	w.align()
	result.top_level = w.bytes.len
	w.stored_or_pending(source, source.top_level_offset, source.top_level_pending)!
	indices := []int{len: parsed.function_table.entries.len, init: index}.filter(source.has_function(it))
	w.u32(u32(indices.len))
	for index in indices {
		w.u32(u32(index))
		w.align()
		result.functions[index] = w.bytes.len
		w.stored_or_pending(source, source.function_offset(index), source.function_pending[index] or { CodeSpan{} })!
	}
	mut class_elements := source.synthesized_offsets.keys()
	class_elements << source.synthesized_pending.keys()
	class_elements.sort()
	w.u32(u32(class_elements.len))
	for index in class_elements {
		w.u32(u32(index))
		if name := source.synthesized_names[index] {
			w.bool(true)
			w.units(name)
		} else {
			w.bool(false)
		}
		w.align()
		result.synthesized[index] = w.bytes.len
		w.stored_or_pending(source, source.synthesized_offsets[index] or { -1 }, source.synthesized_pending[index] or { CodeSpan{} })!
	}
	result.bytes = w.bytes
	return result
}

// A released source from the cache file for `source`, or none. Its
// executables decode on use; a missing function parses the source again.
pub fn (mut vm VM) load_code_cache(source string, kind SourceType, options ParseOptions) ?&ParsedSource {
	if !vm.code_cache_enabled() || keep_parse_syntax || source.len < syntax_arena_minimum_bytes { return none }
	depth := options.max_recursion_depth
	path := vm.code_cache_path(code_cache_key(vm.code_cache_abi, source, kind, depth))
	if !os.is_file(path) { return none }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	bytes := map_code_cache_file(path) or { return none }
	parsed, entry := decode_code_cache(bytes, source, kind, depth, code_cache_key(vm.code_cache_abi, source, kind, depth)) or {
		if report_syntax_release { eprintln('LibJS code cache: rejected: ${err.msg()}') }
		return none
	}
	code_cache_registry[voidptr(parsed)] = entry
	vm.note_incomplete_code_cache(entry)
	// Eviction deletes the files used longest ago.
	now := int(time.now().unix())
	os.utime(path, now, now) or {}
	if report_syntax_release {
		eprintln('LibJS code cache: loaded ${entry.stored_count()} functions for ${source.len} B of source')
	}
	return parsed
}

fn decode_code_cache(bytes []u8, source string, kind SourceType, depth u32, key string) !(&ParsedSource, &CodeCacheSource) {
	mut r := CodeReader{bytes: bytes, views: true}
	if r.string()! != code_cache_magic { return error('format') }
	if r.string()! != sha256.hexhash(source) || r.u32()! != u32(source.len) { return error('source') }
	if r.bool()! != (kind == .module) { return error('source type') }
	strict := r.bool()!
	top_level_await := r.bool()!
	complete := r.bool()!
	mut entries := []?&JsFunctionData{len: r.count(1)!}
	for index in 0 .. entries.len {
		if r.bool()! { entries[index] = r.function_record()! }
	}
	mut synthesized := []&JsFunctionData{cap: r.count(1)!}
	for _ in 0 .. synthesized.cap { synthesized << r.function_record()! }
	summary := if kind == .module { ?&ModuleSummary(r.module_summary()!) } else { ?&ModuleSummary(none) }
	body_start := r.u32()!
	top_offset := r.skip_sized()!
	mut offsets := []i32{len: entries.len, init: i32(-1)}
	for _ in 0 .. r.count(8)! {
		index := int(r.u32()!)
		if index >= entries.len || entries[index] == none { return error('function index') }
		offsets[index] = i32(r.skip_sized()!)
	}
	mut class_element_offsets := map[int]int{}
	mut class_element_names := map[int]Utf16String{}
	for _ in 0 .. r.count(9)! {
		index := int(r.u32()!)
		if index >= synthesized.len { return error('class element index') }
		if r.bool()! { class_element_names[index] = r.units()! }
		class_element_offsets[index] = r.skip_sized()!
	}
	if r.offset != bytes.len { return error('trailing data') }
	parsed := &ParsedSource{
		source_text: source
		function_table: FunctionTable{entries: entries}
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
		from_file: true
		bytes: bytes
		top_level_offset: top_offset
		module_body_start: body_start
		function_offsets: offsets
		complete: complete
		complete_written: complete
		synthesized_offsets: class_element_offsets
		synthesized_names: class_element_names
		summary: summary
	}
}

// Shared by every executable of a loaded source, as compiling shares the
// defining executable's: no UTF-16 copy for an all-ASCII source.
fn code_cache_source_code(filename Utf16String, text string) &SourceCode {
	for index in 0 .. text.len {
		if text[index] >= 0x80 { return SourceCode.create(filename, utf16_string(text)) }
	}
	return &SourceCode{filename: filename, ascii_text: text}
}

fn (mut vm VM) decode_cached_executable(parsed &ParsedSource, offset int, source_code ?&SourceCode) ?&Executable {
	source := code_cache_entry(parsed) or { return none }
	mut r := CodeReader{bytes: source.bytes, offset: offset}
	length := int(r.u32() or { return none })
	r.need(length) or { return none }
	mut inner := CodeReader{bytes: source.bytes[r.offset..r.offset + length], views: true}
	context := CodeCacheContext{parsed_source: parsed, source_code: source_code, synthesized: parsed.synthesized_records}
	executable := inner.executable(mut vm, context) or {
		if report_syntax_release { eprintln('LibJS code cache: executable not decoded: ${err.msg()}') }
		return none
	}
	if inner.offset != length { return none }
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
	mut executable := vm.decode_cached_executable(parsed, source.top_level_offset, code_cache_source_code(name, parsed.source_text)) or {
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
	if source.bytes.len == 0 || !function.data.released { return none }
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
	mut executable := vm.decode_cached_executable(parsed, offset, function.source.source_code) or {
		// Unusable: what compiles from syntax replaces it in the next write.
		if table_index >= 0 { source.function_offsets[table_index] = -1 } else { source.synthesized_offsets.delete(class_element) }
		return none
	}
	if executable.starting_line != function.source.starting_line { return none }
	executable.name = function.name_for_call_stack()
	return executable
}
