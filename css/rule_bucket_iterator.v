@[has_globals]
module css

import dom
import os

const retain_empty_rule_index_walks = os.getenv('VOX_RETAIN_EMPTY_RULE_INDEX_WALKS') == '1'
const empty_rule_index_diagnostics = os.getenv('VOX_EMPTY_RULE_INDEX_DIAGNOSTICS') == '1'
__global skipped_rule_index_walks u64

// Skip key extraction only for an empty map. A present key whose bucket
// is empty still yields a value, as do the root and fallback stages.
@[inline]
fn skip_empty_rule_index(length int) bool {
	if length != 0 || retain_empty_rule_index_walks { return false }
	if empty_rule_index_diagnostics {
		skipped_rule_index_walks++
		if skipped_rule_index_walks & (skipped_rule_index_walks - 1) == 0 {
			eprintln('Vox CSS skipped empty indexes: ${skipped_rule_index_walks}')
		}
	}
	return true
}

// Borrow matching buckets one at a time. Read-only selector walks need neither
// an outer array of headers nor copies of the rule vectors. Keep the same
// class/id/tag/pseudo/root/attribute/fallback order as matching_rule_buckets().
struct RuleBucketIterator {
	cache   &RuleCache
	element dom.AbstractElement
mut:
	skip_empty_lists bool
	stage int
	index int
}

fn rule_bucket_iterator(cache &RuleCache, element dom.AbstractElement) RuleBucketIterator {
	// The caller keeps the cache alive for this synchronous traversal; a cache
	// allocated on its stack is just as valid as a retained stylesheet cache.
	return RuleBucketIterator{ cache: unsafe { cache }, element: element }
}

const keep_empty_rule_lists = os.getenv('VOX_KEEP_EMPTY_RULE_LISTS') == '1'
const trace_empty_rule_lists = os.getenv('VOX_TRACE_EMPTY_RULE_LISTS') == '1'

// Rule-only consumers cannot observe empty root or fallback lists.
// Bucket collection and callbacks still use the full iterator.
fn rule_match_iterator(cache &RuleCache, element dom.AbstractElement) RuleBucketIterator {
	mut iterator := rule_bucket_iterator(cache, element)
	iterator.skip_empty_lists = !keep_empty_rule_lists
	return iterator
}

fn (mut iterator RuleBucketIterator) next() ?[]&MatchingRule {
	cache := iterator.cache
	element := iterator.element.element()
	for {
		match iterator.stage {
			0 {
				if skip_empty_rule_index(cache.rules_by_class.len) {
					iterator.index = 0
					iterator.stage++
					continue
				}
				for iterator.index < element.classes.len {
					name := cache.selector_name_bucket_key(element.classes[iterator.index])
					iterator.index++
					if bucket := borrowed_string_rule_bucket(cache.rules_by_class, name) { return bucket }
				}
				iterator.stage++
				iterator.index = 0
			}
			1 {
				iterator.stage++
				if skip_empty_rule_index(cache.rules_by_id.len) {
					continue
				}
				if original := element.id() {
					name := cache.selector_name_bucket_key(original)
					if bucket := borrowed_string_rule_bucket(cache.rules_by_id, name) { return bucket }
				}
			}
			2 {
				iterator.stage++
				if skip_empty_rule_index(cache.rules_by_tag_name.len) {
					continue
				}
				name := element.lowercased_local_name()
				if bucket := borrowed_string_rule_bucket(cache.rules_by_tag_name, name) { return bucket }
			}
			3 {
				iterator.stage++
				if skip_empty_rule_index(cache.rules_by_pseudo_element.len) {
					continue
				}
				if pseudo := style_scope_pseudo_element_from_abstract_element(iterator.element) {
					if is_known_pseudo_element_type(pseudo) {
						if bucket := borrowed_pseudo_rule_bucket(cache.rules_by_pseudo_element, pseudo) { return bucket }
					}
				}
			}
			4 {
				iterator.stage++
				if iterator.skip_empty_lists && cache.root_rules.len == 0 {
					if trace_empty_rule_lists { eprintln('Vox skipped root check') }
					continue
				}
				if element.is_document_element() { return unsafe { cache.root_rules } }
			}
			5 {
				if skip_empty_rule_index(cache.rules_by_attribute_name.len) {
					iterator.stage++
					continue
				}
				if attrs := element.attributes_ {
					for iterator.index < attrs.attrs.len {
						name := rule_cache_attribute_bucket_name(attrs.attrs[iterator.index].name())
						iterator.index++
						if bucket := borrowed_string_rule_bucket(cache.rules_by_attribute_name, name) { return bucket }
					}
				}
				iterator.stage++
			}
			6 {
				iterator.stage++
				if iterator.skip_empty_lists && cache.other_rules.len == 0 {
					if trace_empty_rule_lists { eprintln('Vox skipped fallback list') }
					return none
				}
				return unsafe { cache.other_rules }
			}
			else { return none }
		}
	}
	return none
}
