// SPDX-License-Identifier: BSD-2-Clause
@[has_globals]
module libjs

import crypto.sha256
import os
import platform

// Persistent compiled-code cache. When a large module's syntax is released,
// its released function records, import/export summary and the executables
// this process compiled from it are written to a file named by the source
// text's digest. A later process that receives the same text builds a
// released ParsedSource from that file instead of parsing: the module links
// from its summary, its top level and functions decode their cached
// executables on first use, and only a function the earlier process never
// compiled parses the source again (ensure_syntax()), as after a release.
//
// VOX_LIBJS_CODE_CACHE=0 disables it. Files are bound to this browser
// executable and to the LibJS settings in its environment.

const code_cache_magic = 'VOXJSCC2'
const code_cache_disabled = os.getenv('VOX_LIBJS_CODE_CACHE') == '0'

// What the cache knows about one ParsedSource, shared by every VM that
// uses it. Executables are decoded per VM: their constants are VM strings.
@[heap]
struct CodeCacheSource {
mut:
	key       string
	from_file bool
	// A loaded file, and the offsets of the executables in it.
	bytes             []u8
	top_level_offset  int = -1
	module_body_start u32
	function_offsets  map[int]int
	summary           ?&ModuleSummary
	// Encoded when the module links: evaluation releases its bytecode.
	top_level_bytes []u8
	top_level_body  u32
	compiled       map[int]&Executable
	// Holds entries its file lacks.
	dirty          bool
	// JsFunctionData -> function table index.
	index_of map[voidptr]int
	// Class field initializers and static blocks, by their index among the
	// source's synthesized records. An initializer whose code embeds its
	// field's name (an anonymous function) is stored with that name and
	// reused only for the same name.
	synthesized_offsets  map[int]int
	synthesized_compiled map[int]&Executable
	synthesized_names    map[int]Utf16String
}

// Main thread only: sources are registered, decoded and written there.
__global code_cache_registry map[voidptr]&CodeCacheSource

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

// The compiled top level of a module, its first body instruction and its
// summary; registers the source for writing.
fn (mut vm VM) note_code_cache_module(parsed &ParsedSource, executable &Executable, body_start u32, summary ?&ModuleSummary) {
	if !vm.code_cache_enabled() || parsed == unsafe { nil } { return }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut source := code_cache_entry(parsed) or {
		if !parsed.syntax_attached { return }
		created := &CodeCacheSource{
			key: code_cache_key(vm.code_cache_abi, parsed.source_text, parsed.syntax_type, parsed.syntax_recursion_depth)
		}
		code_cache_registry[voidptr(parsed)] = created
		created
	}
	if source.top_level_bytes.len == 0 {
		mut synthesized := map[voidptr]int{}
		for index, record in parsed.synthesized_records { synthesized[voidptr(record)] = index }
		mut w := CodeWriter{}
		w.sized_executable(executable, synthesized) or {
			if report_syntax_release { eprintln('LibJS code cache: module not stored: ${err.msg()}') }
			return
		}
		source.top_level_bytes = w.bytes
		source.top_level_body = body_start
		// Saved even if no function of the module ever compiles.
		if source.top_level_offset < 0 { source.dirty = true }
	}
	if source.summary == none { source.summary = summary }
}

fn synthesized_record_index(parsed &ParsedSource, data &JsFunctionData) ?int {
	for index, record in parsed.synthesized_records {
		if voidptr(record) == voidptr(data) { return index }
	}
	return none
}

// A class field initializer or static block: a record the class compiler
// synthesized, outside the function table.
fn (function &ECMAScriptFunction) is_class_element() bool {
	parsed := function.parsed_source() or { return false }
	return synthesized_record_index(parsed, function.data) != none
}

// `field_name` is the field whose name the initializer's code embeds.
fn note_code_cache_function(parsed &ParsedSource, data &JsFunctionData, executable &Executable, field_name ?Utf16String) {
	mut source := code_cache_entry(parsed) or { return }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	// A file's entry stays: an initializer stored for one field name must not
	// be replaced by another name's code.
	if index := source.function_index(parsed, data) {
		if index in source.function_offsets || index in source.compiled { return }
		source.compiled[index] = unsafe { &Executable(executable) }
	} else if index := synthesized_record_index(parsed, data) {
		if index in source.synthesized_offsets || index in source.synthesized_compiled { return }
		source.synthesized_compiled[index] = unsafe { &Executable(executable) }
		if name := field_name { source.synthesized_names[index] = name.clone() } else { source.synthesized_names.delete(index) }
	} else {
		return
	}
	source.dirty = true
}

// The executables a write stores: the file's and this process's.
fn (source &CodeCacheSource) stored_count() int {
	return source.function_offsets.len + source.compiled.len + source.synthesized_offsets.len + source.synthesized_compiled.len
}

// After `parsed` released its syntax its records are in released form.
// Writes when this process compiled functions the file lacks.
fn (mut vm VM) write_code_cache(parsed &ParsedSource) {
	if !vm.code_cache_enabled() { return }
	mut source := code_cache_entry(parsed) or { return }
	if source.top_level_bytes.len == 0 || !source.dirty { return }
	scratch := platform.begin_thread_scratch('LibJS code cache record')
	defer { scratch.finish() }
	bytes := encode_code_cache(parsed, source) or {
		if report_syntax_release { eprintln('LibJS code cache: not written: ${err.msg()}') }
		return
	}
	path := vm.code_cache_path(source.key)
	os.mkdir_all(os.dir(path)) or { return }
	temporary := path + '.${os.getpid()}.tmp'
	os.write_file_array(temporary, bytes) or { return }
	os.rename(temporary, path) or {
		os.rm(temporary) or {}
		return
	}
	source.dirty = false
	if report_syntax_release {
		eprintln('LibJS code cache: wrote ${bytes.len} B with ${source.stored_count()} functions for ${parsed.source_text.len} B of source')
	}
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
	w.u32(u32(inner.bytes.len))
	w.bytes << inner.bytes
}

// Copies the file's entry, or encodes what this process compiled.
fn (mut w CodeWriter) stored_or_compiled(source &CodeCacheSource, offsets map[int]int, compiled map[int]&Executable, index int, synthesized map[voidptr]int) ! {
	if offset := offsets[index] {
		mut r := CodeReader{bytes: source.bytes, offset: offset}
		length := r.count(1)!
		w.bytes << source.bytes[offset..r.offset + length]
		return
	}
	w.sized_executable(compiled[index] or { return error('LibJS code cache: missing executable') }, synthesized)!
}

fn (mut r CodeReader) skip_sized() !int {
	start := r.offset
	length := r.count(1)!
	r.offset += length
	return start
}

fn encode_code_cache(parsed &ParsedSource, source &CodeCacheSource) ![]u8 {
	mut synthesized := map[voidptr]int{}
	for index, record in parsed.synthesized_records { synthesized[voidptr(record)] = index }
	mut w := CodeWriter{}
	w.string(code_cache_magic)
	w.string(sha256.hexhash(parsed.source_text))
	w.u32(u32(parsed.source_text.len))
	w.bool(parsed.is_strict_mode)
	w.bool(parsed.has_top_level_await)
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
	summary := source.summary or { return error('LibJS code cache: module without a summary') }
	w.module_summary(summary)
	w.u32(source.top_level_body)
	w.bytes << source.top_level_bytes
	mut indices := source.function_offsets.keys()
	indices << source.compiled.keys()
	indices.sort()
	w.u32(u32(indices.len))
	for index in indices {
		w.u32(u32(index))
		w.stored_or_compiled(source, source.function_offsets, source.compiled, index, synthesized)!
	}
	mut class_elements := source.synthesized_offsets.keys()
	class_elements << source.synthesized_compiled.keys()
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
		w.stored_or_compiled(source, source.synthesized_offsets, source.synthesized_compiled, index, synthesized)!
	}
	return w.bytes
}

// A released module source from the cache file for `source`, or none. Its
// executables decode on use; a missing function parses the source again.
pub fn (mut vm VM) load_code_cache(source string, options ParseOptions) ?&ParsedSource {
	if !vm.code_cache_enabled() || keep_parse_syntax || source.len < syntax_arena_minimum_bytes { return none }
	depth := options.max_recursion_depth
	key := code_cache_key(vm.code_cache_abi, source, .module, depth)
	path := vm.code_cache_path(key)
	if !os.is_file(path) { return none }
	// A clean file mapping costs no footprint, and the system can drop its
	// pages. The mapping stays for the process: a rewrite renames a new file
	// over the path and leaves this one intact.
	bytes := if mapping := os.mmap_open(path, .read_only) {
		unsafe { mapping.bytes() }
	} else {
		os.read_bytes(path) or { return none }
	}
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	parsed, entry := decode_code_cache(bytes, source, depth, key) or {
		if report_syntax_release { eprintln('LibJS code cache: rejected: ${err.msg()}') }
		return none
	}
	code_cache_registry[voidptr(parsed)] = entry
	if report_syntax_release {
		eprintln('LibJS code cache: loaded ${entry.function_offsets.len} functions for ${source.len} B of source')
	}
	return parsed
}

fn decode_code_cache(bytes []u8, source string, depth u32, key string) !(&ParsedSource, &CodeCacheSource) {
	mut r := CodeReader{bytes: bytes}
	if r.string()! != code_cache_magic { return error('format') }
	if r.string()! != sha256.hexhash(source) || r.u32()! != u32(source.len) { return error('source') }
	strict := r.bool()!
	top_level_await := r.bool()!
	mut entries := []?&JsFunctionData{len: r.count(1)!}
	for index in 0 .. entries.len {
		if r.bool()! { entries[index] = r.function_record()! }
	}
	mut synthesized := []&JsFunctionData{cap: r.count(1)!}
	for _ in 0 .. synthesized.cap { synthesized << r.function_record()! }
	summary := r.module_summary()!
	body_start := r.u32()!
	top_offset := r.skip_sized()!
	mut offsets := map[int]int{}
	for _ in 0 .. r.count(8)! {
		index := int(r.u32()!)
		if index >= entries.len || entries[index] == none { return error('function index') }
		offsets[index] = r.skip_sized()!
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
		syntax_type: .module
		syntax_recursion_depth: depth
		synthesized_records: synthesized
	}
	return parsed, &CodeCacheSource{
		key: key
		from_file: true
		bytes: bytes
		top_level_offset: top_offset
		module_body_start: body_start
		function_offsets: offsets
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
	mut inner := CodeReader{bytes: source.bytes[r.offset..r.offset + length]}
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

// A loaded module's top level and its first body instruction.
fn (mut vm VM) cached_module_top_level(parsed &ParsedSource, filename string) ?(&Executable, u32) {
	mut source := code_cache_entry(parsed) or { return none }
	if !source.from_file || source.top_level_offset < 0 { return none }
	code := code_cache_source_code(utf16_string(filename), parsed.source_text)
	executable := vm.decode_cached_executable(parsed, source.top_level_offset, code) or {
		// Unusable: the next write replaces it with what compiles from syntax.
		source.top_level_offset = -1
		return none
	}
	return executable, source.module_body_start
}

// A loaded function's executable, or none when it compiles from syntax.
fn (mut vm VM) cached_function_executable(function &ECMAScriptFunction) ?&Executable {
	parsed := function.parsed_source() or { return none }
	mut source := code_cache_entry(parsed) or { return none }
	if !source.from_file || !function.data.released { return none }
	table_index := source.function_index(parsed, function.data) or { -1 }
	class_element := synthesized_record_index(parsed, function.data) or { -1 }
	offset := if table_index >= 0 {
		source.function_offsets[table_index] or { return none }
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
		if table_index >= 0 { source.function_offsets.delete(table_index) } else { source.synthesized_offsets.delete(class_element) }
		return none
	}
	executable.name = function.name_for_call_stack()
	return executable
}
