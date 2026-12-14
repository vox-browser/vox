module css

import dom
import os
import platform
import strings

fn preloaded_stylesheet_test_source(rules string) string {
	return '/*' + 'padding'.repeat(640) + '*/' + rules
}

fn prepare_stylesheet_in_retiring_fetch_scratch(source string, options PreloadedStylesheetSyntaxOptions) {
	scratch := platform.begin_thread_scratch('test stylesheet fetch response')
	defer { scratch.finish() }
	prepare_preloaded_stylesheet_syntax(source.clone(), options)
}

fn test_preloaded_syntax_owns_worker_input_and_converts_in_the_consumers_context() {
	release_unused_stylesheet_syntax()
	defer { release_unused_stylesheet_syntax() }
	source := preloaded_stylesheet_test_source('@namespace s url("urn:probe"); s|a { --size: calc(2px + 3px); color: red } @media (width > 1px) { .parent { & > .child { width: 11px } } }')
	if !preloaded_stylesheet_syntax_eligible(source) { return }
	location := 'https://styles.test/a.css'
	reference := parse_css_stylesheet_in_workspace(ParsingParams{}, source, location, none, true)
	worker := spawn prepare_stylesheet_in_retiring_fetch_scratch(source)
	worker.wait()
	changed := source.replace('color: red', 'color: tan')
	assert preloaded_stylesheet_syntax_.take(changed) == none
	actual := parse_css_stylesheet_in_workspace(ParsingParams{}, source, location, none, true)
	assert preloaded_stylesheet_syntax_.take(source) == none
	assert actual.rules.length() == 3
	assert actual.rules.length() == reference.rules.length()
	for index, rule in actual.rules.rules {
		assert rule.css_text() == reference.rules.rules[index].css_text()
	}
}

fn test_preloaded_selector_lists_retire_with_staging_after_document_conversion() {
	release_unused_stylesheet_syntax()
	defer { release_unused_stylesheet_syntax() }
	source := preloaded_stylesheet_test_source('@namespace s url("urn:probe"); ' +
		's|a:is(.primary, #selected)[data-label="owned"] { color: red } ' +
		'@media (width > 1px) { .parent { & > .child { width: 11px } } } ' +
		'.reject, input::-moz-placeholder { color: green } ' +
		':is(.keep, input::-moz-placeholder) { color: blue }')
	if !preloaded_stylesheet_syntax_eligible(source) || preloaded_stylesheet_selector_setting == '0' {
		return
	}
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	params := ParsingParams{document: document}
	location := 'https://styles.test/worker-selectors.css'
	reference := parse_css_stylesheet_in_workspace(params, source, location, none, true)
	worker := spawn prepare_stylesheet_in_retiring_fetch_scratch(source, prefer_worker_selectors: true)
	worker.wait()
	staged := preloaded_stylesheet_syntax_.take(source) or { panic('missing staged stylesheet') }
	assert staged.selectors != unsafe { nil }
	assert staged.selectors.namespaces['s']
	assert staged.selectors.lists.len == 2
	preloaded_stylesheet_syntax_.insert(staged)
	actual := parse_css_stylesheet_in_workspace(params, source, location, none, true)
	assert preloaded_stylesheet_syntax_.take(source) == none
	assert actual.rules.length() == 4
	assert actual.rules.length() == reference.rules.length()
	for index, rule in actual.rules.rules {
		assert rule.css_text() == reference.rules.rules[index].css_text()
	}
	assert actual.rules.rules[3].selector_text() == ':is(.keep)'
}

fn test_preloaded_author_sheet_adopts_compact_selectors_and_caches_worker_rules() {
	release_unused_stylesheet_rule_syntax()
	defer { release_unused_stylesheet_rule_syntax() }
	source := '/*' + 'padding'.repeat(2500) + '*/' +
		'.item:is(.selected, #primary)[data-label="kept"] { color: red }'
	if !preloaded_stylesheet_syntax_eligible(source) || disable_stylesheet_rule_cache
		|| preloaded_stylesheet_selector_setting == '0' || preloaded_stylesheet_storage_setting == '0' {
		return
	}
	worker := spawn prepare_stylesheet_in_retiring_fetch_scratch(source, prefer_worker_selectors: true)
	worker.wait()
	staged := preloaded_stylesheet_syntax_.take(source) or { panic('missing staged stylesheet') }
	assert staged.rule_payload.nodes > 0
	assert staged.rule_storage.capacity() > 0
	assert staged.selector_storage.capacity() > 0
	raw := staged.rules[0] as QualifiedRule
	prepared := staged.selectors.lists[raw.prelude.data] or { panic('missing selector') }
	identity := voidptr(prepared.selectors[0].data_)
	preloaded_stylesheet_syntax_.insert(staged)

	mut document := dom.Document.create(dom.url_about_blank())
	document.enable_transient_native_storage()
	defer { document.finalize() }
	mut scope := document.enter_native_storage()
	defer { scope.finish() }
	sheet := parse_css_stylesheet_in_workspace(ParsingParams{document: document}, source,
		'https://styles.test/adopt.css', none, true)
	assert sheet.source_syntax_id_ != 0
	cached := stylesheet_rule_cache_.lookup(source) or { panic('missing cached rules') }
	assert cached.id == sheet.source_syntax_id_
	cached.release()
	release_unused_stylesheet_rule_syntax()

	mut rule := sheet.rules.rules[0]
	assert voidptr(rule.selectors.selectors[0].data_) == identity
	assert rule.selectors.selectors[0].has_invalidation_projection()
	assert rule.selector_text() == '.item:is(.selected, #primary)[data-label="kept"]'
	rule.set_selector_text('.replacement')
	assert rule.selector_text() == '.replacement'
}

fn test_preloaded_syntax_evicts_old_leases_and_clears_idle_entries() {
	release_unused_stylesheet_syntax()
	defer { release_unused_stylesheet_syntax() }
	first := preloaded_stylesheet_test_source('.probe-0 { color: red }')
	if !preloaded_stylesheet_syntax_eligible(first) { return }
	slots := preloaded_stylesheet_small_slots()
	for index in 0 .. slots + 1 {
		source := preloaded_stylesheet_test_source('.probe-${index} { color: red }')
		worker := spawn prepare_stylesheet_in_retiring_fetch_scratch(source)
		worker.wait()
	}
	assert preloaded_stylesheet_syntax_.take(first) == none
	last := preloaded_stylesheet_test_source('.probe-${slots} { color: red }')
	mut staged := preloaded_stylesheet_syntax_.take(last) or { panic('missing latest stylesheet') }
	release_unused_stylesheet_syntax()
	assert staged.rules.len == 1
	assert staged.input == last
	assert staged.storage.capacity() > 0
	staged.discard()
	assert staged.storage.capacity() == 0
	for index in 1 .. slots {
		assert preloaded_stylesheet_syntax_.take(preloaded_stylesheet_test_source('.probe-${index} { color: red }')) == none
	}
}

fn test_preloaded_syntax_limits_the_total_small_lease_capacity() {
	$if prealloc {
		mut cache := PreloadedStylesheetSyntaxCache{}
		defer { cache.release_unused() }
		mut inputs := []string{}
		mut total := i64(0)
		for index in 0 .. 6 {
			input := preloaded_stylesheet_test_source('.small-${index} { color: red }')
			if !preloaded_stylesheet_syntax_eligible(input) { return }
			inputs << input
			scratch := platform.begin_thread_scratch('small stylesheet budget test')
			// Keep a small input in a relatively large lease. Charge capacity,
			// including allocator overhead, independently of CSS source length.
			owned := input.repeat(520)[..input.len]
			storage := scratch.detach()
			capacity := storage.capacity()
			assert capacity > preloaded_stylesheet_small_budget / 6
			assert capacity <= small_preloaded_stylesheet_arena_bytes
			total += capacity
			cache.insert(PreloadedStylesheetSyntax{input: owned, storage: storage})
			assert cache.small.bytes <= preloaded_stylesheet_small_budget
		}
		assert total > preloaded_stylesheet_small_budget
		assert cache.take(inputs[0]) == none
		before_claim := cache.small.bytes
		mut latest := cache.take(inputs.last()) or { panic('missing newest lease') }
		assert cache.small.bytes == before_claim - latest.storage.capacity()
		latest.discard()
		cache.release_unused()
		assert cache.small.bytes == 0 && cache.small.count == 0
	}
}

fn test_preloaded_syntax_accepts_concurrent_producers() {
	release_unused_stylesheet_syntax()
	defer { release_unused_stylesheet_syntax() }
	mut inputs := []string{}
	for index in 0 .. preloaded_stylesheet_small_slots() {
		inputs << preloaded_stylesheet_test_source('.probe-${index} { width: ${index + 1}px }')
	}
	if !preloaded_stylesheet_syntax_eligible(inputs[0]) { return }
	mut workers := []thread{}
	for source in inputs { workers << spawn prepare_stylesheet_in_retiring_fetch_scratch(source) }
	for worker in workers { worker.wait() }
	for source in inputs {
		mut staged := preloaded_stylesheet_syntax_.take(source) or { panic('missing stylesheet') }
		assert staged.rules.len == 1
		staged.discard()
	}
}

fn test_large_preloaded_syntax_keeps_a_separate_slot_and_converts_after_worker_exit() {
	release_unused_stylesheet_syntax()
	defer { release_unused_stylesheet_syntax() }
	mut input := strings.new_builder(320 * 1024)
	for index in 0 .. 4096 {
		input.writeln('.probe-${index} { color: red; background-image: url(asset.${index}.png) }')
	}
	source := input.str()
	assert source.len > small_preloaded_stylesheet_source_bytes
	if !preloaded_stylesheet_syntax_eligible(source) { return }
	previous := os.getenv_opt('VOX_LARGE_PRELOADED_STYLESHEET_SYNTAX')
	defer {
		if value := previous { os.setenv('VOX_LARGE_PRELOADED_STYLESHEET_SYNTAX', value, true) }
		else { os.unsetenv('VOX_LARGE_PRELOADED_STYLESHEET_SYNTAX') }
	}
	// Every site stages a large sheet; the setting 0 disables it.
	os.unsetenv('VOX_LARGE_PRELOADED_STYLESHEET_SYNTAX')
	ordinary_worker := spawn prepare_stylesheet_in_retiring_fetch_scratch(source)
	ordinary_worker.wait()
	mut ordinary := preloaded_stylesheet_syntax_.take(source) or { panic('missing ordinary large stylesheet') }
	assert ordinary.rules.len == 4096
	ordinary.discard()
	os.setenv('VOX_LARGE_PRELOADED_STYLESHEET_SYNTAX', '0', true)
	disabled_worker := spawn prepare_stylesheet_in_retiring_fetch_scratch(source, prefer_worker_selectors: true)
	disabled_worker.wait()
	assert preloaded_stylesheet_syntax_.take(source) == none
	os.unsetenv('VOX_LARGE_PRELOADED_STYLESHEET_SYNTAX')
	mut workers := []thread{}
	workers << spawn prepare_stylesheet_in_retiring_fetch_scratch(source, prefer_worker_selectors: true)
	for index in 0 .. preloaded_stylesheet_small_slots() {
		workers << spawn prepare_stylesheet_in_retiring_fetch_scratch(preloaded_stylesheet_test_source('.small-${index} { color: blue }'))
	}
	for worker in workers { worker.wait() }
	for index in 0 .. preloaded_stylesheet_small_slots() {
		mut staged := preloaded_stylesheet_syntax_.take(preloaded_stylesheet_test_source('.small-${index} { color: blue }')) or { panic('missing small stylesheet') }
		staged.discard()
	}
	mut staged := preloaded_stylesheet_syntax_.take(source) or { panic('missing large stylesheet') }
	assert staged.rules.len == 4096
	if preloaded_stylesheet_storage_setting == '0' || disable_progressive_preloaded_stylesheet_syntax {
		assert staged.storage.capacity() > 0
	} else {
		assert staged.raw_lease != unsafe { nil }
		assert staged.raw_lease.storage.capacity() > 0
	}
	assert (staged.selectors != unsafe { nil }) == (preloaded_stylesheet_selector_setting != '0')
	preloaded_stylesheet_syntax_.insert(staged)
	actual := parse_css_stylesheet_in_workspace(ParsingParams{}, source, 'https://styles.test/large.css', none, true)
	assert preloaded_stylesheet_syntax_.take(source) == none
	assert actual.rules.length() == 4096
	assert actual.rules.rules[0].selector_text() == '.probe-0'
	assert actual.rules.rules[4095].selector_text() == '.probe-4095'
	assert actual.rules.rules[4095].css_text().contains('asset.4095.png')
}

fn pause_large_preloaded_stylesheet_after_raw(source string, published chan bool, resume chan bool) {
	scratch := platform.begin_thread_scratch(preloaded_stylesheet_syntax_label)
	input := source.clone()
	mut parser := RuleSelectorParser{
		token_stream: ParserTokenStream.from_transient_source(input, 'utf-8')
	}
	rules := parser.parse_a_stylesheet(none).rules
	result, capacity := publish_large_preloaded_raw(input, rules, platform.native_thread_identity(),
		scratch) or { panic('missing raw syntax') }
	mut raw_lease := result
	defer { raw_lease.release() }
	published <- true
	_ := <-resume
	// The caller already converted and released its lease. Raw input remains
	// alive until the worker has left, and refinement cannot recreate its row.
	assert rules.len == 1
	assert input.ends_with('{ color: red }')
	refine_large_preloaded_stylesheet(input, rules, raw_lease, capacity, true)
}

fn test_large_preloaded_syntax_can_be_consumed_before_optional_refinement() {
	release_unused_stylesheet_rule_syntax()
	defer { release_unused_stylesheet_rule_syntax() }
	source := '/*' + 'padding'.repeat(5000) + '*/.item { color: red }'
	if !preloaded_stylesheet_syntax_eligible(source) { return }
	published := chan bool{}
	resume := chan bool{}
	worker := spawn pause_large_preloaded_stylesheet_after_raw(source, published, resume)
	_ := <-published
	actual := parse_css_stylesheet_in_workspace(ParsingParams{}, source,
		'https://styles.test/raw-first.css', none, true)
	resume <- true
	worker.wait()
	assert actual.rules.length() == 1
	assert actual.rules.rules[0].css_text() == '.item { color: red; }'
	assert preloaded_stylesheet_syntax_.take(source) == none
}

// A document that reaches a large sheet while its worker is still parsing it
// waits for the worker's syntax instead of parsing the same text again.
fn test_document_waits_for_a_large_preparation_in_progress() {
	release_unused_stylesheet_syntax()
	defer { release_unused_stylesheet_syntax() }
	mut builder := strings.new_builder(400 * 1024)
	for index in 0 .. 6000 {
		builder.write_string('.wait-${index} > .child-${index % 97}:hover { color: rgb(${index % 255}, 1, 2); margin: ${index % 13}px }\n')
	}
	source := builder.str()
	if !preloaded_stylesheet_syntax_eligible(source) || retain_unawaited_stylesheet_preparation { return }
	worker := spawn prepare_stylesheet_in_retiring_fetch_scratch(source, PreloadedStylesheetSyntaxOptions{})
	for {
		preloaded_stylesheet_syntax_.mutex.lock()
		started := source in preloaded_stylesheet_syntax_.preparing || preloaded_stylesheet_syntax_.large.find(source) >= 0
		preloaded_stylesheet_syntax_.mutex.unlock()
		if started { break }
	}
	mut staged := preloaded_stylesheet_syntax_.take(source) or { panic('the document parsed the sheet again') }
	assert staged.input == source
	assert staged.rules.len == 6000
	staged.discard()
	worker.wait()
}

fn test_large_preparation_reserves_distinct_bounded_worker_inputs() {
	mut cache := PreloadedStylesheetSyntaxCache{}
	huge := 'a'.repeat(concurrent_stylesheet_max_bytes + 1)
	assert cache.begin_large_preparation(huge)
	assert !cache.begin_large_preparation('a')
	cache.end_large_preparation(huge)
	assert cache.begin_large_preparation('a')
	assert !cache.begin_large_preparation('a'.clone())
	assert !cache.begin_large_preparation(huge)
	if single_staged_sheet {
		assert !cache.begin_large_preparation('b')
	} else {
		for text in ['b', 'c', 'd'] { assert cache.begin_large_preparation(text) }
		assert !cache.begin_large_preparation('e')
		cache.end_large_preparation('b')
		assert cache.begin_large_preparation('e')
		assert !cache.begin_large_preparation('d')
	}
}

fn test_large_staging_evicts_by_shared_capacity_and_claims_out_of_order() {
	mut sheets := StagedStylesheets{}
	mut retired := [preloaded_stylesheet_syntax_slots]PreloadedStylesheetSyntax{}
	for text in ['a', 'b', 'c'] {
		assert sheets.append_bounded(PreloadedStylesheetSyntax{input: text, cache_bytes: 3},
			4, 10, mut retired) == 0
	}
	assert sheets.append_bounded(PreloadedStylesheetSyntax{input: 'd', cache_bytes: 7},
		4, 10, mut retired) == 2
	assert retired[0].input == 'a' && retired[1].input == 'b'
	assert sheets.bytes == 10
	last := sheets.claim('d') or { panic('newest sheet missing') }
	assert last.input == 'd' && sheets.bytes == 3
	assert sheets.claim('d') == none
	assert sheets.claim('c')?.input == 'c'
	assert sheets.bytes == 0 && sheets.count == 0
}

fn test_concurrent_large_preparations_keep_independent_leases_after_workers_exit() {
	if single_staged_sheet { return }
	release_unused_stylesheet_syntax()
	defer { release_unused_stylesheet_syntax() }
	mut inputs := []string{}
	mut workers := []thread{}
	for i in 0 .. large_stylesheet_workers {
		text := '/*' + 'x'.repeat(small_preloaded_stylesheet_source_bytes) + '*/ .probe-${i} { color: blue }'
		if !preloaded_stylesheet_syntax_eligible(text) { return }
		inputs << text
		workers << spawn prepare_stylesheet_in_retiring_fetch_scratch(text)
	}
	for worker in workers { worker.wait() }
	assert preloaded_stylesheet_syntax_.large.count == inputs.len
	assert preloaded_stylesheet_syntax_.large.bytes > 0
	for i in [2, 0, 3, 1] {
		actual := parse_css_stylesheet_in_workspace(ParsingParams{}, inputs[i], 'https://styles.test/${i}.css', none, true)
		assert actual.rules.rules[0].selector_text() == '.probe-${i}'
		assert preloaded_stylesheet_syntax_.take(inputs[i]) == none
	}
	assert preloaded_stylesheet_syntax_.large.bytes == 0
}

fn test_large_preparations_share_the_input_budget_in_either_arrival_order() {
	if single_staged_sheet { return }
	large := 'a'.repeat(3 * stylesheet_worker_share)
	small := 'b'.repeat(stylesheet_worker_share)
	extra := 'c'.repeat(small_preloaded_stylesheet_source_bytes + 1)
	for reverse in [false, true] {
		mut cache := PreloadedStylesheetSyntaxCache{}
		first := if reverse { small } else { large }
		second := if reverse { large } else { small }
		assert cache.begin_large_preparation(first)
		assert cache.begin_large_preparation(second) == !fixed_stylesheet_worker_budget
		if fixed_stylesheet_worker_budget { continue }
		assert !cache.begin_large_preparation(extra)
		cache.end_large_preparation(small)
		assert cache.begin_large_preparation(extra)
		assert !cache.begin_large_preparation(small)
		cache.end_large_preparation(large)
		assert cache.begin_large_preparation(small)
	}
}

fn test_preparation_rejects_a_single_byte_over_the_shared_limit() {
	mut cache := PreloadedStylesheetSyntaxCache{}
	large := 'a'.repeat(3 * stylesheet_worker_share)
	assert cache.begin_large_preparation(large)
	assert !cache.begin_large_preparation('b'.repeat(stylesheet_worker_share + 1))
	cache.end_large_preparation(large)
	assert cache.begin_large_preparation('c'.repeat(concurrent_stylesheet_max_bytes + 1))
	assert !cache.begin_large_preparation(large)
}
