@[has_globals]
module css

import dom
import os

const retain_attribute_bucket_candidates = os.getenv('VOX_RETAIN_ATTRIBUTE_BUCKET_CANDIDATES') != ''
const positional_attribute_pairs = os.getenv('VOX_POSITIONAL_ATTRIBUTE_PAIRS') != '0'
const trace_positional_attribute_pairs = os.getenv('VOX_TRACE_POSITIONAL_ATTRIBUTE_PAIRS') == '1'
const attribute_bucket_pair_diagnostics = os.getenv('VOX_ATTRIBUTE_BUCKET_PAIR_DIAGNOSTICS') != ''
// Walk every bucket rule's selector on each visit instead of reading the
// summary recorded when the rule entered its bucket.
const retain_live_attribute_bucket_selectors = os.getenv('VOX_RETAIN_LIVE_ATTRIBUTE_BUCKET_SELECTORS') != ''

__global attribute_bucket_pair_reported bool

struct AttributeBucketBytePairs {
mut:
	bits [16]u64
	ready bool
}

@[inline]
fn attribute_bucket_pair_hash(first u8, second u8) u32 {
	return (u32(selector_substring_fold_byte(first)) * 257
		+ u32(selector_substring_fold_byte(second)) * 17) & 1023
}

// AttributeBucketSummary is the selector part of
// attribute_bucket_rule_is_impossible() for one rule of an attribute bucket,
// recorded when the rule cache adds the rule. A shared adblock stylesheet puts
// hundreds of [href^=...] rules in one bucket, and walking each selector again
// for every link dominated style recalculation.
//
// Cached rules keep their selector storage: CSSOM edits replace a rule's
// selectors and rebuild the cache. A visit still compares the rule, its
// selector storage and its simple-selector array, and reads the live selector
// when any of them differs. Rule flags are read on every visit.
struct AttributeBucketSummary {
	rule             voidptr
	selector         voidptr
	simple_selectors voidptr
	first            u32
	last             u32
	// Zero when the selector's shape never proves a rule impossible.
	pattern_len int
	match_type AttributeMatchType
}

fn attribute_bucket_summary(rule &MatchingRule, name string) AttributeBucketSummary {
	mut summary := AttributeBucketSummary{
		rule:     voidptr(rule)
		selector: voidptr(rule.selector.data_)
	}
	compounds := rule.selector.compound_selectors()
	if compounds.len != 1 || compounds[0].combinator != .no_combinator { return summary }
	summary = AttributeBucketSummary{
		...summary
		simple_selectors: compounds[0].simple_selectors.data
	}
	mut pattern := ''
	mut operator := AttributeMatchType.has_attribute
	for index in 0 .. compounds[0].simple_selectors.len {
		simple := &compounds[0].simple_selectors[index]
		if simple.type_ !in [.tag_name, .universal, .id, .class, .attribute] { return summary }
		if simple.type_ != .attribute { continue }
		attribute := simple.attribute()
		if attribute.match_type != .has_attribute && attribute.value.len >= 2
			&& attribute.qualified_name.namespace_type in [.default_, .none]
			&& attribute.qualified_name.name.name == name {
			pattern = attribute.value
			operator = attribute.match_type
		}
	}
	if pattern.len < 2 { return summary }
	return AttributeBucketSummary{
		...summary
		first:       attribute_bucket_pair_hash(pattern[0], pattern[1])
		last:        attribute_bucket_pair_hash(pattern[pattern.len - 2], pattern[pattern.len - 1])
		pattern_len: pattern.len
		match_type: operator
	}
}

// Whether the summary still describes `rule`'s current selector storage.
@[inline]
fn (summary &AttributeBucketSummary) describes(rule &MatchingRule) bool {
	if summary.rule != voidptr(rule) || summary.selector != voidptr(rule.selector.data_) {
		return false
	}
	if summary.pattern_len == 0 { return true }
	compounds := rule.selector.compound_selectors()
	return compounds.len == 1 && compounds[0].simple_selectors.data == summary.simple_selectors
}

// Dynamic and scoped selectors can update involvement metadata even on
// a miss. Always pass those through to the ordinary matcher.
@[inline]
fn (summary &AttributeBucketSummary) rule_is_impossible(rule &MatchingRule, value string, mut pairs AttributeBucketBytePairs) bool {
	if summary.pattern_len < 2 || rule.scope_rule != none || rule.container_rule != none
		|| rule.slotted || rule.contains_part_pseudo_element || rule.contains_pseudo_element {
		return false
	}
	if summary.pattern_len > value.len { return true }
	return attribute_bucket_pairs_impossible(value, summary.pattern_len, summary.first, summary.last,
		summary.match_type, mut pairs)
}

// Anchored operators restrict the pattern to one window. Compare its folded
// boundary pairs there, leaving collisions and case sensitivity to matches().
@[inline]
fn attribute_bucket_pairs_impossible(value string, length int, first u32, last u32,
	operator AttributeMatchType, mut pairs AttributeBucketBytePairs) bool {
	if positional_attribute_pairs && operator in [.starts_with_string, .starts_with_segment,
		.ends_with_string, .exact_value_match] {
		start := if operator == .ends_with_string { value.len - length } else { 0 }
		end := start + length
		reject := (operator == .exact_value_match && length != value.len)
			|| (operator == .starts_with_segment && end < value.len && value[end] != `-`)
			|| attribute_bucket_pair_hash(value[start], value[start + 1]) != first
			|| attribute_bucket_pair_hash(value[end - 2], value[end - 1]) != last
		if trace_positional_attribute_pairs && reject
			&& !unordered_attribute_pairs_impossible(value, first, last, mut pairs) {
			eprintln('VOX_POSITIONAL_REJECT ${operator}')
		}
		return reject
	}
	return unordered_attribute_pairs_impossible(value, first, last, mut pairs)
}

@[inline]
fn unordered_attribute_pairs_impossible(value string, first u32, last u32, mut pairs AttributeBucketBytePairs) bool {
	if !pairs.ready {
		for i in 1 .. value.len {
			h := attribute_bucket_pair_hash(value[i - 1], value[i])
			pairs.bits[h >> 6] |= u64(1) << (h & 63)
		}
		pairs.ready = true
	}
	return pairs.bits[first >> 6] & (u64(1) << (first & 63)) == 0
		|| pairs.bits[last >> 6] & (u64(1) << (last & 63)) == 0
}

fn (mut cache RuleCache) push_attribute_bucket_rule(name string, rule &MatchingRule) {
	style_scope_push_rule(mut cache.rules_by_attribute_name, name, rule)
	mut summaries := cache.attribute_bucket_summaries_[name] or { []AttributeBucketSummary{} }
	summaries << attribute_bucket_summary(rule, name)
	cache.attribute_bucket_summaries_[name] = summaries
}

// The summaries recorded for one bucket; empty when they are not in use.
fn (cache &RuleCache) attribute_bucket_summaries(name string) []AttributeBucketSummary {
	if retain_live_attribute_bucket_selectors { return []AttributeBucketSummary{} }
	return cache.attribute_bucket_summaries_[name] or { []AttributeBucketSummary{} }
}

fn attribute_bucket_rule_is_impossible(rule &MatchingRule, name string, value string, mut pairs AttributeBucketBytePairs) bool {
	// Rebuild from the live selector when a cached summary is unavailable.
	summary := attribute_bucket_summary(rule, name)
	return summary.rule_is_impossible(rule, value, mut pairs)
}

fn style_scope_add_attribute_bucket_rules_to_run(style_computer &StyleComputer, abstract_element dom.AbstractElement, name string, rules []&MatchingRule, rule_root ?&dom.ShadowRoot, shadow_root ?&dom.ShadowRoot, element_shadow_root ?&dom.ShadowRoot, mut rules_to_run []ScopedMatchingRule) {
	style_scope_add_summarized_attribute_bucket_rules_to_run(style_computer, abstract_element, name,
		rules, []AttributeBucketSummary{}, rule_root, shadow_root, element_shadow_root, mut rules_to_run)
}

// `summaries` holds the bucket's recorded selector summaries in rule order.
// A bucket replaced or grown without them, or a summary of another rule or
// selector, uses the live selector walk.
fn style_scope_add_summarized_attribute_bucket_rules_to_run(style_computer &StyleComputer, abstract_element dom.AbstractElement, name string, rules []&MatchingRule, summaries []AttributeBucketSummary, rule_root ?&dom.ShadowRoot, shadow_root ?&dom.ShadowRoot, element_shadow_root ?&dom.ShadowRoot, mut rules_to_run []ScopedMatchingRule) {
	if retain_attribute_bucket_candidates || rules.len < 8
		|| style_scope_pseudo_element_from_abstract_element(abstract_element) != none {
		style_scope_add_rules_to_run(style_computer, abstract_element, rules, rule_root, shadow_root, element_shadow_root, mut rules_to_run)
		return
	}
	element := abstract_element.element()
	// Use the same qualified-name lookup as matches_attribute_in_namespace,
	// including duplicate namespace/name behavior. A bucket's triggering Attr
	// is not necessarily the one the ordinary matcher would read.
	attribute := element.get_attribute_node(name) or {
		style_scope_add_rules_to_run(style_computer, abstract_element, rules, rule_root, shadow_root, element_shadow_root, mut rules_to_run)
		return
	}
	value := attribute.value()
	if value.len > 512 {
		style_scope_add_rules_to_run(style_computer, abstract_element, rules, rule_root, shadow_root, element_shadow_root, mut rules_to_run)
		return
	}
	mut pairs := AttributeBucketBytePairs{}
	element_namespace_uri := element.namespace_uri()
	scope := rule_candidate_scope(style_computer, rule_root, shadow_root, element_shadow_root)
	summarized := summaries.len == rules.len
	for index, rule in rules {
		mut impossible := false
		summary := if summarized { unsafe { &summaries[index] } } else { unsafe { &AttributeBucketSummary(nil) } }
		if summary != unsafe { nil } && summary.describes(rule) {
			impossible = summary.rule_is_impossible(rule, value, mut pairs)
		} else {
			impossible = attribute_bucket_rule_is_impossible(rule, name, value, mut pairs)
		}
		if impossible {
			if attribute_bucket_pair_diagnostics && !attribute_bucket_pair_reported {
				attribute_bucket_pair_reported = true
				eprintln('Vox attribute candidates: rejected an absent required byte pair')
			}
			continue
		}
		// The same ordinary-element eligibility and scope checks as the shared
		// collector, without allocating a one-rule array for each survivor.
		if (rule.slotted || rule.contains_part_pseudo_element || !rule.contains_pseudo_element)
			&& style_scope_filter_namespace_rule(element_namespace_uri, rule) {
			style_scope_add_rule_in_scope(style_computer, rule, &scope, mut rules_to_run)
		}
	}
}
