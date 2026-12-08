module css

import dom
import os

const disable_pseudo_subject_rule_index = os.getenv('VOX_DISABLE_PSEUDO_SUBJECT_RULE_INDEX') != ''
// Answer has_candidate_rule_for_pseudo_element() by scanning every bucket.
const disable_pseudo_candidate_index_lookup = os.getenv('VOX_DISABLE_PSEUDO_CANDIDATE_INDEX_LOOKUP') != ''
const disable_combined_pseudo_candidate_lookup = os.getenv('VOX_DISABLE_COMBINED_PSEUDO_CANDIDATE_LOOKUP') != ''
const retain_repeated_pseudo_candidate_preflight = os.getenv('VOX_RETAIN_REPEATED_PSEUDO_CANDIDATE_PREFLIGHT') == '1'
const use_sparse_pseudo_subject_index = os.getenv('VOX_USE_SPARSE_PSEUDO_SUBJECT_INDEX') == '1'
const pseudo_subject_type_count = int(PseudoElement.unknown) + 1

// Only caches with indexed pseudo rules allocate this table. Most lookups
// find an empty slot, so a direct nullable pointer also handles the miss.
@[heap]
struct PseudoSubjectRuleIndex {
mut:
	slots [pseudo_subject_type_count]&RuleCache
	sparse map[PseudoElement]&RuleCache
}

@[inline]
fn (cache &RuleCache) indexed_pseudo_subject_target(target PseudoElement) &RuleCache {
	index := cache.pseudo_subject_index_
	if index == unsafe { nil } { return unsafe { nil } }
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
		if use_sparse_pseudo_subject_index {
			cache.pseudo_subject_index_.sparse[target] = index
		} else {
			cache.pseudo_subject_index_.slots[int(target)] = index
		}
	}
	index.fold_id_and_class_name_case = cache.fold_id_and_class_name_case
	index.add_rule(rule, pseudo_element, contains_root)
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
