module main

import browserjs
import css
import dom
import os
import platform
import strings
import x.json2

struct CompactInlineStyleQuery {
	op       string
	name     string
	value    string
	priority string
	index    u32
}

// Inline style edits use the same declaration as style attributes and layout.
// In particular, a cssText replacement must not leave a second property cache.
fn (mut binding CompactElementQueryBinding) inline_style_query(root &dom.Node, source string) !string {
	element := root.as_element() or { return error('TypeError: Invalid inline style owner') }
	query := compact_decode_query[CompactInlineStyleQuery](source)!
	previous_style := element.get_attribute_value('style')
	had_style := element.has_attribute('style')
	mut storage := element.document().native_storage()
	mut allocation_scope := platform.RetainedArenaScope{}
	if storage != unsafe { nil } { allocation_scope = storage.enter_nested() }
	defer { allocation_scope.finish() }
	mut declaration := css.element_style(element)
	mut result := json2.Any('')
	match query.op {
		'supported' {
			result = css.property_id_from_string(query.name) != none || query.name.starts_with('--')
		}
		'value' { result = declaration.get_property_value(query.name) }
		'priority' { result = declaration.get_property_priority(query.name) }
		'item' { result = declaration.item(uint(query.index)) }
		'text' { result = declaration.css_text() }
		'names' {
			mut names := []json2.Any{}
			mut index := uint(0)
			for {
				name := declaration.item(index)
				if name == '' { break }
				names << json2.Any(name)
				index++
			}
			result = names
		}
		// CSS parsing can retain token strings after the request is retired.
		'set' {
			declaration.set_property(query.name.clone(), query.value.clone(), query.priority.clone())!
		}
		'remove' { result = declaration.remove_property(query.name)! }
		'replace' { declaration.set_css_text(query.value.clone())! }
		else { return error('Invalid inline style operation') }
	}
	if binding.runtime != unsafe { nil } && query.op in ['set', 'remove', 'replace']
		&& (previous_style != element.get_attribute_value('style') || had_style != element.has_attribute('style')) {
		mut runtime := unsafe { &browserjs.Runtime(binding.runtime) }
		runtime.mark_document_state_dirty()
		runtime.mark_document_replay_effects()
		// CSSStyleDeclaration mutators are [CEReactions]: the style attribute's
		// attributeChangedCallback runs before the method returns.
		mut reaction_document := unsafe { &dom.Document(element.document()) }
		reaction_document.invoke_custom_element_reactions()
	}
	// The declaration and any reaction writes are already owned by the DOM.
	// The attribute records and encoded reply can retire after the host copy.
	allocation_scope.finish()
	mut reply := platform.ThreadScratchScope{}
	$if prealloc {
		if binding.temporary_reply_enabled {
			reply = platform.begin_thread_scratch('compact inline style reply')
			binding.reply_workspace = reply
		}
	}
	defer { reply.leave() }
	return compact_inline_style_reply_json(element, result)
}

// The inline style reply, written with json2's byte encoding (sorted keys).
// Each style write answered with the element's whole attribute state, and
// encoding it through json2.Any maps dominated `element.style.x = value`.
fn compact_inline_style_reply_json(element &dom.Element, result json2.Any) string {
	mut out := strings.new_builder(256)
	out.write_string('{"attributeRecords":')
	browserjs.write_compact_attribute_records_json(mut out, element)
	out.write_string(',"attributes":')
	browserjs.write_compact_attributes_json(mut out, element)
	out.write_string(',"styleText":')
	browserjs.write_compact_json_string(mut out, element.get_attribute_value('style'))
	out.write_string(',"value":')
	out.write_string(json2.encode(result))
	out.write_u8(`}`)
	return out.str()
}

const eager_inline_style = os.getenv('VOX_EAGER_INLINE_STYLE') == '1'
const inline_style_diagnostics = os.getenv('VOX_INLINE_STYLE_DIAGNOSTICS') == '1'

fn compact_inline_style_bootstrap() string {
	return 'const __eagerInlineStyle=${eager_inline_style},__traceInlineStyle=${inline_style_diagnostics};' + r'
const __inlineStyleCreate=Object.create,__inlineStyleProxy=Proxy;
let __inlineStyleBindings=0,__inlineStyleProxies=0;
const __inlineStyleOwners=new WeakMap();
const __inlineStyleProperties=new Map();
const __inlineStyleName=property=>property==="cssFloat"?"float":property.startsWith("--")?property:__styleName(property);
function __inlineStyleSupported(owner,property){
 if(!__inlineStyleProperties.has(property))__inlineStyleProperties.set(property,__inlineStyleQuery(owner,"supported",__inlineStyleName(property)));
 return __inlineStyleProperties.get(property);
}
const __inlineStyleString=value=>{if(typeof value==="symbol")throw new TypeError("Cannot convert a Symbol to a string");return String(value);};
const __inlineStyleOwner=receiver=>{
 const owner=__elementApply(__elementRecordGet,__inlineStyleOwners,[receiver]);
 if(!owner)throw new TypeError("Illegal CSSStyleDeclaration receiver");return owner;
};
function __inlineStyleQuery(owner,op,name="",value="",priority="",index=0){
 const result=__queryElements(owner.bridgeKey,"inlineStyle",JSON.stringify({op,name,value,priority,index}));
 owner.styleText=result.styleText;owner.attributes=result.attributes;owner.attributeRecords=result.attributeRecords;
 return result.value;
}
const __inlineStylePrototype={
 getPropertyValue(name){const owner=__inlineStyleOwner(this);if(!arguments.length)throw new TypeError("getPropertyValue requires a property");return __inlineStyleQuery(owner,"value",__inlineStyleString(name));},
 getPropertyPriority(name){const owner=__inlineStyleOwner(this);if(!arguments.length)throw new TypeError("getPropertyPriority requires a property");return __inlineStyleQuery(owner,"priority",__inlineStyleString(name));},
 setProperty(name,value,priority=""){const owner=__inlineStyleOwner(this);if(arguments.length<2)throw new TypeError("setProperty requires a property and value");name=__inlineStyleString(name);value=value===null?"":__inlineStyleString(value);priority=priority===null?"":__inlineStyleString(priority);__inlineStyleQuery(owner,"set",name,value,priority);},
 removeProperty(name){const owner=__inlineStyleOwner(this);if(!arguments.length)throw new TypeError("removeProperty requires a property");return __inlineStyleQuery(owner,"remove",__inlineStyleString(name));},
 item(index){const owner=__inlineStyleOwner(this);if(!arguments.length)throw new TypeError("item requires an index");return __inlineStyleQuery(owner,"item","","","",(+index)>>>0);},
 get length(){return __inlineStyleQuery(__inlineStyleOwner(this),"names").length;},
 get cssText(){return __inlineStyleQuery(__inlineStyleOwner(this),"text");},
 set cssText(value){__inlineStyleQuery(__inlineStyleOwner(this),"replace","",__inlineStyleString(value));},
 get parentRule(){__inlineStyleOwner(this);return null;},
 *[Symbol.iterator](){yield* __inlineStyleQuery(__inlineStyleOwner(this),"names");}
};
// Keep the own descriptor in its original slot. The declaration is live,
// so its first read observes even attribute changes made after binding.
function __compactBindInlineStyle(object,owner){
 let declaration=__eagerInlineStyle?__styleProxy(owner):undefined;
 Object.defineProperty(object,"style",{
  get:function(){return declaration||(declaration=__styleProxy(owner));},
  set:function(value){(declaration||(declaration=__styleProxy(owner))).cssText=value;},
  enumerable:true,configurable:true
 });
 if(__traceInlineStyle && ++__inlineStyleBindings%250===0)
  __state.logs.push("Vox inline styles: "+__inlineStyleBindings+" wrappers, "+__inlineStyleProxies+" proxies");
}
function __styleProxy(owner){
 if(__traceInlineStyle)++__inlineStyleProxies;
 const target=__inlineStyleCreate(__inlineStylePrototype);
 const proxy=new __inlineStyleProxy(target,{
  get(target,property,receiver){
   if(Reflect.has(target,property))return Reflect.get(target,property,receiver);
   if(typeof property!=="string")return undefined;
   if(/^(0|[1-9][0-9]*)$/.test(property)){const name=__inlineStyleQuery(owner,"item","","","",Number(property)>>>0);return name||undefined;}
   return __inlineStyleSupported(owner,property)?__inlineStyleQuery(owner,"value",__inlineStyleName(property)):undefined;
  },
  set(target,property,value,receiver){
   if(Reflect.has(target,property))return Reflect.set(target,property,value,receiver);
   if(typeof property!=="string")return Reflect.set(target,property,value,receiver);
   if(!__inlineStyleSupported(owner,property))return Reflect.set(target,property,value,receiver);
   __inlineStyleQuery(owner,"set",__inlineStyleName(property),value===null?"":__inlineStyleString(value));return true;
  },
  has(target,property){return Reflect.has(target,property)||typeof property==="string"&&(__inlineStyleSupported(owner,property)||/^(0|[1-9][0-9]*)$/.test(property)&&!!__inlineStyleQuery(owner,"item","","","",Number(property)>>>0));}
 });
 __elementApply(__elementRecordSet,__inlineStyleOwners,[target,owner]);
 __elementApply(__elementRecordSet,__inlineStyleOwners,[proxy,owner]);
 return proxy;
}
'
}
