module main

import dom
import x.json2

struct CompactDocumentAllQuery {
	op   string
	name string
}

fn (mut binding CompactElementQueryBinding) document_all_query(root &dom.Node, value string) !string {
	query := compact_decode_query[CompactDocumentAllQuery](value)!
	mut document := root.as_document() or { return error('TypeError: Illegal Document receiver') }
	collection := document.all()
	if query.op == 'names' { return json2.encode(collection.supported_property_names()) }
	if query.op != 'named' { return error('Unknown HTMLAllCollection operation') }
	if found := collection.named_item(query.name) {
		if element := found.element { return binding.encode_element_states([element]) }
		if named := found.collection {
			return binding.encode_element_states(named.collect_matching_elements())
		}
	}
	return '[]'
}

// The compact realm uses the runtime's normal callable objects for this legacy
// collection. JavaScriptCore's embedding API does not expose [[IsHTMLDDA]].
fn compact_document_all_bootstrap() string {
	return r'
const __compactAllOwners=new WeakMap(),__compactAllCollections=new WeakMap();
function HTMLAllCollection(){throw new TypeError("Illegal HTMLAllCollection constructor");}
Object.defineProperty(HTMLAllCollection,"prototype",{writable:false});
Object.defineProperty(HTMLAllCollection.prototype,Symbol.toStringTag,{value:"HTMLAllCollection",configurable:true});
Object.defineProperty(globalThis,"HTMLAllCollection",{value:HTMLAllCollection,writable:true,configurable:true});
function __compactAllOwner(receiver){
 const owner=__elementApply(__compactNodeGet,__compactAllOwners,[receiver]);
 if(!owner)throw new TypeError("Illegal HTMLAllCollection receiver");
 return owner;
}
function __compactAllIsIndex(name){return typeof name==="string"&&/^(0|[1-9][0-9]*)$/.test(name)&&Number(name)<4294967295;}
function __compactAllQuery(owner,op,name=""){return __queryElements(owner.key,"documentAll",JSON.stringify({op,name}),true);}
function __compactAllNamed(owner,name){
 if(name==="")return null;
 const read=()=>__compactAllQuery(owner,"named",name).map(__queryElement);
 const matches=read();
 return matches.length>1?__classCollection(owner.key,"",read):matches[0]||null;
}
function __compactAllItem(owner,name){
 if(name===undefined)return null;
 name=__compactDocumentString(name);
 return __compactAllIsIndex(name)?owner.elements[Number(name)]||null:__compactAllNamed(owner,name);
}
const __compactAllMembers={
 get length(){return __compactAllOwner(this).elements.length;},
 item(name=undefined){return __compactAllItem(__compactAllOwner(this),name);},
 namedItem(name){
  const owner=__compactAllOwner(this);
  if(arguments.length===0)throw new TypeError("namedItem requires a name");
  return __compactAllNamed(owner,__compactDocumentString(name));
 }
};
Object.defineProperties(HTMLAllCollection.prototype,Object.getOwnPropertyDescriptors(__compactAllMembers));
function __compactDocumentAll(document){
 const key=__compactDocumentState(document).bridgeKey;
 let all=__elementApply(__compactNodeGet,__compactAllCollections,[document]);
 if(all)return all;
 const owner={key,elements:__tagCollection(key,"*")};
 const target=name=>__compactAllItem(owner,name);
 delete target.name;
 delete target.length;
 Object.setPrototypeOf(target,HTMLAllCollection.prototype);
 const member=name=>__compactAllIsIndex(name)?owner.elements[Number(name)]:typeof name==="string"?__compactAllNamed(owner,name)||undefined:undefined;
 all=new Proxy(target,{
  get(target,name,receiver){return Reflect.has(target,name)?Reflect.get(target,name,receiver):member(name);},
  has(target,name){return Reflect.has(target,name)||member(name)!==undefined;},
  ownKeys(target){
   const indices=Array.from({length:owner.elements.length},(_,index)=>String(index));
   const names=__compactAllQuery(owner,"names").filter(name=>!__compactAllIsIndex(name)&&!Reflect.has(target,name));
   return indices.concat(names,Reflect.ownKeys(target));
  },
  getOwnPropertyDescriptor(target,name){
   const own=Reflect.getOwnPropertyDescriptor(target,name);
   if(own||Reflect.has(target,name))return own;
   const value=member(name);
   return value===undefined?undefined:{value,writable:false,enumerable:__compactAllIsIndex(name),configurable:true};
  },
  set(target,name,value,receiver){return (Reflect.has(target,name)||member(name)===undefined)&&Reflect.set(target,name,value,receiver);},
  defineProperty(target,name,descriptor){return (Reflect.has(target,name)||member(name)===undefined)&&Reflect.defineProperty(target,name,descriptor);},
  deleteProperty(target,name){return (Reflect.has(target,name)||member(name)===undefined)&&Reflect.deleteProperty(target,name);},
  preventExtensions(){return false;}
 });
 __elementApply(__elementRecordSet,__compactAllOwners,[all,owner]);
 __elementApply(__elementRecordSet,__compactAllCollections,[document,all]);
 return all;
}
Object.defineProperty(Document.prototype,"all",{get:Object.getOwnPropertyDescriptor({get all(){return __compactDocumentAll(this);}},"all").get,enumerable:true,configurable:true});
'
}
