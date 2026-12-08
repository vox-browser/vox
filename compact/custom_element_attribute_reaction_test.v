module main

import browserjs
import dom

// Attribute writes are [CEReactions]: attributeChangedCallback runs before
// setAttribute(), removeAttribute() and reflecting setters return.
fn test_compact_custom_element_attribute_reactions_run_before_the_write_returns() {
	$if !darwin && !linux {
		return
	}
	mut document := parse_browser_navigation_document('<!doctype html><body></body>', dom.URL{
		value: 'https://example.test/'
	}, none)
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		document.finalize()
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
const logs=[];
class Observed extends HTMLElement{static get observedAttributes(){return ["aria-atomic","x"];}attributeChangedCallback(name,old,value){logs.push(name+"="+value);}}
customElements.define("x-observed",Observed);
const element=new Observed();
element.setAttribute("x","1");const afterSet=logs.join(",");
element.ariaAtomic="true";const afterReflect=logs.join(",");
element.removeAttribute("x");
console.log([afterSet,afterReflect,logs.join(",")].join(" | "));
'], runtime, mut messages)
	assert messages == ['x=1 | x=1,aria-atomic=true | x=1,aria-atomic=true,x=null'], messages.str()
}

fn test_compact_fragment_insertion_upgrades_children_before_the_call_returns() {
	$if !darwin && !linux { return }
	mut document := parse_browser_navigation_document('<!doctype html><body><x-home></x-home></body>', dom.URL{
		value: 'https://example.test/'
	}, none)
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		document.finalize()
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
const order=[];
class PageContent extends HTMLElement {
 constructor(){super();order.push("construct");this.initialized=true;}
 connectedCallback(){order.push("connected");}
}
customElements.define("x-page-content",PageContent);
const append=Node.prototype.appendChild,insert=Node.prototype.insertBefore;
class Home extends HTMLElement {
 connectedCallback(){
  order.push("home");
  const template=document.createElement("template");
  template.innerHTML="<div><x-page-content></x-page-content></div>";
  const first=template.content.cloneNode(true),second=template.content.cloneNode(true);
  const firstPage=first.querySelector("x-page-content"),secondPage=second.querySelector("x-page-content");
  if(firstPage.initialized||secondPage.initialized)throw Error("inert template children upgraded early");
  append.call(this,first);
  if(!firstPage.initialized)throw Error("append returned before upgrade");
  insert.call(this,second,this.firstChild);
  if(!secondPage.initialized||this.firstChild.firstChild!==secondPage)throw Error("insert returned before upgrade");
  order.push("returned");
 }
}
customElements.define("x-home",Home);
console.log(order.join(","));
'], runtime, mut messages)
	assert messages == ['home,construct,connected,construct,connected,returned'], messages.join('\n')
}

fn test_compact_nested_insertions_preserve_the_same_elements_reaction_order() {
	$if !darwin && !linux { return }
	mut document := parse_browser_navigation_document('<!doctype html><body><div id="destination"></div></body>', dom.URL{
		value: 'https://example.test/'
	}, none)
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		document.finalize()
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
const order=[],append=Node.prototype.appendChild,target=document.getElementById("destination");
class Mover extends HTMLElement {
 static get observedAttributes(){return ["move"];}
 attributeChangedCallback(){
  order.push("attribute");
  append.call(target,this);
  order.push("returned");
 }
 connectedCallback(){order.push("connected");}
 disconnectedCallback(){order.push("disconnected");}
}
customElements.define("x-mover",Mover);
const template=document.createElement("template");
template.innerHTML="<x-mover move></x-mover>";
append.call(document.body,template.content.cloneNode(true));
console.log(order.join(","));
'], runtime, mut messages)
	assert messages == ['attribute,connected,disconnected,connected,returned'], messages.join('\n')
}

fn test_compact_upgrades_finish_construction_before_delivering_queued_callbacks() {
	$if !darwin && !linux { return }
	mut document := parse_browser_navigation_document('<!doctype html><body></body>', dom.URL{
		value: 'https://example.test/'
	}, none)
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		document.finalize()
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
const order=[];
class Icon extends HTMLElement {
 static get observedAttributes(){return ["name"];}
 constructor(){
  super();
  order.push("start");
  if(!this.hasAttribute("name")||!this.isConnected)throw Error("upgrade owner");
  this.initialized=true;
  order.push("finish");
 }
 attributeChangedCallback(name,oldValue,value){order.push(value+":"+this.initialized);}
 connectedCallback(){order.push("connected:"+this.initialized);}
}
customElements.define("x-icon",Icon);
const template=document.createElement("template");
template.innerHTML="<x-icon name=first></x-icon><x-icon name=second></x-icon>";
Node.prototype.appendChild.call(document.body,template.content.cloneNode(true));
console.log(order.join(","));
'], runtime, mut messages)
	assert messages == ['start,finish,first:true,connected:true,start,finish,second:true,connected:true'], messages.join('\n')
}
