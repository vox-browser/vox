// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import css
import dom
import html
import libjs

fn popover_binding_fixture() !(&Host, &libjs.VM) {
	document := html.parse_document_with_url('<body><button id="first">first</button><button id="second">second</button><button id="disabled" disabled>disabled</button></body>', dom.URL{ value: 'https://popover-binding.test/' })
	_ = html.WindowModel.create_top_level(document, none, 'popover-bindings')!
	_ = css.css_style_computer_for(document)
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	host := Host.create(vm, vm.realm(), document, Hooks{})!
	return host, vm
}

fn popover_binding_eval(mut vm libjs.VM, source string) !libjs.Value {
	mut script := libjs.Script.parse(source, vm.realm(), 'native-element-popover.js', unsafe { nil })!
	return vm.run_with_limits(mut script, libjs.ExecutionLimits{ max_instructions: 100000 }) or { return error(exception_message(err)) }
}

fn test_popover_reflection_toggle_and_events() {
	mut host, mut vm := popover_binding_fixture()!
	defer { host.close() }
	assert popover_binding_eval(mut vm, 'var p=document.getElementById("first"),b=document.getElementById("second");p.popover===null')!.as_bool()
	assert popover_binding_eval(mut vm, 'p.popover="";p.popover==="auto"&&p.getAttribute("popover")===""')!.as_bool()
	assert popover_binding_eval(mut vm, 'p.popover="HiNt";p.popover==="hint"')!.as_bool()
	assert popover_binding_eval(mut vm, 'p.popover="other";p.popover==="manual"')!.as_bool()
	assert popover_binding_eval(mut vm, 'var events=[];p.addEventListener("beforetoggle",e=>events.push([e instanceof ToggleEvent,e.oldState,e.newState,e.source===b,e.cancelable].join()));p.showPopover({source:b});p.matches(":popover-open")&&events[0]==="true,closed,open,true,true"')!.as_bool()
	assert popover_binding_eval(mut vm, 'p.togglePopover(true)&&!p.togglePopover({force:false})&&!p.matches(":popover-open")&&events[1]==="true,open,closed,false,false"')!.as_bool()
	assert popover_binding_eval(mut vm, 'p.togglePopover()&&!p.togglePopover()')!.as_bool()
	assert popover_binding_eval(mut vm, 'p.popover=null;!p.hasAttribute("popover")&&p.popover===null')!.as_bool()
}

fn test_popover_cancellation_conversion_and_dom_errors() {
	mut host, mut vm := popover_binding_fixture()!
	defer { host.close() }
	assert popover_binding_eval(mut vm, 'var p=document.getElementById("first"),errorName;try{p.showPopover()}catch(e){errorName=e.name}errorName==="NotSupportedError"')!.as_bool()
	assert popover_binding_eval(mut vm, 'p.popover="auto";p.onbeforetoggle=e=>e.preventDefault();!p.togglePopover(true)&&!p.matches(":popover-open")')!.as_bool()
	assert popover_binding_eval(mut vm, 'var n=0;for(var run of [()=>p.showPopover({source:null}),()=>p.togglePopover({source:{}}),()=>HTMLElement.prototype.hidePopover.call({}),()=>new ToggleEvent("x",{source:{}})])try{run()}catch(e){if(e instanceof TypeError)n++}n===4')!.as_bool()
	assert popover_binding_eval(mut vm, 'var ev=new ToggleEvent("toggle",{oldState:"closed",newState:"open",source:p});ev instanceof Event&&ev.source===p&&ev.newState==="open"&&ev.oldState==="closed"&&!ev.isTrusted')!.as_bool()
}

fn test_invoker_reflects_explicit_target_and_resumes_id_lookup_on_attribute_write() {
	mut host, mut vm := popover_binding_fixture()!
	defer { host.close() }
	assert popover_binding_eval(mut vm, 'var b=document.getElementById("first"),p=document.getElementById("second");b.popoverTargetElement=p;b.popoverTargetAction="SHOW";b.popoverTargetElement===p&&b.getAttribute("popovertarget")===""&&b.popoverTargetAction==="show"')!.as_bool()
	assert popover_binding_eval(mut vm, 'b.setAttribute("popovertarget","first");b.popoverTargetElement===b')!.as_bool()
	assert popover_binding_eval(mut vm, 'b.popoverTargetElement=null;var i=document.createElement("input");i.popoverTargetAction="wrong";b.popoverTargetElement===null&&!b.hasAttribute("popovertarget")&&i.popoverTargetAction==="toggle"')!.as_bool()
}

fn test_toggle_task_delivers_the_source_after_show_returns() {
	mut host, mut vm := popover_binding_fixture()!
	defer { host.close() }
	assert popover_binding_eval(mut vm, 'var p=document.getElementById("second"),b=document.getElementById("first"),seen=0;p.popover="manual";p.ontoggle=e=>{if(e instanceof ToggleEvent&&e.newState==="open"&&e.source===b)seen++};p.showPopover({source:b});seen===0')!.as_bool()
	mut loop := html.main_thread_event_loop()
	for _ in 0 .. 32 {
		if !loop.task_queue().has_runnable_tasks() { break }
		loop.process()
	}
	assert popover_binding_eval(mut vm, 'seen===1')!.as_bool()
}
