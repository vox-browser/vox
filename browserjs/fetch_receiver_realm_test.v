module browserjs

import dom
import fetch
import html
import time

fn receiver_fetch_fixture(status u16) !(&Runtime, &FetchHost, &dom.Document) {
	url := dom.URL{value:'https://receiver-realm.test/'}
	mut document := dom.Document.create(url)
	document.set_origin(url.origin())
	_ := html.WindowModel.create_top_level(document,none,'receiver')!
	mut runtime := Runtime.create()
	mut readable := ReadableStreamHost.create(document)!
	readable.install(mut runtime)!
	mut blobs := BlobHost.create(document)!
	blobs.install(mut runtime)!
	blobs.install_constructor()!
	mut forms := FormDataHost.create(document)!
	forms.install(mut runtime)!
	mut abort := AbortSignalHost.create(document)!
	abort.install(mut runtime)!
	mut host := FetchHost.create(document,&fetch.FetchHost{perform:fn [status] (request &fetch.Request) !&fetch.Response {
		mut response := fetch.Response.create()
		response.status = status
		response.url_list = request.url_list.clone()
		response.set_body_bytes('ok'.bytes())
		return response
	}})!
	host.install(mut runtime)!
	return runtime,host,document
}

fn test_fetch_body_clone_and_global_methods_use_the_receiver_realm() {
	mut method_runtime, _, mut method_document := receiver_fetch_fixture(201)!
	mut runtime, host, mut document := receiver_fetch_fixture(202)!
	defer { method_runtime.close(); runtime.close(); method_document.finalize(); document.finalize() }
	methods := method_runtime.evaluate_host_value('[Response.prototype,Request.prototype,fetch]')!
	runtime.define_value_host_function('__borrowedFetchMethods',fn [methods] (_ voidptr,_ []voidptr) !voidptr {return methods})!
	runtime.evaluate_host(r'
 globalThis.receiverRealmDone=false;globalThis.receiverRealmFailure=null;
 (async()=>{
  const [responseMethods,requestMethods,otherFetch]=__borrowedFetchMethods();
  for(const name of ["text","json","arrayBuffer","bytes","blob","formData"]){
   const form=name==="formData",body=form?"answer=42":"{\"answer\":42}";
   const response=new Response(body,{headers:{"Content-Type":form?"application/x-www-form-urlencoded":"application/json"}});
   const promise=responseMethods[name].call(response);
   if(!(promise instanceof Promise))throw new Error(name+" promise realm");
   const result=await promise;
   if(name==="json"&&Object.getPrototypeOf(result)!==Object.prototype)throw new Error("JSON realm");
   if(name==="arrayBuffer"&&!(result instanceof ArrayBuffer))throw new Error("ArrayBuffer realm");
   if(name==="bytes"&&!(result instanceof Uint8Array))throw new Error("bytes realm");
   if(name==="blob"&&!(result instanceof Blob))throw new Error("Blob realm");
   if(form&&(!(result instanceof FormData)||result.get("answer")!=="42"))throw new Error("FormData realm");
  }
  if(!(responseMethods.clone.call(new Response("body")) instanceof Response))throw new Error("Response clone realm");
  if(!(requestMethods.clone.call(new Request("https://receiver-realm.test/")) instanceof Request))throw new Error("Request clone realm");
  const requestPromise=requestMethods.arrayBuffer.call(new Request("https://receiver-realm.test/",{method:"POST",body:"body"}));
  if(!(requestPromise instanceof Promise)||!((await requestPromise) instanceof ArrayBuffer))throw new Error("Request body realm");
  const promise=otherFetch.call(globalThis,"/resource");
  if(!(promise instanceof Promise))throw new Error("fetch promise realm");
  const response=await promise;
  if(!(response instanceof Response)||response.status!==202)throw new Error("fetch owner transport");
  receiverRealmDone=true;
 })().catch(error=>receiverRealmFailure=String(error));
 ')!
	deadline := time.sys_mono_now()+5*time.second
	mut loop := host.settings.responsible_event_loop()
	loop.spin_until(fn [runtime,deadline] () bool {
		return runtime.evaluate_host('receiverRealmDone||receiverRealmFailure!==null') or {'false'} == 'true' || time.sys_mono_now()>=deadline
	})
	assert runtime.evaluate_host('receiverRealmFailure')! == 'null'
	assert runtime.evaluate_host('receiverRealmDone')! == 'true'
}
