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
const large_stylesheet_workers = 4
const fixed_stylesheet_worker_budget = os.getenv('VOX_FIXED_STYLESHEET_WORKER_BUDGET') == '1'
const stylesheet_worker_share = 512 * 1024
const concurrent_stylesheet_max_bytes = large_stylesheet_workers * stylesheet_worker_share
const single_staged_sheet = os.getenv('VOX_SINGLE_STAGED_SHEET') == '1'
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
	cache_bytes i64
}

@[heap]
struct PreloadedStylesheetRawLease {
mut:
	storage platform.DetachedThreadScratch
	readers int = 2
}

struct StagedStylesheets {
mut:
	entries [preloaded_stylesheet_syntax_slots]PreloadedStylesheetSyntax
	count int
	bytes i64
}

struct PreloadedStylesheetSyntaxCache {
mut:
	mutex &sync.Mutex = sync.new_mutex()
	small StagedStylesheets
	large StagedStylesheets
	// Borrow each response only while its fetch worker is preparing it.
	preparing [large_stylesheet_workers]string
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
			&& text.len >= local_sheet_worker_minimum_bytes
			&& text.len <= large_preloaded_stylesheet_source_bytes
	}
	return false
}

// Fetch workers can parse top-level grammar without a document. Its source
// and borrowed token ranges belong to a detachable, bounded staging arena.
// The ordinary CSSOM parser still controls decoding, validation and cascade.
pub fn prepare_preloaded_stylesheet_syntax(text string, options PreloadedStylesheetSyntaxOptions) {
	// Network fetches keep the original admission threshold.
	if text.len < stylesheet_syntax_minimum_bytes { return }
	prepare_staged_stylesheet_syntax(text, options)
}

fn prepare_staged_stylesheet_syntax(text string, options PreloadedStylesheetSyntaxOptions) {
	if !preloaded_stylesheet_syntax_eligible(text) || platform.is_main_thread() { return }
	large := text.len > small_preloaded_stylesheet_source_bytes
	// A large sheet is parsed on its fetch worker for every site: the document
	// otherwise parses it on the main thread, often long after it arrived
	// (YouTube's 3.8 MB sheet 0.5 s later, for 0.54 s). The document waits only
	// for its own raw syntax, never for optional selector preparation.
	// VOX_LARGE_PRELOADED_STYLESHEET_SYNTAX=0 is the same-binary control.
	prefer_worker := options.prefer_worker_selectors || large
	if large && (!use_preloaded_stylesheet_option(os.getenv('VOX_LARGE_PRELOADED_STYLESHEET_SYNTAX'),
		prefer_worker) || !preloaded_stylesheet_syntax_.begin_large_preparation(text)) { return }
	defer { if large { preloaded_stylesheet_syntax_.end_large_preparation(text) } }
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

// All slot and preparation lookups run under the cache mutex.
fn (sheets &StagedStylesheets) find(text string) int {
	for index in 0 .. sheets.count {
		if sheets.entries[index].input == text { return index }
	}
	return -1
}

fn (sheets &StagedStylesheets) find_lease(lease &PreloadedStylesheetRawLease) int {
	for index in 0 .. sheets.count {
		if voidptr(sheets.entries[index].raw_lease) == voidptr(lease) { return index }
	}
	return -1
}

// Fetch workers can borrow unused input capacity from one another. Limit
// their combined source bytes to the old four equal shares. A bigger sheet
// can still run alone. The staging arena limit applies separately.
fn (mut cache PreloadedStylesheetSyntaxCache) begin_large_preparation(text string) bool {
	cache.mutex.lock()
	defer { cache.mutex.unlock() }
	if cache.large.find(text) >= 0 { return false }
	mut free := -1
	mut total := text.len
	for i, active in cache.preparing {
		if active == '' {
			free = i
			continue
		}
		total += active.len
		if single_staged_sheet || active == text || total > concurrent_stylesheet_max_bytes
			|| (fixed_stylesheet_worker_budget && (active.len > stylesheet_worker_share
			|| text.len > stylesheet_worker_share)) {
			return false
		}
	}
	if free < 0 { return false }
	cache.preparing[free] = text
	return true
}

fn (mut cache PreloadedStylesheetSyntaxCache) end_large_preparation(text string) {
	cache.mutex.lock()
	defer { cache.mutex.unlock() }
	for i, active in cache.preparing {
		if active == text {
			cache.preparing[i] = ''
			return
		}
	}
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
		pending := text in cache.preparing && cache.large.find(text) < 0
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
	return cache.large.find_lease(lease) >= 0
}

fn (mut cache PreloadedStylesheetSyntaxCache) publish_large_selectors(lease &PreloadedStylesheetRawLease,
	selectors &PreparedStyleRuleSelectors, mut storage platform.DetachedThreadScratch) {
	cache.mutex.lock()
	defer { cache.mutex.unlock() }
	index := cache.large.find_lease(lease)
	if index < 0 { return }
	bytes := storage.capacity()
	if cache.large.bytes + bytes > large_preloaded_stylesheet_arena_bytes { return }
	cache.large.bytes += bytes
	cache.large.entries[index].cache_bytes += bytes
	cache.large.entries[index].selectors = selectors
	cache.large.entries[index].selector_storage = storage
	storage = platform.DetachedThreadScratch{}
}

fn (mut cache PreloadedStylesheetSyntaxCache) publish_large_rule_payload(lease &PreloadedStylesheetRawLease,
	payload StylesheetRulePayload, mut storage platform.DetachedThreadScratch) {
	cache.mutex.lock()
	defer { cache.mutex.unlock() }
	index := cache.large.find_lease(lease)
	if index < 0 { return }
	bytes := storage.capacity()
	if cache.large.bytes + bytes > large_preloaded_stylesheet_arena_bytes { return }
	cache.large.bytes += bytes
	cache.large.entries[index].cache_bytes += bytes
	cache.large.entries[index].rule_payload = payload
	cache.large.entries[index].rule_storage = storage
	storage = platform.DetachedThreadScratch{}
}

fn (mut cache PreloadedStylesheetSyntaxCache) insert(entry PreloadedStylesheetSyntax) {
	large := entry.input.len > small_preloaded_stylesheet_source_bytes
	mut staged := entry
	staged.cache_bytes = staged.storage.capacity() + staged.selector_storage.capacity() + staged.rule_storage.capacity()
	if staged.raw_lease != unsafe { nil } {
		staged.cache_bytes += staged.raw_lease.storage.capacity()
	}
	limit := if large { large_preloaded_stylesheet_arena_bytes } else { small_preloaded_stylesheet_arena_bytes }
	if staged.cache_bytes > limit {
		staged.discard()
		return
	}
	mut discarded := [preloaded_stylesheet_syntax_slots]PreloadedStylesheetSyntax{}
	cache.mutex.lock()
	drop_count := if large {
		slots := if single_staged_sheet { 1 } else { preloaded_stylesheet_syntax_slots }
		cache.large.append_bounded(staged, slots, large_preloaded_stylesheet_arena_bytes, mut discarded)
	} else {
		cache.small.append_bounded(staged, preloaded_stylesheet_small_slots(), preloaded_stylesheet_small_budget, mut discarded)
	}
	cache.mutex.unlock()
	// A raw lease releases its reader under the same mutex.
	for index in 0 .. drop_count { discarded[index].discard() }
}

fn (mut sheets StagedStylesheets) append_bounded(entry PreloadedStylesheetSyntax, slots int, budget i64,
	mut discarded [preloaded_stylesheet_syntax_slots]PreloadedStylesheetSyntax) int {
	mut drop_count := 0
	for sheets.count - drop_count >= slots || sheets.bytes + entry.cache_bytes > budget {
		discarded[drop_count] = sheets.entries[drop_count]
		sheets.bytes -= discarded[drop_count].cache_bytes
		drop_count++
	}
	if drop_count > 0 { sheets.remove_entries(0, drop_count) }
	sheets.entries[sheets.count] = entry
	sheets.count++
	sheets.bytes += entry.cache_bytes
	return drop_count
}

fn preloaded_stylesheet_small_slots() int {
	return if retain_four_preloaded_stylesheet_slots { 4 } else { preloaded_stylesheet_syntax_slots }
}

fn (mut cache StagedStylesheets) remove_entries(index int, count int) {
	remaining := cache.count - count
	for i in index .. remaining {
		cache.entries[i] = cache.entries[i + count]
	}
	for i in remaining .. cache.count {
		cache.entries[i] = PreloadedStylesheetSyntax{}
	}
	cache.count = remaining
}

fn (mut sheets StagedStylesheets) claim(text string) ?PreloadedStylesheetSyntax {
	index := sheets.find(text)
	if index < 0 { return none }
	entry := sheets.entries[index]
	sheets.bytes -= entry.cache_bytes
	sheets.remove_entries(index, 1)
	return entry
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
	if text.len > small_preloaded_stylesheet_source_bytes { return cache.large.claim(text) }
	return cache.small.claim(text)
}

fn (mut cache PreloadedStylesheetSyntaxCache) release_unused() {
	cache.mutex.lock()
	mut small := cache.small
	mut large := cache.large
	cache.small = StagedStylesheets{}
	cache.large = StagedStylesheets{}
	cache.mutex.unlock()
	for i in 0 .. small.count { small.entries[i].discard() }
	for i in 0 .. large.count { large.entries[i].discard() }
}
