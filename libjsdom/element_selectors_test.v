// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import dom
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

fn test_short_lookup_keys_preserve_selector_errors_coercion_and_live_registries() {
	mut document := html.parse_document('<!doctype html><body><x-card2></x-card2></body>')
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), document, Hooks{})!
	defer { host.close() }
	assert selector_eval(mut vm, 'var e=document.querySelector("x-card2"),f=document.createDocumentFragment();e.matches("x-card2")&&!e.matches("article")&&e.matches("X-CARD2")&&e.matches("*|x-card2")&&!e.matches("|x-card2")&&f.querySelector("x-card2")===null')!.as_bool()
	assert selector_eval(mut vm, 'f.appendChild(e);var detached=document.createElement("x-detached");e.appendChild(detached);f.querySelector("x-detached")===detached&&document.querySelector("x-card2")===null&&e.querySelector("x-card2")===null')!.as_bool()
	if !owned_lookup_keys {
		tag := libjs.Value.from_string(vm.create_string_from_str('x-absent-tag'))
		assert short_tag_query(tag, document.as_node(), false) == ?bool(false)
	}
	for spelling in ['1bad', '-1', '', 'x[', 'x.y', 'x-é', 'x'.repeat(128)] {
		key := libjs.Value.from_string(vm.create_string_from_str(spelling))
		assert short_tag_query(key, document.as_node(), false) == none, spelling
	}
	assert selector_eval(mut vm, 'var n=0;for(var op of [()=>e.matches("["),()=>e.querySelector("[")])try{op()}catch(err){if(err.name==="SyntaxError")n++}n===2')!.as_bool()
	assert selector_eval(mut vm, 'var count=0,key={toString(){count++;return "x-card2"}};e.matches(key)&&f.querySelector(key)===e&&customElements.get(key)===undefined&&count===3')!.as_bool()
	assert selector_eval(mut vm, 'class Card extends HTMLElement{};var scoped=new CustomElementRegistry();scoped.define("x-card2",Card);scoped.get("x-card2")===Card&&scoped.get("X-CARD2")===undefined&&customElements.get("x-card2")===undefined')!.as_bool()
	assert selector_eval(mut vm, 'var longName="x-"+"a".repeat(70),accent="x-é";[longName,accent].every(n=>{var a=document.createElement(n);f.appendChild(a);return a.matches(n)&&f.querySelector(n)===a})')!.as_bool()
}

fn test_repeated_tag_lookup_rechecks_descendants_and_registry_after_mutations() {
	mut document := html.parse_document('<!doctype html><main></main>')
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), document, Hooks{})!
	defer { host.close() }
	assert selector_eval(mut vm, 'var root=document.querySelector("main"),tag="x-repeated",registry=new CustomElementRegistry();!root.matches(tag)&&root.querySelector(tag)===null&&registry.get(tag)===undefined')!.as_bool()
	assert selector_eval(mut vm, 'class Repeated extends HTMLElement{};registry.define(tag,Repeated);var child=document.createElement(tag);root.appendChild(child);root.querySelector(tag)===child&&child.matches(tag)&&registry.get(tag)===Repeated&&customElements.get(tag)===undefined')!.as_bool()
	assert selector_eval(mut vm, 'root.removeChild(child);!root.matches("x-different")&&root.querySelector(tag)===null&&registry.get("x-different")===undefined&&registry.get(tag)===Repeated')!.as_bool()
}

fn test_short_attribute_queries_only_rule_out_absent_subjects() {
	mut document := html.parse_document('<!doctype html><main><x-card data-id="a"></x-card></main>')
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), document, Hooks{})!
	defer { host.close() }
	assert selector_eval(mut vm, 'var m=document.querySelector("main"),e=m.querySelector("x-card[data-id]");!m.matches("x-card[data-id]")&&e.matches(\'x-card[data-id="a"]\')&&!e.matches(\'x-card[data-id="b"]\')')!.as_bool()
	assert selector_eval(mut vm, 'e.removeAttribute("data-id");!e.matches("x-card[data-id]")&&m.querySelector("x-card[data-id]")===null&&m.matches("other[id],main")')!.as_bool()
	for suffix in ['[]', '[1]', '[x=]', '[x="]', '[x="a"]z', '[x="a"],main[y]', '[x] main[y]', '[x="a" i]'] {
		key := libjs.Value.from_string(vm.create_string_from_str('absent' + suffix))
		assert short_tag_query(key, document.as_node(), false) == none, suffix
	}
	if short_attribute_queries && !owned_lookup_keys && !dom.retain_unpruned_tag_queries {
		for suffix in ['[id]', '[data-id=""]', '[data-x="a-1_B"]'] {
			key := libjs.Value.from_string(vm.create_string_from_str('absent' + suffix))
			assert short_tag_query(key, document.as_node(), false) == ?bool(false)
		}
	}
}

fn test_extended_tag_queries_validate_the_whole_attribute_suffix() {
	mut document := html.parse_document('<!doctype html><main></main>')
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), document, Hooks{})!
	defer { host.close() }
	for length in [63, 64, 127, 128] {
		text := 'missing[data="' + 'a'.repeat(length - 16) + '"]'
		assert text.len == length
		key := libjs.Value.from_string(vm.create_string_from_str(text))
		result := short_tag_query(key, document.as_node(), false)
		if owned_lookup_keys || !short_attribute_queries || length >= 128
			|| (!extended_selector_keys && length >= 64) {
			assert result == none
		} else if !dom.retain_unpruned_tag_queries {
			assert result == ?bool(false)
		}
	}
	assert selector_eval(mut vm, 'var m=document.querySelector("main"),q=\'missing[data="\'+"a".repeat(80)+\'"]\';m.matches(q+",main")&&document.querySelector(q+",main")===m')!.as_bool()
}
