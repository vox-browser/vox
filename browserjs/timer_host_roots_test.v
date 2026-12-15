module browserjs

import dom
import html
import highresolutiontime

fn timer_roots_host(mut runtime Runtime) &TimerHost {
	url := dom.URL{value: 'https://timer-roots.example.test/'}
	mut host := TimerHost.create(&dom.Document{url: url, origin_: url.origin()}) or { panic(err) }
	host.install(mut runtime) or { panic(err) }
	return host
}

fn test_completed_timers_release_callback_and_argument_roots_and_discard_results() {
	$if !darwin && !linux { return }
	mut runtime := Runtime.create()
	defer { runtime.close() }
	host := timer_roots_host(mut runtime)
	mut scope := unsafe { &html.WindowOrWorkerGlobalScopeMixin(host.scope) }
	baseline := runtime.protected_values_.len
	runtime.evaluate_host('globalThis.timerRootCalls=0')!
	for _ in 0 .. 32 {
		runtime.evaluate_host(r'setTimeout(function(payload){if(payload.byteLength!==65536)throw "lost timer argument";timerRootCalls++;return {bytes:new ArrayBuffer(65536),get then(){throw "ignored return"}}},60000,new ArrayBuffer(65536))')!
		assert runtime.protected_values_.len == baseline + 2
		scope.run_all_timers()
		assert scope.active_timer_count() == 0 && host.ids.len == 0
		assert runtime.protected_values_.len == baseline
	}
	// Classic timer scripts also have a discarded completion value.
	runtime.evaluate_host('setTimeout("timerRootCalls++;({bytes:new ArrayBuffer(65536)})",60000)')!
	scope.run_all_timers()
	assert runtime.protected_values_.len == baseline
	assert scope.reported_errors().len == 0
	assert runtime.evaluate_host('timerRootCalls')! == '33'
}

fn test_timer_cancellation_releases_only_the_cancelled_handles_roots() {
	$if !darwin && !linux { return }
	mut runtime := Runtime.create()
	defer { runtime.close() }
	host := timer_roots_host(mut runtime)
	mut scope := unsafe { &html.WindowOrWorkerGlobalScopeMixin(host.scope) }
	baseline := runtime.protected_values_.len
	runtime.evaluate_host(r'
globalThis.sharedTimerCalls=0;
globalThis.sharedTimerPayload=new ArrayBuffer(65536);
globalThis.sharedTimerCallback=function(payload){if(payload!==sharedTimerPayload)throw "lost shared argument";sharedTimerCalls++};
globalThis.firstRootTimer=setTimeout(sharedTimerCallback,60000,sharedTimerPayload);
globalThis.secondRootTimer=setInterval(sharedTimerCallback,60000,sharedTimerPayload);
')!
	assert runtime.protected_values_.len == baseline + 4
	runtime.evaluate_host('clearInterval(firstRootTimer);clearTimeout(firstRootTimer);clearTimeout(-1)')!
	assert runtime.protected_values_.len == baseline + 2
	assert host.ids.len == 1
	scope.run_all_timers()
	assert runtime.evaluate_host('sharedTimerCalls')! == '1'
	assert runtime.protected_values_.len == baseline + 2
	// Worker shutdown and native callers clear the source map directly.
	scope.clear_map_of_active_timers()
	assert runtime.protected_values_.len == baseline
	assert host.ids.len == 0
}

fn test_interval_results_do_not_accumulate_roots_and_self_cancellation_is_safe() {
	$if !darwin && !linux { return }
	mut runtime := Runtime.create()
	defer { runtime.close() }
	host := timer_roots_host(mut runtime)
	mut scope := unsafe { &html.WindowOrWorkerGlobalScopeMixin(host.scope) }
	baseline := runtime.protected_values_.len
	runtime.evaluate_host(r'
globalThis.intervalRootCalls=0;
globalThis.intervalRootTimer=setInterval(function(payload){
 if(payload.byteLength!==65536)throw "lost interval argument";
 if(++intervalRootCalls===32)clearTimeout(intervalRootTimer);
 return new ArrayBuffer(65536);
},60000,new ArrayBuffer(65536));
')!
	now := highresolutiontime.unsafe_shared_current_time()
	for tick in 0 .. 32 {
		scope.process_timers(now + f64((tick + 1) * 60001))
		assert runtime.evaluate_host('intervalRootCalls')! == (tick + 1).str()
		expected_roots := baseline + if tick == 31 { 0 } else { 2 }
		assert runtime.protected_values_.len == expected_roots
	}
	assert scope.active_timer_count() == 0 && host.ids.len == 0
	assert scope.reported_errors().len == 0
	assert runtime.evaluate_host('intervalRootCalls')! == '32'
}

fn test_timer_empty_arguments_preserve_receiver_and_explicit_nullish_arguments() {
	$if !darwin && !linux { return }
	mut runtime := Runtime.create()
	defer { runtime.close() }
	host := timer_roots_host(mut runtime)
	mut scope := unsafe { &html.WindowOrWorkerGlobalScopeMixin(host.scope) }
	baseline := runtime.protected_values_.len
	runtime.evaluate_host(r'
globalThis.timerArgumentsSeen = [];
function recordTimerArguments() {
  timerArgumentsSeen.push([this === globalThis, arguments.length, arguments[0] === null, arguments[0] === undefined].join("/"));
}
setTimeout(recordTimerArguments);
globalThis.intervalHandle = setInterval(function() {
  clearInterval(intervalHandle);
  recordTimerArguments.call(this);
}, 60000);
setTimeout(recordTimerArguments, 60000, null);
setTimeout(recordTimerArguments, 60000, undefined);
')!
	scope.run_all_timers()
	assert runtime.evaluate_host('timerArgumentsSeen.sort().join(",")')! == 'true/0/false/true,true/0/false/true,true/1/false/true,true/1/true/false'
	assert runtime.protected_values_.len == baseline
	assert host.ids.len == 0
}

fn test_timer_empty_arguments_preserve_repeat_flag_and_explicit_undefined() {
	$if !darwin && !linux { return }
	mut runtime := Runtime.create()
	defer { runtime.close() }
	host := timer_roots_host(mut runtime)
	mut scope := unsafe { &html.WindowOrWorkerGlobalScopeMixin(host.scope) }
	baseline := runtime.protected_values_.len
	runtime.evaluate_host(r'
globalThis.timerCalls = {once:0,repeat:0,explicit:0};
setTimeout(function(){ if(arguments.length===0) timerCalls.once++ },60000);
const repeating = setInterval(function(){
  if(arguments.length===0) timerCalls.repeat++;
  if(timerCalls.repeat===2) clearInterval(repeating);
},60000);
setTimeout(function(arg){ if(arguments.length===1 && arg===undefined) timerCalls.explicit++ },60000,undefined);
')!
	now := highresolutiontime.unsafe_shared_current_time()
	scope.process_timers(now + 60001)
	assert runtime.evaluate_host('JSON.stringify(timerCalls)')! == '{"once":1,"repeat":1,"explicit":1}'
	assert scope.active_timer_count() == 1
	scope.process_timers(now + 120002)
	assert runtime.evaluate_host('timerCalls.repeat')! == '2'
	assert scope.active_timer_count() == 0 && host.ids.len == 0
	assert runtime.protected_values_.len == baseline
	assert scope.reported_errors().len == 0
}

fn test_timer_delay_and_cancel_id_coerce_once_and_wrap_as_signed_longs() {
	$if !darwin && !linux { return }
	mut runtime := Runtime.create()
	defer { runtime.close() }
	host := timer_roots_host(mut runtime)
	mut scope := unsafe { &html.WindowOrWorkerGlobalScopeMixin(host.scope) }
	runtime.evaluate_host(r'
globalThis.conversions = [];
const id = setTimeout(() => conversions.push("ran"), {
  valueOf() { conversions.push("delay"); return 60000.75 }
});
clearTimeout({valueOf() { conversions.push("id"); return id + 0.75 }});
const second = setInterval(() => conversions.push("ran"), 4295027296);
clearInterval(second + 4294967296);
')!
	assert scope.active_timer_count() == 0 && host.ids.len == 0
	assert runtime.evaluate_host('conversions.join(",")')! == 'delay,id'
}

fn test_timer_reentrant_registration_and_duplicate_callback_roots() {
	$if !darwin && !linux { return }
	mut runtime := Runtime.create()
	defer { runtime.close() }
	host := timer_roots_host(mut runtime)
	mut scope := unsafe { &html.WindowOrWorkerGlobalScopeMixin(host.scope) }
	baseline := runtime.protected_values_.len
	runtime.evaluate_host(r'
globalThis.timerLog = [];
function outer(a, b) {
  if (a !== outer || b !== outer) throw "lost callback identity";
  timerLog.push("outer");
  setTimeout(function(){timerLog.push("inner")}, 60000);
}
setTimeout(outer, 60000, outer, outer);
globalThis.drop = setTimeout(outer, 60000);
')!
	assert runtime.protected_values_.len == baseline + 4
	runtime.evaluate_host('clearTimeout(drop)')!
	assert runtime.protected_values_.len == baseline + 3
	gc_collect()
	// Use finite turns so the nested timer has a later, reachable deadline.
	now := highresolutiontime.unsafe_shared_current_time()
	scope.process_timers(now + 60001)
	assert runtime.evaluate_host('timerLog.join(",")')! == 'outer'
	assert runtime.protected_values_.len == baseline + 1
	scope.process_timers(now + 120002)
	assert runtime.evaluate_host('timerLog.join(",")')! == 'outer,inner'
	assert scope.reported_errors().len == 0
	assert host.ids.len == 0
	assert runtime.protected_values_.len == baseline
}

fn test_timer_cross_cancellation_and_reentrant_delay_keep_their_operations() {
	$if !darwin && !linux { return }
	mut runtime := Runtime.create()
	defer { runtime.close() }
	host := timer_roots_host(mut runtime)
	mut scope := unsafe { &html.WindowOrWorkerGlobalScopeMixin(host.scope) }
	baseline := runtime.protected_values_.len
	runtime.evaluate_host(r'
globalThis.timerLog = [];
clearInterval(setTimeout(() => timerLog.push("unexpected timeout"), 60000));
clearTimeout(setInterval(() => timerLog.push("unexpected interval"), 60000));
setTimeout(function(arg) { timerLog.push(arg) }, {
  valueOf() {
    const id = setInterval(function(a,b) {
      clearTimeout(id);
      timerLog.push(a + b);
    }, 60000, "in", "ner");
    return 60000;
  }
}, "outer");
')!
	assert scope.active_timer_count() == 2
	scope.process_timers(highresolutiontime.unsafe_shared_current_time() + 60001)
	assert runtime.evaluate_host('timerLog.sort().join(",")')! == 'inner,outer'
	assert scope.active_timer_count() == 0 && host.ids.len == 0
	assert runtime.protected_values_.len == baseline
	assert scope.reported_errors().len == 0
}
