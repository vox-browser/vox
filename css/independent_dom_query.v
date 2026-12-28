@[has_globals]
module css

import dom
import os
import processmetrics

const retain_leaf_query_recursion = os.getenv('VOX_RETAIN_LEAF_QUERY_RECURSION') != ''
const leaf_query_diagnostics = os.getenv('VOX_LEAF_QUERY_DIAGNOSTICS') != ''

__global leaf_query_reported u8

fn report_leaf_query_skip(kind u8) {
	if !leaf_query_diagnostics || leaf_query_reported & kind != 0 { return }
	leaf_query_reported |= kind
	eprintln('Vox DOM query: skipped empty child recursion kind=${kind}')
}

// These selectors read only the candidate element. Establish the compound
// boundaries and matching context once per query rather than for every node.
// Keep the existing simple-selector matcher for namespaces, attribute operators,
// HTML/XML case rules and quirks-mode ID/class matching.
fn independent_query_compounds(selectors SelectorList) ?[]CompoundSelector {
	if selectors.selectors.len == 0 { return none }
	mut result := []CompoundSelector{cap: selectors.selectors.len}
	for selector in selectors.selectors {
		compounds := selector.compound_selectors()
		if compounds.len != 1 || compounds[0].combinator != .no_combinator
			|| compounds[0].simple_selectors.len == 0 { return none }
		for simple in compounds[0].simple_selectors {
			match simple.type_ {
				.tag_name, .universal, .id, .class, .attribute {}
				else { return none }
			}
		}
		result << compounds[0]
	}
	return result
}

fn independent_query_matches(element &dom.Element, compounds []CompoundSelector,
	mut context MatchContext) bool {
	for compound in compounds {
		if fast_matches_compound_selector(compound, element, none, mut context) {
			return true
		}
	}
	return false
}

// A selector list can skip a branch only if every subject requires a tag.
// Tags on the ancestor or sibling side of a combinator need not occur in
// that branch. The walk still uses exact matching for namespaces and case.
fn query_subject_tag_bits(selectors SelectorList) u64 {
	mut combined := u64(0)
	for selector in selectors.selectors {
		compounds := selector.compound_selectors()
		if compounds.len == 0 { return 0 }
		mut required := u64(0)
		for simple in compounds[compounds.len - 1].simple_selectors {
			if simple.type_ != .tag_name { continue }
			name := simple.qualified_name().name
			if !name.name.is_ascii() { return 0 }
			required = dom.tag_query_bit(name.lowercase_name)
			break
		}
		if required == 0 { return 0 }
		combined |= required
	}
	return combined
}

// Same-binary control: use the document's name history for document roots only.
const retain_document_only_absence_queries = os.getenv('VOX_RETAIN_DOCUMENT_ONLY_ABSENCE_QUERIES') != ''

const retain_attribute_query_walk = os.getenv('VOX_RETAIN_ATTRIBUTE_QUERY_WALK') == '1'
const trace_attribute_query_skip = os.getenv('VOX_TRACE_ATTRIBUTE_QUERY_SKIP') == '1'

// A document remembers names seen by every element insertion, including
// adoption and fragment insertion. An absent positive tag rules out a whole
// compound; removed elements only cause a harmless fallback to the live walk.
//
// The same history covers every connected root: each descendant of a
// connected element or shadow root is in the document's tree, and ran its
// insertion steps there when it, or a subtree containing it, was inserted.
// Lazy custom-element loaders ask every changed subtree for each pending tag
// name, almost always absent. Detached scopes retain their ordinary
// traversal: their descendants may never have been inserted anywhere.
fn independent_query_may_match_document(root &dom.Node, compounds []CompoundSelector) bool {
	if !root.is_document() && (retain_document_only_absence_queries || !root.is_connected()) {
		return true
	}
	document := root.document()
	for compound in compounds {
		mut tag_name := ''
		for simple in compound.simple_selectors {
			if simple.type_ == .tag_name {
				tag_name = simple.qualified_name().name.lowercase_name
				break
			}
		}
		mut possible := true
		for simple in compound.simple_selectors {
			if simple.type_ == .attribute && tag_name == '' && root.is_document()
				&& !retain_attribute_query_walk {
				name := simple.attribute().qualified_name.name.name
				if !document.may_have_attribute_name(name) {
					if trace_attribute_query_skip { eprintln('Vox absent query attribute: ${name}') }
					possible = false
					break
				}
			}
			if simple.type_ == .attribute && tag_name != ''
				&& !document.may_have_tag_attribute(tag_name, simple.attribute().qualified_name.name.name) {
				possible = false
				break
			}
			if simple.type_ == .class && !document.may_have_element_class(simple.name().name) {
				possible = false
				break
			}
			if simple.type_ == .tag_name
				&& !document.has_seen_element_local_name(simple.qualified_name().name.lowercase_name) {
				possible = false
				break
			}
		}
		if possible { return true }
	}
	return false
}

const retain_tag_walk = os.getenv('VOX_RETAIN_TAG_WALK') == '1'
const tag_walk_diagnostics = os.getenv('VOX_TAG_WALK_DIAGNOSTICS') == '1'

const retain_general_tag_queries = os.getenv('VOX_RETAIN_GENERAL_TAG_QUERIES') == '1'
const trace_direct_tag_queries = os.getenv('VOX_TRACE_DIRECT_TAG_QUERIES') == '1'

struct IndependentQueryFilter {
	compounds []CompoundSelector
	required_name string
	name_sufficient bool
}

// Branch bits include descendants and collisions. Reject only the current
// element here. When folding leaves the type selector unchanged, HTML and
// XML both require that exact local name (see selector_tag_name_matches).
fn independent_query_filter(compounds []CompoundSelector) IndependentQueryFilter {
	if !retain_tag_walk && compounds.len == 1 {
		for simple in compounds[0].simple_selectors {
			if simple.type_ != .tag_name { continue }
			qualified := simple.qualified_name()
			name := qualified.name
			if name.name == name.lowercase_name {
				// DOM queries have no stylesheet default namespace. A bare type
				// or *|type therefore needs only the local name checked below.
				direct := !retain_general_tag_queries && compounds[0].simple_selectors.len == 1
					&& qualified.namespace_type in [.default_, .any]
				return IndependentQueryFilter{compounds, name.name, direct}
			}
			break
		}
	}
	return IndependentQueryFilter{compounds, '', false}
}

fn (filter &IndependentQueryFilter) matches(element &dom.Element, mut context MatchContext) bool {
	if filter.required_name != '' && filter.required_name != element.local_name() {
		if tag_walk_diagnostics { eprintln('VOX_TAG_WALK skipped matcher for ${filter.required_name}') }
		return false
	}
	if filter.name_sufficient {
		if trace_direct_tag_queries { eprintln('Vox query: direct tag ${filter.required_name}') }
		return true
	}
	return independent_query_matches(element, filter.compounds, mut context)
}

fn independent_query_first_in(root &dom.Node, compounds []CompoundSelector, tag_bits u64,
	mut context MatchContext) ?&dom.Element {
	stage := if tag_bits != 0 {
		processmetrics.begin_thread_instruction_substage('dom_independent_tag_query')
	} else { processmetrics.ThreadInstructionSubstage{} }
	defer { stage.finish() }
	return independent_query_first_walk(root, independent_query_filter(compounds),
		if dom.retain_unpruned_tag_queries { u64(0) } else { tag_bits }, mut context)
}

fn independent_query_first_walk(root &dom.Node, filter &IndependentQueryFilter, tag_bits u64,
	mut context MatchContext) ?&dom.Element {
	for child in root.children {
		if !child.subtree_may_match_tag_query(tag_bits) { continue }
		if element := child.as_element() {
			if filter.matches(element, mut context) { return element }
		}
		// Matching above reads this child even when it has no descendants.
		// Avoid a recursive frame whose loop would immediately be empty.
		if retain_leaf_query_recursion || child.children.len > 0 {
			if found := independent_query_first_walk(child, filter, tag_bits, mut context) { return found }
		} else if leaf_query_diagnostics { report_leaf_query_skip(1) }
	}
	return none
}

fn independent_query_all_in(root &dom.Node, compounds []CompoundSelector, tag_bits u64,
	mut context MatchContext, mut result []&dom.Element) {
	stage := if tag_bits != 0 {
		processmetrics.begin_thread_instruction_substage('dom_independent_tag_query')
	} else { processmetrics.ThreadInstructionSubstage{} }
	defer { stage.finish() }
	independent_query_all_walk(root, independent_query_filter(compounds),
		if dom.retain_unpruned_tag_queries { u64(0) } else { tag_bits }, mut context, mut result)
}

fn independent_query_all_walk(root &dom.Node, filter &IndependentQueryFilter, tag_bits u64,
	mut context MatchContext, mut result []&dom.Element) {
	for child in root.children {
		if !child.subtree_may_match_tag_query(tag_bits) { continue }
		if element := child.as_element() {
			if filter.matches(element, mut context) { result << element }
		}
		if retain_leaf_query_recursion || child.children.len > 0 {
			independent_query_all_walk(child, filter, tag_bits, mut context, mut result)
		} else if leaf_query_diagnostics { report_leaf_query_skip(2) }
	}
}
