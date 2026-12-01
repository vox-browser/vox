// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import dom
import html
import libjs

fn html_interface_eval(mut vm libjs.VM, source string) !libjs.Value {
	mut script := libjs.Script.parse(source, vm.realm(), 'html-interfaces.js', unsafe { nil })!
	return vm.run_with_limits(mut script, libjs.ExecutionLimits{max_instructions: 100000}) or { return error(exception_message(err)) }
}

fn test_html_lang_reflects_the_elements_own_attribute() {
	document := html.parse_document('<html lang="en-US"><body><div></div></body></html>')
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), document, Hooks{})!
	defer { host.close() }
	assert html_interface_eval(mut vm, '
		const root = document.documentElement, child = document.querySelector("div");
		const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
		const descriptor = Object.getOwnPropertyDescriptor(HTMLElement.prototype, "lang");
		const initial = root.lang === "en-US" && child.lang === "" && svg.lang === undefined;
		root.lang = "es-MX";
		child.setAttribute("lang", "fr");
		const reflected = root.getAttribute("lang") === "es-MX" && child.lang === "fr";
		child.removeAttribute("lang");
		let rejected = false;
		try { descriptor.get.call(svg); } catch (error) { rejected = error instanceof TypeError; }
		initial && reflected && child.lang === "" && rejected &&
			descriptor.configurable && descriptor.enumerable;
	')!.as_bool()
}

fn test_html_hidden_reveals_native_content_and_handles_nullable_union_values() {
	document := html.parse_document('<ul><li id="message" hidden>hello</li></ul>')
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), document, Hooks{})!
	defer { host.close() }
	assert html_interface_eval(mut vm, '
		const row = document.getElementById("message");
		const initial = row.hidden === true && row.hasAttribute("hidden");
		row.hidden = false;
		const revealed = row.hidden === false && !row.hasAttribute("hidden");
		row.hidden = {toString() { return "UNTIL-FOUND"; }};
		const untilFound = row.hidden === "until-found" && row.getAttribute("hidden") === "until-found";
		const values = [null, undefined, "", 0, -0, NaN];
		const removed = values.every(value => {
			row.hidden = true;
			row.hidden = value;
			return row.hidden === false && !row.hasAttribute("hidden");
		});
		const strings = ["null", "undefined", "false", "0"];
		const kept = strings.every(value => {
			row.hidden = value;
			return row.hidden === true && row.getAttribute("hidden") === "";
		});
		const descriptor = Object.getOwnPropertyDescriptor(HTMLElement.prototype, "hidden");
		let errors = 0;
		try { descriptor.get.call(document.createElementNS("http://www.w3.org/2000/svg", "svg")); }
		catch (e) { if (e instanceof TypeError) errors++; }
		try { row.hidden = Symbol(); } catch (e) { if (e instanceof TypeError) errors++; }
		initial && revealed && untilFound && removed && kept && errors === 2;
	')!.as_bool()
}

fn test_meta_element_reflects_native_metadata() {
	document := html.parse_document('<head><meta name="visitor-payload" content="eyJ2aXNpdCI6dHJ1ZX0="></head>')
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), document, Hooks{})!
	defer { host.close() }
	assert html_interface_eval(mut vm, r'
		const meta = document.querySelector("meta");
		const payload = JSON.parse(atob(meta.content));
		const initial = meta instanceof HTMLMetaElement && meta.name === "visitor-payload" &&
			meta.media === "" && meta.httpEquiv === "" && payload.visit;
		meta.name = "updated";
		meta.httpEquiv = "default-style";
		meta.media = "screen";
		meta.scheme = "test";
		meta.content = btoa(JSON.stringify({visit:false}));
		const reflected = meta.getAttribute("name") === "updated" &&
			meta.getAttribute("http-equiv") === "default-style" && meta.getAttribute("media") === "screen" &&
			meta.getAttribute("scheme") === "test" && !JSON.parse(atob(meta.getAttribute("content"))).visit;
		meta.content = "\ud800";
		const units = meta.content === "\ud800";
		meta.removeAttribute("content");
		const descriptor = Object.getOwnPropertyDescriptor(HTMLMetaElement.prototype, "content");
		let branded = false;
		try { descriptor.get.call(document.createElement("div")); }
		catch (error) { branded = error instanceof TypeError; }
		initial && reflected && units && meta.content === "" && branded && descriptor.enumerable && descriptor.configurable;
	')!.as_bool()
}

fn test_specialized_html_wrapper_prototypes_match_native_tags_and_media_ancestry() {
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), html.parse_document('<body><button id="b"></button><input id="i"><div id="d"></div><video id="v"></video><audio id="a"></audio><unknown id="u"></unknown><x-custom id="x"></x-custom><summary id="s"></summary></body>'), Hooks{})!
	defer { host.close() }
	assert html_interface_eval(mut vm, 'var b=document.getElementById("b"),i=document.getElementById("i"),d=document.getElementById("d"),v=document.getElementById("v"),a=document.getElementById("a"),u=document.getElementById("u");b instanceof HTMLButtonElement&&b instanceof HTMLElement&&b instanceof Element&&!(b instanceof HTMLInputElement)&&i instanceof HTMLInputElement&&d instanceof HTMLDivElement&&v instanceof HTMLVideoElement&&a instanceof HTMLAudioElement&&v instanceof HTMLMediaElement&&a instanceof HTMLMediaElement&&u instanceof HTMLUnknownElement&&Object.getPrototypeOf(HTMLVideoElement)===HTMLMediaElement&&Object.getPrototypeOf(HTMLMediaElement)===HTMLElement&&Object.getPrototypeOf(HTMLButtonElement)===HTMLElement&&Object.getPrototypeOf(b)===HTMLButtonElement.prototype&&b.constructor===HTMLButtonElement&&Object.prototype.toString.call(i)==="[object HTMLInputElement]"&&document.getElementById("x").constructor===HTMLElement&&document.getElementById("s").constructor===HTMLElement')!.as_bool()
	assert html_interface_eval(mut vm, 'document.createElement("td") instanceof HTMLTableCellElement&&document.createElement("h2") instanceof HTMLHeadingElement&&document.createElement("blockquote") instanceof HTMLQuoteElement&&document.createElement("template") instanceof HTMLTemplateElement&&!(new Document().createElement("button") instanceof HTMLButtonElement)')!.as_bool()
}

fn test_customized_builtin_html_constructor_upgrades_native_button_and_checks_interface() {
	mut document := html.parse_document('<body><button is="x-button" id="b"></button></body>')
	document.set_browsing_context(&dom.BrowsingContext{active_document_: document})
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), document, Hooks{})!
	defer { host.close() }
	assert html_interface_eval(mut vm, 'var existing=document.getElementById("b"),calls=0;class Button extends HTMLButtonElement{value=42;connectedCallback(){calls++}};customElements.define("x-button",Button,{extends:"button"});var fresh=new Button();existing===document.getElementById("b")&&existing instanceof Button&&existing instanceof HTMLButtonElement&&existing.value===42&&fresh instanceof Button&&fresh.tagName==="BUTTON"&&fresh.ownerDocument===document&&fresh.value===42&&calls===1')!.as_bool()
	native := document.get_element_by_id('b')?
	assert native.custom_element_state_ == .custom && native.custom_element_definition()?.local_name() == 'button'
	assert html_interface_eval(mut vm, 'class Wrong extends HTMLInputElement{};customElements.define("x-wrong",Wrong,{extends:"button"});var rejected=0;for(var action of [()=>new Wrong(),()=>new HTMLButtonElement(),()=>new HTMLMediaElement(),()=>HTMLInputElement(),()=>new HTMLUnknownElement()])try{action()}catch(e){if(e instanceof TypeError)rejected++}rejected===5')!.as_bool()
}
