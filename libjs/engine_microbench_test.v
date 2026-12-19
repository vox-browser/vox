// SPDX-License-Identifier: BSD-2-Clause
// Engine-only LibJS microbenchmarks, adapted from the workloads in
// tools/js_engine_microbench.c. Disabled unless VOX_ENGINE_BENCH=1, so the
// ordinary suite does not pay for timing work. Results are written to
// VOX_ENGINE_BENCH_OUT (default Build/libjs-engine-bench.txt) because test
// output is only shown on failure.
//
// Each workload runs paired trials in one process: guard on, then guard off
// (order alternates), each in a fresh VM. Comparing the pair cancels host
// drift, and both members must produce the same result.
//
// Run:
//   VOX_ENGINE_BENCH=1 v -enable-globals -memory-limit 10G test libjs/engine_microbench_test.v
module libjs

import os
import time

const engine_bench_enabled = os.getenv('VOX_ENGINE_BENCH') == '1'
const engine_bench_pairs = 7

fn bench_now_ms() i64 {
	return time.now().unix_nano() / 1_000_000
}

fn bench_mode(label string, source string, enabled bool) !(i64, string, u64) {
	set_guarded_push_for_testing(enabled)
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source, vm.realm(), label + '.js', unsafe { nil })!
	start := bench_now_ms()
	result := vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 2_000_000_000 })!
	elapsed := bench_now_ms() - start
	return elapsed, result.as_string().str(), vm.array_push_guard_hits
}

fn bench_eval(label string, source string, mut lines []string) {
	if !engine_bench_enabled { return }
	mut on_times := []i64{cap: engine_bench_pairs}
	mut off_times := []i64{cap: engine_bench_pairs}
	mut on_outcome := ''
	mut off_outcome := ''
	mut hits := u64(0)
	mut pair_deltas := []i64{cap: engine_bench_pairs}
	reset_opcode_pair_counts()
	for pair in 0 .. engine_bench_pairs {
		order := if pair % 2 == 0 { [true, false] } else { [false, true] }
		mut on_ms := i64(0)
		mut off_ms := i64(0)
		for enabled in order {
			elapsed, outcome, run_hits := bench_mode(label, source, enabled) or { panic(err) }
			if enabled {
				on_ms = elapsed
				on_times << elapsed
				on_outcome = outcome
				hits += run_hits
			} else {
				off_ms = elapsed
				off_times << elapsed
				off_outcome = outcome
			}
		}
		pair_deltas << off_ms - on_ms
	}
	set_guarded_push_for_testing(true)
	if on_outcome != off_outcome {
		lines << 'BENCH ${label} OUTCOME_MISMATCH on=${on_outcome} off=${off_outcome}'
		return
	}
	on_times.sort()
	off_times.sort()
	pair_deltas.sort()
	middle := engine_bench_pairs / 2
	wins := pair_deltas.filter(it > 0).len
	lines << 'BENCH ${label} guard_on_ms=${on_times[middle]} guard_off_ms=${off_times[middle]} pair_wins=${wins}/${engine_bench_pairs} median_delta_ms=${pair_deltas[middle]} min_delta_ms=${pair_deltas[0]} max_delta_ms=${pair_deltas[engine_bench_pairs - 1]} guard_hits=${hits} result=${on_outcome}'
	lines << 'PAIRS ${label} ' + top_opcode_pairs(12).join(' ')
}

fn test_engine_microbenchmarks() {
	if !engine_bench_enabled { return }
	mut lines := []string{}
	bench_eval('objects', r'String((() => { let s = 0; for (let i = 0; i < 2e5; i++) { const o = {x: i, y: i * 2, z: [i]}; s += o.x + o.y + o.z[0]; } return s; })())', mut lines)
	bench_eval('strings_regexp', r'String((() => { let s = ""; for (let i = 0; i < 1e4; i++) s += "item-" + i + ";"; return s.split(";").filter(x => /item-\d*7$/.test(x)).length; })())', mut lines)
	bench_eval('json', r'String((() => { const v = []; for (let i = 0; i < 1e3; i++) v.push({id: i, name: "n" + i, tags: ["a", "b"], nested: {ok: true}}); let n = 0; for (let k = 0; k < 3; k++) n += JSON.parse(JSON.stringify(v)).length; return n; })())', mut lines)
	bench_eval('sort_closures', r'String((() => { const a = []; let x = 1; for (let i = 0; i < 3e4; i++) { x = (x * 1103515245 + 12345) & 0x7fffffff; a.push(x); } a.sort((p, q) => p - q); return a.map(v => v & 255).reduce((p, q) => p + q, 0); })())', mut lines)
	bench_eval('classes_maps', r'String((() => { class P { constructor(x, y) { this.x = x; this.y = y; } add(o) { return new P(this.x + o.x, this.y + o.y); } } const m = new Map(); let p = new P(0, 0); for (let i = 0; i < 5e4; i++) { p = p.add(new P(1, 2)); if ((i & 1023) === 0) m.set(i, p); } return p.x + m.size; })())', mut lines)
	bench_eval('parse_compile', r'String((() => { let s = ""; for (let i = 0; i < 1e3; i++) s += "function f" + i + "(a, b) { const c = a + b * " + i + "; return c > 10 ? [c, a, b].join(\",\") : {c, a}; }\n"; const f = new Function(s + "return f999(1, 2);"); return f().length; })())', mut lines)
	out_path := os.getenv_opt('VOX_ENGINE_BENCH_OUT') or { 'Build/libjs-engine-bench.txt' }
	os.mkdir_all(os.dir(out_path)) or {}
	os.write_file(out_path, lines.join('\n') + '\n') or {}
}
