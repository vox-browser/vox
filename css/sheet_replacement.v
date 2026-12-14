module css

import dom
import os
import platform

const eager_sheet_insertions = os.getenv('VOX_EAGER_SHEET_INSERTIONS') == '1'

// A new inline sheet may be populated one rule at a time before its
// predecessor is removed. Only start with an empty sheet, so no existing
// declarations can be hidden by dropping the insertion work.
struct PendingSheetReplacement {
	previous &CSSStyleSheet
	sheet &CSSStyleSheet
}

fn defer_sheet_insertions(sheet &CSSStyleSheet, owner &dom.Node, scope &StyleScope) bool {
	if eager_sheet_insertions || retain_redundant_sheet_removal || !owner.is_document()
		|| sheet.owning_documents_or_shadow_roots.len != 1 || sheet.base.disabled
		|| sheet.base.media.length() != 0 { return false }
	list := scope.style_sheets or { return false }
	mut document := unsafe { &dom.Document(owner.document()) }
	mut invalidator := document.style_invalidator()
	if pending := invalidator.pending_sheet {
		return pending is PendingSheetReplacement && voidptr(pending.sheet) == voidptr(sheet)
	}
	if sheet.rules.rules.len != 1 { return false }
	for i, candidate in list.sheets {
		if i == 0 || voidptr(candidate) != voidptr(sheet) { continue }
		previous := list.sheets[i - 1]
		// Avoid buffering isolated edits beside small or unrelated sheets.
		if previous.rules.rules.len < 32 || previous.constructed || previous.base.disabled
			|| previous.base.media.length() != 0 || previous.base_url != sheet.base_url
			|| previous.base.location != sheet.base.location { return false }
		element := previous.base.owner_node or { return false }
		if !element.as_node().is_html_style_element() { return false }
		mut retained := platform.enter_retained_allocations()
		invalidator.pending_sheet = &PendingSheetReplacement{previous:previous, sheet:sheet}
		retained.finish()
		document.record_style_invalidation()
		document.set_needs_repaint_with_invalidation(.no)
		return true
	}
	return false
}

// A style read, a different selector sequence or an incomplete replacement
// needs the normal insertion effects. Deletions and other edits keep their
// own invalidations, so the current rules cover all remaining additions.
fn (pending &PendingSheetReplacement) apply_sheet_invalidation(root &dom.Node) {
	if style_work_diagnostics { eprintln('VOX_SHEET_REPLACEMENT applied rules=${pending.sheet.rules.rules.len}') }
	for rule in pending.sheet.rules.rules {
		mut change := &StyleSheetInvalidationSet{}
		if rule.type_ == .style {
			extend_style_sheet_invalidation_set_with_style_rule(mut change, rule)
		} else if can_target_inserted_conditional_style_rule(rule) {
			extend_conditional_style_rule_invalidation(mut change, rule)
		} else {
			continue
		}
		invalidate_root_for_style_sheet_change(root, change, .style_sheet_insert_rule, false)
	}
}

fn pending_sheet_replacement(document &dom.Document, previous &CSSStyleSheet, following &CSSStyleSheet) bool {
	mut doc := unsafe { &dom.Document(document) }
	pending := doc.style_invalidator().pending_sheet or { return false }
	return pending is PendingSheetReplacement && voidptr(pending.previous) == voidptr(previous)
		&& voidptr(pending.sheet) == voidptr(following)
}
