// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import html
import libjs

fn selector_eval(mut vm libjs.VM, source string) !libjs.Value {
	mut script := libjs.Script.parse(source, vm.realm(), 'native-element-selectors.js', unsafe { nil })!
	return vm.run_with_limits(mut script, libjs.ExecutionLimits{max_instructions:100000}) or { return error(exception_message(err)) }
}

fn test_element_matches_and_closest_use_native_checked_selectors_and_wrapper_identity() {
	mut document := html.parse_document('<body><section id="outer" class="scope"><div class="container"><span id="child" data-value="yes"></span></div></section></body>')
	mut vm := libjs.VM.create(); libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), document, Hooks{})!
	defer { host.close() }
	assert selector_eval(mut vm, 'var c=document.getElementById("child"),outer=document.getElementById("outer");c.matches("section.scope > .container > span[data-value=yes]")&&!c.matches("section")&&c.closest(".scope")===outer&&c.closest("#child")===c&&c.closest(":scope")===c&&c.closest("article")===null')!.as_bool()
	assert selector_eval(mut vm, 'var n=0;for(var run of [()=>c.matches("["),()=>c.closest("[")])try{run()}catch(e){if(e instanceof DOMException&&e.name==="SyntaxError")n++}n===2')!.as_bool()
}

fn test_toggle_attribute_uses_native_mutation_and_attribute_names_are_fresh_arrays() {
	mut document := html.parse_document('<body><div id="target"></div></body>')
	mut vm := libjs.VM.create(); libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), document, Hooks{})!
	defer { host.close() }
	assert selector_eval(mut vm, 'var e=document.getElementById("target"),names=e.getAttributeNames(),observer=new MutationObserver(()=>{});observer.observe(e,{attributes:true});e.toggleAttribute("hidden")&&e.hasAttribute("hidden")&&!e.toggleAttribute("hidden")&&!e.hasAttribute("hidden")&&!e.toggleAttribute("hidden",false)&&e.toggleAttribute("hidden",true)&&!e.toggleAttribute("hidden",undefined)&&names.length===1&&names[0]==="id"&&e.getAttributeNames()!==names&&observer.takeRecords().length===4')!.as_bool()
}

fn test_query_selector_checks_syntax_before_pruning_and_preserves_first_match() {
	mut document := html.parse_document('<!doctype html><main><i id="one"></i><i id="two"></i></main>')
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), document, Hooks{})!
	defer { host.close() }
	assert selector_eval(mut vm, 'var root=document.querySelector("main"),first=document.getElementById("one"),f=document.createDocumentFragment();root.querySelector("i")===first&&root.querySelector(":scope > i")===first&&root.querySelector("main")===null')!.as_bool()
	assert selector_eval(mut vm, 'var n=0;for(var target of [document,root,first,f])for(var text of ["[","ns|i"])try{target.querySelector(text)}catch(e){if(e instanceof DOMException&&e.name==="SyntaxError")n++}n===8')!.as_bool()
	assert selector_eval(mut vm, 'var q="x-widget[data-ready]";var empty=root.querySelector(q)===null;var widget=document.createElement("x-widget");widget.setAttribute("data-ready","");root.appendChild(widget);empty&&root.querySelector(q)===widget')!.as_bool()
	assert selector_eval(mut vm, 'f.appendChild(widget);f.appendChild(first);root.querySelector(q)===null&&f.querySelector(q)===widget&&f.querySelector("*")===widget&&root.querySelector("i").id==="two"')!.as_bool()
}
