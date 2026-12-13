// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import dom
import fetch
import html
import http
import json2
import layout
import libjs
import os
import rand
import streams

@[heap]
struct FetchObservations {
mut:
	urls []string
	methods []string
	bodies []string
	errors []string
	streaming_response_body ?&fetch.Body
}

fn native_fetch_fixture() !(&Host, &libjs.VM, &dom.Document, &FetchObservations) {
	address := dom.URL{value: 'https://native-fetch.test/base/page'}
	mut document := html.parse_navigation_document('<body></body>', address, address.origin(), none)!
	document.set_browsing_context(&dom.BrowsingContext{active_document_: document})
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	seen := &FetchObservations{}
	mut host := Host.create(vm, vm.realm(), document, Hooks{exception: fn [seen] (message string) {
		mut record := unsafe { &FetchObservations(seen) }; record.errors << message
	}})!
	settings := unsafe { &html.EnvironmentSettingsObject(document.relevant_settings_object()) }
	host.install_fetch(fetch.RequestClient(settings), &fetch.FetchHost{perform: fn [seen] (request &fetch.Request) !&fetch.Response {
		mut record := unsafe { &FetchObservations(seen) }
		record.urls << request.current_url().serialize()
		record.methods << request.method
		record.bodies << if body := request.body.body_object { body.bytes().bytestr() } else { request.body.bytes.bytestr() }
		if request.current_url().serialize().contains('/fail') { return error('offline network failure') }
		mut response := fetch.Response.create()
		response.url_list = request.url_list.clone()
		response.header_list.append(http.Header{name: 'Content-Type', value: 'application/json'})
		if body := record.streaming_response_body {
			response.body = body
		} else if request.current_url().serialize().ends_with('/trace-body-bad-json') {
			response.set_body_bytes('{'.bytes())
		} else {
			response.set_body_bytes('{"answer":42}'.bytes())
		}
		return response
	}})!
	return host, vm, document, seen
}

fn native_fetch_eval(mut vm libjs.VM, source string) !libjs.Value {
	mut script := libjs.Script.parse(source, vm.realm(), 'native-fetch.js', unsafe { nil })!
	return vm.run_with_limits(mut script, libjs.ExecutionLimits{max_instructions: 100000}) or { return error(exception_message(err)) }
}

fn native_fetch_drain(mut vm libjs.VM) {
	mut queue := html.main_thread_event_loop().task_queue()
	for _ in 0 .. 256 {
		task := queue.take_first_runnable() or { vm.run_queued_promise_jobs(); return }
		task.execute()
	}
	assert false, 'Native Fetch tasks did not settle'
}

fn test_native_fetch_uses_owning_client_transport_headers_and_json_promises() {
	mut host, mut vm, mut document, seen := native_fetch_fixture()!
	defer { host.close(); document.finalize() }
	native_fetch_eval(mut vm, 'var answer=0,status=0,identity=false;fetch("./data").then(function(r){status=r.status;identity=r instanceof Response&&r.headers===r.headers&&r.headers instanceof Headers;return r.json()}).then(function(value){answer=value.answer})')!
	native_fetch_drain(mut vm)
	assert seen.urls == ['https://native-fetch.test/base/data'] && seen.methods == ['GET']
	assert native_fetch_eval(mut vm, 'answer===42&&status===200&&identity')!.as_bool()
	assert seen.errors.len == 0 && vm.take_promise_job_errors().len == 0 && host.fetch_operations.len == 0
}

fn test_native_request_and_response_constructors_clone_and_consume_actual_bodies() {
	mut host, mut vm, mut document, seen := native_fetch_fixture()!
	defer { host.close(); document.finalize() }
	assert native_fetch_eval(mut vm, 'var r=new Request("./post",{method:"post",headers:{"X-Test":"42"},body:"hello"});r.method==="POST"&&r.url==="https://native-fetch.test/base/post"&&r.headers.get("x-test")==="42"&&r.headers===r.headers&&!r.bodyUsed')!.as_bool()
	native_fetch_eval(mut vm, 'var text="",copy=r.clone();copy.text().then(function(v){text=v});fetch(r)')!
	native_fetch_drain(mut vm)
	assert seen.methods == ['POST'] && seen.bodies == ['hello']
	assert native_fetch_eval(mut vm, 'text==="hello"&&copy.bodyUsed')!.as_bool()
	native_fetch_eval(mut vm, 'var decoded="",s=new Response("hello\\ud800",{status:201,headers:{"x-answer":"42"}}),t=s.clone();s.text().then(function(v){decoded=v});var consumed=false;s.text().catch(function(e){consumed=e instanceof TypeError})')!
	assert native_fetch_eval(mut vm, 's.status===201&&s.ok&&s.headers.get("x-answer")==="42"&&decoded==="hello\\ufffd"&&s.bodyUsed&&!t.bodyUsed&&consumed')!.as_bool()
	assert seen.errors.len == 0
}

fn test_native_fetch_conversion_and_network_failures_reject_with_original_values() {
	mut host, mut vm, mut document, seen := native_fetch_fixture()!
	defer { host.close(); document.finalize() }
	native_fetch_eval(mut vm, 'var token={},original=false,network=false,missing=false,bad={toString:function(){throw token}};fetch(bad).catch(function(e){original=e===token});fetch().catch(function(e){missing=e instanceof TypeError});fetch("/fail").catch(function(e){network=e instanceof TypeError})')!
	native_fetch_drain(mut vm)
	assert native_fetch_eval(mut vm, 'original&&network&&missing')!.as_bool()
	assert seen.errors.len == 0
}

struct FetchTraceTestRecord {
	id          u64
	event       string
	url         string
	status      u16
	body_method string
	promise_id  u32
	parent_promise_id u32
	link_kind   string
	job_id      u64
	rejected    bool
	reason_kind string
	error_site  ?FetchTraceScriptLocation
}

struct FetchTraceScriptLocation {
	script string
	line int
	column int
}

fn fetch_trace_records_by_target() !map[string][]FetchTraceTestRecord {
	mut records := []FetchTraceTestRecord{}
	mut urls := map[u64]string{}
	mut promises := map[u32]u64{}
	for line in os.read_lines(document_fetch_trace_path)! {
		record := json2.decode[FetchTraceTestRecord](line)!
		if record.event == 'target' { urls[record.id] = record.url }
		if record.event == 'body_called' && record.promise_id != 0 { promises[record.promise_id] = record.id }
		if record.event == 'promise_link' {
			if id := promises[record.parent_promise_id] { promises[record.promise_id] = id }
		}
		records << record
	}
	mut records_by_target := map[string][]FetchTraceTestRecord{}
	for record in records {
		id := if record.id == 0 { promises[record.promise_id] } else { record.id }
		if target := urls[id] { records_by_target[target] << record }
	}
	return records_by_target
}

fn test_native_fetch_trace_preserves_conversion_and_distinguishes_rejection_from_dispatch() {
	mut host, mut vm, mut document, seen := native_fetch_fixture()!
	defer { host.close(); document.finalize() }
	native_fetch_eval(mut vm, '
		var count=0, rejected=0;
		var input={toString(){count++;return "./trace-conversion?private=value#fragment"}};
		fetch(input,{get body(){throw 17}}).catch(e=>{if(e===17)rejected++});
		var controller=new AbortController();controller.abort(23);
		fetch("./trace-abort",{signal:controller.signal}).catch(e=>{if(e===23)rejected++});
		fetch(new Request("./trace-ok",{method:"POST"}));
		fetch("./trace/fail").catch(e=>{if(e instanceof TypeError)rejected++});
		fetch("./trace-base",{get method(){
			var base=document.createElement("base");base.href="/changed/";document.head.appendChild(base);
			return "GET";
		}});
	')!
	native_fetch_drain(mut vm)
	assert native_fetch_eval(mut vm, 'count===1&&rejected===3')!.as_bool()
	assert seen.urls == ['https://native-fetch.test/base/trace-ok', 'https://native-fetch.test/base/trace/fail',
		'https://native-fetch.test/changed/trace-base']
	if document_fetch_trace_path == '' { return }
	records := fetch_trace_records_by_target()!
	base := 'https://native-fetch.test/base/'
	assert records[base + 'trace-conversion'].map(it.event) == ['called', 'target', 'request_rejected']
	assert records[base + 'trace-abort'].map(it.event) == ['called', 'target', 'aborted']
	ok := records[base + 'trace-ok']
	assert ok.map(it.event) == ['called', 'target', 'dispatched', 'response']
	assert ok.last().status == 200
	assert records[base + 'trace/fail'].map(it.event) == ['called', 'target', 'dispatched', 'network_error']
	assert records['https://native-fetch.test/changed/trace-base'].map(it.event) == ['called', 'target', 'dispatched', 'response']
}

fn test_native_fetch_trace_reports_body_conversion_and_rejections_after_headers() {
	mut host, mut vm, mut document, mut seen := native_fetch_fixture()!
	defer { host.close(); document.finalize() }
	native_fetch_eval(mut vm, '
		var received=0, thrown=false, unusable=false, invalid=false, failed=false;
		fetch("./trace-body-ok").then(async response=>{
			var copy=response.clone();
			var json=copy.json();
			json.then(()=>{throw 19}).catch(e=>{thrown=e===19});
			received=(await json).answer;
			await copy.json().catch(e=>{unusable=e instanceof TypeError});
		});
		fetch("./trace-body-bad-json").then(response=>response.json()).catch(e=>{invalid=e instanceof SyntaxError});
	')!
	native_fetch_drain(mut vm)
	assert native_fetch_eval(mut vm, 'received===42&&thrown&&unusable&&invalid')!.as_bool()
	mut streamed := fetch.Body.streaming()
	seen.streaming_response_body = streamed
	native_fetch_eval(mut vm, 'fetch("./trace-body-stream").then(response=>response.json()).catch(()=>{failed=true});')!
	native_fetch_drain(mut vm)
	assert !native_fetch_eval(mut vm, 'failed')!.as_bool()
	mut stream := streamed.stream()
	stream.error('TypeError: fixture read error')
	native_fetch_drain(mut vm)
	assert native_fetch_eval(mut vm, 'failed')!.as_bool()
	if document_fetch_trace_path == '' { return }
	records := fetch_trace_records_by_target()!
	base := 'https://native-fetch.test/base/trace-body-'
	for suffix, expected in {
		'ok': ['body_called', 'body_converted', 'body_called', 'body_unusable']
		'bad-json': ['body_called', 'body_conversion_error']
		'stream': ['body_called', 'body_stream_error']
	} {
		events := records[base + suffix].filter(it.body_method != '')
		assert events.map(it.event) == expected
		assert events.all(it.body_method == 'json')
		assert events.all(it.url == '')
	}
	ok := records[base + 'ok']
	converted := ok.filter(it.event == 'body_converted')[0]
	unusable := ok.filter(it.event == 'body_unusable')[0]
	assert converted.promise_id != 0 && unusable.promise_id != converted.promise_id
	assert ok.filter(it.promise_id == converted.promise_id && it.event.starts_with('reaction_')).map(it.event) == [
		'reaction_enqueued', 'reaction_enqueued', 'reaction_started', 'reaction_threw', 'reaction_started', 'reaction_returned',
	]
	unusable_jobs := ok.filter(it.promise_id == unusable.promise_id && it.event.starts_with('reaction_'))
	assert unusable_jobs.map(it.event) == ['reaction_enqueued', 'reaction_started', 'reaction_returned']
	assert unusable_jobs.all(it.rejected)
	for suffix in ['bad-json', 'stream'] {
		source := records[base + suffix].filter(it.event == 'body_called')[0]
		jobs := records[base + suffix].filter(it.promise_id == source.promise_id && it.event.starts_with('reaction_'))
		assert jobs.map(it.event) == ['reaction_enqueued', 'reaction_started', 'reaction_returned']
		assert jobs.all(it.rejected && it.job_id == jobs[0].job_id)
	}
}

fn test_native_fetch_trace_links_then_adoption_and_async_results() {
	mut host, mut vm, mut document, seen := native_fetch_fixture()!
	defer { host.close(); document.finalize() }
	native_fetch_eval(mut vm, '
		var output=0;
		fetch("./trace-lineage").then(async response=>{
			var answer=await response.json().then(value=>value.answer+1);
			await Promise.resolve();
			return answer;
		}).then(value=>{output=value});
	')!
	native_fetch_drain(mut vm)
	assert native_fetch_eval(mut vm, 'output===43')!.as_bool()
	assert seen.errors.len == 0
	if document_fetch_trace_path == '' { return }
	records := fetch_trace_records_by_target()!['https://native-fetch.test/base/trace-lineage']
	body := records.filter(it.event == 'body_called')[0]
	links := records.filter(it.event == 'promise_link')
	then_result := links.filter(it.link_kind == 'then_result' && it.parent_promise_id == body.promise_id)
	assert then_result.len == 1
	async_result := links.filter(it.link_kind == 'async_result' && it.parent_promise_id == then_result[0].promise_id)
	assert async_result.len == 1
	id := async_result[0].promise_id
	assert records.filter(it.promise_id == id && it.event.starts_with('async_')).map(it.event) == [
		'async_suspended', 'async_resumed', 'async_suspended', 'async_resumed',
	]
	assert records.filter(it.promise_id == id && it.event == 'promise_settled').len == 1
	adoption := links.filter(it.link_kind == 'adoption_target' && it.parent_promise_id == id)
	assert adoption.len == 1
	assert records.filter(it.promise_id == adoption[0].promise_id && it.event == 'reaction_returned').len == 1
}

fn test_native_fetch_trace_classifies_rejections_without_reading_author_properties() {
	mut host, mut vm, mut document, seen := native_fetch_fixture()!
	defer { host.close(); document.finalize() }
	mut script := libjs.Script.parse('
		var getters=0, observed=0;
		var nativeError=new TypeError("trace-secret-message");
		for(var key of ["name","message","stack"]){
			Object.defineProperty(nativeError,key,{get(){getters++;return "trace-secret-getter"}});
		}
		function rejectAfterBody(path,reason){
			return fetch(path).then(response=>response.json().then(()=>{throw reason})).catch(error=>{
				if(error===reason)observed++;
			});
		}
		rejectAfterBody("./trace-native-rejection",nativeError);
		rejectAfterBody("./trace-primitive-rejection","trace-secret-value");
		rejectAfterBody("./trace-abort-rejection",new DOMException("trace-secret-abort","AbortError"));
		rejectAfterBody("./trace-host-rejection",new DOMException("trace-secret-host","trace-secret-name"));
	', vm.realm(), 'https://native-fetch.test/assets/rejection-trace.js?trace-secret-query#trace-secret-fragment', unsafe { nil })!
	vm.run_with_limits(mut script, libjs.ExecutionLimits{max_instructions: 100000})!
	native_fetch_drain(mut vm)
	assert native_fetch_eval(mut vm, 'getters===0&&observed===4')!.as_bool()
	assert seen.errors.len == 0
	if document_fetch_trace_path == '' { return }
	receipt := os.read_file(document_fetch_trace_path)!
	assert !receipt.contains('trace-secret-')
	records := fetch_trace_records_by_target()!
	base := 'https://native-fetch.test/base/trace-'
	for suffix, kind in {
		'native-rejection': 'TypeError'
		'primitive-rejection': 'string'
		'abort-rejection': 'AbortError'
		'host-rejection': 'DOMException'
	} {
		events := records[base + suffix].filter(it.event == 'promise_rejection')
		assert events.len > 0
		assert events.all(it.reason_kind == kind)
		if kind == 'string' {
			assert events[0].error_site == none
		} else {
			site := events[0].error_site or { panic('missing rejection error site') }
			assert site.script == 'rejection-trace.js'
			assert site.line > 0
		}
	}
}

fn test_native_response_json_captures_intrinsic_parser_and_reports_syntax_failures() {
	mut host, mut vm, mut document, seen := native_fetch_fixture()!
	defer { host.close(); document.finalize() }
	native_fetch_eval(mut vm, 'var saved=JSON.parse,answer=0,syntax=false;JSON.parse=function(){throw 7};new Response("{\\"answer\\":42}").json().then(function(v){answer=v.answer});new Response("bad").json().catch(function(e){syntax=e instanceof SyntaxError});JSON.parse=saved')!
	assert native_fetch_eval(mut vm, 'answer===42&&syntax')!.as_bool()
	assert seen.errors.len == 0
}

fn test_native_response_reads_pending_stream_until_close_and_stops_callbacks_after_host_close() {
	mut host, mut vm, mut document, seen := native_fetch_fixture()!
	defer { host.close(); document.finalize() }
	mut body := fetch.Body.streaming()
	mut native := fetch.Response.create()
	native.body = body
	mut global := vm.global_object()
	global.define_direct_property(libjs.PropertyName.from_str('response'), host.wrap_response(fetch.ResponseObject.from_response(native, .immutable), none), libjs.attribute_configurable)
	native_fetch_eval(mut vm, 'var text="";response.text().then(function(v){text=v})')!
	mut stream := body.stream()
	stream.enqueue(streams.bytes_value('hello'.bytes()))!
	assert native_fetch_eval(mut vm, 'text===""&&response.bodyUsed')!.as_bool()
	stream.close()
	assert native_fetch_eval(mut vm, 'text==="hello"')!.as_bool()
	assert seen.errors.len == 0
	mut pending := fetch.Body.streaming()
	mut second := fetch.Response.create()
	second.body = pending
	global.define_direct_property(libjs.PropertyName.from_str('second'), host.wrap_response(fetch.ResponseObject.from_response(second, .immutable), none), libjs.attribute_configurable)
	native_fetch_eval(mut vm, 'second.text().then(function(){text="late"})')!
	host.close()
	mut pending_stream := pending.stream()
	pending_stream.close()
	assert vm.global_object().get(mut vm, libjs.PropertyName.from_str('text'))!.as_string().str() == 'hello'
}

fn test_native_fetch_buffer_bodies_copy_input_and_arraybuffer_results_use_native_storage() {
	mut host, mut vm, mut document, seen := native_fetch_fixture()!
	defer { host.close(); document.finalize() }
	native_fetch_eval(mut vm, 'var b=new ArrayBuffer(2),view=new DataView(b);view.setUint8(0,65);view.setUint8(1,66);var r=new Request("./buffer",{method:"POST",body:b}),text="",byte=0;view.setUint8(0,67);r.text().then(function(v){text=v});new Response("AB").arrayBuffer().then(function(v){byte=new DataView(v).getUint8(1)})')!
	assert native_fetch_eval(mut vm, 'text==="AB"&&byte===66&&r.bodyUsed')!.as_bool()
	assert seen.errors.len == 0
}

fn test_native_fetch_dictionary_order_status_validation_and_body_receiver_errors() {
	mut host, mut vm, mut document, seen := native_fetch_fixture()!
	defer { host.close(); document.finalize() }
	assert native_fetch_eval(mut vm, 'var order="",caught=false;try{new Request("./x",{get body(){order+="b";return null},get cache(){order+="c";return "invalid"},get credentials(){order+="bad";return "include"}})}catch(e){caught=e instanceof TypeError};caught&&order==="bc"')!.as_bool()
	assert native_fetch_eval(mut vm, 'var range=false,body=false;try{new Response("x",{status:199})}catch(e){range=e instanceof RangeError};try{new Response("x",{status:204})}catch(e){body=e instanceof TypeError};range&&body&&new Response(null,{status:204}).ok')!.as_bool()
	native_fetch_eval(mut vm, 'var rejected=false;Response.prototype.text.call({}).catch(function(e){rejected=e instanceof TypeError})')!
	assert native_fetch_eval(mut vm, 'rejected')!.as_bool()
	assert seen.errors.len == 0
}

fn test_native_fetch_callbacks_reuse_compiled_entries_in_a_fresh_vm_without_compiler() {
	directory := os.join_path(os.temp_dir(), 'vox-native-fetch-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	for visit in 0 .. 2 {
		mut host, mut vm, mut document, seen := native_fetch_fixture()!
		vm.enable_native_code_cache(directory, if visit == 0 { '/usr/bin/clang' } else { '/usr/bin/false' })!
		vm.diagnose_native_code(true)!
		native_fetch_eval(mut vm, 'var answer=0;fetch("./data").then(function(r){return r.json()}).then(function(v){answer=v.answer})')!
		native_fetch_drain(mut vm)
		assert vm.global_object().get(mut vm, libjs.PropertyName.from_str('answer'))!.as_double() == 42
		assert seen.errors.len == 0 && vm.take_promise_job_errors().len == 0
		activity := vm.diagnose_native_code(false)!
		stats := vm.flush_native_code_cache()!
		if visit == 1 { assert stats.cache_hits == 3 && stats.compiler_invocations == 0 && activity.entries >= 3 }
		vm.close_native_code()!
		host.close()
		document.finalize()
	}
}

fn test_native_fetch_stream_callbacks_measure_updated_inline_layout() {
	directory := os.join_path(os.temp_dir(), 'vox-native-fetch-geometry-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut cold_geometry := ''
	for lookup_only in [false, true] {
		mut host, mut vm, mut document, mut seen := native_fetch_fixture()!
		defer {
			vm.close_native_code() or {}
			host.close()
			document.destroy_a_document_and_its_descendants()
			document.finalize()
			document.release_native_storage()
		}
		document.enable_native_storage()
		layout.enable_native_paint_tree_storage(document)
		mut navigable := &dom.Navigable{active_document_: document, is_top_level_traversable_: true}
		navigable.traversable_navigable_ = navigable
		document.set_cached_navigable(navigable)
		mut page_body := document.body()?
		page_body.set_inner_html('<p style="width:120px;font:16px/20px monospace"><span id="reply">Start</span></p>')!
		_ = layout.run_document_layout(document, 320, 240)?

		body := fetch.Body.streaming()
		seen.streaming_response_body = body
		// Keep the transport-side stream before Fetch installs the response
		// handover transform. Closing that source also runs Fetch's EOF hook.
		mut receiver := fetch.FetchedDataReceiver.create_for_stream(body.stream())
		receiver.set_body(body)
		vm.enable_native_code_cache_with_options(directory,
			if lookup_only { '/usr/bin/false' } else { '/usr/bin/clang' },
			libjs.NativeCodeCacheOptions{lookup_only: lookup_only})!
		vm.diagnose_native_code(true)!
		native_fetch_eval(mut vm, '
			var reply = document.getElementById("reply"), reader, firstRect, failure;
			var decoder = new TextDecoder(), heights = [], lineCounts = [], finished = false;
			function appendChunk(entry) {
				if (entry.done) {
					finished = true;
					return;
				}
				reply.firstChild.appendData(decoder.decode(entry.value, {stream: true}));
				var bounds = reply.getBoundingClientRect();
				if (!firstRect) firstRect = bounds;
				heights.push(bounds.height);
				lineCounts.push(reply.getClientRects().length);
				return reader.read().then(appendChunk);
			}
			fetch("./data").then(function readBody(response) {
				reader = response.body.getReader();
				return reader.read().then(appendChunk);
			}).catch(function reportFailure(error) { failure = String(error); });
		')!
		native_fetch_drain(mut vm)
		assert seen.urls == ['https://native-fetch.test/base/data']
		assert native_fetch_eval(mut vm, 'heights.length === 0 && !finished && failure === undefined')!.as_bool()
		for index, chunk in [' with a few words', ' and enough text for more wrapped lines'] {
			before := vm.native_code_activity()?.entries
			receiver.handle_network_data(fetch.NetworkResponseData.from_bytes(chunk.bytes()), .ongoing)
			native_fetch_drain(mut vm)
			if lookup_only || index > 0 {
				assert vm.native_code_activity()?.entries > before
			}
			assert native_fetch_eval(mut vm, 'heights.length === ${index + 1} && !finished && failure === undefined')!.as_bool()
			if !lookup_only && index == 0 {
				assert vm.flush_native_code_cache()!.compiled_executables > 0
			}
		}
		receiver.handle_network_data(fetch.NetworkResponseData{}, .complete)
		native_fetch_drain(mut vm)
		assert native_fetch_eval(mut vm, '
			finished && failure === undefined
			&& reply.textContent === "Start with a few words and enough text for more wrapped lines"
			&& lineCounts[0] > 1 && lineCounts[1] > lineCounts[0]
			&& firstRect.height === heights[0] && heights[1] > heights[0]
		')!.as_bool()
		geometry := native_fetch_eval(mut vm, 'JSON.stringify([heights, lineCounts])')!.as_string().str()
		if lookup_only {
			assert geometry == cold_geometry
		} else {
			cold_geometry = geometry.clone()
		}
		assert seen.errors.len == 0 && vm.take_promise_job_errors().len == 0
		assert host.fetch_operations.len == 0
		stats := vm.flush_native_code_cache()!
		if lookup_only {
			assert stats.lookup_only && stats.cache_hits > 0
			assert stats.compiler_invocations == 0 && stats.compiled_executables == 0
			assert stats.pending_executables == 0
		} else {
			assert stats.compiled_executables > 0
		}
	}
}
