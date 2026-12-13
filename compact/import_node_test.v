module main

import browserjs
import html

fn test_compact_import_node_renders_a_fetched_turbo_frame() {
	mut document := html.parse_document('<!doctype html><main id="issues">Repository code</main>')
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		document.finalize()
	}
	mut messages := []string{}
	run_document_javascript(document, 'https://github.com/vlang/v', [r'
class TurboFrame extends HTMLElement {
 constructor(){super();this.initialized=true;}
}
customElements.define("turbo-frame",TurboFrame);
const response=new DOMParser().parseFromString("<turbo-frame id=issues><a href=/vlang/v/issues/42>Issue 42</a></turbo-frame>","text/html");
const original=response.body.querySelector("turbo-frame"),sourceLink=original.firstChild;
const frame=document.importNode(original,true),link=frame.firstChild;
if(!(frame instanceof TurboFrame)||!frame.initialized||frame.id!=="issues")throw Error("imported frame upgrade");
if(frame===original||frame.ownerDocument!==document||frame.parentNode!==null||link===sourceLink||link.ownerDocument!==document)throw Error("imported tree identity");
const target=document.getElementById("issues"),range=document.createRange();
range.selectNodeContents(target);range.deleteContents();
const contents=frame.ownerDocument.createRange();contents.selectNodeContents(frame);
target.appendChild(contents.extractContents());
if(target.firstChild!==link||link.textContent!=="Issue 42"||!link.isConnected||frame.firstChild!==null)throw Error("render imported frame");
if(original.ownerDocument!==response||original.firstChild!==sourceLink||sourceLink.ownerDocument!==response)throw Error("source tree changed");
globalThis.frameImportPassed=true;
'], runtime, mut messages)
	assert messages == []string{}, messages.str()
	assert runtime.evaluate_host('frameImportPassed')! == 'true'
	host := document.get_element_by_id('issues')?
	assert host.as_node().text_content()? == 'Issue 42'
}

fn test_compact_import_node_copies_template_content_and_validates_arguments() {
	mut document := html.parse_document('<!doctype html><template id="source"><b>Label</b><!--note--></template>')
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		document.finalize()
	}
	mut messages := []string{}
	run_document_javascript(document, 'https://template.test/', [r'
const other=document.implementation.createHTMLDocument("other"),source=document.getElementById("source").content;
for(const copy of [other.importNode(source),other.importNode(source,false),other.importNode(source,undefined)]){
 if(!(copy instanceof DocumentFragment)||copy.ownerDocument!==other||copy.hasChildNodes())throw Error("shallow fragment import");
}
const copy=other.importNode(source,true);
if(copy===source||copy.ownerDocument!==other||copy.firstChild===source.firstChild||copy.firstChild.ownerDocument!==other||copy.lastChild.data!=="note")throw Error("deep fragment import");
other.body.appendChild(copy);
if(other.body.textContent!=="Label"||source.firstChild.textContent!=="Label"||source.firstChild.ownerDocument===other)throw Error("import and insert");
const host=document.createElement("div"),root=host.attachShadow({mode:"open"});
for(const [action,name] of [[()=>document.importNode(),"TypeError"],[()=>document.importNode({nodeType:1}),"TypeError"],[()=>document.importNode.call({},host),"TypeError"],[()=>document.importNode(other),"NotSupportedError"],[()=>document.importNode(root),"NotSupportedError"]]){
 let caught;try{action();}catch(error){caught=error;}
 if(!caught||caught.name!==name||(name==="NotSupportedError"&&!(caught instanceof DOMException)))throw Error("import validation "+name);
}
globalThis.fragmentImportPassed=true;
'], runtime, mut messages)
	assert messages == []string{}, messages.str()
	assert runtime.evaluate_host('fragmentImportPassed')! == 'true'
}
