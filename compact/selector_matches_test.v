module main

import browserjs
import dom
import html
import loader
import platform

fn test_compact_matches_preserves_pending_edits_created_nodes_errors_and_native_updates() {
	mut document := html.parse_document('<!doctype html><div id="target" class="before"></div><div id="other"></div>')
	mut runtime := browserjs.Runtime.create_with_engine(.javascriptcore)
	defer { runtime.close(); document.finalize() }
	mut messages := []string{}
	run_document_javascript(document, 'about:blank', [r'
globalThis.matchTarget=document.getElementById("target");
if(!matchTarget.matches(".before")||matchTarget.matches(".after")||!matchTarget.matches(":scope"))throw Error("initial matching");
matchTarget.className="after";
if(!matchTarget.matches(".after")||matchTarget.matches(".before"))throw Error("pending matching");
const created=document.createElement("span");created.setAttribute("data-label","λ😀");
if(!created.matches(`span[data-label="λ😀"]`))throw Error("created matching");
document.getElementById("other").appendChild(created);
if(!created.matches("#other > span"))throw Error("inserted matching");
for(const selector of ["[",":unknown-pseudo"]){let failed=false;try{matchTarget.matches(selector)}catch(e){failed=e.name==="SyntaxError"}if(!failed)throw Error("selector error");}
const foreign=document.implementation.createHTMLDocument("foreign");foreign.body.appendChild(created);
if(!created.matches("body > span"))throw Error("adopted matching");
document.body.appendChild(created);if(!created.matches("body > span"))throw Error("returned matching");
customElements.define("matches-probe",class extends HTMLElement{
 static get observedAttributes(){return ["data-mode"]}
 attributeChangedCallback(name,old,value){this.className=value;}
});
globalThis.matchReactor=document.createElement("matches-probe");matchReactor.id="reactor";
document.body.appendChild(matchReactor);matchReactor.setAttribute("data-mode","reacted");
if(!matchReactor.matches(".reacted"))throw Error("pending custom reaction");
globalThis.matchesPassed=true;
'], runtime, mut messages)
	assert messages == []string{}
	assert runtime.evaluate_host('matchesPassed')! == 'true'
	mut target := document.get_element_by_id('target') or { panic('target') }
	target.set_attribute_value('class', 'native')
	assert runtime.evaluate_host('matchTarget.matches(".native")&&!matchTarget.matches(".after")')! == 'true'
	mut reactor := document.get_element_by_id('reactor') or { panic('reactor') }
	reactor.set_attribute_value('data-mode', 'native-reaction')
	assert runtime.evaluate_host('matchReactor.matches(".native-reaction")&&!matchReactor.matches(".reacted")')! == 'true'
}

fn test_selector_match_query_keeps_boolean_results_fallback_and_argument_brands() {
	mut runtime := browserjs.Runtime.create_with_engine(.javascriptcore)
	defer { runtime.close() }
	runtime.install_selector_match_query(fn (key string, selector string) !browserjs.SelectorMatchReply {
		if selector == '[' { return error('SyntaxError: invalid selector') }
		if key != 'é😀' { return browserjs.SelectorMatchReply{} }
		return browserjs.SelectorMatchReply{handled: true, matched: selector == '.yes'}
	})!
	assert runtime.evaluate_host(r'
__ladybirdSelectorMatches("é😀",".yes")===true&&__ladybirdSelectorMatches("é😀",".no")===false&&__ladybirdSelectorMatches("unknown",".yes")===undefined
')! == 'true'
	assert runtime.evaluate_host(r'
const noCoercion={toString(){throw Error("coerced")}};
[undefined,null,1,Symbol(),noCoercion,new String("é😀")].every(value=>__ladybirdSelectorMatches(value,".yes")===undefined&&__ladybirdSelectorMatches("é😀",value)===undefined)&&__ladybirdSelectorMatches()===undefined&&__ladybirdSelectorMatches("é😀",".yes",1)===undefined
')! == 'true'
	assert runtime.evaluate_host(r'(()=>{try{__ladybirdSelectorMatches("é😀","[");return false}catch(e){return e.message.includes("SyntaxError")}})()')! == 'true'
}

fn test_selector_match_query_restores_storage_and_keeps_realm_owners_separate() {
	mut first := browserjs.Runtime.create_with_engine(.javascriptcore)
	mut second := browserjs.Runtime.create_with_engine(.javascriptcore)
	defer { first.close(); second.close() }
	first.install_selector_match_query(fn (key string, _ string) !browserjs.SelectorMatchReply {
		return browserjs.SelectorMatchReply{handled:true,matched:key=='first'}
	})!
	second.install_selector_match_query(fn (key string, _ string) !browserjs.SelectorMatchReply {
		return browserjs.SelectorMatchReply{handled:true,matched:key=='second'}
	})!
	for _ in 0 .. 8 {
		work := platform.begin_thread_scratch('selector match caller')
		assert first.evaluate_host('__ladybirdSelectorMatches("first","*")&&!__ladybirdSelectorMatches("second","*")')! == 'true'
		assert second.evaluate_host('__ladybirdSelectorMatches("second","*")&&!__ladybirdSelectorMatches("first","*")')! == 'true'
		work.finish()
	}
	first.close()
	assert second.evaluate_host('__ladybirdSelectorMatches("second","*")')! == 'true'
}

// Short keys and selectors are converted into the host call's own frame;
// longer ones, at and around the buffer sizes, take the workspace. Multi-byte
// text, lone surrogates and NUL reach the callback exactly as before.
fn test_selector_match_query_passes_arguments_of_every_length_unchanged() {
	mut runtime := browserjs.Runtime.create_with_engine(.javascriptcore)
	defer { runtime.close() }
	mut seen := &[]string{}
	runtime.install_selector_match_query(fn [mut seen] (key string, selector string) !browserjs.SelectorMatchReply {
		// Arguments are borrowed for this call only.
		seen << '${key.len}:${key.clone()}|${selector.len}:${selector.clone()}'
		return browserjs.SelectorMatchReply{handled: true, matched: selector.len % 2 == 0}
	})!
	lengths := [0, 1, 94, 95, 96, 97, 138, 139, 414, 415, 416, 417, 1000, 5000]
	for length in lengths {
		for unit in ['a', 'é', '😀'] {
			seen.clear()
			result := runtime.evaluate_host('(()=>{const text=${json_string(unit)}.repeat(${length});return [__ladybirdSelectorMatches("k"+text,"s"+text),__ladybirdSelectorMatches("k","s"+text),__ladybirdSelectorMatches("k"+text,"s")].join(",")})()')!
			text := unit.repeat(length)
			expected := ['${1 + text.len}:k${text}|${1 + text.len}:s${text}', '1:k|${1 + text.len}:s${text}',
				'${1 + text.len}:k${text}|1:s']
			assert *seen == expected, '${unit} ${length}'
			assert result == '${(1 + text.len) % 2 == 0},${(1 + text.len) % 2 == 0},false', '${unit} ${length}'
		}
	}
	seen.clear()
	assert runtime.evaluate_host(r'__ladybirdSelectorMatches("a\u0000b","\ud800x")')! in ['true', 'false']
	last := *seen
	assert last.len == 1 && last[0].starts_with('3:a\0b|')
}

fn json_string(value string) string {
	return '"' + value + '"'
}

// One lowercase type selector is answered from the element's record: it
// matches exactly the element's local name, whatever its namespace.
fn test_tag_selector_matches_follow_type_selector_case_rules() {
	mut document := html.parse_document('<!doctype html><div id="plain"></div><svg id="vector"><foreignObject id="foreign"></foreignObject></svg><x-widget id="widget"></x-widget>')
	mut runtime := browserjs.Runtime.create_with_engine(.javascriptcore)
	defer { runtime.close(); document.finalize() }
	mut messages := []string{}
	run_document_javascript(document, 'about:blank', [r'
const check=(value,label)=>{if(!value)throw Error(label);};
const plain=document.getElementById("plain"),widget=document.getElementById("widget"),foreign=document.getElementById("foreign");
check(plain.matches("div")&&!plain.matches("span")&&plain.matches("DIV"),"div");
check(widget.matches("x-widget")&&!widget.matches("x-widge")&&!widget.matches("x"),"custom element");
check(!foreign.matches("foreignobject")&&foreign.matches("foreignObject"),"svg case");
const upper=document.createElementNS("http://www.w3.org/1999/xhtml","DIV");
check(!upper.matches("div"),"html element with an uppercase local name");
const created=document.createElement("include-fragment");
check(created.matches("include-fragment")&&!created.matches("div"),"created element");
const prefixed=document.createElementNS("urn:test","p:item");
check(prefixed.matches("item")&&!prefixed.matches("p"),"prefixed element");
widget.setAttribute("data-mode","ready");
check(!plain.matches(`x-widget[data-mode="ready"]`)&&widget.matches(`x-widget[data-mode="ready"]`),"qualified tag");
check(!widget.matches(`x-widget[data-mode="other"]`)&&widget.matches("x-widget[data-mode]"),"attribute test");
widget.removeAttribute("data-mode");
check(!widget.matches("x-widget[data-mode]"),"attribute removal");
check(plain.matches("x-widget[data-mode],div"),"alternate subject");
let invalid=false;
try{plain.matches(`x-widget[data-mode=]`);}catch(e){invalid=e.name==="SyntaxError";}
check(invalid,"invalid attribute selector");
globalThis.tagMatchesPassed=true;
'], runtime, mut messages)
	assert messages == []string{}
	assert runtime.evaluate_host('tagMatchesPassed')! == 'true'
}

fn test_repeated_tag_selectors_recheck_element_state_and_errors() {
	if !loader.is_initialized() { loader.initialize() }
	url := dom.URL{ value: 'https://selectors.test/' }
	for engine in [browserjs.Engine.libjs, .javascriptcore] {
		mut document := html.parse_navigation_document('<!doctype html><div></div><span></span>', url, url.origin(), none)!
		mut runtime := browserjs.Runtime.create_with_engine(engine)
		defer { runtime.close(); document.finalize() }
		runtime.bind_scripting_environment(unsafe { &html.EnvironmentSettingsObject(document.relevant_settings_object()) })!
		mut messages := []string{}
		run_document_javascript(document, url.value, [r'
const d=document.querySelector("div"),s=document.querySelector("span");
for(let i=0;i<2;i++){
 if(!d.matches("div")||s.matches("div")||d.matches("constructor"))throw Error("tag");
 if(s.matches("div[data-x]")||d.matches("div[data-x]"))throw Error("absent");
 d.setAttribute("data-x","yes");
 if(!d.matches("div[data-x]")||s.matches("div[data-x]"))throw Error("present");
 d.removeAttribute("data-x");
 let threw=false;
 try{d.matches("[");}catch(e){threw=e.name==="SyntaxError";}
 if(!threw)throw Error("invalid selector");
}
globalThis.repeatPassed=true;
'], runtime, mut messages)
		assert messages == []string{}
		assert runtime.evaluate_host('repeatPassed')! == 'true'
	}
}
