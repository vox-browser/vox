// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause

// Translation of CSS/StyleSheetInvalidation.{h,cpp}.
@[has_globals]
module css

import dom
import os
import platform

// Same-binary control: pseudo-class-only rightmost compounds (YouTube's
// player sheet has `.x :not(:first-child)`) invalidate the whole document.
const retain_broad_filter_compound_invalidation = os.getenv('VOX_RETAIN_BROAD_FILTER_COMPOUND_INVALIDATION') != ''
// Same-binary control: a rightmost compound whose only feature is its type
// selector (`.ytp-button svg`) marks every element of that type.
const retain_tag_compound_style_sheet_invalidation = os.getenv('VOX_RETAIN_TAG_COMPOUND_STYLE_SHEET_INVALIDATION') != ''

const disable_generated_content_invalidation_match = os.getenv('VOX_DISABLE_GENERATED_CONTENT_MATCH') == '1'

// A selector whose rightmost compound selects only by type. YouTube's late
// player sheet has hundreds (`.ytp-x svg`, `.iv-card a`, `.caption-window h2`)
// whose ancestors do not exist on the home page; marking every svg, path, a
// and h2 for them restyled 1,591 elements. These elements are matched against
// the whole selector first.
struct StyleSheetTagInvalidationRule {
	selector             Selector
	style_sheet_for_rule ?&CSSStyleSheet
}

// Rules without a type that share their pseudo-class features (most are
// `:first-child`, `:last-child`, `:empty` or `:hover`): an element is tested
// for the features once per group.
struct StyleSheetPseudoClassRuleGroup {
	candidates dom.StyleInvalidationSet
mut:
	rules []StyleSheetTagInvalidationRule
}

struct StyleSheetPseudoElementInvalidationRule {
	anchor_set           InvalidationSet
	anchor_selector      ?Selector
	style_sheet_for_rule ?&CSSStyleSheet
}

struct StyleSheetTrailingUniversalInvalidationRule {
	anchor_set           InvalidationSet
	anchor_selector      ?Selector
	combinator           Combinator
	style_sheet_for_rule ?&CSSStyleSheet
}

struct StyleSheetInvalidationSet {
mut:
	invalidation_set                        InvalidationSet
	may_match_shadow_host                   bool
	may_match_light_dom_under_shadow_host   bool
	may_match_light_dom_outside_shadow_host bool
	pseudo_element_rules                    []StyleSheetPseudoElementInvalidationRule
	trailing_universal_rules                []StyleSheetTrailingUniversalInvalidationRule
	// Keyed by the local name of the rightmost type selector.
	tag_rules map[string][]StyleSheetTagInvalidationRule
	// Rightmost compounds of pseudo-classes only, such as `.x :first-child`,
	// grouped by their features.
	pseudo_class_groups      []StyleSheetPseudoClassRuleGroup
	pseudo_class_group_index map[string]int
}

struct StyleSheetAnchorInvalidationRule {
	anchor_set           InvalidationSet
	anchor_selector      ?Selector
	style_sheet_for_rule ?&CSSStyleSheet
}

struct ShadowRootStylesheetEffects {
mut:
	may_match_shadow_host                   bool
	may_match_light_dom_under_shadow_host   bool
	may_match_light_dom_outside_shadow_host bool
	may_affect_assigned_nodes_via_slots     bool
}

fn (effects ShadowRootStylesheetEffects) all_set() bool {
	return effects.may_match_shadow_host && effects.may_match_light_dom_under_shadow_host
		&& effects.may_match_light_dom_outside_shadow_host
		&& effects.may_affect_assigned_nodes_via_slots
}

fn selector_may_match_light_dom_under_shadow_host(selector Selector) bool {
	if selector.is_slotted() {
		return true
	}
	if !selector.contains_pseudo_class(.host) {
		return false
	}
	return selector.compound_selectors().len > 1
}

pub fn selector_text_may_match_light_dom_under_shadow_host(selector_text string) bool {
	selectors := parse_selector_with_parser(selector_text, map[string]bool{}) or { return false }
	if selectors.selectors.len != 1 {
		return false
	}
	return selector_may_match_light_dom_under_shadow_host(selectors.selectors[0])
}

fn pseudo_class_has_positive_selector_list_arguments(pseudo_class PseudoClass) bool {
	return pseudo_class in [.is_, .where]
}

fn simple_selector_may_match_shadow_host(simple_selector SimpleSelector) bool {
	if simple_selector.type_ != .pseudo_class {
		return false
	}
	pseudo_class := simple_selector.pseudo_class()
	if pseudo_class.type_ == .host {
		return true
	}
	if !pseudo_class_has_positive_selector_list_arguments(pseudo_class.type_) {
		return false
	}
	for selector in pseudo_class.argument_selector_list.selectors {
		if selector_may_match_shadow_host(selector) {
			return true
		}
	}
	return false
}

fn selector_may_match_shadow_host(selector Selector) bool {
	for compound_selector in selector.compound_selectors() {
		for simple_selector in compound_selector.simple_selectors {
			if simple_selector_may_match_shadow_host(simple_selector) {
				return true
			}
		}
	}
	return false
}

fn compound_selector_may_match_shadow_host(compound_selector CompoundSelector) bool {
	for simple_selector in compound_selector.simple_selectors {
		if simple_selector_may_match_shadow_host(simple_selector) {
			return true
		}
	}
	return false
}

fn simple_selector_may_match_light_dom_outside_shadow_host(simple_selector SimpleSelector) bool {
	if simple_selector.type_ != .pseudo_class {
		return false
	}
	pseudo_class := simple_selector.pseudo_class()
	if !pseudo_class_has_positive_selector_list_arguments(pseudo_class.type_) {
		return false
	}
	for selector in pseudo_class.argument_selector_list.selectors {
		if selector_may_match_light_dom_outside_shadow_host(selector) {
			return true
		}
	}
	return false
}

fn compound_selector_may_match_light_dom_outside_shadow_host(compound_selector CompoundSelector) bool {
	for simple_selector in compound_selector.simple_selectors {
		if simple_selector_may_match_light_dom_outside_shadow_host(simple_selector) {
			return true
		}
	}
	return false
}

fn selector_may_match_light_dom_outside_shadow_host(selector Selector) bool {
	compound_selectors := selector.compound_selectors()
	for i, compound_selector in compound_selectors {
		if compound_selector_may_match_light_dom_outside_shadow_host(compound_selector) {
			return true
		}
		if !compound_selector_may_match_shadow_host(compound_selector) {
			continue
		}
		for j := i + 1; j < compound_selectors.len; j++ {
			if compound_selectors[j].combinator in [.next_sibling, .subsequent_sibling] {
				return true
			}
		}
	}
	return false
}

pub fn selector_text_may_match_light_dom_outside_shadow_host(selector_text string) bool {
	selectors := parse_selector_with_parser(selector_text, map[string]bool{}) or { return false }
	if selectors.selectors.len != 1 {
		return false
	}
	return selector_may_match_light_dom_outside_shadow_host(selectors.selectors[0])
}

fn style_sheet_compound_is_universal_only(compound CompoundSelector) bool {
	if compound.simple_selectors.len == 0 {
		return false
	}
	return compound.simple_selectors.all(it.type_ == .universal)
}

// A rightmost compound of pseudo-class filters without a targetable feature,
// such as `:not(:first-child)`, selects a subset of what a universal compound
// selects there. Invalidating every element the combinator reaches from the
// anchor covers it. :host and pseudo-elements keep the broader paths.
fn style_sheet_compound_is_filter_only(compound CompoundSelector) bool {
	if compound.simple_selectors.len == 0 || retain_broad_filter_compound_invalidation {
		return false
	}
	return compound.simple_selectors.all(it.type_ == .universal
		|| (it.type_ == .pseudo_class && it.pseudo_class().type_ != .host))
}

fn style_sheet_compound_is_pseudo_element_only(compound CompoundSelector) bool {
	if compound.simple_selectors.len == 0 {
		return false
	}
	return compound.simple_selectors.all(it.type_ == .pseudo_element)
}

// :has() in the rightmost set filters by an element's previously recorded affected-by-:has() flags. Those flags
// are not set for a brand-new rule, so :has() alone cannot safely narrow stylesheet invalidation.
fn rightmost_set_has_targetable_features(rightmost_set InvalidationSet) bool {
	for property in rightmost_set.properties() {
		if property.type_ == .pseudo_class && property.pseudo_class == .has {
			continue
		}
		return true
	}
	return false
}

// Dependency plans built while projecting a compound are unused by stylesheet
// insertion. Keep those plans and selector adapters out of the document arena;
// only the final match properties must survive the projection.
// The features an element must have to match `compound`. Features inside
// :not() are ones a match lacks, so they cannot select candidates: with them,
// `.a ~ :not(.b)` targeted only elements with class b.
fn style_sheet_compound_invalidation_set(compound CompoundSelector) InvalidationSet {
	mut scratch := platform.begin_thread_scratch('stylesheet match projection')
	mut throwaway_data := StyleInvalidationData{}
	mut temporary := InvalidationSet{}
	exclude_not := if retain_broad_filter_compound_invalidation { ExcludePropertiesNestedInNotPseudoClass.no } else { ExcludePropertiesNestedInNotPseudoClass.yes }
	for simple_index in 0 .. compound.simple_selectors.len {
		simple := unsafe { &compound.simple_selectors[simple_index] }
		build_invalidation_sets_for_simple_selector(simple_selector_for_invalidation(simple), mut temporary, exclude_not, mut throwaway_data, .no)
	}
	scratch.leave()
	result := own_invalidation_match_set(&temporary)
	scratch.finish()
	return result
}

fn try_build_style_sheet_anchor_for_leading_compounds(compounds []CompoundSelector, style_sheet_for_rule ?&CSSStyleSheet) ?StyleSheetAnchorInvalidationRule {
	if compounds.len < 2 {
		return none
	}
	anchor_compounds := compounds[..compounds.len - 1].clone()
	rightmost_anchor := anchor_compounds[anchor_compounds.len - 1]
	anchor_set := style_sheet_compound_invalidation_set(rightmost_anchor)
	if !anchor_set.has_properties() {
		return none
	}
	anchor_selector := if anchor_compounds.len > 1 {
		?Selector(selector_from_compound_selectors(anchor_compounds))
	} else {
		?Selector(none)
	}
	return StyleSheetAnchorInvalidationRule{
		anchor_set: anchor_set
		anchor_selector: anchor_selector
		style_sheet_for_rule: style_sheet_for_rule
	}
}

fn extend_style_sheet_invalidation_set_with_style_rule(mut result StyleSheetInvalidationSet, style_rule &CSSRule) {
	mut mutable_rule := unsafe { &CSSRule(style_rule) }
	for selector in mutable_rule.absolutized_selectors().selectors {
		result.may_match_light_dom_under_shadow_host = result.may_match_light_dom_under_shadow_host
			|| selector_may_match_light_dom_under_shadow_host(selector)
		result.may_match_light_dom_outside_shadow_host = result.may_match_light_dom_outside_shadow_host
			|| selector_may_match_light_dom_outside_shadow_host(selector)
		result.may_match_shadow_host = result.may_match_shadow_host
			|| selector.contains_pseudo_class(.host)
		compounds := selector.compound_selectors()
		if compounds.len == 0 {
			continue
		}
		rightmost := compounds[compounds.len - 1]
		rightmost_set := style_sheet_compound_invalidation_set(rightmost)
		if rightmost_set_has_targetable_features(rightmost_set) {
			if result.add_matched_rule(rightmost_set, compounds.len, selector, style_rule) {
				continue
			}
			if key := style_sheet_compound_key_set(rightmost) {
				result.invalidation_set.include_all_from(key)
				continue
			}
			result.invalidation_set.include_all_from(rightmost_set)
			continue
		}
		// A bare structural-position pseudo can target boundary children. This runs only when the
		// rightmost set has no ordinary feature, so `.item:first-child` keeps targeting `.item` rather
		// than every first child in the tree.
		mut rightmost_has_structural_position_pseudo := false
		for simple in rightmost.simple_selectors {
			if simple.type_ == .pseudo_class
				&& simple.pseudo_class().type_ in [.first_child, .last_child, .only_child] {
				rightmost_has_structural_position_pseudo = true
				break
			}
		}
		if rightmost_has_structural_position_pseudo {
			mut structural_set := InvalidationSet{}
			for simple in rightmost.simple_selectors {
				if simple.type_ == .pseudo_class
					&& simple.pseudo_class().type_ in [.first_child, .last_child, .only_child] {
					structural_set.set_needs_invalidate_pseudo_class(css_pseudo_class_from_selector_pseudo_class(simple.pseudo_class().type_))
				}
			}
			// `.ytp-ad-grid-card-text__metadata__description :first-child`
			// would otherwise mark every first child in the document.
			if !result.add_matched_rule(structural_set, compounds.len, selector, style_rule) {
				result.invalidation_set.include_all_from(structural_set)
			}
			continue
		}
		if style_sheet_compound_is_pseudo_element_only(rightmost) {
			if anchor := try_build_style_sheet_anchor_for_leading_compounds(compounds, style_rule.parent_style_sheet) {
				result.pseudo_element_rules << StyleSheetPseudoElementInvalidationRule{
					anchor_set: anchor.anchor_set
					anchor_selector: anchor.anchor_selector
					style_sheet_for_rule: anchor.style_sheet_for_rule
				}
				continue
			}
		}
		if style_sheet_compound_is_universal_only(rightmost) || style_sheet_compound_is_filter_only(rightmost) {
			if anchor := try_build_style_sheet_anchor_for_leading_compounds(compounds, style_rule.parent_style_sheet) {
				result.trailing_universal_rules << StyleSheetTrailingUniversalInvalidationRule{
					anchor_set: anchor.anchor_set
					anchor_selector: anchor.anchor_selector
					combinator: rightmost.combinator
					style_sheet_for_rule: anchor.style_sheet_for_rule
				}
				continue
			}
		}
		result.invalidation_set.set_needs_invalidate_whole_subtree()
		return
	}
}

// Every top-level id, class and attribute selector of a compound must match,
// so any one of them selects a superset of its subjects. The union of all of
// them marks elements that have any one: for YouTube's player sheet,
// `.ytp-chrome-bottom[aria-hidden=true]` marked every aria-hidden icon on
// the home page. The key is an id, else a class, else an attribute.
// Pseudo-elements (::slotted() and ::part() select other elements), :host
// and :has() keep the union.
fn style_sheet_compound_key_set(compound CompoundSelector) ?InvalidationSet {
	if retain_tag_compound_style_sheet_invalidation { return none }
	mut best := -1
	mut best_rank := 0
	for index, simple in compound.simple_selectors {
		if simple.type_ == .pseudo_element { return none }
		if simple.type_ == .pseudo_class && simple.pseudo_class().type_ in [.host, .has] {
			return none
		}
		rank := match simple.type_ {
			.id { 3 }
			.class { 2 }
			.attribute { 1 }
			else { 0 }
		}
		if rank > best_rank {
			best_rank = rank
			best = index
		}
	}
	if best < 0 { return none }
	key := style_sheet_compound_invalidation_set(CompoundSelector{
		combinator: compound.combinator
		simple_selectors: [compound.simple_selectors[best]]
	})
	if !key.has_properties() || key.needs_invalidate_whole_subtree() { return none }
	return key
}

// A rightmost compound without a class, id or attribute selects by its type
// or by pseudo-classes that whole documents have (:first-child, :defined,
// :link, :hover's ancestors). Its candidates are matched against the whole
// selector first; the type, when there is one, is the cheaper key. A lone
// compound matches about every candidate anyway. Pseudo-elements, :has(),
// :host, :scope and @scope need context these probes do not supply; those
// rules keep marking by feature.
fn (mut result StyleSheetInvalidationSet) add_matched_rule(rightmost_set InvalidationSet, compound_count int, selector Selector, style_rule &CSSRule) bool {
	if retain_tag_compound_style_sheet_invalidation || compound_count < 2 { return false }
	properties := rightmost_set.properties()
	mut tag := ''
	for property in properties {
		match property.type_ {
			.tag_name {
				if property.value == '' || (tag != '' && tag != property.value) { return false }
				tag = property.value
			}
			.pseudo_class {}
			else { return false }
		}
	}
	if pseudo := selector.pseudo_element() {
		// Generated content belongs to the subject element. Match its
		// ancestors too, or e.g. .spinner div:after dirties every div.
		if disable_generated_content_invalidation_match || tag == ''
			|| pseudo.type_ !in [.before, .after] || selector.is_slotted()
			|| selector.has_part_pseudo_element() { return false }
	}
	if selector.contains_pseudo_class(.has) || selector.contains_pseudo_class(.host)
		|| selector.contains_pseudo_class(.scope) {
		return false
	}
	if _ := style_rule.parent_scope_rule() { return false }
	if tag != '' {
		mut rules := result.tag_rules[tag] or { []StyleSheetTagInvalidationRule{} }
		rules << StyleSheetTagInvalidationRule{
			selector: selector
			style_sheet_for_rule: style_rule.parent_style_sheet
		}
		result.tag_rules[tag] = rules
	} else {
		mut parts := properties.map('${int(it.type_)}:${it.value}:${int(it.pseudo_class)}')
		parts.sort()
		key := parts.join(' ')
		rule := StyleSheetTagInvalidationRule{
			selector: selector
			style_sheet_for_rule: style_rule.parent_style_sheet
		}
		if index := result.pseudo_class_group_index[key] {
			result.pseudo_class_groups[index].rules << rule
		} else {
			result.pseudo_class_group_index[key] = result.pseudo_class_groups.len
			result.pseudo_class_groups << StyleSheetPseudoClassRuleGroup{
				candidates: invalidation_set_to_dom(rightmost_set)
				rules: [rule]
			}
		}
	}
	return true
}

fn style_sheet_element_matches_rule(element &dom.Element, rule &StyleSheetTagInvalidationRule, shadow_host ?&dom.Element, rule_shadow_root ?&dom.ShadowRoot) bool {
	mut context := MatchContext{}
	if sheet := rule.style_sheet_for_rule {
		context.style_sheet_for_rule = unsafe { &CSSStyleSheet(sheet) }
	}
	if root := rule_shadow_root {
		context.rule_shadow_root = unsafe { &dom.ShadowRoot(root) }
	}
	pseudo := if target := rule.selector.target_pseudo_element() { ?PseudoElement(target.type_) } else { none }
	return matches(rule.selector, element, shadow_host, mut context, pseudo, none, .normal, none)
}

fn (result &StyleSheetInvalidationSet) has_matched_rules() bool {
	return result.tag_rules.len != 0 || result.pseudo_class_groups.len != 0
}

// Most elements of a document have no candidate rule. Selector matching
// needs a scratch scope; open it only for an element that has one.
fn style_sheet_element_matches_tag_rules(element &dom.Element, result &StyleSheetInvalidationSet, shadow_host ?&dom.Element, rule_shadow_root ?&dom.ShadowRoot) bool {
	tag_rules := if result.tag_rules.len != 0 {
		result.tag_rules[element.local_name()] or { []StyleSheetTagInvalidationRule{} }
	} else {
		[]StyleSheetTagInvalidationRule{}
	}
	mut first_group := -1
	for index in 0 .. result.pseudo_class_groups.len {
		if element.includes_properties_from_invalidation_set(result.pseudo_class_groups[index].candidates) {
			first_group = index
			break
		}
	}
	if tag_rules.len == 0 && first_group < 0 { return false }
	scratch := platform.begin_thread_scratch('stylesheet matched rule')
	defer { scratch.finish() }
	for index in 0 .. tag_rules.len {
		if style_sheet_element_matches_rule(element, &tag_rules[index], shadow_host, rule_shadow_root) {
			return true
		}
	}
	if first_group < 0 { return false }
	for index in first_group .. result.pseudo_class_groups.len {
		group := &result.pseudo_class_groups[index]
		if index != first_group
			&& !element.includes_properties_from_invalidation_set(group.candidates) {
			continue
		}
		for rule_index in 0 .. group.rules.len {
			if style_sheet_element_matches_rule(element, &group.rules[rule_index], shadow_host,
				rule_shadow_root) {
				return true
			}
		}
	}
	return false
}

// VOX_STYLE_SHEET_CHANGE_DIAGNOSTICS=1: one line per style sheet added to or
// removed from a list, with the number of elements its rules invalidated.
const style_sheet_change_diagnostics = os.getenv('VOX_STYLE_SHEET_CHANGE_DIAGNOSTICS') != ''

__global style_sheet_change_marked_elements u64

fn mark_style_sheet_invalidation_element(element &dom.Element) {
	if style_sheet_change_diagnostics { style_sheet_change_marked_elements++ }
	mut mutable_element := unsafe { &dom.Element(element) }
	mutable_element.set_needs_style_update(true)
}

fn report_style_sheet_change(action string, sheet &CSSStyleSheet, marked_before u64, outcome string) {
	if !style_sheet_change_diagnostics { return }
	eprintln('VOX_STYLE_SHEET_CHANGE action=${action} outcome=${outcome} marked=${style_sheet_change_marked_elements - marked_before} rules=${sheet.rules.length()} location=${sheet.base.location or { '' }}')
}

fn style_sheet_element_matches_anchor_rule(element &dom.Element, anchor_set InvalidationSet, anchor_selector ?Selector, style_sheet_for_rule ?&CSSStyleSheet, shadow_host ?&dom.Element, rule_shadow_root ?&dom.ShadowRoot) bool {
	// The converted property vector and selector context are synchronous probes.
	// Invalidation marking happens in the caller after this workspace retires.
	scratch := platform.begin_thread_scratch('stylesheet anchor match')
	defer { scratch.finish() }
	if !element.includes_properties_from_invalidation_set(invalidation_set_to_dom(anchor_set)) {
		return false
	}
	selector := anchor_selector or { return true }
	mut context := MatchContext{}
	if sheet := style_sheet_for_rule {
		context.style_sheet_for_rule = unsafe { &CSSStyleSheet(sheet) }
	}
	if root := rule_shadow_root {
		context.rule_shadow_root = unsafe { &dom.ShadowRoot(root) }
	}
	return matches(selector, element, shadow_host, mut context, none, none, .normal, none)
}

fn apply_style_sheet_trailing_universal_combinator(combinator Combinator, anchor &dom.Element, target_root &dom.Node) {
	match combinator {
		.immediate_child {
			for child in target_root.children_as_vector() {
				if element := child.as_element() {
					mark_style_sheet_invalidation_element(element)
				}
			}
		}
		.descendant {
			target_root.for_each_in_subtree(fn (node &dom.Node) dom.TraversalDecision {
				if element := node.as_element() {
					mark_style_sheet_invalidation_element(element)
				}
				return .@continue
			})
		}
		.next_sibling {
			if sibling := anchor.as_node().next_element_sibling() {
				mark_style_sheet_invalidation_element(sibling)
			}
		}
		.subsequent_sibling {
			mut sibling := anchor.as_node().next_element_sibling()
			for sibling != none {
				element := sibling or { break }
				mark_style_sheet_invalidation_element(element)
				sibling = element.as_node().next_element_sibling()
			}
		}
		.column {
			mut ancestor := ?&dom.Element(anchor)
			for ancestor != none {
				element := ancestor or { break }
				if element.is_html_element() && element.local_name() == 'table' {
					element.as_node().for_each_in_subtree(fn (node &dom.Node) dom.TraversalDecision {
						if cell := node.as_element() {
							if cell.is_html_element() && cell.local_name() in ['td', 'th'] {
								mark_style_sheet_invalidation_element(cell)
							}
						}
						return .@continue
					})
					break
				}
				ancestor = element.as_node().parent_element()
			}
		}
		.no_combinator {}
	}
}

fn invalidate_elements_matching_style_sheet_invalidation(root &dom.Node, result &StyleSheetInvalidationSet, shadow_host ?&dom.Element, rule_shadow_root ?&dom.ShadowRoot) {
	has_primary_set := result.invalidation_set.has_properties()
	has_anchor_rules := result.pseudo_element_rules.len > 0
		|| result.trailing_universal_rules.len > 0 || result.has_matched_rules()
	if !has_primary_set && !has_anchor_rules {
		return
	}
	if style_sheet_primary_invalidation_is_covered(root, result) {
		// Matching-node dirty marking also schedules repaint. Keep that side
		// effect once per sheet change while the full cascade covers the flags.
		mut document := unsafe { &dom.Document(root.document()) }
		document.set_needs_repaint_with_invalidation(.no)
		report_covered_style_sheet_invalidation(result)
		return
	}
	if !has_anchor_rules && rule_shadow_root == none && root.is_document()
		&& invalidate_sheet_class_candidates(root, result.invalidation_set) {
		return
	}
	// Decide once per document walk. A later class mutation can make the
	// same rule set relevant, so never prune the shared invalidation data.
	if root.is_document() && rule_shadow_root == none && result.tag_rules.len > 0
		&& !disable_sheet_tag_preflight && !sheet_tag_rules_possible(root.document(), result) {
		if style_sheet_change_diagnostics {
			eprintln('VOX_STYLE_SHEET_CHANGE action=skip-tag-probes tags=${result.tag_rules.len}')
		}
		remaining := StyleSheetInvalidationSet{
			...*result
			tag_rules: map[string][]StyleSheetTagInvalidationRule{}
		}
		invalidate_elements_matching_style_sheet_invalidation(root, &remaining, shadow_host, rule_shadow_root)
		return
	}
	if !has_anchor_rules && invalidate_sheet_tag_list(root, result.invalidation_set) {
		return
	}
	primary_dom_set := invalidation_set_to_dom(result.invalidation_set)
	invalidate_matching_style_sheet_subtree(root, result, has_primary_set, primary_dom_set,
		shadow_host, rule_shadow_root)
}

fn invalidate_matching_style_sheet_subtree(node &dom.Node, result &StyleSheetInvalidationSet,
	has_primary_set bool, primary_dom_set dom.StyleInvalidationSet, shadow_host ?&dom.Element,
	rule_shadow_root ?&dom.ShadowRoot) {
	if element := node.as_element() {
		if has_primary_set && !element.needs_style_update()
			&& element.includes_properties_from_invalidation_set(primary_dom_set) {
			mark_style_sheet_invalidation_element(element)
		}
		if result.has_matched_rules() && !element.needs_style_update()
			&& style_sheet_element_matches_tag_rules(element, result, shadow_host, rule_shadow_root) {
			mark_style_sheet_invalidation_element(element)
		}
		if !element.needs_style_update() {
			for rule in result.pseudo_element_rules {
				if style_sheet_element_matches_anchor_rule(element, rule.anchor_set,
					rule.anchor_selector, rule.style_sheet_for_rule, shadow_host, rule_shadow_root)
				{
					mark_style_sheet_invalidation_element(element)
					break
				}
			}
		}
		for rule in result.trailing_universal_rules {
			if style_sheet_element_matches_anchor_rule(element, rule.anchor_set,
				rule.anchor_selector, rule.style_sheet_for_rule, shadow_host, rule_shadow_root)
			{
				apply_style_sheet_trailing_universal_combinator(rule.combinator, element,
					element.as_node())
			}
		}
	}
	for child in node.children {
		invalidate_matching_style_sheet_subtree(child, result, has_primary_set, primary_dom_set,
			shadow_host, rule_shadow_root)
	}
}

fn style_sheet_slot_or_ancestor_needs_style_update(slot &dom.HTMLSlotElement, shadow_root &dom.ShadowRoot) bool {
	shadow_node := unsafe { &dom.Node(shadow_root) }
	mut current := ?&dom.Node(slot.HTMLElement.Element.as_node())
	for current != none {
		node := current or { break }
		if node == shadow_node {
			break
		}
		if node.needs_style_update() {
			return true
		}
		current = node.parent_node()
	}
	return false
}

fn invalidate_assigned_elements_for_dirty_style_sheet_slots(shadow_root &dom.ShadowRoot) {
	shadow_node := unsafe { &dom.Node(shadow_root) }
	invalidate_dirty_style_sheet_slot_subtree(shadow_node, shadow_root)
}

fn invalidate_dirty_style_sheet_slot_subtree(node &dom.Node, shadow_root &dom.ShadowRoot) {
	if node.is_html_slot_element() {
		slot := unsafe { &dom.HTMLSlotElement(node) }
		if style_sheet_slot_or_ancestor_needs_style_update(slot, shadow_root) {
			options := dom.AssignedNodesOptions{
				flatten: true
			}
			for assigned in slot.assigned_elements(options) {
				mark_style_sheet_invalidation_element(assigned)
			}
		}
	}
	for child in node.children {
		invalidate_dirty_style_sheet_slot_subtree(child, shadow_root)
	}
}

fn invalidate_root_for_style_sheet_change(root &dom.Node, result &StyleSheetInvalidationSet, reason dom.StyleInvalidationReason, force_broad_invalidation bool) {
	if force_broad_invalidation || result.invalidation_set.needs_invalidate_whole_subtree() {
		mut mutable_root := unsafe { &dom.Node(root) }
		mutable_root.invalidate_style(reason)
		if shadow_root := root.as_shadow_root() {
			root_shadow_node := unsafe { &dom.Node(shadow_root) }
			root_shadow_node.for_each_in_inclusive_subtree(fn (node &dom.Node) dom.TraversalDecision {
				if node.is_html_slot_element() {
					mark_style_sheet_invalidation_element(unsafe { &dom.Element(node) })
				}
				return .@continue
			})
			invalidate_assigned_elements_for_dirty_style_sheet_slots(shadow_root)
			if host := shadow_root.host() {
				if result.may_match_light_dom_outside_shadow_host {
					mut host_root := unsafe { &dom.Node(host.as_node().root()) }
					host_root.invalidate_style(reason)
				} else if result.may_match_light_dom_under_shadow_host {
					mut host_node := host.as_node()
					host_node.invalidate_style(reason)
				} else if result.may_match_shadow_host {
					mut host_node := host.as_node()
					host_node.invalidate_style(reason)
					mut shadow_node := unsafe { &dom.Node(root) }
					shadow_node.set_needs_style_update(true)
				}
			}
		}
		return
	}

	shadow_root := root.as_shadow_root()
	mut shadow_host := ?&dom.Element(none)
	if value := shadow_root {
		shadow_host = value.host()
	}
	invalidate_elements_matching_style_sheet_invalidation(root, result, shadow_host, shadow_root)
	if value := shadow_root {
		invalidate_assigned_elements_for_dirty_style_sheet_slots(value)
		if host := value.host() {
			if result.may_match_light_dom_outside_shadow_host {
				invalidate_elements_matching_style_sheet_invalidation(host.as_node().root(), result, host, value)
			} else if result.may_match_light_dom_under_shadow_host {
				invalidate_elements_matching_style_sheet_invalidation(host.as_node(), result, host, value)
			} else if result.may_match_shadow_host {
				mut host_or_shadow_tree_needs_update := host.includes_properties_from_invalidation_set(invalidation_set_to_dom(result.invalidation_set))
					|| (result.has_matched_rules() && style_sheet_element_matches_tag_rules(host, result, host, value))
				for rule in result.pseudo_element_rules {
					if style_sheet_element_matches_anchor_rule(host, rule.anchor_set, rule.anchor_selector, rule.style_sheet_for_rule, host, value) {
						host_or_shadow_tree_needs_update = true
						break
					}
				}
				if host_or_shadow_tree_needs_update {
					mark_style_sheet_invalidation_element(host)
					mut host_node := host.as_node()
					host_node.invalidate_style(reason)
					mut shadow_node := unsafe { &dom.Node(root) }
					shadow_node.set_needs_style_update(true)
				}
				for rule in result.trailing_universal_rules {
					if style_sheet_element_matches_anchor_rule(host, rule.anchor_set, rule.anchor_selector, rule.style_sheet_for_rule, host, value) {
						apply_style_sheet_trailing_universal_combinator(rule.combinator, host, host.as_node())
					}
				}
			}
		}
	}
}

fn invalidate_owners_for_inserted_style_rule(mut style_sheet CSSStyleSheet, style_rule &CSSRule, index u32, reason dom.StyleInvalidationReason) {
	note_style_sheet_content_mutation(style_sheet, .style_sheet_insert_rule)
	if !style_sheet.extend_media_memo_for_insert(style_rule) {
		style_sheet.did_match = none
	}
	for owner in style_sheet.owning_documents_or_shadow_roots {
		mut scope := css_style_scope_for_node(owner)
		scope.invalidate_rule_cache()
		if restored_tag_reset(style_sheet, owner, style_rule, index) { continue }
		if defer_sheet_insertions(style_sheet, owner, scope) { continue }
		mut invalidation := &StyleSheetInvalidationSet{}
		extend_style_sheet_invalidation_set_with_style_rule(mut invalidation, style_rule)
		invalidate_root_for_style_sheet_change(owner, invalidation, reason, false)
	}
}

fn invalidate_trees_affected_by_keyframes(root &dom.Node, include_host bool,
	include_light_dom_under_shadow_host bool, animation_names map[string]bool) {
	invalidate_elements_affected_by_inserted_keyframes_rule(root, animation_names)
	if shadow_root := root.as_shadow_root() {
		host := shadow_root.host() or { return }
		if include_host && include_light_dom_under_shadow_host {
			invalidate_elements_affected_by_inserted_keyframes_rule(host.as_node().root(),
				animation_names)
		} else if include_host || include_light_dom_under_shadow_host {
			invalidate_elements_affected_by_inserted_keyframes_rule(host.as_node(), animation_names)
		}
	}
}

fn style_value_references_animation_names(value StyleValue, animation_names map[string]bool) bool {
	if value is CustomIdentStyleValue {
		return value.custom_ident() in animation_names
	}
	if value is StringStyleValue {
		return value.string_value() in animation_names
	}
	if value !is StyleValueList {
		return false
	}
	list := value as StyleValueList
	for item in list.values() {
		if item is CustomIdentStyleValue && item.custom_ident() in animation_names {
			return true
		}
		if item is StringStyleValue && item.string_value() in animation_names {
			return true
		}
	}
	return false
}

fn computed_properties_reference_animation_names(computed &ComputedProperties, animation_names map[string]bool) bool {
	value := computed.property(.animation_name, .no) or { return false }
	typed := style_value_logic_from_dom(.animation_name, value) or { return false }
	return style_value_references_animation_names(typed, animation_names)
}

fn element_or_pseudo_references_animation_names(element &dom.Element, animation_names map[string]bool) bool {
	if placeholder := element.computed_properties_for_pseudo(none) {
		if computed := computed_properties_from_dom(placeholder) {
			if computed_properties_reference_animation_names(computed, animation_names) {
				return true
			}
		}
	}
	// Computed pseudo styles need not have layout nodes. The record map is
	// empty for most elements, so avoid probing every known pseudo on a miss.
	if element.pseudo_element_record_count() == 0 {
		return false
	}
	for pseudo := 0; pseudo < int(dom.PseudoElement.known_pseudo_element_count); pseudo++ {
		if placeholder := element.computed_properties_for_pseudo(pseudo) {
			if computed := computed_properties_from_dom(placeholder) {
				if computed_properties_reference_animation_names(computed, animation_names) {
					return true
				}
			}
		}
	}
	return false
}

fn invalidate_elements_affected_by_inserted_keyframes_rule(root &dom.Node, animation_names map[string]bool) {
	invalidate_animation_name_subtree(root, animation_names, root.is_document())
}

fn invalidate_animation_name_subtree(node &dom.Node, animation_names map[string]bool, include_shadow bool) {
	if element := node.as_element() {
		if element_or_pseudo_references_animation_names(element, animation_names) {
			mark_style_sheet_invalidation_element(element)
		}
		if include_shadow {
			if shadow_root := element.shadow_root() {
				invalidate_animation_name_subtree(unsafe { &dom.Node(shadow_root) },
					animation_names, true)
			}
		}
	}
	for child in node.children {
		invalidate_animation_name_subtree(child, animation_names, include_shadow)
	}
}

struct StyleSheetKeyframesInvalidationContext {
mut:
 names map[string]bool
}

fn invalidate_style_sheet_keyframes_rule(context voidptr, rule &CSSRule) {
	if rule.type_ != .keyframes { return }
	mut state := unsafe { &StyleSheetKeyframesInvalidationContext(context) }
	state.names[rule.keyframes_name()] = true
}

fn invalidate_root_for_keyframes_rules_in_sheet(root &dom.Node, sheet &CSSStyleSheet) {
	// A pending document-wide pass recomputes animation names in every attached
	// scope. Do not walk that tree again for each keyframes rule. A shadow root
	// can be disconnected or affect its host, so retain its targeted traversal.
	if root.is_document() && root.document().needs_full_style_update() {
		return
	}
	// Shadow-scoped keyframes can affect the host or its light DOM when another active rule in the
	// same scope assigns animation-name through :host or ::slotted(...). Mirror the per-rule fan-out.
	mut include_host := false
	mut include_light_dom_under_shadow_host := false
	if shadow_root := root.as_shadow_root() {
		effects := determine_shadow_root_style_sheet_effects(shadow_root)
		include_host = effects.may_match_shadow_host
		include_light_dom_under_shadow_host = effects.may_match_light_dom_under_shadow_host
	}
	mut state := StyleSheetKeyframesInvalidationContext{}
	sheet.for_each_effective_rule_with_context(.preorder, voidptr(&state),
		invalidate_style_sheet_keyframes_rule)
	// A growing sheet can contain hundreds of keyframes. Match their name
	// union in one tree traversal rather than traversing once for every rule.
	if state.names.len > 0 {
		invalidate_trees_affected_by_keyframes(root,include_host,include_light_dom_under_shadow_host,state.names)
	}
}

fn style_sheet_selector_may_affect_assigned_nodes_via_slot_inheritance(selector Selector, slots []&dom.Element, style_sheet &CSSStyleSheet, shadow_root &dom.ShadowRoot) bool {
	shadow_node := unsafe { &dom.Node(shadow_root) }
	for slot in slots {
		mut current := ?&dom.Node(slot.as_node())
		for current != none {
			node := current or { break }
			if node == shadow_node {
				break
			}
			if element := node.as_element() {
				mut context := MatchContext{}
				context.style_sheet_for_rule = unsafe { &CSSStyleSheet(style_sheet) }
				context.subject = unsafe { &dom.Element(element) }
				context.rule_shadow_root = unsafe { &dom.ShadowRoot(shadow_root) }
				if matches(selector, element, shadow_root.host(), mut context, none, none, .normal, none) {
					return true
				}
			}
			current = node.parent_node()
		}
	}
	return false
}

fn collect_style_sheet_slots(node &dom.Node, mut slots []&dom.Element) {
	if node.is_html_slot_element() {
		if element := node.as_element() { slots << element }
	}
	for child in node.children {
		collect_style_sheet_slots(child, mut slots)
	}
}

struct ShadowSheetEffectsContext {
	style_sheet &CSSStyleSheet
	shadow_root &dom.ShadowRoot
	slots       []&dom.Element
mut:
	effects ShadowRootStylesheetEffects
}

fn collect_shadow_sheet_rule_effects(context voidptr, rule &CSSRule) {
	mut state := unsafe { &ShadowSheetEffectsContext(context) }
	if rule.type_ == .position_try {
		// Named rules can be referenced by host, slotted and part styles from
		// another sheet. Their effect cannot be inferred from local selectors.
		state.effects.may_match_shadow_host = true
		state.effects.may_match_light_dom_under_shadow_host = true
		state.effects.may_match_light_dom_outside_shadow_host = true
		state.effects.may_affect_assigned_nodes_via_slots = true
		return
	}
	if state.effects.all_set() || rule.type_ != .style { return }
	mut mutable_rule := unsafe { &CSSRule(rule) }
	for selector in mutable_rule.absolutized_selectors().selectors {
		state.effects.may_match_shadow_host = state.effects.may_match_shadow_host
			|| selector.contains_pseudo_class(.host)
		state.effects.may_match_light_dom_under_shadow_host =
			state.effects.may_match_light_dom_under_shadow_host
			|| selector_may_match_light_dom_under_shadow_host(selector)
		state.effects.may_match_light_dom_outside_shadow_host =
			state.effects.may_match_light_dom_outside_shadow_host
			|| selector_may_match_light_dom_outside_shadow_host(selector)
		if !state.effects.may_affect_assigned_nodes_via_slots && state.slots.len > 0 {
			state.effects.may_affect_assigned_nodes_via_slots = style_sheet_selector_may_affect_assigned_nodes_via_slot_inheritance(selector,
				state.slots, state.style_sheet, state.shadow_root)
		}
		if state.effects.all_set() { break
		 }
	}
}

fn determine_shadow_root_style_sheet_effects_for_sheet(style_sheet &CSSStyleSheet, shadow_root &dom.ShadowRoot) ShadowRootStylesheetEffects {
	mut slots := []&dom.Element{}
	collect_style_sheet_slots(unsafe { &dom.Node(shadow_root) }, mut slots)
	state := ShadowSheetEffectsContext{
		style_sheet: style_sheet
		shadow_root: shadow_root
		slots:       slots
	}
	style_sheet.for_each_effective_rule_with_context(.preorder, voidptr(&state),
		collect_shadow_sheet_rule_effects)
	return state.effects
}

struct ShadowScopeEffectsContext {
	shadow_root &dom.ShadowRoot
mut:
	effects ShadowRootStylesheetEffects
}

fn collect_shadow_scope_sheet_effects(context voidptr, style_sheet &CSSStyleSheet) {
	mut state := unsafe { &ShadowScopeEffectsContext(context) }
	sheet_effects := determine_shadow_root_style_sheet_effects_for_sheet(style_sheet,
		state.shadow_root)
	state.effects.may_match_shadow_host = state.effects.may_match_shadow_host
		|| sheet_effects.may_match_shadow_host
	state.effects.may_match_light_dom_under_shadow_host =
		state.effects.may_match_light_dom_under_shadow_host
		|| sheet_effects.may_match_light_dom_under_shadow_host
	state.effects.may_match_light_dom_outside_shadow_host =
		state.effects.may_match_light_dom_outside_shadow_host
		|| sheet_effects.may_match_light_dom_outside_shadow_host
	state.effects.may_affect_assigned_nodes_via_slots =
		state.effects.may_affect_assigned_nodes_via_slots
		|| sheet_effects.may_affect_assigned_nodes_via_slots
}

fn determine_shadow_root_style_sheet_effects(shadow_root &dom.ShadowRoot) ShadowRootStylesheetEffects {
	state := ShadowScopeEffectsContext{
		shadow_root: shadow_root
	}
	scope := css_style_scope_for_shadow_root(shadow_root)
	style_scope_for_each_active_css_style_sheet_boundary_with_context(scope, voidptr(&state),
		collect_shadow_scope_sheet_effects)
	return state.effects
}

fn style_computer_shadow_root_may_match_host_callback(_ voidptr, shadow_root &dom.ShadowRoot) bool {
	return determine_shadow_root_style_sheet_effects(shadow_root).may_match_shadow_host
}

fn determine_shadow_root_style_sheet_effects_for_style_sheet(style_sheet &CSSStyleSheet) ShadowRootStylesheetEffects {
	mut effects := ShadowRootStylesheetEffects{}
	for owner in style_sheet.owning_documents_or_shadow_roots {
		shadow_root := owner.as_shadow_root() or { continue }
		sheet_effects := determine_shadow_root_style_sheet_effects_for_sheet(style_sheet, shadow_root)
		effects.may_match_shadow_host = effects.may_match_shadow_host
			|| sheet_effects.may_match_shadow_host
		effects.may_match_light_dom_under_shadow_host = effects.may_match_light_dom_under_shadow_host
			|| sheet_effects.may_match_light_dom_under_shadow_host
		effects.may_match_light_dom_outside_shadow_host = effects.may_match_light_dom_outside_shadow_host
			|| sheet_effects.may_match_light_dom_outside_shadow_host
		effects.may_affect_assigned_nodes_via_slots = effects.may_affect_assigned_nodes_via_slots
			|| sheet_effects.may_affect_assigned_nodes_via_slots
		if effects.all_set() {
			break
		}
	}
	return effects
}

fn invalidate_owners_for_modified_keyframes_rule(mut style_sheet CSSStyleSheet, keyframes_rule &CSSRule) {
	note_style_sheet_content_mutation(style_sheet, .style_sheet_insert_rule)
	style_sheet.did_match = none
	for owner in style_sheet.owning_documents_or_shadow_roots {
		mut scope := css_style_scope_for_node(owner)
		scope.invalidate_rule_cache()
		if owner.as_shadow_root() == none && owner.entire_subtree_needs_style_update() {
			continue
		}
		mut include_host := false
		mut include_light_dom_under_shadow_host := false
		if shadow_root := owner.as_shadow_root() {
			effects := determine_shadow_root_style_sheet_effects(shadow_root)
			include_host = effects.may_match_shadow_host
			include_light_dom_under_shadow_host = effects.may_match_light_dom_under_shadow_host
		}
		animation_name := keyframes_rule.keyframes_name()
		invalidate_trees_affected_by_keyframes(owner, include_host,
			include_light_dom_under_shadow_host, {animation_name:true})
	}
}

fn element_or_pseudo_references_animation_name(element &dom.Element,animation_name string) bool {
 return element_or_pseudo_references_animation_names(element,{animation_name:true})
}

const disable_sheet_tag_preflight = os.getenv('VOX_DISABLE_SHEET_TAG_PREFLIGHT') == '1'

// Only positive top-level classes are mandatory. Classes inside :not(),
// :is() and other functional selectors cannot disqualify a rule here.
fn sheet_tag_rules_possible(document &dom.Document, result &StyleSheetInvalidationSet) bool {
	for _, rules in result.tag_rules {
		for rule in rules {
			mut absent := false
			for compound in rule.selector.compound_selectors() {
				for simple in compound.simple_selectors {
					if simple.type_ == .class && !document.may_have_element_class(simple.name().name) {
						absent = true
						break
					}
				}
				if absent { break }
			}
			if !absent { return true }
		}
	}
	return false
}
