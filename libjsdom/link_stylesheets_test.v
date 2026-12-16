// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import css
import dom
import html
import libjs

fn test_link_properties_reflect_and_sheet_exposes_the_same_native_owner() {
	address := dom.URL{value: 'https://libjs-sheets.test/'}
	document := html.parse_navigation_document('<head><link id="theme" href="/theme.css"></head>',
		address, address.origin(), none)!
	node := document.get_element_by_id('theme') or { panic('Missing link') }
	native := unsafe { &dom.HTMLLinkElement(node) }
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), document, Hooks{})!
	defer { host.close() }
	mut before := libjs.Script.parse('
		var link = document.getElementById("theme");
		var initial = link instanceof HTMLLinkElement && link.rel === "" && link.sheet === null;
		link.rel = "stylesheet";
		link.as = "style";
		link.crossOrigin = "";
		initial && link.rel === link.getAttribute("rel") && link.as === "style" &&
			link.crossOrigin === "anonymous" && link.getAttribute("crossorigin") === "";
	', vm.realm(), 'linked-sheet-before.js', unsafe { nil })!
	assert vm.run(mut before)!.as_bool()
	loaded := css.install_link_style_sheet(native, 'body { color: green; }', 'https://libjs-sheets.test/theme.css', false)
	mut after := libjs.Script.parse('
		var sheet = link.sheet, branded = false;
		try { Object.getOwnPropertyDescriptor(HTMLLinkElement.prototype, "sheet").get.call(document.body); }
		catch (error) { branded = error instanceof TypeError; }
		var valid = sheet === link.sheet && sheet.ownerNode === link && sheet.href === link.href &&
			sheet.type === "text/css" && !sheet.disabled && branded;
		sheet.disabled = true;
		valid && sheet.disabled;
	', vm.realm(), 'linked-sheet-after.js', unsafe { nil })!
	assert vm.run(mut after)!.as_bool()
	assert loaded.base.disabled
}

fn test_constructed_sheet_selector_probes_use_native_css_rules() {
	address := dom.URL{value: 'https://libjs-sheets.test/'}
	document := html.parse_navigation_document('<body></body>', address, address.origin(), none)!
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), document, Hooks{})!
	defer { host.close() }
	mut probe := libjs.Script.parse('
		var sheet = new CSSStyleSheet({disabled:true, media:"screen"});
		sheet instanceof CSSStyleSheet && sheet.disabled && sheet.ownerNode === null &&
			sheet.href === null && sheet.insertRule(".probe {}") === 0 &&
			sheet.insertRule("div {}", 1) === 1 && sheet.deleteRule(0) === undefined &&
			sheet.deleteRule(0) === undefined
	', vm.realm(), 'probe.js', unsafe { nil })!
	assert vm.run(mut probe)!.as_bool()
	mut errors := libjs.Script.parse('
		var errors = [];
		for (const attempt of [()=>CSSStyleSheet(), ()=>sheet.deleteRule(0),
			()=>sheet.insertRule("}"), ()=>sheet.insertRule.call({}, "body{}")]) {
			try { attempt(); } catch (e) { errors.push(e.name); }
		}
		errors.join(",") === "TypeError,IndexSizeError,SyntaxError,TypeError"
	', vm.realm(), 'errors.js', unsafe { nil })!
	assert vm.run(mut errors)!.as_bool()
}
