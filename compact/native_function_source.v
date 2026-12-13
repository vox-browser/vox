module main

import os

// Same-binary control: leave bridge functions with their JavaScript source text.
const plain_bridge_function_source = os.getenv('VOX_PLAIN_BRIDGE_FUNCTION_SOURCE') != ''
// Same-binary control: format every platform function's source text while
// marking it, as before the registry formatted them on first use.
const eager_platform_function_source = os.getenv('VOX_EAGER_PLATFORM_FUNCTION_SOURCE') != ''

// The compact engine implements many platform operations as JavaScript
// functions, such as document.getElementsByClassName, Node.contains and
// compareDocumentPosition. Engines print platform functions as
// `function name() { [native code] }`, and libraries rely on it: Sizzle (in
// jQuery) enables its getElementsByClassName finder and native containment and
// ordering only for functions whose source matches /\{\s*\[native \w/. With the
// JavaScript text visible it fell back to scanning getElementsByTagName("*")
// with per-element attribute and offsetWidth reads; Old Reddit's
// DOMContentLoaded handlers made 39,316 bridge calls instead of 2,146.
//
// This runs after the native bindings install their globals and before page scripts:
// every function then reachable from the global object, document and the
// global constructors (including their prototypes, getters and setters) prints
// as a platform function. Functions created later, including all page script,
// keep their source text. The private weak source registry belongs to the agent, so
// borrowing another same-origin realm's toString preserves platform identity.
//
// Marking records each function's initial name. The registry formats its text
// (its own source when that is already native code, otherwise the native
// template with that name) the first time a script asks. Formatting every
// marked function up front, including the full source text of each bridge
// function, cost about 52M instructions on the archived Hacker News launch.
// The walk reflects about 6,700 properties there; indexed loops, and calling
// mark only for functions, took about a fifth less than for-of iteration.
fn compact_native_function_source_bootstrap() string {
	if plain_bridge_function_source { return '' }
	if !eager_platform_function_source {
		return r'
(function(markNative){
 const descriptor=Reflect.getOwnPropertyDescriptor,ownKeys=Reflect.ownKeys;
 function mark(value){
  const own=descriptor(value,"name");
  markNative(value,own!==undefined&&typeof own.value==="string"?own.value:"",true);
 }
 function markObject(object){
  if(object===null||(typeof object!=="object"&&typeof object!=="function"))return;
  const keys=ownKeys(object);
  for(let index=0;index<keys.length;index++){
   let own;try{own=descriptor(object,keys[index]);}catch(error){continue;}if(own===undefined)continue;
   const value=own.value;if(typeof value==="function"){mark(value);continue;}
   const get=own.get;if(typeof get==="function")mark(get);
   const set=own.set;if(typeof set==="function")mark(set);
  }
 }
 markObject(globalThis);markObject(document);
 const globals=ownKeys(globalThis);
 for(let index=0;index<globals.length;index++){
  let own;try{own=descriptor(globalThis,globals[index]);}catch(error){continue;}
  const value=own&&own.value;if(typeof value!=="function")continue;
  markObject(value);let prototype;try{prototype=value.prototype;}catch(error){continue;}
  if(prototype!==null&&typeof prototype==="object")markObject(prototype);
 }
})'
	}
	return r'
(function(markNative){
 const sourceText=Function.prototype.toString,apply=Reflect.apply,descriptor=Reflect.getOwnPropertyDescriptor,ownKeys=Reflect.ownKeys;
 const nativeTemplate=apply(sourceText,Object.prototype.hasOwnProperty,[]);
 function mark(value){
  if(typeof value!=="function")return;
  const original=apply(sourceText,value,[]),own=descriptor(value,"name"),name=own&&typeof own.value==="string"?own.value:"";
  markNative(value,original.includes("[native code]")?original:nativeTemplate.replace("hasOwnProperty",name));
 }
 function markObject(object){
  if(object===null||(typeof object!=="object"&&typeof object!=="function"))return;
  for(const key of ownKeys(object)){let own;try{own=descriptor(object,key);}catch(error){continue;}if(!own)continue;mark(own.value);mark(own.get);mark(own.set);}
 }
 markObject(globalThis);markObject(document);
 for(const key of ownKeys(globalThis)){
  let own;try{own=descriptor(globalThis,key);}catch(error){continue;}
  const value=own&&own.value;if(typeof value!=="function")continue;
  markObject(value);let prototype;try{prototype=value.prototype;}catch(error){continue;}
  if(prototype!==null&&typeof prototype==="object")markObject(prototype);
 }
})'
}
