@[has_globals]
module css

import dom
import os
import processmetrics
import platform

const recompute_document_query_plans = os.getenv('VOX_RECOMPUTE_DOCUMENT_QUERY_PLANS') != ''
const document_query_plan_diagnostics = os.getenv('VOX_DOCUMENT_QUERY_PLAN_DIAGNOSTICS') != ''
__global document_query_plan_reported bool
__global plain_query_tag_counts [2]u64

fn note_plain_query_tag(descendants bool) {
	index := int(descendants)
	plain_query_tag_counts[index]++
	count := plain_query_tag_counts[index]
	if count & (count - 1) == 0 {
		eprintln('VOX_PLAIN_QUERY_TAG descendants=${descendants} count=${count}')
	}
}

// Only syntax belongs here. Match contexts, scope and DOM results remain local
// to each query so attribute changes, adoption and relational selectors stay live.
@[heap]
struct DocumentQueryPlan {
	selectors SelectorList
	independent ?[]CompoundSelector
	subject_tag_bits u64
	plain_tag SelectorName
	named_namespace bool
	matches_every_element bool
	storage &platform.RetainedArena = unsafe { nil }
	// Every simple selector compares a name, an ID or a class. Outside quirks
	// mode such a match allocates nothing and needs no scratch workspace.
	scalar bool
mut:
	// general_scope_query.v: the selector list by subject requirement, built
	// by the first general walk of this plan.
	buckets &QuerySubjectBuckets = unsafe { nil }
}

// Same-binary control: open a scratch workspace for every query, as before.
const retain_scalar_query_scratch = os.getenv('VOX_RETAIN_SCALAR_QUERY_SCRATCH') != ''
// Keep the original direct first-match walk available for comparisons.
const retain_unbucketed_first_query = os.getenv('VOX_RETAIN_UNBUCKETED_FIRST_QUERY') == '1'

const disable_plain_query_tags = os.getenv('VOX_DISABLE_PLAIN_QUERY_TAGS') == '1'

// A DOM query has no stylesheet default namespace. A single unqualified
// type selector therefore needs only the normal HTML/XML name comparison.
// Keep parsed spelling and case folding, never a matched node or result.
fn plain_query_tag(compounds ?[]CompoundSelector) SelectorName {
	if disable_plain_query_tags || recompute_document_query_plans { return SelectorName{} }
	list := compounds or { return SelectorName{} }
	if list.len != 1 || list[0].simple_selectors.len != 1 { return SelectorName{} }
	simple := &list[0].simple_selectors[0]
	if simple.type_ != .tag_name { return SelectorName{} }
	tag := simple.qualified_name()
	if tag.namespace_type !in [.default_, .any] { return SelectorName{} }
	return tag.name
}

fn independent_compounds_are_scalar(compounds ?[]CompoundSelector) bool {
	list := compounds or { return false }
	for compound in list {
		for simple in compound.simple_selectors {
			if simple.type_ !in [.tag_name, .universal, .id, .class] { return false }
		}
	}
	return true
}

fn (plan &DocumentQueryPlan) matches_without_workspace(document &dom.Document) bool {
	return plan.scalar && !retain_scalar_query_scratch && !recompute_document_query_plans
		&& document != unsafe { nil } && !document.in_quirks_mode()
}

// Whether every compound names a tag this document has never seen, so that
// no element below a connected root can match. Reads only names: the caller
// has not opened a workspace yet.
fn independent_query_tags_are_absent(root &dom.Node, compounds []CompoundSelector) bool {
	if retain_scalar_query_scratch || (!root.is_document()
		&& (retain_document_only_absence_queries || !root.is_connected())) {
		return false
	}
	document := root.document()
	for compound in compounds {
		mut absent := false
		for simple in compound.simple_selectors {
			if simple.type_ == .tag_name
				&& !document.has_seen_element_local_name(simple.qualified_name().name.lowercase_name) {
				absent = true
				break
			}
		}
		if !absent { return false }
	}
	return compounds.len > 0
}

fn (plan &DocumentQueryPlan) independent_compounds() ?[]CompoundSelector {
	if recompute_document_query_plans { return independent_query_compounds(plan.selectors) }
	if document_query_plan_diagnostics && !document_query_plan_reported {
		document_query_plan_reported = true
		eprintln('Vox document query: reused immutable selector classification')
	}
	return plan.independent
}

// Selector-matching entry points that the DOM needs (querySelector / matches / closest).
// These live in css because they need the selector parser and SelectorEngine. The callback bridge
// below lets the standard DOM APIs use them without creating a dom <-> css import cycle.

@[heap]
struct DocumentSelectorQueryState {
	storage &platform.RetainedArena = unsafe { nil }
mut:
	parsed  map[string]SelectorList
	invalid map[string]bool
	plans map[string]&DocumentQueryPlan
}

struct DocumentQueryStorageScope {
	persistent platform.ArenaEntry
mut:
	retained platform.RetainedArenaScope
}

fn enter_document_query_storage(storage &platform.RetainedArena) DocumentQueryStorageScope {
	if storage == unsafe { nil } {
		return DocumentQueryStorageScope{persistent: platform.enter_persistent()}
	}
	mut owner := unsafe { &platform.RetainedArena(storage) }
	return DocumentQueryStorageScope{
		persistent: platform.enter_persistent_if(false)
		retained: owner.enter_nested()
	}
}

fn (mut scope DocumentQueryStorageScope) finish() {
	scope.retained.finish()
	platform.leave_persistent(scope.persistent)
}

fn (mut state DocumentSelectorQueryState) query_plan(text string) ?&DocumentQueryPlan {
	if cached := state.plans[text] { return cached }
	selectors := state.parse(text) or { return none }
	mut scope := enter_document_query_storage(state.storage)
	defer { scope.finish() }
	independent := independent_query_compounds(selectors)
	plan := &DocumentQueryPlan{
		selectors: selectors
		independent: independent
		subject_tag_bits: query_subject_tag_bits(selectors)
		plain_tag: plain_query_tag(independent)
		storage: state.storage
		named_namespace: selector_list_contains_named_namespace(selectors)
		matches_every_element: selector_list_matches_every_element(selectors)
		scalar: independent_compounds_are_scalar(independent)
	}
	state.plans[text] = plan
	return plan
}

fn (mut state DocumentSelectorQueryState) parse(selector_text string) ?SelectorList {
	if selector_text in state.invalid {
		return none
	}
	if parsed := state.parsed[selector_text] {
		return parsed
	}
	// The document keeps parsed selectors for its lifetime. The first query
	// for a selector can come from a temporary scope, such as select sizing
	// inside a flex item's intrinsic layout probe. Use the document's owner
	// for the index and parser output.
	mut scope := enter_document_query_storage(state.storage)
	defer { scope.finish() }
	parsed := parse_owned_query_selector_list(selector_text) or {
		state.invalid[selector_text] = true
		return none
	}
	state.parsed[selector_text] = parsed
	return parsed
}

fn dom_selector_query_validate(target voidptr, selector_text string) bool {
	mut state := unsafe { &DocumentSelectorQueryState(target) }
	return state.parse(selector_text) != none
}

// DOM query APIs have no default namespace. A lone * or *|* therefore
// matches every element; |* remains restricted to the null namespace.
fn selector_list_matches_every_element(selectors SelectorList) bool {
	if selectors.selectors.len != 1 { return false }
	compounds := selectors.selectors[0].compound_selectors()
	if compounds.len != 1 || compounds[0].simple_selectors.len != 1 { return false }
	simple := compounds[0].simple_selectors[0]
	return simple.type_ == .universal
		&& simple.qualified_name().namespace_type in [.default_, .any]
}

fn selector_list_contains_named_namespace(selectors SelectorList) bool {
	for selector in selectors.selectors {
		for compound_selector in selector.compound_selectors() {
			for simple_selector in compound_selector.simple_selectors {
				if simple_selector.type_ in [.tag_name, .universal]
					&& simple_selector.qualified_name().namespace_type == .named {
					return true
				}
				if simple_selector.type_ == .attribute
					&& simple_selector.attribute().qualified_name.namespace_type == .named {
					return true
				}
				if simple_selector.type_ == .pseudo_class
					&& selector_list_contains_named_namespace(simple_selector.pseudo_class().argument_selector_list) {
					return true
				}
			}
		}
	}
	return false
}

fn dom_selector_query_contains_named_namespace(target voidptr, selector_text string) bool {
	mut state := unsafe { &DocumentSelectorQueryState(target) }
	plan := state.query_plan(selector_text) or { return false }
	if !recompute_document_query_plans { return plan.named_namespace }
	scratch := platform.begin_thread_scratch('DOM selector namespace check')
	defer { scratch.finish() }
	return selector_list_contains_named_namespace(plan.selectors)
}

// These compounds only read element names and attributes. Their matching
// vectors cannot escape the callback; parsed selectors keep document storage.
fn independent_element_matches(element &dom.Element, selectors SelectorList) ?bool {
	scratch := platform.begin_thread_scratch('independent element match')
	defer { scratch.finish() }
	compounds := independent_query_compounds(selectors) or { return none }
	mut context := MatchContext{has_result_cache: unsafe { nil }}
	return independent_query_matches(element, compounds, mut context)
}

fn dom_selector_query_matches(target voidptr, selector_text string, element &dom.Element, scoping_root &dom.ParentNode) bool {
	mut state := unsafe { &DocumentSelectorQueryState(target) }
	plan := state.query_plan(selector_text) or { return false }
	return element_matches_query_plan(element, plan, scoping_root)
}

fn dom_selector_query_matches_checked(target voidptr, selector_text string, element &dom.Element, scoping_root &dom.ParentNode) !bool {
	mut state := unsafe { &DocumentSelectorQueryState(target) }
	plan := state.query_plan(selector_text) or {
		return error('SyntaxError: Failed to parse selector')
	}
	// Match the shared DOM selector cache's namespace rejection without
	// allocating an opaque DOM selector list on this cached fast path.
	if plan.named_namespace {
		return error('SyntaxError: Failed to parse selector')
	}
	return element_matches_query_plan(element, plan, scoping_root)
}

fn element_matches_query_plan(element &dom.Element, plan &DocumentQueryPlan,
	scoping_root ?&dom.ParentNode) bool {
	if plan.matches_every_element { return true }
	if plan.plain_tag.name.len != 0 {
		if document_query_plan_diagnostics { note_plain_query_tag(false) }
		return selector_tag_name_matches(plan.plain_tag, element)
	}
	if !recompute_document_query_plans && plan.independent == none {
		return general_query_matches(element, plan.selectors, scoping_root)
	}
	if plan.matches_without_workspace(element.document()) {
		if compounds := plan.independent {
			mut context := MatchContext{has_result_cache: unsafe { nil }}
			return independent_query_matches(element, compounds, mut context)
		}
	}
	scratch := platform.begin_thread_scratch('independent query plan match')
	if compounds := plan.independent_compounds() {
		mut context := MatchContext{has_result_cache: unsafe { nil }}
		matched := independent_query_matches(element, compounds, mut context)
		scratch.finish()
		return matched
	}
	scratch.finish()
	return general_query_matches(element, plan.selectors, scoping_root)
}

// Parse/cache ownership is established by the caller before entering this
// workspace. A one-shot query publishes only its boolean; relational matching
// contexts and :has() memoization do not belong to the document's lifetime.
fn general_query_matches(element &dom.Element, selectors SelectorList,
	scoping_root ?&dom.ParentNode) bool {
	scratch := platform.begin_thread_scratch('general element match')
	defer { scratch.finish() }
	for selector in selectors.selectors {
		mut context := MatchContext{has_result_cache: unsafe { nil }}
		if matches(selector, element, none, mut context, none, scoping_root, .normal, none) {
			return true
		}
	}
	return false
}

fn dom_selector_scope_query(target voidptr, selector_text string, root &dom.ParentNode,
	first bool) ?[]&dom.Node {
	mut state := unsafe { &DocumentSelectorQueryState(target) }
	plan := state.query_plan(selector_text) or { return none }
	if plan.matches_every_element {
		mut nodes := []&dom.Node{}
		if first {
			if element := first_descendant_element(root.as_node()) {
				nodes << element.as_node()
			}
		} else {
			mut elements := []&dom.Element{}
			collect_descendant_elements(root.as_node(), mut elements)
			for element in elements { nodes << element.as_node() }
		}
		return nodes
	}
	if !recompute_document_query_plans {
		if compounds := plan.independent {
			if independent_query_tags_are_absent(root.as_node(), compounds) { return []&dom.Node{} }
		} else {
			return general_scope_query(plan, root, first)
		}
	}
	// Parsed selectors are document-owned. Only the independent matching walk
	// and its temporary vectors belong to this synchronous workspace.
	scratch := platform.begin_thread_scratch('independent DOM query')
	defer { scratch.finish() }
	compounds := plan.independent_compounds() or { return none }
	if !independent_query_may_match_document(root.as_node(), compounds) {
		scratch.leave()
		return []&dom.Node{}
	}
	mut context := MatchContext{has_result_cache: unsafe { nil }}
	mut nodes := []&dom.Node{}
	tag_bits := plan.subject_tag_bits
	if first {
		if element := independent_query_first_in(root.as_node(), compounds, tag_bits, mut context) {
			nodes << element.as_node()
		}
	} else {
		mut elements := []&dom.Element{}
		independent_query_all_in(root.as_node(), compounds, tag_bits, mut context, mut elements)
		for element in elements { nodes << element.as_node() }
	}
	scratch.leave()
	return nodes.clone()
}

pub fn install_document_selector_query_hook(document &dom.Document) {
	if hook := document.selector_query_hook() {
		if hook.validate == dom_selector_query_validate
			&& hook.matches == dom_selector_query_matches
			&& hook.matches_checked == dom_selector_query_matches_checked
			&& hook.contains_named_namespace == dom_selector_query_contains_named_namespace
			&& hook.scope_query == dom_selector_scope_query {
			return
		}
	}
	storage := document.native_storage()
	mut scope := enter_document_query_storage(storage)
	defer { scope.finish() }
	state := &DocumentSelectorQueryState{
		storage: storage
		parsed:  map[string]SelectorList{}
		invalid: map[string]bool{}
		plans: map[string]&DocumentQueryPlan{}
	}
	mut mutable_document := unsafe { &dom.Document(document) }
	mutable_document.set_selector_query_hook(dom.DocumentSelectorQueryHook{
		target:                   voidptr(state)
		uses_native_storage:      storage != unsafe { nil }
		validate:                 dom_selector_query_validate
		matches:                  dom_selector_query_matches
		matches_checked:          dom_selector_query_matches_checked
		contains_named_namespace: dom_selector_query_contains_named_namespace
		scope_query:              dom_selector_scope_query
	})
}

// A bridge presence probe needs neither a NodeList nor a second lookup in
// the DOM selector cache. A missing subject tag also rules out
// attribute selectors before opening a workspace. Keep namespace
// errors, quirks folding and scope-sensitive matches on the DOM path.
pub fn probe_selector_descendants(root &dom.Node, text string) ?bool {
	plan := document_query_plan(root.document(), text) or { return none }
	answer := plan.probe_first_descendant(root) or { return none }
	return answer.element != none
}

// Keep a valid miss separate from a parse error at the Web IDL boundary.
pub struct FirstSelectorMatch {
pub:
	element ?&dom.Element
}

// A resolved miss is distinct from a plan that needs the full matcher.
fn (plan &DocumentQueryPlan) probe_first_descendant(root &dom.Node) ?FirstSelectorMatch {
	if plan.named_namespace || recompute_document_query_plans { return none }
	compounds := plan.independent or { return none }
	if root.children.len == 0 || (!dom.retain_unpruned_tag_queries
		&& !root.subtree_may_match_tag_query(plan.subject_tag_bits)) {
		return FirstSelectorMatch{}
	}
	if !plan.matches_without_workspace(root.document()) { return none }
	if plan.plain_tag.name.len != 0 {
		if document_query_plan_diagnostics { note_plain_query_tag(true) }
		if (root.is_document() || (!retain_document_only_absence_queries && root.is_connected()))
			&& !root.document().has_seen_element_local_name(plan.plain_tag.lowercase_name) {
			return FirstSelectorMatch{}
		}
	} else if !independent_query_may_match_document(root, compounds) { return FirstSelectorMatch{} }
	mut context := MatchContext{has_result_cache: unsafe { nil }}
	return FirstSelectorMatch{element: independent_query_first_in(root, compounds,
		plan.subject_tag_bits, mut context)}
}

pub fn checked_query_selector(root &dom.Node, text string) !FirstSelectorMatch {
	document := root.document()
	plan := document_query_plan(document, text) or {
		return error('SyntaxError: Failed to parse selector')
	}
	if plan.named_namespace { return error('SyntaxError: Failed to parse selector') }
	if plan.matches_every_element {
		return FirstSelectorMatch{element: first_descendant_element(root)}
	}
	if answer := plan.probe_first_descendant(root) { return answer }
	if !recompute_document_query_plans {
		if compounds := plan.independent {
			if independent_query_tags_are_absent(root, compounds) { return FirstSelectorMatch{} }
			return FirstSelectorMatch{element: independent_first_with_workspace(root, plan)}
		}
	}
	// Use the receiver as the scoping root, including for fragments and :scope.
	parent := unsafe { &dom.ParentNode(root) }
	return FirstSelectorMatch{element: parent.query_selector(text)}
}

// The error Element.matches() reports for a selector that does not parse,
// without matching anything.
pub fn require_document_selector(document &dom.Document, selector_text string) ! {
	_ = document_query_plan(document, selector_text) or {
		return error('SyntaxError: Failed to parse selector')
	}
}

// Whether every compound of a valid query selector names an element tag that
// `document` has never seen: then nothing below the document or any connected
// root matches it (independent_query_tags_are_absent), until the document's
// local name history gains that name.
pub fn document_selector_absent_by_name_history(document &dom.Document, selector_text string) bool {
	plan := document_query_plan(document, selector_text) or { return false }
	compounds := plan.independent_compounds() or { return false }
	return independent_query_tags_are_absent(document.as_node(), compounds)
}

fn parse_query_selector_list(selector_text string) ?SelectorList {
	return parse_selector_with_parser(selector_text, map[string]bool{})
}

fn parse_owned_query_selector_list(selector_text string) ?SelectorList {
	$if prealloc {
		work := platform.begin_thread_scratch('DOM selector parse')
		defer { work.finish() }
		parsed := parse_query_selector_list(selector_text) or { return none }
		work.leave()
		return own_prepared_selector_list(parsed)
	}
	return parse_query_selector_list(selector_text.clone())
}

// CSS-side callers and the DOM callback bridge belong to the same document.
// Share their immutable parsed selectors, while each match still reads live
// element state and creates its own relational matching context.
fn document_query_selector_list(document &dom.Document, selector_text string) ?SelectorList {
	plan := document_query_plan(document, selector_text) or { return none }
	return plan.selectors
}

fn document_query_plan(document &dom.Document, selector_text string) ?&DocumentQueryPlan {
	install_document_selector_query_hook(document)
	hook := document.selector_query_hook() or { return none }
	mut state := unsafe { &DocumentSelectorQueryState(hook.target) }
	return state.query_plan(selector_text)
}

fn element_matches_any(element &dom.Element, selectors SelectorList) bool {
	if result := independent_element_matches(element, selectors) { return result }
	return general_query_matches(element, selectors, none)
}

// https://dom.spec.whatwg.org/#dom-element-matches
pub fn element_matches_selector(element &dom.Element, selector_text string) bool {
	plan := document_query_plan(element.document(), selector_text) or { return false }
	return element_matches_query_plan(element, plan, none)
}

// Unplanned walks remain the comparison path for general queries.
fn query_selector_first_in(node &dom.Node, selectors SelectorList) ?&dom.Element {
	for child in node.children {
		if element := child.as_element() {
			if element_matches_any(element, selectors) {
				return element
			}
		}
		if found := query_selector_first_in(child, selectors) {
			return found
		}
	}
	return none
}

fn query_selector_all_in(node &dom.Node, selectors SelectorList, mut results []&dom.Element) {
	for child in node.children {
		if element := child.as_element() {
			if element_matches_any(element, selectors) {
				results << element
			}
		}
		query_selector_all_in(child, selectors, mut results)
	}
}

fn query_selector_first_with_plan(node &dom.Node, plan &DocumentQueryPlan) ?&dom.Element {
	for child in node.children {
		if element := child.as_element() {
			if element_matches_query_plan(element, plan, none) {
				return element
			}
		}
		if found := query_selector_first_with_plan(child, plan) {
			return found
		}
	}
	return none
}

fn query_selector_all_with_plan(node &dom.Node, plan &DocumentQueryPlan, mut results []&dom.Element) {
	for child in node.children {
		if element := child.as_element() {
			if element_matches_query_plan(element, plan, none) {
				results << element
			}
		}
		query_selector_all_with_plan(child, plan, mut results)
	}
}

// https://dom.spec.whatwg.org/#dom-parentnode-queryselector
// Returns the first descendant element of `root` (in tree order) that matches the selector.
pub fn query_selector(root &dom.Node, selector_text string) ?&dom.Element {
	if query_selector_trace {
		start := processmetrics.thread_instruction_snapshot()
		found := query_selector_untraced(root, selector_text)
		end := processmetrics.thread_instruction_snapshot()
		eprintln('VOX_QUERY_SELECTOR root=${if root.is_document() { 'document' } else { 'element' }} found=${found != none} instructions=${end.instructions - start.instructions} selector=${selector_text}')
		return found
	}
	return query_selector_untraced(root, selector_text)
}

// VOX_QUERY_SELECTOR_TRACE: one line per querySelector with its selector,
// receiver kind, result and calling-thread instructions.
const query_selector_trace = os.getenv('VOX_QUERY_SELECTOR_TRACE') != ''

fn query_selector_untraced(root &dom.Node, selector_text string) ?&dom.Element {
	document := root.document()
	plan := document_query_plan(document, selector_text) or { return none }
	if plan.matches_every_element { return first_descendant_element(root) }
	if !recompute_document_query_plans {
		if compounds := plan.independent {
			if independent_query_tags_are_absent(root, compounds) { return none }
		} else if !retain_unbucketed_first_query && !document.in_quirks_mode() {
			return general_query_first(root, plan)
		}
	}
	return independent_first_with_workspace(root, plan)
}

fn independent_first_with_workspace(root &dom.Node, plan &DocumentQueryPlan) ?&dom.Element {
	scratch := platform.begin_thread_scratch('independent DOM query')
	if compounds := plan.independent_compounds() {
		if !independent_query_may_match_document(root, compounds) {
			scratch.finish()
			return none
		}
		mut context := MatchContext{has_result_cache: unsafe { nil }}
		found := independent_query_first_in(root, compounds, plan.subject_tag_bits, mut context)
		scratch.finish()
		return found
	}
	scratch.finish()
	if recompute_document_query_plans { return query_selector_first_in(root, plan.selectors) }
	return query_selector_first_with_plan(root, plan)
}

// https://dom.spec.whatwg.org/#dom-parentnode-queryselectorall
pub fn query_selector_all(root &dom.Node, selector_text string) []&dom.Element {
	// The universal selector matches every element in any namespace. Native
	// script hosts index whole documents this way, so skip the matcher.
	if selector_text == '*' {
		mut elements := []&dom.Element{}
		collect_descendant_elements(root, mut elements)
		return elements
	}
	plan := document_query_plan(root.document(), selector_text) or { return []&dom.Element{} }
	if plan.matches_every_element {
		mut elements := []&dom.Element{}
		collect_descendant_elements(root, mut elements)
		return elements
	}
	scratch := platform.begin_thread_scratch('independent DOM query')
	if compounds := plan.independent_compounds() {
		if !independent_query_may_match_document(root, compounds) {
			scratch.finish()
			return []&dom.Element{}
		}
		mut context := MatchContext{has_result_cache: unsafe { nil }}
		mut results := []&dom.Element{}
		independent_query_all_in(root, compounds, plan.subject_tag_bits, mut context, mut results)
		scratch.leave()
		owned := results.clone()
		scratch.finish()
		return owned
	}
	scratch.finish()
	mut results := []&dom.Element{}
	if recompute_document_query_plans { query_selector_all_in(root, plan.selectors, mut results) }
	else { query_selector_all_with_plan(root, plan, mut results) }
	return results
}

fn first_descendant_element(root &dom.Node) ?&dom.Element {
	for child in root.children {
		if element := child.as_element() { return element }
		if element := first_descendant_element(child) { return element }
	}
	return none
}

fn collect_descendant_elements(root &dom.Node, mut elements []&dom.Element) {
	for child in root.children {
		if element := child.as_element() { elements << element }
		if child.children.len > 0 { collect_descendant_elements(child, mut elements) }
	}
}

// https://dom.spec.whatwg.org/#dom-element-closest
// Returns `element` or its nearest inclusive ancestor element that matches the selector.
pub fn closest_matching_selector(element &dom.Element, selector_text string) ?&dom.Element {
	plan := document_query_plan(element.document(), selector_text) or { return none }
	mut current := ?&dom.Element(element)
	for {
		candidate := current or { break }
		if element_matches_query_plan(candidate, plan, none) {
			return candidate
		}
		current = candidate.as_node().parent_element()
	}
	return none
}
