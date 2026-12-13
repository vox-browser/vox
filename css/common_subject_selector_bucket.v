module css

import os

const disable_common_subject_selector_buckets = os.getenv('VOX_DISABLE_COMMON_SUBJECT_SELECTOR_BUCKETS') != ''

fn subject_bucket_name(simple &SimpleSelector) ?SimplifiedSelectorForBucketing {
	return match simple.type_ {
		.class, .id {
			SimplifiedSelectorForBucketing{ type_: simple.type_, name: simple.name().name }
		}
		.tag_name {
			SimplifiedSelectorForBucketing{ type_: .tag_name, name: simple.qualified_name().name.lowercase_name }
		}
		else { none }
	}
}

// Also a required attribute name, for the :is()/:where() subject buckets.
// Disjunctive subject masks keep only class, id and tag names.
fn common_subject_bucket_name(simple &SimpleSelector) ?SimplifiedSelectorForBucketing {
	if name := subject_bucket_name(simple) { return name }
	return subject_attribute_bucket(simple)
}

// A positive class/id/type in every alternative's subject compound is a
// necessary condition for :is() or :where() to match. Earlier compounds are
// ancestors or siblings and cannot supply a subject bucket. The full selector
// still performs matching, specificity and invalidation.
fn common_is_where_subject_bucket(selectors []Selector) ?SimplifiedSelectorForBucketing {
	if disable_common_subject_selector_buckets || selectors.len < 2 { return none }
	first := selectors[0].compound_selectors()
	if first.len == 0 { return none }
	subject := first[first.len - 1]
	for index := subject.simple_selectors.len - 1; index >= 0; index-- {
		candidate := common_subject_bucket_name(&subject.simple_selectors[index]) or { continue }
		mut common := true
		for alternative in selectors[1..] {
			compounds := alternative.compound_selectors()
			if compounds.len == 0 {
				common = false
				break
			}
			mut found := false
			simples := compounds[compounds.len - 1].simple_selectors
			for i in 0 .. simples.len {
				other := common_subject_bucket_name(&simples[i]) or { continue }
				if other.type_ == candidate.type_ && other.name == candidate.name {
					found = true
					break
				}
			}
			if !found {
				common = false
				break
			}
		}
		if common { return candidate }
	}
	return none
}
