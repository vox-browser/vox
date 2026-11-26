module css

import hash.fnv1a
import os
import platform

const disable_deferred_source_reuse = os.getenv('VOX_DISABLE_DEFERRED_SOURCE_REUSE') != ''
const deferred_source_reuse_diagnostics = os.getenv('VOX_DEFERRED_SOURCE_REUSE_DIAGNOSTICS') != ''
const large_stylesheet_source_reuse_threshold = 128
const deferred_source_hash_prime = u64(1099511628211)

// The memo and its temporary source lists retire after conversion. Only
// exact spellings published into the stylesheet's owner may outlive it.
@[heap]
struct DeferredSourceMemo {
mut:
	arena   &platform.Arena
	entries map[u64][]DeferredPropertySource
	hits    int
	misses  int
}

fn new_deferred_source_memo() &DeferredSourceMemo {
	mut arena := platform.new_arena('deferred stylesheet source memo')
	entry := arena.enter()
	entries := map[u64][]DeferredPropertySource{}
	arena.leave(entry)
	return &DeferredSourceMemo{ arena: arena, entries: entries }
}

fn (mut memo DeferredSourceMemo) release() {
	if deferred_source_reuse_diagnostics {
		eprintln('VOX_DEFERRED_SOURCE_REUSE hits=${memo.hits} misses=${memo.misses}')
	}
	memo.arena.release()
}

fn deferred_source_hash(sources []DeferredPropertySource) u64 {
	mut hash := u64(sources.len)
	for source in sources {
		hash = (hash ^ fnv1a.sum64_string(source.name)) * deferred_source_hash_prime
		hash = (hash ^ fnv1a.sum64_string(source.text)) * deferred_source_hash_prime
		hash = (hash ^ u64(source.important)) * deferred_source_hash_prime
	}
	return hash
}

fn (mut parser RuleSelectorParser) share_deferred_property_sources(declarations []Declaration) []DeferredPropertySource {
	if parser.deferred_source_memo != unsafe { nil } {
		return parser.deferred_source_memo.sources(declarations)
	}
	return deferred_property_sources(declarations)
}

fn (mut memo DeferredSourceMemo) sources(declarations []Declaration) []DeferredPropertySource {
	entry := memo.arena.enter()
	source := deferred_property_sources(declarations)
	hash := deferred_source_hash(source)
	existing := memo.entries[hash] or { []DeferredPropertySource{} }
	memo.arena.leave(entry)
	if existing == source {
		memo.hits++
		return existing
	}
	memo.misses++
	mut owned := []DeferredPropertySource{cap: source.len}
	for item in source {
		owned << DeferredPropertySource{
			name: item.name.clone()
			text: item.text.clone()
			important: item.important
		}
	}
	// Always check the complete list before sharing it, even when the hash
	// matches. The lookup table can replace an entry without changing any
	// source lists already owned by rules.
	cache_entry := memo.arena.enter()
	memo.entries[hash] = owned
	memo.arena.leave(cache_entry)
	return owned
}
