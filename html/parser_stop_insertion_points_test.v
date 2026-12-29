module html

import dom

fn test_discard_insertion_points_clears_saved_points_and_keeps_restore_stack() {
	mut tokenizer := HTMLTokenizer.new('abcdef')
	tokenizer.insertion_point = 2
	tokenizer.store_insertion_point()
	tokenizer.insertion_point = 4
	tokenizer.store_insertion_point()
	tokenizer.insertion_point = 6

	tokenizer.discard_insertion_points()
	assert !tokenizer.is_insertion_point_defined()
	// The scripts that saved these entries still pop them while unwinding.
	assert tokenizer.old_insertion_points.len == 2
	for saved in tokenizer.old_insertion_points {
		assert saved == none
	}
	tokenizer.restore_insertion_point()
	assert !tokenizer.is_insertion_point_defined()
	tokenizer.restore_insertion_point()
	assert !tokenizer.is_insertion_point_defined()
	assert tokenizer.old_insertion_points.len == 0
}

fn parser_stop_document() !&dom.Document {
	address := dom.URL{value: 'https://parser-stop.test/page'}
	mut document := create_navigation_document(address, address.origin(), none)!
	document.set_document_type(.html)
	document.set_ready_to_run_scripts()
	install_document_fragment_parsing_hook(document)
	return document
}

// The end of parsing must not let a still-executing script restore an
// insertion point into the stopped parser.
fn test_parser_end_discards_insertion_points_saved_by_unwinding_scripts() {
	mut document := parser_stop_document()!
	defer { document.finalize() }
	mut parser := HTMLParser.create(document, '<!doctype html><p>x</p>')
	parser.tokenizer.insertion_point = 3
	parser.tokenizer.store_insertion_point()
	parser.tokenizer.insertion_point = 7
	parser.tokenizer.store_insertion_point()
	parser.tokenizer.insertion_point = 9

	HTMLParser.the_end(document, parser)
	assert !parser.tokenizer.is_insertion_point_defined()
	assert parser.tokenizer.old_insertion_points.len == 2
	parser.tokenizer.restore_insertion_point()
	assert !parser.tokenizer.is_insertion_point_defined()
	parser.tokenizer.restore_insertion_point()
	assert !parser.tokenizer.is_insertion_point_defined()
}

@[heap]
struct ParserStopObservation {
mut:
	executed           []string
	saved_before_close int
	saved_after_close  int = -1
	stack_after_close  int
}

// document.close() from a script that document.write() inserted finishes the
// script-created parser while that script's end tag still holds a saved
// insertion point. Restoring it afterwards must leave the point undefined.
fn test_document_close_inside_written_script_leaves_no_insertion_point() {
	mut document := parser_stop_document()!
	defer { document.finalize() }
	mut seed := HTMLParser.create(document, '<!doctype html><p>seed</p>')
	seed.run()
	parser_stop_drain_tasks()
	document.open()!
	mut parser := unsafe { &HTMLParser(document.parser.target) }
	assert parser.is_script_created()
	observation := &ParserStopObservation{}
	parser.set_script_execute_hook_with_element(fn [document, observation, parser] (_ &dom.HTMLScriptElement, _ ScriptElementType, source string, _ dom.URL) ! {
		mut observed := unsafe { &ParserStopObservation(observation) }
		observed.executed << source
		// The script end tag saved the write's insertion point before running us.
		observed.saved_before_close = parser.tokenizer.old_insertion_points.filter(it != none).len
		mut owner := unsafe { &dom.Document(document) }
		owner.close()!
		observed.saved_after_close = parser.tokenizer.old_insertion_points.filter(it != none).len
		observed.stack_after_close = parser.tokenizer.old_insertion_points.len
	})
	document.write_strings(['<!doctype html><body><script>closer</script><p id="after">after</p>'])!
	assert observation.executed == ['closer']
	assert observation.saved_before_close > 0
	assert observation.saved_after_close == 0
	assert observation.stack_after_close >= observation.saved_before_close
	assert !parser.tokenizer.is_insertion_point_defined()
	for saved in parser.tokenizer.old_insertion_points {
		assert saved == none
	}
	parser_stop_drain_tasks()
}

fn parser_stop_drain_tasks() {
	mut queue := main_thread_event_loop().task_queue()
	for _ in 0 .. 64 {
		task := queue.take_first_runnable() or { return }
		task.execute()
	}
}

@[heap]
struct ParserAbortObservation {
mut:
	states []dom.DocumentReadyState
	stack_empty []bool
}

fn test_document_abort_advances_readiness_around_popping_open_elements() {
	mut document := parser_stop_document()!
	defer { document.finalize() }
	document.open()!
	document.write_strings(['<!doctype html><body><div>pending'])!
	parser := unsafe { &HTMLParser(document.parser.target) }
	assert !parser.stack_of_open_elements.is_empty()
	observation := &ParserAbortObservation{}
	target := unsafe { &dom.EventTarget(document) }
	target.add_event_listener_without_options('readystatechange', dom.IDLEventListener.create(&dom.CallbackType{
		handle_event: fn [observation, document, parser] (_ &dom.Event, _ ?&dom.EventTarget) dom.JSValue {
			assert document.active_parser() == none
			mut owner := unsafe { &dom.Document(document) }
			owner.abort()
			mut observed := unsafe { &ParserAbortObservation(observation) }
			observed.states << document.readiness()
			observed.stack_empty << parser.stack_of_open_elements.is_empty()
			return dom.js_undefined()
		}
	}))
	document.abort()
	assert parser.aborted
	assert observation.states == [dom.DocumentReadyState.interactive, .complete]
	assert observation.stack_empty == [false, true]
}

fn test_direct_parser_abort_removes_active_parser_but_allows_document_open() {
	mut document := parser_stop_document()!
	defer { document.finalize() }
	document.open()!
	mut parser := unsafe { &HTMLParser(document.parser.target) }
	assert document.active_parser() != none
	parser.abort()
	assert document.active_parser() == none
	assert document.readiness() == .loading
	document.open()!
	assert document.active_parser() != none
	assert document.parser.target != voidptr(parser)
}

fn test_reopening_document_discards_open_elements_without_advancing_readiness() {
	mut document := parser_stop_document()!
	defer { document.finalize() }
	document.open()!
	document.write_strings(['<!doctype html><body><div>pending'])!
	parser := unsafe { &HTMLParser(document.parser.target) }
	assert !parser.stack_of_open_elements.is_empty()
	document.open()!
	assert parser.aborted
	assert parser.stack_of_open_elements.is_empty()
	assert document.readiness() == .loading
	assert document.parser.target != voidptr(parser)
	document.write_strings(['<!doctype html><body><p id="new">new'])!
	assert document.get_element_by_id('new') != none
}
