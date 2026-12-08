module main

import browserjs
import html

fn test_document_all_reads_live_indexed_and_named_members() {
	mut document := html.parse_document('<!doctype html><div id="duplicate"></div><input name="duplicate"><span name="ignored"></span><i id="01"></i>')
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		document.finalize()
	}
	mut messages := []string{}
	run_document_javascript(document, 'https://all-collection.test/', [r'
const all=document.all,first=document.querySelector("div"),second=document.querySelector("input");
if(all!==document.all||!(all instanceof HTMLAllCollection)||Object.prototype.toString.call(all)!=="[object HTMLAllCollection]")throw Error("stable collection");
const getter=Object.getOwnPropertyDescriptor(Document.prototype,"all").get;
if(getter.call(document)!==all||all[0]!==document.documentElement||all.item(0)!==all[0]||all("0")!==all[0])throw Error("indexed members");
if(all.length!==document.querySelectorAll("*").length||all[999]!==undefined||all.item(999)!==null||all.item()!==null)throw Error("collection bounds");
if(all.namedItem("ignored")!==null||all.item("01")!==document.getElementById("01"))throw Error("named members");
const named=all.duplicate;
if(!(named instanceof HTMLCollection)||named.length!==2||named[0]!==first||all("duplicate")[1]!==second)throw Error("duplicate name");
if(!("duplicate" in all)||!Object.keys(all).includes("0")||Object.keys(all).includes("duplicate"))throw Error("enumeration");
const before=all.length;
second.remove();
if(named.length!==1||all.duplicate!==first||all.length!==before-1)throw Error("live collection");
const foreign=document.implementation.createHTMLDocument("another document"),added=foreign.createElement("aside");
added.id="foreign";foreign.body.appendChild(added);
if(foreign.all===all||foreign.all.namedItem("foreign")!==added||all.namedItem("foreign")!==null)throw Error("document ownership");
for(const call of [()=>getter.call({}),()=>new HTMLAllCollection(),()=>all.namedItem(),()=>all(Symbol())]){
 let rejected=false;try{call();}catch(error){rejected=error instanceof TypeError;}
 if(!rejected)throw Error("collection validation");
}
console.log("all collection passed");
'], runtime, mut messages)
	assert messages == ['all collection passed'], messages.join('\n')
}
