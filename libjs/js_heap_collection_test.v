module libjs

import platform

fn js_heap_eval(mut vm VM, source string) !string {
	mut script := Script.parse(source, vm.realm(), 'js-heap.js', unsafe { nil })!
	return vm.run(mut script)!.to_primitive_string(mut vm)!.utf16.str()
}

// `-d vox_js_heap` builds collect objects that JavaScript allocated and no
// longer reaches. Other builds keep the same results without collecting.
fn test_collection_frees_unreachable_objects_and_keeps_live_ones() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	js_heap_eval(mut vm, '
		var kept = [];
		function churn(n) {
			for (var i = 0; i < n; i++) {
				var garbage = {index: i, text: "item " + i, list: [i, i + 1, i + 2], f: function () { return i }};
				if (i % 10000 == 0) kept.push(garbage);
			}
		}
		churn(200000);
		var target = {big: new Array(1000).fill(7)};
		var weak = new WeakRef(target);
		target = null;
		"ready"')!
	if !platform.js_heap_enabled() { return }
	before := platform.js_heap_bytes()
	after := platform.js_heap_collect()
	assert platform.js_heap_collections() > 0
	println('js heap: ${before} -> ${after} bytes')
	// The churn allocated over 200 MB, and the end of its task may already
	// have collected. Only the 20 kept objects remain reachable.
	assert after < 32 * 1024 * 1024, 'collection kept ${after} of ${before} bytes'
	assert js_heap_eval(mut vm, 'kept.length + ":" + kept[3].text + ":" + kept[19].list[2] + ":" + kept[5].f()')! == '20:item 30000:190002:200000'
	// A conservative scan may still find the dropped WeakRef target; either it
	// was collected and deref() reports that, or it is intact.
	weak_state := js_heap_eval(mut vm, 'var t = weak.deref(); t === undefined ? "collected" : String(t.big.length + t.big[999])')!
	assert weak_state in ['collected', '1007']
	// New allocations reuse the freed space and stay valid across another cycle.
	js_heap_eval(mut vm, 'churn(100000); kept.push({late: "yes"}); "ok"')!
	platform.js_heap_collect()
	assert js_heap_eval(mut vm, 'kept[30].late + kept.length + kept[25].text')! == 'yes31item 50000'
}
