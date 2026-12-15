module main

import os

const retain_own_attribute_methods = os.getenv('VOX_RETAIN_OWN_ATTRIBUTE_METHODS') == '1'

const late_element_setup = os.getenv('VOX_LATE_ELEMENT_SETUP') == '1'
const trace_element_setup = os.getenv('VOX_TRACE_ELEMENT_SETUP') == '1'

fn compact_late_insert_methods() string {
	if !late_element_setup { return '' }
	return r'o.appendChild=function(child){return __compactInsertNode(o,child,null,false);};o.insertBefore=function(child,reference){return __compactInsertNode(o,child,reference,true);};'
}

// Native elements inherit their attribute methods from Element.prototype.
// Build the legacy literal separately to keep its own keys in the original order.
fn compact_element_wrapper_literal() string {
	attributes := r'
 getAttribute: function (n) { n=__attributeName(s,n); return Object.prototype.hasOwnProperty.call(s.attributes,n)?s.attributes[n]:null; },
 hasAttribute: function(n){return Object.prototype.hasOwnProperty.call(s.attributes,__attributeName(s,n));},
 setAttribute: function (n, v) { n=__attributeName(s,n); if(n==="src")__setElementSource(s,v);else if(n==="data")__setElementData(s,v);else __setAttribute(s,n,v); },
 removeAttribute:function(n){__removeAttribute(s,n);},
'
	// Install the final owner-bound functions in their original key slots.
	// A comma expression preserves the anonymous functions' empty names
	// from assignment to o.appendChild and o.insertBefore.
	insertion := if late_element_setup {
		r'
 appendChild: function (child) { const c=child&&child.__state; if(!c)return child; if(c.tagName==="#node")return __compactInsertNode(o,child,null,false); if(s.tagName==="#document-fragment"){s.children.push(c);s.hasChildren=true;}else{__state.operations.push({op:"appendCreated",target:s.bridgeKey,child:c});s.hasChildren=true;c.parentKey=s.bridgeKey;c.removed=false;} __compactMutationFlush(false);return child; },
 insertBefore:function(child,reference){const c=child&&child.__state,r=reference&&reference.__state;if(c){__state.operations.push({op:"insertCreated",target:s.bridgeKey,child:c,reference:r?r.bridgeKey:"",referenceFirstChild:!!(reference&&reference.__firstChildOf===s.bridgeKey)});s.hasChildren=true;c.parentKey=s.bridgeKey;c.removed=false;}return child;},
'
	} else {
		r'
 appendChild:(0,function(child){return __compactInsertNode(o,child,null,false);}),
 insertBefore:(0,function(child,reference){return __compactInsertNode(o,child,reference,true);}),
'
	}
	members := r'
 remove:function(){if(!s.removed){s.removed=true;s.parentKey="";__state.operations.push({op:"remove",target:s.bridgeKey});__compactMutationFlush(false);}},
 addEventListener: function (n, f) { (__listeners[__listenerKey(s, n)] ||= []).push(f); if(s.tagName==="video"&&s.readyState>=2&&(n==="loadeddata"||n==="seeked"))f.call(this,{type:n,target:this}); },
 removeEventListener: function(n,f){const key=__listenerKey(s,n);__listeners[key]=(__listeners[key]||[]).filter(function(listener){return listener!==f;});},
' + insertion + r'
 moveBefore:function(child,reference){const c=child&&child.__state,r=reference&&reference.__state;if(c){__state.operations.push({op:"moveBefore",target:s.bridgeKey,child:c.bridgeKey,reference:r?r.bridgeKey:""});c.parentKey=s.bridgeKey;c.removed=false;__compactMutationFlush(false);}},
 getContext: function(kind,options) { return s.tagName === "canvas" ? __canvasGetContext(s,kind,options) : null; },
'
	legacy := '{ ' + attributes + members + ' }'
	prototype := if late_element_setup { '' } else { '__proto__:__compactElementPrototype(s),' }
	native := '{ ' + prototype + if retain_own_attribute_methods { attributes } else { '' } + members + ' }'
	mut script := 'const o = s.tagName==="#document-fragment"||s.tagName==="#text"?' + legacy + ':' + native + ';'
	script += 'if(s.tagName!=="#document-fragment"&&s.tagName!=="#text"){'
	if late_element_setup {
		script += '__compactSetElementPrototype(o,__compactElementPrototype(s));'
	} else if trace_element_setup {
		script += 'if(++__directElementCount%500===0)__state.logs.push("Vox direct element setup: "+__directElementCount);'
	}
	return script + '__elementApply(__elementRecordSet,__elementRecords,[o,s]);}'
}

// Common facade accessors depend on their receiver, not on a per-element
// closure. They stay own, non-enumerable properties while sharing the
// functions across the realm; they are configurable so custom element classes
// can replace them. Legacy fragment facades have a separate registry
// so they do not acquire the native Element brand.
fn compact_element_common_properties_bootstrap() string {
	diagnostics := if trace_element_setup { 'let __directElementCount=0;' } else { '' }
	return diagnostics + r'
const __compactLegacyPropertyRecords=new WeakMap(),__compactDefineCommonProperties=Object.defineProperties;
// Bind the captured intrinsic once; a property read needs no argument array.
const __compactCommonElementGet=__elementApply(Function.prototype.bind,__elementRecordGet,[__elementRecords]);
const __compactCommonLegacyGet=__elementApply(Function.prototype.bind,__elementRecordGet,[__compactLegacyPropertyRecords]);
function __compactCommonPropertyState(receiver){
 const state=__compactCommonElementGet(receiver)||__compactCommonLegacyGet(receiver);
 if(!state)throw new TypeError("Illegal compact element property receiver");
 return state;
}
function __compactTextContentString(value){
 if(typeof value==="symbol")throw new TypeError("Cannot convert a Symbol to a string");
 return value===null?"":String(value);
}
const __compactCommonProperties={
 id:{get:function(){return __compactNativeAttributes.read(__compactCommonPropertyState(this),"id",true)||"";},set:function(value){__compactNativeAttributes.write(__compactCommonPropertyState(this),"id",value,true);}},
 firstChild:{get:function(){const s=__compactCommonPropertyState(this);if(s.tagName==="#document-fragment")return s.children.length?__element(s.children[0]):null;return __queryElements(s.bridgeKey,"firstChild","");}},
 parentNode:{get:function(){const s=__compactCommonPropertyState(this);if(s.nativeParent)return __compactNativeParent(s);const p=s.parentKey&&__state.elements[s.parentKey];if(p&&!p.removed)return __compactNodeWrapper(p);return !s.parentKey&&!s.removed&&!s.created&&s.tagName==="html"?document:null;}},
 parentElement:{get:function(){__compactCommonPropertyState(this);const parent=this.parentNode;return parent&&parent.nodeType===1?parent:null;}},
 textContent:{get:function(){return __elementContent(__compactCommonPropertyState(this),"textContent");},set:function(value){const s=__compactCommonPropertyState(this);s.textContent=__compactTextContentString(value);s.innerHTML="";s.textContentDirty=true;s.innerHTMLDirty=false;__compactMutationFlush(false);}},
 innerHTML:{get:function(){return __elementContent(__compactCommonPropertyState(this),"innerHTML");},set:function(value){const s=__compactCommonPropertyState(this);if(__compactTrustedTypes.setInnerHTML(s,value))return;s.innerHTML=String(value);s.innerHTMLDirty=true;s.textContentDirty=false;__compactMutationFlush(false);}},
 className:{get:function(){return __compactNativeAttributes.read(__compactCommonPropertyState(this),"class",true)||"";},set:function(value){__compactNativeAttributes.write(__compactCommonPropertyState(this),"class",value,true);}},
 name:{get:function(){return __compactNativeAttributes.read(__compactCommonPropertyState(this),"name",true)||"";},set:function(value){__compactNativeAttributes.write(__compactCommonPropertyState(this),"name",value,true);}},
 disabled:{get:function(){const s=__compactCommonPropertyState(this);if(s.tagName==="style"){const sheet=__linkStyleSheet(s);return sheet?sheet.disabled:false;}return __compactNativeAttributes.contains(s,"disabled",true);},set:function(value){const s=__compactCommonPropertyState(this);if(s.tagName==="style"){const sheet=__linkStyleSheet(s);if(sheet)sheet.disabled=!!value;return;}if(value)__compactNativeAttributes.write(s,"disabled","",true);else __compactNativeAttributes.remove(s,"disabled",true);}},
 // Activation, radio groups and form reset change these natively.
 checked:{get:function(){const s=__compactCommonPropertyState(this);if(s.tagName==="input")__compactRefreshNativeState(s);return !!s.checked;},set:function(value){const s=__compactCommonPropertyState(this);s.checked=!!value;s.checkedDirty=true;}},
 indeterminate:{get:function(){const s=__compactCommonPropertyState(this);if(s.tagName==="input")__compactRefreshNativeState(s);return !!s.indeterminate;},set:function(value){const s=__compactCommonPropertyState(this);s.indeterminate=!!value;s.indeterminateDirty=true;}},
 sheet:{get:function(){const s=__compactCommonPropertyState(this);return s.tagName==="style"||s.tagName==="link"?__linkStyleSheet(s):null;}}
};
// Configurable, so accessors of a custom element class (such as GitHub
// react-app name) can replace these facade members after construction.
for(const key in __compactCommonProperties)__compactCommonProperties[key].configurable=true;
// SVG elements inherit className, an SVGAnimatedString, from SVGElement.
const __compactSVGCommonProperties=Object.assign({},__compactCommonProperties);delete __compactSVGCommonProperties.className;
// Elements with records read firstChild through Element.prototype, which
// performs the same native query and reuses it while the tree is unchanged;
// only legacy fragment facades need the own accessor (their child list).
const __compactRecordCommonProperties=Object.assign({},__compactCommonProperties),__compactRecordSVGCommonProperties=Object.assign({},__compactSVGCommonProperties);
delete __compactRecordCommonProperties.textContent;delete __compactRecordSVGCommonProperties.textContent;
if(typeof globalThis.__ladybirdTreeVersion==="function"){delete __compactRecordCommonProperties.firstChild;delete __compactRecordSVGCommonProperties.firstChild;}
function __compactElementCommonProperties(object,state){
 const record=!!__compactCommonElementGet(object);
' + compact_legacy_attribute_cleanup() + r'
 if(!record)__elementApply(__elementRecordSet,__compactLegacyPropertyRecords,[object,state]);
 const svg=state&&state.namespaceURI==="http://www.w3.org/2000/svg";
 __compactDefineCommonProperties(object,record?(svg?__compactRecordSVGCommonProperties:__compactRecordCommonProperties):(svg?__compactSVGCommonProperties:__compactCommonProperties));
}
// data is a URL-reflecting member of HTMLObjectElement, rather than Element.
const __compactObjectString=String,__compactObjectWellFormed=String.prototype.toWellFormed;
function __compactObjectPropertyState(receiver){
 const state=__compactCommonElementGet(receiver);
 if(!state||state.namespaceURI!=="http://www.w3.org/1999/xhtml"||String(state.tagName).split(":").pop()!=="object")throw new TypeError("Illegal HTMLObjectElement receiver");
 return state;
}
function __compactInstallObjectData(){Object.defineProperty(HTMLObjectElement.prototype,"data",{
 get:Object.getOwnPropertyDescriptor({get data(){const state=__compactObjectPropertyState(this);return __queryElements(state.bridgeKey,"elementURL","data");}},"data").get,
 set:Object.getOwnPropertyDescriptor({set data(value){const state=__compactObjectPropertyState(this);if(typeof value==="symbol")throw new TypeError("Cannot convert a Symbol to a string");__setElementData(state,__elementApply(__compactObjectWellFormed,__compactObjectString(value),[]));}},"data").set,
 enumerable:true,configurable:true
});}
'
}

fn compact_legacy_attribute_cleanup() string {
	if !retain_own_attribute_methods { return '' }
	return r'if(record)for(const name of ["getAttribute","hasAttribute","setAttribute","removeAttribute"])delete object[name];'
}
