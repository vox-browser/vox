@[has_globals]
module css

import os
import sync
import platform

const stylesheet_syntax_minimum_bytes = 4096
const stylesheet_token_payload_label = 'stylesheet token cache payload'
const stylesheet_token_cache_diagnostics = os.getenv('VOX_STYLESHEET_TOKEN_CACHE_DIAGNOSTICS') != ''

// Only context-free tokenizer input is shared. CSSRule, declarations, sheet
// owners, namespace state, URL resolution and media evaluation remain fresh.
@[heap]
struct StylesheetSyntaxEntry {
	input string
	values []ComponentValue
	nodes int
mut:
	last_used u64
	storage platform.DetachedThreadScratch
	retained_bytes i64
	borrowers int
	cached bool
}

struct StylesheetSyntaxBorrow {
	values []ComponentValue
	entry &StylesheetSyntaxEntry = unsafe { nil }
}

@[heap]
struct StylesheetSyntaxCache {
	max_entries int = 16
	max_source_bytes int = 1_048_576
	max_nodes int = 131_072
	max_retained_bytes i64 = 16 * 1_048_576
mut:
	mutex &sync.Mutex = sync.new_mutex()
	entries []&StylesheetSyntaxEntry
	source_bytes int
	nodes int
	retained_bytes i64
	serial u64
	conversion_seen_ []StylesheetConversionSeen
	conversion_seen_bytes_ int
}

__global stylesheet_syntax_cache_ = StylesheetSyntaxCache{}

// Completed stylesheets own their rules and any deferred component input.
// Active parsers hold their own leases while the cache drops its references.
fn (mut cache StylesheetSyntaxCache) release_unused() {
	cache.mutex.lock()
	defer { cache.mutex.unlock() }
	if stylesheet_token_cache_diagnostics && cache.retained_bytes > 0 {
		eprintln('Vox stylesheet tokens: dropping cache references to ${cache.retained_bytes} bytes across ${cache.entries.len} entries')
	}
	for index in 0 .. cache.entries.len {
		mut entry := cache.entries[index]
		cache.entries[index] = unsafe { nil }
		entry.drop_cache_reference()
	}
	cache.entries.clear()
	cache.source_bytes = 0
	cache.nodes = 0
	cache.retained_bytes = 0
	cache.conversion_seen_.clear()
	cache.conversion_seen_bytes_ = 0
}

pub fn release_unused_stylesheet_syntax() {
	stylesheet_syntax_cache_.release_unused()
	release_unused_stylesheet_rule_syntax()
}

fn stylesheet_syntax_node_count(values []ComponentValue) int {
	mut count := values.len
	for value in values {
		if value.is_block() { count += stylesheet_syntax_node_count(value.block().value) }
		else if value.is_function() { count += stylesheet_syntax_node_count(value.function().value) }
	}
	return count
}

// Caller holds mutex. A parser that keeps the result must acquire a lease.
fn (mut cache StylesheetSyntaxCache) find(input string) ?&StylesheetSyntaxEntry {
	for mut entry in cache.entries {
		if entry.input == input {
			cache.serial++
			entry.last_used = cache.serial
			return entry
		}
	}
	return none
}

fn (mut entry StylesheetSyntaxEntry) borrow() StylesheetSyntaxBorrow {
	$if prealloc {
		entry.borrowers++
		return StylesheetSyntaxBorrow{values: entry.values, entry: entry}
	}
	return StylesheetSyntaxBorrow{values: entry.values}
}

fn (mut entry StylesheetSyntaxEntry) retire_if_unused() {
	$if prealloc {
		if entry.cached || entry.borrowers != 0 { return }
		// The entry itself lives in this scope. Retire a local copy of its
		// handle so discard never writes into the released payload.
		mut storage := entry.storage
		storage.discard(stylesheet_token_payload_label)
	}
}

fn (mut entry StylesheetSyntaxEntry) drop_cache_reference() {
	entry.cached = false
	entry.retire_if_unused()
}

fn (mut cache StylesheetSyntaxCache) release(borrowed StylesheetSyntaxBorrow) {
	$if prealloc {
		if borrowed.entry == unsafe { nil } { return }
		cache.mutex.lock()
		defer { cache.mutex.unlock() }
		mut entry := borrowed.entry
		assert entry.borrowers > 0
		entry.borrowers--
		entry.retire_if_unused()
	}
}

fn (mut cache StylesheetSyntaxCache) evict_oldest() {
	mut oldest := 0
	for index, entry in cache.entries {
		if entry.last_used < cache.entries[oldest].last_used { oldest = index }
	}
	mut entry := cache.entries[oldest]
	cache.source_bytes -= entry.input.len
	cache.nodes -= entry.nodes
	cache.retained_bytes -= entry.retained_bytes
	last := cache.entries.len - 1
	cache.entries[oldest] = cache.entries[last]
	cache.entries.delete_last()
	entry.drop_cache_reference()
}

fn (mut cache StylesheetSyntaxCache) borrow(input string) StylesheetSyntaxBorrow {
	if input.len < stylesheet_syntax_minimum_bytes || input.len > cache.max_source_bytes
		|| cache.max_entries <= 0 {
		return StylesheetSyntaxBorrow{values: stylesheet_components_from_source(input)}
	}
	cache.mutex.lock()
	if mut entry := cache.find(input) {
		borrowed := entry.borrow()
		cache.mutex.unlock()
		return borrowed
	}
	cache.mutex.unlock()
	// Tokenization can service a cooperative UI checkpoint. Never hold the
	// cache lock across parsing or author/native reentry.
	scratch := platform.begin_thread_scratch(stylesheet_token_payload_label)
	owned_input := input.clone()
	values := stylesheet_components_from_source(owned_input)
	mut candidate := &StylesheetSyntaxEntry{
		input: owned_input
		values: values
		nodes: stylesheet_syntax_node_count(values)
	}
	candidate.storage = scratch.detach()
	candidate.retained_bytes = candidate.storage.capacity()
	cache.mutex.lock()
	defer { cache.mutex.unlock() }
	if mut existing := cache.find(input) {
		candidate.retire_if_unused()
		return existing.borrow()
	}
	if candidate.nodes <= cache.max_nodes && candidate.retained_bytes <= cache.max_retained_bytes {
		cache.store(mut candidate)
	}
	return candidate.borrow()
}

// Caller holds mutex. Only the index can grow into persistent V storage.
fn (mut cache StylesheetSyntaxCache) store(mut entry StylesheetSyntaxEntry) {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	for cache.entries.len > 0 && (cache.entries.len >= cache.max_entries
		|| cache.source_bytes + entry.input.len > cache.max_source_bytes
		|| cache.nodes + entry.nodes > cache.max_nodes
		|| cache.retained_bytes + entry.retained_bytes > cache.max_retained_bytes) {
		cache.evict_oldest()
	}
	if cache.entries.len == cache.entries.cap && !platform.arena_thread_is_current() {
		platform.retain_thread_allocations()
	}
	cache.serial++
	entry.last_used = cache.serial
	entry.cached = true
	cache.entries << entry
	cache.source_bytes += entry.input.len
	cache.nodes += entry.nodes
	cache.retained_bytes += entry.retained_bytes
}

fn stylesheet_parser_input(input string) ParserTokenStream {
	$if prealloc {
		// The plain parser can return rules that still reference its input.
		return ParserTokenStream{values: stylesheet_components_from_source(input)}
	}
	return ParserTokenStream{values: stylesheet_syntax_cache_.borrow(input).values}
}
