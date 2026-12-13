module libjsdom

import dom
import html
import libjs

fn collection_reads_run(fast bool, source string) !string {
	address := dom.URL{value: 'https://collection-reads.test/'}
	mut document := html.parse_navigation_document('<head><link id="a" href="/a.css"><link id="b" href="/b.css"></head><body><p>one</p><p>two</p></body>',
		address, address.origin(), none)!
	document.set_browsing_context(&dom.BrowsingContext{active_document_: document})
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), document, Hooks{})!
	defer { host.close() }
	libjs.set_generic_legacy_indexed_reads_for_testing(!fast)
	collection_cached_reads_disabled_for_test = !fast
	defer {
		libjs.set_generic_legacy_indexed_reads_for_testing(false)
		collection_cached_reads_disabled_for_test = false
	}
	mut script := libjs.Script.parse(source, vm.realm(), 'collection-reads.js', unsafe { nil })!
	value := vm.run_with_limits(mut script, libjs.ExecutionLimits{ max_instructions: 200000 }) or {
		return error(exception_message(err))
	}
	return value.to_primitive_string(mut vm)!.str()
}

// Indexed reads and lengths answered from a current element cache, and
// indexed reads without a descriptor, follow insertions, removals, attribute
// changes and out-of-range indices like the full [[GetOwnProperty]] path.
fn test_collection_indexed_reads_and_lengths_stay_live() {
	source := 'var l=document.getElementsByTagName("link"),c=document.body.childNodes,p=document.getElementsByClassName("x"),out=[];function read(){out.push(l.length,l[0]&&l[0].id,l[1]&&l[1].id,String(l[2]),String(l[-1]),String(l["1"]===l[1]),c.length,c[0]&&c[0].nodeName,String(c[9]),p.length,p[0]&&p[0].nodeName)}read();var n=document.createElement("link");n.id="c";document.head.prepend(n);read();document.getElementById("a").remove();read();document.body.firstChild.className="x";read();document.body.firstChild.className="y";read();document.body.prepend(document.createElement("div"));read();out.join(" ")'
	expected := collection_reads_run(false, source)!
	actual := collection_reads_run(true, source)!
	assert actual == expected
	assert actual.starts_with('2 a b undefined undefined true 2 P undefined 0 '), actual
	assert actual.contains('3 c a [object HTMLLinkElement] undefined true'), actual
	assert actual.contains(' 1 P '), actual
	assert actual.ends_with('3 DIV undefined 0 '), actual
}
