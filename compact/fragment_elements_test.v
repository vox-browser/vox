module main

import browserjs
import html

fn test_compact_fragment_element_accessors_follow_template_parsing_and_live_mutations() {
	mut document := html.parse_document('<!doctype html><main id="host"></main>')
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		document.finalize()
	}
	mut messages := []string{}
	run_document_javascript(document, 'https://fragment.test/', [r'
const template=document.createElement("template"),fragment=template.content,children=fragment.children;
if(children!==fragment.children||children.length!==0||fragment.firstElementChild!==null||fragment.lastElementChild!==null||fragment.childElementCount!==0)throw new Error("empty fragment");
template.innerHTML="\n<!--leading--><div id=first><i>nested</i></div>text<span id=last name=label></span><!--trailing-->";
const first=fragment.firstElementChild,last=fragment.lastElementChild;
if(!(first instanceof HTMLElement)||first.id!=="first"||last.id!=="last"||fragment.childElementCount!==2||children.length!==2||children[0]!==first||children.item(1)!==last||children.namedItem("label")!==last||children.first!==first)throw new Error("parsed fragment elements");
if(fragment.firstChild.nodeType!==3||fragment.lastChild.nodeType!==8||Array.from(children).some(node=>node.nodeType!==1))throw new Error("skip non-elements");
const copy=fragment.cloneNode(true);
if(copy.children.length!==2||copy.firstElementChild===first||copy.firstElementChild.innerHTML!=="<i>nested</i>")throw new Error("cloned fragment elements");
fragment.insertBefore(last,first);
if(fragment.firstElementChild!==last||fragment.lastElementChild!==first||children[0]!==last||children.length!==2)throw new Error("reordered live collection");
host.appendChild(fragment);
if(children.length!==0||fragment.childElementCount!==0||fragment.firstElementChild!==null||fragment.lastElementChild!==null||host.children[0]!==last)throw new Error("drained live collection");
const empty=new DocumentFragment(),svg=document.createElementNS("http://www.w3.org/2000/svg","svg");
empty.appendChild(document.createTextNode("text"));empty.appendChild(svg);
if(empty.firstElementChild!==svg||empty.lastElementChild!==svg||empty.children[0]!==svg||empty.childElementCount!==1)throw new Error("SVG child");
for(const name of ["firstElementChild","lastElementChild","children","childElementCount"]){
 const descriptor=Object.getOwnPropertyDescriptor(DocumentFragment.prototype,name);
 if(!descriptor.enumerable||!descriptor.configurable||descriptor.set!==undefined)throw new Error("fragment descriptor");
 for(const receiver of [null,{},document,host]){let rejected=false;try{descriptor.get.call(receiver);}catch(error){rejected=error instanceof TypeError;}if(!rejected)throw new Error("fragment brand");}
}
globalThis.fragmentElementsPassed=true;
'], runtime, mut messages)
	assert messages == []string{}
	assert runtime.evaluate_host('fragmentElementsPassed')! == 'true'
}

fn test_compact_fragment_selectors_allow_logical_tree_overrides() {
	mut document := html.parse_document('<!doctype html><main id="host"></main>')
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		document.finalize()
	}
	mut messages := []string{}
	run_document_javascript(document, 'https://fragment.test/', [r'
const fragment=document.createDocumentFragment(),child=document.createElement("span");
child.id="child";
fragment.appendChild(child);
const nativeOne=DocumentFragment.prototype.querySelector,nativeAll=DocumentFragment.prototype.querySelectorAll;
for(const name of ["querySelector","querySelectorAll"]){
 const descriptor=Object.getOwnPropertyDescriptor(DocumentFragment.prototype,name);
 if(!descriptor.writable||!descriptor.enumerable||!descriptor.configurable||Object.hasOwn(fragment,name))throw Error(name+" descriptor");
}
if(nativeOne.call(fragment,"#child")!==child||nativeAll.call(fragment,"span")[0]!==child)throw Error("native selectors");
const logical=Object.create(DocumentFragment.prototype,{
 querySelector:{value:selector=>host.querySelector(selector)},
 querySelectorAll:{value:selector=>host.querySelectorAll(selector)}
});
Object.setPrototypeOf(fragment,logical);
host.appendChild(fragment);
if(nativeOne.call(fragment,"#child")!==null||nativeAll.call(fragment,"span").length!==0)throw Error("drained fragment");
if(fragment.querySelector("#child")!==child||fragment.querySelectorAll("span")[0]!==child)throw Error("logical selectors");
const shadow=host.attachShadow({mode:"open"}),rendered=document.createElement("strong");
shadow.appendChild(rendered);
if(shadow.querySelector("strong")!==rendered||nativeAll.call(shadow,"strong")[0]!==rendered)throw Error("shadow selectors");
for(const invoke of [()=>nativeOne.call(host,"span"),()=>nativeOne.call(fragment),()=>nativeAll.call(fragment,Symbol())]){
 let rejected=false;
 try{invoke();}catch(error){rejected=error instanceof TypeError;}
 if(!rejected)throw Error("selector validation");
}
console.log("fragment selectors passed");
'], runtime, mut messages)
	assert messages == ['fragment selectors passed'], messages.join('\n')
}
