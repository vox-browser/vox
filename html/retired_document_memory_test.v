module html

import dom
import platform
import strings

// Retiring a document frees its nodes even while permanent memory, such as its
// own Document record, still holds pointers to them. A page's document is in
// the collected heap; the short-lived resource-discovery document is not.

@[noinline]
fn retired_document_markup(rows int) string {
	mut text := strings.new_builder(rows * 160)
	text.write_string('<!doctype html><html><head><title>t</title><meta name="a" content="b"></head><body>')
	for row in 0 .. rows {
		text.write_string('<div class="row r${row % 50}" data-x="${row}"><span>item ${row}</span><a href="#${row}" id="a${row}">link</a><p>text</p></div>')
	}
	return text.str()
}

@[noinline]
fn retired_document_open(markup string, collected bool) &dom.Document {
	persistent := platform.enter_persistent()
	mut document := dom.Document.create(dom.url_about_blank())
	if collected { document.enable_native_storage() } else { document.enable_transient_native_storage() }
	platform.leave_persistent(persistent)
	mut storage := document.native_storage()
	mut allocations := storage.enter_nested()
	document.set_allow_declarative_shadow_roots(true)
	mut parser := HTMLParser.create_with_scripting_mode(document, markup, dom.ParserScriptingMode.inert)
	parser.resource_discovery_only = true
	parser.run()
	// Use the tables a page fills: ids, collections and cached lookups.
	assert document.get_element_by_id('a3') or { panic('no element') }.get_attribute_value('href') == '#3'
	assert document.get_elements_by_class_name('r1').length() > 0
	allocations.finish()
	return document
}

@[noinline]
fn retired_document_close(document &dom.Document) {
	mut retiring := unsafe { &dom.Document(document) }
	retiring.destroy_a_document_and_its_descendants()
	retiring.finalize()
	retiring.release_native_storage()
}

// What a document's nodes take in the collected heap, open and retired.
fn retired_document_cycle(markup string) (i64, i64) {
	before := platform.js_heap_allocated_total()
	document := retired_document_open(markup, false)
	// Permanent memory often keeps such lists.
	persistent := platform.enter_persistent()
	stale := &[document.document_element() or { panic('no element') }]
	platform.leave_persistent(persistent)
	routed := platform.js_heap_allocated_total() - before
	arena := document.native_storage().arena
	used := i64(arena.usage().used)
	retired_document_close(document)
	assert stale.len == 1
	return routed, used
}

fn test_a_transient_document_stays_out_of_the_collected_heap() {
	$if !prealloc { return }
	if platform.js_heap_enter() != 0 { platform.js_heap_leave(1) }
	markup := retired_document_markup(4000)
	blocks := platform.thread_arena_usage().capacity
	mut capacity := i64(0)
	for round in 0 .. 4 {
		routed, used := retired_document_cycle(markup)
		assert routed < 100_000, 'round ${round}: ${routed} bytes collected'
		assert used > 8_000_000
		if round == 1 { capacity = i64(platform.thread_arena_usage().capacity) }
	}
	// Later documents reuse what earlier ones released.
	assert i64(platform.thread_arena_usage().capacity) - capacity < 8_000_000, 'grew from ${blocks} through ${capacity}'
}

fn test_a_page_document_uses_the_collected_heap() {
	$if !vox_js_heap ? { return }
	if platform.js_heap_enter() != 0 { platform.js_heap_leave(1) }
	if !platform.js_heap_enabled() { return }
	mut document := dom.Document.create(dom.url_about_blank())
	document.enable_native_storage()
	assert platform.js_heap_routes(document.native_storage().arena)
	document.finalize()
	document.release_native_storage()
	mut transient := dom.Document.create(dom.url_about_blank())
	transient.enable_transient_native_storage()
	assert !platform.js_heap_routes(transient.native_storage().arena)
	transient.finalize()
	transient.release_native_storage()
}

@[noinline]
fn retired_page_open_and_close(markup string) (i64, voidptr) {
	document := retired_document_open(markup, true)
	element := document.document_element() or { panic('no element') }
	persistent := platform.enter_persistent()
	stale := [element]
	platform.leave_persistent(persistent)
	assert document.native_storage().arena.contains(voidptr(element))
	cell := platform.js_heap_weak_cell_new(voidptr(element))
	open := platform.js_heap_bytes()
	retired_document_close(document)
	assert platform.js_heap_has_retired()
	// The document stays readable until the collection.
	assert unsafe { stale[0] }.local_name() == 'html'
	return open, cell
}

fn test_a_retired_page_returns_its_memory() {
	$if !vox_js_heap ? { return }
	if platform.js_heap_enter() != 0 { platform.js_heap_leave(1) }
	if !platform.js_heap_enabled() { return }
	markup := retired_document_markup(4000)
	_, _ := retired_page_open_and_close(retired_document_markup(10))
	base := platform.js_heap_collect()
	for round in 0 .. 12 {
		open, cell := retired_page_open_and_close(markup)
		left := platform.js_heap_collect()
		assert open - base > 8_000_000
		assert platform.js_heap_weak_cell_read(cell) == unsafe { nil }
		assert left - base < (open - base) / 8, 'round ${round}: ${left - base} of ${open - base} bytes stayed'
	}
}
