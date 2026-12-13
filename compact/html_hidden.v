module main

fn compact_html_hidden_bootstrap() string {
	return r'
function __compactHiddenState(receiver){
 const state=__compactCommonElementGet(receiver);
 if(!state||state.namespaceURI!=="http://www.w3.org/1999/xhtml")throw new TypeError("Illegal HTMLElement receiver");
 return state;
}
const __compactHidden={
 get hidden(){
  const value=__compactNativeAttributes.read(__compactHiddenState(this),"hidden",true);
  return value!==null&&value.toLowerCase()==="until-found"?"until-found":value!==null;
 },
 set hidden(value){
  const state=__compactHiddenState(this);
  if(value!=null&&typeof value!=="boolean"&&typeof value!=="number")value=__compactNativeAttributes.string(value);
  if(!value){__compactNativeAttributes.remove(state,"hidden",true);return;}
  const attribute=typeof value==="string"&&value.toLowerCase()==="until-found"?"until-found":"";
  __compactNativeAttributes.write(state,"hidden",attribute,true);
 }
};
Object.defineProperty(HTMLElement.prototype,"hidden",Object.getOwnPropertyDescriptor(__compactHidden,"hidden"));
'
}
