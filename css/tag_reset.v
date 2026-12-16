module css

import dom
import os
import platform

const retain_style_work = os.getenv('VOX_RETAIN_STYLE_WORK') == '1'
const style_work_diagnostics = os.getenv('VOX_STYLE_WORK_DIAGNOSTICS') == '1'

// CSS-in-JS libraries replace runs of rules synchronously. Queue one broad
// reset until the next style read. Never clear dirty bits from other edits.
struct PendingTagReset {
	sheet      &CSSStyleSheet
	index      u32
	previous   voidptr
	tags       map[string]bool
	selectors  string
	properties []CSSStyleProperty
}

fn (reset &PendingTagReset) apply_sheet_invalidation(root &dom.Node) {
	invalidate_sheet_tag_subtree(root, reset.tags)
	if style_work_diagnostics { eprintln('VOX_TAG_RESET applied tags=${reset.tags.len}') }
}

fn tag_reset_selectors(rule &CSSRule) ?string {
	if rule.type_ != .style || rule.selectors.selectors.len < 8 { return none }
	if children := rule.rules {
		if children.rules.len != 0 { return none }
	}
	for selector in rule.selectors.selectors {
		compounds := selector.compound_selectors()
		if compounds.len != 1 || compounds[0].simple_selectors.len != 1 { return none }
		simple := compounds[0].simple_selectors[0]
		if simple.type_ != .tag_name || simple.qualified_name().namespace_type != .default_ {
			return none
		}
	}
	return serialize_a_group_of_selectors(rule.selectors)
}

fn tag_reset_predecessor(sheet &CSSStyleSheet, index u32) voidptr {
	if index == 0 { return unsafe { nil } }
	return voidptr(sheet.rules.rules[index - 1])
}

fn defer_tag_reset(sheet &CSSStyleSheet, owner &dom.Node, rule &CSSRule, index u32, change &StyleSheetInvalidationSet) bool {
	if retain_style_work || !owner.is_document()
		|| sheet.owning_documents_or_shadow_roots.len != 1
		|| rule.type_ != .style
		|| change.invalidation_set.property_count() < 8 {
		return false
	}
	mut document := unsafe { &dom.Document(owner.document()) }
	mut invalidator := document.style_invalidator()
	if invalidator.pending_sheet != none { return false }
	mut retained := platform.enter_retained_allocations()
	defer { retained.finish() }
	selectors := tag_reset_selectors(rule) or { return false }
	declarations := rule.declaration() or { return false }
	if declarations.length() != declarations.properties.len { return false }
	tags := sheet_tag_list(change.invalidation_set) or { return false }
	// Detached CSSOM rules remain mutable. Snapshot the declaration order
	// and values while leaving the immutable parsed values shared.
	invalidator.pending_sheet = &PendingTagReset{
		sheet:      sheet
		index:      index
		previous:   tag_reset_predecessor(sheet, index)
		tags:       tags
		selectors:  selectors
		properties: declarations.properties.clone()
	}
	document.record_style_invalidation()
	document.set_needs_repaint_with_invalidation(.no)
	return true
}

fn restored_tag_reset(sheet &CSSStyleSheet, owner &dom.Node, rule &CSSRule, index u32) bool {
	if retain_style_work || rule.selectors.selectors.len < 8 || !owner.is_document()
		|| sheet.owning_documents_or_shadow_roots.len != 1 {
		return false
	}
	mut document := unsafe { &dom.Document(owner.document()) }
	mut invalidator := document.style_invalidator()
	reset := invalidator.pending_sheet or { return false }
	if reset !is PendingTagReset { return false }
	// Other rules may have been deleted at this same index. The previous
	// sibling must still delimit the original cascade position.
	if voidptr(reset.sheet) != voidptr(sheet) || reset.index != index
		|| reset.previous != tag_reset_predecessor(sheet, index) {
		return false
	}
	selectors := tag_reset_selectors(rule) or { return false }
	if selectors != reset.selectors { return false }
	declarations := rule.declaration() or { return false }
	if declarations.length() != reset.properties.len
		|| declarations.properties.len != reset.properties.len {
		return false
	}
	for i, property in reset.properties {
		other := declarations.properties[i]
		if property.name != other.name || property.value != other.value
			|| property.important != other.important
			|| style_value_option_changed(property.style_value, other.style_value) {
			return false
		}
	}
	invalidator.pending_sheet = none
	if style_work_diagnostics { eprintln('VOX_TAG_RESET restored tags=${reset.tags.len}') }
	return true
}
