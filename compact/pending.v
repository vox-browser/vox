module main

import os

const collect_empty_edits = os.getenv('VOX_COLLECT_EMPTY_EDITS') == '1'
const trace_empty_edits = os.getenv('VOX_TRACE_EMPTY_EDITS') == '1'
const retain_edit_closures = os.getenv('VOX_RETAIN_EDIT_CLOSURES') == '1'
const edit_flag_diagnostics = os.getenv('VOX_EDIT_FLAG_DIAGNOSTICS') == '1'

// Native reads must replay every pending edit, but an unchanged indexed
// collection read should not enumerate every facade in the document.
fn compact_pending_elements_bootstrap() string {
	return compact_element_content_cache_bootstrap() +
		'const __collectEmptyEdits=${collect_empty_edits},__traceEmptyEdits=${trace_empty_edits};' + r'
let __emptyEditReads=0;
const __dirtyElementStates=new Set();
const __pendingKeys=Object.keys,__pendingAssign=Object.assign,__pendingStringify=JSON.stringify;
const __pendingSetAdd=Set.prototype.add,__pendingSetDelete=Set.prototype.delete,__pendingSetValues=Set.prototype.values,__pendingSetNext=Object.getPrototypeOf(new Set().values()).next;
const __pendingApply=Reflect.apply,__pendingSetSize=Object.getOwnPropertyDescriptor(Set.prototype,"size").get;
function __compactHasPendingDOMState(){
 return __state.operations.length!==0||__pendingApply(__pendingSetSize,__dirtyElementStates,[])!==0||!!__state.bodyHTMLDirty||!!__state.bodyTextDirty;
}
// Whether a native write must replay the facade first: pending edits, or
// canvases, whose state every replay carries.
function __compactNeedsNativeReplay(){
 return __compactHasPendingDOMState()||__pendingKeys(__canvases).length!==0;
}
' + compact_edit_tracking_bootstrap() + r'
for(const state of Object.values(__state.elements))__trackElementEdits(state);
__state.elements=new Proxy(__state.elements,{set(target,key,state){return Reflect.set(target,key,__trackElementEdits(state));}});
function __pendingElementStates(includeCanvases){
 const pending=Object.create(null);
 for(let iterator=__pendingApply(__pendingSetValues,__dirtyElementStates,[]),entry;!(entry=__pendingApply(__pendingSetNext,iterator,[])).done;){
  const state=entry.value;
  if(state.attributesDirty||state.textContentDirty||state.innerHTMLDirty||state.checkedDirty||state.indeterminateDirty){__compactRefreshContent(state);pending[state.bridgeKey]=state;}
  else __pendingApply(__pendingSetDelete,__dirtyElementStates,[state]);
 }
 if(includeCanvases)for(const key of Object.keys(__canvases)){
  const state=__canvases[key].state;
  if(state.canvasNative&&__state.elements[state.bridgeKey]===state){__compactRefreshContent(state);pending[state.bridgeKey]=state;}
 }
 return pending;
}
// One handoff owns the pending journal for queries, native host calls and task
// completion. Drain it before entering native code: reentrant callbacks then
// write into a new batch, which an outer completion must never clear.
function __compactTakePendingDOMState(includeCanvases,includeLogs,force){
 // A clean query needs no journal. Canvas state can be pending without
 // a dirty element, and forced task snapshots also carry non-DOM output.
 if(!__collectEmptyEdits&&!force&&!includeCanvases&&!__compactHasPendingDOMState()){
  if(__traceEmptyEdits&&++__emptyEditReads%500===0)__state.logs.push("Vox clean DOM reads "+__emptyEditReads);
  return null;
 }
 if(includeCanvases)for(const key of __pendingKeys(__canvases)){
  const canvas=__canvases[key];
  if(canvas.context&&canvas.kind==="2d")canvas.state.canvasNative=true;
 }
 const pending=__pendingElementStates(includeCanvases);
 if(!force&&!__state.operations.length&&!__pendingKeys(pending).length&&!__state.bodyHTMLDirty&&!__state.bodyTextDirty)return null;
 const snapshot=__pendingAssign({},__state,{elements:pending,logs:includeLogs?__state.logs:[]});
 // Decoded video data is an input to the facade, never a DOM mutation.
 delete snapshot.videoSources;
 const encoded=__pendingStringify(snapshot);
 __state.operations=[];__state.bodyHTMLDirty=false;__state.bodyTextDirty=false;
 for(const key of __pendingKeys(pending)){
  const state=pending[key];
  state.innerHTMLDirty=false;state.textContentDirty=false;state.attributesDirty=false;state.checkedDirty=false;state.indeterminateDirty=false;
  __pendingApply(__pendingSetDelete,__dirtyElementStates,[state]);
 }
 if(includeLogs)__state.logs=[];
 return encoded;
}
function __compactFlushDOMMutations(){
 return __queryElements("","flushDOM","",true);
}
function __compactTakeTaskOutput(){
 const output=__pendingStringify({logs:__state.logs,navigate:__state.navigate||""});
 // The shell consumes a script navigation once. Reporting it again from every
 // later task restarted the pending load on each timer tick, so it never finished.
 __state.logs=[];__state.navigate="";
 return output;
}'
}

fn compact_edit_tracking_bootstrap() string {
	if retain_edit_closures {
		return r'
const __trackedElementStates=new WeakSet();
function __trackElementEdits(state){
 if(__trackedElementStates.has(state))return state;
 __trackedElementStates.add(state);
 __compactRegisterContent(state);
 for(const name of ["attributesDirty","textContentDirty","innerHTMLDirty","checkedDirty","indeterminateDirty"]){
  let value=state[name];
  if(value)__pendingApply(__pendingSetAdd,__dirtyElementStates,[state]);
  Object.defineProperty(state,name,{get(){return value;},set(next){value=next;if(next)__pendingApply(__pendingSetAdd,__dirtyElementStates,[state]);},enumerable:true,configurable:true});
 }
 return state;
}
'
	}
	// A null entry marks a clean state. Only allocate its flag values on
	// the first write, including explicit false values kept in snapshots.
	return 'const __traceEditFlags=${edit_flag_diagnostics};' + r'
const __editFlags=new WeakMap(),__editDescriptors=Object.create(null);
const __editGet=WeakMap.prototype.get.bind(__editFlags),__editSet=WeakMap.prototype.set.bind(__editFlags);
const __editDefine=Object.defineProperties,__editCreate=Object.create;
const __editNames=["attributesDirty","textContentDirty","innerHTMLDirty","checkedDirty","indeterminateDirty"];
let __editTracked=0,__editAllocated=0;
for(const name of __editNames){
 __editDescriptors[name]={
  get(){const flags=__editGet(this);return flags?flags[name]:undefined;},
  set(next){
   let flags=__editGet(this);
   if(flags===undefined)throw new TypeError("Invalid edit state");
   if(flags===null){flags=__editCreate(null);__editSet(this,flags);if(__traceEditFlags)++__editAllocated;}
   flags[name]=next;
   if(next)__pendingApply(__pendingSetAdd,__dirtyElementStates,[this]);
  },enumerable:true,configurable:true
 };
}
function __trackElementEdits(state){
 if(__editGet(state)!==undefined)return state;
 __compactRegisterContent(state);
 let flags=null;
 for(const name of __editNames){
  const value=state[name];
  if(value===undefined)continue;
  if(!flags)flags=__editCreate(null);
  flags[name]=value;
  if(value)__pendingApply(__pendingSetAdd,__dirtyElementStates,[state]);
 }
 __editSet(state,flags);
 __editDefine(state,__editDescriptors);
 if(__traceEditFlags){
  if(flags)++__editAllocated;
  if(++__editTracked%500===0)__state.logs.push("Vox edit flags: "+__editTracked+" states, "+__editAllocated+" allocated");
 }
 return state;
}
'
}
