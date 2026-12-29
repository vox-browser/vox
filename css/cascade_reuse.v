module css

import dom
import os
import platform

// The cascade ran again for every element: about 16% of the style pass on the
// archived github.com/vlang/v page, where 87% of elements match exactly the
// rules of an earlier element in the same custom property environment. The
// cascade reads only the matched rules (with their shadow roots and layers),
// the presentational hints, the inline style, a position-try override, the
// logical alias context, the pseudo-element and, through var() substitution,
// the custom property environment. Hint values for equal SVG attributes and
// var() results per environment are shared within a style batch, so equal
// inputs mean equal value objects. Within one batch the complete cascaded
// structure (every property's entry chain, its order and the presence bits)
// is kept by those inputs and replayed for later elements. Elements with an
// inline style or a position-try override, and cascades that substitute
// attr(), if(), inherit() or custom functions, are cascaded every time.
const disable_cascade_reuse = os.getenv('VOX_DISABLE_CASCADE_REUSE') != ''
const allocate_cascade_reuse_keys = os.getenv('VOX_ALLOCATE_CASCADE_REUSE_KEYS') != ''
const copy_cached_cascade_entries = os.getenv('VOX_COPY_CACHED_CASCADE_ENTRIES') == '1'
const scalar_cascade_scratch = os.getenv('VOX_SCALAR_CASCADE_SCRATCH') == '1'
const trace_cascade_scratch = os.getenv('VOX_TRACE_CASCADE_SCRATCH') == '1'
const scan_cascade_presence = os.getenv('VOX_SCAN_CASCADE_PRESENCE') == '1'
const trace_cascade_presence = os.getenv('VOX_TRACE_CASCADE_PRESENCE') == '1'
const cascade_reuse_limit = 4096

struct CascadeReuseHead {
	id    PropertyID
	index int
}

@[heap]
struct CascadeReuseEntry {
	key         []u64
	heads       []CascadeReuseHead
	chunks      []&CascadedPropertiesEntryChunk
	entry_count int
	free_index  int
	present     []u16
	presence_from_heads bool
	uses_var    bool
}

@[heap]
struct CascadeReuseCache {
mut:
	entries   map[u64]&CascadeReuseEntry
	recording bool
	blocked   bool
	uses_var  bool
}

const append_cascade_key = os.getenv('VOX_APPEND_CASCADE_KEY') == '1'
const trace_cascade_key = os.getenv('VOX_TRACE_CASCADE_KEY') == '1'

struct CascadeKeyWriter {
mut:
	words []u64
	offset int = -1
}

@[inline]
fn (mut key CascadeKeyWriter) word(value u64) {
	if key.offset < 0 {
		key.words << value
		return
	}
	key.words[key.offset] = value
	key.offset++
}

fn (mut key CascadeKeyWriter) rules(rules []ScopedMatchingRule) {
	key.word(u64(rules.len))
	for scoped in rules {
		key.word(u64(voidptr(scoped.rule)))
		key.word(if root := scoped.shadow_root { u64(voidptr(root)) } else { u64(0) })
	}
}

fn cascade_key_word_count(rules &MatchingRuleSet, hint_count int) int {
	// Five header words, two origin counts, the layer count and hint count.
	// Each layer adds its name hash, name length and rule count.
	mut count := 9 + 2 * (rules.user_agent_rules.len + rules.user_rules.len) + 3 * hint_count
	for layer in rules.author_rules {
		count += 3 + 2 * layer.rules.len
	}
	return count
}

fn cascade_reuse_hash(key []u64) u64 {
	mut hash := u64(0xcbf29ce484222325)
	for part in key {
		hash = (hash ^ part) * u64(0x100000001b3)
	}
	return hash
}

fn (s &StyleComputer) cascade_reuse_key(mut cascaded CascadedProperties, abstract_element dom.AbstractElement, did_match_any_pseudo_element_rules bool, mode ComputeStyleMode, matching_rule_set MatchingRuleSet, logical_alias_mapping_context ?LogicalAliasMappingContext, hints []StyleProperty) ?[]u64 {
	if disable_cascade_reuse || s.computed_property_page_batch_depth_ == 0 { return none }
	pseudo := abstract_element.pseudo_element()
	if pseudo == none && inline_style_for_abstract_element(abstract_element) != none { return none }
	if override := s.position_try_override_ {
		if voidptr(override.target.element()) == voidptr(abstract_element.element()) { return none }
	}
	mut arena := cascaded.scratch_arena_
	reuse_storage := !allocate_cascade_reuse_keys && arena != unsafe { nil }
	// Non-scratch callers keep the append path. A warm lease only needs
	// to enter its arena when it must grow the lookup buffer.
	size := if reuse_storage && !append_cascade_key {
		cascade_key_word_count(&matching_rule_set, hints.len)
	} else { 0 }
	allocate := reuse_storage && (size == 0 || size > cascaded.reuse_key_workspace_.cap)
	entry := if allocate { arena.enter() } else { platform.ArenaEntry{} }
	defer { if allocate { arena.leave(entry) } }
	mut key := CascadeKeyWriter{
		words: if reuse_storage && cascaded.reuse_key_workspace_.cap != 0 {
			cascaded.reuse_key_workspace_
		} else {
			[]u64{cap: if size > 64 { size } else { 64 }}
		}
	}
	key.words.clear()
	if size > 0 {
		// Every slot is written in order before the key can be read.
		unsafe { key.words.grow_len(size) }
		key.offset = 0
	}
	key.word(u64(mode))
	key.word(if did_match_any_pseudo_element_rules { u64(1) } else { u64(0) })
	key.word(if p := pseudo { u64(p) + 1 } else { u64(0) })
	key.word(if context := logical_alias_mapping_context {
		(u64(1) << 32) | (u64(context.writing_mode) << 8) | u64(context.direction)
	} else {
		u64(0)
	})
	key.word(if data := abstract_element.custom_property_data() { u64(voidptr(data)) } else { u64(0) })
	key.rules(matching_rule_set.user_agent_rules)
	key.rules(matching_rule_set.user_rules)
	key.word(u64(matching_rule_set.author_rules.len))
	for layer in matching_rule_set.author_rules {
		key.word(u64(layer.qualified_layer_name.hash()))
		key.word(u64(layer.qualified_layer_name.len))
		key.rules(layer.rules)
	}
	key.word(u64(hints.len))
	for hint in hints {
		key.word(u64(hint.property_id))
		key.word(u64(voidptr(hint.value)))
		key.word(u64(hint.important))
	}
	if size > 0 {
		assert key.offset == size
		if trace_cascade_key { eprintln('Vox cascade key words=${size} grow=${allocate}') }
	}
	// Snapshot storage clones these words before another lease can reuse them.
	if reuse_storage { cascaded.reuse_key_workspace_ = key.words }
	return key.words
}

// The cascade of compute_style_impl(), replayed from an earlier element with
// the same inputs within the style batch when possible.
fn (s &StyleComputer) compute_cascaded_values_reusing(mut cascaded_properties CascadedProperties, abstract_element dom.AbstractElement, did_match_any_pseudo_element_rules bool, mode ComputeStyleMode, matching_rule_set MatchingRuleSet, logical_alias_mapping_context ?LogicalAliasMappingContext) {
	hints := if abstract_element.pseudo_element() == none {
		s.cascade_presentational_hints(abstract_element, []PropertyID{})
	} else {
		[]StyleProperty{}
	}
	key := s.cascade_reuse_key(mut cascaded_properties, abstract_element, did_match_any_pseudo_element_rules, mode,
		matching_rule_set, logical_alias_mapping_context, hints) or {
		s.compute_cascaded_values_with_hints(mut cascaded_properties, abstract_element, did_match_any_pseudo_element_rules, mode, matching_rule_set, logical_alias_mapping_context, []PropertyID{}, hints)
		return
	}
	hash := cascade_reuse_hash(key)
	mut owner := unsafe { &StyleComputer(s) }
	if owner.cascade_reuse_ != unsafe { nil } {
		if entry := owner.cascade_reuse_.entries[hash] {
			if entry.key == key {
				replay_cascade(mut cascaded_properties, entry)
				if entry.uses_var {
					mut element := unsafe { &dom.Element(abstract_element.element()) }
					element.set_style_uses_var_css_function()
				}
				return
			}
		}
	}
	if owner.cascade_reuse_ == unsafe { nil } {
		owner.cascade_reuse_ = &CascadeReuseCache{}
	}
	mut cache := owner.cascade_reuse_
	// A nested style computation records its own cascade; keep this one's state.
	was_recording, was_blocked, did_use_var := cache.recording, cache.blocked, cache.uses_var
	cache.recording = true
	cache.blocked = false
	cache.uses_var = false
	s.compute_cascaded_values_with_hints(mut cascaded_properties, abstract_element, did_match_any_pseudo_element_rules, mode, matching_rule_set, logical_alias_mapping_context, []PropertyID{}, hints)
	blocked, uses_var := cache.blocked, cache.uses_var
	cache.recording, cache.blocked, cache.uses_var = was_recording, was_blocked || blocked, did_use_var || uses_var
	if blocked || cache.entries.len >= cascade_reuse_limit { return }
	mut index_arena := s.computed_property_page_index_arena()
	allocation := index_arena.enter()
	defer { index_arena.leave(allocation) }
	cache.entries[hash] = snapshot_cascade_impl(cascaded_properties, key, uses_var, !scan_cascade_presence)
}

// Called by resolve_cascade_declaration_value() for each substitution.
fn note_cascade_substitution(abstract_element dom.AbstractElement, unresolved UnresolvedStyleValue) {
	computer := batch_style_computer_for(abstract_element.element()) or { return }
	mut cache := computer.cascade_reuse_
	if cache == unsafe { nil } || !cache.recording { return }
	if !environment_substitution_applies(unresolved) { cache.blocked = true }
	if unresolved.includes_var_function() { cache.uses_var = true }
}

fn snapshot_cascade(cascaded &CascadedProperties, key []u64, uses_var bool) &CascadeReuseEntry {
	return snapshot_cascade_impl(cascaded, key, uses_var, false)
}

// Only the freshly computed cascade has a guaranteed one-to-one mapping
// between live heads and presence flags. Other callers can edit the public
// bitmap independently, so preserve its contents for general snapshots.
fn snapshot_cascade_impl(cascaded &CascadedProperties, key []u64, uses_var bool, from_heads bool) &CascadeReuseEntry {
	mut heads := []CascadeReuseHead{cap: cascaded.entry_heads_.active.len}
	for id in cascaded.entry_heads_.active {
		heads << CascadeReuseHead{id: id, index: cascaded.entry_heads_.get(id)}
	}
	chunk_count := (cascaded.allocated_entry_count_ + cascaded_property_entry_chunk_size - 1) / cascaded_property_entry_chunk_size
	mut chunks := []&CascadedPropertiesEntryChunk{cap: chunk_count}
	for index in 0 .. chunk_count {
		source := cascaded.entry_chunks_[index]
		chunks << &CascadedPropertiesEntryChunk{nodes: source.nodes}
	}
	mut present := []u16{}
	if !from_heads {
		for index, bit in cascaded.contained_properties_cache_ {
			if bit != 0 { present << u16(index) }
		}
	} else if trace_cascade_presence {
		eprintln('Vox cascade presence from heads=${heads.len}')
	}
	return &CascadeReuseEntry{
		key: key.clone()
		heads: heads
		chunks: chunks
		entry_count: cascaded.allocated_entry_count_
		free_index: cascaded.free_entry_index_
		present: present
		presence_from_heads: from_heads
		uses_var: uses_var
	}
}

// A scratch cascade keeps its own mutable heads and presence bits. Its
// entry chains can share the snapshot until a caller changes the cascade.
fn replay_cascade(mut cascaded CascadedProperties, entry &CascadeReuseEntry) {
	mut arena_entry := platform.ArenaEntry{}
	bulk := !scalar_cascade_scratch && cascaded.entry_heads_.active.len == 0
	entered := cascaded.scratch_arena_ != unsafe { nil }
		&& (!bulk || entry.heads.len > cascaded.entry_heads_.active.cap)
	if entered { arena_entry = cascaded.scratch_arena_.enter() }
	for index in entry.present {
		cascaded.contained_properties_cache_[int(index)] = 1
	}
	if bulk {
		cascaded.entry_heads_.restore_active(entry.heads, mut cascaded.contained_properties_cache_, entry.presence_from_heads)
		if trace_cascade_scratch { eprintln('Vox restored cascade heads=${entry.heads.len}') }
	} else {
		for head in entry.heads {
			cascaded.entry_heads_.set(head.id, head.index)
			if entry.presence_from_heads { cascaded.contained_properties_cache_[int(head.id)] = 1 }
		}
	}
	if entered { cascaded.scratch_arena_.leave(arena_entry) }
	if entry.entry_count == 0 { return }
	cascaded.owned_entry_chunks_ = cascaded.entry_chunks_
	cascaded.entry_chunks_ = entry.chunks
	cascaded.allocated_entry_count_ = entry.entry_count
	cascaded.free_entry_index_ = entry.free_index
	if copy_cached_cascade_entries { cascaded.make_entry_chunks_writable() }
}
