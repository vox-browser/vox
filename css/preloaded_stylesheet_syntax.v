@[has_globals]
module css

import dom
import os
import platform
import sync
import time

const serial_preloaded_stylesheet_syntax = os.getenv('VOX_SERIAL_PRELOADED_STYLESHEET_SYNTAX') == '1'
const preloaded_stylesheet_syntax_diagnostics = os.getenv('VOX_PRELOADED_STYLESHEET_SYNTAX_DIAGNOSTICS') == '1'
const preloaded_stylesheet_selector_setting = os.getenv('VOX_PREPARE_PRELOADED_STYLESHEET_SELECTORS')
const preloaded_stylesheet_storage_setting = os.getenv('VOX_REUSE_PRELOADED_STYLESHEET_STORAGE')
const disable_progressive_preloaded_stylesheet_syntax = os.getenv('VOX_PROGRESSIVE_PRELOADED_STYLESHEET_SYNTAX') == '0'
const small_preloaded_stylesheet_source_bytes = 32 * 1024
const small_preloaded_stylesheet_arena_bytes = 4 * 1024 * 1024
// YouTube's application stylesheet is 3.8 MB; its staging arena is several
// times larger than the source. A worker that exceeds the arena bound discards
// its result and the document parses the sheet as before.
const large_preloaded_stylesheet_source_bytes = 8 * 1024 * 1024
const large_preloaded_stylesheet_arena_bytes = 384 * 1024 * 1024
const preloaded_stylesheet_syntax_slots = 8
const preloaded_stylesheet_small_budget = 4 * small_preloaded_stylesheet_arena_bytes
const retain_four_preloaded_stylesheet_slots = os.getenv('VOX_RETAIN_FOUR_PRELOADED_STYLESHEET_SLOTS') == '1'
const preloaded_stylesheet_syntax_label = 'preloaded stylesheet syntax'
const preloaded_stylesheet_selector_label = 'preloaded stylesheet selectors'
// A document that reaches a large sheet while its fetch worker is still
// parsing the same text waits for the worker's raw syntax instead of parsing
// all of it again: on a cold YouTube load the main thread parsed the 3.8 MB
// sheet itself (about 2.5 B instructions, 0.38 s) while the worker, which had
// started when the sheet arrived, finished the identical parse just after.
// The worker publishes the raw rules before its optional refinements, so the
// wait is shorter than the parse it replaces. A worker that gives up ends the
// wait; the bound covers a stalled one.
// VOX_RETAIN_UNAWAITED_STYLESHEET_PREPARATION=1 is the same-binary control.
const retain_unawaited_stylesheet_preparation = os.getenv('VOX_RETAIN_UNAWAITED_STYLESHEET_PREPARATION') == '1'
const preloaded_stylesheet_wait_limit = 2 * time.second

struct PreloadedStylesheetSyntax {
	input string
	rules []Rule
	thread_id u64
mut:
	selectors &PreparedStyleRuleSelectors = unsafe { nil }
	rule_payload StylesheetRulePayload
	// A large worker can keep reading the raw rules after publishing them.
	raw_lease &PreloadedStylesheetRawLease = unsafe { nil }
	storage platform.DetachedThreadScratch
	selector_storage platform.DetachedThreadScratch
	rule_storage platform.DetachedThreadScratch
	small_cache_bytes i64
}

@[heap]
struct PreloadedStylesheetRawLease {
mut:
	storage platform.DetachedThreadScratch
	readers int = 2
}

struct PreloadedStylesheetSyntaxCache {
mut:
	mutex &sync.Mutex = sync.new_mutex()
	entries [preloaded_stylesheet_syntax_slots]PreloadedStylesheetSyntax
	small_count int
	small_bytes i64
	large PreloadedStylesheetSyntax
	preparing_large bool
	// The text a worker is parsing, valid while preparing_large.
	preparing_input string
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
	// A large sheet is parsed on its fetch worker for every site: the document
	// otherwise parses it on the main thread, often long after it arrived
	// (YouTube's 3.8 MB sheet 0.5 s later, for 0.54 s). The document never
	// waits for the worker; an unfinished preparation only costs the worker.
	// VOX_LARGE_PRELOADED_STYLESHEET_SYNTAX=0 is the same-binary control.
	prefer_worker := options.prefer_worker_selectors || large
	if large && (!use_preloaded_stylesheet_option(os.getenv('VOX_LARGE_PRELOADED_STYLESHEET_SYNTAX'),
		prefer_worker) || !preloaded_stylesheet_syntax_.begin_large_preparation(text)) { return }
	defer { if large { preloaded_stylesheet_syntax_.end_large_preparation() } }
	scratch := platform.begin_thread_scratch(preloaded_stylesheet_syntax_label)
	input := text.clone()
	mut parser := RuleSelectorParser{
		token_stream: ParserTokenStream.from_transient_source(input, 'utf-8')
	}
	rules := parser.parse_a_stylesheet(none).rules
	reuse_storage := use_preloaded_stylesheet_option(preloaded_stylesheet_storage_setting,
		prefer_worker)
	prepare_selectors := use_preloaded_stylesheet_option(preloaded_stylesheet_selector_setting,
		prefer_worker) && !rule_selector_reuse_diagnostics
		&& !borrowed_selector_span_diagnostics && !retained_selector_construction_diagnostics
	thread_id := if preloaded_stylesheet_syntax_diagnostics { platform.native_thread_identity() } else { u64(0) }
	if large && reuse_storage && !disable_progressive_preloaded_stylesheet_syntax {
		result, base_capacity := publish_large_preloaded_raw(input, rules, thread_id, scratch) or { return }
		mut raw_lease := result
		defer { raw_lease.release() }
		refine_large_preloaded_stylesheet(input, rules, raw_lease, base_capacity, prepare_selectors)
		return
	}
	mut selectors := unsafe { &PreparedStyleRuleSelectors(nil) }
	mut selector_storage := platform.DetachedThreadScratch{}
	if prepare_selectors {
		selectors, selector_storage = prepare_preloaded_selector_storage(rules, reuse_storage)
	}
	mut rule_payload := StylesheetRulePayload{}
	mut rule_storage := platform.DetachedThreadScratch{}
	if reuse_storage && !disable_stylesheet_rule_cache
		&& input.len >= stylesheet_rule_cache_minimum_bytes && input.len <= stylesheet_rule_cache_.max_source_bytes {
		rule_payload, rule_storage = prepare_stylesheet_rule_payload(input, rules, stylesheet_rule_cache_.max_nodes)
	}
	mut staged := PreloadedStylesheetSyntax{
		input: input
		rules: rules
		selectors: selectors
		rule_payload: rule_payload
		storage: scratch.detach()
		selector_storage: selector_storage
		rule_storage: rule_storage
		thread_id: thread_id
	}
	if large {
		capacity := staged.storage.capacity() + staged.selector_storage.capacity() + staged.rule_storage.capacity()
		if preloaded_stylesheet_syntax_diagnostics {
			eprintln('VOX_PRELOADED_LARGE_STYLESHEET_SYNTAX bytes=${text.len} arena=${capacity} staged=${capacity <= large_preloaded_stylesheet_arena_bytes}')
		}
		if capacity > large_preloaded_stylesheet_arena_bytes {
			staged.discard()
			return
		}
	}
	preloaded_stylesheet_syntax_.insert(staged)
}

fn publish_large_preloaded_raw(input string, rules []Rule, thread_id u64, scratch platform.ThreadScratchScope) ?(&PreloadedStylesheetRawLease, i64) {
	mut raw_lease := &PreloadedStylesheetRawLease{}
	raw_lease.storage = scratch.detach()
	capacity := raw_lease.storage.capacity()
	if capacity > large_preloaded_stylesheet_arena_bytes {
		mut storage := raw_lease.storage
		storage.discard(preloaded_stylesheet_syntax_label)
		return none
	}
	preloaded_stylesheet_syntax_.insert(PreloadedStylesheetSyntax{
		input: input
		rules: rules
		thread_id: thread_id
		raw_lease: raw_lease
	})
	if preloaded_stylesheet_syntax_diagnostics {
		eprintln('VOX_PRELOADED_LARGE_STYLESHEET_RAW bytes=${input.len} arena=${capacity}')
	}
	return raw_lease, capacity
}

// Publish each useful result without making the live parser wait for the
// optional work that follows it. If the document claims the raw syntax first,
// it can convert it immediately and the worker retires its own lease.
fn refine_large_preloaded_stylesheet(input string, rules []Rule, raw_lease &PreloadedStylesheetRawLease,
	base_capacity i64, prepare_selectors bool) {
	mut capacity := base_capacity
	if prepare_selectors && preloaded_stylesheet_syntax_.large_is_pending(raw_lease) {
		selectors, detached := prepare_preloaded_selector_storage(rules, true)
		mut storage := detached
		capacity += storage.capacity()
		if capacity > large_preloaded_stylesheet_arena_bytes {
			capacity = base_capacity
		} else {
			preloaded_stylesheet_syntax_.publish_large_selectors(raw_lease, selectors, mut storage)
		}
		storage.discard(preloaded_stylesheet_selector_label)
	}
	if !disable_stylesheet_rule_cache && input.len >= stylesheet_rule_cache_minimum_bytes
		&& input.len <= stylesheet_rule_cache_.max_source_bytes
		&& preloaded_stylesheet_syntax_.large_is_pending(raw_lease) {
		payload, detached := prepare_stylesheet_rule_payload(input, rules, stylesheet_rule_cache_.max_nodes)
		mut storage := detached
		if capacity + storage.capacity() <= large_preloaded_stylesheet_arena_bytes {
			capacity += storage.capacity()
			preloaded_stylesheet_syntax_.publish_large_rule_payload(raw_lease, payload, mut storage)
		}
		storage.discard('stylesheet rule cache')
	}
	if preloaded_stylesheet_syntax_diagnostics {
		eprintln('VOX_PRELOADED_LARGE_STYLESHEET_SYNTAX bytes=${input.len} arena=${capacity} staged=true')
	}
}

fn prepare_preloaded_selector_storage(rules []Rule, reuse_storage bool) (&PreparedStyleRuleSelectors, platform.DetachedThreadScratch) {
	namespaces := stylesheet_leading_namespaces(rules)
	if !reuse_storage {
		return prepare_stylesheet_selector_lists(rules, namespaces, .no), platform.DetachedThreadScratch{}
	}
	// The selector parser already publishes owned names and graphs to
	// its caller's workspace. Keep that workspace independent of the raw rules.
	storage := platform.begin_thread_scratch(preloaded_stylesheet_selector_label)
	prepared := prepare_stylesheet_selector_lists(rules, namespaces, .no)
	for _, list in prepared.lists {
		for selector in list.selectors { prepare_selector_invalidation_projection(selector) }
	}
	return prepared, storage.detach()
}

fn (mut staged PreloadedStylesheetSyntax) discard() {
	staged.rule_storage.discard('stylesheet rule cache')
	staged.selector_storage.discard(preloaded_stylesheet_selector_label)
	staged.storage.discard(preloaded_stylesheet_syntax_label)
	if staged.raw_lease != unsafe { nil } {
		mut raw_lease := staged.raw_lease
		raw_lease.release()
		staged.raw_lease = unsafe { nil }
	}
}

fn (mut lease PreloadedStylesheetRawLease) release() {
	preloaded_stylesheet_syntax_.mutex.lock()
	lease.readers--
	last := lease.readers == 0
	preloaded_stylesheet_syntax_.mutex.unlock()
	if last {
		// The lease record lives inside the scope it describes.
		mut storage := lease.storage
		storage.discard(preloaded_stylesheet_syntax_label)
	}
}

// Retire compact selector graphs with the same allocation owner as the
// CSSOM rules. Converters outside that owner continue to make local copies.
fn (mut staged PreloadedStylesheetSyntax) adopt_selectors(document &dom.Document) bool {
	if document == unsafe { nil } || staged.selectors == unsafe { nil } { return false }
	mut owner := document.native_storage()
	if owner == unsafe { nil }
		|| voidptr(owner) != voidptr(platform.current_retained_allocation_owner()) { return false }
	mut selectors := staged.selector_storage.adopt(preloaded_stylesheet_selector_label)
	if selectors == unsafe { nil } { return false }
	release_stylesheet_storage_with(mut owner, mut selectors)
	return true
}

// Limit large parsing to one worker. The small staging cache remains available
// while large input is prepared or waiting for its document to claim it.
fn (mut cache PreloadedStylesheetSyntaxCache) begin_large_preparation(text string) bool {
	cache.mutex.lock()
	defer { cache.mutex.unlock() }
	if cache.preparing_large || cache.large.input == text { return false }
	cache.preparing_large = true
	cache.preparing_input = text
	return true
}

fn (mut cache PreloadedStylesheetSyntaxCache) end_large_preparation() {
	cache.mutex.lock()
	cache.preparing_large = false
	cache.preparing_input = ''
	cache.mutex.unlock()
}

// Waits while a worker parses this large text and has not published its raw
// syntax yet. Returns whether it waited.
fn (mut cache PreloadedStylesheetSyntaxCache) wait_for_large_preparation(text string) bool {
	if retain_unawaited_stylesheet_preparation || text.len <= small_preloaded_stylesheet_source_bytes {
		return false
	}
	deadline := time.sys_mono_now() + u64(preloaded_stylesheet_wait_limit)
	mut waited := false
	for {
		cache.mutex.lock()
		pending := cache.preparing_large && cache.large.input != text
			&& cache.preparing_input.len == text.len && cache.preparing_input == text
		cache.mutex.unlock()
		if !pending || time.sys_mono_now() >= deadline { return waited }
		waited = true
		time.sleep(500 * time.microsecond)
	}
	return waited
}

fn (mut cache PreloadedStylesheetSyntaxCache) large_is_pending(lease &PreloadedStylesheetRawLease) bool {
	cache.mutex.lock()
	defer { cache.mutex.unlock() }
	return voidptr(cache.large.raw_lease) == voidptr(lease)
}

fn (mut cache PreloadedStylesheetSyntaxCache) publish_large_selectors(lease &PreloadedStylesheetRawLease,
	selectors &PreparedStyleRuleSelectors, mut storage platform.DetachedThreadScratch) {
	cache.mutex.lock()
	defer { cache.mutex.unlock() }
	if voidptr(cache.large.raw_lease) != voidptr(lease) { return }
	cache.large.selectors = selectors
	cache.large.selector_storage = storage
	storage = platform.DetachedThreadScratch{}
}

fn (mut cache PreloadedStylesheetSyntaxCache) publish_large_rule_payload(lease &PreloadedStylesheetRawLease,
	payload StylesheetRulePayload, mut storage platform.DetachedThreadScratch) {
	cache.mutex.lock()
	defer { cache.mutex.unlock() }
	if voidptr(cache.large.raw_lease) != voidptr(lease) { return }
	cache.large.rule_payload = payload
	cache.large.rule_storage = storage
	storage = platform.DetachedThreadScratch{}
}

fn (mut cache PreloadedStylesheetSyntaxCache) insert(entry PreloadedStylesheetSyntax) {
	if entry.input.len > small_preloaded_stylesheet_source_bytes {
		cache.mutex.lock()
		mut old := cache.large
		cache.large = entry
		cache.mutex.unlock()
		old.discard()
		return
	}
	mut staged := entry
	staged.small_cache_bytes = staged.storage.capacity() + staged.selector_storage.capacity() + staged.rule_storage.capacity()
	if staged.small_cache_bytes > small_preloaded_stylesheet_arena_bytes {
		staged.discard()
		return
	}
	mut discarded := [preloaded_stylesheet_syntax_slots]PreloadedStylesheetSyntax{}
	mut drop_count := 0
	cache.mutex.lock()
	for cache.small_count - drop_count >= preloaded_stylesheet_small_slots()
		|| cache.small_bytes + staged.small_cache_bytes > preloaded_stylesheet_small_budget {
		discarded[drop_count] = cache.entries[drop_count]
		cache.small_bytes -= discarded[drop_count].small_cache_bytes
		drop_count++
	}
	if drop_count > 0 { cache.remove_small_entries(0, drop_count) }
	cache.entries[cache.small_count] = staged
	cache.small_count++
	cache.small_bytes += staged.small_cache_bytes
	cache.mutex.unlock()
	for index in 0 .. drop_count { discarded[index].discard() }
}

fn preloaded_stylesheet_small_slots() int {
	return if retain_four_preloaded_stylesheet_slots { 4 } else { preloaded_stylesheet_syntax_slots }
}

fn (mut cache PreloadedStylesheetSyntaxCache) remove_small_entries(index int, count int) {
	remaining := cache.small_count - count
	for i in index .. remaining {
		cache.entries[i] = cache.entries[i + count]
	}
	for i in remaining .. cache.small_count {
		cache.entries[i] = PreloadedStylesheetSyntax{}
	}
	cache.small_count = remaining
}

// Exactly one consumer claims the staging lease. Later consumers use the
// ordinary syntax caches or parse their own inputs.
fn (mut cache PreloadedStylesheetSyntaxCache) take(text string) ?PreloadedStylesheetSyntax {
	if !preloaded_stylesheet_syntax_eligible(text) { return none }
	waited := cache.wait_for_large_preparation(text)
	if waited && preloaded_stylesheet_syntax_diagnostics {
		eprintln('VOX_PRELOADED_LARGE_STYLESHEET_WAITED bytes=${text.len}')
	}
	cache.mutex.lock()
	defer { cache.mutex.unlock() }
	if text.len > small_preloaded_stylesheet_source_bytes {
		if cache.large.input != text { return none }
		entry := cache.large
		cache.large = PreloadedStylesheetSyntax{}
		return entry
	}
	for index in 0 .. cache.small_count {
		entry := cache.entries[index]
		if entry.input != text { continue }
		cache.small_bytes -= entry.small_cache_bytes
		cache.remove_small_entries(index, 1)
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
	cache.small_count = 0
	cache.small_bytes = 0
	cache.mutex.unlock()
	for mut entry in entries { entry.discard() }
	large.discard()
}
