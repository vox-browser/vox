// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import dom
import html
import libjs

fn error_reporting_eval(mut vm libjs.VM, source string) !libjs.Value {
	mut script := libjs.Script.parse(source, vm.realm(), 'error-reporting.js', unsafe { nil })!
	return vm.run_with_limits(mut script, libjs.ExecutionLimits{max_instructions: 100000}) or {
		return error(exception_message(err))
	}
}

fn test_report_error_dispatches_a_cancelable_window_event_with_the_original_value() {
	address := dom.URL{value: 'https://report-error.test/'}
	mut document := html.parse_navigation_document('<body></body>', address, address.origin(), none)!
	document.set_browsing_context(&dom.BrowsingContext{active_document_: document})
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), document, Hooks{})!
	defer { host.close() }
	mut window := host.frame_window(mut vm)!
	scope := window.window_or_worker_global_scope()
	assert error_reporting_eval(mut vm, '
		var marker = new Error("failure"), seen = 0, saved;
		addEventListener("error", function(event) {
			saved = event;
			if (this === window && event instanceof ErrorEvent && event.error === marker
				&& event.cancelable && event.isTrusted && event.target === window) seen++;
			event.preventDefault();
		}, {once:true});
		var detached = reportError;
		detached(marker) === undefined && seen === 1 && saved.defaultPrevented
			&& saved.message.includes("failure") && reportError.length === 1
	')!.as_bool()
	assert scope.reported_errors().len == 0
	assert error_reporting_eval(mut vm, '
		var failures = 0;
		for (var call of [() => reportError(), () => reportError.call({}, marker)]) {
			try { call(); } catch (e) { if (e instanceof TypeError) failures++; }
		}
		reportError(42);
		failures === 2
	')!.as_bool()
	raw := scope.reported_errors()
	assert raw.len == 1
	assert host.abort_reason_value(mut vm, raw[0].as_webidl_value()!)!.as_double() == 42
}

fn test_error_event_constructor_preserves_event_metadata_and_value() {
	address := dom.URL{value: 'https://error-event.test/'}
	document := html.parse_navigation_document('<body></body>', address, address.origin(), none)!
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), document, Hooks{})!
	defer { host.close() }
	assert error_reporting_eval(mut vm, '
		class CustomError extends ErrorEvent {}
		var value = Symbol("reason");
		var event = new CustomError("error", {
			error: value, filename: "source.js", message: "failure", lineno: 12,
			colno: 4294967300, cancelable: true
		});
		var empty = new ErrorEvent("other");
		event instanceof Event && event instanceof CustomError && !event.isTrusted
			&& event.type === "error" && event.error === value && event.cancelable
			&& event.message === "failure" && event.filename === "source.js"
			&& event.lineno === 12 && event.colno === 4
			&& empty.message === "" && empty.filename === "" && empty.error === undefined
			&& empty.lineno === 0 && empty.colno === 0
	')!.as_bool()
}
