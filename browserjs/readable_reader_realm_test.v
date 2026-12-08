module browserjs

import dom
import html

fn borrowed_reader_fixture() !(&Runtime,&dom.Document) {
	url := dom.URL{value:'https://borrowed-reader.test/'}
	mut document := dom.Document.create(url)
	document.set_origin(url.origin())
	_ := html.WindowModel.create_top_level(document,none,'reader')!
	mut runtime := Runtime.create()
	mut host := ReadableStreamHost.create(document)!
	host.install(mut runtime)!
	return runtime,document
}

fn test_borrowed_reader_read_uses_its_receiver_for_queued_chunks_and_done_results() {
	mut foreign,mut foreign_document := borrowed_reader_fixture()!
	mut runtime,mut document := borrowed_reader_fixture()!
	defer {foreign.close();runtime.close();foreign_document.finalize();document.finalize()}
	read := foreign.evaluate_host_value('ReadableStreamDefaultReader.prototype.read')!
	runtime.define_value_host_function('__foreignRead',fn [read] (_ voidptr,_ []voidptr) !voidptr {return read})!
	runtime.evaluate_host(r'
 globalThis.borrowedReadDone=false;globalThis.borrowedReadFailure=null;
 (async()=>{
  const token={},reader=new ReadableStream({start(c){c.enqueue(token);c.close()}}).getReader();
  const promise=__foreignRead().call(reader);
  if(!(promise instanceof Promise))throw new Error("read promise realm");
  const result=await promise;
  if(Object.getPrototypeOf(result)!==Object.prototype||result.value!==token||result.done)throw new Error("queued result realm");
  const done=await __foreignRead().call(reader);
  if(Object.getPrototypeOf(done)!==Object.prototype||!done.done)throw new Error("closed result realm");
  borrowedReadDone=true;
 })().catch(error=>borrowedReadFailure=String(error));
 ')!
	assert runtime.evaluate_host('borrowedReadFailure')! == 'null'
	assert runtime.evaluate_host('borrowedReadDone')! == 'true'
}
