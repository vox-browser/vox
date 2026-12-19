module main

import browserjs
import dom

fn test_compact_element_animate_drives_computed_style_through_native_animations() {
	$if !darwin {
		return
	}
	mut document := parse_browser_navigation_document('<!doctype html><div id="target" style="width:10px;opacity:1"></div>',
		dom.URL{ value: 'https://example.test/' }, none)
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		document.finalize()
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
const fail=message=>{throw new Error(message);};
const target=document.getElementById("target");
if(!("animate" in Element.prototype)||Object.prototype.hasOwnProperty.call(target,"animate"))fail("animate is not an Element method");
const animation=target.animate([{width:"0px",opacity:0},{width:"100px",opacity:1}],{duration:1000,fill:"forwards"});
if(!(animation instanceof Animation)||animation.effect.target!==target)fail("Animation wrapper");
animation.pause();
animation.currentTime=500;
if(animation.playState!=="paused"||animation.currentTime!==500)fail("paused state "+animation.playState+" "+animation.currentTime);
const style=getComputedStyle(target);
if(style.width!=="50px"||style.opacity!=="0.5")fail("animated values "+style.width+" "+style.opacity);
animation.currentTime=1000;
if(style.width!=="100px"||animation.playState!=="paused")fail("forwards fill "+style.width+" "+animation.playState);
if(target.getAnimations().length!==1||target.getAnimations()[0]!==animation)fail("getAnimations");
const indexed=target.animate({opacity:[0.2,0.6]},{duration:100});
indexed.pause();indexed.currentTime=50;
if(style.opacity!=="0.4")fail("property-indexed "+style.opacity);
indexed.cancel();animation.cancel();
if(animation.playState!=="idle"||style.width!=="10px"||style.opacity!=="1")fail("cancel "+animation.playState+" "+style.width+" "+style.opacity);
for(const [name,read] of [["padding","paddingLeft"],["borderWidth","borderTopWidth"],["paddingLeft","paddingLeft"]]){
 target.style.border="1px solid black";
 const shorthand=target.animate([{[name]:"0px"},{[name]:"10px"}],{duration:1000});
 shorthand.pause();shorthand.currentTime=500;
 if(style[read]!=="5px")fail(name+" interpolation "+style[read]);
 shorthand.cancel();
}
const precedence=target.animate([{padding:"0px",paddingLeft:"20px"},{padding:"10px",paddingLeft:"40px"}],{duration:1000});
precedence.pause();precedence.currentTime=500;
if(style.paddingLeft!=="30px"||style.paddingTop!=="5px")fail("longhand precedence "+style.paddingLeft+" "+style.paddingTop);
precedence.cancel();
let threw=false;try{target.animate([{width:"0px"}],{duration:-1});}catch(error){threw=error instanceof TypeError;}
if(!threw)fail("negative duration");
console.log("web animations passed");
'], runtime, mut messages)
	assert messages == ['web animations passed']
}

fn test_compact_document_get_animations_lists_css_transitions() {
	$if !darwin {
		return
	}
	mut document := parse_browser_navigation_document('<!doctype html><style>.t{width:10px;transition:width 10s linear}.t.to{width:20px}</style><div id="target" class="t"></div><div id="other"></div>',
		dom.URL{ value: 'https://example.test/' }, none)
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		document.finalize()
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
const fail=message=>{throw new Error(message);};
const target=document.getElementById("target");
getComputedStyle(target).width;
if(document.getAnimations().length!==0)fail("animations before the change");
target.className="t to";
getComputedStyle(target).width;
const list=document.getAnimations();
if(list.length!==1)fail("count "+list.length);
const transition=list[0];
if(!(transition instanceof CSSTransition)||!(transition instanceof Animation))fail("interface");
if(transition.transitionProperty!=="width"||transition.playState!=="running")fail("state "+transition.transitionProperty+" "+transition.playState);
if(transition.effect.target!==target||transition.effect.pseudoElement!==null)fail("effect");
if(document.getAnimations()[0]!==transition)fail("identity");
if(!(transition.ready instanceof Promise)||transition.ready!==transition.ready)fail("ready promise");
if(target.getAnimations().length!==1||target.getAnimations()[0]!==transition)fail("element list");
if(document.getElementById("other").getAnimations().length!==0)fail("other element");
transition.currentTime=5000;
if(getComputedStyle(target).width!=="15px")fail("seek "+getComputedStyle(target).width);
if(Math.abs(transition.currentTime-5000)>1)fail("current time "+transition.currentTime);
const timing=transition.effect.getTiming(),computed=transition.effect.getComputedTiming();
if(timing.duration!==10000||timing.delay!==0||timing.iterations!==1||"endTime" in timing||typeof timing.easing!=="string")fail("timing "+JSON.stringify(timing));
if(computed.endTime!==10000||computed.activeDuration!==10000||Math.abs(computed.localTime-5000)>1||Math.abs(computed.progress-.5)>.001||computed.currentIteration!==0)fail("computed "+JSON.stringify(computed));
let threw=false;try{new CSSTransition();}catch(error){threw=error instanceof TypeError;}
if(!threw)fail("constructor");
console.log("css transitions listed");
'], runtime, mut messages)
	assert messages == ['css transitions listed']
}

fn test_compact_css_animation_effects_report_timing() {
	$if !darwin {
		return
	}
	mut document := parse_browser_navigation_document('<!doctype html><style>@keyframes spin{to{opacity:0}}#finite{animation:spin 2s linear 500ms 3 alternate both}#forever{animation:spin 1s infinite}</style><div id="finite"></div><div id="forever"></div>',
		dom.URL{ value: 'https://example.test/' }, none)
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		document.finalize()
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
const fail=message=>{throw new Error(message);};
getComputedStyle(document.getElementById("finite")).opacity;
const list=document.getAnimations();
if(list.length!==2||!list.every(animation=>animation instanceof CSSAnimation))fail("count "+list.length);
const [finite,forever]=list;
const timing=finite.effect.getTiming();
if(timing.duration!==2000||timing.delay!==500||timing.iterations!==3||timing.direction!=="alternate"||timing.fill!=="both"||timing.easing!=="linear")fail("timing "+JSON.stringify(timing));
const computed=finite.effect.getComputedTiming();
if(computed.endTime!==6500||computed.activeDuration!==6000)fail("computed "+JSON.stringify(computed));
const endless=forever.effect.getComputedTiming();
if(endless.iterations!==Infinity||endless.endTime!==Infinity||Number.isFinite(endless.endTime))fail("infinite "+JSON.stringify(endless));
// The idle check pages run on every document animation.
if(!document.getAnimations().some(animation=>animation.playState==="running"&&Number.isFinite(animation.effect?.getComputedTiming().endTime)))fail("finite running animation");
console.log("css animation timing");
'], runtime, mut messages)
	assert messages == ['css animation timing']
}

fn test_compact_new_transition_applies_its_current_value_immediately() {
	$if !darwin {
		return
	}
	mut document := parse_browser_navigation_document('<!doctype html><div id="target" style="width:10px"></div>',
		dom.URL{ value: 'https://example.test/' }, none)
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		document.finalize()
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
const target=document.getElementById("target");
getComputedStyle(target).width;
target.style.transition="width 100s linear -50s";
target.style.width="20px";
console.log("width "+getComputedStyle(target).width);
const delayed=document.createElement("div");delayed.style.width="10px";document.body.appendChild(delayed);
getComputedStyle(delayed).width;
delayed.style.transition="width 0s 5000ms";
delayed.style.width="20px";
console.log("delayed "+getComputedStyle(delayed).width);
'], runtime, mut messages)
	// Half of the transition elapsed before it started; a zero-duration
	// transition keeps its start value through its delay.
	assert messages == ['width 15px', 'delayed 10px']
}

fn test_compact_keyframe_effects_construct_and_report_their_keyframes() {
	$if !darwin {
		return
	}
	mut document := parse_browser_navigation_document('<!doctype html><div id="target"></div>',
		dom.URL{ value: 'https://example.test/' }, none)
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		document.finalize()
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
const fail=message=>{throw new Error(message);};
const target=document.getElementById("target");
const effect=new KeyframeEffect(target,{left:["10px","20px"]},{duration:1000,easing:"ease-in"});
if(!(effect instanceof AnimationEffect)||effect.target!==target)fail("interface");
const frames=effect.getKeyframes();
if(frames.length!==2||frames[0].left!=="10px"||frames[1].left!=="20px"||frames[0].computedOffset!==0||frames[1].computedOffset!==1||frames[0].offset!==null||frames[0].easing!=="linear"||frames[0].composite!=="auto")fail("keyframes "+JSON.stringify(frames));
const timing=effect.getTiming();
if(timing.duration!==1000||timing.easing!=="ease-in"||timing.fill!=="auto")fail("timing "+JSON.stringify(timing));
effect.setKeyframes([{marginLeft:"1px"},{marginLeft:"2px",offset:0.5},{marginLeft:"3px"}]);
const updated=effect.getKeyframes();
if(updated.length!==3||updated[1].marginLeft!=="2px"||updated[1].offset!==0.5)fail("setKeyframes "+JSON.stringify(updated));
if(new KeyframeEffect(null,null).getKeyframes().length!==0)fail("empty");
if(new KeyframeEffect(effect).getKeyframes().length!==3)fail("copy");
let threw=false;try{new KeyframeEffect(target,null,{easing:"invalid"});}catch(error){threw=error instanceof TypeError;}
if(!threw)fail("invalid easing");
const animation=target.animate({opacity:[0,1]},{duration:100});
if(animation.effect.getKeyframes()[1].opacity!=="1")fail("animation effect");
console.log("keyframe effects passed");
'], runtime, mut messages)
	assert messages == ['keyframe effects passed'], messages.str()
}

fn test_compact_inherited_transition_value_starts_no_descendant_transition() {
	$if !darwin {
		return
	}
	mut document := parse_browser_navigation_document('<!doctype html><style>.c{width:10px}.c.to{width:20px}.c.how{transition:width 2s linear}.t{width:inherit}.t.how{transition:width 2s linear}</style><div id="container" class="c"><div id="target" class="t"></div></div>',
		dom.URL{ value: 'https://example.test/' }, none)
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		document.finalize()
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
const container=document.getElementById("container"),target=document.getElementById("target");
getComputedStyle(target).width;
container.classList.add("how");target.classList.add("how");getComputedStyle(target).width;
container.classList.add("to");target.classList.add("to");
console.log("start "+getComputedStyle(target).width+" "+document.getAnimations().map(animation=>animation.effect.target.id).join(","));
document.getAnimations()[0].currentTime=1000;
console.log("half "+getComputedStyle(container).width+" "+getComputedStyle(target).width+" "+target.getAnimations().length);
'], runtime, mut messages)
	// The descendant follows its parent through the parent's transition.
	assert messages == ['start 10px container', 'half 15px 15px 0']
}

fn test_compact_animation_samples_each_property_interval() {
	$if !darwin {
		return
	}
	mut document := parse_browser_navigation_document('<!doctype html><div id="target" style="width:10px;opacity:1"></div>',
		dom.URL{ value: 'https://example.test/' }, none)
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		document.finalize()
	}
	mut messages := []string{}
	run_document_javascript(document, document.url.serialize(), [r'
const element = document.getElementById("target");
const animation = element.animate([
    { width: "0px", opacity: 0 },
    { offset: 0.5, opacity: 1, easing: "steps(1, jump-end)" },
    { width: "100px", opacity: 0 }
], 1000);
animation.pause();
const style = getComputedStyle(element);
animation.currentTime = 250;
console.log(style.width + " " + style.opacity);
animation.currentTime = 750;
console.log(style.width + " " + style.opacity);
'], runtime, mut messages)
	assert messages == ['25px 0.5', '75px 1']
}
