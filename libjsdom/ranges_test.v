// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import dom
import html
import libjs

fn test_dom_range_clones_and_replaces_contents_between_comment_markers() {
	address := dom.URL{value: 'https://libjs-range.test/'}
	document := html.parse_navigation_document('<body><div id="target"><!--start--><b>old</b><!--end--></div></body>',
		address, address.origin(), none)!
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), document, Hooks{})!
	defer { host.close() }
	mut script := libjs.Script.parse('
		var target = document.getElementById("target");
		var start = target.firstChild, end = target.lastChild;
		var range = document.createRange();
		range.setStartAfter(start);
		range.setEndBefore(end);
		var cloned = range.cloneContents(), copy = range.cloneRange();
		var valid = range instanceof Range && range instanceof AbstractRange &&
			range.startContainer === target && range.endContainer === target &&
			range.startOffset === 1 && range.endOffset === 2 &&
			range.commonAncestorContainer === target && range.intersectsNode(target.querySelector("b")) &&
			range.toString() === "old" && cloned.firstChild !== target.querySelector("b") &&
			copy.toString() === cloned.textContent;
		range.deleteContents();
		range.insertNode(document.createTextNode("new"));
		var errors = 0, fresh = new Range();
		try { fresh.setStart(target, 100); } catch (e) { if (e.name === "IndexSizeError") errors++; }
		try { Range.prototype.cloneContents.call({}); } catch (e) { if (e instanceof TypeError) errors++; }
		valid && fresh.startContainer === document && fresh.collapsed &&
			target.textContent === "new" && target.firstChild === start && target.lastChild === end &&
			copy.startOffset === 1 && copy.endOffset === 1 && errors === 2;
	', vm.realm(), 'native-dom-range.js', unsafe { nil })!
	assert vm.run_with_limits(mut script, libjs.ExecutionLimits{max_instructions: 200000})!.as_bool()
	assert host.ranges.len == 3
	host.close()
	assert host.ranges.len == 0
}
