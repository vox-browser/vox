@[has_globals]
module dom

import os
import platform

const trace_style_invalidation_sources = os.getenv('VOX_TRACE_STYLE_INVALIDATION_SOURCES') != ''

__global style_invalidation_source_counts map[string]int

fn trace_style_invalidation_source(node &Node, reason StyleInvalidationReason, source string) {
	if !trace_style_invalidation_sources { return }
	if element := node.as_element() {
		if element.el_computed_properties() == none { return }
	}
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	key := '${source}/${int(reason)}'
	count := style_invalidation_source_counts[key]
	if count >= 8 { return }
	style_invalidation_source_counts[key] = count + 1
	if element := node.as_element() {
		eprintln('Vox style invalidation source: ${source} ${style_invalidation_reason_to_string(reason)} ${element.local_name()} id=${element.get_attribute_value('id').limit(120)} class=${element.get_attribute_value('class').limit(120)}')
	} else {
		eprintln('Vox style invalidation source: ${source} ${style_invalidation_reason_to_string(reason)} document=${node.is_document()}')
	}
}

// VOX_TRACE_INVALIDATION_PLANS=1: every non-empty invalidation plan enqueued
// for a styled element, with its scope and the size of the subtree it covers.
const trace_invalidation_plans = os.getenv('VOX_TRACE_INVALIDATION_PLANS') != ''

fn trace_invalidation_plan(node &Node, reason StyleInvalidationReason, plan InvalidationPlan) {
	element := node.as_element() or { return }
	if element.el_computed_properties() == none { return }
	descendants := trace_subtree_size(node)
	eprintln('Vox invalidation plan: ${style_invalidation_reason_to_string(reason)} ${element.local_name()} class=${element.get_attribute_value('class').limit(60)} whole=${plan.invalidate_whole_subtree} self=${plan.invalidate_self} descendant_rules=${plan.descendant_rules.len} sibling_rules=${plan.sibling_rules.len} subtree=${descendants}')
}

fn trace_subtree_size(node &Node) int {
	mut count := 0
	for child in node.children {
		count += 1 + trace_subtree_size(child)
	}
	return count
}

// VOX_TRACE_HAS_WALK_SOURCES=1: every style invalidation that schedules a
// :has() ancestor walk, with its reason, node and invalidation properties.
const trace_has_walk_sources = os.getenv('VOX_TRACE_HAS_WALK_SOURCES') != ''

fn trace_has_walk_source(node &Node, reason StyleInvalidationReason, kind string, properties []InvalidationProperty) {
	if !trace_has_walk_sources { return }
	names := properties.map(if it.type_ == .pseudo_class { ':${it.pseudo_class_name}' } else { '${it.type_}:${it.name}' }).join(',')
	mut where := if element := node.as_element() {
		'${element.local_name()}.${element.get_attribute_value('class').limit(40)}'
	} else if node.is_text() {
		'#text'
	} else {
		'other'
	}
	if parent := node.parent_or_shadow_host() {
		if element := parent.as_element() { where += ' parent=${element.local_name()}.${element.get_attribute_value('class').limit(30)}' }
	}
	eprintln('Vox has walk source: ${kind} ${style_invalidation_reason_to_string(reason)} ${where} shadow=${node.root().is_shadow_root()} properties=${names}')
}

// VOX_STYLE_DIRTY_BACKTRACE=TAG traces clean-to-dirty transitions on
// already styled elements, including subtree propagation and direct marks
// that do not pass through invalidate_style().
const style_dirty_backtrace_tag = os.getenv('VOX_STYLE_DIRTY_BACKTRACE')

fn trace_style_dirty_transition(node &Node, kind string) {
	element := node.as_element() or { return }
	if element.local_name() != style_dirty_backtrace_tag || element.el_computed_properties() == none {
		return
	}
	eprintln('VOX_STYLE_DIRTY_BACKTRACE kind=${kind} tag=${style_dirty_backtrace_tag} id=${element.get_attribute_value('id').limit(100)}')
	print_backtrace()
}
