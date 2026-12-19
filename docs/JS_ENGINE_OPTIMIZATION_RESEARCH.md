# JS engine optimization research for LibJS

Status: Phase 0 first draft, 2026-12-16.
Tracking issue: [vox-browser/vox#126](https://github.com/vox-browser/vox/issues/126).
Scope: the self-hosted LibJS engine. JavaScriptCore remains the default browser
engine, and nothing here changes that.

## 1. Current LibJS position

- Pipeline: parser -> bytecode -> interpreter -> native C tier
  (bytecode -> C, clang, dynamic library) with runtime guards and a persistent
  cache (`libjs/native_tier.v`, `libjs/code_cache.v`,
  `browserjs/native_code_cache.v`).
- Object model: `PropertyShape` with a transition cache
  (`libjs/object_shape.v`), packed arrays, tagged integers, and hint caches for
  bindings, accessors and native entries.
- A source audit found no prototype watchpoints and no general inline caches
  in `libjs/`.
- Coverage review: `docs/LIBJS_COMPILATION_REVIEW.md`. Coverage comes first;
  optimization reduces the cost of the operations that already execute.

## 2. What other engines do

Every claim below carries the source it was read in. Items that could not be
verified from a primary source are marked UNVERIFIED and are not used as
design justification.

### V8 (Node.js, Chrome)

- Four tiers: Ignition interprets, Sparkplug is a fast baseline compiler,
  Maglev is a fast optimizing JIT, and TurboFan is the peak optimizing
  compiler. Source: <https://v8.dev/blog/maglev>
- Ignition is a register-based interpreter written using TurboFan's backend.
  Source: <https://v8.dev/docs/ignition>
- Sparkplug compiles Ignition bytecode to machine code in a single linear
  pass with no IR, mostly emitting calls to builtins, and keeps
  interpreter-compatible stack frames so the debugger, profiler, exception
  unwinding and OSR keep working. Source: <https://v8.dev/blog/sparkplug>
- Maglev builds SSA over a control-flow graph with a minimal pass set and
  specialized nodes from runtime feedback. Source: <https://v8.dev/blog/maglev>
- TurboFan is organized as a Sea of Nodes IR. Source: <https://v8.dev/docs/turbofan>
- Hidden classes ("maps") hold shape metadata and a descriptor array; adding a
  property walks a transition tree, and property-access sites cache shape and
  offset in inline caches. Dictionary-mode objects defeat those caches.
  Source: <https://v8.dev/blog/fast-properties>
- Feedback vectors are per function and store the object shape data used by
  most operations. Source: <https://v8.dev/blog/sparkplug>
- Deoptimization and OSR: a hot interpreted loop tiers up, and deoptimized
  optimized code continues in the interpreter. Source: <https://v8.dev/blog/sparkplug>
- Dependency invalidation: de-facto constants are embedded in machine code and
  a registered runtime dependency invalidates and deoptimizes the code when
  they change. Source: <https://v8.dev/blog/maglev>
  The exact V8 "protector cell" implementation is UNVERIFIED from primary
  sources; only the dependency-invalidation behavior is established here.
- Startup snapshots: V8 deserializes a prepared heap snapshot instead of
  initializing built-ins from scratch. V8's own post reports context creation
  going "from 40 ms down to less than 2 ms" on desktop.
  Source: <https://v8.dev/blog/custom-startup-snapshots>
- Code caching: an in-memory isolate cache plus a serialized on-disk cache
  across cold, warm and hot runs. Source: <https://v8.dev/blog/code-caching-for-devs>
- Generational GC: a young generation collected by the Scavenger, and a major
  mark-compact collector with parallel, incremental and concurrent phases.
  Source: <https://v8.dev/blog/trash-talk>

### JavaScriptCore (Safari, Bun)

- Four execution tiers: LLInt (low-level interpreter obeying the JIT ABI),
  Baseline JIT (per-bytecode templates with polymorphic inline caches), DFG
  (data-flow-graph optimizing JIT doing OSR speculation from profiling), and
  FTL (peak optimizing across DFG IR, DFG SSA IR, B3 IR and Assembly IR).
  Source: <https://webkit.org/blog/10308/speculation-in-javascriptcore/>
- Structures are hash-consed tables mapping property names to object indices;
  the object header holds a 32-bit structure ID, so a shape check is one
  pointer compare. Source: <https://webkit.org/blog/10308/speculation-in-javascriptcore/>
- Watchpoints let compiled code "ask the runtime to notify it when bad things
  happen rather than emitting a check"; a failing watchpoint jettisons the
  compiled code. Source: <https://webkit.org/blog/10308/speculation-in-javascriptcore/>
- Riptide: concurrent mark-sweep with parallel marking, generational sticky
  mark bits, non-moving collection and conservative stack scanning. The post
  says remaining pauses "tend to be 1 ms or less".
  Source: <https://webkit.org/blog/7122/introducing-riptide-webkits-retreating-wavefront-concurrent-garbage-collector/>

### Bun

- Bun is "powered by JavaScriptCore" and adds a runtime, package manager,
  Jest-compatible test runner, native bundler and a TypeScript/JSX transpiler,
  with an explicit goal of reducing startup time and memory usage.
  Source: <https://bun.sh/docs>
- Its runtime implementation language was reported inconsistently during this
  research and is irrelevant to Vox. Do not repeat a claim about it; only the
  JavaScriptCore engine is established here.

### Hermes (React Native)

- Ahead-of-time design "optimized for fast start-up of React Native apps",
  with ahead-of-time static optimization and compact bytecode.
  Source: <https://github.com/facebook/hermes>
- Register-based bytecode with variable-length instructions, register
  allocation before instruction selection, and a serialized file with function
  headers, a string table and function bytecodes; the runtime deserializes and
  interprets. Source: <https://github.com/facebook/hermes/blob/main/doc/Design.md>
- Current JIT status is UNVERIFIED.

### QuickJS

- A small embeddable C engine with a "fast interpreter with very low startup
  time", reference counting plus cycle removal, and the ability to emit
  standalone executables. Source: <https://bellard.org/quickjs/>
- Opcode specialization is UNVERIFIED from the official page.

### CPython 3.13 copy-and-patch JIT

- Each micro-op is compiled by LLVM at build time into a machine-code blob;
  templates are copied and patched at runtime, with arguments, constants and
  cached values "burned" into instructions. There is no LLVM at runtime.
  Source: <https://peps.python.org/pep-0744/>
- The backend is generated from the same bytecode definitions as the
  interpreter, and compiles specialized micro-op traces rather than raw
  bytecode. Source: <https://peps.python.org/pep-0744/>
- PEP 744 describes the 3.13 JIT as experimental, not in the default build,
  "about as fast as the existing specializing interpreter", and using about
  10-20% more memory. Source: <https://peps.python.org/pep-0744/>

## 3. Mapping to Vox

| Technique | Verified engine behavior | Vox mechanism | Anchor files | Effort | Impact | Risk | Phase |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Prototype watchpoints | JSC watchpoints jettison code; V8 dependency invalidation deoptimizes | `IntrinsicEpoch` on `Realm`; invalidate on any intrinsic mutation; guards at call sites | `libjs/realm.v`, `libjs/object.v`, `libjs/bytecode_generator.v`, `libjs/native_tier.v` | M | High | Medium | 1 |
| Inline caches and feedback | V8 feedback vectors + ICs; JSC polymorphic ICs | Per-executable feedback slots for load/store/keyed/call; consumed by interpreter and native tier | `libjs/bytecode_generator.v`, `libjs/vm.v`, `libjs/native_tier.v` | L | High | Medium | 2 |
| Hidden classes | V8 maps; JSC structures | Already `PropertyShape`; add identity guards and transition reuse | `libjs/object_shape.v` | S | Medium | Low | 2 |
| Tiering, deopt, OSR | V8 four tiers; JSC four tiers | Native C tier is the runtime compiler; add feedback specialization, guard side exits, loop OSR | `libjs/native_tier.v`, `libjs/native_code_cache.v` | L | Medium | Medium | 5 |
| Startup snapshot | V8 heap snapshot | Snapshot the realm intrinsic construction | `libjs/realm.v` | M | Medium | Medium | 4 |
| Code cache | V8 on-disk code cache | Persistent cache exists; extend bytecode identity and startup reuse | `libjs/code_cache.v`, `browserjs/native_code_cache.v` | S | Medium | Low | 4 |
| SIMD string and array work | (General low-level technique) | Scalar V first, then NEON/AVX2 helpers with differential tests | string files, `libjs/libregex`, `libjs/base64_codec.v`, compression | M | Medium | Low | 3 |
| Superinstructions | V8/Sparkplug call builtins; QuickJS compact opcodes | Fuse common bytecode pairs | `libjs/bytecode_generator.v`, `libjs/vm.v` | S | Low-Medium | Low | 2 |
| Allocation reduction | Sparkplug-compatible frames; JSC structures | Reduce arguments, environment and iterator-result allocations guided by counters | `libjs/call_argument_workspace.v`, `libjs/native_tier.v` counters | M | Medium | Low | 2 |
| GC and allocator tuning | V8 generational GC; JSC concurrent GC | Arena/prealloc tuning, allocation ownership | `libgc`, `memorymgmt` | M | Low-Medium | Medium | 4 |

Watchpoint hook detail: ordinary mutations funnel through the spec internal
methods in `libjs/object.v`: `internal_define_own_property` (line 643),
`internal_set_prototype_of` (line 456) and `delete_property_or_throw`
(line 1022). `ArrayObject`, `TypedArray`, `ArgumentsObject` and the proxy paths
override or route through these, so the invalidation hook must cover each
override, not only the ordinary object path. `shaped_property_write.v` is a
native write hint, not the general funnel. `Realm` already retains intrinsic
identities independent of user mutation (for example
`array_prototype_values` and `function_prototype_has_instance` in
`libjs/realm.v`), which the epoch guard can build on.

Property hints already cover part of the inline-cache row:
`libjs/property_hints.v` keeps one slot per instruction for the own-property
position, the direct prototype's position for inherited data properties,
accessor dispatch, and an adding hint for writes. Phase 2 should therefore
classify what remains uncached - call-target selection, keyed/element reads,
arithmetic feedback, and native-tier consumption - instead of
re-implementing monomorphic load caches, and it needs a working profile to
rank them.

## 4. Ranked backlog

1. Phase 1: intrinsic epoch plus the first ten guarded fast paths. Mirrors the
   verified JSC watchpoint design, needs no new codegen tier, and exercises the
   existing native guards.
2. Phase 2: type feedback and monomorphic inline caches, then superinstructions
   and allocation reduction. This is the largest work item but benefits every
   workload.
3. Phase 3: SIMD in string, regex, base64 and array bulk paths. Low risk because
   every path keeps a scalar fallback.
4. Phase 4: startup snapshot and cache reuse.
5. Phase 5: JIT decision. If pursued, the copy-and-patch model (PEP 744) fits
   the existing build-time C compilation better than a hand-written optimizing
   compiler.

## 5. Measurement

Existing tooling to reuse:

- `tools/libjs_browser_bench.py` with `tools/libjs_string_loops_bench.html`
  for LibJS microbenchmark pages in a Vox bundle.
- `tools/benchmark_libjs_native.py` for HN script plus native DOM callbacks:
  fresh processes, alternating interpreter/native, at least seven pairs,
  input hashing and host-load recording.
- `tools/benchmark_libjs_revisit.py` for first/reopened initialization.
- `tools/js_engine_microbench.c` with `tools/compare_js_engine_microbench.sh`
  for JSC vs the V8 backend (macOS only).
- `sites/hacker_news_engine_benchmark.v` and `sites/reddit_engine_benchmark.v`.
- `NativeCodeActivity` in `libjs/native_tier.v` for fast/slow/interpreter step
  attribution.

Protocol for any number quoted in a report: fresh process per trial,
alternating control/candidate, at least seven complete pairs, binary and
inputs pinned by hash, host CPU count/load/timestamps recorded, modes covering
interpreter-only, cold native cache and warm native cache under default GC and
`-gc none`. No claim from a single run and no comparison across hosts.

Baseline status, 2026-12-16, Windows host, V 0.5.3, default GC,
interpreter only (native tier not enabled): `libjs/engine_microbench_test.v`
(env-guarded by `VOX_ENGINE_BENCH=1`, adapted from
`tools/js_engine_microbench.c`) reports median-of-three run times in
milliseconds: objects 536, strings_regexp 627, json 95, sort_closures 619,
classes_maps 587, parse_compile 254. VM creation took 2-3 ms and parsing was
below 1 ms for every workload, and all six workloads executed. These are
engine-level numbers on one host, not browser, DOM or JavaScriptCore
comparisons. The browser-level baseline remains deferred: this checkout has no
built bundle, so it runs after a build (MinGW and JavaScriptCore per
`docs/WINDOWS.md` on Windows, or the canonical macOS checkout). Numbers are
host-specific.

## 6. Non-goals

- A TurboFan-style optimizing compiler before feedback and inline caches exist.
- Pointer compression, which assumes a different heap and object model.
- A hand-written full JIT before the native tier is feedback-specialized.
- Replacing JavaScriptCore as the default engine.
- WebAssembly SIMD, which belongs to the `webassembly` package.
- Claiming JavaScript, DOM, site or performance parity from microbenchmarks.

## 7. Phase 1 design sketch: intrinsic watchpoints

### Constraint that shapes the design

Native cache entries contain code and layout only, never realm pointers or
values (`libjs/native_tier.v`, header comment). Cached native code therefore
cannot embed an intrinsic epoch or a realm intrinsic pointer: those values
differ per realm and per run. The epoch is useful for mutable per-realm hint
tables (interpreter hints and executable hints), while guards inside cached
code must load identities from the invocation's realm at run time.

### Realm state

- `intrinsic_epoch u64`, bumped once per mutation round.
- A registry of intrinsic object pointers, so a mutation can decide whether the
  target is an intrinsic prototype or constructor.
- Optional later refinement: per-group dirty bits if the single epoch
  invalidates too often in practice.

### Invalidation hook

Ordinary mutations go through the spec internal methods in `libjs/object.v`:
`internal_define_own_property` (line 643), `internal_set_prototype_of`
(line 456) and `delete_property_or_throw` (line 1022). Overrides must be
covered too: `ArrayObject.internal_define_own_property`
(`libjs/array_object.v`, line 222), `TypedArray` (`libjs/typed_array.v`,
line 206), `ArgumentsObject` (`libjs/arguments_object.v`, line 44) and the
proxy paths. Also cover integrity-level changes (freeze/seal) and any direct
prototype field writes that bypass the internal method.

### Guard tuple

A per-executable intrinsic hint stores: epoch snapshot, method identity,
receiver prototype identity and receiver kind. A hit requires all of them to
match; any mismatch falls through to the generic instruction sequence. The
fast path calls the existing V builtin implementation directly, preserving
`this` coercion, argument order and exceptions.

### First targets

`Array.prototype.push`, `pop`, `map`, `forEach`, `filter`, `slice`, `join`;
`String.prototype.charCodeAt` and `slice`; `Function.prototype.call`; plus
`length` reads. These match the existing microbench workloads
(`tools/js_engine_microbench.c`) and common page code.

### Test matrix

Prototype replacement, accessor installation, deletion, `setPrototypeOf` on
the intrinsic and on the receiver, subclasses, cross-realm receivers,
array-likes through `.call`, proxy receivers, frozen prototypes,
`Symbol.iterator` mutation, and a callback that mutates the prototype being
executed (`map` inside `map`).

### Acceptance

Observable results identical to the generic path and to JavaScriptCore on the
same cases; counters show guard hits on the benchmark corpus; no regression in
interpreter-only, cold-cache or warm-cache modes.

### Status 2026-12-16

Implemented in the working tree: `intrinsic_epoch` and the watch list on `VM`,
`Array.prototype` registered at realm setup, invalidation hooks in
`internal_define_own_property`, `internal_set`, `setPrototypeOf` and delete, and
`guarded_array_push` wired into the interpreter property read with a hit
counter. `libjs/intrinsic_epoch_test.v` proves hit and rejection cases.

Engine microbench, seven paired guard-on/guard-off trials per workload in one
process: guard hits are exact (210,000 in `sort_closures`, 7,000 in `json`,
zero elsewhere), but pair win counts do not separate from noise -
`sort_closures` won 4/7 with hits while zero-hit `classes_maps` won 5/7 - so no
speed claim is made, and the read-path wiring was reverted. The guard primitive
and its tests remain. A quiet measurement host is required before further
micro-optimization; this result redirects effort to Phase 2 inline caches.
V's `-profile` build of this module fails on `$embed_file` consts
(`embed_file.EmbedFileData.to_bytes` is unknown in that mode), so
function-level profiling needs a different V revision or host before it can
direct Phase 2.

## 9. Dispatch fusion results

Two peephole fusions in the interpreter dispatch loop, both charging the
skipped instruction's budget and both toggleable:

- Compare-and-branch: a numeric `less_than` immediately followed by
  `jump_if_false` on its result (`VOX_LIBJS_FUSE_COMPARE_BRANCHES`).
- Loop tail: `increment`/`decrement` followed by the unconditional back edge
  (`VOX_LIBJS_FUSE_INCREMENT_JUMP`).

The test-only opcode-pair counter (`libjs/execution_profile.v`, dumped by
`libjs/engine_microbench_test.v`) proves each fused jump is no longer
dispatched. Per workload, `less_than->jump_if_false` (2,800,014 in objects;
420,014 in sort_closures; 700,014 in classes_maps; 140,014 in strings_regexp;
14,014 in parse_compile) and `increment->jump` (2,800,000; 420,000; 140,000;
14,042; 14,000) move to their successor pairs.
`libjs/dispatch_fusion_test.v` proves fused and unfused dispatch produce
identical outcomes under instruction budgets from 1 to 1024 and unlimited, and
the semantic corpus covers 69 cases including the loop shapes.

Wall-time effect is unmeasured: paired win counts stayed at 3-4/7 on this host.
Native-tier suites cannot run on Windows because they invoke `/usr/bin/clang`. Nine ordinary mutation routes (set,
defineProperty, Reflect.defineProperty, delete, setPrototypeOf, index write,
Object.assign, length write, freeze) are covered by
`test_every_intrinsic_mutation_route_invalidates`; the length route exposed a
direct array-length shortcut in `reference.v` that bypassed the epoch, now
hooked. The native shaped-write hint (`shaped_property_write.v`) now carries the
VM and invalidates watched intrinsics before its direct write, closing the last
known bypass; it still rejects ArrayObject exotics as well.

## 8. Preliminary JIT and AOT memo

- Ahead-of-time compilation of page script is not possible: the source arrives
  at run time. AOT here means engine startup (intrinsic snapshot) and code
  cache reuse, both Phase 4.
- The native C tier is already a runtime compiler. Its limits are compile
  latency (a clang invocation) and the absence of type feedback, not the lack
  of a code generator.
- Recommendation: do not start a new JIT before Phase 2 feedback exists. Then
  evaluate a copy-and-patch design (PEP 744 model) whose stencils are compiled
  from C at build time, because that fits this repository's build pipeline far
  better than a hand-written optimizing compiler.
- Prerequisites for any tier-up decision: loop OSR support (whether the native
  tier can re-enter a running function is unverified), guard side exits, and a
  deoptimization path that never patches shared cached code in place.
