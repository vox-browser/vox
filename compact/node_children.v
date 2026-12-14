@[has_globals]
module main

import browserjs
import browserjs.querywire
import dom
import html
import os
import platform
import strings
import x.json2

// Sibling and child navigations, and childNodes lists, answered for scripts
// in this process (tests).
__global compact_navigation_query_counts [2]u64

const keep_compact_node_insertion_json = os.getenv('VOX_KEEP_COMPACT_NODE_INSERTION_JSON') != ''
const compact_node_insertion_diagnostics = os.getenv('VOX_COMPACT_NODE_INSERTION_DIAGNOSTICS') != ''
__global compact_node_insertion_reported bool

struct CompactNodeInsertionRequest {
	child string
	reference string
	state ?json2.Any
	workspace platform.ThreadScratchScope
}

fn compact_node_insertion_request(input string) !CompactNodeInsertionRequest {
	if !keep_compact_node_insertion_json {
		if child, reference := querywire.parse_node_insertion_keys(input) {
			if compact_node_insertion_diagnostics && !compact_node_insertion_reported {
				compact_node_insertion_reported = true
				eprintln('VOX_COMPACT_NODE_INSERTION direct keys')
			}
			return CompactNodeInsertionRequest{child: child, reference: reference}
		}
	}
	workspace := if keep_compact_node_insertion_json {
		platform.ThreadScratchScope{}
	} else {
		platform.begin_thread_scratch('compact node insertion request')
	}
	fields := compact_decode_query[map[string]json2.Any](input) or {
		workspace.leave()
		message := err.msg().clone()
		workspace.finish()
		return error(message)
	}
	workspace.leave()
	child := json_string_property(fields, 'child') or {
		workspace.finish()
		return error('TypeError: Invalid child node')
	}
	return CompactNodeInsertionRequest{
		child: child
		reference: json_string_property(fields, 'reference') or { '' }
		state: if state := fields['state'] { ?json2.Any(state) } else { none }
		workspace: workspace
	}
}

fn (mut binding CompactElementQueryBinding) child_elements_query(root &dom.Node, action string, value string) string {
	if action == 'childElementCount' {
		parent := unsafe { &dom.ParentNode(root) }
		return parent.child_element_count().str()
	}
	if action == 'childElementAt' {
		mut remaining := value.u32()
		for child in root.children {
			element := child.as_element() or { continue }
			if remaining == 0 { return binding.encode_element_state(element) }
			remaining--
		}
		return 'null'
	}
	mut elements := []&dom.Element{cap: root.children.len}
	for child in root.children {
		if element := child.as_element() {
			elements << element
		}
	}
	return binding.encode_element_states(elements)
}

fn (mut binding CompactElementQueryBinding) node_tree_query(root &dom.Node, action string, value string) !string {
	if action == 'createText' {
		return binding.encode_node_state(root.document().create_text_node(value).as_node())
	}
	if action == 'createFragment' {
		return binding.encode_node_state(root.document().create_document_fragment().as_node())
	}
	if action == 'childNodes' {
		// childNodes with a positive count answers its first children only:
		// the navigation cache's prefetch (last_child.v).
		compact_navigation_query_counts[1]++
		limit := if value.len > 0 { value.int() } else { 0 }
		mut reply := binding.begin_node_query_reply()
		defer { reply.leave() }
		count := if limit > 0 && limit < root.children.len { limit } else { root.children.len }
		if !retain_child_reply_graphs {
			return binding.encode_child_reply(root, count)
		}
		mut nodes := []json2.Any{cap: count}
		for child in root.children {
			if limit > 0 && nodes.len >= limit { break }
			nodes << binding.node_state(child)
		}
		return browserjs.encode_compact_json(json2.Any(nodes))
	}
	if action == 'nodeText' { return json2.encode(root.text_content() or { '' }) }
	connected := root.is_connected()
	mut parent := unsafe { &dom.Node(root) }
	if action == 'setNodeText' {
		parent.set_text_content(value)!
	} else {
		request := compact_node_insertion_request(value)!
		defer { request.workspace.finish() }
		child := binding.node_for_key(request.child) or {
			// The facade sends a child's state only when asked: a node the
			// native side already owns needs none.
			state := request.state or {
				compact_child_state_requests++
				return error('TypeError: Unknown child node')
			}
			if state !is map[string]json2.Any { return error('TypeError: Invalid child node') }
			// The decoder's JSON containers last through materialization. Only
			// strings can escape into native node state or retained bridge keys.
			mut owned := state as map[string]json2.Any
			if !keep_compact_node_insertion_json {
				owned = retain_compact_replay_strings(state) as map[string]json2.Any
			}
			mut elements := binding.elements.clone()
			created := javascript_created_node(binding.document, owned, mut elements) or {
				return error('TypeError: Invalid child node')
			}
			for element_key, element in elements {
				binding.elements[element_key] = element
				binding.keys[voidptr(element)] = element_key
			}
			created
		}
		was_connected := child.is_connected()
		mut reference := ?&dom.Node(none)
		if action == 'insertNode' && request.reference != '' {
			reference = binding.node_for_key(request.reference) or { return error('TypeError: Invalid reference node') }
		}
		compact_insert_node_with_reactions(mut parent, child, reference)!
		if connected || was_connected { binding.note_node_tree_mutation() }
		return binding.encode_node_state(child)
	}
	if connected { binding.note_node_tree_mutation() }
	return json2.encode(root.text_content() or { '' })
}

fn compact_insert_node_with_reactions(mut parent dom.Node, child &dom.Node, reference ?&dom.Node) ! {
	mut agent := html.relevant_similar_origin_window_agent()
	agent.custom_element_reactions_stack.push_element_queue()
	defer {
		if queue := agent.custom_element_reactions_stack.pop_element_queue() {
			dom.invoke_scoped_custom_element_reactions(queue)
		}
	}
	parent.pre_insert(child, reference)!
}

fn (mut binding CompactElementQueryBinding) note_node_tree_mutation() {
	mut runtime := unsafe { &browserjs.Runtime(binding.runtime) }
	runtime.mark_document_state_dirty()
	runtime.mark_document_replay_effects()
}

// Insertions whose child the native side did not own, so it asked the facade
// for the child's state (tests and diagnostics).
__global compact_child_state_requests u64

// Same-binary control: send every inserted child's facade state, as before.
const retain_compact_child_states = os.getenv('VOX_RETAIN_COMPACT_CHILD_STATES') != ''

fn compact_node_children_bootstrap() string {
	return 'const __compactRetainChildStates=${retain_compact_child_states};' + r'
const __compactChildLists=new WeakMap(),__compactChildReaders=new WeakMap(),__childTreeVersion=globalThis.__ladybirdDOMTreeVersion;
function NodeList(){throw new TypeError("Illegal NodeList constructor");}
Object.defineProperty(globalThis,"NodeList",{value:NodeList,writable:true,configurable:true});
Object.defineProperty(NodeList,"prototype",{writable:false});
Object.defineProperty(NodeList.prototype,Symbol.toStringTag,{value:"NodeList",configurable:true});
function __compactChildRead(receiver){const read=__elementApply(__compactNodeGet,__compactChildReaders,[receiver]);if(!read)throw new TypeError("Illegal NodeList receiver");return read();}
Object.defineProperty(NodeList.prototype,"length",{get:function(){return __compactChildRead(this).length;},enumerable:true,configurable:true});
Object.defineProperty(NodeList.prototype,"item",{value:function item(index){if(arguments.length===0)throw new TypeError("NodeList.item requires an index");const nodes=__compactChildRead(this);return nodes[(+index)>>>0]||null;},writable:true,enumerable:true,configurable:true});
for(const [name,kind] of [["keys",0],["values",1],["entries",2]])Object.defineProperty(NodeList.prototype,name,{value:function(){__compactChildRead(this);let index=0;const owner=this;return{next(){const nodes=__compactChildRead(owner);if(index>=nodes.length)return{done:true,value:undefined};const i=index++;return{done:false,value:kind===0?i:kind===1?nodes[i]:[i,nodes[i]]};},[Symbol.iterator](){return this;}};},writable:true,enumerable:true,configurable:true});
Object.defineProperty(NodeList.prototype,Symbol.iterator,{value:NodeList.prototype.values,writable:true,configurable:true});
Object.defineProperty(NodeList.prototype,"forEach",{value:function forEach(callback,thisArg){const nodes=__compactChildRead(this);if(typeof callback!=="function")throw new TypeError("callback must be callable");for(let i=0;i<nodes.length;i++){const current=__compactChildRead(this);if(i<current.length)callback.call(thisArg,current[i],i,this);}},writable:true,enumerable:true,configurable:true});
function __compactNodeState(node){if(node===document)return{bridgeKey:"",nodeType:9};const state=__elementApply(__elementRecordGet,__elementRecords,[node])||__elementApply(__compactNodeGet,__compactNodeRecords,[node]);if(state)return state;const local=__compactForeignNode(node);if(local)return __compactNodeState(local);throw new TypeError("Expected a Node");}
function __compactForeignNode(node){if(node===null||(typeof node!=="object"&&typeof node!=="function")||typeof __ladybirdForeignNodeState!=="function")return null;const encoded=__ladybirdForeignNodeState(node);return encoded?__queryElement(JSON.parse(encoded)):null;}
function __compactInvalidateContent(state){for(let current=state;current;current=current.parentKey&&__state.elements[current.parentKey]){if(!current.textContentDirty)delete current.textContent;if(!current.innerHTMLDirty)delete current.innerHTML;current.nativeContent=true;}}
function __compactInsertNode(parent,child,reference,insert){const own=__compactNodeState(parent),target=__compactNodeState(child),ref=reference==null?null:__compactNodeState(reference),moving=target.nodeType===11?__queryElements(target.bridgeKey,"childNodes",""):[child],oldParents=moving.map(node=>__state.elements[__compactNodeState(node).parentKey]).filter(Boolean);try{const action=insert?"insertNode":"appendNode",request={child:target.bridgeKey,reference:ref?ref.bridgeKey:""};if(__compactRetainChildStates)request.state=target;try{__queryElements(own.bridgeKey,action,JSON.stringify(request));}catch(error){if(!request.state&&/^TypeError: Unknown child node/.test(String(error.message))){request.state=target;__queryElements(own.bridgeKey,action,JSON.stringify(request));}else throw error;}}catch(error){const match=/^(HierarchyRequestError|NotFoundError|NotSupportedError):\s*(.*)/.exec(String(error.message));if(match)throw new DOMException(match[2],match[1]);throw error;}for(const state of oldParents)__compactInvalidateContent(state);for(const node of moving){const state=__compactNodeState(node);state.parentKey=own.bridgeKey;state.nativeParent=true;state.removed=false;}__compactInvalidateContent(own);return child;}
function __compactNodeList(read){
 const indexed=key=>typeof key==="string"&&/^(0|[1-9][0-9]*)$/.test(key)&&Number(key)<4294967295;
 const target=Object.create(NodeList.prototype);
 const list=new Proxy(target,{
  get(target,key,receiver){return indexed(key)?read()[Number(key)]:Reflect.get(target,key,receiver);},
  has(target,key){return indexed(key)?Number(key)<read().length:Reflect.has(target,key);},
  ownKeys(target){return read().map((_,index)=>String(index)).concat(Reflect.ownKeys(target));},
  getOwnPropertyDescriptor(target,key){if(indexed(key)){const node=read()[Number(key)];return node?{value:node,writable:false,enumerable:true,configurable:true}:undefined;}return Reflect.getOwnPropertyDescriptor(target,key);},
  set(target,key,value,receiver){return indexed(key)?false:Reflect.set(target,key,value,receiver);},
  defineProperty(target,key,descriptor){return indexed(key)?false:Reflect.defineProperty(target,key,descriptor);},
  deleteProperty(target,key){return indexed(key)?false:Reflect.deleteProperty(target,key);},
  preventExtensions(){return false;}
 });
 __elementApply(__elementRecordSet,__compactChildReaders,[list,read]);
 return list;
}
function __compactChildNodes(receiver,state){
 const cached=__elementApply(__compactNodeGet,__compactChildLists,[receiver]);if(cached)return cached;
 let version=-1,nodes=[];
 const read=()=>{const current=__childTreeVersion();if(current>=0&&current===version&&!__compactHasPendingDOMState())return nodes;nodes=__queryElements(state.bridgeKey,"childNodes","");version=__childTreeVersion();return nodes;};
 const list=__compactNodeList(read);
 __elementApply(__elementRecordSet,__compactChildLists,[receiver,list]);
 return list;
}
const __compactArrayQuery=__queryElements;
__queryElements=function(key,action,selector,raw){
 const result=__compactArrayQuery(key,action,selector,raw);
 return !raw&&action==="querySelectorAll"?__compactNodeList(()=>result):result;
};
Object.defineProperty(Element.prototype,"childNodes",{get:function(){return __compactChildNodes(this,__compactNodeState(this));},enumerable:true,configurable:true});
Object.defineProperty(document,"childNodes",{get:function(){if(this!==document)throw new TypeError("Illegal Document receiver");return __compactChildNodes(this,{bridgeKey:""});},enumerable:true,configurable:true});
document.createDocumentFragment=function createDocumentFragment(){return __queryElements("","createFragment","");};
document.createTextNode=function createTextNode(data){if(arguments.length===0)throw new TypeError("createTextNode requires data");if(typeof data==="symbol")throw new TypeError("Cannot convert a Symbol to a string");return __queryElements("","createText",String(data));};
// Elements and other node wrappers install their own tree methods. These keep
// documents, including created XML documents, on the same native operations.
for(const [name,value] of Object.entries({
 appendChild(child){if(arguments.length<1)throw new TypeError("appendChild requires a Node");return __compactInsertNode(this,child,null,false);},
 insertBefore(child,reference){if(arguments.length<2)throw new TypeError("insertBefore requires two arguments");return __compactInsertNode(this,child,reference,true);},
 removeChild(child){
  const own=__compactNodeState(this),target=__compactNodeState(child);
  try{__queryElements(own.bridgeKey,"removeChild",target.bridgeKey);}
  catch(error){const message=String(error.message);if(message.indexOf("NotFoundError:")===0)throw new DOMException(message.slice(14).trim(),"NotFoundError");throw error;}
  if(target.tagName&&target.tagName!=="#node"){target.parentKey="";target.removed=true;}
  return child;
 },
 cloneNode(deep){return __queryElements(__compactNodeState(this).bridgeKey,"cloneNode",deep?"deep":"shallow");},
 hasChildNodes(){__compactNodeState(this);return this.firstChild!==null;}
}))if(!Object.prototype.hasOwnProperty.call(Node.prototype,name))Object.defineProperty(Node.prototype,name,{value,writable:true,enumerable:true,configurable:true});
' + compact_child_node_bootstrap() + compact_fragment_elements_bootstrap() + compact_create_comment_bootstrap() + compact_parent_node_bootstrap() + compact_shadow_root_bootstrap() + compact_selector_matches_bootstrap() + compact_selector_first_bootstrap()
}

const retain_child_reply_graphs = os.getenv('VOX_RETAIN_CHILD_REPLY_GRAPHS') == '1'
const child_reply_diagnostics = os.getenv('VOX_CHILD_REPLY_DIAGNOSTICS') == '1'

// Parser-created children can arrive after the original bridge keys were
// seeded. Assign those keys in retained storage just as node_state does.
fn (mut binding CompactElementQueryBinding) encode_child_reply(root &dom.Node, count int) string {
	if count == 0 { return '[]' }
	mut out := strings.new_builder(512)
	out.write_u8(`[`)
	for index in 0 .. count {
		if index > 0 { out.write_u8(`,`) }
		child := root.children[index]
		element := child.as_element() or {
			browserjs.write_compact_json_any(mut out, binding.node_state(child))
			continue
		}
		key, materialized := binding.materialize_element(element)
		if materialized {
			out.write_string('{"bridgeKey":')
			browserjs.write_compact_json_string(mut out, key)
			out.write_u8(`}`)
			if child_reply_diagnostics { eprintln('Vox direct child identity') }
		} else if binding.can_stream_initial_element(element) {
			binding.write_initial_element_reply(mut out, element, key)
			if child_reply_diagnostics { eprintln('Vox direct child element reply numbered=${key.starts_with('__element_')}') }
		} else {
			browserjs.write_compact_json_any(mut out, binding.initial_element_state(element, key))
		}
	}
	out.write_u8(`]`)
	return out.str()
}

// Keep control models, image availability and customized or cross-document
// elements on the general state builder.
fn (binding &CompactElementQueryBinding) can_stream_initial_element(element &dom.Element) bool {
	return voidptr(element.document()) == voidptr(binding.document)
		&& element.local_name() !in ['img', 'input', 'textarea', 'select', 'option', 'video']
		&& element.custom_element_is_value() == none
}

// Match javascript_initial_element_state(native_parent=true) in bytewise
// key order, including the original attribute record order and escaping.
fn (binding &CompactElementQueryBinding) write_initial_element_reply(mut out strings.Builder, element &dom.Element, key string) {
	parent_key := if parent := element.as_node().parent_element() {
		binding.keys[voidptr(parent)] or { '' }
	} else { '' }
	index := if key.starts_with('__element_') { key['__element_'.len..].int() } else { -1 }
	out.write_string('{"attributeRecords":')
	browserjs.write_compact_attribute_records_json(mut out, element)
	out.write_string(',"attributes":')
	browserjs.write_compact_attributes_json(mut out, element)
	out.write_string(',"bridgeKey":')
	browserjs.write_compact_json_string(mut out, key)
	out.write_string(',"className":')
	browserjs.write_compact_json_string(mut out, element.get_attribute_value('class'))
	out.write_string(',"disabled":')
	out.write_string(if element.has_attribute('disabled') { 'true' } else { 'false' })
	out.write_string(',"elementIndex":')
	out.write_decimal(i64(index))
	out.write_string(',"hasChildren":')
	out.write_string(if element.as_node().has_children() { 'true' } else { 'false' })
	out.write_string(',"height":')
	browserjs.write_compact_json_string(mut out, element.get_attribute_value('height'))
	out.write_string(',"id":')
	browserjs.write_compact_json_string(mut out, element.get_attribute_value('id'))
	out.write_string(',"namespaceURI":')
	browserjs.write_compact_json_string(mut out, element.namespace_uri() or { '' })
	out.write_string(',"nativeParent":true,"onclick":')
	browserjs.write_compact_json_string(mut out, element.get_attribute_value('onclick'))
	out.write_string(',"parentKey":')
	browserjs.write_compact_json_string(mut out, parent_key)
	out.write_string(',"src":')
	browserjs.write_compact_json_string(mut out, element.get_attribute_value('src'))
	out.write_string(',"styleText":')
	browserjs.write_compact_json_string(mut out, element.get_attribute_value('style'))
	out.write_string(',"tagName":')
	browserjs.write_compact_json_string(mut out, if element.prefix() != none { element.qualified_name_str() } else { element.local_name() })
	out.write_string(',"width":')
	browserjs.write_compact_json_string(mut out, element.get_attribute_value('width'))
	out.write_u8(`}`)
}
