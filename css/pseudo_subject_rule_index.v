@[has_globals]
module css

import dom
import os
import platform

const disable_pseudo_subject_rule_index = os.getenv('VOX_DISABLE_PSEUDO_SUBJECT_RULE_INDEX') != ''
// Answer has_candidate_rule_for_pseudo_element() by scanning every bucket.
const disable_pseudo_candidate_index_lookup = os.getenv('VOX_DISABLE_PSEUDO_CANDIDATE_INDEX_LOOKUP') != ''
const disable_combined_pseudo_candidate_lookup = os.getenv('VOX_DISABLE_COMBINED_PSEUDO_CANDIDATE_LOOKUP') != ''
const retain_repeated_pseudo_candidate_preflight = os.getenv('VOX_RETAIN_REPEATED_PSEUDO_CANDIDATE_PREFLIGHT') == '1'
const use_sparse_pseudo_subject_index = os.getenv('VOX_USE_SPARSE_PSEUDO_SUBJECT_INDEX') == '1'
const retain_pseudo_candidate_type_queries = os.getenv('VOX_RETAIN_PSEUDO_CANDIDATE_TYPE_QUERIES') == '1'
const pseudo_candidate_type_diagnostics = os.getenv('VOX_PSEUDO_CANDIDATE_TYPE_DIAGNOSTICS') == '1'
const direct_pseudo_bucket_bits = os.getenv('VOX_DIRECT_PSEUDO_BUCKET_BITS') != '0'
const skip_proven_pseudo_ancestry = os.getenv('VOX_SKIP_PROVEN_PSEUDO_ANCESTRY') != '0'
const trace_proven_pseudo_ancestry = os.getenv('VOX_TRACE_PROVEN_PSEUDO_ANCESTRY') == '1'
const trace_pseudo_bucket_bits = os.getenv('VOX_TRACE_PSEUDO_BUCKET_BITS') == '1'
const pseudo_subject_type_count = int(PseudoElement.unknown) + 1

__global (
	pseudo_candidate_type_skips u64
	pseudo_candidate_type_skips_reported u64
)

// Only caches with indexed pseudo rules allocate this table. Most lookups
// find an empty slot, so a direct nullable pointer also handles the miss.
@[heap]
struct PseudoSubjectRuleIndex {
mut:
	slots [pseudo_subject_type_count]&RuleCache
	sparse map[PseudoElement]&RuleCache
	types u64
	// A nonempty bucket keyed by the pseudo itself is visited for every
	// originating element. This says nothing about the final selector match.
	direct_types u64
	// A rule in the direct bucket with no ancestor compound always
	// survives the ancestor filter. Full selector matching still applies.
	ancestor_free_types u64
}

@[inline]
fn pseudo_candidate_type_bit(pseudo PseudoElement) u64 {
	return u64(1) << int(pseudo)
}

@[inline]
fn record_pseudo_candidate_type_skip() {
	if pseudo_candidate_type_diagnostics { pseudo_candidate_type_skips++ }
}

fn report_pseudo_candidate_type_skips() {
	if pseudo_candidate_type_diagnostics && pseudo_candidate_type_skips != pseudo_candidate_type_skips_reported {
		pseudo_candidate_type_skips_reported = pseudo_candidate_type_skips
		eprintln('Vox pseudo candidate types: skipped=${pseudo_candidate_type_skips}')
	}
}

@[inline]
fn (cache &RuleCache) indexed_pseudo_subject_target(target PseudoElement) &RuleCache {
	index := cache.pseudo_subject_index_
	if index == unsafe { nil } { return unsafe { platform.null_reference[RuleCache]() } }
	if use_sparse_pseudo_subject_index {
		return index.sparse[target] or { unsafe { nil } }
	}
	return index.slots[int(target)]
}

// Scope-built caches keep the same bucket order and MatchingRule identities,
// with an additional view for each terminal pseudo-element. A ::before query
// then looks up only buckets containing ::before selectors. Slot and part
// collection keep their separate scope-crossing paths.
fn (mut cache RuleCache) index_pseudo_subject_rule(rule &MatchingRule,
	pseudo_element ?PseudoElement, contains_root bool) {
	if disable_pseudo_subject_rule_index { return }
	cache.pseudo_subject_index_ready_ = true
	if rule.slotted || rule.contains_part_pseudo_element { return }
	// Matching uses the selector's terminal target; the coarse existence query
	// uses MatchingRule's recorded target. Keep both views for chained pseudos.
	mut terminal := ?PseudoElement(none)
	if rule.selector.data_ != unsafe { nil } {
		target := rule.selector.data_.pseudo_element
		if target != unsafe { nil } { terminal = target.type_ }
	}
	if target := terminal {
		cache.index_pseudo_subject_target(rule, pseudo_element, contains_root, target)
	}
	if recorded := rule.pseudo_element {
		if previous := terminal {
			if previous == recorded { return }
		}
		cache.index_pseudo_subject_target(rule, pseudo_element, contains_root, recorded)
	}
}

fn (mut cache RuleCache) index_pseudo_subject_target(rule &MatchingRule,
	pseudo_element ?PseudoElement, contains_root bool, target PseudoElement) {
	if cache.pseudo_subject_index_ == unsafe { nil } {
		cache.pseudo_subject_index_ = &PseudoSubjectRuleIndex{}
	}
	mut index := cache.indexed_pseudo_subject_target(target)
	if index == unsafe { nil } {
		index = RuleCache.new()
		cache.pseudo_subject_index_.types |= pseudo_candidate_type_bit(target)
		if use_sparse_pseudo_subject_index {
			cache.pseudo_subject_index_.sparse[target] = index
		} else {
			cache.pseudo_subject_index_.slots[int(target)] = index
		}
	}
	index.fold_id_and_class_name_case = cache.fold_id_and_class_name_case
	index.add_rule(rule, pseudo_element, contains_root)
	bit := pseudo_candidate_type_bit(target)
	if skip_proven_pseudo_ancestry && cache.pseudo_subject_index_.ancestor_free_types & bit == 0
		&& style_scope_selector_targets_pseudo_element(rule.selector, target)
		&& rule.selector.compound_selectors().len == 1 {
		if bucket := index.rules_by_pseudo_element[target] {
			if bucket.len > 0 && voidptr(bucket.last()) == voidptr(rule) {
				cache.pseudo_subject_index_.ancestor_free_types |= bit
			}
		}
	}
	if direct_pseudo_bucket_bits && cache.pseudo_subject_index_.direct_types & bit == 0 {
		if bucket := index.rules_by_pseudo_element[target] {
			if rule_cache_bucket_has_pseudo_element(bucket, target) {
				cache.pseudo_subject_index_.direct_types |= bit
			}
		}
	}
}

fn pseudo_subject_rule_cache_for_type(cache &RuleCache, pseudo PseudoElement) ?&RuleCache {
	if disable_pseudo_subject_rule_index || !cache.pseudo_subject_index_ready_ { return cache }
	index := cache.indexed_pseudo_subject_target(pseudo)
	if index == unsafe { nil } { return none }
	return index
}

fn pseudo_subject_rule_cache(cache &RuleCache, element dom.AbstractElement) ?&RuleCache {
	pseudo := style_scope_pseudo_element_from_abstract_element(element) or { return cache }
	return pseudo_subject_rule_cache_for_type(cache, pseudo)
}

// The scope builder adds each rule to its layer and to the combined index.
// Separately assembled layer caches still use the per-layer walk.
fn (caches &RuleCaches) combined_pseudo_candidate_index() ?&RuleCache {
	if disable_combined_pseudo_candidate_lookup || disable_pseudo_candidate_index_lookup
		|| !use_combined_author_matching() || caches.by_layer.len == 0
		|| caches.indexed_layer_count_ != caches.by_layer.len
		|| caches.main == unsafe { nil } || caches.all == unsafe { nil }
		|| !caches.all.pseudo_subject_index_ready_ {
		return none
	}
	return caches.all
}

// Scope-built indexes can prove a type is absent before any element-specific
// lookup. Manually populated caches still consult their live buckets.
fn (cache &RuleCache) pseudo_candidate_types() u64 {
	if cache.disjunctive_subject_masks_trusted_ && cache.pseudo_subject_index_ready_
		&& !disable_pseudo_subject_rule_index && !disable_pseudo_candidate_index_lookup {
		index := cache.pseudo_subject_index_
		return if index == unsafe { nil } { u64(0) } else { index.types }
	}
	if cache.rules_by_class.len == 0 && cache.rules_by_id.len == 0 && cache.rules_by_tag_name.len == 0
		&& cache.rules_by_pseudo_element.len == 0 && cache.root_rules.len == 0
		&& cache.rules_by_attribute_name.len == 0 && cache.other_rules.len == 0 {
		return 0
	}
	return ~u64(0)
}

struct PseudoCandidateRules {
mut:
	available bool
	types u64
	count int
	caches [3]&RuleCache
	cache_types [3]u64
}

// Resolve each origin's lookup once for the full pseudo-element batch. A
// layer without a combined index still needs the ordinary per-layer walk.
fn (scope &StyleScope) prepare_pseudo_candidate_rules() PseudoCandidateRules {
	mut rules := PseudoCandidateRules{available: true}
	for origin in [scope.author_rule_cache, scope.user_rule_cache, scope.user_agent_rule_cache]! {
		caches := origin or { continue }
		cache := if caches.by_layer.len == 0 {
			caches.main
		} else {
			caches.combined_pseudo_candidate_index() or { return PseudoCandidateRules{} }
		}
		types := cache.pseudo_candidate_types()
		if types == 0 { continue }
		rules.types |= types
		rules.caches[rules.count] = cache
		rules.cache_types[rules.count] = types
		rules.count++
	}
	return rules
}

const retain_selection_ancestor_walk = os.getenv('VOX_RETAIN_SELECTION_ANCESTOR_WALK') == '1'
const trace_selection_ancestors = os.getenv('VOX_TRACE_SELECTION_ANCESTORS') == '1'

const retain_generated_ancestor_walk = os.getenv('VOX_RETAIN_GENERATED_ANCESTOR_WALK') == '1'
const trace_generated_ancestors = os.getenv('VOX_TRACE_GENERATED_ANCESTORS') == '1'

// A descendant pseudo rule can put every element in its subject
// bucket. During a top-down update the ordinary matcher's ancestor filter
// is already populated. A definite miss can avoid constructing a style.
// Keep the coarse answer for queries and cross-scope matching.
fn (cache &RuleCache) pseudo_ancestors_possible(element dom.AbstractElement, pseudo PseudoElement,
	computer &StyleComputer) bool {
	origin := element.element()
	if origin.shadow_root() != none || origin.as_node().assigned_slot_internal() != none
		|| origin.as_node().root().is_shadow_root() {
		return true
	}
	selected := pseudo_subject_rule_cache_for_type(cache, pseudo) or { return true }
	mut buckets := rule_bucket_iterator(selected, element)
	quirks := computer.in_quirks_document()
	for {
		bucket := buckets.next() or { break }
		for rule in bucket {
			if style_scope_selector_targets_pseudo_element(rule.selector, pseudo)
				&& !computer.rejects_rule_with_ancestor_filter(rule, quirks) {
				return true
			}
		}
	}
	if pseudo == .selection {
		if trace_selection_ancestors { eprintln('Vox selection: no matching ancestors') }
	} else if trace_generated_ancestors {
		eprintln('Vox generated pseudo rejected ${pseudo}')
	}
	return false
}

fn (rules &PseudoCandidateRules) has_candidate(element dom.AbstractElement, pseudo PseudoElement,
	bit u64, computer &StyleComputer, ancestors_seeded bool) bool {
	for index in 0 .. rules.count {
		if rules.cache_types[index] & bit == 0 { continue }
		cache := rules.caches[index]
		if !cache.has_indexed_candidate_rule_for_pseudo_element(element, pseudo) { continue }
		if !ancestors_seeded { return true }
		filter := match pseudo {
			.selection { !retain_selection_ancestor_walk }
			.before, .after { !retain_generated_ancestor_walk }
			else { false }
		}
		if !filter { return true }
		subjects := cache.pseudo_subject_index_
		if subjects != unsafe { nil } && subjects.ancestor_free_types & bit != 0 {
			if trace_proven_pseudo_ancestry { eprintln('VOX_ANCESTOR_FREE ${pseudo}') }
			return true
		}
		if cache.pseudo_ancestors_possible(element, pseudo, computer) {
			return true
		}
	}
	return false
}
