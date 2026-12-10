@[has_globals]
module css

import dom
import os
import platform

// Selector invalidation data of a large author sheet, built on a worker.
//
// A rule cache build analyzes every selector of every sheet for the document's
// style invalidation data. For YouTube's 19,845-rule main sheet that was about
// two-thirds of a 20 ms build on the main thread, at the first style update
// of every load. When such a sheet joins a document, the main thread records
// the selectors of its effective style rules and a worker builds their
// invalidation data in a detached scratch scope, while the main thread runs
// scripts. The next build publishes that data once into the document's and
// skips the per-selector analysis for the recorded rules.
//
// Invalidation data only selects elements to restyle, so a superset is
// correct: rules added afterwards are analyzed as before, and recorded rules
// that were removed or stopped matching their media add harmless plans.
// The worker reads selector graphs that the conversion already published and
// that later CSSOM edits replace rather than change. The document waits for
// the worker before releasing its storage. VOX_SERIAL_RULE_INVALIDATION=1
// analyzes every selector on the main thread, as before.
const serial_rule_invalidation = os.getenv('VOX_SERIAL_RULE_INVALIDATION') != ''
const prepared_rule_invalidation_diagnostics = os.getenv('VOX_PREPARED_RULE_INVALIDATION_DIAGNOSTICS') != ''

// Smaller sheets take a millisecond or less on the main thread.
__global prepared_rule_invalidation_minimum_rules = 2000

@[heap]
struct PreparedSheetInvalidation {
mut:
	selectors []Selector
	data      &StyleInvalidationData = unsafe { nil }
	storage   platform.DetachedThreadScratch
	done      chan bool = chan bool{cap: 1}
	joined    bool
	consumed  bool
}

struct PreparedSheetRuleCollector {
mut:
	prepared &PreparedSheetInvalidation
	rules    int
}

fn collect_prepared_sheet_rule(raw_context voidptr, rule &CSSRule) {
	if rule.type_ != .style && rule.type_ != .nested_declarations { return }
	mut collector := unsafe { &PreparedSheetRuleCollector(raw_context) }
	mut prepared := collector.prepared
	selectors := style_scope_absolutized_selectors_for_rule(rule)
	for selector in selectors.selectors { prepared.selectors << selector }
	mut mutable_rule := unsafe { &CSSRule(rule) }
	mutable_rule.prepared_invalidation_ = voidptr(prepared)
	collector.rules++
}

// Starts the worker for an author sheet that joined `document`, when the sheet
// is large enough and no worker has prepared it yet.
fn (mut sheet CSSStyleSheet) start_prepared_invalidation(document &dom.Document) {
	if serial_rule_invalidation || sheet.prepared_invalidation_ != unsafe { nil } || sheet.constructed
		|| sheet.rules == unsafe { nil } || sheet.rules.length() < prepared_rule_invalidation_minimum_rules {
		return
	}
	persistent := platform.enter_persistent()
	mut prepared := &PreparedSheetInvalidation{}
	platform.leave_persistent(persistent)
	mut collector := PreparedSheetRuleCollector{
		prepared: prepared
	}
	sheet.for_each_effective_rule_with_context(.preorder, voidptr(&collector), collect_prepared_sheet_rule)
	if collector.rules < prepared_rule_invalidation_minimum_rules {
		release_prepared_sheet_rules(sheet)
		return
	}
	sheet.prepared_invalidation_ = prepared
	// The worker reads selector graphs from the document's storage.
	mut owner_document := unsafe { &dom.Document(document) }
	owner_document.add_native_storage_cleanup(fn [prepared] () {
		mut owner := unsafe { &PreparedSheetInvalidation(prepared) }
		owner.join()
		owner.discard()
	})
	spawn build_prepared_sheet_invalidation(prepared)
}

fn build_prepared_sheet_invalidation(prepared &PreparedSheetInvalidation) {
	mut owner := unsafe { &PreparedSheetInvalidation(prepared) }
	scratch := platform.begin_thread_scratch('prepared sheet invalidation')
	mut data := StyleInvalidationData.new()
	for selector in owner.selectors {
		data.build_selector_dependencies(selector, false, true)
	}
	owner.data = data
	owner.storage = scratch.detach()
	owner.done <- true
}

fn (mut prepared PreparedSheetInvalidation) join() {
	if prepared.joined { return }
	_ := <-prepared.done
	prepared.joined = true
}

fn (mut prepared PreparedSheetInvalidation) discard() {
	prepared.data = unsafe { nil }
	prepared.storage.discard('prepared sheet invalidation')
}

fn release_prepared_sheet_rules(sheet &CSSStyleSheet) {
	sheet.for_each_effective_rule(.preorder, fn (rule &CSSRule) {
		mut mutable_rule := unsafe { &CSSRule(rule) }
		mutable_rule.prepared_invalidation_ = unsafe { nil }
	})
}

// Publishes the sheet's worker-built invalidation data into `data` and
// returns the record whose rules the build may skip, or nil.
fn (mut sheet CSSStyleSheet) publish_prepared_invalidation(mut data StyleInvalidationData, build RuleCacheBuildOptions) voidptr {
	mut prepared := sheet.prepared_invalidation_
	if prepared == unsafe { nil } || prepared.consumed { return unsafe { nil } }
	prepared.join()
	if prepared.data == unsafe { nil } { return unsafe { nil } }
	// An appended-sheet build stages its data in its own arena. Enter it
	// before the scratch scope, whose leave() restores the allocation target
	// that was current when it began.
	mut storage := unsafe { &platform.Arena(build.storage) }
	entry := if build.storage != unsafe { nil } { storage.enter() } else { platform.ArenaEntry{} }
	scratch := platform.begin_thread_scratch('prepared sheet invalidation publication')
	publish_owned_selector_invalidation(mut data, prepared.data, scratch,
		unpublished: build.unpublished)
	scratch.finish()
	if build.storage != unsafe { nil } { storage.leave(entry) }
	prepared.consumed = true
	if prepared_rule_invalidation_diagnostics {
		eprintln('VOX_PREPARED_RULE_INVALIDATION published selectors=${prepared.selectors.len} plans=${prepared.data.invalidation_plans.len}')
	}
	return voidptr(prepared)
}

// After the build that published it, later builds analyze the sheet's
// selectors on the main thread again.
fn (mut sheet CSSStyleSheet) finish_prepared_invalidation(published voidptr) {
	if published == unsafe { nil } { return }
	mut prepared := unsafe { &PreparedSheetInvalidation(published) }
	prepared.discard()
	prepared.selectors = []
	sheet.prepared_invalidation_ = unsafe { nil }
}
