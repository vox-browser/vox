module browserjs

import dom
import html
import time

fn borrowed_crypto_fixture() !(&Runtime, &CryptoHost, &dom.Document) {
	url := dom.URL{value:'https://borrowed-crypto.test/'}
	mut document := dom.Document.create(url)
	document.set_origin(url.origin())
	_ := html.WindowModel.create_top_level(document,none,'crypto')!
	mut runtime := Runtime.create()
	mut host := CryptoHost.create(document)!
	host.install(mut runtime)!
	return runtime,host,document
}

fn test_borrowed_subtle_crypto_methods_use_the_receiver_promise_and_result_realm() {
	mut foreign,_,mut foreign_document := borrowed_crypto_fixture()!
	mut runtime,host,mut document := borrowed_crypto_fixture()!
	defer {foreign.close();runtime.close();foreign_document.finalize();document.finalize()}
	prototype := foreign.evaluate_host_value('SubtleCrypto.prototype')!
	runtime.define_value_host_function('__foreignSubtle',fn [prototype] (_ voidptr,_ []voidptr) !voidptr {return prototype})!
	runtime.evaluate_host(r'
 globalThis.borrowedCryptoDone=false;globalThis.borrowedCryptoFailure=null;
 (async()=>{
  const methods=__foreignSubtle();
  for(const name of ["encrypt","decrypt","sign","verify","digest","generateKey","deriveKey","deriveBits","importKey","exportKey","wrapKey","unwrapKey"]){
   const rejected=methods[name].call(crypto.subtle);
   if(!(rejected instanceof Promise))throw new Error(name+" promise realm");
   let error;try{await rejected}catch(reason){error=reason}
   if(!(error instanceof TypeError))throw new Error(name+" rejection realm");
  }
  const promise=methods.digest.call(crypto.subtle,"SHA-256",new Uint8Array([97,98,99]));
  if(!(promise instanceof Promise))throw new Error("digest promise realm");
  const result=await promise;
  if(!(result instanceof ArrayBuffer)||result.byteLength!==32)throw new Error("digest result realm");
  borrowedCryptoDone=true;
 })().catch(error=>borrowedCryptoFailure=String(error));
 ')!
	deadline := time.sys_mono_now()+5*time.second
	mut loop := host.settings.responsible_event_loop()
	loop.spin_until(fn [runtime,deadline] () bool {return runtime.evaluate_host('borrowedCryptoDone||borrowedCryptoFailure!==null') or {'false'} == 'true' || time.sys_mono_now()>=deadline})
	assert runtime.evaluate_host('borrowedCryptoFailure')! == 'null'
	assert runtime.evaluate_host('borrowedCryptoDone')! == 'true'
}
