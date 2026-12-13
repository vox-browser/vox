@[has_globals]
module css

import dom
import os
import platform
import processmetrics

// General scope queries. querySelector() and querySelectorAll() with a
// selector list that is not made of independent compounds (a combinator,
// :not(), :has(), ...) returned to the DOM's own walk, which asked the
// selector hook about each element. Every question found the plan again by
// hashing the whole selector text, opened a scratch workspace, and tried
// each selector of the list. Observer libraries query with one list of all
// their selectors, several kilobytes long, after every DOM change.
//
// Walk once here instead. Outside quirks mode an element can only match a
// selector whose subject compound requires one of the element's classes, its
// ID, one of its attributes or its tag name, or requires none of them; the
// list is bucketed by that requirement the first time a plan is walked.
const retain_general_scope_walk = os.getenv('VOX_RETAIN_GENERAL_SCOPE_WALK') != ''
const retain_unpruned_general_tag_queries = os.getenv('VOX_RETAIN_UNPRUNED_GENERAL_TAG_QUERY_WALK') == '1'

__global general_scope_query_counts [2]u64

// General scope walks, and selector matches they attempted, in this process.
pub fn general_scope_query_statistics() (u64, u64) {
	return general_scope_query_counts[0], general_scope_query_counts[1]
}

// Indexes into a plan's selector list by the feature its subject requires.
@[heap]
struct QuerySubjectBuckets {
mut:
	by_class     map[string][]int
	by_id        map[string][]int
	by_attribute map[string][]int
	by_tag       map[string][]int
	other        []int
	// The by_attribute names when there are only a few: an element's
	// attribute names are compared with them directly, rejecting most by
	// length, instead of hashing each name for a map lookup.
	attribute_names   []string
	attribute_indexes [][]int
}

// Same-binary control: attribute buckets are always looked up by hash.
const retain_hashed_attribute_buckets = os.getenv('VOX_RETAIN_HASHED_ATTRIBUTE_BUCKETS') != ''
const direct_attribute_bucket_limit = 4

// `bucket` is a lower-case bucket name; query_bucket_name(name) == bucket.
fn attribute_name_is_bucket(name string, bucket string) bool {
	if name.len != bucket.len { return false }
	for index in 0 .. name.len {
		mut character := name[index]
		if character >= `A` && character <= `Z` { character += 32 }
		if character != bucket[index] { return false }
	}
	return true
}

// Names of HTML elements and their attributes are already lower case.
fn query_bucket_name(name string) string {
	for character in name {
		if character >= `A` && character <= `Z` { return name.to_lower() }
	}
	return name
}

fn query_subject_buckets(selectors SelectorList) &QuerySubjectBuckets {
	mut buckets := &QuerySubjectBuckets{}
	for index, selector in selectors.selectors {
		compounds := selector.compound_selectors()
		if compounds.len == 0 {
			buckets.other << index
			continue
		}
		subject := compounds[compounds.len - 1]
		mut id := ''
		mut class := ''
		mut attribute := ''
		mut tag := ''
		for simple in subject.simple_selectors {
			match simple.type_ {
				.id { if id == '' { id = simple.name().name } }
				.class { if class == '' { class = simple.name().name } }
				.attribute {
					if attribute == '' { attribute = simple.attribute().qualified_name.name.lowercase_name }
				}
				.tag_name { if tag == '' { tag = simple.qualified_name().name.lowercase_name } }
				else {}
			}
		}
		// The rarest requirement first: an ID, a class, an attribute, a tag name.
		if id != '' {
			buckets.by_id[id.clone()] << index
		} else if class != '' {
			buckets.by_class[class.clone()] << index
		} else if attribute != '' {
			buckets.by_attribute[attribute.clone()] << index
		} else if tag != '' {
			buckets.by_tag[tag.clone()] << index
		} else {
			buckets.other << index
		}
	}
	if !retain_hashed_attribute_buckets && buckets.by_attribute.len <= direct_attribute_bucket_limit {
		for name, indexes in buckets.by_attribute {
			buckets.attribute_names << name
			buckets.attribute_indexes << indexes
		}
	}
	return buckets
}

fn (plan &DocumentQueryPlan) subject_buckets() &QuerySubjectBuckets {
	if plan.buckets != unsafe { nil } { return plan.buckets }
	// The plan is kept for the document's lifetime; so are its buckets.
	mut scope := enter_document_query_storage(plan.storage)
	defer { scope.finish() }
	mut owner := unsafe { &DocumentQueryPlan(plan) }
	owner.buckets = query_subject_buckets(plan.selectors)
	return owner.buckets
}

struct GeneralScopeWalk {
	plan    &DocumentQueryPlan
	buckets &QuerySubjectBuckets
	scope   ?&dom.ParentNode
	// Quirks mode matches classes and IDs without regard to case: every
	// selector is a candidate there.
	bucketed bool
	first    bool
mut:
	nodes    []&dom.Node
	tag_bits u64
}

fn (walk &GeneralScopeWalk) any_matches(element &dom.Element, indexes []int) bool {
	for index in indexes {
		general_scope_query_counts[1]++
		mut context := MatchContext{has_result_cache: unsafe { nil }}
		if matches(walk.plan.selectors.selectors[index], element, none, mut context, none,
			walk.scope, .normal, none) {
			return true
		}
	}
	return false
}

fn (walk &GeneralScopeWalk) element_matches(element &dom.Element) bool {
	if !walk.bucketed {
		for index in 0 .. walk.plan.selectors.selectors.len {
			if walk.any_matches(element, [index]) { return true }
		}
		return false
	}
	buckets := walk.buckets
	if buckets.other.len > 0 && walk.any_matches(element, buckets.other) { return true }
	if buckets.by_id.len > 0 {
		if id := element.id() {
			if indexes := buckets.by_id[id] {
				if walk.any_matches(element, indexes) { return true }
			}
		}
	}
	if buckets.by_class.len > 0 {
		for class in element.classes {
			if indexes := buckets.by_class[class] {
				if walk.any_matches(element, indexes) { return true }
			}
		}
	}
	if buckets.attribute_names.len > 0 {
		if attributes := element.attributes_ {
			for attribute in attributes.attrs {
				for position, name in buckets.attribute_names {
					if attribute_name_is_bucket(attribute.local_name_, name)
						&& walk.any_matches(element, buckets.attribute_indexes[position]) {
						return true
					}
				}
			}
		}
	} else if buckets.by_attribute.len > 0 {
		if attributes := element.attributes_ {
			for attribute in attributes.attrs {
				if indexes := buckets.by_attribute[query_bucket_name(attribute.local_name_)] {
					if walk.any_matches(element, indexes) { return true }
				}
			}
		}
	}
	if buckets.by_tag.len > 0 {
		if indexes := buckets.by_tag[query_bucket_name(element.local_name())] {
			if walk.any_matches(element, indexes) { return true }
		}
	}
	return false
}

// Descendants in tree order; true once a first-match walk has its element.
fn (mut walk GeneralScopeWalk) visit(node &dom.Node) bool {
	for child in node.children {
		if !child.subtree_may_match_tag_query(walk.tag_bits) { continue }
		if element := child.as_element() {
			if walk.element_matches(element) {
				walk.nodes << child
				if walk.first { return true }
			}
		}
		if child.children.len > 0 && walk.visit(child) { return true }
	}
	return false
}

fn general_query_first(root &dom.Node, plan &DocumentQueryPlan) ?&dom.Element {
	buckets := plan.subject_buckets()
	general_scope_query_counts[0]++
	scratch := platform.begin_thread_scratch('general DOM query')
	defer { scratch.finish() }
	mut walk := GeneralScopeWalk{
		plan:     plan
		buckets:  buckets
		bucketed: true
		first:    true
	}
	if walk.visit_query(root) { return walk.nodes[0].as_element() }
	return none
}

// The elements below `root` matching a plan that needs the general matcher,
// or none when the DOM's own walk is requested.
fn general_scope_query(plan &DocumentQueryPlan, root &dom.ParentNode, first bool) ?[]&dom.Node {
	if retain_general_scope_walk || recompute_document_query_plans { return none }
	node := root.as_node()
	document := node.document()
	bucketed := document != unsafe { nil } && !document.in_quirks_mode()
	buckets := plan.subject_buckets()
	general_scope_query_counts[0]++
	scratch := platform.begin_thread_scratch('general DOM query')
	mut walk := GeneralScopeWalk{
		plan:     plan
		buckets:  buckets
		scope:    root
		bucketed: bucketed
		first:    first
	}
	walk.visit_query(node)
	scratch.leave()
	owned := walk.nodes.clone()
	scratch.finish()
	return owned
}

fn (mut walk GeneralScopeWalk) visit_query(root &dom.Node) bool {
	if !dom.retain_unpruned_tag_queries && !retain_unpruned_general_tag_queries {
		walk.tag_bits = walk.plan.subject_tag_bits
	}
	stage := if walk.plan.subject_tag_bits != 0 {
		processmetrics.begin_thread_instruction_substage('dom_general_tag_query')
	} else { processmetrics.ThreadInstructionSubstage{} }
	defer { stage.finish() }
	return walk.visit(root)
}
