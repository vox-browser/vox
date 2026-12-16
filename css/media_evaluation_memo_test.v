module css

import dom

fn media_memo_document(width f64) &dom.Document {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_browsing_context(&dom.BrowsingContext{active_document_: document})
	document.set_viewport_rect(dom.Rect{0, 0, width, 600})
	return document
}

fn test_media_memo_skips_repeated_evaluation_in_the_same_environment() {
	mut document := media_memo_document(800)
	defer { document.finalize() }
	mut sheet := parse_css_stylesheet_with_parser('@media (min-width:600px) { .a {} }', none)
	mut media := sheet.rules.rules[0]
	assert !sheet.evaluate_media_queries(document)
	assert media.did_evaluate && media.condition_matches()
	// An unchanged environment and rule structure needs no second evaluation.
	media.did_evaluate = false
	assert !sheet.evaluate_media_queries(document)
	if disable_media_evaluation_memo {
		assert media.did_evaluate
	} else {
		assert !media.did_evaluate
	}
	media.did_evaluate = true
	document.set_viewport_rect(dom.Rect{0, 0, 400, 600})
	assert sheet.evaluate_media_queries(document)
	assert !media.condition_matches()
	document.set_viewport_rect(dom.Rect{0, 0, 400, 300})
	assert !sheet.evaluate_media_queries(document)
	document.set_viewport_rect(dom.Rect{0, 0, 700, 300})
	assert sheet.evaluate_media_queries(document)
	assert media.condition_matches()
}

fn test_media_memo_follows_color_scheme_and_document_changes() {
	mut document := media_memo_document(800)
	defer { document.finalize() }
	mut sheet := parse_css_stylesheet_with_parser('@media (prefers-color-scheme:dark) { .a {} }', none)
	media := sheet.rules.rules[0]
	assert !sheet.evaluate_media_queries(document)
	assert !media.condition_matches()
	document.set_svg_image_color_scheme('dark')
	assert sheet.evaluate_media_queries(document)
	assert media.condition_matches()
	mut other := media_memo_document(800)
	defer { other.finalize() }
	assert sheet.evaluate_media_queries(other)
	assert !media.condition_matches()
}

fn test_media_memo_reevaluates_after_media_list_and_rule_edits() {
	mut document := media_memo_document(400)
	defer { document.finalize() }
	mut sheet := parse_css_stylesheet_with_parser('@media (min-width:600px) { .a {} }', none)
	assert !sheet.evaluate_media_queries(document)
	// Sheet media: a new entry starts without match state. The edit itself
	// invalidates the sheet's owners; evaluation must still fill in the state.
	mut sheet_media := unsafe { &MediaList(sheet.base.media) }
	sheet_media.append_medium('(max-width:500px)')
	assert !sheet_media.matches()
	sheet.evaluate_media_queries(document)
	assert sheet_media.matches()
	// Rule media changed through CSSOM.
	media := sheet.rules.rules[0]
	mut rule_media := media.media or { panic('rule media') }
	rule_media.set_media_text('(max-width:500px)')
	assert sheet.evaluate_media_queries(document)
	assert media.condition_matches()
	// An inserted rule is evaluated before style uses it.
	sheet.insert_rule('@media (max-width:450px) { .b {} }', 1)!
	inserted := sheet.rules.rules[1]
	assert !inserted.did_evaluate
	assert !sheet.evaluate_media_queries(document)
	assert inserted.did_evaluate && inserted.condition_matches()
}

fn test_media_memo_visits_imports_attached_after_evaluation() {
	mut document := media_memo_document(400)
	defer { document.finalize() }
	mut sheet := parse_css_stylesheet_with_parser('@import url(late.css); .plain {}', none)
	assert !sheet.evaluate_media_queries(document)
	mut imported := parse_css_stylesheet_with_parser('@media (max-width:600px) {}', none)
	mut import_rule := sheet.rules.rules[0]
	import_rule.set_style_sheet(imported)
	assert !sheet.evaluate_media_queries(document)
	media := imported.rules.rules[0]
	assert media.did_evaluate && media.condition_matches()
}

fn test_inline_sheet_insert_extends_only_current_media_matches() {
	mut document := media_memo_document(800)
	defer { document.finalize() }
	style := document.create_element_ns('http://www.w3.org/1999/xhtml', 'style')!
	mut sheet := parse_css_stylesheet_with_parser('@media (min-width:600px) {.a {color:red}}', none)
	sheet.set_owner_node(style)
	sheet.add_owning_document_or_shadow_root(document.as_node())
	assert !sheet.evaluate_media_queries(document)
	first := sheet.rules.rules[0]
	assert first.condition_matches()
	generation := sheet.rules.media_evaluation_generation_
	sheet.insert_rule('.b {color:green}', 1)!
	sheet.insert_rule('@media all {@media (max-width:500px) {.c {color:blue}}}', 0)!
	group := sheet.rules.rules[0]
	assert group.did_evaluate && group.condition_matches()
	children := group.rules or { panic('missing nested media') }
	nested := children.rules[0]
	assert nested.did_evaluate && !nested.condition_matches()
	if !disable_media_evaluation_memo && !disable_conditional_sheet_invalidation
		&& !disable_media_rule_candidates {
		// Only the experimental path can avoid another full traversal.
		assert (sheet.rules.media_evaluation_generation_ == generation) == incremental_media_insert
	}

	document.set_viewport_rect(dom.Rect{0, 0, 400, 600})
	sheet.insert_rule('@media all {.d {color:blue}}', 3)!
	assert nested.condition_matches()
	assert !first.condition_matches()

	mut media := first.media or { panic('missing media') }
	media.set_media_text('(min-width:300px)')
	sheet.insert_rule('@media (min-width:700px) {.e {color:red}}', 4)!
	assert first.condition_matches()
	assert !sheet.rules.rules[4].condition_matches()
}

fn test_media_batch_reuses_only_across_hits_and_rechecks_after_a_miss() {
	mut document := media_memo_document(800)
	defer { document.finalize() }
	mut first := parse_css_stylesheet_with_parser('@media (min-width:600px) { .a {} }', none)
	mut second := parse_css_stylesheet_with_parser('@media (max-width:500px) { .b {} }', none)
	mut third := parse_css_stylesheet_with_parser('@media (min-width:700px) { .c {} }', none)
	assert !first.evaluate_media_queries(document)
	assert !third.evaluate_media_queries(document)
	mut batch := MediaEvaluationBatch{}
	assert !first.evaluate_media_queries_in_batch(document, mut batch)
	assert batch.valid == !disable_media_evaluation_memo
	assert !second.evaluate_media_queries_in_batch(document, mut batch)
	assert !batch.valid
	// Model a viewport change during a cache miss.
	document.set_viewport_rect(dom.Rect{0, 0, 400, 600})
	assert third.evaluate_media_queries_in_batch(document, mut batch)
	assert !third.rules.rules[0].condition_matches()
	sheets := [first, second, third]
	assert evaluate_sheet_media_queries(sheets, document)
	assert !first.rules.rules[0].condition_matches()
	assert second.rules.rules[0].condition_matches()
	assert !evaluate_sheet_media_queries(sheets, document)
	document.set_viewport_rect(dom.Rect{0, 0, 800, 600})
	assert evaluate_sheet_media_queries(sheets, document)
	assert first.rules.rules[0].condition_matches()
	assert !second.rules.rules[0].condition_matches()
	assert third.rules.rules[0].condition_matches()
}

fn test_media_snapshot_omits_only_the_current_prefix() {
	mut document := media_memo_document(800)
	defer { document.finalize() }
	mut scope := css_style_scope_for_document(document)
	mut list := scope.style_sheet_list()
	mut first := parse_css_stylesheet_with_parser('@media (min-width:600px) { .a {} }', none)
	mut second := parse_css_stylesheet_with_parser('@media (max-width:500px) { .b {} }', none)
	mut third := parse_css_stylesheet_with_parser('@media (min-width:700px) { .c {} }', none)
	list.add_a_css_style_sheet(mut first)
	list.add_a_css_style_sheet(mut second)
	list.add_a_css_style_sheet(mut third)
	all := scope.stylesheets_for_cascade_origin(.author)
	assert all.len >= 3
	evaluate_sheet_media_queries(all, document)
	full := full_media_snapshot || disable_media_evaluation_memo || media_environment_per_sheet
		|| trace_media_environment_reuse
	current := scope.pending_media_sheets(document)
	assert current.len == if full { all.len } else { 0 }
	// A sheet evaluated against a different document is stale. Later
	// matches must stay in the snapshot even when their memos still hit.
	mut other := media_memo_document(400)
	defer { other.finalize() }
	second.evaluate_media_queries(other)
	pending := scope.pending_media_sheets(document)
	start := if full { 0 } else { 1 }
	assert pending.len == all.len - start
	for index, sheet in pending {
		assert voidptr(sheet) == voidptr(all[index + start])
	}
	assert evaluate_sheet_media_queries(pending, document)
	assert !second.rules.rules[0].condition_matches()
	document.set_viewport_rect(dom.Rect{0, 0, 400, 600})
	assert scope.pending_media_sheets(document).len == all.len
	assert evaluate_sheet_media_queries(scope.pending_media_sheets(document), document)
	assert !first.rules.rules[0].condition_matches()
	assert second.rules.rules[0].condition_matches()
	assert !third.rules.rules[0].condition_matches()
}
