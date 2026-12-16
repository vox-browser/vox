@[has_globals]
module css

import dom
import os

const disable_static_has_descendants = os.getenv('VOX_DISABLE_STATIC_HAS_DESCENDANTS') != ''
const retain_static_has_descendant_walks = os.getenv('VOX_RETAIN_STATIC_HAS_DESCENDANT_WALKS') != ''
const retain_dynamic_has_where_arguments = os.getenv('VOX_RETAIN_DYNAMIC_HAS_WHERE_ARGUMENTS') != ''
const static_has_descendant_diagnostics = os.getenv('VOX_STATIC_HAS_DESCENDANT_DIAGNOSTICS') != ''
__global static_has_descendants_reported bool

// A single static descendant compound reads only each candidate element.
// Reuse the ordinary compound matcher without rebuilding the general relative
// matching context for every visited descendant. Pseudos, combinators and
// shadow/part matching keep their full traversal.
fn static_has_descendant_compound(selector Selector, shadow_host ?&dom.Element,
	context &MatchContext) ?CompoundSelector {
	if disable_static_has_descendants || shadow_host != none
		|| context.rule_shadow_root != none || context.slotted_element != none
		|| context.part_owning_parent != none || context.for_host_part_matching { return none }
	compounds := selector.compound_selectors()
	if compounds.len != 1 || compounds[0].combinator != .descendant { return none }
	if !static_has_simple_selectors(compounds[0].simple_selectors, 0) { return none }
	if static_has_descendant_diagnostics && !static_has_descendants_reported {
		static_has_descendants_reported = true
		eprintln('Vox has: matched static descendant compounds with unchanged traversal metadata')
	}
	return compounds[0]
}

// Class, id, type, universal and attribute selectors read only the element.
// So does :is()/:where() whose arguments are single such compounds, such as
// the `.x:where(*)` that stylex emits for specificity.
fn static_has_simple_selectors(simples []SimpleSelector, depth int) bool {
	for index in 0 .. simples.len {
		simple := unsafe { &simples[index] }
		if simple.type_ in [.class, .id, .tag_name, .universal, .attribute] { continue }
		if retain_dynamic_has_where_arguments || depth > 1 || simple.type_ != .pseudo_class { return false }
		pseudo := simple.pseudo_class()
		if pseudo.type_ !in [.is_, .where] || pseudo.argument_selector_list.selectors.len == 0 { return false }
		for argument in pseudo.argument_selector_list.selectors {
			argument_compounds := argument.compound_selectors()
			if argument_compounds.len != 1
				|| !static_has_simple_selectors(argument_compounds[0].simple_selectors, depth + 1) {
				return false
			}
		}
	}
	return true
}

@[heap]
struct StaticHasDescendantMemo {
mut:
	results map[u64]bool
}

// Whether any descendant of `node` matches `compound`. Within a style pass the
// answer for a node is the same for every anchor above it, so each node's
// subtree is walked once per compound instead of once per enclosing anchor.
// A reused answer was walked in the same order, stopping at the same first
// match, with the same has-scope marking.
fn has_static_matching_descendant(compound CompoundSelector, node &dom.Node,
	mut context MatchContext) bool {
	marking := context.inside_has_argument_match && context.collect_per_element_selector_involvement_metadata
	mut memo := unsafe { &StaticHasDescendantMemo(nil) }
	if !retain_static_has_descendant_walks && context.has_result_cache != unsafe { nil }
		&& compound.simple_selectors.len > 0 {
		key := u64(voidptr(compound.simple_selectors.data)) | u64(marking)
		mut cache := context.has_result_cache
		memo = cache.static_descendants_[key] or {
			created := &StaticHasDescendantMemo{}
			cache.static_descendants_[key] = created
			created
		}
	}
	return has_static_matching_descendant_in(compound, node, mut context, marking, memo)
}

fn has_static_matching_descendant_in(compound CompoundSelector, node &dom.Node,
	mut context MatchContext, marking bool, memo &StaticHasDescendantMemo) bool {
	for child in node.children {
		if element := child.as_element() {
			if marking {
				mut mutable_element := unsafe { &dom.Element(element) }
				mutable_element.set_in_has_scope(true)
			}
			if fast_matches_compound_selector(compound, element, none, mut context) { return true }
		}
		if child.children.len > 0 {
			if memo == unsafe { nil } {
				if has_static_matching_descendant_in(compound, child, mut context, marking, memo) { return true }
				continue
			}
			id := u64(child.unique_id())
			found := memo.results[id] or {
				result := has_static_matching_descendant_in(compound, child, mut context, marking, memo)
				mut writable := unsafe { memo }
				writable.results[id] = result
				result
			}
			if found { return true }
		}
	}
	return false
}

const retain_full_has_id_walk = os.getenv('VOX_RETAIN_FULL_HAS_ID_WALK') == '1'
__global has_id_subtree_hits u64

// For :has(#id descendant), try the indexed subtree before walking the
// entire anchor. A failed probe proves nothing (duplicate IDs, detached
// trees and quirks-mode case folding), so only a positive result is final.
// Style invalidation needs the original visitation order and scope marks.
fn has_indexed_descendant_match(selector Selector, anchor &dom.Element,
	shadow_host ?&dom.Element, mut context MatchContext, scope ?&dom.ParentNode) bool {
	if retain_full_has_id_walk || context.collect_per_element_selector_involvement_metadata
		|| shadow_host != none || context.rule_shadow_root != none || context.slotted_element != none
		|| context.part_owning_parent != none || context.for_host_part_matching { return false }
	compounds := selector.compound_selectors()
	if compounds.len != 2 || compounds[0].combinator != .descendant
		|| compounds[1].combinator != .descendant || compounds[0].simple_selectors.len != 1 {
		return false
	}
	first := &compounds[0].simple_selectors[0]
	if first.type_ != .id || !static_has_simple_selectors(compounds[1].simple_selectors, 0) {
		return false
	}
	document := anchor.document()
	if document == unsafe { nil } { return false }
	indexed := document.get_element_by_id(first.name().name) or { return false }
	if !indexed.as_node().is_descendant_of(anchor.as_node()) { return false }
	// Check the complete relative selector with the original anchor and scope.
	if !has_matching_descendant_for_relative(selector, indexed.as_node(), shadow_host,
		mut context, anchor, scope) { return false }
	if static_has_descendant_diagnostics {
		has_id_subtree_hits++
		if has_id_subtree_hits & (has_id_subtree_hits - 1) == 0 {
			eprintln('VOX_HAS_ID_SUBTREE hits=${has_id_subtree_hits}')
		}
	}
	return true
}
