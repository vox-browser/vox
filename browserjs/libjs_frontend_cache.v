@[has_globals]
module browserjs

import hash
import libjs
import os
import platform
import processmetrics
import sync

// ParsedSource contains realm-neutral syntax/scope records. Executables, values,
// modules and environments are always constructed fresh for each new document.
struct LibJSFrontendEntry {
	parsed       &libjs.ParsedSource
	source_bytes int
mut:
	used u64
}

@[heap]
struct LibJSFrontendCache {
mut:
	lock         sync.Mutex
	entries      map[string]LibJSFrontendEntry
	source_bytes int
	clock        u64
}

const libjs_frontend_cache = &LibJSFrontendCache{}
const libjs_frontend_cache_source_limit = 6 * 1024 * 1024
const libjs_frontend_cache_max_entry_bytes = 4 * 1024 * 1024
const libjs_frontend_cache_entry_limit = 128
const libjs_classic_parse_options = libjs.ParseOptions{max_recursion_depth: 256}
const libjs_classic_preparse_min_bytes = 64 * 1024
const libjs_classic_preparse_disabled = os.getenv('VOX_LIBJS_CLASSIC_PREPARSE') == '0'
const libjs_classic_preparse_diagnostics = os.getenv('VOX_LIBJS_CLASSIC_PREPARSE_DIAGNOSTICS') == '1'

pub struct LibJSFrontendCacheStats {
pub:
	hits   u64
	misses u64
	// Module sources parsed on a worker thread instead of the main thread.
	background_parses u64
}

pub fn (runtime &Runtime) frontend_code_cache_stats() LibJSFrontendCacheStats {
	background := if host := runtime.module_host_ { host.libjs_background_parses } else { u64(0) }
	return LibJSFrontendCacheStats{ hits: runtime.libjs_frontend_cache_hits_, misses: runtime.libjs_frontend_cache_misses_, background_parses: background }
}

fn (runtime &Runtime) use_libjs_frontend_cache() bool {
	return match os.getenv('VOX_LIBJS_FRONTEND_CACHE') {
		'1', 'on' { true }
		'0', 'off' { false }
		else { runtime.libjs_native_cache_enabled_ }
	}
}

fn (runtime &Runtime) caches_libjs_frontend_source(source string) bool {
	return source.len <= libjs_frontend_cache_max_entry_bytes && runtime.use_libjs_frontend_cache()
}

fn libjs_frontend_key(partition string, source string, kind libjs.SourceType, options libjs.ParseOptions) string {
	fingerprint := hash.sum64_string(source, 0)
	return '${partition}:${kind}:${options.max_recursion_depth}:${fingerprint}'
}

// Worker scheduling is only a lookup hint. The ordinary frontend lookup owns
// hit statistics and LRU updates when the module actually asks for its syntax.
fn (runtime &Runtime) has_cached_libjs_frontend(source string, kind libjs.SourceType, options libjs.ParseOptions) bool {
	if !runtime.caches_libjs_frontend_source(source) { return false }
	scratch := platform.begin_thread_scratch('LibJS frontend cache lookup')
	defer { scratch.finish() }
	key := libjs_frontend_key(runtime.libjs_native_cache_partition_, source, kind, options)
	mut cache := libjs_frontend_cache
	cache.lock.lock()
	defer { cache.lock.unlock() }
	entry := cache.entries[key] or { return false }
	return entry.parsed.source_text == source
}

fn libjs_preparsed_matches(parsed &libjs.ParsedSource, source string) bool {
	return parsed != unsafe { nil } && parsed.source_text == source && !parsed.has_errors()
		&& !parsed.reached_recursion_limit
}

// Syntax and executables keep their source text beyond the document or
// resource arena that supplied it: copy it unless it is a collected object of
// no document, which lives as long as it is referenced. HTML's module map keeps
// the decoded text of every module, so a copy would store it twice.
fn retained_libjs_source(source string) string {
	if source.len > 0 && platform.js_heap_keeps(source.str) { return source }
	return source.clone()
}

// Preserve the mapped bytecode path on a classic-script revisit. A module's
// existing worker handoff keeps its original cache priority.
fn (runtime &Runtime) parse_or_load_libjs(source string, kind libjs.SourceType, options libjs.ParseOptions,
	preparsed &libjs.ParsedSource) &libjs.ParsedSource {
	stage := processmetrics.begin_thread_instruction_substage('libjs_frontend_prepare_source')
	defer { stage.finish() }
	if preparsed != unsafe { nil } && kind == .module { return preparsed }
	mut vm := unsafe { &libjs.VM(runtime.agent_vm) }
	if loaded := vm.load_code_cache(source, kind, options) {
		if preparsed != unsafe { nil } { preparsed.release_syntax() }
		return loaded
	}
	if preparsed != unsafe { nil } {
		if libjs_classic_preparse_diagnostics { eprintln('VOX_LIBJS_CLASSIC_PREPARSE used_bytes=${source.len}') }
		return preparsed
	}
	return libjs.parse_source_releasable(retained_libjs_source(source), kind, options)
}

fn (runtime &Runtime) prepare_libjs_frontend(source string, kind libjs.SourceType, options libjs.ParseOptions) &libjs.ParsedSource {
	return runtime.prepare_libjs_frontend_with(source, kind, options, unsafe { nil })
}

// `preparsed`, when given, is the result of parsing exactly `source` with the
// same kind and options elsewhere (a background worker). It replaces the parse
// on a cache miss; cache lookup, insertion and statistics are unchanged. Only a
// clean result is reused: a worker's smaller native stack can stop a deeply
// nested source that this thread parses, so any diagnostic reparses here.
fn (runtime &Runtime) prepare_libjs_frontend_with(source string, kind libjs.SourceType, options libjs.ParseOptions, preparsed &libjs.ParsedSource) &libjs.ParsedSource {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut owner := unsafe { &Runtime(runtime) }
	usable := libjs_preparsed_matches(preparsed, source)
	if !usable && preparsed != unsafe { nil } { preparsed.release_syntax() }
	candidate := if usable { preparsed } else { unsafe { &libjs.ParsedSource(nil) } }
	if !runtime.caches_libjs_frontend_source(source) {
		owner.libjs_frontend_cache_misses_++
		return runtime.parse_or_load_libjs(source, kind, options, candidate)
	}
	key := libjs_frontend_key(runtime.libjs_native_cache_partition_, source, kind, options)
	mut cache := libjs_frontend_cache
	cache.lock.lock()
	cache.clock++
	if mut entry := cache.entries[key] {
		// The fingerprint indexes the cache. Only identical bytes can reuse syntax.
		if entry.parsed.source_text == source {
			entry.used = cache.clock
			cache.entries[key] = entry
			cache.lock.unlock()
			owner.libjs_frontend_cache_hits_++
			// A background parse of the same text is not used; no VM will
			// register it, so idle cleanup would never release its syntax.
			if usable && voidptr(preparsed) != voidptr(entry.parsed) { preparsed.release_syntax() }
			return entry.parsed
		}
	}
	cache.lock.unlock()
	owner.libjs_frontend_cache_misses_++
	// Own the bytes independently of a document/resource arena which can be
	// retired as soon as the first visit ends.
	parsed := runtime.parse_or_load_libjs(source, kind, options, candidate)
	if parsed.has_errors() || parsed.reached_recursion_limit { return parsed }
	cache.lock.lock()
	defer { cache.lock.unlock() }
	if entry := cache.entries[key] {
		// Another caller can insert while we parse, including a colliding source.
		if entry.parsed.source_text == source {
			if voidptr(parsed) != voidptr(entry.parsed) { parsed.release_syntax() }
			return entry.parsed
		}
		return parsed
	}
	for cache.entries.len >= libjs_frontend_cache_entry_limit
		|| cache.source_bytes + source.len > libjs_frontend_cache_source_limit {
		mut oldest := ''
		mut used := u64(0xffffffffffffffff)
		for entry_key, entry in cache.entries {
			if entry.used < used {
				used = entry.used
				oldest = entry_key
			}
		}
		if oldest == '' { break }
		old := cache.entries[oldest] or { break }
		cache.source_bytes -= old.source_bytes
		cache.entries.delete(oldest)
	}
	cache.clock++
	cache.entries[key] = LibJSFrontendEntry{ parsed: parsed, source_bytes: source.len, used: cache.clock }
	cache.source_bytes += source.len
	return parsed
}

fn (runtime &Runtime) prepare_libjs_script(source ScriptSource) !&PreparedScript {
	return runtime.prepare_libjs_script_with(source, unsafe { nil })
}

fn (runtime &Runtime) prepare_libjs_script_with(source ScriptSource, preparsed &libjs.ParsedSource) !&PreparedScript {
	if source.starting_line < 1 {
		if preparsed != unsafe { nil } { preparsed.release_syntax() }
		return error('Script starting line must be positive')
	}
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	parsed := runtime.prepare_libjs_frontend_with(source.code, source.source_type, libjs_classic_parse_options, preparsed)
	owned := ScriptSource{ ...source, code: parsed.source_text, url: source.url.clone() }
	return finish_script_preparation(owned, parsed)
}

// The bytes supplied by the resource worker already outlive the navigation.
pub fn preparse_retained_classic_script(source string) ?&libjs.ParsedSource {
	if libjs_classic_preparse_disabled || source.len < libjs_classic_preparse_min_bytes
		|| source.len > libjs_frontend_cache_max_entry_bytes {
		return none
	}
	return libjs.preparse_source_releasable(source, .script, libjs_classic_parse_options)
}

// The parser reaches this method through its ordinary execution hook. Cache
// lookup and byte-for-byte matching still run before the syntax is adopted.
pub fn (runtime &Runtime) run_preparsed_classic_document_script(source ScriptSource, preparsed &libjs.ParsedSource) ! {
	if runtime.engine != .libjs || source.source_type != .script {
		preparsed.release_syntax()
		return runtime.run_document_scripts([source])
	}
	stage := processmetrics.begin_javascript_instruction_stage()
	defer { stage.finish() }
	runtime.check_execution_support(.script) or {
		preparsed.release_syntax()
		return err
	}
	runtime.execute_prepared(runtime.prepare_libjs_script_with(source, preparsed)!, false)!
}
