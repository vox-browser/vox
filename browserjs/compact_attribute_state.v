module browserjs

import dom
import os
import strings
import x.json2

// The compact facade's qualified-name view retains the first matching Attr;
// namespace/local-name identity and attribute order remain in the record list.
pub fn compact_attribute_state(element &dom.Element) ([]json2.Any, map[string]json2.Any) {
	mut records := []json2.Any{}
	mut attributes := map[string]json2.Any{}
	list := element.attribute_list() or { return records, attributes }
	for attribute in list.attrs {
		mut prefix := json2.Any(json2.Null{})
		if value := attribute.prefix() { prefix = json2.Any(value) }
		mut namespace_uri := json2.Any(json2.Null{})
		if value := attribute.namespace_uri() { namespace_uri = json2.Any(value) }
		records << json2.Any({
			'name': json2.Any(attribute.name())
			'localName': json2.Any(attribute.local_name())
			'prefix': prefix
			'namespaceURI': namespace_uri
			'value': json2.Any(attribute.value())
		})
		if attribute.name() !in attributes {
			attributes[attribute.name()] = json2.Any(attribute.value())
		}
	}
	return records, attributes
}

// Writes `value` exactly as json2.encode(value) does. Plain ASCII without
// quotes, backslashes or control characters is copied; everything else uses
// json2's own escaping.
pub fn write_compact_json_string(mut out strings.Builder, value string) {
	for index in 0 .. value.len {
		character := unsafe { value.str[index] }
		if character < 0x20 || character == `"` || character == `\\` || character >= 0x80 {
			out.write_string(json2.encode(value))
			return
		}
	}
	out.write_u8(`"`)
	out.write_string(value)
	out.write_u8(`"`)
}

fn write_compact_json_optional_string(mut out strings.Builder, value ?string) {
	if text := value {
		write_compact_json_string(mut out, text)
	} else {
		out.write_string('null')
	}
}

// The `attributeRecords` array of compact_attribute_state, as json2 encodes
// it: records in attribute order, each with its keys sorted.
pub fn write_compact_attribute_records_json(mut out strings.Builder, element &dom.Element) {
	out.write_u8(`[`)
	if list := element.attribute_list() {
		for index, attribute in list.attrs {
			if index > 0 { out.write_u8(`,`) }
			out.write_string('{"localName":')
			write_compact_json_string(mut out, attribute.local_name())
			out.write_string(',"name":')
			write_compact_json_string(mut out, attribute.name())
			out.write_string(',"namespaceURI":')
			write_compact_json_optional_string(mut out, attribute.namespace_uri())
			out.write_string(',"prefix":')
			write_compact_json_optional_string(mut out, attribute.prefix())
			out.write_string(',"value":')
			write_compact_json_string(mut out, attribute.value())
			out.write_u8(`}`)
		}
	}
	out.write_u8(`]`)
}

const heap_attribute_projection = os.getenv('VOX_HEAP_ATTRIBUTE_PROJECTION') == '1'
const trace_attribute_projection = os.getenv('VOX_TRACE_ATTRIBUTE_PROJECTION') == '1'

// The `attributes` object of compact_attribute_state, as json2 encodes it:
// the first value of each qualified name, keys sorted bytewise.
pub fn write_compact_attributes_json(mut out strings.Builder, element &dom.Element) {
	if !heap_attribute_projection {
		list := element.attribute_list() or {
			out.write_string('{}')
			return
		}
		if list.attrs.len <= 16 {
			if trace_attribute_projection {
				eprintln('Vox stack attribute projection ${list.attrs.len}')
			}
			// Stable sorting keeps the first qualified name first, even when
			// multiple namespaces supply it. Keep only indexes on the stack.
			mut order := [16]int{}
			for i, attr in list.attrs {
				name := attr.name()
				mut slot := i
				for slot > 0 && list.attrs[order[slot - 1]].name() > name {
					order[slot] = order[slot - 1]
					slot--
				}
				order[slot] = i
			}
			out.write_u8(`{`)
			mut previous := ''
			for i in 0 .. list.attrs.len {
				attr := list.attrs[order[i]]
				name := attr.name()
				if i > 0 {
					if name == previous { continue }
					out.write_u8(`,`)
				}
				write_compact_json_string(mut out, name)
				out.write_u8(`:`)
				write_compact_json_string(mut out, attr.value())
				previous = name
			}
			out.write_u8(`}`)
			return
		}
	}
	mut names := []string{}
	mut values := []string{}
	if list := element.attribute_list() {
		for attribute in list.attrs {
			name := attribute.name()
			if name in names { continue }
			names << name
			values << attribute.value()
		}
	}
	// Attribute lists are short: an insertion sort of indexes, bytewise like
	// json2's key order.
	mut order := []int{len: names.len, init: index}
	for position in 1 .. order.len {
		current := order[position]
		mut slot := position
		for slot > 0 && names[order[slot - 1]] > names[current] {
			order[slot] = order[slot - 1]
			slot--
		}
		order[slot] = current
	}
	out.write_u8(`{`)
	for position, index in order {
		if position > 0 { out.write_u8(`,`) }
		write_compact_json_string(mut out, names[index])
		out.write_u8(`:`)
		write_compact_json_string(mut out, values[index])
	}
	out.write_u8(`}`)
}

// Main owns the explicit public-mutation journal. Native reflection updates
// this facade state only, because the native setter writes the actual DOM.
pub fn compact_attribute_bootstrap() string {
	return r'const __compactAttributes=(function(create,define,remove,keys,push,splice,apply){
 "use strict";
 function copy(record){return {name:record.name,localName:record.localName,prefix:record.prefix,namespaceURI:record.namespaceURI,value:record.value};}
 function names(state){
  const result=[],records=state.attributeRecords;
  for(let i=0;i<records.length;i++)apply(push,result,[records[i].name]);
  return result;
 }
 function project(state){
  const attributes=state.attributes||create(null),names=keys(attributes),records=state.attributeRecords,seen=create(null);
  for(let i=0;i<names.length;i++)remove(attributes,names[i]);
  for(let i=0;i<records.length;i++){
   const record=records[i],name=record.name;
   if(seen[name]===true)continue;
   define(seen,name,{value:true,enumerable:true,configurable:true});
   define(attributes,name,{value:record.value,writable:true,enumerable:true,configurable:true});
  }
  define(state,"attributes",{value:attributes,writable:true,enumerable:true,configurable:true});
  define(state,"attributesDirty",{value:true,writable:true,enumerable:true,configurable:true});
 }
 function set(state,name,value){
  const records=state.attributeRecords;
  let record=null;
  for(let i=0;i<records.length;i++)if(records[i].name===name){record=records[i];break;}
  if(record===null){record={name:name,localName:name,prefix:null,namespaceURI:null,value:value};apply(push,records,[record]);}
  else record.value=value;
  project(state);return copy(record);
 }
 function removeFirst(state,name){
  const records=state.attributeRecords;
  let record=null;
  for(let i=0;i<records.length;i++)if(records[i].name===name){record=records[i];apply(splice,records,[i,1]);break;}
  project(state);return record===null?null:copy(record);
 }
 function reflect(state,name,value,qualifiedRemoval){
  const records=state.attributeRecords,present=typeof value==="string"||!!value;
  if(!present&&qualifiedRemoval===true){removeFirst(state,name);return;}
  let record=null,index=-1;
  for(let i=0;i<records.length;i++)if(records[i].namespaceURI===null&&records[i].localName===name){record=records[i];index=i;break;}
  if(present){
   if(record===null){record={name:name,localName:name,prefix:null,namespaceURI:null,value:typeof value==="string"?value:""};apply(push,records,[record]);}
   else record.value=typeof value==="string"?value:"";
  }else if(index!==-1)apply(splice,records,[index,1]);
  project(state);
 }
 return {names:names,set:set,remove:removeFirst,reflect:reflect};
})(Object.create,Object.defineProperty,Reflect.deleteProperty,Object.keys,Array.prototype.push,Array.prototype.splice,Reflect.apply);'
}
