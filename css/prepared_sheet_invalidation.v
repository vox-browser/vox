@[has_globals]
module css

import dom
import os
import platform
import runtime
import time

// Selector invalidation data of a large author sheet, built on workers.
//
// A rule cache build analyzes every selector of every sheet for the document's
// style invalidation data. For YouTube's 19,845-rule main sheet that was about
// two-thirds of a 20 ms build on the main thread, at the first style update
// of every load. When such a sheet joins a document, the main thread records
// the selectors of its effective style rules and workers build their
// invalidation data in a detached scratch scope, while the main thread runs
// scripts. The next build adopts the workers' plans into the document's data,
// merging only dependencies that earlier sheets or parts already have, and skips the
// per-selector analysis for the recorded rules. The workers' scopes then live
// until the document releases its storage.
//
// Invalidation data only selects elements to restyle, so a superset is
// correct: rules added afterwards are analyzed as before, and recorded rules
// that were removed or stopped matching their media add harmless plans.
// The workers read selector graphs that the conversion already published and
// that later CSSOM edits replace rather than change. The document waits for
// the worker before releasing its storage. VOX_SERIAL_RULE_INVALIDATION=1
// analyzes every selector on the main thread, as before.
const serial_rule_invalidation = os.getenv('VOX_SERIAL_RULE_INVALIDATION') != ''
const prepared_rule_invalidation_diagnostics = os.getenv('VOX_PREPARED_RULE_INVALIDATION_DIAGNOSTICS') != ''

// Smaller sheets take a millisecond or less on the main thread.
__global prepared_rule_invalidation_minimum_rules = 2000
// The first rule cache build follows the sheet by a few milliseconds, which
// is about as long as a worker takes for this many selectors. Larger sheets
// split into contiguous parts, up to three, analyzed on separate workers. A
// sheet's rules are grouped by component, so the parts share few
// dependencies: YouTube's three parts share about 6% of their features.
__global prepared_rule_invalidation_selectors_per_worker = 6000
const prepared_rule_invalidation_maximum_workers = 3

@[heap]
struct PreparedSheetInvalidation {
mut:
	selectors []Selector
	parts     []PreparedInvalidationPart
	done      chan bool = chan bool{cap: prepared_rule_invalidation_maximum_workers}
	joined    bool
	consumed  bool
	// The scope's invalidation data refers to the workers' plans.
	adopted bool
	// Diagnostics: when the workers started and how long the join took.
	started   time.Time
	wait_time time.Duration
}

// The invalidation data of selectors[start..end], built by one worker.
struct PreparedInvalidationPart {
	start int
	end   int
mut:
	data        &StyleInvalidationData = unsafe { nil }
	storage     platform.DetachedThreadScratch
	worker_time time.Duration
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
	if prepared_rule_invalidation_diagnostics { prepared.started = time.now() }
	count := prepared_invalidation_worker_count(prepared.selectors.len)
	for index in 0 .. count {
		prepared.parts << PreparedInvalidationPart{
			start: prepared.selectors.len * index / count
			end:   prepared.selectors.len * (index + 1) / count
		}
	}
	// The workers read selector graphs from the document's storage.
	mut owner_document := unsafe { &dom.Document(document) }
	owner_document.add_native_storage_cleanup(fn [prepared] () {
		mut owner := unsafe { &PreparedSheetInvalidation(prepared) }
		owner.join()
		owner.discard()
	})
	for index in 0 .. count {
		spawn build_prepared_sheet_invalidation(prepared, index)
	}
}

fn prepared_invalidation_worker_count(selectors int) int {
	// The main thread and the fetch workers keep two cores busy.
	if runtime.nr_cpus() < 4 { return 1 }
	wanted := selectors / prepared_rule_invalidation_selectors_per_worker
	return if wanted < 1 { 1 } else if wanted > prepared_rule_invalidation_maximum_workers {
		prepared_rule_invalidation_maximum_workers
	} else { wanted }
}

fn build_prepared_sheet_invalidation(prepared &PreparedSheetInvalidation, index int) {
	mut owner := unsafe { &PreparedSheetInvalidation(prepared) }
	scratch := platform.begin_thread_scratch('prepared sheet invalidation')
	watch := time.new_stopwatch()
	mut data := StyleInvalidationData.new()
	selectors := owner.selectors[owner.parts[index].start..owner.parts[index].end]
	$if prealloc {
		// One rewound scratch for every selector's temporary graph, rather
		// than a new scope (and arena block) per selector as the main thread's
		// build uses: block creation takes a process-wide lock, which three
		// workers otherwise contend for with each other and the main thread.
		mut work := platform.begin_thread_scratch('prepared selector invalidation')
		for position, selector in selectors {
			if position > 0 && !work.rewind() {
				work.finish()
				work = platform.begin_thread_scratch('prepared selector invalidation')
			}
			build_selector_invalidation_in_scratch(mut data, selector, false, InvalidationMergeOptions{
				unpublished: true
			}, work)
		}
		work.finish()
	} $else {
		for selector in selectors {
			data.build_selector_dependencies(selector, false, true)
		}
	}
	owner.parts[index].worker_time = watch.elapsed()
	owner.parts[index].data = data
	owner.parts[index].storage = scratch.detach()
	owner.done <- true
}

fn (mut prepared PreparedSheetInvalidation) join() {
	if prepared.joined { return }
	watch := time.new_stopwatch()
	for _ in 0 .. prepared.parts.len {
		_ := <-prepared.done
	}
	prepared.wait_time = watch.elapsed()
	prepared.joined = true
}

fn (mut prepared PreparedSheetInvalidation) discard() {
	for mut part in prepared.parts {
		part.data = unsafe { nil }
		part.storage.discard('prepared sheet invalidation')
	}
}

fn release_prepared_sheet_rules(sheet &CSSStyleSheet) {
	sheet.for_each_effective_rule(.preorder, fn (rule &CSSRule) {
		mut mutable_rule := unsafe { &CSSRule(rule) }
		mutable_rule.prepared_invalidation_ = unsafe { nil }
	})
}

// Publishes the sheet's worker-built invalidation data into `data`, the
// scope's own invalidation data, and returns the record whose rules the
// build may skip, or nil.
fn (mut sheet CSSStyleSheet) publish_prepared_invalidation(mut data StyleInvalidationData) voidptr {
	mut prepared := sheet.prepared_invalidation_
	if prepared == unsafe { nil } || prepared.consumed { return unsafe { nil } }
	prepared.join()
	if prepared.parts.any(it.data == unsafe { nil }) { return unsafe { nil } }
	mut plans := 0
	mut merged := 0
	for part in prepared.parts {
		plans += part.data.invalidation_plans.len
		merged += publish_prepared_invalidation_part(mut data, part.data)
	}
	prepared.consumed = true
	prepared.adopted = true
	if prepared_rule_invalidation_diagnostics {
		worker_ms := prepared.parts.map(it.worker_time.milliseconds())
		eprintln('VOX_PREPARED_RULE_INVALIDATION published selectors=${prepared.selectors.len} plans=${plans} merged=${merged} worker_ms=${worker_ms} since_start_ms=${time.since(prepared.started).milliseconds()} waited_ms=${prepared.wait_time.milliseconds()}')
	}
	return voidptr(prepared)
}

// Dependencies the scope does not have yet adopt a worker's plans: the
// worker's scope then lives as long as the document (see the cleanup in
// start_prepared_invalidation). Copying them cost about as much as the
// analysis they replace. Shared dependencies merge as any other sheet's.
// Returns the number merged.
fn publish_prepared_invalidation_part(mut data StyleInvalidationData, worker &StyleInvalidationData) int {
	mut conflicts := []string{}
	for key, plan in worker.invalidation_plans {
		if key in data.invalidation_plans {
			conflicts << key
			continue
		}
		data.invalidation_plans[key] = plan
		data.invalidation_plan_properties[key] = worker.invalidation_plan_properties[key]
	}
	scratch := platform.begin_thread_scratch('prepared sheet invalidation publication')
	mut merged := StyleInvalidationData{
		ids_used_in_has_selectors: worker.ids_used_in_has_selectors
		class_names_used_in_has_selectors: worker.class_names_used_in_has_selectors
		attribute_names_used_in_has_selectors: worker.attribute_names_used_in_has_selectors
		tag_names_used_in_has_selectors: worker.tag_names_used_in_has_selectors
		pseudo_classes_used_in_has_selectors: worker.pseudo_classes_used_in_has_selectors
		has_selectors_sensitive_to_featureless_subtree_changes: worker.has_selectors_sensitive_to_featureless_subtree_changes
	}
	for key in conflicts {
		merged.invalidation_plans[key] = worker.invalidation_plans[key] or { continue }
		merged.invalidation_plan_properties[key] = worker.invalidation_plan_properties[key]
	}
	publish_owned_selector_invalidation(mut data, &merged, scratch)
	scratch.finish()
	return conflicts.len
}

// After the build that published it, later builds analyze the sheet's
// selectors on the main thread again.
fn (mut sheet CSSStyleSheet) finish_prepared_invalidation(published voidptr) {
	if published == unsafe { nil } { return }
	mut prepared := unsafe { &PreparedSheetInvalidation(published) }
	if !prepared.adopted { prepared.discard() }
	prepared.selectors = []
	sheet.prepared_invalidation_ = unsafe { nil }
}
