module main

import browserjs
import dom
import html
import layout

fn shared_properties_document(markup string) !&dom.Document {
	u := dom.URL{ value: 'https://shared-properties.test/' }
	mut document := html.create_navigation_document(u, u.origin(), none)!
	document.enable_native_storage()
	mut allocations := document.enter_native_storage()
	html.parse_html_from_a_string(document, markup)
	allocations.finish()
	return document
}

fn retire_shared_properties_document(mut document dom.Document) {
	handle := document.layout_engine_handle()
	document.destroy_a_document_and_its_descendants()
	document.finalize()
	layout.retire_native_document_layout(handle)
	document.release_native_storage()
}

fn test_compact_common_accessors_share_functions_and_preserve_own_descriptors() {
	mut document := shared_properties_document('<!doctype html><div id="first">one</div><div id="second">two</div><svg id="drawing"></svg>')!
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		retire_shared_properties_document(mut document)
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
const originals=[first,second,drawing],wrappers=originals.slice();
for(let i=0;i<256;i++)wrappers.push(document.createElement(i%2?"span":"div"));
for(const object of wrappers){
 for(const name of ["getAttribute","hasAttribute","setAttribute","removeAttribute"]){
  if(Object.hasOwn(object,name)||object[name]!==Element.prototype[name])throw new Error("shadowed "+name);
 }
 object.setAttribute("data-probe","ok");
 if(!object.hasAttribute("data-probe")||object.getAttribute("data-probe")!=="ok")throw new Error("attribute read");
 object.removeAttribute("data-probe");
 if(object.hasAttribute("data-probe"))throw new Error("attribute removal");
}
// With the tree-version query, record-backed elements inherit firstChild
// from Element.prototype, whose cached navigation getter the own accessor
// would hide.
const inheritedFirstChild=typeof __ladybirdTreeVersion==="function";
if(inheritedFirstChild){
 const inherited=Object.getOwnPropertyDescriptor(Element.prototype,"firstChild");
 for(const object of wrappers)if(Object.getOwnPropertyDescriptor(object,"firstChild"))throw new Error("own firstChild");
 if(!inherited||typeof inherited.get!=="function")throw new Error("Element.prototype.firstChild");
 if(first.firstChild===null||first.firstChild.nodeValue!=="one"||drawing.firstChild!==null||wrappers[3].firstChild!==null)throw new Error("inherited firstChild value");
}
for(const name of ["id","firstChild","parentNode","parentElement","innerHTML","className","name","disabled","checked","indeterminate","sheet"]){
 if(inheritedFirstChild&&name==="firstChild")continue;
 const getter=Object.getOwnPropertyDescriptor(first,name).get,setter=Object.getOwnPropertyDescriptor(first,name).set;
 for(const object of wrappers){
  const descriptor=Object.getOwnPropertyDescriptor(object,name);
  if(object===drawing&&name==="className"){
   if(descriptor||!(object.className instanceof SVGAnimatedString))throw new Error("SVG className interface");
   continue;
  }
  if(!descriptor||descriptor.get!==getter||descriptor.set!==setter||descriptor.enumerable||!descriptor.configurable)throw new Error("unshared descriptor "+name);
 }
}

first.id="renamed";second.className="changed";drawing.id="svg-renamed";
if(first.id!=="renamed"||second.className!=="changed"||drawing.id!=="svg-renamed")throw new Error("receiver state");
globalThis.sharedPropertyResult=wrappers.length;
'], runtime, mut messages)
	assert messages == []string{}
	assert runtime.evaluate_host('sharedPropertyResult')! == '259'
	assert document.get_element_by_id('renamed') != none
	assert document.get_element_by_id('second')?.get_attribute_value('class') == 'changed'
	assert document.get_element_by_id('svg-renamed') != none
}

fn test_shared_accessors_use_registered_receivers_and_preserve_conversion_exceptions() {
	mut document := shared_properties_document('<!doctype html><div id="first"></div><div id="second"></div>')!
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		retire_shared_properties_document(mut document)
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
const id=Object.getOwnPropertyDescriptor(first,"id"),classes=Object.getOwnPropertyDescriptor(first,"className");
if(id.get.call(second)!=="second")throw new Error("borrowed getter");
id.set.call(second,"renamed-second");
if(first.id!=="first"||second.id!=="renamed-second")throw new Error("borrowed setter");
let conversions=0;
for(const receiver of [null,undefined,{},Object.create(first),{__state:first.__state}]){
 for(const operation of [()=>id.get.call(receiver),()=>classes.set.call(receiver,{toString(){conversions++;return "forged";}})]){
  let rejected=false;try{operation();}catch(error){rejected=error instanceof TypeError;}
  if(!rejected)throw new Error("unregistered receiver");
 }
}
if(conversions)throw new Error("conversion before receiver validation");
const token={original:true};let exact=false;
try{classes.set.call(second,{toString(){throw token;}});}catch(error){exact=error===token;}
if(!exact||second.className!=="")throw new Error("conversion exception");
classes.set.call(second,{toString(){return "converted";}});
globalThis.sharedReceiverResult=second.className;
'], runtime, mut messages)
	assert messages == []string{}
	assert runtime.evaluate_host('sharedReceiverResult')! == 'converted'
	assert document.get_element_by_id('renamed-second')?.get_attribute_value('class') == 'converted'
}

fn test_shared_control_and_content_properties_replay_to_the_native_models() {
	mut document := shared_properties_document('<!doctype html><input id="control" type="checkbox"><div id="text">old text</div><div id="content"><b>old</b></div><section id="parent"><span id="child"></span></section>')!
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		retire_shared_properties_document(mut document)
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
control.checked=true;control.indeterminate=true;control.disabled=true;control.name="choice";
if(!control.checked||!control.indeterminate||control.name!=="choice")throw new Error("control properties");
const textOwner=document.getElementById("text"),parentOwner=document.getElementById("parent");
textOwner.textContent="new text";
if(textOwner.textContent!=="new text")throw new Error("text replay");
content.innerHTML="<i>new markup</i>";content.hidden=true;
if(!content.hidden||content.firstChild.localName!=="i"||content.textContent!=="new markup")throw new Error("markup replay");
content.hidden=false;
if(content.hidden||child.parentNode!==parentOwner||child.parentElement!==parentOwner)throw new Error("live parent or attribute state");
globalThis.sharedControlResult="ok";
'], runtime, mut messages)
	assert messages == []string{}
	assert runtime.evaluate_host('sharedControlResult')! == 'ok'
	control := document.get_element_by_id('control')?
	mut model := html.HTMLInputElementModel.create(unsafe { &dom.HTMLInputElement(control) })
	assert model.checked()
	assert model.indeterminate()
	assert control.has_attribute('disabled')
	assert control.get_attribute_value('name') == 'choice'
	content := document.get_element_by_id('content')?
	assert content.as_node().text_content()? == 'new markup'
	assert !content.has_attribute('hidden')
}

fn test_native_fragments_do_not_acquire_the_element_property_brand() {
	mut document := shared_properties_document('<!doctype html><div id="original"></div>')!
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		retire_shared_properties_document(mut document)
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
const fragment=document.createDocumentFragment();
if(Object.getOwnPropertyDescriptor(fragment,"id"))throw new Error("native fragment has an element accessor");
fragment.id="fragment";fragment.className="legacy";
const id=Object.getOwnPropertyDescriptor(original,"id");
if(fragment.id!=="fragment"||fragment.className!=="legacy"||fragment.parentNode!==null||fragment.parentElement!==null)throw new Error("fragment properties");
let propertyRejected=false;try{id.get.call(fragment);}catch(error){propertyRejected=error instanceof TypeError;}
if(!propertyRejected)throw new Error("native fragment acquired property brand");
let rejected=false;
try{Object.getOwnPropertyDescriptor(Element.prototype,"tagName").get.call(fragment);}catch(error){rejected=error instanceof TypeError;}
if(!rejected)throw new Error("fragment acquired Element brand");
globalThis.sharedFragmentResult="ok";
'], runtime, mut messages)
	assert messages == []string{}
	assert runtime.evaluate_host('sharedFragmentResult')! == 'ok'
}

fn test_data_is_limited_to_character_nodes_and_html_object_url_reflection() {
	mut document := shared_properties_document('<!doctype html><base href="https://assets.example/base/"><div id="plain"></div><object id="embedded" data="../image.svg"></object><svg id="drawing"></svg>')!
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		retire_shared_properties_document(mut document)
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
const check=(actual,expected)=>{if(actual!==expected)throw new Error(String(actual)+" != "+String(expected));};
const xml=document.implementation.createDocument(null,"root");
for(const node of [plain,drawing,document.createElement("span"),document.createElement("data"),document.createElementNS("urn:other","object"),document.createDocumentFragment(),document.doctype]){
 check(node.data,undefined);check("data" in node,false);
}
for(const node of [new Text("text"),new Comment("comment"),xml.createCDATASection("cdata"),document.createProcessingInstruction("target","instruction")]){
 check(node.data,node.nodeValue);check(node.length,node.data.length);node.data="changed";check(node.nodeValue,"changed");
}
check(embedded.data,"https://assets.example/image.svg");
const descriptor=Object.getOwnPropertyDescriptor(HTMLObjectElement.prototype,"data");
check(descriptor.enumerable,true);check(descriptor.configurable,true);check(Object.hasOwn(embedded,"data"),false);
embedded.data={[Symbol.toPrimitive](hint){check(hint,"string");return "other.svg";}};check(embedded.getAttribute("data"),"other.svg");check(embedded.data,"https://assets.example/base/other.svg");
embedded.data="\ud800";check(embedded.getAttribute("data"),"\ufffd");
embedded.removeAttribute("data");check(embedded.data,"");
let rejected=0;
for(const action of [()=>descriptor.get.call(plain),()=>descriptor.set.call(drawing,"x"),()=>{embedded.data=Symbol();}])try{action();}catch(error){if(error instanceof TypeError)rejected++;}
check(rejected,3);check(embedded.hasAttribute("data"),false);
plain.data="expando";check(plain.data,"expando");check(plain.hasAttribute("data"),false);
console.log("data interface placement passed");
'], runtime, mut messages)
	assert messages == ['data interface placement passed'], messages.join('\n')
}

fn test_image_completion_does_not_shadow_author_methods() {
	mut document := shared_properties_document('<!doctype html><img id="parsed-image"><x-transition></x-transition><svg></svg>')!
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		retire_shared_properties_document(mut document)
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
const descriptor=Object.getOwnPropertyDescriptor(HTMLImageElement.prototype,"complete");
if(!descriptor.enumerable||!descriptor.configurable||descriptor.set!==undefined)throw Error("image descriptor");
for(const image of [document.getElementById("parsed-image"),document.createElement("img")]){
 if(Object.hasOwn(image,"complete")||image.complete!==true||descriptor.get.call(image)!==true)throw Error("image completion");
}
for(const element of [document.body,document.querySelector("svg"),document.querySelector("x-transition")]){
 let rejected=false;
 try{descriptor.get.call(element);}catch(error){rejected=error instanceof TypeError;}
 if("complete" in element||!rejected)throw Error("image property leaked to another element");
}
class Transition extends HTMLElement {
 complete(){return "completed";}
 connectedCallback(){console.log(this.complete());}
}
customElements.define("x-transition",Transition);
'], runtime, mut messages)
	assert messages == ['completed'], messages.join('\n')
}

fn test_node_text_content_supports_logical_fragment_overrides() {
	mut document := shared_properties_document('<!doctype html><div id="host" data-state="one">old</div>')!
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		retire_shared_properties_document(mut document)
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
const descriptor=Object.getOwnPropertyDescriptor(Node.prototype,"textContent");
if(!descriptor.configurable||!descriptor.enumerable)throw Error("textContent descriptor");
const fragment=document.createDocumentFragment(),attr=host.getAttributeNode("data-state"),text=document.createTextNode("text"),comment=document.createComment("comment");
for(const node of [host,fragment,attr,text,comment,document,document.doctype]){
 if(Object.hasOwn(node,"textContent"))throw Error("textContent is an own property");
}
if(descriptor.get.call(host)!=="old"||attr.textContent!=="one"||text.textContent!=="text"||comment.textContent!=="comment")throw Error("native text content");
attr.textContent="two";text.textContent="new";comment.textContent=null;
if(host.getAttribute("data-state")!=="two"||text.data!=="new"||comment.data!=="")throw Error("text writes");
document.textContent="ignored";document.doctype.textContent="ignored";
if(document.textContent!==null||document.doctype.textContent!==null)throw Error("document text content");
for(const operation of [()=>descriptor.get.call({}),()=>descriptor.set.call({},"x"),()=>{host.textContent=Symbol();}]){
 let rejected=false;try{operation();}catch(error){rejected=error instanceof TypeError;}
 if(!rejected)throw Error("textContent validation");
}
fragment.textContent="native";
Object.setPrototypeOf(fragment,Object.create(DocumentFragment.prototype,{textContent:{
 get(){return host.textContent;},set(value){host.textContent=value;}
}}));
fragment.textContent="logical";
if(descriptor.get.call(fragment)!=="native"||fragment.textContent!=="logical"||host.textContent!=="logical")throw Error("logical fragment text content");
host.textContent=null;
if(host.textContent!==""||host.firstChild!==null)throw Error("null removes text");
console.log("textContent passed");
'], runtime, mut messages)
	assert messages == ['textContent passed'], messages.join('\n')
}

fn test_html_hidden_reflection_allows_custom_element_accessors_added_after_creation() {
	mut document := shared_properties_document('<!doctype html><div id="host"></div><svg></svg>')!
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		retire_shared_properties_document(mut document)
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
const descriptor=Object.getOwnPropertyDescriptor(HTMLElement.prototype,"hidden");
if(!descriptor.configurable||!descriptor.enumerable||Object.hasOwn(host,"hidden"))throw Error("hidden descriptor");
host.setAttribute("hidden","UNTIL-FOUND");
if(host.hidden!=="until-found")throw Error("hidden read");
for(const [value,expected] of [[true,""],[false,null],[0,null],[NaN,null],[-1,""],[null,null],[undefined,null],["",null],["uNtIl-FoUnD","until-found"]]){
 host.hidden=value;
 if(host.getAttribute("hidden")!==expected)throw Error("hidden reflection "+String(value));
}
const svg=document.querySelector("svg");
if("hidden" in svg)throw Error("non-HTML hidden property");
for(const operation of [()=>descriptor.get.call(svg),()=>descriptor.set.call(svg,true),()=>{host.hidden=Symbol();}]){
 let rejected=false;try{operation();}catch(error){rejected=error instanceof TypeError;}
 if(!rejected)throw Error("hidden validation");
}
const order=[];
class Panel extends HTMLElement {
 connectedCallback(){descriptor.set.call(this,this.shouldHide);}
}
customElements.define("x-panel",Panel);
const panel=document.createElement("x-panel");
Object.defineProperty(Panel.prototype,"hidden",{get(){return this.shouldHide;},set(value){order.push(value);this.shouldHide=value;}});
panel.hidden=true;
host.appendChild(panel);
if(!panel.hidden||panel.getAttribute("hidden")!==""||order.length!==1)throw Error("author accessor");
console.log("hidden passed");
'], runtime, mut messages)
	assert messages == ['hidden passed'], messages.join('\n')
}

fn test_compact_element_literal_keeps_prototypes_and_owner_bound_insertions() {
	mut document := shared_properties_document('<!doctype html><div id="host"></div><svg id="drawing"></svg>')!
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		retire_shared_properties_document(mut document)
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
const span=document.createElement("span"), bold=document.createElement("b");
for(const element of [host,drawing,span,bold]){
 if(Object.hasOwn(element,"__proto__")||!(element instanceof Element))throw Error("prototype");
 const keys=Object.keys(element);
 if(keys.indexOf("insertBefore")!==keys.indexOf("appendChild")+1)throw Error("order");
 for(const [name,arity] of [["appendChild",1],["insertBefore",2]]){
  const d=Object.getOwnPropertyDescriptor(element,name);
  if(!d.writable||!d.enumerable||!d.configurable||d.value.length!==arity||d.value.name!=="")throw Error("descriptor "+name);
 }
}
if(!(host instanceof HTMLDivElement)||!(drawing instanceof SVGElement)||!(span instanceof HTMLSpanElement))throw Error("interface");
const append=host.appendChild,insert=host.insertBefore;
if(append(span)!==span||insert(bold,span)!==bold)throw Error("return");
globalThis.ordered=host.firstChild===bold&&bold.nextSibling===span&&host.lastChild===span;
'], runtime, mut messages)
	assert messages == []string{}
	assert runtime.evaluate_host('ordered')! == 'true'
}
