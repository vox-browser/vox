module libjsdom

import dom
import html
import libjs

fn element_href_fixture() !(&Host, &libjs.VM) {
	address := dom.URL{value: 'https://href-strings.test/dir/page.html'}
	mut document := html.parse_navigation_document('<head></head><body><a id="a" href="/one.js">a</a><link id="l" href="https://cdn.test/x.css"></body>',
		address, address.origin(), none)!
	document.set_browsing_context(&dom.BrowsingContext{active_document_: document})
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	return Host.create(vm, vm.realm(), document, Hooks{})!, vm
}

// Every read after a change that affects resolution: the attribute itself,
// a base element added, changed and removed.
const element_href_sequence = 'var a=document.getElementById("a"),l=document.getElementById("l"),out=[];function read(){out.push(a.href,a.href,l.href)}read();a.setAttribute("href","/two.js");read();a.setAttribute("href","/two.js");read();var b=document.createElement("base");b.setAttribute("href","https://base.test/root/");document.head.appendChild(b);read();b.setAttribute("href","https://other.test/");read();b.remove();read();a.setAttribute("href","rel.js");read();a.setAttribute("href","?q=1");read();out.join(" ")'

fn element_href_run(disabled bool) !(string, u64) {
	mut host, mut vm := element_href_fixture()!
	defer { host.close() }
	element_href_strings_disabled_for_test = disabled
	defer { element_href_strings_disabled_for_test = false }
	hits := element_href_string_hits_for_test
	mut script := libjs.Script.parse(element_href_sequence, vm.realm(), 'element-href.js', unsafe { nil })!
	value := vm.run_with_limits(mut script, libjs.ExecutionLimits{max_instructions: 200000}) or {
		return error(exception_message(err))
	}
	return value.to_primitive_string(mut vm)!.str(), element_href_string_hits_for_test - hits
}

// Reusing an element's href string gives the same results as resolving it on
// every read, through attribute and base URL changes.
fn test_element_href_strings_follow_attribute_base_and_document_changes() {
	expected, uncached_hits := element_href_run(true)!
	actual, hits := element_href_run(false)!
	assert uncached_hits == 0
	assert actual == expected
	reads := actual.split(' ')
	assert reads[0] == 'https://href-strings.test/one.js' && reads[1] == reads[0]
	assert reads[2] == 'https://cdn.test/x.css'
	assert reads[3] == 'https://href-strings.test/two.js'
	assert reads[9] == 'https://base.test/two.js'
	assert reads[12] == 'https://other.test/two.js'
	assert reads[15] == 'https://href-strings.test/two.js'
	assert reads[18] == 'https://href-strings.test/dir/rel.js'
	assert reads[21] == 'https://href-strings.test/dir/page.html?q=1'
	// Repeated reads of an unchanged element reuse its string.
	assert hits >= 8, hits.str()
}
