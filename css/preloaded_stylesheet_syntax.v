@[has_globals]
module css

import os
import platform
import sync

const serial_preloaded_stylesheet_syntax = os.getenv('VOX_SERIAL_PRELOADED_STYLESHEET_SYNTAX') == '1'
const preloaded_stylesheet_syntax_diagnostics = os.getenv('VOX_PRELOADED_STYLESHEET_SYNTAX_DIAGNOSTICS') == '1'
const preloaded_stylesheet_selector_setting = os.getenv('VOX_PREPARE_PRELOADED_STYLESHEET_SELECTORS')
const small_preloaded_stylesheet_source_bytes = 32 * 1024
const small_preloaded_stylesheet_arena_bytes = 4 * 1024 * 1024
const large_preloaded_stylesheet_source_bytes = 512 * 1024
const large_preloaded_stylesheet_arena_bytes = 64 * 1024 * 1024
const preloaded_stylesheet_syntax_slots = 4
const preloaded_stylesheet_syntax_label = 'preloaded stylesheet syntax'

struct PreloadedStylesheetSyntax {
	input string
	rules []Rule
	selectors &PreparedStyleRuleSelectors = unsafe { nil }
	thread_id u64
mut:
	storage platform.DetachedThreadScratch
}

struct PreloadedStylesheetSyntaxCache {
mut:
	mutex &sync.Mutex = sync.new_mutex()
	entries [preloaded_stylesheet_syntax_slots]PreloadedStylesheetSyntax
	next int
	large PreloadedStylesheetSyntax
	preparing_large bool
}

__global preloaded_stylesheet_syntax_ = PreloadedStylesheetSyntaxCache{}

@[params]
pub struct PreloadedStylesheetSyntaxOptions {
pub:
	prefer_worker_selectors bool
}

fn use_preloaded_stylesheet_option(setting string, preferred bool) bool {
	return setting == '1' || (preferred && setting != '0')
}

fn preloaded_stylesheet_syntax_eligible(text string) bool {
	$if macos && prealloc && !vox_css_diagnostics ? {
		return !serial_preloaded_stylesheet_syntax && !bulk_css_input_probe_diagnostics
			&& !exact_component_source_copy_diagnostics && !flat_component_source_diagnostics
			&& text.len >= stylesheet_syntax_minimum_bytes
			&& text.len <= large_preloaded_stylesheet_source_bytes
	}
	return false
}

// Fetch workers can parse top-level grammar without a document. Its source
// and borrowed token ranges belong to a detachable, bounded staging arena.
// The ordinary CSSOM parser still controls decoding, validation and cascade.
pub fn prepare_preloaded_stylesheet_syntax(text string, options PreloadedStylesheetSyntaxOptions) {
	if !preloaded_stylesheet_syntax_eligible(text) || platform.is_main_thread() { return }
	large := text.len > small_preloaded_stylesheet_source_bytes
	if large && (!use_preloaded_stylesheet_option(os.getenv('VOX_LARGE_PRELOADED_STYLESHEET_SYNTAX'),
		options.prefer_worker_selectors) || !preloaded_stylesheet_syntax_.begin_large_preparation(text)) { return }
	defer { if large { preloaded_stylesheet_syntax_.end_large_preparation() } }
	scratch := platform.begin_thread_scratch(preloaded_stylesheet_syntax_label)
	input := text.clone()
	mut parser := RuleSelectorParser{
		token_stream: ParserTokenStream.from_transient_source(input, 'utf-8')
	}
	rules := parser.parse_a_stylesheet(none).rules
	selectors := if use_preloaded_stylesheet_option(preloaded_stylesheet_selector_setting,
		options.prefer_worker_selectors) && !rule_selector_reuse_diagnostics
		&& !borrowed_selector_span_diagnostics && !retained_selector_construction_diagnostics {
		prepare_stylesheet_selector_lists(rules, stylesheet_leading_namespaces(rules), .no)
	} else {
		unsafe { &PreparedStyleRuleSelectors(nil) }
	}
	mut storage := scratch.detach()
	capacity := storage.capacity()
	limit := if large { large_preloaded_stylesheet_arena_bytes } else { small_preloaded_stylesheet_arena_bytes }
	if large && preloaded_stylesheet_syntax_diagnostics {
		eprintln('VOX_PRELOADED_LARGE_STYLESHEET_SYNTAX bytes=${text.len} arena=${capacity} staged=${capacity <= limit}')
	}
	if capacity > limit {
		storage.discard(preloaded_stylesheet_syntax_label)
		return
	}
	preloaded_stylesheet_syntax_.insert(PreloadedStylesheetSyntax{
		input: input
		rules: rules
		selectors: selectors
		storage: storage
		thread_id: if preloaded_stylesheet_syntax_diagnostics { platform.native_thread_identity() } else { u64(0) }
	})
}

// Limit large parsing to one worker. The four small slots remain available
// while large input is prepared or waiting for its document to claim it.
fn (mut cache PreloadedStylesheetSyntaxCache) begin_large_preparation(text string) bool {
	cache.mutex.lock()
	defer { cache.mutex.unlock() }
	if cache.preparing_large || cache.large.input == text { return false }
	cache.preparing_large = true
	return true
}

fn (mut cache PreloadedStylesheetSyntaxCache) end_large_preparation() {
	cache.mutex.lock()
	cache.preparing_large = false
	cache.mutex.unlock()
}

fn (mut cache PreloadedStylesheetSyntaxCache) insert(entry PreloadedStylesheetSyntax) {
	cache.mutex.lock()
	mut discarded := if entry.input.len > small_preloaded_stylesheet_source_bytes {
		old := cache.large
		cache.large = entry
		old
	} else {
		old := cache.entries[cache.next]
		cache.entries[cache.next] = entry
		cache.next = (cache.next + 1) % cache.entries.len
		old
	}
	cache.mutex.unlock()
	discarded.storage.discard(preloaded_stylesheet_syntax_label)
}

// Exactly one consumer claims the staging lease. Later consumers use the
// ordinary syntax caches or parse their own inputs.
fn (mut cache PreloadedStylesheetSyntaxCache) take(text string) ?PreloadedStylesheetSyntax {
	if !preloaded_stylesheet_syntax_eligible(text) { return none }
	cache.mutex.lock()
	defer { cache.mutex.unlock() }
	if text.len > small_preloaded_stylesheet_source_bytes {
		if cache.large.input != text { return none }
		entry := cache.large
		cache.large = PreloadedStylesheetSyntax{}
		return entry
	}
	for index, entry in cache.entries {
		if entry.input != text { continue }
		cache.entries[index] = PreloadedStylesheetSyntax{}
		return entry
	}
	return none
}

fn (mut cache PreloadedStylesheetSyntaxCache) release_unused() {
	cache.mutex.lock()
	mut entries := cache.entries
	mut large := cache.large
	cache.entries = [preloaded_stylesheet_syntax_slots]PreloadedStylesheetSyntax{}
	cache.large = PreloadedStylesheetSyntax{}
	cache.next = 0
	cache.mutex.unlock()
	for mut entry in entries { entry.storage.discard(preloaded_stylesheet_syntax_label) }
	large.storage.discard(preloaded_stylesheet_syntax_label)
}
