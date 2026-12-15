@[has_globals]
module css

import hash
import os
import platform
import processmetrics
import time

// Persistent compiled stylesheets. The first parse of a large author
// stylesheet writes the selector graphs, declaration sources and converted
// rule tree it made to a file named by the stylesheet's text. A later parse of
// the same text, usually in another visit, maps that file and builds the
// sheet's rules from it without tokenizing or converting the text: clean pages
// of a mapped file cost a process no memory.
//
// CSSOM objects and everything that depends on a document are made for each
// parse. Without a rule tree, every lookup compares the spelling it looks up,
// so a file can only provide what parsing that spelling would have made.
//
// VOX_CSS_CACHE=0 disables the cache, another value names its directory, and
// VOX_CSS_CACHE_LIMIT_MB bounds it, oldest use first.

const compiled_stylesheet_extension = '.vcss'
const compiled_stylesheet_digits = 32
const compiled_stylesheet_minimum_source = 8 * 1024
const compiled_stylesheet_default_limit_mb = 128
// Each file has a 64 MB range of its own, unless two names share it.
const compiled_stylesheet_address_base = u64(0x2000_0000_0000)
const compiled_stylesheet_address_slots = u64(1) << 18
// Nothing may write to a mapped record; VOX_CSS_CACHE_READ_ONLY=1 makes it fail.
const compiled_stylesheet_read_only = os.getenv('VOX_CSS_CACHE_READ_ONLY') == '1'
const compiled_stylesheet_diagnostics = os.getenv('VOX_CSS_CACHE_DIAGNOSTICS') == '1'

@[heap]
struct CompiledStylesheetCache {
mut:
	directory string
	abi       u64
	read_only bool // tests
	// A mapping stays for the process: rules point into it, and replacing or
	// deleting its file leaves it intact. nil means the file cannot be used.
	files           map[string]&CompiledStylesheetHeader
	directory_bytes i64 = -1
	// Duplicate-sheet identities of replayed sheets, as the syntax cache gives.
	syntax_ids      map[string]u64
	next_syntax_id  u64 = u64(1) << 62
}

__global compiled_stylesheets_ = CompiledStylesheetCache{}

// One parse of a stylesheet: it reads the file, or collects what to write.
struct CompiledStylesheet {
	key    string
	header &CompiledStylesheetHeader = unsafe { nil }
mut:
	entries   []CompiledStylesheetEntry
	known     map[string]u8 // text -> one bit per slot
	lists     [][]DeferredPropertySource
	selectors int
	sources   int
	// The converted rules (see compiled_stylesheet_rules.v).
	notes      map[voidptr]CompiledRuleNote
	rules      []CompiledRuleInput
	has_rules  bool
	rules_done bool
	syntax_id  u64
	token_text string
}

// Settings that change what the selector parser makes.
fn compiled_stylesheet_settings_identity() string {
	mut settings := []string{}
	for name, value in os.environ() {
		if name.starts_with('VOX_') && !name.contains('DIAGNOSTIC')
			&& (name.contains('SELECTOR') || name.contains('COMPONENT_SOURCE')) {
			settings << '${name}=${value}'
		}
	}
	settings.sort()
	return settings.join('\n')
}

// Records have this executable's layout. Its path, size, modification time
// and inode identify a build without reading it.
fn compiled_stylesheet_abi() ?u64 {
	executable := os.executable()
	info := os.stat(executable) or { return none }
	identity := '${executable}:${info.size}:${info.mtime}:${info.inode}:${sizeof(SelectorData)}:${sizeof(SimpleSelector)}:${sizeof(DeferredPropertySource)}:${compiled_stylesheet_settings_identity()}'
	return hash.sum64_string(identity, compiled_stylesheet_magic)
}

// Enables the cache in `directory`, which is created on the first write.
pub fn enable_compiled_stylesheets(directory string) {
	choice := os.getenv('VOX_CSS_CACHE')
	if choice in ['0', 'off'] { return }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	compiled_stylesheets_.abi = compiled_stylesheet_abi() or { return }
	compiled_stylesheets_.directory = if choice != '' && choice != '1' { choice.clone() } else { directory.clone() }
}

fn compiled_stylesheet_key(text string, abi u64, policy string) string {
	seed := hash.sum64_string(policy, abi)
	first := hash.sum64_string(text, seed)
	second := hash.sum64_string(text, ~seed)
	return first.hex_full() + second.hex_full()
}

fn compiled_stylesheet_address(key string) u64 {
	slot := hash.sum64_string(key, 0) % compiled_stylesheet_address_slots
	return compiled_stylesheet_address_base + slot * u64(compiled_stylesheet_maximum_bytes)
}

fn (cache &CompiledStylesheetCache) path(key string) string {
	return os.join_path(cache.directory, key[..2], key + compiled_stylesheet_extension)
}

// The parse state for a stylesheet's text, or nil when it is not cached.
fn (mut cache CompiledStylesheetCache) open(params ParsingParams, text string) &CompiledStylesheet {
	if cache.directory == '' || text.len < compiled_stylesheet_minimum_source || params.is_ua_style_sheet == .yes
		|| params.rule_context.len > 0 || params.declared_namespaces.len > 0 || disable_rule_selector_reuse
		|| params.document == unsafe { nil } || !platform.is_main_thread() {
		return unsafe { nil }
	}
	key := compiled_stylesheet_key(text, cache.abi, params.document.font_rendering_policy().str())
	if key !in cache.files {
		path := cache.path(key)
		if !os.is_file(path) { return &CompiledStylesheet{ key: key } }
		header := cache.map_file(path, key)
		if header == unsafe { nil } { return &CompiledStylesheet{ key: key } }
		now := int(time.utc().unix())
		os.utime(path, now, now) or {}
	}
	header := cache.files[key] or { return unsafe { nil } }
	if header == unsafe { nil } { return unsafe { nil } }
	return &CompiledStylesheet{ key: key, header: header }
}

// nil when the file is damaged or foreign; a new one replaces it. A file whose
// address is taken stays, and this process parses.
fn (mut cache CompiledStylesheetCache) map_file(path string, key string) &CompiledStylesheetHeader {
	mut header := unsafe { &CompiledStylesheetHeader(nil) }
	bytes := platform.map_file_at(path, compiled_stylesheet_address(key), !compiled_stylesheet_read_only && !compiled_stylesheets_.read_only)
	if bytes.len > 0 {
		candidate := unsafe { &CompiledStylesheetHeader(bytes.data) }
		if !candidate.is_valid(bytes, cache.abi) {
			platform.unmap_file(bytes)
			return unsafe { nil }
		}
		header = unsafe { candidate }
	}
	persistent := platform.enter_persistent()
	cache.files[key.clone()] = header
	platform.leave_persistent(persistent)
	return header
}

fn (mut sheet CompiledStylesheet) selector(text string, slot int) ?Selector {
	if sheet.header == unsafe { nil } { return none }
	selector := sheet.header.selector(text, slot) or { return none }
	sheet.selectors++
	return selector
}

fn (mut sheet CompiledStylesheet) collect_selector(text string, slot int, selector Selector) {
	if sheet.header != unsafe { nil } { return }
	bit := u8(1) << slot
	slots := sheet.known[text] or { u8(0) }
	if slots & bit != 0 { return }
	owned := text.clone()
	sheet.known[owned] = slots | bit
	sheet.entries << CompiledStylesheetEntry{ text: owned, slot: slot, selector: selector }
}

fn (mut sheet CompiledStylesheet) declaration_sources(declarations []Declaration) []DeferredPropertySource {
	if sheet.header == unsafe { nil } {
		sources := deferred_property_sources(declarations)
		if sources.len > 0 { sheet.lists << sources }
		return sources
	}
	scratch := platform.begin_thread_scratch('compiled declaration sources')
	candidate := deferred_property_sources(declarations)
	known := sheet.header.declaration_sources(candidate) or { []DeferredPropertySource{} }
	scratch.leave()
	if known.len > 0 {
		sheet.sources++
		scratch.finish()
		return known
	}
	result := own_deferred_property_sources(candidate)
	scratch.finish()
	return result
}

fn own_deferred_property_sources(sources []DeferredPropertySource) []DeferredPropertySource {
	mut result := []DeferredPropertySource{cap: sources.len}
	for source in sources {
		result << pack_deferred_property_source(source.name(), source.text(), source.important)
	}
	return result
}

// The duplicate-sheet identity of a sheet built from its file.
fn (mut cache CompiledStylesheetCache) syntax_id(key string) u64 {
	if id := cache.syntax_ids[key] { return id }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	cache.next_syntax_id++
	cache.syntax_ids[key.clone()] = cache.next_syntax_id
	return cache.next_syntax_id
}

// After the parse: write what a file will hold for the next one.
fn (mut cache CompiledStylesheetCache) finish(sheet &CompiledStylesheet) {
	if sheet.header != unsafe { nil } {
		if compiled_stylesheet_diagnostics {
			eprintln('VOX_CSS_CACHE read key=${sheet.key} selectors=${sheet.selectors} declarations=${sheet.sources}')
		}
		return
	}
	if sheet.syntax_id != 0 && sheet.has_rules {
		persistent := platform.enter_persistent()
		cache.syntax_ids[sheet.key.clone()] = sheet.syntax_id
		platform.leave_persistent(persistent)
	}
	if sheet.entries.len == 0 && sheet.lists.len == 0 && !sheet.has_rules { return }
	cache.write(sheet) or {
		if compiled_stylesheet_diagnostics { eprintln('VOX_CSS_CACHE not written: ${err.msg()}') }
		return
	}
}

const recursive_css_dirs = os.getenv('VOX_RECURSIVE_CSS_DIRS') == '1'

// Most cold writes create a new two-digit directory under an existing
// cache root. Walk the parents only on first use or after removal.
fn ensure_compiled_stylesheet_directory(directory string) ! {
	if recursive_css_dirs {
		os.mkdir_all(directory)!
		return
	}
	os.mkdir(directory) or {
		if !os.is_dir(directory) { os.mkdir_all(directory)! }
		return
	}
	if compiled_stylesheet_diagnostics { eprintln('VOX_CSS_CACHE direct directory') }
}

fn (mut cache CompiledStylesheetCache) write(sheet &CompiledStylesheet) ! {
	scratch := platform.begin_thread_scratch('compiled stylesheet')
	defer { scratch.finish() }
	encode_stage := processmetrics.begin_thread_instruction_substage('compiled_stylesheet_encode')
	rules := if sheet.has_rules { ?[]CompiledRuleInput(sheet.rules) } else { ?[]CompiledRuleInput(none) }
	bytes := encode_compiled_stylesheet(sheet.entries, sheet.lists, rules, sheet.token_text, cache.abi,
		compiled_stylesheet_address(sheet.key))
	encode_stage.finish()
	if bytes.len > compiled_stylesheet_maximum_bytes { return error('too large') }
	publish_stage := processmetrics.begin_thread_instruction_substage('compiled_stylesheet_publish')
	defer { publish_stage.finish() }
	path := cache.path(sheet.key)
	ensure_compiled_stylesheet_directory(os.dir(path))!
	temporary := path + '.${os.getpid()}.tmp'
	os.write_file_array(temporary, bytes)!
	os.rename(temporary, path) or {
		os.rm(temporary) or {}
		return err
	}
	if compiled_stylesheet_diagnostics {
		header := unsafe { &CompiledStylesheetHeader(bytes.data) }
		eprintln('VOX_CSS_CACHE wrote key=${sheet.key} bytes=${bytes.len} selectors=${sheet.entries.len} declarations=${header.list_count} input_declarations=${sheet.lists.len} rules=${sheet.has_rules}')
	}
	limit := compiled_stylesheet_limit_bytes()
	cache.directory_bytes += if cache.directory_bytes < 0 { i64(0) } else { i64(bytes.len) }
	if cache.directory_bytes < 0 || cache.directory_bytes > limit {
		cache.directory_bytes = platform.prune_cache_files(cache.directory, compiled_stylesheet_extension, compiled_stylesheet_digits, limit)
	}
}

fn compiled_stylesheet_limit_bytes() i64 {
	value := os.getenv('VOX_CSS_CACHE_LIMIT_MB')
	megabytes := if value.len > 0 && value.i64() > 0 { value.i64() } else { i64(compiled_stylesheet_default_limit_mb) }
	return megabytes << 20
}
