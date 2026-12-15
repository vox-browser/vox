@[has_globals]
module css

import dom
import os
import platform
import sync.stdatomic

// Opt in for experiments. Fewer CSSOM instructions did not translate into
// lower launch-to-capture counts on the BBC replay.
const incremental_media_insert = os.getenv('VOX_INCREMENTAL_MEDIA_INSERT') == '1'
const disable_media_rule_candidates = os.getenv('VOX_DISABLE_MEDIA_RULE_CANDIDATES') != ''
const media_rule_candidate_diagnostics = os.getenv('VOX_MEDIA_RULE_CANDIDATE_DIAGNOSTICS') != ''
const full_media_snapshot = os.getenv('VOX_FULL_MEDIA_SNAPSHOT') == '1'
const trace_media_snapshot = os.getenv('VOX_TRACE_MEDIA_SNAPSHOT') == '1'
const media_environment_per_sheet = os.getenv('VOX_MEDIA_ENVIRONMENT_PER_SHEET') == '1'
const trace_media_environment_reuse = os.getenv('VOX_TRACE_MEDIA_ENVIRONMENT_REUSE') == '1'
const disable_media_evaluation_memo = os.getenv('VOX_DISABLE_MEDIA_EVALUATION_MEMO') != ''

__global media_rule_structure_generation u64 = 1
__global media_rule_candidate_reported bool

fn invalidate_media_evaluation_candidates() {
	// Use one structural epoch so detached and shared grouping lists do not need
	// parent links to invalidate an ancestor's summary. It also expires every
	// sheet's evaluation memo below.
	stdatomic.add_u64(&media_rule_structure_generation, 1)
}

// Every document input that query_media_feature_by_name() and media length
// resolution read. All other media features are constants.
struct MediaEvaluationEnvironment {
	width                  f64
	height                 f64
	color_scheme           string
	reduced_motion         bool
	reduced_transparency   bool
	device_pixel_ratio     f64
	chromium_font_geometry bool
	scripting_enabled      bool
}

fn media_evaluation_environment(document &dom.Document) MediaEvaluationEnvironment {
	viewport := document.viewport_rect()
	return MediaEvaluationEnvironment{
		width: viewport.width
		height: viewport.height
		color_scheme: document.preferred_color_scheme()
		reduced_motion: document.prefers_reduced_motion()
		reduced_transparency: document.prefers_reduced_transparency()
		device_pixel_ratio: document.display_device_pixel_ratio()
		chromium_font_geometry: document.font_rendering_policy() == .chromium
		scripting_enabled: media_feature_scripting_enabled(document)
	}
}

// Local to one uninterrupted walk of a single document or shadow scope.
// A memo hit cannot run author code. On a miss discard the snapshot before
// evaluating rules, since evaluation can trigger callbacks.
struct MediaEvaluationBatch {
mut:
	environment MediaEvaluationEnvironment
	valid       bool
}

fn (sheet &CSSStyleSheet) media_memo_matches(document &dom.Document, generation u64,
	environment MediaEvaluationEnvironment) bool {
	return sheet.media_memo_document_ == voidptr(document) && sheet.media_memo_generation_ == generation
		&& sheet.media_memo_environment_ == environment
}

struct PendingMediaSheets {
	document    &dom.Document
	generation  u64
	environment MediaEvaluationEnvironment
mut:
	sheets []&CSSStyleSheet
}

// Reading a memo cannot run callbacks. Once a sheet needs evaluation,
// snapshot it and every later sheet, even those currently up to date.
// Evaluating that first sheet can change the environment or the sheet list.
fn collect_pending_media_sheet(context voidptr, sheet &CSSStyleSheet) {
	mut pending := unsafe { &PendingMediaSheets(context) }
	if pending.sheets.len == 0 && sheet.media_memo_matches(pending.document,
		pending.generation, pending.environment) {
		return
	}
	pending.sheets << sheet
}

fn (scope &StyleScope) pending_media_sheets(document &dom.Document) []&CSSStyleSheet {
	if full_media_snapshot || disable_media_evaluation_memo || media_environment_per_sheet
		|| trace_media_environment_reuse {
		return scope.stylesheets_for_cascade_origin(.author)
	}
	mut pending := PendingMediaSheets{
		document: document
		generation: stdatomic.load_u64(&media_rule_structure_generation)
		environment: media_evaluation_environment(document)
	}
	scope.for_each_active_css_style_sheet_with_context(voidptr(&pending), collect_pending_media_sheet)
	if pending.generation != stdatomic.load_u64(&media_rule_structure_generation) {
		return scope.stylesheets_for_cascade_origin(.author)
	}
	if trace_media_snapshot && pending.sheets.len == 0 {
		eprintln('Vox media snapshot empty')
	}
	return pending.sheets
}

fn evaluate_sheet_media_queries(sheets []&CSSStyleSheet, document &dom.Document) bool {
	mut batch := MediaEvaluationBatch{}
	mut changed := false
	for sheet in sheets {
		mut current := unsafe { &CSSStyleSheet(sheet) }
		if current.evaluate_media_queries_in_batch(document, mut batch) {
			changed = true
		}
	}
	return changed
}

// Style updates evaluate every sheet's media queries (Ladybird instead waits for
// a media-environment change). With the same document, environment and rule
// structure, a repeated evaluation reproduces the same match states and reports
// no change, so it is skipped. Structural edits, including MediaList changes and
// loaded @import sheets, advance the shared generation.
fn (mut sheet CSSStyleSheet) media_evaluation_is_current(document &dom.Document, mut batch MediaEvaluationBatch) bool {
	if disable_media_evaluation_memo { return false }
	generation := stdatomic.load_u64(&media_rule_structure_generation)
	if !batch.valid || media_environment_per_sheet {
		batch.environment = media_evaluation_environment(document)
	} else if trace_media_environment_reuse {
		eprintln('Vox media environment reused')
	}
	if sheet.media_memo_matches(document, generation, batch.environment) {
		batch.valid = true
		return true
	}
	// The memo is written before evaluation: rules evaluated below cannot change
	// the generation, while a callback that does so expires it again.
	sheet.media_memo_document_ = voidptr(document)
	sheet.media_memo_generation_ = generation
	sheet.media_memo_environment_ = batch.environment
	batch.valid = false
	return false
}

fn (mut rule_list CSSRuleList) media_evaluation_candidates() []&CSSRule {
	if disable_media_rule_candidates { return rule_list.rules }
	generation := stdatomic.load_u64(&media_rule_structure_generation)
	if generation == rule_list.media_evaluation_generation_ {
		return rule_list.media_evaluation_candidates_
	}
	// Publish beyond a caller's scratch scope. UA summaries also outlive document
	// arenas; author summaries use the current retained owner, like rule kind data.
	process_lifetime := if sheet := rule_list.owner_style_sheet {
		sheet.process_lifetime
	} else { false }
	use_persistent := process_lifetime || platform.current_retained_arena() == unsafe { nil }
	persistent := platform.enter_persistent_if(use_persistent)
	mut retained := if use_persistent { platform.RetainedAllocationScope{} }
		else { platform.enter_retained_allocations() }
	defer {
		retained.finish()
		platform.leave_persistent(persistent)
	}
	// Reuse the buffer across revisions, including for process-lifetime UA lists.
	// Clear old references so removed subtrees aren't kept alive in spare capacity.
	for i in 0 .. rule_list.media_evaluation_candidates_.len {
		rule_list.media_evaluation_candidates_[i] = unsafe { nil }
	}
	rule_list.media_evaluation_candidates_.clear()
	rule_list.media_evaluation_flattened_groups_ = false
	for rule in rule_list.rules {
		match rule.type_ {
			.media, .import_rule {
				// Keep imports even before loading: the imported sheet can arrive later.
				rule_list.media_evaluation_candidates_ << rule
			}
			.container_rule, .function_rule, .layer_block, .scope, .style {
				if mut children := rule.rules {
					child_candidates := children.media_evaluation_candidates()
					if child_candidates.len != 0 {
						if retain_media_group_recursion || child_candidates.len != 1 {
							rule_list.media_evaluation_candidates_ << rule
						} else {
							// Evaluation traverses these groups unconditionally.
							// Replace a one-candidate chain with its live descendant;
							// never expand a vector or copy a wider child summary.
							rule_list.media_evaluation_candidates_ << child_candidates[0]
							rule_list.media_evaluation_flattened_groups_ = true
						}
					}
				}
			}
			.supports {
				if mut children := rule.rules {
					// Preserve the live supports gate and its delayed first evaluation.
					if children.media_evaluation_candidates().len != 0 {
						rule_list.media_evaluation_candidates_ << rule
					}
				}
			}
			else {}
		}
	}
	rule_list.media_evaluation_generation_ = generation
	kept := rule_list.media_evaluation_candidates_.len
	if media_rule_candidate_diagnostics && !media_rule_candidate_reported
		&& rule_list.rules.len >= 100 && kept < rule_list.rules.len {
		media_rule_candidate_reported = true
		eprintln('Vox media candidates: total=${rule_list.rules.len} kept=${kept} pruned=${rule_list.rules.len - kept}')
	}
	return rule_list.media_evaluation_candidates_
}

// A successful top-level insert advances the structural generation exactly once.
// Only the sheet's match memo can be extended. Candidate lists still rebuild on
// the next full traversal, including after a viewport or MediaList change.
fn (mut sheet CSSStyleSheet) extend_media_memo_for_insert(rule &CSSRule) bool {
	if !incremental_media_insert || disable_media_evaluation_memo
		|| sheet.media_memo_document_ == unsafe { nil } || sheet.base.media.length() != 0
		|| !(sheet.did_match or { false }) {
		return false
	}
	generation := stdatomic.load_u64(&media_rule_structure_generation)
	if generation != sheet.media_memo_generation_ + 1 { return false }
	if rule.type_ == .style {
		// Ordinary selectors have no conditions. Nested rules need a full visit.
		if children := rule.rules {
			if children.rules.len != 0 { return false }
		}
	} else {
		document := sheet.owning_document() or { return false }
		if voidptr(document) != sheet.media_memo_document_
			|| media_evaluation_environment(document) != sheet.media_memo_environment_ {
			return false
		}
		mut inserted := [rule]
		if evaluate_media_candidates(mut inserted, document) { return false }
		if style_work_diagnostics {
			eprintln('VOX_MEDIA_INSERT incremental rules=${sheet.rules.rules.len}')
		}
	}
	sheet.media_memo_generation_ = generation
	return true
}
