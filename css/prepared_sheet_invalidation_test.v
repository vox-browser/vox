module css

import dom
import strings

fn prepared_invalidation_document() (&dom.Document, &dom.Element) {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_document_type(.html)
	mut html := document.create_element('html') or { panic(err) }
	mut head := document.create_element('head') or { panic(err) }
	mut body := document.create_element('body') or { panic(err) }
	mut document_node := document.as_node()
	document_node.append_child(html.as_node()) or { panic(err) }
	mut html_node := html.as_node()
	html_node.append_child(head.as_node()) or { panic(err) }
	html_node.append_child(body.as_node()) or { panic(err) }
	return document, head
}

fn prepared_invalidation_add_sheet(document &dom.Document, head &dom.Element, text string) {
	mut owner := document.create_element('style') or { panic(err) }
	mut owner_node := owner.as_node()
	owner_node.append_child(document.create_text_node(text).as_node()) or { panic(err) }
	mut head_node := head.as_node()
	head_node.append_child(owner.as_node()) or { panic(err) }
}

// Selector shapes whose invalidation data differ: descendants, siblings,
// :has(), attributes, structural pseudo-classes, :not() and :is().
fn prepared_invalidation_sheet(rules int) string {
	mut out := strings.new_builder(rules * 48)
	for index in 0 .. rules {
		out.write_string(match index % 12 {
			0 { '.card-${index % 97} .title-${index % 13}' }
			1 { '#item-${index} > span' }
			2 { '.row-${index % 31} + .row-${(index + 1) % 31}' }
			3 { 'div[data-kind="${index % 17}"] a' }
			4 { '.list-${index % 23} li:nth-child(2n+1)' }
			5 { 'section:has(> .badge-${index % 19}) h2' }
			6 { '.menu-${index % 29}:not(.open) .item' }
			7 { ':is(.a-${index % 11}, .b-${index % 7}) ~ p' }
			8 { 'ytd-item-${index % 41}[hidden] .x' }
			9 { '.btn-${index % 37}:hover > svg' }
			10 { '@media (min-width: 1px) { .m-${index % 53} .n' }
			else { 'html.theme-${index % 5} body .c-${index}' }
		})
		out.write_string(' { color: red }')
		if index % 12 == 10 { out.write_string(' }') }
		out.write_u8(`\n`)
	}
	return out.str()
}

fn prepared_invalidation_snapshot(document &dom.Document) map[string]&InvalidationPlan {
	mut scope := css_style_scope_for_document(document)
	scope.build_rule_cache_if_needed()
	data := scope.style_invalidation_data or { panic('no invalidation data') }
	return data.invalidation_plans.clone()
}

// A large sheet's invalidation data built on a worker and published equals the
// data the main thread builds selector by selector.
fn test_worker_built_sheet_invalidation_matches_the_serial_build() {
	text := prepared_invalidation_sheet(2400)
	small_sheet := '.small { color: blue } .card-3 .other { color: blue } #item-1 ~ b { color: blue } section:has(.badge-4) { color: blue }'
	previous := prepared_rule_invalidation_minimum_rules
	previous_per_worker := prepared_rule_invalidation_selectors_per_worker
	defer {
		prepared_rule_invalidation_minimum_rules = previous
		prepared_rule_invalidation_selectors_per_worker = previous_per_worker
	}
	prepared_rule_invalidation_minimum_rules = 1000
	// Three workers (on hosts with four or more cores), whose parts share some
	// dependencies with each other and with the earlier sheet.
	prepared_rule_invalidation_selectors_per_worker = 800
	mut prepared_document, prepared_head := prepared_invalidation_document()
	defer { prepared_document.finalize() }
	// An earlier sheet shares some of the large sheet's dependencies, which
	// merge rather than adopt the worker's plans.
	prepared_invalidation_add_sheet(prepared_document, prepared_head, small_sheet)
	prepared_invalidation_add_sheet(prepared_document, prepared_head, text)
	sheets := css_style_scope_for_document(prepared_document).stylesheets_for_cascade_origin(.author)
	large := sheets.filter(it.rules != unsafe { nil } && it.rules.length() > 1000)
	assert large.len == 1
	if serial_rule_invalidation {
		assert large[0].prepared_invalidation_ == unsafe { nil }
	} else {
		assert large[0].prepared_invalidation_ != unsafe { nil }
		assert large[0].prepared_invalidation_.parts.len == prepared_invalidation_worker_count(2400)
	}
	prepared := prepared_invalidation_snapshot(prepared_document)
	// Consumed by the build, which later builds do not repeat.
	assert large[0].prepared_invalidation_ == unsafe { nil }

	prepared_rule_invalidation_minimum_rules = 1 << 30
	mut serial_document, serial_head := prepared_invalidation_document()
	defer { serial_document.finalize() }
	prepared_invalidation_add_sheet(serial_document, serial_head, small_sheet)
	prepared_invalidation_add_sheet(serial_document, serial_head, text)
	serial := prepared_invalidation_snapshot(serial_document)

	assert prepared.len == serial.len
	assert prepared.len > 500
	for key, plan in serial {
		other := prepared[key] or { panic('missing plan ${key}') }
		assert invalidation_plans_equal(plan, other), key
	}
	// A later complete build of the same document analyzes the selectors
	// again and reaches the same data.
	mut scope := css_style_scope_for_document(prepared_document)
	scope.invalidate_rule_cache()
	rebuilt := prepared_invalidation_snapshot(prepared_document)
	assert rebuilt.len == serial.len
	for key, plan in serial {
		assert invalidation_plans_equal(plan, rebuilt[key] or { panic('missing rebuilt plan ${key}') }), key
	}
}

// Rules added after the worker started are analyzed by the build itself.
fn test_rules_inserted_after_preparation_still_reach_the_invalidation_data() {
	previous := prepared_rule_invalidation_minimum_rules
	defer { prepared_rule_invalidation_minimum_rules = previous }
	prepared_rule_invalidation_minimum_rules = 1000
	mut document, head := prepared_invalidation_document()
	defer { document.finalize() }
	prepared_invalidation_add_sheet(document, head, prepared_invalidation_sheet(1200))
	sheets := css_style_scope_for_document(document).stylesheets_for_cascade_origin(.author)
	mut sheet := sheets[0]
	sheet.insert_rule('.inserted-after-preparation .target { color: green }', 0) or { panic(err) }
	plans := prepared_invalidation_snapshot(document)
	assert 'class:inserted-after-preparation' in plans || plans.keys().any(it.contains('inserted-after-preparation'))
}

// A sheet that joins after the first build extends the rule cache, which
// stages its invalidation data in an arena of its own (prealloc builds).
fn test_worker_built_invalidation_publishes_into_an_extended_rule_cache() {
	text := prepared_invalidation_sheet(1500)
	previous := prepared_rule_invalidation_minimum_rules
	previous_per_worker := prepared_rule_invalidation_selectors_per_worker
	defer {
		prepared_rule_invalidation_minimum_rules = previous
		prepared_rule_invalidation_selectors_per_worker = previous_per_worker
	}
	prepared_rule_invalidation_selectors_per_worker = 700
	mut documents := []&dom.Document{}
	mut snapshots := []map[string]&InvalidationPlan{}
	for minimum in [1000, 1 << 30] {
		prepared_rule_invalidation_minimum_rules = minimum
		mut document, head := prepared_invalidation_document()
		prepared_invalidation_add_sheet(document, head, '.first { color: blue }')
		mut scope := css_style_scope_for_document(document)
		scope.build_rule_cache_if_needed()
		extensions := rule_cache_extension_count()
		prepared_invalidation_add_sheet(document, head, text)
		prepared_invalidation_snapshot(document)
		assert rule_cache_extension_count() == extensions + 1
		// Ordinary allocations still work after the publication.
		mut probe := []string{}
		for index in 0 .. 1000 { probe << 'probe-${index}' }
		assert probe[999] == 'probe-999'
		// A later sheet extends the plans the scope adopted from the worker.
		prepared_invalidation_add_sheet(document, head, '.card-5 .later > i { color: blue } .row-2 ~ .later { color: blue }')
		snapshot := prepared_invalidation_snapshot(document)
		assert rule_cache_extension_count() == extensions + 2
		documents << document
		snapshots << snapshot
	}
	defer { for mut document in documents { document.finalize() } }
	assert snapshots[0].len == snapshots[1].len
	for key, plan in snapshots[1] {
		assert invalidation_plans_equal(plan, snapshots[0][key] or { panic('missing plan ${key}') }), key
	}
}
