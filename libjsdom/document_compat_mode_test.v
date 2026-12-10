module libjsdom

import dom
import html
import libjs

fn document_compat_mode_run(markup string, source string) !string {
	address := dom.URL{value: 'https://compat-mode.test/'}
	mut document := html.parse_navigation_document(markup, address, address.origin(), none)!
	document.set_browsing_context(&dom.BrowsingContext{active_document_: document})
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), document, Hooks{})!
	defer { host.close() }
	mut script := libjs.Script.parse(source, vm.realm(), 'compat-mode.js', unsafe { nil })!
	value := vm.run_with_limits(mut script, libjs.ExecutionLimits{ max_instructions: 200000 }) or {
		return error(exception_message(err))
	}
	return value.to_primitive_string(mut vm)!.str()
}

// KaTeX and ChatGPT's math renderer read document.compatMode at load and
// warned that the page was in quirks mode: LibJS documents had no
// compatMode or doctype.
fn test_document_reports_compat_mode_and_doctype() {
	source := 'document.compatMode+"|"+(document.doctype===null?"null":document.doctype.nodeType+":"+document.doctype.nodeName)'
	standards := document_compat_mode_run('<!doctype html><p>x</p>', source)!
	assert standards == 'CSS1Compat|10:html', standards
	quirks := document_compat_mode_run('<p>x</p>', source)!
	assert quirks == 'BackCompat|null', quirks
}
