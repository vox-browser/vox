@[has_globals]
module html

import dom
import css
import page
import platform

@[heap]
struct ParserEndLayoutProbe {
mut:
	calls int
}

fn parser_end_count_layout(target voidptr, _ &dom.Document, _ f64, _ f64, _ bool) voidptr {
	mut probe := unsafe { &ParserEndLayoutProbe(target) }
	probe.calls++
	return unsafe { nil }
}

// A rendered document's completion task flushes layout and returns to the
// load-delay phase when that starts a download, so the progress check that
// precedes it leaves the whole-document layout to that task.
fn test_parser_end_leaves_the_readiness_layout_to_the_completion_task() {
	for rendering in [false, true] {
		mut document := parse_document('<!doctype html><p>pending load</p>')
		defer { document.finalize() }
		_ = WindowModel.create_top_level(document, none, 'parser-font-delay')!
		probe := &ParserEndLayoutProbe{}
		document.set_layout_update_hook(dom.DocumentLayoutUpdateHook{target:probe,callback:parser_end_count_layout})
		mut fonts := css.FontFaceSet.create_for_font_computer(css.FontComputer.create_for_document(document))
		mut face := &css.FontFaceObject{family_:'ParserPendingFont',status_:.loading}
		if rendering { face.font_download_timer_start_ns_ = i64(1) }
		fonts.add(face)!
		document.set_font_face_set(fonts)
		mut delayer := dom.DocumentLoadEventDelayer.new(mut document)
		mut state := HTMLParserEndState.create(document, none)
		state.phase_ = .waiting_for_load_event_delay
		state.check_progress()
		assert state.phase() == .waiting_for_load_event_delay
		assert probe.calls == 0
		delayer.finish()
		state.check_progress()
		assert probe.calls == 0
		assert state.phase() == .completion_queued
		process_event_loop_until(fn [state] () bool {
			return state.phase() == .completed
		})
		assert probe.calls > 0
		assert state.phase() == .completed
	}
}

__global html_parser_end_executed_scripts []string

fn html_parser_end_execute_script(_ ScriptElementType, source string, _ dom.URL) ! {
	unsafe {
		html_parser_end_executed_scripts << source
	}
}

fn process_event_loop_until(condition fn () bool) {
	mut event_loop := main_thread_event_loop()
	for _ in 0 .. 12 {
		if condition() {
			return
		}
		event_loop.process()
	}
}

@[heap]
struct ParserEndEventOrder {
mut:
	events []string
}

fn test_parser_end_without_deferred_scripts_queues_readiness_before_later_tasks() {
	mut document := dom.Document.create(dom.URL{value: 'https://example.test/parser-ready-order'})
	defer { document.finalize() }
	_ = WindowModel.create_top_level(document, none, 'parser-ready-order')!
	document.set_ready_to_run_scripts()
	mut order := &ParserEndEventOrder{}
	unsafe { &dom.EventTarget(document) }.add_event_listener_without_options('DOMContentLoaded',
		dom.IDLEventListener.create(&dom.CallbackType{
		handle_event: fn [mut order] (_ &dom.Event, _ ?&dom.EventTarget) dom.JSValue {
			order.events << 'DOMContentLoaded'
			return dom.js_undefined()
		}
	}))
	queue_a_task(.dom_manipulation, main_thread_event_loop(), document, fn [mut order] () {
		order.events << 'before EOF'
	})
	HTMLParser.the_end(document, none)
	assert document.readiness() == .interactive
	assert order.events.len == 0
	queue_a_task(.dom_manipulation, main_thread_event_loop(), document, fn [mut order] () {
		order.events << 'after EOF'
	})
	process_event_loop_until(fn [order] () bool { return order.events.len == 3 })
	if retain_parser_end_progress_turn || eager_parser_end_layout {
		assert order.events == ['before EOF', 'after EOF', 'DOMContentLoaded']
	} else {
		assert order.events == ['before EOF', 'DOMContentLoaded', 'after EOF']
	}
	process_event_loop_until(fn [document] () bool { return document.readiness() == .complete })
	assert document.readiness() == .complete
	assert order.events.len == 3
}

fn test_parser_end_dispatches_readiness_after_pending_microtasks() {
	mut document := dom.Document.create(dom.URL{value: 'https://example.test/parser-ready-microtask'})
	defer { document.finalize() }
	_ = WindowModel.create_top_level(document, none, 'parser-ready-microtask')!
	document.set_ready_to_run_scripts()
	mut order := &ParserEndEventOrder{}
	unsafe { &dom.EventTarget(document) }.add_event_listener_without_options('DOMContentLoaded',
		dom.IDLEventListener.create(&dom.CallbackType{
		handle_event: fn [mut order] (_ &dom.Event, _ ?&dom.EventTarget) dom.JSValue {
			order.events << 'DOMContentLoaded'
			return dom.js_undefined()
		}
	}))
	HTMLParser.the_end(document, none)
	queue_a_microtask(document, fn [mut order] () {
		order.events << 'microtask'
	})
	assert order.events.len == 0
	process_event_loop_until(fn [document] () bool { return document.readiness() == .complete })
	assert document.readiness() == .complete
	assert order.events == ['microtask', 'DOMContentLoaded']
}

fn test_parser_end_queues_load_from_the_dom_content_loaded_task() {
	mut document := dom.Document.create(dom.URL{value: 'https://example.test/parser-ready-load'})
	defer { document.finalize() }
	_ = WindowModel.create_top_level(document, none, 'parser-ready-load')!
	document.set_ready_to_run_scripts()
	HTMLParser.the_end(document, none)
	state := unsafe { &HTMLParserEndState(document.html_parser_end_state()) }
	process_event_loop_until(fn [document] () bool { return document.has_claimed_dom_content_loaded() })
	assert document.has_claimed_dom_content_loaded()
	assert document.readiness() == .interactive
	if !eager_parser_end_layout && !retain_parser_end_progress_turn {
		if retain_parser_load_progress_turn || retain_parser_end_progress_layout {
			assert state.phase() == .waiting_for_asap_scripts
		} else {
			assert state.phase() == .completion_queued
			assert !state.has_pending_check()
		}
	}
	process_event_loop_until(fn [document] () bool { return document.readiness() == .complete })
	assert document.readiness() == .complete
}

fn test_parser_end_queues_load_only_after_the_last_local_delay() {
	mut document := dom.Document.create(dom.URL{value: 'https://example.test/parser-load-order'})
	defer { document.finalize() }
	_ = WindowModel.create_top_level(document, none, 'parser-load-order')!
	document.set_ready_to_run_scripts()
	mut order := &ParserEndEventOrder{}
	unsafe { &dom.EventTarget(document) }.add_event_listener_without_options('readystatechange',
		dom.IDLEventListener.create(&dom.CallbackType{
		handle_event: fn [document, mut order] (_ &dom.Event, _ ?&dom.EventTarget) dom.JSValue {
			if document.readiness() == .complete { order.events << 'complete' }
			return dom.js_undefined()
		}
	}))
	mut first := dom.DocumentLoadEventDelayer.new(mut document)
	mut last := dom.DocumentLoadEventDelayer.new(mut document)
	HTMLParser.the_end(document, none)
	state := unsafe { &HTMLParserEndState(document.html_parser_end_state()) }
	process_event_loop_until(fn [state] () bool { return state.phase() == .waiting_for_load_event_delay })
	assert state.phase() == .waiting_for_load_event_delay
	assert document.has_claimed_dom_content_loaded()

	first.finish()
	if !retain_parser_load_progress_turn && !retain_parser_end_progress_layout {
		assert !state.has_pending_check()
	}
	queue_a_task(.dom_manipulation, main_thread_event_loop(), document, fn [mut order] () {
		order.events << 'before release'
	})
	last.finish()
	assert document.readiness() == .interactive
	queue_a_task(.dom_manipulation, main_thread_event_loop(), document, fn [mut order] () {
		order.events << 'after release'
	})
	queue_a_microtask(document, fn [mut order] () {
		order.events << 'microtask'
	})
	process_event_loop_until(fn [order] () bool { return order.events.len == 4 })
	assert 'microtask' in order.events
	assert order.events.index('microtask') < order.events.index('complete')
	tasks := order.events.filter(it != 'microtask')
	if retain_parser_load_progress_turn || retain_parser_end_progress_layout {
		assert tasks == ['before release', 'after release', 'complete']
	} else {
		assert tasks == ['before release', 'complete', 'after release']
	}
	assert document.readiness() == .complete
	assert state.phase() == .completed
}

fn test_parser_end_completion_rechecks_delays_from_microtasks() {
	mut document := dom.Document.create(dom.URL{value: 'https://example.test/parser-load-microtask'})
	defer { document.finalize() }
	_ = WindowModel.create_top_level(document, none, 'parser-load-microtask')!
	document.set_ready_to_run_scripts()
	mut original := dom.DocumentLoadEventDelayer.new(mut document)
	HTMLParser.the_end(document, none)
	state := unsafe { &HTMLParserEndState(document.html_parser_end_state()) }
	process_event_loop_until(fn [state] () bool { return state.phase() == .waiting_for_load_event_delay })
	assert state.phase() == .waiting_for_load_event_delay
	mut new_delay := &ParserEndLateResourceProbe{}
	original.finish()
	queue_a_microtask(document, fn [document, mut new_delay] () {
		mut owner := unsafe { &dom.Document(document) }
		new_delay.load_delayer = dom.DocumentLoadEventDelayer.new(mut owner)
		new_delay.resource_added = true
	})
	process_event_loop_until(fn [state, new_delay] () bool {
		return new_delay.resource_added && state.phase() == .waiting_for_load_event_delay
	})
	assert new_delay.resource_added
	assert state.phase() == .waiting_for_load_event_delay
	assert document.readiness() == .interactive
	new_delay.load_delayer.finish()
	process_event_loop_until(fn [document] () bool { return document.readiness() == .complete })
	assert document.readiness() == .complete
}

fn test_parser_end_state_resumes_each_async_phase() {
	unsafe {
		html_parser_end_executed_scripts.clear()
	}
	mut document := dom.Document.create(dom.URL{ value: 'https://example.test/' })
	_ = WindowModel.create_top_level(document, none, 'parser-end-test')!
	document.set_ready_to_run_scripts()

	mut script := HTMLScriptElementModel.create(document.base_url())
	script.set_parser_document(document)
	script.set_text('deferred()')
	script.set_execute_hook(html_parser_end_execute_script)
	script.prepare_script(document)
	mut script_element := document.create_element('script')!
	dom_script := unsafe { &dom.HTMLScriptElement(script_element) }
	attach_html_script_element_model(dom_script, script)
	document.add_script_to_execute_when_parsing_has_finished(dom_script)
	document.add_script_to_execute_as_soon_as_possible(dom_script)

	mut blocking_style := document.create_element('style')!
	document.script_blocking_style_sheet_set << blocking_style
	mut load_delayer := dom.DocumentLoadEventDelayer.new(mut document)

	HTMLParser.the_end(document, none)
	assert document.readiness() == .interactive
	assert document.has_html_parser_end_state()
	state := unsafe { &HTMLParserEndState(document.html_parser_end_state()) }
	process_event_loop_until(fn [state] () bool {
		return !state.has_pending_check()
	})
	assert state.phase() == .waiting_for_deferred_scripts
	unsafe {
		assert html_parser_end_executed_scripts.len == 0
	}

	document.script_blocking_style_sheet_set.clear()
	document.schedule_html_parser_end_check()
	process_event_loop_until(fn [state] () bool {
		return state.phase() == .waiting_for_asap_scripts
	})
	unsafe {
		assert html_parser_end_executed_scripts == ['deferred()']
	}

	document.take_scripts_to_execute_as_soon_as_possible()
	document.schedule_html_parser_end_check()
	process_event_loop_until(fn [state] () bool {
		return state.phase() == .waiting_for_load_event_delay
	})
	assert document.has_html_parser_end_state()

	load_delayer.finish()
	process_event_loop_until(fn [document] () bool {
		return !document.has_html_parser_end_state()
	})
	assert state.phase() == .completed
	assert document.document_ready_for_post_load_tasks()
	process_event_loop_until(fn [document] () bool {
		return document.readiness() == .complete
	})
	assert document.readiness() == .complete
}

// The readiness layout, which lets lazily selected fonts delay the load event,
// runs after DOMContentLoaded listeners, so it includes their DOM changes
// instead of preceding them with a separate layout.
fn test_parser_end_flushes_readiness_layout_after_dom_content_loaded_listeners() {
	mut document := dom.Document.create(dom.URL{ value: 'https://example.test/listeners-first' })
	_ = WindowModel.create_top_level(document, none, 'parser-end-listener-order')!
	document.set_ready_to_run_scripts()
	probe := &ParserEndLayoutProbe{}
	document.set_layout_update_hook(dom.DocumentLayoutUpdateHook{target:probe,callback:parser_end_count_layout})
	at_listener := &ParserEndLayoutProbe{calls: -1}
	unsafe { &dom.EventTarget(document) }.add_event_listener_without_options('DOMContentLoaded',
		dom.IDLEventListener.create(&dom.CallbackType{
		handle_event: fn [probe, at_listener] (_ &dom.Event, _ ?&dom.EventTarget) dom.JSValue {
			mut seen := unsafe { &ParserEndLayoutProbe(at_listener) }
			seen.calls = probe.calls
			return dom.js_undefined()
		}
	}))
	mut load_delayer := dom.DocumentLoadEventDelayer.new(mut document)
	HTMLParser.the_end(document, none)
	state := unsafe { &HTMLParserEndState(document.html_parser_end_state()) }
	process_event_loop_until(fn [state] () bool {
		return state.phase() == .waiting_for_load_event_delay
	})
	assert state.phase() == .waiting_for_load_event_delay
	assert at_listener.calls == 0
	load_delayer.finish()
	process_event_loop_until(fn [document] () bool {
		return document.readiness() == .complete
	})
	assert probe.calls > 0
	assert document.readiness() == .complete
}

@[heap]
struct ParserEndLateResourceProbe {
mut:
	calls           int
	resource_added  bool
	resource_loaded bool
	load_delayer    dom.DocumentLoadEventDelayer
}

fn parser_end_discover_late_resource(target voidptr, document &dom.Document, _ f64, _ f64, _ bool) voidptr {
	mut probe := unsafe { &ParserEndLateResourceProbe(target) }
	probe.calls++
	if probe.resource_added && !probe.resource_loaded {
		probe.resource_loaded = true
		mut owner := unsafe { &dom.Document(document) }
		probe.load_delayer = dom.DocumentLoadEventDelayer.new(mut owner)
	}
	return unsafe { nil }
}

// Ladybird 03ada6df57bf: a task between the initial readiness check and the
// completion task can add a CSS image whose request starts in layout.
fn test_parser_end_completion_rechecks_layout_started_resource_delays() {
	mut document := parse_document('<!doctype html><p id="target">late image</p>')
	defer { document.finalize() }
	_ = WindowModel.create_top_level(document, none, 'parser-end-late-resource')!
	document.update_readiness(.interactive)
	probe := &ParserEndLateResourceProbe{}
	document.set_layout_update_hook(dom.DocumentLayoutUpdateHook{
		target: probe
		callback: parser_end_discover_late_resource
	})
	mut state := HTMLParserEndState.create(document, none)
	document.set_html_parser_end_state(voidptr(state), html_parser_end_state_schedule_callback)
	state.phase_ = .waiting_for_load_event_delay
	queue_a_task(.dom_manipulation, main_thread_event_loop(), document, fn [document, probe] () {
		mut target := document.get_element_by_id('target') or { panic('missing target') }
		target.set_attribute_value('style', 'background-image: url(late.png)')
		mut pending := unsafe { &ParserEndLateResourceProbe(probe) }
		pending.resource_added = true
	})
	state.check_progress()
	assert state.phase() == .completion_queued
	assert probe.calls == 0
	assert !document.anything_is_delaying_the_load_event()

	process_event_loop_until(fn [state] () bool {
		return state.phase() != .completion_queued
	})
	assert state.phase() == .waiting_for_load_event_delay
	assert document.readiness() == .interactive
	assert document.has_html_parser_end_state()
	assert probe.calls >= 1
	assert probe.resource_loaded
	assert document.anything_is_delaying_the_load_event()

	mut completed := unsafe { &ParserEndLateResourceProbe(probe) }
	completed.load_delayer.finish()
	process_event_loop_until(fn [document] () bool {
		return document.readiness() == .complete
	})
	assert state.phase() == .completed
	assert !document.has_html_parser_end_state()
	assert !document.anything_is_delaying_the_load_event()
}

fn test_parser_end_container_style_query_keeps_parent_storage_and_restores_child_owner() {
	$if !prealloc { return }
	for parent_already_entered in [false, true] {
		page_owner := page.Page.create(1)!
		url := dom.URL{value: 'https://parser-parent-storage.example/'}
		mut parent := create_navigation_document_for_page(url, url.origin(), none,
			unsafe { &dom.Page(page_owner) })!
		parent.enable_native_storage()
		mut parent_scope := enter_html_document_storage(parent)
		parse_html_from_a_string(parent, '<!doctype html><iframe id="frame" style="display:block"></iframe>')
		mut frame := parent.get_element_by_id('frame')?
		mut navigable := create_child_navigable_for_element(frame)!
		mut child := navigable.active_document()?
		child.enable_native_storage()
		defer {
			navigable.host_navigable().remove_from_all_navigables()
			child.finalize()
			child.release_native_storage()
			parent.finalize()
			parent.release_native_storage()
		}
		parent_storage := parent.native_storage()
		child_storage := child.native_storage()
		assert voidptr(parent_storage) != voidptr(child_storage)
		css.css_style_computer_for(parent)
		parent.update_style()
		previous_style := frame.el_computed_properties()?
		assert !previous_style.display().is_none()
		// Model a parent mutation after the first readiness layout but before
		// the child's completion task checks whether its container is rendered.
		frame.set_attribute_value('style', 'display:none')
		if !parent_already_entered { parent_scope.finish() }

		mut child_scope := enter_html_document_storage(child)
		assert !parser_end_navigable_container_is_rendered(child)
		assert voidptr(platform.current_retained_arena()) == voidptr(child_storage)
		child_payload := 'child allocation after the parent query'.repeat(32)
		assert child_storage.arena.contains(child_payload.str)
		style := frame.el_computed_properties()?
		assert voidptr(style) != voidptr(previous_style)
		assert style.display().is_none()
		assert parent_storage.arena.contains(style)
		assert !child_storage.arena.contains(style)
		child_scope.finish()
		if parent_already_entered {
			assert voidptr(platform.current_retained_arena()) == voidptr(parent_storage)
		}
		parent_scope.finish()
	}
}
