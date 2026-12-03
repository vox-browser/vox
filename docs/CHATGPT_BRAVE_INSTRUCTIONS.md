# ChatGPT instruction comparison

## Compiled LibJS call operands on December 4, 2026

The active cold and warm diagnostics used parallel production
executable `98d4d9206986696712f2f89e1d8f56922991dbd21a59ccda1cd6dc15990e6a68`.
Both matched the archive content and exact 1× PNG. The warm
stack sample showed nested compiled calls passing through
`native_slow_step` and `execute_native_dynamic`. That process executed
391,805 compiled entries, 13,738,470 direct steps and 4,174,125 VM
helper steps. The cold browser and its guard exited zero. The warm
browser exited zero, and its diagnostic and guard exited 1 because
one cache miss failed the strict compiler-disabled reuse check.

Commit `190759744` makes the bulk native runner use a call row with resolved operand
slots for the callee, receiver and result. A compiler-validated
executable can use the row to enter the VM's existing call
implementation without the generic native opcode dispatcher.
The helper preserves execution-budget charging, live frame bounds,
argument ownership and exception targets. Mutable executables and
`VOX_LIBJS_NATIVE_CALL_PLANS=0` keep the generic dispatcher.
The call remains a VM helper in the counters. It does not add a
direct native operation to the reported coverage.

Seven alternating pairs used one staged `-prod -prealloc -gc none`
executable with the same compiled call loop. Each timed run called
the same JavaScript method 320,000 times and checked the result
51,202,720,000. Separate eligibility checks verified 258 compiled
entries and 2,834 direct steps in both modes, and 257 call plans with
the new path enabled. Median retired process instructions fell from
**1,521,982,087** to **1,500,674,523** (1.40%). All pairs and the guard
exited zero. The 18-CPU host was busy during the fixture, with
one-minute load above 80 near the end. The result is a component
measurement.

The focused bulk-function, arm64, invocation storage and dynamic
dispatch tests used V `0.5.2 3c6a222`, `-enable-globals` and
`-memory-limit 10G`. They passed in default GC, `-gc none`, and
staged `-prealloc -gc none -d vox_js_heap` with allocation poisoning,
including the generic-call control. The new test checks receiver
values, non-callable errors, thrown-object identity, and revocation
of compiler ownership. The existing suite also checks exact budgets
and generator suspension. The first manually linked test and
component attempt forgot to enable the installed tier. The corrected
runs exercised compiled calls. All 40 selected observer tests passed.
The exact AST corpus exited 1 with 99 passes and the existing
`classes.js` mismatch.

### Cold launch comparison against Brave

The 33-unit parallel production Vox executable SHA-256 was
`8b04301882778594aa6797eb14e2a8b7f49c6444eaa46211f4aafae67f35e804`.
The verified input revision was `190759744` and
the input digest was `102b1108a1a83606135ed7caecd3cd10576e430bf0be8fae5acea72701c8e5cf`.
Brave executable SHA-256 was `16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`.
Brave framework SHA-256 was `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
Archive manifest SHA-256 was `7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`.
Reference PNG SHA-256 was `6e81a153394cf640168483ae1979025df0271c4886a6f44e83792d548106028e`.
The packaged LibJS runner SHA-256 was `e6fc4c7a8389b5e0127f7ab9af71b900eaffd0d2a5f6e3db699bbc0f47acdd48`.

Fresh private profiles and caches replayed the sealed original author
scripts at an unfocused 1024×768 viewport at 2× with a five-second
settle. The exclusive coalition scope starts with browser launch.
Vox ends at PNG encoding. Brave brackets capture and delivery to
CDP. OS filesystem and shader caches were retained.

| Pair | Vox candidate | Brave lower–upper | Vox bodies | Checks |
| --- | ---: | ---: | ---: | --- |
| 1 | 30,384,459,334 | 17,048,099,859–17,063,478,365 | 5528 | Passed |
| 2 | 30,720,382,484 | 16,804,839,175–16,817,631,475 | 6302 | Passed |
| 3 | 32,336,355,971 | 16,829,766,456–16,874,691,239 | 6550 | Passed |
| 4 | 30,720,142,037 | 16,864,926,292–16,867,276,641 | 6556 | Passed |
| 5 | 31,707,058,731 | 16,842,401,762–16,843,927,254 | 6552 | Passed |
| 6 | 30,810,830,271 | 17,025,981,966–17,026,833,638 | 4889 | Passed |
| 7 | 30,431,612,918 | 16,932,184,482–16,948,428,014 | 5023 | Passed |

All seven pairs passed content, exact pixels, ownership and browser exits.
Every Vox capture compiled in-process with zero external compiler invocations.
Admitted medians were **30,720,382,484** for candidate Vox and **16,864,926,292**
for the Brave lower bound.
The conservative highest candidate over lowest comparison count was 1.9242×.
The comparison did not meet the performance target.
One-minute host load ranged from 9.81 to 15.64.
The guard adopted 53 processes, sampled
876,265,472 bytes peak RSS and returned the comparator's exit
1.

### Native execution and live chat

The headless smoke and separate archive replays used production
executable `a7b11d8ad61fe23aa4afdd2915b26679978d7f9986f6c6a72769f0908b2c0e4f`
with shared source revision `e8e5258a0`. The smoke exited zero.
The cold diagnostic installed 11,436 compiled bodies across 144
in-process batches. It executed 13,198 compiled entries, 207,530
direct steps and 4,331 planned calls. A fresh process over its
cache with the external compiler disabled reopened 4,395 compiled
bodies with zero misses or new compilation. It executed 391,779
compiled entries, 13,737,866 direct steps and 683,213 planned
calls. Both archive processes matched the active 1× content and
reference pixels with JavaScriptCore uninitialized. Both browsers
and guards exited zero.

Live guest chat submitted “Reply with exactly hello” through native
keyboard events and displayed the prompt and “hello” in visible
conversation rows on the same production executable. LibJS ran
552,188 compiled entries, 21,939,820 direct steps and 993,224 planned
calls. JavaScriptCore remained uninitialized. The final native audit
reported no errors. The browser and guard exited zero.

### Matched cold Vox call dispatch

The 33-unit parallel production Vox executable SHA-256 was
`8b04301882778594aa6797eb14e2a8b7f49c6444eaa46211f4aafae67f35e804`.
The verified input revision was `190759744` and
the input digest was `102b1108a1a83606135ed7caecd3cd10576e430bf0be8fae5acea72701c8e5cf`.

Both columns use the same Vox executable, workload and launch-to-PNG
scope. The control uses `VOX_LIBJS_NATIVE_CALL_PLANS=0`.

| Pair | Vox candidate | Vox control | Candidate bodies | Control bodies | Checks |
| --- | ---: | ---: | ---: | ---: | --- |
| 1 | 31,104,956,277 | 30,793,369,196 | 6297 | 6697 | Passed |
| 2 | 29,535,748,848 | 31,129,720,310 | 3991 | 6044 | Passed |
| 3 | 30,731,667,172 | 30,170,889,217 | 4122 | 4255 | Passed |
| 4 | 29,630,987,795 | 29,650,708,959 | 4889 | 4507 | Passed |

4 of 4 pairs passed content, pixels and ownership.
Admitted medians were **30,181,327,483.5** for candidate Vox and **30,482,129,206.5**
for the Vox control.
The conservative highest candidate over lowest comparison count was 1.0490×.
The observed median change was -0.99%.
The measured ranges overlapped, so no whole-page optimization credit is claimed.
One-minute host load ranged from 9.07 to 13.38.
The guard adopted 16 processes, sampled
786,300,928 bytes peak RSS and returned the comparator's exit
1.

### Matched warm Vox call dispatch

The 33-unit parallel production Vox executable SHA-256 was
`a7b11d8ad61fe23aa4afdd2915b26679978d7f9986f6c6a72769f0908b2c0e4f`.
The verified input revision was `e8e5258a0` and
the input digest was `7f1df5b7ec4eab4da29d41791c2b8270142b1c27120036db8c271f41365e6d31`.

Both columns use the same Vox executable, workload and launch-to-PNG
scope. The control uses `VOX_LIBJS_NATIVE_CALL_PLANS=0`.
Each process used a private copy of the same 454-file native and
bytecode cache, with the external compiler disabled. Seed manifest
SHA-256 was `03852436f369a948423b45a3c40dcc195d2d60971e9cff62633cd36c1be795e3`.

| Pair | Vox candidate | Vox control | Candidate hits | Control hits | Checks |
| --- | ---: | ---: | ---: | ---: | --- |
| 1 | 25,912,975,087 | 25,880,741,392 | 4395 | 4395 | Passed |
| 2 | 25,852,606,602 | 25,892,989,718 | 4395 | 4395 | Passed |
| 3 | 26,028,689,054 | 25,623,402,575 | 4397 | 4395 | Passed |
| 4 | 27,077,079,679 | 25,968,519,338 | 4396 | 4395 | Nine native misses |

Three of four pairs passed content, exact pixels, ownership and the
strict native-cache check. The fourth candidate browser exited zero
and passed ownership. The observer rejected it after nine native
misses led to a failed request to the deliberately disabled compiler.
The cohort is incomplete. The other three pairs are descriptive.
Admitted medians were **25,912,975,087** for candidate Vox and **25,880,741,392**
for the Vox control.
The conservative highest candidate over lowest comparison count was 1.0158×.
The observed median change was +0.12%.
The measured ranges overlapped, so no whole-page optimization credit is claimed.
One-minute host load ranged from 7.82 to 10.23.
The guard adopted 16 processes, sampled
631,554,048 bytes peak RSS and returned the comparator's exit
1.

Both compiler policies stay available. The planned path remains enabled
based on the isolated compiled-call improvement. The whole-page ranges
overlap and the 5,000,000-instruction broad-check cadence is unchanged.

## Native batch preparation and site warmup on December 4, 2026

A cold active replay on the previous parallel production bundle matched
the reference and content. It installed 135 in-process batches with
11,596 bodies and no external compiler calls, then reported 2,594
compiled entries and 271,344 direct steps at capture. A separate stack
sample recorded 595 main-thread observations. Batch selection was visible
on the main thread, and the generated runner preamble appeared on the
preparation path.

Commit `368dc59db` narrows the pending-key sort to the prefix buckets
that can contribute to the next 128-body batch. It retains the entire
last bucket, preserving exact key order and the existing bytecode-size
limit. Commit `013cbc030` retains the packaged runner header and its
ABI-derived paths for reuse across batches. It still checks that each
asset exists when used. The focused header test checks the exact source
and filenames as well as asset removal.

Each component row reports the median of seven alternating staged
production pairs. The sort fixture verified identical ordered batches
and counts. The header fixture prepared 180 batches per trial and
verified identical output bytes and computed filenames. It used
packaged path markers to isolate preparation. The production browser
checks exercised the mapped runner separately.

| Fixture | Control instructions | Candidate instructions | Reduction |
| --- | ---: | ---: | ---: |
| Drain 4,096 pending keys | 63,269,117 | 19,663,123 | 68.92% |
| Drain 8,192 keys with interleaved arrivals | 126,695,934 | 44,127,084 | 65.17% |
| Prepare 180 batches of 16 bodies | 434,543,683 | 315,190,579 | 27.47% |
| Prepare 180 batches of 128 bodies | 550,358,626 | 444,877,672 | 19.17% |

Both component guards and all measured processes exited zero. The
one-minute load reached 46.02 on the 18-CPU host during the header
fixture. The measurements are retired instructions on the running
processes.

The site warmup test exposed a readiness failure with both sort
policies. A site marker could refer to code published under a batch
receipt while the readiness scan only recognized per-function records.
Commit `e2515eb06` reads both formats and verifies that the selected
native library exists. The regression covers overlapping receipts and
a missing library. The detached compiler also releases the complete
mapping after publication. Explicit LibJS measurements continue to
select LibJS from launch. The separate automatic warmup check allows
the initial visit to use JavaScriptCore by design.

Focused checks used V `0.5.2 3c6a222`, `-enable-globals` and
`-memory-limit 10G` under the 3 GiB guard. The batch selection,
startup, native bindings, compiler, completion, receipt and site
queue tests passed in default GC, `-gc none` and staged
`-prealloc -gc none -d vox_js_heap` with arena and retired-heap
poisoning. Site warmup passed in all three modes with both receipt
formats after the fix. The exact AST corpus exited 1 with 99 passes
and the existing `classes.js` difference.

### Cold launch comparison against Brave

The benchmark used the 33-unit parallel `-prod` production bundle.
Its executable SHA-256 was
`fec7f2affbf1369ad54628d6c907d55ddb350635644dbaf50ba29a1521b8ecc5`.
The verified build inputs reached `deb387d04`
and included other shared checkout changes. The input digest was
`d8d7f304a72955b1570ad394d8e673d2a88465e56944e2ab534d4aba666e5e84`.
Brave's executable and framework were
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
The packaged LibJS runner was
`1b6c5a883d806ae575e65892777e2e8cf1179417dea3819a07d2058ce424a1df`.
The archive manifest and pixel reference were
`7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`
and `6e81a153394cf640168483ae1979025df0271c4886a6f44e83792d548106028e`.

Seven alternating fresh-process pairs used the original author scripts,
the unfocused 1024×768 viewport at 2×, a five-second settle and fresh
private profiles and caches. OS filesystem and shader caches were
retained. Both counters start at exclusive resource-coalition creation.
Vox ends when it encodes the PNG. Brave's bounds bracket encoding and
delivery to CDP. Every pair passed content, exact pixels, browser exits
and process ownership. Every Vox capture compiled JavaScript in-process
with zero external compiler invocations.

| Pair | Vox launch | Brave launch lower–upper | Compiled bodies |
| --- | ---: | ---: | ---: |
| 1 | 30,670,847,376 | 61,465,694,907–61,505,730,722 | 4,376 |
| 2 | 30,248,532,677 | 16,861,494,159–16,872,299,684 | 5,147 |
| 3 | 30,533,568,013 | 16,821,206,936–16,846,721,180 | 5,400 |
| 4 | 30,049,968,549 | 16,861,562,817–16,889,985,688 | 4,378 |
| 5 | 30,372,611,176 | 16,804,665,639–16,835,570,903 | 4,891 |
| 6 | 31,588,476,210 | 16,848,280,488–16,855,712,591 | 5,913 |
| 7 | 30,364,120,985 | 16,756,260,204–16,783,572,344 | 5,289 |

Vox's median was **30,372,611,176** instructions and
Brave's median lower bound was **16,848,280,488**.
The conservative ratio was **1.8852×**.
The first Brave trial retired over 61 billion instructions. Its inputs,
content, pixels and ownership passed, and it remains in the cohort.
The 52-process adoption check passed and peak
sampled RSS was 1,429,700,608 bytes. Host one-minute loads
ranged from 8.52 to 10.36. The comparator and guard
exited 1 because the performance gate remained unmet.

### Native execution and warmup

The guarded explicit LibJS production smoke exited zero. A separate
cold archive replay and a fresh process over its cache passed the
active 1× content and exact pixel checks with JavaScriptCore
uninitialized. The cold process compiled 11,054 bodies in 127 mapped
batches and executed 3,681 compiled entries and 264,973 direct steps.
The revisit reopened 4,397 compiled bodies with the external compiler
disabled and zero misses or new compilation. It ran 391,869 compiled
entries and 13,740,447 direct steps. Both browsers and guards exited
zero.

With automatic site warmup enabled, a loopback fixture published a
ready marker on the initial JavaScriptCore visit. A fresh browser at
the same URL selected LibJS and reopened two compiled script bodies.
It executed 13 compiled entries and 708 direct steps and produced the
same result and identical document PNG. Two other bodies missed the
cache and a compile request failed under the deliberately disabled
external compiler. The fixture verifies the engine transition and
reuse of the ready script. Both browsers and the guard exited zero.

### Live guest chat

A fresh guest process used the configured connection to submit a
prompt through native key events. It displayed the prompt and “hello”
in conversation rows with nonzero layout sizes. The site's current
rows exposed `data-message-role`, which the native observer used to
confirm the reply. LibJS executed 598,705 compiled entries and
14,921,950 direct steps with JavaScriptCore uninitialized. The reply
audit reported no native errors. The browser and guard exited zero.

### Matched Vox compiler policies

Four cold alternating pairs used the identical author scripts, capture
boundaries and viewport. Both sides ran the same 33-unit Vox executable
`98d4d9206986696712f2f89e1d8f56922991dbd21a59ccda1cd6dc15990e6a68`.
The control set `VOX_LIBJS_NATIVE_SORT_ALL_PENDING=1` and
`VOX_LIBJS_REGENERATE_PACKAGED_PREAMBLE=1`. The candidate used the
new compiler policies. Both used empty browser and native caches and
compiled without invoking the external compiler. All eight browser
exits, content and exact pixel checks, and ownership audits passed.

| Pair | Control instructions | Candidate instructions | Control bodies | Candidate bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 30,469,836,421 | 31,074,269,407 | 4,386 | 9,054 |
| 2 | 30,054,018,401 | 30,512,755,812 | 5,146 | 5,275 |
| 3 | 30,094,636,822 | 30,687,389,730 | 4,758 | 5,655 |
| 4 | 30,500,283,534 | 30,702,440,937 | 4,892 | 4,632 |

The median rose from **30,282,236,621.5** to **30,694,915,333.5** instructions
(1.36% higher). The candidate finished more native bodies
before PNG encoding in three of four pairs. It finished fewer bodies
in the fourth pair, which also measured higher. The component savings
did not translate to a page saving in this cohort. The guard adopted
16 processes and sampled 772,210,688
bytes peak RSS. The guard returned the diagnostic comparator's exit 1.
Host one-minute loads ranged from 8.14 to 10.06.

A second diagnostic enabled one change at a time against the
same two-control settings with the same executable SHA-256
`98d4d9206986696712f2f89e1d8f56922991dbd21a59ccda1cd6dc15990e6a68`.
All eight browser exits, content and exact pixel checks, and ownership
audits passed. Each optimization had one higher and one lower
instruction count. This small follow-up did not isolate a consistent
page effect. Both changes remain enabled based on their exact-output
component savings. Neither receives whole-page optimization credit.

| Pair | Enabled change | Control instructions | Candidate instructions | Control bodies | Candidate bodies |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | Fewer sorted keys | 29,974,067,824 | 30,311,866,655 | 4,503 | 5,143 |
| 2 | Fewer sorted keys | 29,908,296,611 | 29,507,081,753 | 4,633 | 3,867 |
| 3 | Runner header reuse | 29,752,961,221 | 29,711,359,381 | 3,750 | 3,868 |
| 4 | Runner header reuse | 29,440,501,119 | 29,618,424,829 | 3,868 | 3,992 |

The guard adopted 16 processes, sampled
768,327,680 bytes peak RSS and returned the diagnostic
comparator's exit 1. One-minute host loads were 5.18 to 6.86.
All 46 focused observer and diagnostic tool tests passed under the guard.
The 5,000,000-instruction broad-check cadence remains unchanged.

### Runtime profile after the comparison

A separate active 1× replay on the same executable passed the archive
content and exact pixel checks and exited zero under the guard. It
sampled the browser main thread through PNG encoding with
`VOX_PROFILE_INSTRUCTIONS=1`,
`VOX_DIAGNOSTIC_LOAD_STAGES=1` and
`VOX_DIAGNOSTIC_THREAD_LOAD_STAGES=1`.
The summary needed the browser PID because stages from another
process were present. The run inherited a nonexclusive coalition,
so only the main-thread counters are used here.

The instrumented main thread retired 41,585,199,185 instructions.
The exclusive counters reported 5,316,745,444 in 519 Promise jobs,
3,989,372,091 in 42 author-queued microtasks, 2,515,808,100 in seven
LibJS heap collections and 2,175,743,823 in executable preparation.
One Promise job accounted for 2,171,510,107 exclusive instructions.
The 3,724,040,450 instructions in platform timer delivery include
callback work that lacked a more specific stage. This instrumented,
longer observation identifies runtime hotspots.

## LibJS call frames and warm native lookup on December 4, 2026

### Profile and matched components

Fresh cold and warm replays on the 33-unit production executable
`090ead5be049b0032104a37a3f8f132e00409bc87564bd365395c4f4f59f2713`
passed the active 1× content and exact pixel checks. The one-second
cold and warm stack samples collected 685 and 659 main-thread
observations, respectively. Frame initialization spent samples on
per-slot V array stores, and the warm sample had 17 leaves in
SHA-256 compression. Nine of those were under encoding a
native lookup index key, including four while learning an entry.

Commit `369bf545d` uses the bounded bulk copy from reused frames to
initialize newly prepared frames. The first ordinary store still
checks the backing array. The overlap fallback still copies forward.
In staged production mode, seven alternating pairs of 600,000
initializations with a recycled value buffer checked each result and the reserved
register. A separate compiled-call fixture called the same native
entry 320,000 times and verified 1,280,000 direct steps.

| Fixture | Control instructions | Candidate instructions | Change |
| --- | ---: | ---: | ---: |
| Six constants | 272,437,941 | 104,411,297 | −61.68% |
| 64 constants | 1,351,397,470 | 170,419,936 | −87.39% |
| Compiled calls after frame initialization change | 2,539,027,977 | 2,539,433,737 | +0.016% |
| Same-build compiled calls with one outer heap scope | 2,540,389,958 | 2,513,941,478 | −1.04% |

Commit `f9576b7c7` keeps the heap active across nested bytecode calls in the
same VM and finishes at the outer entry's existing checkpoint.
The same-binary control `VOX_LIBJS_ENTER_EVERY_FRAME_HEAP=1`
performs the previous per-frame entry and exit. The compiled fixture
used identical JavaScript and native execution counts in all pairs.
All component processes and guards exited zero.

Commit `23e7ba927` passes the already encoded lookup key from an
index miss to cache learning. An empty index still encodes once when
learning succeeds. An index hit still verifies the actual native
artifact through the existing load path. The same-build control
`VOX_LIBJS_REHASH_LEARNED_LOOKUP_KEYS=1` repeats the encoding.
The three-entry cache fixture encoded three keys with reuse and
five with the control, and a later process loaded the same index
with three hits and an unchanged file.

Focused regressions used V `0.5.2 3c6a222`, `-enable-globals`
and `-memory-limit 10G` in default GC, no-GC and staged
`-prealloc -gc none -d vox_js_heap` with arena and retired-heap
poisoning. The overlapping constant copy, execution context, native
frame, native index, cache workspace, native entry, promise budget,
thrown value, async and generator regressions passed under the guard.
The nested return and throw also passed with a 4 KiB allocation
trigger under each heap policy.
The separate exact AST comparison passed 99 of 100 cases with the
existing `classes.js` difference.

### Production execution

The 33-unit parallel production executable SHA-256 was `cc2376a07ec266b8b9daea4a4ae1a00fdd888561c92ab704941657a2a7655d12`.
The explicit LibJS headless smoke passed. The two active 1× replays
matched the unchanged reference and content with JavaScriptCore
uninitialized. The cold and trained-cache browsers and their guards exited zero.
The first compiler-disabled visit matched the reference and reopened
4,394 compiled bodies. Nine misses led to a compile attempt, which
the disabled compiler rejected. Two visits with the configured compiler
then had zero misses or new compilations. A repeat with the compiler
disabled still had nine misses and failed the strict reuse check.
Cold replay ran 1,520 compiled entries and 262,776 direct steps.
It recorded 0 native cache hits, 4,407
misses, 10,441 compiled bodies, and
0 lookup key encodings.
Fresh trained-cache process ran 391,779 compiled entries and 13,737,876 direct steps.
It reopened 4,395 compiled bodies without a miss or new compilation,
and encoded 4,411 lookup keys. From separate fresh copies of the
completed seed, both policies then passed the strict compiler-disabled
check without a miss. Each reopened 4,395 bodies and matched active 1×
content and pixels. Reuse made 4,409 key encodings and executed 391,777
compiled calls and 13,737,846 direct steps. The rehash control made
8,803 key encodings and executed 391,681 compiled calls and 13,742,147
direct steps. Both browsers and guards exited zero.

### Cold launch comparison against Brave

Each browser launched fresh with private browser and native caches. The
sealed author scripts, unfocused 1024×768 viewport at 2× and five-second
settle stayed fixed. OS filesystem and shader caches were retained.
The exclusive coalitions count from launch. Vox ends at PNG encoding,
while the Brave interval brackets capture and receipt by the CDP driver.
The archive manifest was `7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`,
and the unchanged reference was `6e81a153394cf640168483ae1979025df0271c4886a6f44e83792d548106028e`.
Brave executable SHA-256 was `16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`.
Brave framework SHA-256 was `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
The bundled LibJS runner SHA-256 was `1b6c5a883d806ae575e65892777e2e8cf1179417dea3819a07d2058ce424a1df`.

| Pair | Vox launch | Brave launch lower–upper | Compiled bodies |
| --- | ---: | ---: | ---: |
| 1 | 30,491,023,978 | 17,427,382,271–17,446,664,121 | 6,182 |
| 2 | 32,146,231,221 | 17,276,387,203–17,299,662,394 | 5,922 |
| 3 | 30,560,697,660 | 16,936,014,240–16,949,607,010 | 4,631 |
| 4 | 31,209,997,929 | 16,835,945,443–16,855,881,067 | 4,124 |
| 5 | 29,843,229,153 | 16,872,778,466–16,878,628,796 | 3,349 |
| 6 | 29,507,096,948 | 16,761,177,985–16,770,988,029 | 3,992 |
| 7 | 29,923,025,628 | 17,032,232,010–17,033,393,710 | 4,507 |

The admitted medians were **30,491,023,978** for Vox and **16,936,014,240**
at Brave's lower bound. The highest admitted Vox upper bound divided
by the lowest admitted Brave lower bound was **1.9179×**.
All seven planned pairs passed full content, exact pixels,
browser exits and ownership. Every admitted Vox capture compiled
in-process with zero external compiler invocations.
The guard adopted 53 processes, sampled
864,813,056 bytes peak RSS and returned the
comparator's exit 1. One-minute host loads ranged from 9.18 to 24.99.
The performance target remains open.

### Warm comparison of lookup learning

The same Vox executable used 397 pinned seed files
with manifest SHA-256 `0ffc8455f3135d3391d1d80ceccdf1e24a364eec7c0f00906f290d5908cf4838`.
The seed contained native code and bytecode. Each run built its lookup
index from scratch. Each measured Vox process received a fresh copy of the
seed and the normal compiler setting. Each admitted pair must have zero
misses or new compilation. Four pairs alternated only the lookup key
policy while keeping the sealed launch-to-PNG workload.

| Pair | Rehash instructions | Reuse instructions | Rehash encodings | Reuse encodings |
| --- | ---: | ---: | ---: | ---: |
| 1 | 40,165,287,932 | 39,649,673,153 | 8,803 | 4,413 |
| 2 | 40,063,682,320 | 39,861,308,203 | 8,803 | 4,411 |
| 3 | 39,641,549,267 | 39,991,553,299 | 8,803 | 4,409 |
| 4 | 39,958,557,123 | 39,371,672,633 | 8,803 | 4,411 |

The median counts were 40,011,119,721.5 with rehashing and
39,755,490,678.0 with reuse (0.64% lower).
The runs learned 4,395–4,397 records each.
The measured ranges overlapped, leaving the whole-page saving unresolved
and the 5,000,000-instruction broad-check checkpoint unchanged.
All four planned pairs passed full content, exact pixels,
browser exits and ownership. The guard returned the four-pair
comparator's exit 1.

### Live guest chat

A fresh guest process submitted a prompt through native key events and
displayed “hello” with nonzero layout dimensions. LibJS executed
547,888 compiled entries and 19,169,525 direct steps
with JavaScriptCore uninitialized. The browser and guard exited zero.
The startup transport warning persisted.

## Native cache filename reuse and property reads on December 4, 2026

### Startup profile

The sealed ChatGPT homepage was replayed under LibJS on the 33-unit
parallel production executable
`566a597f342293472758edd44ea631cb776cd66b2b6eca1aebc7628c75a9d933`.
An instrumented run recorded its first three native batch completion
callbacks at **7,437,985,123**, **9,406,665,482**, and
**10,369,572,973** cumulative main-thread instructions. The next
callback arrived at **31,735,954,565**. The separate stack sample from
this process recorded 586 main-thread observations. Dispatch, the
collector's mark loop, the property-index classifier, and the
wide-property-hint policy were visible in the sample. Trace writes
and hardware-counter reads were visible too. In the longer traced
window, exclusive main-thread scopes recorded 5,410,216,494 instructions
in promise jobs, 4,088,770,169 in queued microtasks, 2,533,054,642 in
collections and 2,153,942,005 in executable preparation. These
instrumented counters include tracing overhead.

Separate active 1× cold observations on the same bundle compared the
standard early policy and its one-batch control. The standard observation
recorded 17,899 compiled calls and 578,269 direct steps. The one-batch
observation recorded 734 calls and 6,788 steps. Both loaded the same
uncached author scripts, compiled in-process, passed exact pixels and
content, and exited zero under the guard. The diagnostics have periodic
audits and a longer capture window. They establish native execution
and give no whole-page performance credit.

### Matched components

Commit `56a3af9bd` simplifies the digit-range test when a property
key might be an array index. The first prototype gave ordinary names
a separate fast path. It saved 6.29% on names and used 6.84%
more instructions for mixed keys, so the single-loop version was
retained. Commit `659e8679b` lets property reads use the shared ordinary
slot record when checking eligibility. It keeps the guards for virtual
array length and indices, proxy receivers, exotic slots and the
direct-read control.

Each row is the median of seven alternating staged production pairs under
the memory guard. The key fixtures compare 8,000,000 string conversions
and check the result checksum. Each property fixture executes 320,000
compiled calls and checks both specialization counts and the JavaScript
result. Every measured process and its guard exited zero.

| Fixture | Control instructions | Candidate instructions | Change |
| --- | ---: | ---: | ---: |
| Ordinary names | 120,013,197 | 120,017,288 | +0.003% |
| Mixed keys | 300,036,086 | 292,021,843 | −2.67% |
| Compiled own and inherited plain reads | 2,503,351,038 | 2,499,176,867 | −0.17% |
| Compiled mixed receivers | 2,492,902,826 | 2,489,821,889 | −0.12% |

Commit `582b1d741` memoizes the source filename digest used by the
persistent native cache and its lookup index. Each memo entry retains
its immutable source record. The normalized filename and the bytecode/frame
signature keep their existing encodings. Each component trial computed
24,000 keys per path, for grouped and interleaved visits to 12 source
records. The control and candidate generated identical ordered key
digests for both workloads. This fixture uses short executable bodies
and exercises the issuer of each cache key without filesystem I/O.

| Fixture | Control instructions | Candidate instructions | Reduction |
| --- | ---: | ---: | ---: |
| Grouped, persistent keys | 277,572,860 | 170,270,760 | 38.66% |
| Grouped, lookup-index keys | 234,338,443 | 126,595,572 | 45.98% |
| Interleaved, persistent keys | 277,965,087 | 170,348,707 | 38.72% |
| Interleaved, lookup-index keys | 234,986,863 | 126,693,009 | 46.09% |

Focused tests ran with V `0.5.2 3c6a222`,
`-enable-globals -memory-limit 10G`, default GC, `-gc none`
and the staged `-prealloc -gc none -d vox_js_heap` compiler with
arena and retired-heap poisoning. The property key, numeric key,
own/inherited hints, direct reads, native property reads, native
cache, startup batch, lookup index and workspace checks all passed.
The first lookup-index test compile generated invalid C for a local
named `index` in a compound assertion. Renaming the fixture's local
fixed the test, and the corrected checks exited zero in all three
memory modes. The exact AST corpus again passed 99 of 100 and
exited 1 on the existing `classes.js` difference.

### Production execution

The managed build started on `659e8679b` with the filename digest
change already in the checkout. Its receipt attested the same build
input hash at `582b1d741`. The running browser reported the new
filename-digest counters.

The cold browser recorded 1,585 compiled calls and 262,665 direct steps.
It computed filename digests for 295 source records while resolving 4,407
native cache misses. The first fresh-process revisit recorded 391,679
compiled calls and 13,742,395 direct steps. It hashed 283 source records
for the native cache and 295 for the lookup index, with 4,395 cache hits
and zero misses.
The revisit used `/usr/bin/false` as its compiler and performed no new
native compilation. Both replays passed active 1× content and exact
pixels with JavaScriptCore uninitialized. The explicit LibJS smoke,
both browsers and the three guards exited zero.

The next fresh process reopened 4,395 persisted lookup
records with 4,411 hits and hashed 299
source filenames for those lookups. It executed 391,779 compiled
calls and 13,738,102 direct steps. Its browser and guard
exited zero with exact content and pixels.

### Seven matched cold pairs against Brave

Vox executable SHA-256 `090ead5be049b0032104a37a3f8f132e00409bc87564bd365395c4f4f59f2713` used
33 parallel production C units.
The replay used original author scripts, fresh private browser and
native caches, five seconds of settling, the unfocused 1024×768
viewport at 2× and retained OS filesystem and shader caches.
The exclusive coalition counters start at launch. Vox ends at PNG
encoding. Brave brackets the capture command and PNG delivery.

The replay forwarded no requests outside the archive. The manifest and
reference PNG hashes were
`7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`
and `6e81a153394cf640168483ae1979025df0271c4886a6f44e83792d548106028e`.
Brave 158.1.100.59 used the executable and framework SHA-256 values
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
The Vox bulk runner hash was
`1b6c5a883d806ae575e65892777e2e8cf1179417dea3819a07d2058ce424a1df`.

The first attempt stopped before browser launch when the shared pixel
comparer aborted at reference preflight. The guarded rebuild of the
unchanged comparer reported zero differences for the sealed reference
and one for the one-pixel control.

| Pair | Vox launch | Brave launch lower–upper | Compiled bodies |
| --- | ---: | ---: | ---: |
| 1 | 30,110,417,068 | 16,816,943,659–16,844,954,414 | 3,866 |
| 2 | 30,044,759,284 | 16,771,528,028–16,783,888,680 | 3,880 |
| 3 | 29,989,348,891 | 16,797,063,412–16,808,965,857 | 3,755 |
| 4 | 29,485,110,194 | 16,784,280,002–16,815,710,915 | 3,740 |
| 5 | 29,918,715,375 | 16,791,099,231–16,801,768,670 | 3,733 |
| 6 | 29,844,613,155 | 16,893,191,000–16,916,841,973 | 3,747 |
| 7 | 29,508,685,450 | 16,784,181,443–16,799,956,248 | 3,741 |

Vox used a median **29,918,715,375** and Brave a
median lower bound of **16,791,099,231**.
The conservative ratio was **1.7953×**.
All 14 browser exits, content and exact pixel checks passed.
All seven pairs passed coalition ownership. Vox compiled in-process
in every pair with zero external compiler invocations.
Host loads ranged from 2.74 to 3.54. The guard adopted
54 processes and sampled 871,874,560 bytes peak RSS.
The guard and comparator exited 1 with the performance target unmet.
The measured endpoints also miss the 10% gate (`10 × 30,110,417,068 > 9 × 16,771,528,028`).

### Live guest chat

A fresh signed-out process submitted a prompt through native keyboard
input and displayed the completed “hello” reply at a nonzero layout size.
It executed 1,223,848 compiled calls and 37,835,246
direct steps with JavaScriptCore uninitialized. The startup transport
warning persisted. The browser and guard exited zero.

## LibJS cache writes, compiler metadata, and runtime hints on December 4, 2026

Commit `56b171d1a` writes the serialized bytecode and its operand-slot table in
one pass. The writer reserves both aligned regions together, clears
instruction padding, and fills slots in the output buffer. Commit
`85edf2762` writes pending records into spare space owned by the cache.
Records that outgrow the buffer still use the ordinary scratch writer.
A failed encoding leaves the previously published spans intact.
`VOX_LIBJS_CODE_CACHE_COPY_PENDING=1` selects the scratch-and-copy path.

The first component timed the writer with an existing output allocation.
The second timed appends to an initially empty pending buffer on the same
production-mode executable under both policies. The third timed actual
bytecode preparation for 1,500 unique functions in two synthetic bundles,
after parsing and installing their declarations. All timed processes
checked the encoded results. Each row uses seven alternating pairs and
reports median retired instructions on the calling thread.

| Component | Control | Candidate | Reduction |
| --- | ---: | ---: | ---: |
| Fused writer, 12 instructions per record | 262,163,301 | 194,480,712 | 25.82% |
| Fused writer, 128 instructions per record | 179,818,997 | 119,905,724 | 33.32% |
| Pending append, 12 instructions per record | 196,723,509 | 148,331,740 | 24.60% |
| Pending append, 128 instructions per record | 60,613,801 | 52,628,534 | 13.17% |
| Lexical prefilter, `var` declarations | 83,286,244 | 80,519,023 | 3.32% |
| Lexical prefilter, mixed declarations | 83,221,281 | 80,839,670 | 2.86% |

Commit `ec7596b44` skips the lexical register walk when the parser's
function scope has no `let` or `const` register candidates. The component
bundles emitted identical bytecode before and after the change. Focused
codec, operand-slot, cache, native-template and register regressions
passed with current V `0.5.2 3c6a222`, `-enable-globals -memory-limit 10G`,
default GC and `-gc none`. The staged production compiler also passed these
tests in preallocation with arena and retired-heap poisoning. The pending
writer regressions exercised both policies, buffer growth, failed writes
and file reload. The three AST corpus runs each passed 99 of 100 and
exited 1 on the existing `classes.js` difference. All three guarded
component comparisons exited zero.

### Cache write policy on the sealed homepage

The 33-unit parallel executable `f8c4750804f4514817d5af1e7bbe1bac8361b84e1aa6b5ee8894796b358e0c17`
contains both writer changes. A separate 10.5-second active 1× diagnostic
compared it with baseline
`0f8ecb57bb568cfacff77ff15b7ed05f42c62bbf5bf834f334701acda05e0850`
in the same build mode. The main-thread counters include tracing and the
longer capture interval. Both policies installed compiled entries
in-process and executed them. The three captured pages passed the original
content, bootstrap, and active 1× pixels with JavaScriptCore uninitialized.

| Instrumented run | Encode calls | Exclusive encode instructions | Compiled entries executed |
| --- | ---: | ---: | ---: |
| Baseline | 11,049 | 1,017,235,464 | 105,942 |
| Fused writer, scratch copy | 10,501 | 912,424,580 | 2,027 |
| Fused writer, spare buffer | 11,397 | 955,519,608 | 97,816 |

The first baseline attempt captured the page with the thread stage flags
unset. The repeated instrumentation run and both candidate runs exited
zero with their guards. The two candidate policies left the same 164
complete bytecode cache files with identical SHA-256 values. A fresh
candidate process reopened 4,395 native entries with the external
compiler disabled. It executed 391,777 compiled entries and 13,737,914
direct steps. Its content, pixels, browser exit and guard all passed.

Four same-binary, fresh-profile pairs switched only the pending writer.
The sealed authors' scripts, unfocused 1024×768 viewport at 2×, retained
reference, five-second settle and launch-to-encoded-PNG boundaries
matched the production comparison. Both columns are Vox coalition
counters.

| Pair | Spare buffer | Scratch copy |
| --- | ---: | ---: |
| 1 | 30,058,403,182 | 30,251,816,810 |
| 2 | 30,684,689,624 | 29,811,213,660 |
| 3 | 29,790,638,264 | 30,037,852,116 |
| 4 | 30,070,097,145 | 30,150,922,064 |

The medians were **30,064,250,163.5** and **30,094,387,090.0** instructions,
a 0.10% difference. Three of four pairs favored the spare-buffer path. All eight captures
passed content, exact pixels and ownership. Every browser kernel exit was zero.
The guard adopted 16 processes and sampled 766,328,832 bytes of peak RSS.
The comparison driver exited 1 on its diagnostic gate. The component
measurements isolate the encoding savings. The page comparison remains
within the run-to-run variation.

### Seven-pair Brave comparisons

All cohorts used the unchanged sealed homepage and its unfocused 1024×768
reference at 2×. Each trial started in a fresh browser process with a
private profile and native cache. The OS filesystem and shader caches were
retained. Both browsers used the five-second settle and exclusive coalition counters
since launch. Vox ends at encoding.
Brave's interval brackets PNG capture and CDP delivery. GPU and outside
service work stay outside the respective coalitions. Brave was version
158.1.100.59. The replay at the original origin had forwarding disabled.
The archive manifest SHA-256 was
`7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`
and the fixed PNG SHA-256 was
`6e81a153394cf640168483ae1979025df0271c4886a6f44e83792d548106028e`.
The pinned Brave executable and framework hashes were
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.

#### Fused and in-place writer

Executable SHA-256 `f8c4750804f4514817d5af1e7bbe1bac8361b84e1aa6b5ee8894796b358e0c17` used
33 parallel production C units.

| Pair | Vox launch | Brave launch lower–upper | Vox compiled bodies |
| --- | ---: | ---: | ---: |
| 1 | 30,133,846,847 | 16,786,815,095–16,801,318,946 | 3,738 |
| 2 | 30,310,025,749 | 16,781,464,810–16,782,596,594 | 3,861 |
| 3 | 30,355,140,035 | 16,791,505,611–16,813,644,223 | 3,860 |
| 4 | 29,931,546,717 | 16,828,042,890–16,867,241,903 | 3,606 |
| 5 | 29,849,113,447 | 16,770,839,940–16,788,728,031 | 3,991 |
| 6 | 29,616,367,839 | 16,740,923,017–16,748,964,221 | 3,737 |
| 7 | 30,099,893,065 | 16,784,733,683–16,807,820,017 | 3,883 |

The medians were **30,099,893,065** for Vox and
**16,784,733,683** for Brave's lower bound. The worst-case ratio was
**1.8132×**. All pairs passed ownership and all 14 captures passed
content and exact pixels. Browser kernel exits were zero, and all seven
Vox processes compiled in-process with zero external compiler invocations.
One-minute host loads ranged from 4.17 to 5.99. The guard adopted
55 processes and observed 862,617,600 bytes of peak RSS.
The guard and driver exited 1 because the performance target was unmet.

#### With the lexical scan prefilter

Executable SHA-256 `ae4a8ac1a762a65ea7488382f8aed4dd70214847bbefbcfac204e6281547d565` used
33 parallel production C units.

| Pair | Vox launch | Brave launch lower–upper | Vox compiled bodies |
| --- | ---: | ---: | ---: |
| 1 | 29,586,361,150 | 16,758,346,755–16,773,081,035 | 3,753 |
| 2 | 30,000,030,991 | 16,929,615,852–16,929,803,991 | 3,612 |
| 3 | 29,577,167,850 | 16,735,684,388–16,776,049,487 | 3,613 |
| 4 | 30,155,271,482 | 16,759,481,534–16,778,197,921 | 3,739 |
| 5 | 30,262,712,707 | 16,698,714,017–16,743,120,780 | 3,622 |
| 6 | 30,016,849,415 | 16,702,709,862–16,737,685,484 | 3,610 |
| 7 | 29,771,663,932 | 16,763,215,694–16,794,135,417 | 3,864 |

The medians were **30,000,030,991** for Vox and
**16,758,346,755** for Brave's lower bound. The worst-case ratio was
**1.8123×**. All pairs passed ownership and all 14 captures passed
content and exact pixels. Browser kernel exits were zero, and all seven
Vox processes compiled in-process with zero external compiler invocations.
One-minute host loads ranged from 3.54 to 6.19. The guard adopted
51 processes and observed 866,926,592 bytes of peak RSS.
The guard and driver exited 1 because the performance target was unmet.

#### Sharing register metadata with the call plan

Commit `7b2afdd62` publishes the parameter-and-var prefix of the finished
register table. The compiler skips cloning the list before adding lexical
bindings. The call plan still excludes lexical bindings, which the body
initializes. Matched production-mode compilation of the same 1,500-body
bundles returned identical bytes.

| Fixture | Separate list | Shared list | Instruction reduction |
| --- | ---: | ---: | ---: |
| `var` declarations | 80,480,195 | 79,695,355 | 0.98% |
| Mixed declarations | 80,852,917 | 80,121,690 | 0.90% |

The lexical-register, register-binding and call-plan tests passed under
default GC, no-GC and poisoned preallocation. The separate AST corpus
kept the existing `classes.js` mismatch. The following is the comparison
of this build with Brave.

#### Production comparison with the shared register table

Executable SHA-256 `5fdd01edfabf5c449a5e9d46e9696e72146358cd23a470df7956fade14338cfa` used
33 parallel production C units.

| Pair | Vox launch | Brave launch lower–upper | Vox compiled bodies |
| --- | ---: | ---: | ---: |
| 1 | 30,145,246,452 | 16,797,657,088–16,812,110,309 | 3,738 |
| 2 | 30,034,672,141 | 16,797,078,166–16,805,065,398 | 3,735 |
| 3 | 29,580,258,995 | 16,781,707,943–16,807,355,761 | 3,733 |
| 4 | 30,020,360,916 | 16,748,261,753–16,764,399,818 | 3,607 |
| 5 | 30,618,670,886 | 16,807,707,405–16,808,373,599 | 3,740 |
| 6 | 30,517,724,585 | 16,737,572,798–16,769,582,682 | 3,734 |
| 7 | 30,084,444,934 | 16,869,655,178–16,897,914,740 | 3,739 |

The medians were **30,084,444,934** for Vox and
**16,797,078,166** for Brave's lower bound. The worst-case ratio was
**1.8293×**. All pairs passed ownership and all 14 captures passed
content and exact pixels. Browser kernel exits were zero, and all seven
Vox processes compiled in-process with zero external compiler invocations.
One-minute host loads ranged from 3.09 to 3.99. The guard adopted
56 processes and observed 871,596,032 bytes of peak RSS.
The guard and driver exited 1 because the performance target was unmet.

The lexical-prefilter and shared-register builds both passed explicit
LibJS production smoke. In the active 1× diagnostic the lexical build
ran 2,043 native entries and 288,538 direct steps from a cold cache.
The shared-register build ran 27,027 native entries and 307,738 direct
steps. Reopening each build with the external compiler disabled loaded
4,395 bodies and executed 391,777 and 391,775 native entries, respectively.
All four browsers ran with JavaScriptCore uninitialized, matched content
and exact pixels and exited zero under the guard.

Fresh signed-out live visits on both builds submitted a prompt through
native key events. The prompt and “hello” reply had nonzero layout
dimensions on both visits. The lexical build recorded 963,292 compiled
entries and 25,980,515 direct steps. The shared-register build recorded
926,760 compiled entries and 24,650,077 direct steps. Both used LibJS
with JavaScriptCore uninitialized, logged the same initial transport
error, and exited zero with the guards.


#### Binding lookup and hint-table allocation

A separate cold stack sample on the lexical-prefilter build collected 554
main-thread stacks. The VM dispatch loop had 59 leaf samples, the collector
mark loop 38, and V array access 30. Of the mark-loop leaf samples, 35 were
under binding-hint allocation. This observation locates a collection and
does not estimate the total cost of allocating hint tables.

Commit `cf4e4c46e` compares names stored in a declarative binding hint
directly as UTF-16. Seven matched staged-production pairs of the same
7.5-million-probe fixture returned the same hit count and used median
**165,015,697** instructions compared with **172,507,094** (4.34% fewer).
Applying the same change to module-import hints used **197,518,556**
compared with **192,524,501** (2.59% more), so that path was restored.
The first standalone module probe needed an initialized module record and
execution context before it could measure a real import. The corrected
comparison and its guard exited zero. Binding-hint and native-binding-read
regressions passed in all three memory modes. The AST corpus passed 99 of
100 and exited 1 on the existing `classes.js` difference.

Commit `a9dadba4e` allocates the fixed-size integer tables for binding
and property hints as pointer-free storage and initializes the sentinels
with a single fill. A staged heap probe verified the allocation kind for
both tables and used `VOX_LIBJS_SCAN_INSTRUCTION_HINTS=1` on the same
executable to select scanned arrays. Seven alternating pairs allocated
and checked 160,000 tables per trial, with the same sentinel checksum.

| Slots per table | Scanned arrays | Pointer-free arrays | Reduction |
| --- | ---: | ---: | ---: |
| 16 | 105,588,309 | 69,641,973 | 34.04% |
| 128 | 349,905,081 | 135,453,474 | 61.29% |

The component includes allocation and initialization. It does not isolate
marking or estimate whole-page savings. Both 128-slot modes logged heap
growth with the collector's automatic collection disabled. The manual
collection regression verified that both tables still belonged to the
collected heap and retained independent values after collection.
Binding, property, native binding-read and native property-read tests
and guards exited zero in all three memory modes. The scanned control
also passed the staged binding tests. The AST run again exited 1 at
99 of 100 for the existing `classes.js` difference.

The published executable `465a05530e2854e4879393140c3d5ad68c678dec5ce5e6f2c70547287fee7f36`
passed the explicit LibJS headless smoke. Separate cold and fresh-process
replays passed the active 1× content and exact pixel checks with
JavaScriptCore uninitialized. The cold browser recorded 1,436 compiled
entries and 13,141 direct steps. The fresh process used `/usr/bin/false`
as its external compiler and reopened 4,395 bodies with zero cache misses
or new compilation, executing 391,779 compiled entries and 13,738,124
direct steps. The smoke, both browsers and all three guards exited zero.

#### Production comparison with direct binding checks and pointer-free tables

Executable SHA-256 `465a05530e2854e4879393140c3d5ad68c678dec5ce5e6f2c70547287fee7f36` used
33 parallel production C units. The bundled LibJS runner SHA-256 was
`1b6c5a883d806ae575e65892777e2e8cf1179417dea3819a07d2058ce424a1df`
and the bundled AVIF library SHA-256 was
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`.

| Pair | Vox launch | Brave launch lower–upper | Vox compiled bodies |
| --- | ---: | ---: | ---: |
| 1 | 30,011,487,077 | 16,763,082,109–16,777,970,656 | 3,610 |
| 2 | 30,013,033,265 | 16,808,231,112–16,808,986,714 | 3,737 |
| 3 | 29,531,383,383 | 16,762,130,542–16,780,789,147 | 3,613 |
| 4 | 30,009,590,915 | 16,764,313,310–16,772,916,215 | 3,604 |
| 5 | 30,121,597,047 | 16,737,419,694–16,764,340,247 | 3,481 |
| 6 | 29,964,928,182 | 16,791,948,737–16,806,498,165 | 3,604 |
| 7 | 30,074,080,080 | 16,748,892,712–16,756,791,790 | 3,609 |

The medians were **30,011,487,077** for Vox and
**16,763,082,109** for Brave's lower bound. The worst-case ratio was
**1.7997×**. All pairs passed ownership and all 14 captures passed
content and exact pixels. Browser kernel exits were zero, and all seven
Vox processes compiled in-process with zero external compiler invocations.
One-minute host loads ranged from 2.57 to 4.20. The guard adopted
51 processes and observed 865,763,328 bytes of peak RSS.
The guard and driver exited 1 because the performance target was unmet.

The seven exact endpoints also fail the repository’s 10% gate, since
`10 × 30,121,597,047 > 9 × 16,737,419,694`.

### Same-build hint-table comparison

Four alternating cold pairs on the same published executable toggled
only hint-table storage. Both columns are exclusive Vox launch-through-PNG
counts from the same archive, with a fresh browser profile and native cache.

| Pair | Scanned | Pointer-free |
| --- | ---: | ---: |
| 1 | 30,193,157,331 | 30,006,626,462 |
| 2 | 30,129,359,102 | 30,038,692,558 |
| 3 | 30,052,695,751 | 30,011,770,020 |
| 4 | 30,043,301,830 | 30,190,597,461 |

The medians were 30,091,027,426.5 with scanned tables and
30,025,231,289.0 with pointer-free tables (0.22% lower).
Three of the four pairs favored pointer-free storage.
All eight captures passed content, exact pixels and ownership, and
all browser kernel exits were zero.
One-minute host loads ranged from 2.89 to 3.53.
The guard adopted 16 processes, observed
756,924,416 bytes of peak RSS and completed with the
four-pair diagnostic comparator's exit 1.

The ranges overlap, so this cohort does not establish a whole-page
saving or advance the 5,000,000-instruction broad-check checkpoint.

### Live signed-out reply on the published build

A new signed-out browser process used the configured connection. A
native keyboard prompt and the completed “hello” reply both had
nonzero layout dimensions. LibJS recorded 811,166 compiled entries
and 21,963,264 direct steps, with JavaScriptCore uninitialized. The
browser again logged the initial transport error. Browser and guard
both exited zero and the guard observed 1,056,800,768 bytes of peak RSS.

## LibJS dispatch and hot startup mapping on December 4, 2026

A cold, instrumented observation on the sealed homepage used executable
`7c93da3b93f0c16235e3092bf4f3853fe908c22daa59e521869f0b574b6ad232`
with 33 parallel production C units. It attributed 5,490,235,892 exclusive
main-thread instructions to Promise jobs, 4,131,555,176 to queued microtasks,
2,421,718,186 to collections, and 2,199,406,613 to executable preparation.
In a separate 3,196-sample run, the collector mark loop and VM dispatch
were prominent leaves. Both captures passed the LibJS, content and exact
active 1× pixel checks and exited zero under the memory guard. Instrumented
threads and the longer active capture are separate from the Brave comparison.

Commit `d32b66160` keeps the interpreter's instruction position local
across pure dispatch and publishes it before VM calls, exceptions and
suspension. A production-mode component harness sampled its own retired
process instructions around a warmed execution. Seven alternating runs
per variant returned identical JavaScript results.

| Component | Control median | Local position median | Change |
| --- | ---: | ---: | ---: |
| Arithmetic and branch loop | 3,848,852,388 | 3,840,740,804 | −0.21% |
| Call-heavy loop | 2,339,292,879 | 2,338,730,435 | −0.02% |

A second experiment dispatched directly from the opcode. It used 4.50%
more instructions on the branch loop and 3.82% more on the call-heavy
loop, so the opcode table was retained. Both measurements and guards
exited zero. One-minute host loads were about 10 on 18 logical CPUs.
These are component observations.

The focused tests covered exact budget positions, the call-site position
visible to native callbacks, handled throws, async and generator resumes,
and restoration of the enclosing frame. V `0.5.2 3c6a222` was used with
`-enable-globals -memory-limit 10G` under the 3 GiB memory guard,
including default GC and `-gc none`. The production compiler also ran
the focused tests with `-prod -prealloc -gc none -d vox_js_heap`,
`VOX_ARENA_POISON=1` and `VOX_JS_HEAP_POISON_RETIRED=1`. The AST
corpus retained the existing `classes.js` failure (99/100, exit 1).

### Hot mapping experiment

An experimental arm64 path mapped up to 24 compiler-validated hot
functions on the calling thread after 128 interpreted calls. It kept the
ordinary persistent-cache queue. The focused mapper tests passed with
default GC, no GC and the production allocator with poisoning. They
covered native execution within one script, the exact thrown value and
recovery after an entry-slot collision.

The published experimental executable SHA-256 was
`1e67c3f8608fc02d482bb7b46e68510a4aaeb3bc0788c8da2ce540e97b9ddbae`
(33 parallel production C units). An active cold diagnostic mapped 24
early bodies and 131 background batches, made zero external compiler
invocations, and executed 62,103 native entries and 701,641 direct steps.
The capture passed the exact active 1× PNG and content checks with
JavaScriptCore uninitialized. The browser and guard exited zero. An
earlier diagnostic driver exited before launch because it lacked the
new scratch-retention argument.

Four alternating pairs from the same executable compared hot mapping
with the existing early background policy. Each used the sealed author
scripts, an unfocused 1024×768 capture at 2×, a fresh private profile and
native cache, a five-second settle and retained OS filesystem and shader
caches. Both columns are exclusive Vox coalition counts from process
creation through encoded document PNG.

| Pair | Hot mapping enabled | Hot mapping disabled | Mapped hot bodies | Ownership |
| --- | ---: | ---: | ---: | --- |
| 1 | 31,557,515,543 | 30,813,596,440 | 24 | Passed |
| 2 | 31,328,760,857 | 31,467,515,121 | 24 | Passed |
| 3 | 31,376,630,330 | 30,988,298,573 | 24 | Passed |
| 4 | 30,190,556,248 | 30,626,797,424 | 24 | Passed |

The medians were 31,352,695,593.5 and 30,900,947,506.5, a **1.46%
increase**. All eight captures passed the content and exact pixel
checks. All browser kernel exits were zero. Both variants compiled in
process with zero external compiler invocations. The one-minute host
load ranged from 7.22 to 8.89. The guard adopted 16 processes,
sampled 758,546,432 bytes peak RSS and completed with the diagnostic
comparator's exit 1. The synchronous mapping experiment was removed.

### Cold comparison after retaining the dispatch change

The published 33-unit parallel production executable SHA-256 was
`da8e91e5123254e9ec1cf980e3e4f1dcd97aac4cdda687271526ca375fbf60a6`.
Brave was version 158.1.100.59. The cohort used the unchanged sealed
archive, unfocused 1024×768 at 2×, default native caches in fresh
private profiles, and five seconds of settling. The OS filesystem
and shader caches were retained. Both browsers used the exclusive
coalition counter since creation. Vox's endpoint was encoded PNG.
Brave's interval brackets PNG capture and CDP delivery.

| Pair | Vox launch | Brave launch lower–upper | Vox compiled bodies |
| --- | ---: | ---: | ---: |
| 1 | 30,254,609,081 | 16,773,669,630–16,793,711,382 | 4,010 |
| 2 | 29,822,363,596 | 16,748,176,112–16,764,134,263 | 3,742 |
| 3 | 29,869,895,898 | 16,937,603,357–16,969,007,291 | 3,733 |
| 4 | 30,372,756,518 | 16,794,316,011–16,803,747,905 | 3,995 |
| 5 | 30,166,533,543 | 16,826,793,186–16,847,245,289 | 3,862 |
| 6 | 31,377,344,965 | 16,884,223,084–16,892,948,702 | 4,127 |
| 7 | 30,202,577,362 | 16,833,071,345–16,835,886,189 | 3,996 |

All seven pairs passed the ownership audit. All 14 captures passed the
content and exact pixel checks. All browser exits were zero. The
medians were **30,202,577,362** for Vox and **16,826,793,186** for Brave's
lower bound. The highest Vox count divided by the lowest Brave lower
bound was **1.8735×**. Vox used no external compiler in any pair.
A focused compiler job overlapped the latter part of the cohort.
One-minute host loads at launch ranged from 5.46 to 6.38 on 18 logical CPUs.
The guard adopted 52 processes, observed 863,059,968 bytes peak RSS
and exited 1 with the unsuccessful comparison threshold.

A separate cold active capture on this executable ran 14,669 native
entries and 38,198 direct steps. A new process with the external compiler
disabled reopened 4,395 bodies and ran 391,777 native entries and
13,737,832 direct steps. Both matched the same active 1× reference,
used LibJS with JavaScriptCore uninitialized, and exited zero with
their guards.

### String-key lookups in property storage

Commit `d36f53e22` selects the ordinary object's string-key storage
before its linear scan. Shape metadata and dictionary entries expose
their keys directly. Each scan preserves key order and compares the
live UTF-16 units. The regression covers empty and non-ASCII strings,
a symbol with the same description, deletion, storage conversion and
reinsertion. The shape, property lookup, indexed-property and native
property-read fixtures passed with default GC and no GC. Shape and
native property-read also passed with poisoned production preallocation.
The AST corpus again passed 99 of 100 with the known `classes.js` failure.

Two production-mode component fixtures each made 6.6 million lookups.
Each used seven alternating control and candidate processes and checked
the same hit count. The guarded driver exited zero.

| Storage | Control median | Candidate median | Instruction reduction |
| --- | ---: | ---: | ---: |
| Shared shape metadata | 1,946,773,870 | 1,641,352,869 | 15.69% |
| Dictionary properties | 1,947,121,557 | 1,641,268,153 | 15.71% |

The 33-unit production executable SHA-256 was
`4c5caff2ebecd7a2493d7c715a5ef600c5201a3009ddbe2dd578673b7fa1986d`.
A separate cold active capture sampled the new dictionary scan on the
ChatGPT workload. That capture installed 10,031 background bodies with
zero external compiler invocations, executed 9,559 compiled LibJS
entries and ran 135,660 direct steps. The content and unchanged 1×
PNG checks passed with JavaScriptCore uninitialized. The browser,
LibJS headless smoke and guards exited zero.

The seven-pair Brave comparison reused the same archive and capture
protocol. This is a new cohort, with a separate production executable.

| Pair | Vox launch | Brave launch lower–upper | Vox compiled bodies |
| --- | ---: | ---: | ---: |
| 1 | 30,166,281,709 | 16,769,428,524–16,779,786,159 | 3,864 |
| 2 | 30,115,006,378 | 16,800,801,669–16,808,690,170 | 3,610 |
| 3 | 30,011,155,008 | 16,758,531,159–16,787,459,512 | 3,607 |
| 4 | 30,148,538,958 | 16,782,053,404–16,844,814,777 | 3,739 |
| 5 | 30,271,136,047 | 16,758,119,157–16,790,836,503 | 3,737 |
| 6 | 30,132,762,782 | 16,786,973,532–16,802,372,175 | 3,610 |
| 7 | 30,140,363,494 | 16,921,381,004–16,944,099,188 | 3,739 |

All seven pairs passed ownership and all 14 captures passed content and
exact pixels. Every browser exited zero. Vox compiled in process with
zero external compiler invocations.
The medians were **30,140,363,494** instructions for Vox and
**16,782,053,404** at Brave's lower bound. The highest Vox count
divided by the lowest Brave lower bound was
**1.8064×**. The component comparison isolates the lookup change. The
page cohorts compare separate production builds. The faster-than-Brave
target remains open.
One-minute host load ranged from 3.01 to 4.20. The guard adopted
51 processes, observed 868,270,080 bytes peak RSS and exited
1 with the unsuccessful comparison threshold.

A fresh signed-out live visit on this executable submitted a prompt
through native key events over the configured SOCKS connection. Both
the prompt and the reply “hello” had nonzero layout dimensions. The
reply audit recorded 558,169 compiled entries and 18,428,744 direct
native steps, with JavaScriptCore uninitialized. The site logged
`lightweight_web_app_entry_transport_failed initial transport_error`.
The browser and guard exited zero. The audit SHA-256 was
`6f8f068a41a36bf5d365fef436b057447456d261d4bc20dfa19934e38b6b0808`.

## In-process LibJS compilation on arm64 on December 3, 2026

Commit `6efb4c4f6` installs native arm64 stubs in-process while
retaining object linkage, assembly and C fallbacks. The cache stores
operand rows and offsets. The loader checks the digest, maps the
operands read-only and rebuilds the fixed instructions that enter
the signed LibJS runner.

V `0.5.2 3c6a222` passed the focused mapping, object, receipt and
lookup tests in default GC and no-GC, and the mapping fixture
passed with production preallocation and arena and retired-heap
poisoning. All 119 observer and cache-tool tests passed. The exact
AST corpus retained the existing `classes.js` mismatch.
[Apple's JIT memory protection documentation](https://developer.apple.com/documentation/Apple-Silicon/porting-just-in-time-compilers-to-apple-silicon)

### Installed build and cold Brave comparison

Low disk space blocked publication during the original attempts.
The retry after space recovered published the 33-unit parallel
`-prod` build. Its executable SHA-256 was
`e2ba86991d970853ce2ae34453d27a7296b5ecdeaec135c619b9035a4becbaa6`
and the packaged runner SHA-256 was
`2d6c77e8c7e00ecb1d269f1297bb0f0230a15c73d3b69097fa08f1f96399b6e8`.
The managed smoke test exited zero.

The production comparison used the original sealed author scripts,
unfocused 1024×768 views at 2×, fresh private profiles and native
caches, and five seconds of settling. The host retained OS and shader
caches. The bundles included existing shared checkout changes. Their
executables, packaged libraries and fixture inputs were pinned per cohort. Both engines used exclusive resource coalition counters
from launch. Vox counted through PNG encoding and Brave bracketed the
capture and delivery response. The first Brave reading was retained.

| Pair | Vox launch | Brave lower–upper launch | Bodies at capture | Ownership |
| --- | ---: | ---: | ---: | --- |
| 1 | 33,745,303,370 | 42,127,756,638–42,142,479,578 | 2,576 | Passed |
| 2 | 37,302,368,686 | 16,725,631,868–16,752,610,902 | 2,064 | Passed |
| 3 | 33,243,587,096 | 16,847,984,097–16,875,872,863 | 2,832 | Passed |
| 4 | 38,321,526,403 | 16,825,105,229–16,839,650,636 | 1,680 | Passed |
| 5 | 34,420,100,844 | 16,747,941,137–16,789,103,616 | 2,832 | Passed |
| 6 | 37,539,327,327 | 16,785,450,035–16,797,799,696 | 1,808 | Passed |
| 7 | 33,977,957,130 | 16,805,046,344–16,837,010,030 | 2,576 | Passed |

7 of 7 pairs passed the ownership audit. 14 of 14 captures independently passed content and exact pixels.
The admitted median counts were **34,420,100,844** and **16,805,046,344** instructions.
The highest Vox count divided by the lowest Brave lower bound was **2.2912×**.
One-minute host loads ranged from 4.48 to 5.34.
The guard sampled 1,071,054,848 bytes of peak aggregate RSS and adopted 65 process identities. It reported `completed` with child exit 1.

### Same-binary mapper and linker control

Four fresh-profile pairs used the same archive and capture boundary.
The linked control set `VOX_LIBJS_NATIVE_ARM64_JIT=0`.

| Pair | Mapped launch | Linked launch | Bodies at capture | Ownership |
| --- | ---: | ---: | ---: | --- |
| 1 | 33,604,497,528 | 35,587,477,406 (rejected) | 2,192 / 528 | Rejected |
| 2 | 34,855,077,095 | 34,437,663,449 | 2,192 / 528 | Passed |
| 3 | 38,321,099,523 | 34,742,022,139 | 1,680 / 528 | Passed |
| 4 | 36,195,374,532 | 37,735,365,985 | 2,448 / 400 | Passed |

3 of 4 pairs passed the ownership audit. 8 of 8 captures independently passed content and exact pixels.
The admitted median counts were **36,195,374,532** and **34,742,022,139** instructions.
The main-process medians across the completed PNG endpoints were 28,877,470,737.0 and 28,186,104,486.0 instructions.
One-minute host loads ranged from 4.04 to 4.67.
The guard sampled 838,746,112 bytes of peak aggregate RSS and adopted 32 process identities. It reported `completed` with child exit 1.

The mapped path completed 1,680–2,448 bodies through the PNG boundary
in this trial. The linked path completed 400–528. The 13-second
instrumented active 1× replay installed 11,307 bodies in 151 mapped
batches and one external compiler batch. Its capture recorded zero
native entries. A fresh process with Clang disabled reopened 4,395
bodies, ran 391,777 native entries and executed 13,737,856 direct
steps. Both navigation diagnostics passed content and exact pixels
and exited zero under the guard. JavaScriptCore was uninitialized.

In a separate instrumented cold replay, exclusive main-thread scopes
attributed 5,434,751,847 instructions to Promise jobs, 4,122,092,637
to queued microtasks, 2,324,667,833 to executable preparation and
2,102,768,960 to collections. These counts include instrumentation
and the longer settling period. The inherited process coalition was
outside the attribution scope.

### Generating linker inputs only on fallback

Commit `258954f76` retains the compiled operands for the worker.
A successful mapping persists its cache artifact without emitting
assembly, C, or a relocatable object. If mapping fails, the worker
reconstructs those inputs from the retained bytes without reading
the VM. The tests exercised a successful job with an empty scratch
directory, then forced a mapping failure and executed the resulting
linked entries. Default GC, no-GC and poisoned preallocation passed.
The exact upstream AST corpus retained its existing mismatch.

The same-binary control writes its fallback files before attempting
to map, using `VOX_LIBJS_NATIVE_ARM64_LAZY_STAGING=0`. Both modes use
the signed runner and native map. The tested 33-unit parallel
production executable had SHA-256 `f087960fb39bef8c37565f58f3b109edc436d54a4d170c976dbd0eba6a9d3dfa`.

| Pair | Retained operands launch | Staged fallbacks launch | Bodies at capture | Ownership |
| --- | ---: | ---: | ---: | --- |
| 1 | 37,217,374,829 | 34,808,068,262 | 1,936 / 2,192 | Passed |
| 2 | 36,974,469,211 | 38,309,821,887 | 1,936 / 1,680 | Passed |
| 3 | 33,878,004,823 | 38,858,814,939 | 2,576 / 1,675 | Passed |
| 4 | 34,657,272,215 | 34,893,269,426 | 2,320 / 2,448 | Passed |

4 of 4 pairs passed the ownership audit. 8 of 8 captures independently passed content and exact pixels.
The admitted median counts were **35,815,870,713.0** and **36,601,545,656.5** instructions.
The main-process medians across the completed PNG endpoints were 28,699,410,699.5 and 28,751,116,246.0 instructions.
One-minute host loads ranged from 5.35 to 6.20.
The guard sampled 836,468,736 bytes of peak aggregate RSS and adopted 32 process identities. It reported `completed` with child exit 0.

### Follow-up cold Brave comparison

| Pair | Vox launch | Brave lower–upper launch | Bodies at capture | Ownership |
| --- | ---: | ---: | ---: | --- |
| 1 | 32,934,341,726 | 16,966,059,480–16,987,314,195 | 2,832 | Passed |
| 2 | 39,430,167,301 | 16,953,526,936–16,985,851,879 | 1,679 | Passed |
| 3 | 33,918,445,015 | 16,897,328,431–16,927,620,118 | 3,728 | Passed |
| 4 | 39,571,047,794 | 16,879,487,257–16,893,409,778 | 1,038 | Passed |
| 5 | 38,611,486,848 | 16,939,123,897–16,949,292,991 | 1,936 | Passed |
| 6 | 33,775,362,535 | 16,922,570,474–16,943,081,122 | 2,576 | Passed |
| 7 | 33,406,478,747 | 16,850,011,706–16,879,075,364 | 2,576 | Passed |

7 of 7 pairs passed the ownership audit. 14 of 14 captures independently passed content and exact pixels.
The admitted median counts were **33,918,445,015** and **16,922,570,474** instructions.
The highest Vox count divided by the lowest Brave lower bound was **2.3484×**.
One-minute host loads ranged from 4.70 to 6.36.
The guard sampled 876,298,240 bytes of peak aggregate RSS and adopted 69 process identities. It reported `completed` with child exit 1.

### Native execution and the live guest check

The shared bundle was replaced after the performance cohort. Functional checks pinned descendant `43b62cde9` with executable SHA-256 `623ee94e3fc5afa3bff5f1cb247af47eaccbe85a9b38a94158ef7403ba093cb1`. The earlier checks stopped at the original bundle identity before launch.

The mapped diagnostic recorded 153 mapped batches, 0 cache hits, one executed native entry and 9 direct steps. The browser and guard exited zero.

The warm diagnostic recorded 0 mapped batches, 4,395 cache hits, 391,777 executed native entries and 13,737,832 direct steps. The browser and guard exited zero.

The eager diagnostic recorded 164 mapped batches, 0 cache hits, 8,662 executed native entries and 26,263 direct steps. The browser and guard exited zero.

Four additional pairs checked the existing eager-startup mode on the same descendant executable and capture protocol. Both modes used lazy staging.

| Pair | Early compilation launch | Normal scheduling launch | Bodies at capture | Ownership |
| --- | ---: | ---: | ---: | --- |
| 1 | 30,467,608,083 | 35,547,355,928 | 3,868 / 2,448 | Passed |
| 2 | 30,139,097,126 | 33,924,515,391 | 3,863 / 2,448 | Passed |
| 3 | 31,537,949,791 | 32,623,013,180 | 3,993 / 2,704 | Passed |
| 4 | 30,328,095,095 | 32,490,118,293 | 3,870 / 2,704 | Passed |

4 of 4 pairs passed the ownership audit. 8 of 8 captures independently passed content and exact pixels.
The admitted median counts were **30,397,851,589.0** and **33,273,764,285.5** instructions.
The main-process medians across the completed PNG endpoints were 29,215,400,436.5 and 28,671,923,697.5 instructions.
One-minute host loads ranged from 4.79 to 5.84.
The guard sampled 812,138,496 bytes of peak aggregate RSS and adopted 24 process identities. It reported `completed` with child exit 0.
Early compilation used 8.64% fewer median coalition instructions on the
same executable, with fewer instructions in every pair. Each early run
completed 33 or 34 mapped batches and zero external compiler invocations.
The normal runs completed 19 to 21 mapped batches and one external
compiler invocation apiece.

The signed-out check used native keyboard input to submit a prompt.
The transcript visibly displayed the prompt and the reply “hello.”
The LibJS audit recorded 524 mapped batches,
959,818 native entries and
30,741,055 direct steps. JavaScriptCore remained
uninitialized. The console reported an initial transport error. The
browser and guard exited zero. The live PNG SHA-256 was
`ec0db14f51671d603e77c26e270805a643949dd1caa3f5c88907e5ba7aba45ad`.

### Enabling early compilation for the packaged arm64 path

Commit `f3adbcd95` uses the existing early scheduling window by
default when the packaged runner and compiler inputs support
in-process mapping. The explicit `VOX_LIBJS_NATIVE_CACHE_EAGER_STARTUP=0`
control keeps the quiet-window policy. The existing thresholds and
batch cap apply. The runner filename now matches the generated
operand ABI. If an app update removes the matching runner while Vox is
open, LibJS can use its existing fallback.

The startup regressions passed with the default and forced settings
and in no-GC. An initial preallocation run with the unstaged V
compiler hit an array bounds panic. The staged production compiler
built and ran the startup and mapper fixtures directly with
`-prod -prealloc -gc none -d vox_js_heap` and both poisoning settings.
Both exited zero. The existing AST fixture mismatch remained.

The final 33-unit parallel production executable had SHA-256
`8a4e76f487202f18675c55df66bbd0dddcbf62d3435ba88c2c99faf2888a84a3`. The cold comparison used the same
sealed archive, profile policy and capture boundary.

| Pair | Vox launch | Brave lower–upper launch | Bodies at capture | Ownership |
| --- | ---: | ---: | ---: | --- |
| 1 | 30,273,082,236 | 16,966,902,430–17,004,833,723 | 3,737 | Passed |
| 2 | 30,399,429,524 | 16,886,515,932–16,902,575,677 | 3,738 | Passed |
| 3 | 30,189,662,010 | 16,871,063,328–16,872,234,844 | 3,607 | Passed |
| 4 | 30,318,112,906 | 16,833,332,870–16,866,287,770 | 3,866 | Passed |
| 5 | 30,294,437,708 | 16,883,527,638–16,884,344,349 | 3,866 | Passed |
| 6 | 30,419,521,817 | 16,887,572,606–16,888,425,666 | 3,863 | Passed |
| 7 | 29,942,992,107 | 16,968,702,236–16,980,597,130 | 3,887 | Passed |

7 of 7 pairs passed the ownership audit. 14 of 14 captures independently passed content and exact pixels.
The admitted median counts were **30,294,437,708** and **16,886,515,932** instructions.
The highest Vox count divided by the lowest Brave lower bound was **1.8071×**.
All browser kernel exits were zero. All seven Vox trials used in-process
native compilation with zero external compiler invocations.
One-minute host loads ranged from 3.13 to 4.16.
The guard sampled 881,442,816 bytes of peak aggregate RSS and adopted 51 process identities. It reported `completed` with child exit 1.

The packaged runner SHA-256 was `1b6c5a883d806ae575e65892777e2e8cf1179417dea3819a07d2058ce424a1df`. A separate cold archive diagnostic recorded 164 mapped batches, 0 external compiler invocations, 7,397 native entries and 24,114 direct native steps. Content, pixels and the LibJS execution gate passed.

The final bundle submitted the live prompt with native keyboard input. The signed-out PNG SHA-256 was `0ab5dd75e7eb0c32cf7cc7a5db506acd8aa6613a1e83bf2091b11e5da1fc711b`. LibJS ran 1,525,761 compiled entries and 48,001,442 direct steps. The browser exited 0 and the guard reported `completed` with child exit 0.
The final capture visibly shows both the prompt and the reply “hello.”
The console still reports the initial transport error.

## Emitting arm64 object files from LibJS on December 3, 2026

Commit `b84230f80` lets eligible LibJS arm64 batches emit relocatable
Mach-O objects directly. Stubs and read-only operand tables are linked
against a packaged dispatch function and the existing optimized runner.
The dispatch function owns the native frame and unwind records.
A failed object link falls back to the assembly and C sources for
the same plans. `VOX_LIBJS_NATIVE_ARM64_OBJECT=0` selects the
previous assembly path on a fresh cache.

### Compiler component and verification

Three batches captured from the published browser each contained 128
entries. The emitted and assembled objects exported the same 128
symbols, and both link variants preserved those exports. The assembly
column measures a standalone integrated assembler through object
emission. The wall-time columns are five-run medians in alternating
order, from starting Clang through completed dylib output. The
direct-object measurement starts with the emitted object available.
The paired wall times therefore cover the external compile and link
invocation and exclude LibJS plan generation.

| Batch | Instructions for the skipped assembler | Assembly and link | Link emitted object |
| --- | ---: | ---: | ---: |
| 1 | 189,137,068 | 36.41 ms | 25.73 ms |
| 2 | 186,778,446 | 36.03 ms | 25.03 ms |
| 3 | 198,837,067 | 37.51 ms | 25.78 ms |

The external invocation was 29–31% shorter in these trials.
The component driver and memory guard exited zero.

With V `0.5.2 3c6a222`, the object, assembly, bulk runner and
preamble regressions passed in default GC and `-gc none`.
The object fixture also passed literal
`-prod -prealloc -gc none -d vox_js_heap` with arena and retired-heap
poisoning. It verified function arguments, throwing getters,
generator resumption, 244 instruction budgets and execution after
forcing each fallback. All 73 browser observer tests passed. The
exact AST corpus passed 99 fixtures and retained the existing
`classes.js` mismatch.

### Published browser and compilation witness

The initial managed build ran out of disk space writing generated C
objects. A managed retry with RAM compiler scratch published a
33-unit parallel `-prod` build. The executable SHA-256 was
`f770c52b805c5c5e6ba19d77e8d247519b419d5a4dbb6707122f821dedeb4ad0`.
The managed startup and explicit LibJS smoke checks exited zero.

An active 1× archive replay installed 4,240 native bodies in 34
batches and logged direct object linking in all 34. It executed one
native entry and nine direct steps by capture. A fresh process
reopened 2,765 bodies with Clang disabled, executed 256,038
native entries and ran 8,449,017 direct steps. The assembly
control installed 3,984 bodies in 32 compiler batches and
logged assembly for 31. All three runs passed content, exact
pixels and the LibJS execution gate, and all browsers and memory
guards exited zero.

The separately instrumented cold replay counted 36,265,252,679
main-thread instructions through PNG encoding. Exclusive scopes
attributed 5,375,708,916 to Promise jobs, 4,110,134,460 to
queued microtasks and 2,469,373,218 to collections. Those
observations include tracing overhead. The inherited coalition
counter was excluded from that profile.

### Cold launch comparison with Brave

Seven alternating pairs used the original sealed ChatGPT scripts
and PNG reference, unfocused 1024×768 views at 2×, five seconds
of settling and fresh private profiles and native caches.
Operating-system filesystem and shader caches were retained.
Both browsers used exclusive resource coalitions. Vox stops
counting after PNG encoding and Brave brackets CDP capture and
delivery. Brave's bundle version was 158.1.100.59. All 14 captures independently passed content and exact reference
pixels. The independent verifier and guard exited zero.

| Pair | Vox coalition | Brave lower–upper | Vox compiled bodies | Ownership |
| --- | ---: | ---: | ---: | --- |
| 1 | 38,560,551,850 | 16,509,621,700–16,545,068,965 | 400 | Passed |
| 2 | 34,516,114,393 | 16,483,156,511–16,492,323,125 | 528 | Passed |
| 3 | 34,597,762,782 | 16,508,316,281–16,512,160,080 | 528 | Passed |
| 4 | 37,354,865,660 | 16,478,840,661–16,521,786,386 | 400 | Passed |
| 5 | 37,446,451,786 | 16,506,591,714–16,510,130,821 | 400 | Passed |
| 6 | 35,569,505,939 | 16,599,625,814–16,605,978,346 | 400 | Passed |
| 7 | 32,615,508,112 | 16,549,059,306–16,563,069,024 | 144 | Passed |

The seven pairs had median counts of **35,569,505,939 instructions**
for Vox and **16,508,316,281 instructions** for Brave's lower bound. The highest Vox count divided by the lowest Brave
lower bound was **2.3400×**.
All browser kernel exits were zero.
The comparator and guard exited 1 for the unmet target.
The guard adopted 64 process identities and sampled
peak aggregate RSS of 867,631,104 bytes. Launch loads
ranged from 4.24 to 5.75 on 18 logical CPUs.

### Same-binary compiler-path comparison

Four additional pairs alternated link-only and assembly on the
same production executable, with equivalent fresh launch state and
the same capture boundary. Content and pixel checks passed for all
eight windows, and all browser kernel exits were zero.

| Pair | Assembly coalition | Object coalition | Assembly process | Object process | Assembly / object bodies | Ownership |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| 1 | 39,182,013,082 | 34,336,890,750 | 27,543,392,234 | 27,643,461,985 | 267 / 528 | Both passed |
| 2 | 34,694,021,295 | 37,847,420,039 | 28,018,458,119 | 27,594,009,046 | 528 / 400 | Assembly rejected |
| 3 | 35,274,433,586 | 38,073,013,450 | 27,535,597,801 | 27,811,410,271 | 528 / 400 | Object rejected |
| 4 | 39,121,431,034 | 39,588,005,501 | 28,014,306,153 | 28,181,261,451 | 400 / 396 | Assembly rejected |

The browser-process medians were 27.779 billion instructions for
assembly and 27.727 billion for link-only, a difference of 0.19%.
Only pair one passed both coalition ownership checks. The other
coalition readings are diagnostic. The single verified pair provides
insufficient evidence for the change in whole-launch instructions.
The guard exited zero and adopted 32 process identities.

### Live signed-out conversation

A fresh profile and native cache loaded ChatGPT through the configured
proxy. Native keyboard input submitted “Reply with exactly hello.”
The screenshot visibly shows the prompt and the reply “hello”
(PNG SHA-256 `62155ef2775a463bca378445934a9d1b2c8832cffd3818616e9175c22acc7ae9`).
The LibJS audit reported 12,785 compiled bodies, 138,673 native entries
and 3,367,116 direct steps. JavaScriptCore remained uninitialized.
The console reported an initial transport error. The browser and
driver exited zero, and the guard exited 125 after detecting a
remaining child during teardown.

### Linker and runtime follow-up

Six alternating invocations per mode used each of the same three
captured 128-entry objects. Calling the linker with the exact
arguments reported by Clang took median times of 17.37, 17.34
and 17.13 ms. The corresponding Clang-driven commands took
26.38, 26.33 and 26.24 ms. Those are subprocess wall times.
The Clang driver alone retired about 75 million instructions
per invocation. The separate linker process retired about
319 million instructions. The classic linker had similar
instruction counts in another six alternating trials per batch.
Both diagnostic memory guards exited zero.

A signed arm64 prototype used the Vox JIT entitlement, wrote a
stub into a protected executable mapping and passed its operands
to the packaged LibJS runner. It verified a two-operation result,
budget accounting and resumption through the VM callback when
the budget was exhausted. The prototype and guard exited zero.
It used one synthetic plan outside the production browser.

Two archived runtime stack-sampling attempts timed out at ten
seconds, and a retry that resolved symbols before sampling timed
out at 28 seconds. Each replay still passed content and exact
pixels, and each browser and guard exited zero.

## Assembling LibJS bulk entries on arm64 on December 3, 2026

Commit `38a15cc07` assembles the per-function entry points for
compatible Apple arm64 LibJS batches. Entry points pass their
immutable operand tables to the optimized runner in the signed
browser resources. The emitter also writes a C version of the same
plans for fallback. The assembly route uses the existing instruction
budget, VM helper, exception and resume conventions. The previous
compiler route remains available with
`VOX_LIBJS_NATIVE_ASSEMBLY=0`.

### Compiler component

A prototype using 128 entry symbols from each of three captured
ChatGPT batches first counted only Clang's driver. Measuring the
assembler separately exposed the missing child work. Repeating
object emission with Clang's integrated assembler counted the
whole frontend process. Those prototype C batches used a mix of
operand plans and C instructions, and some prototype assembly
entries used placeholder tables. The production witness below uses
the same actual plans in both variants.

The published browser supplied three 128-body batches from the
original-origin archive. Each variant compiled the same operand
tables and entry order, with all 128 exports verified. The C
fallback used the packaged runner declaration and a precompiled
header. The assembler and C frontend both ran inside Clang. Each
row is a three-run median from alternating object compilations
with Apple Clang 21. The readings stop at object emission.

| Batch | C object, existing PCH | Integrated assembly | Reduction |
| --- | ---: | ---: | ---: |
| 1 | 228,465,695 | 189,800,766 | 16.92% |
| 2 | 228,558,786 | 191,082,137 | 16.40% |
| 3 | 228,499,571 | 185,081,372 | 19.00% |

The control PCH creation readings were 247,688,259, 247,774,040 and
254,338,219 instructions. Those setup costs are outside the medians.
All final component commands and the memory guard exited zero.

### Focused and production verification

V `0.5.2 3c6a222` passed the assembly, bulk runner and native
preamble tests in default GC and `-gc none`. The assembly fixture
also passed with literal `-prod -prealloc -gc none -d vox_js_heap`
and arena poisoning. It checked short and long bodies, arguments
passed beyond the register window, a throwing property getter,
generator resumption, 244 instruction budgets, and executing the C
fallback after deliberately corrupting the assembly input. All 73
observer tests passed. The exact upstream AST corpus passed 99
fixtures and retained the existing `classes.js` mismatch.

The managed 33-unit parallel `-prod` build published successfully.
The executable SHA-256 was
`7445f13efaafa0d631daa07bb259b146085fe29904fca3b95de268266a1d722f`.
An active 1× cold archive replay installed 3,984 native bodies in
32 compiler batches. It logged assembly use for 31, and executed
six native entries and 56 direct steps before capture. A separate
fresh process reopened 2,540 native bodies with Clang disabled and
executed 234,189 native entries and 7,097,389 direct steps. Both
replays executed LibJS without a JavaScriptCore context and passed
full content, the author-bootstrap gate, and unchanged active PNG
pixels. Both browsers and memory guards exited zero.

### Seven-pair cold comparison

The launch-to-PNG comparisons used the unchanged sealed ChatGPT
archive with its original scripts, unfocused 1024×768 at 2× views,
five seconds of settling and fresh private profiles and native
caches. Operating-system filesystem and shader caches were retained.
Vox stops counting its exclusive coalition at PNG encoding.
Brave `158.1.100.59` brackets CDP capture and delivery. All browser
processes exited zero, and the independent check verified exact
reference pixels and full content for all 14 captures.

| Pair | Vox coalition | Brave lower–upper | Vox compiled bodies | Ownership |
| --- | ---: | ---: | ---: | --- |
| 1 | 40,034,882,979 | 16,623,857,694–16,636,246,021 | 656 | Rejected |
| 2 | 37,660,902,152 | 16,705,863,643–16,711,513,928 | 784 | Rejected |
| 3 | 38,323,201,656 | 16,740,848,232–16,764,876,855 | 528 | Passed |
| 4 | 38,671,736,537 | 16,634,135,599–16,649,141,469 | 656 | Passed |
| 5 | 38,819,071,687 | 16,642,466,894–16,675,284,695 | 1,040 | Passed |
| 6 | 40,560,505,407 | 16,628,862,647–16,646,971,015 | 656 | Passed |
| 7 | 41,490,067,112 | 16,566,956,560–16,601,789,626 | 656 | Passed |

The five ownership-valid pairs had medians of
**38,819,071,687 Vox** and **16,634,135,599 Brave lower-bound**
instructions. The highest admitted Vox count divided by the lowest
admitted Brave lower bound was **2.5044×**. The live ownership scan
missed the exact task state at PNG encoding in two Vox launches.
The comparator and memory guard exited 1, after 66 process
identities were adopted without an adoption error. Peak sampled RSS
was 874,856,448 bytes. One-minute host loads ranged from 8.04 to
10.42 on 18 logical CPUs. The independent capture check exited zero.
The previous cohort had lower launch loads and fewer compiled
bodies at capture.

### Same-binary compiler-path comparison

Four additional pairs alternated the C and assembly paths using the
published executable. Each launch used the same sealed workload,
cache policy and PNG endpoint as the Brave cohort. All eight
captures matched exact pixels and full content, with zero browser
exits. The memory guard exited zero after adopting 32 process
identities. Only the first pair passed the ownership audit in both
variants. The table preserves the rejected raw coalition marks
alongside the separate browser-process readings.

| Pair | C coalition | Assembly coalition | C process | Assembly process | C / assembly compiled bodies | Ownership |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| 1 | 41,123,113,582 | 39,512,594,615 | 29,173,295,795 | 28,326,688,291 | 528 / 656 | Both passed |
| 2 | 41,511,531,690 | 40,151,355,377 | 28,308,290,541 | 28,104,088,702 | 527 / 528 | C rejected |
| 3 | 40,450,780,769 | 40,022,087,009 | 28,231,749,433 | 28,271,506,531 | 656 / 528 | C rejected |
| 4 | 40,353,572,252 | 42,725,983,811 | 28,421,293,435 | 29,183,588,392 | 912 / 655 | Both rejected |

Median browser-process counts were 28,364,791,988 for C and
28,299,097,411 for assembly. The paired differences went in both
directions. The compiler component gain survives verification of
the same plans and exports. The launch-to-PNG goal remains open.

A separate active cold diagnostic enabled the existing one-batch
eager option on the same published executable. At the same capture
setting it installed 4,624 bodies and ran 200 native entries with
1,869 direct steps. That capture passed the same active PNG and
content checks, with zero browser and guard exits. This was an
execution diagnostic outside the unprofiled comparisons.

### Live signed-out chat

The published browser submitted “Reply with exactly hello” through
the native input view in a fresh guest profile. The captured window
showed the submitted prompt and visible “hello” reply. Its SHA-256 was
`18d24d3f8e9938935065a020102fc2688161184d5f7e63c34512d322668cf625`.
The page reported LibJS with JavaScriptCore uninitialized. At
capture it had installed 12,851 native bodies and executed 9,269
native entries and 126,745 direct steps. The status bar still showed
the startup transport warning. The browser and diagnostic exited
zero, and the guard exited 125 for remaining children during teardown.

## Packaging the optimized LibJS bulk runner on December 3, 2026

The macOS arm64 production build now ships the common bulk runner as
an optimized object in signed app resources. Eligible LibJS batches
compile the JavaScript-specific native entries and operand tables,
then link the runner object into the batch library. The object's
name covers the exact generated preamble and its Value layout.
Missing resources or a failed link leave full-source compilation
available. `VOX_LIBJS_NATIVE_COMPILER_SHARED_RUNNER=0` selects the
previous compiler path for a fresh cache on the same build.

### Profile and compiler component

The baseline was the published 33-unit parallel `-prod` build at
`23c46c13a` with executable SHA-256
`5c0b11a4b79c9c6e3007763579a3dc2bda0ab5932ca731d074ea58efddf8f3c5`.
On a warm replay with Clang disabled, LibJS reopened 3,166 compiled
bodies, executed 289,854 native entries and 9,807,435 direct steps.
The instrumented main thread retired 31,918,240,096 instructions
through PNG encoding. Exclusive stages attributed 6,382,658,445
to Promise jobs and 5,599,272,552 to queued microtasks. A separate
main-thread stack check recorded 421 samples, 153 under native entry
dispatch. The shared runner was the leaf in 12 of those 153.
Each archive diagnostic passed full content, author bootstrap and
exact active 1× pixels, and the browsers and guards exited zero.

The frontend comparison used Apple Clang 21, FastISel and identical
128-body ChatGPT batches from the original-origin replay. With a PCH
per mode, each row lists medians from three alternating object
compilations. The retired-instruction counter covers the integrated
Clang frontend from launch through object emission. A separate
link check verified all 128 entry exports in both dylib variants.

| Batch key prefix | Runner in batch | Runner in separate object | Reduction |
| --- | ---: | ---: | ---: |
| `cdf22889e9` | 426,432,608 | 378,117,463 | 11.33% |
| `d71d9ddbcf` | 414,001,141 | 363,650,299 | 12.16% |
| `2b9fe80f58` | 394,510,511 | 343,975,380 | 12.81% |

PCH creation used 275,004,319 instructions for the control and
250,779,606 for the shared-runner header. Compiling the optimized
runner once took 1,004,998,295 instructions on the diagnostic
command. Production performs that step when building the browser.
The original helper-inlining prototype increased frontend counts
by 22.78–24.76% and was discarded. All final compiler component
checks and guards exited zero.

### Focused verification

With V `0.5.2 3c6a222`, the focused bulk runner, native preamble and
operand table tests passed in default GC, `-gc none`, and poisoned
preallocation. The runner test also passed with literal `-prod`.
The invalid-object fixture exercised full-source fallback and
returned the expected result. All 73 browser observer tests passed.
The exact AST corpus passed 99 fixtures and retained the existing
`classes.js` mismatch.

### Warm archive prototype

On the same published baseline executable, both variants loaded
identical sets of native keys from a 41-batch cache. The experiment
relinked 12 captured batch libraries per variant. Both modes used
the same JavaScript bodies, operands and cache coverage. Clang,
background parsing, disk bytecode caching and the native lookup
index were disabled during the timed replay. In separate eligibility
visits, both modes reopened 3,041 bodies and ran more than 9.05 million
direct native steps. The eight timed visits and both eligibility
visits matched full content and the unchanged active 1× PNG.
Every browser and memory guard exited zero.

| Warm pair | Runner in batch | Runner in separate object |
| --- | ---: | ---: |
| 1 | 26,482,112,164 | 25,898,631,252 |
| 2 | 26,506,390,222 | 25,921,668,161 |
| 3 | 25,698,103,868 | 25,559,447,812 |
| 4 | 25,854,565,327 | 25,922,234,150 |

The browser-process medians through PNG encoding were
26,168,338,745.5 and 25,910,149,706.5 instructions, a **0.99%**
difference. The ranges overlapped and one pair regressed. Cache hits
ranged from 3,042 to 3,047 during the timed visits, and the one-minute
launch loads ranged from 5.43 to 5.95 on 18 logical CPUs.

### Published browser

Commit `8759e21cb` published as the canonical 33-unit parallel
`-prod` build. The executable SHA-256 was
`b85c897f8939262a235807def4ab07128089f1d90fbded9540d0a9817fc4e3c9`
and the bundled runner object SHA-256 was
`9509535318e1b9e434452328bb78e1b1b0dc3913d6b490588fa3579ef5c19f08`.
The automatic build exhausted disk space when writing generated C.
A managed retry with private RAM compiler scratch published the same
requested C mode and passed its startup smoke.

### Cold comparison against Brave

Seven alternating pairs used the original sealed ChatGPT scripts and
reference, fresh private profiles and native caches, a five-second settle
period, and an unfocused 1024×768 viewport at 2×. Operating-system
filesystem and shader caches were retained. The exclusive browser
coalitions were counted from launch through Vox PNG encoding and the
Brave CDP capture bracket. Brave's bundle version was `158.1.100.59`.
All 14 browser exits were zero. Independent verification passed full
content and exact pixels on all 14 captures, including the rejected pairs.

| Pair | Vox coalition | Brave lower–upper | Vox compiled bodies | Ownership |
| --- | ---: | ---: | ---: | --- |
| 1 | 36,823,617,560 | 20,236,770,365–20,289,340,884 | 400 | Passed |
| 2 | 39,086,456,198 | 16,505,873,968–16,527,916,748 | 272 | Rejected |
| 3 | 37,069,700,831 | 16,428,057,097–16,466,192,107 | 400 | Passed |
| 4 | 36,775,935,157 | 16,467,239,898–16,488,277,912 | 400 | Passed |
| 5 | 35,926,605,852 | 16,541,930,419–16,542,363,604 | 400 | Passed |
| 6 | 38,756,228,264 | 16,518,200,430–16,546,551,111 | 400 | Passed |
| 7 | 41,441,977,430 | 16,414,497,761–16,521,421,319 | 267 | Rejected |

The five admitted pairs measured median counts of
**36,823,617,560 Vox** and **16,518,200,430 Brave lower-bound**
instructions. The highest admitted Vox count divided by the lowest
admitted Brave lower bound was **2.3591×**. The capture audit missed
the exact task state at PNG encoding in pairs 2 and 7. Their raw
coalition checkpoints remain in the table. The benchmark driver and
guard exited 1. The guard adopted 69 process identities with no adoption
errors and observed 871,563,264 bytes peak sampled RSS. One-minute
launch loads ranged from 4.22 to 8.81 on 18 logical CPUs. The
independent capture verifier and its guard exited zero.

The explicit production LibJS smoke passed. In a separate active
1× cold archive diagnostic, the published browser installed 4,880
native bodies in 39 compiler invocations and logged packaged-runner
use for all 39. The cold capture recorded zero native entries.
A fresh process reopened 2,983 native bodies with Clang disabled and
executed 281,775 native entries and 10,217,086 direct steps. It
logged an attempted compile for untrained bodies. Both replays
passed the active PNG and content check and exited zero under the
memory guard.

The live signed-out browser submitted “Reply with exactly hello”
through the native input view over the configured connection.
The final window showed the submitted prompt and the visible “hello”
reply. The window PNG SHA-256 was
`82d618b307ae4fe515c4ee97d7daebf380742fbc9ff59e504c5910d13db4455b`.
The page ran LibJS without a JavaScriptCore context, installed
12,618 compiled bodies, and executed 417,607 native entries and
13,342,822 direct steps by the audit. The startup transport warning
remained visible in the status bar. The browser and diagnostic
exited zero. The memory guard exited 125 for remaining children
during teardown.

## Published cold ChatGPT comparison on December 3, 2026

The managed worker published the two runtime changes as a 33-unit
parallel `-prod` build at `23c46c13a`, executable SHA-256
`5c0b11a4b79c9c6e3007763579a3dc2bda0ab5932ca731d074ea58efddf8f3c5`.
The first automatic builds stopped with storage exhaustion during C
generation. A foreground retry moved compilation to private RAM.
It compiled all 33 units and ran out of space staging the signed app.
Relocating 162 MiB of abandoned compiler intermediates made room for
the successful retry. The managed startup smoke and the separate
guarded `--headless-smoke --js-engine=libjs` both exited zero.

The first benchmark attempt stopped before launching browsers when
the existing pixel checker aborted on the unchanged reference.
Rebuilding the checker from `tools/pixel_diff.v` under the guard
passed a reference-versus-itself control with zero differing
pixels, and the measured cohort used that checker.

Each measured launch used the sealed archive with original author
scripts, five seconds of settling, and an unfocused 1024×768
viewport at 2×. Browser and native caches started empty and the
operating system retained its filesystem and shader caches. The
exclusive resource coalition includes owned helpers. Vox stops
counting after PNG encoding. Brave brackets CDP capture and
delivery. All 14 browsers exited zero and independent verification
confirmed full content and exact reference pixels. The PNG reference
SHA-256 was
`6e81a153394cf640168483ae1979025df0271c4886a6f44e83792d548106028e`.

| Pair | Vox coalition | Brave lower–upper | Vox compiled bodies | Ownership |
| --- | ---: | ---: | ---: | --- |
| 1 | 38,983,658,919 | 16,514,666,749–16,539,176,374 | 400 | Rejected |
| 2 | 38,335,962,727 | 16,593,845,609–16,613,402,046 | 272 | Passed |
| 3 | 36,261,212,424 | 16,594,341,011–16,630,075,683 | 400 | Passed |
| 4 | 38,043,202,723 | 16,543,411,578–16,567,362,297 | 400 | Passed |
| 5 | 36,595,514,482 | 16,456,845,109–16,498,895,357 | 400 | Rejected |
| 6 | 37,292,446,049 | 16,472,545,712–16,511,324,016 | 400 | Passed |
| 7 | 36,412,281,970 | 16,521,197,138–16,562,561,734 | 400 | Passed |

The five ownership-valid pairs measured medians of
**37,292,446,049 Vox** and **16,543,411,578 Brave lower-bound**
instructions. The highest admitted Vox total divided by the lowest
admitted Brave lower bound was **2.3273×**. The two rejected Vox
marks are retained as raw coalition readings. The ownership scan
missed the matching task state at PNG encoding in those launches.
The benchmark driver and memory guard exited 1. The guard adopted
65 process identities with no adoption error and observed a peak RSS
sum of 862,797,824 bytes. Launch loads ranged from 2.90 to 3.96 on
18 logical CPUs. The page-level target remains open. The component gains below were
measured in standalone fixtures.

A separate active 1× replay installed 4,880 native bodies in 39
compiler invocations and executed 13 native entries before capture.
A fresh process reopened 2,989 bodies with Clang replaced by
`/usr/bin/false`. It executed 280,803 native entries and 9,030,556
direct native steps. The cache still had untrained bodies and the
disabled compiler logged a failed attempt. Both replays executed
LibJS, matched the active reference exactly, and passed the full
content gate. Both browsers and memory guards exited zero.

The published build also rendered a signed-out conversation over the
configured connection. The native input driver sent “Reply with exactly
hello” and Return in a fresh profile with a trained native cache.
The window showed the submitted prompt and visible “hello” reply.
The final window PNG had SHA-256
`5f2e0ffeeb7f88b4ecf0d81fb2576a10f6543ecff30a0f58472cd88e2cd7b71e`.
The startup transport warning was visible in the status bar. The page
executed LibJS without a JavaScriptCore context, reopened 5,400 native
bodies, and executed 1,724,717 native entries and 58,101,036 direct
native steps. The browser exited zero and the pinned inputs held.
The diagnostic wrapper and guard exited 1 because the legacy
message-role DOM selectors missed the new conversation markup.

## Faster compiled LibJS binding reads on December 3, 2026

The archived homepage baseline used the published 33-unit parallel
`-prod` executable at `b4f5ad063`, SHA-256
`2448d0972af3976cab81eb0113fea3f39ac0c039ae32c9ae09fd43e8914eaa38`.
A fresh active 1× visit trained 5,648 native bodies. Every
diagnostic replay matched the original content, author bootstrap and
unchanged active document PNG
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.
The page executed LibJS without a JavaScriptCore context.

With Clang disabled, the stage trace reopened 3,205
bodies and ran 311,826 native entries,
9,345,303 direct native steps and
1,166,091 native binding-hint hits.
The main thread used 31,724,950,611 instructions through PNG encoding
including tracing. The exclusive scopes attributed 6,303,571,905
instructions to Promise jobs and 5,364,144,809 to queued microtasks.
Both system stack-sampling attempts timed out. A separate injected
frame-pointer sampler captured 1,819 main-thread wall samples, 308
with a compiled LibJS entry on the stack. Four leaf samples in the
generic array accessor came from hashing string keys for a Map lookup.
The stack samples include waits and instrumentation. The browser and
guard exited zero in all five diagnostic visits.

Commit `27a7cc729` returns a single tagged value from compiled binding
lookups. The existing internal empty marker requests fallback and
ordinary JavaScript `undefined` remains a successful read. A cached
lookup walks only its intermediate declarative environments before
checking the live target. Tests cover deletion, TDZ and live module
imports as well as `undefined`.

The release fixture repeatedly called two compiled closures over
different lexical records, with a verified checksum of 4,620,000.
Both diagnostic runs reopened the same native library without Clang
and executed 440,001 native entries, 6,380,007 direct steps and
2,200,000 hits. Separate timed trials used the same generated library
SHA-256
`701acd039e72ce841847e09b9fb66c0eafe670646a489967c9ab5556e8f8784a`
with diagnostics off. The hardware counter covers each standalone
process from launch through exit. The one-minute host load was 2.20
on 18 logical CPUs. Every fixture and memory guard exited zero.

| Pair | Previous binding lookup | Candidate |
| --- | ---: | ---: |
| 1 | 2,060,927,827 | 1,868,352,259 |
| 2 | 2,061,089,562 | 1,871,202,783 |
| 3 | 2,061,195,448 | 1,866,759,377 |
| 4 | 2,060,819,566 | 1,867,081,075 |
| 5 | 2,061,596,989 | 1,867,145,677 |
| 6 | 2,061,122,867 | 1,870,518,383 |

The medians were **2,061,106,214.5** and **1,867,748,968.0**
instructions, a **9.38%** component reduction. The native binding
and module-graph tests passed in default GC, `-gc none`, and
poisoned preallocation. The no-GC retries used private RAM for V's
tool cache and the focused native test caches. With V `0.5.2 3c6a222`,
both exact AST comparisons passed 99 fixtures and retained the
existing `classes.js` difference.

## Reusing string keys in compiled LibJS workloads

Maps and Sets can now remember the positions of up to 16 long
string keys. The lookup checks the active entry and the string
identity before using the position. Equal strings with different
identities, collisions and stale positions use the existing hash
lookup. The table stores only entry positions.

A standalone release fixture ran 900,000 Map reads over 12 recurring
string keys and verified a checksum of 5,850,000. Both variants used
the exact same executable and generated library (SHA-256
`dddebb886cfaf8a0741fd5ae4fb2dcc35b2f6eefc4372f5f70a60c5743a3e899`),
with the Clang executable replaced by `/usr/bin/false`. The
diagnostic visits both executed 10,875,007 direct native steps and
1,800,000 binding-hint hits. The timed runs disabled diagnostics and
measured each process from launch to exit. The one-minute host load
at the first run was 3.84 on 18 logical CPUs. All runs and the memory
guard exited zero.

| Pair | String positions disabled | String positions enabled |
| --- | ---: | ---: |
| 1 | 2,628,214,043 | 2,417,540,131 |
| 2 | 2,617,838,653 | 2,408,392,698 |
| 3 | 2,616,230,812 | 2,406,515,822 |
| 4 | 2,618,487,320 | 2,409,780,794 |
| 5 | 2,622,483,247 | 2,406,996,207 |
| 6 | 2,622,009,160 | 2,408,832,860 |

The medians were **2,620,248,240.0** and **2,408,612,779.0**
instructions, an **8.08%** component reduction. A separate change
to iterate UTF-16 units directly showed no measurable benefit and
was reverted. Its medians were 2,598,306,218.5 and 2,598,374,362.5
instructions on the same fixture.

Commit `23c46c13a` includes checks for colliding positions, equal
UTF-16 strings with different identities, deletion, reinsertion and
clear. The binding lookup, Map and Set tests each passed under
default GC, `-gc none`, and poisoned preallocation. The persistence
test also reopened and executed native code with Clang disabled.

## Running Apple Clang's frontend in the LibJS compiler driver

Commit `c819b5d3d` runs the Clang frontend inside its driver for
Apple silicon FastISel builds. LibJS uses the same C mode, optimizer
flags, JavaScript input and binary cache identity. The separate
frontend remains available through
`VOX_LIBJS_NATIVE_COMPILER_INTEGRATED=0`. The capture audit recognizes
the new invocation only for the same pinned compiler and matching
private cache paths. [Clang release notes](https://releases.llvm.org/10.0.0/tools/clang/docs/ReleaseNotes.html)

A component test compiled the same three captured 128-body batches
with Apple Clang 21.0.0 and the macOS 27.2 SDK. Every variant produced
byte-identical object files with all 128 native exports. Each value
is a three-run median. The separate total adds the driver-only
median and the median of a separate direct invocation of the
same frontend command. The integrated reading covers the driver
and its in-process frontend together. The counter stops at object
emission and excludes the linker.

| Batch | Separate, full source | Integrated, full source | Separate, PCH | Integrated, PCH |
| --- | ---: | ---: | ---: | ---: |
| 1 | 469,932,452 | 429,812,867 | 389,675,010 | 349,240,270 |
| 2 | 489,136,776 | 449,066,829 | 408,798,424 | 368,540,340 |
| 3 | 528,562,286 | 488,052,962 | 448,975,731 | 408,278,255 |

Integrated compilation reduced the measured full-source counts by
**7.66–8.54%** and the PCH counts by **9.06–10.38%**. Both component
drivers and guards exited zero.

V `0.5.2 3c6a222` passed the native preamble and binary-operand
checks in default GC and `-gc none`. The preamble check also passed
under literal `-prod` with poisoned preallocation and with the
separate frontend selected. All 73 ownership and observer tests
passed. The initial AST driver build ran out of disk space. After
moving the compiler outputs to RAM and rerunning the two binaries,
each exact AST check passed 99 fixtures and retained the existing
`classes.js` mismatch.

The automatic production build exhausted disk space while writing
generated C. Managed retries placed compiler output on the private
RAM volume. One reduced-partition attempt failed while staging AVIF.
Two attempts reached a compiler-module staging error. The matching
33-unit parallel `-prod` build compiled and signed the browser, then
`ditto` hit the physical volume's space limit while staging the signed
executable for publication. The shared production bundle stayed at
`b4f5ad063`. The archived Brave comparison below therefore covers
the precompiled-header change. The in-process change has component
and focused runtime results and still needs a published browser run.

## Reusing Clang preambles for LibJS native compilation on December 3, 2026

Commit `b4f5ad063` caches a Clang precompiled header for the
common C portion of large Apple silicon FastISel batches. Each
batch still builds its own JavaScript bodies and operand tables.
Small or optimized batches use the ordinary compiler path. The
cache identity for a compiled library still covers the complete
generated program. Concurrent publishers preserve the identity of
the common header. If Clang rejects the cached PCH, the batch
compiles its complete source and a later batch can rebuild the
header. The existing capture audit recognizes the pinned Clang
driver and its frontend only with matching private job paths.
`VOX_LIBJS_NATIVE_COMPILER_PREAMBLE=0` selects full C compilation
on the same executable.

### Compiler and runtime diagnostics

Three 128-body batches came from an original-origin ChatGPT archive
replay on the 33-unit `4efddc074` production build. The replay
matched the active document reference and installed 4,111 bodies.
Each captured batch used Apple Clang 21.0.0, the macOS 27.2 SDK,
`-O0 -std=c11 -fno-strict-aliasing` and FastISel. The hardware
counter covers the direct `clang -cc1` child through object emission
and excludes linking. Each row is the median of three alternating
runs. Both variants exported all 128 entries and produced objects
of the same size.

| Batch | Full C instructions | Reused preamble instructions | Reduction |
| --- | ---: | ---: | ---: |
| 1 | 426,771,776 | 346,471,226 | 18.82% |
| 2 | 445,979,337 | 365,800,095 | 17.98% |
| 3 | 485,907,638 | 404,885,987 | 16.67% |

The shared header cost 243,674,384 instructions once and occupied
1,441,356 bytes. It took roughly four similar batches to recover
that instruction cost. Separately compiling and linking a common
runner reduced the body compiler by roughly 60 million instructions
per batch. Handwritten ARM64 entry stubs increased the component
count by 5.25–7.89%. Neither experiment is part of the build.
The compiler component and source-capture guards exited zero.

A separate warm, instrumented archive visit on the previous bundle
reopened 2,586 native bodies with Clang disabled. It ran 240,201
native entries and 8,680,197 direct steps and passed full content,
author bootstrap and exact active 1× pixels. Its independent main
thread retired 31,521,969,443 instructions through PNG encoding.
The exclusive trace recorded 6,232,194,372 in 520 promise jobs and
5,326,528,915 in 44 queued microtasks. Seven heap collections took
1,275,835,572 exclusive instructions. The diagnostic process
inherited a shared coalition, so only the main-thread readings
are used. An earlier system stack sampler timed out before
producing a sample. Both warm browser runs and guards exited zero.
The instrumented readings describe where the work happened.

### Focused verification

V `0.5.2 3c6a222`, with `-enable-globals -memory-limit 10G -cc clang`,
passed native preamble reuse and rejection recovery, binary operands,
bulk native function and cache completion tests in default GC,
`-gc none`, and poisoned `-prealloc -gc none -d vox_js_heap`. The
preamble execution test also passed under literal `-prod` with
explicit runtime checks. The 73 observer tests passed. Both
exact AST runs exited 1 with 99 passing fixtures and the existing
`classes.js` difference.

### Production build and native execution

The automatic build exhausted disk space while emitting the adblock
worker's C. The first managed retry put compiler output on the private
RAM volume and ran out of space while staging the app icon. The next
guarded retry published the 33-unit parallel production build from
`b4f5ad063`, with executable SHA-256
`2448d0972af3976cab81eb0113fea3f39ac0c039ae32c9ae09fd43e8914eaa38`.
Its verified inputs included local changes. Production startup and the
separate explicit LibJS headless smoke passed.

The active 1× archive visits matched the unchanged document PNG
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`
with the original content and author bootstrap. LibJS executed without
a JavaScriptCore context. The full-C cold visit installed 5,392 bodies
in 43 compiler invocations. The PCH cold visit installed 4,752 bodies
in 38 invocations, all of which logged PCH use. These instrumented
visits establish eligibility and retain different completion schedules.
The first diagnostic wrapper stopped while formatting the successful
full-C capture. The corrected PCH and warm diagnostics had zero browser
and guard exits.

A fresh process reopened 2,943 native bodies with Clang disabled.
It executed 260,710 native entries and 8,553,585 direct steps.
Untrained functions still produced cache misses, and the disabled
compiler recorded a failed attempt. A second cold visit with the
existing one-batch eager setting installed 5,136 bodies and executed
197 entries and 1,840 direct steps before the PNG checkpoint. Its
browser exited zero and its guard exited 125 for remaining children.

The separate live signed-out visit loaded the composer over the
configured proxy, installed 4,880 native bodies and executed 72
entries and 1,459 direct steps. The browser exited zero, and the guard
exited 125 for remaining children. In a separate interactive check,
the first mobile composer had a different focused element ID. The
corrected check entered the full text through native input, confirmed
it in the DOM and sent Return. The browser logged
`lightweight_web_app_entry_transport_failed initial transport_error`
and no user or assistant conversation row appeared. At the last
audit it had reopened 3,312 bodies and executed 1,075,225 native
entries without JavaScriptCore. The browser exited zero, and the
functionality check and guard exited 1 because the reply timed out.

### Archive comparisons

All comparisons retained the sealed archive manifest
`7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`
and unfocused 2× PNG
`6e81a153394cf640168483ae1979025df0271c4886a6f44e83792d548106028e`.
The Brave launcher and framework were
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
The installed version was Brave 158.1.100.59, Chrome/158.0.8127.92.

The first cohort produced four valid pairs and ended during pair
six after writes to the physical PID registry failed. Its fifth Vox
ownership scan also recorded disk errors. The strategy preflight on
that registry stopped with zero complete trials. Moving the registry
to RAM fixed those writes. One more default attempt failed after Brave
could not create its startup socket. Both launches in the later
cohorts received `TMPDIR` and `MAC_CHROMIUM_TMPDIR` on the same private
RAM volume. Chromium uses the latter for its macOS temporary path.
[Chromium source](https://chromium.googlesource.com/chromium/src/%2B/refs/tags/146.0.7680.180/base/files/file_util_apple.mm)

| Attempt and pair | Vox coalition | Brave lower–upper | Result |
| --- | ---: | ---: | --- |
| First 1 | 39,780,736,413 | 16,923,726,827–16,951,443,295 | Passed |
| First 2 | 38,690,883,805 | 16,727,406,021–16,773,070,988 | Passed |
| First 3 | 42,156,898,889 | 16,797,997,541–16,835,303,275 | Passed |
| First 4 | 35,883,962,299 | 16,676,986,083–16,692,171,943 | Passed |
| First 5 | 40,114,821,343 | 16,643,286,382–16,680,335,580 | Vox ownership rejected |
| First 6 | — | 16,569,868,696–16,597,283,842 | PID registry failed |
| RAM registry 1 | 54,487,122,082 | — | Vox ownership and Brave launch failed |

The final default comparison used the published worktree inputs, original author scripts, five seconds of settling, and an unfocused 1024×768 viewport at 2×. Both browsers used private profiles and browser caches. OS filesystem and shader caches were retained. The exclusive coalition counter includes owned helpers. Vox reads it after PNG encoding. Brave reads it on either side of CDP capture and delivery.

| Pair | Vox coalition | Brave lower–upper | Vox process | Native bodies | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| 1 | 37,017,756,513 | 16,577,562,243–16,622,665,441 | 28,360,081,073 | 528 | Passed |
| 2 | 39,878,244,405 | 16,724,356,055–16,740,263,874 | 28,181,365,328 | 400 | Passed |
| 3 | 37,056,501,742 | 16,718,016,806–16,761,122,298 | 29,432,061,547 | 656 | Ownership rejected |
| 4 | 35,747,861,615 | 16,631,913,728–16,669,599,416 | 28,225,965,064 | 528 | Ownership rejected |
| 5 | 37,614,813,189 | 16,620,963,195–16,645,603,816 | 28,305,485,930 | 528 | Ownership rejected |
| 6 | 41,415,353,399 | 16,706,324,972–16,744,137,529 | 28,150,109,973 | 400 | Passed |
| 7 | 38,802,814,148 | 16,701,359,949–16,716,374,837 | 28,176,735,687 | 656 | Passed |

Independent verification found **14/14 exact content and pixel captures**. 14 browser processes had zero kernel or cleanup exits. One-minute launch loads were 3.58–5.64 on 18 logical CPUs. The driver and guard exited 1. The guard adopted 66 process identities, reported 889,749,504 bytes peak RSS, and reported no adoption error.

The 4 ownership-valid pairs had medians of **39,340,529,276.5 Vox** and **16,703,842,460.5 Brave lower-bound** instructions. The highest admitted Vox total divided by the lowest Brave lower bound was **2.4983×**.

The separate strategy comparison alternated full-C and PCH Vox launches in two-trial blocks on the same executable. Brave, the original content and the capture policy stayed fixed. Native compilation was active in both Vox variants.

| Trial | Header | Vox coalition | Vox process | Native bodies | Vox audit | Brave lower–upper |
| --- | --- | ---: | ---: | ---: | --- | ---: |
| 1 | Full C | 41,574,890,465 | 28,152,203,070 | 270 | Passed | 16,627,834,871–16,672,755,310 |
| 2 | Reused | 38,734,663,499 | 28,043,047,929 | 400 | Passed | 16,672,457,834–16,704,219,139 |
| 3 | Reused | 37,042,174,870 | 28,078,381,050 | 528 | Ownership rejected | 16,610,791,083–16,613,701,497 |
| 4 | Full C | 37,118,296,873 | 28,207,181,200 | 528 | Passed | 16,597,423,927–16,642,521,025 |
| 5 | Full C | 40,648,580,171 | 28,088,921,134 | 400 | Passed | 16,662,113,519–16,687,222,825 |
| 6 | Reused | 39,608,189,261 | 28,136,932,625 | 400 | Passed | 16,630,318,970–16,637,149,489 |
| 7 | Reused | 37,731,912,332 | 28,133,438,672 | 400 | Passed | 16,686,513,653–16,724,786,677 |
| 8 | Full C | 36,678,698,815 | 28,101,076,610 | 656 | Passed | 16,782,721,558–16,816,224,153 |

Independent verification found **16/16 exact content and pixel captures**. 16 browser processes had zero kernel or cleanup exits. One-minute launch loads were 3.37–4.35 on 18 logical CPUs. The driver and guard exited 1. The guard adopted 76 process identities, reported 873,365,504 bytes peak RSS, and reported no adoption error.

3 matched blocks passed both browser audits. Full-C and PCH medians were **40,648,580,171.0** and **38,734,663,499.0**. Paired full-C minus PCH differences were +2,840,226,966, +1,040,390,910, -1,053,213,517 instructions.

### Broader verification

The first screenshot runs hit disk limits in temporary-file creation
and in the system image utility. The guarded final rerun on the same
pinned production build passed all six pixel-comparer controls.
Sixteen of 20 visual cases matched exactly, including all nine SVG
cases. `canvas-text` passed its existing fuzzy limits. The retained
upstream differences were 6,106 pixels in `inline-node`, 2,345 in
`ordered-list` and 9,976 in `text-decorations`. Those three same-build
control and candidate captures matched exactly. The final visual
guard exited zero. After module staging also hit the disk limit, all
11 GG suites passed against the production-staged module path,
and the renderer guard exited zero.

## Sharing bytecode preparation with the native compiler on December 3, 2026

Commit `4efddc074` shares uncalled-module bytecode preparation
between the native compiler and the cache completion helper. When a cold document queues a module
for native preparation, the VM keeps its incomplete bytecode-cache
record available to that work. The native batch records bytecode
through the existing compiler path. When it covers the module, the
existing cache writer can publish the finished file. Unrelated
helper jobs continue, and a failed write, cancelled native tier,
or document closure returns unfinished files to the helper. The cache stores the bytecode produced for native compilation.
`VOX_LIBJS_NATIVE_TEMPLATE_BYTECODE=0` selects the separate helper
policy on the same build.

The preceding 33-unit parallel build at `b7b65cb54` had executable
SHA-256 `4a01738a61d2803ac6c1d635b452feca64e07bae9819e508af6cb41b0430d247`.
It ran 140 bytecode helper jobs
in a 10-second original-origin archive diagnostic and left 164
complete bytecode cache files after shutdown. It installed 2,960
native bodies by capture. The separate helper-off experiment below
in the preceding section motivated the overlap investigation.

### Focused verification

V `0.5.2 3c6a222` ran the native module templates, native cache
completion, and bytecode-cache tests with `-enable-globals
-memory-limit 10G -cc clang`. All three files passed in default GC,
`-gc none`, and `-prealloc -gc none -d vox_js_heap` with both arena
and retired-heap poisoning. The native-template regression also
passed under literal `-prod` with explicit runtime checks. It
verified full bytecode reuse and native execution with Clang
disabled, completion of unrelated jobs, and handoff after closing
the tier and after a destination write failure. The forced failure
also exposed an invalidated error message from the writer scratch
arena. The cache writer now copies that message before retiring
the arena.

A standalone V probe reproduced the local production compiler
eliding assert operands. The original `-prod` code-cache suite
therefore stopped on a missing cache after skipping the operations
inside its asserts. The retained `-prod` feature checks execute
setup and validate results outside assertions. Both exact AST
checks passed 99 of 100 with the existing `classes.js` mismatch.

### Production and cache reuse

The first managed build ran out of space while writing the parallel
C header. A guarded retry used the private RAM compiler-scratch
volume and published the 33-unit parallel `-prod` build with executable
SHA-256 `3750b992e8636d01ce96b85edaf021db874561612c2f32fdfa3d10225ff7a1cc`.
Its verified inputs included local changes. Explicit LibJS headless
smoke and its guard exited zero.

Separate 13-second original-origin archive visits used the same
executable and fresh private profiles. Both matched the unchanged
active 1× PNG `3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`,
passed full content and author bootstrap, and executed with
JavaScriptCore uninitialized. Each installed 4,240 native bodies
in 34 successful compiler invocations by capture. Both recorded
zero native entries at that cold checkpoint.

The separate-helper control recorded 140 jobs across 26 helper
batches. The shared variant recorded 120 jobs across 10 batches
and logged 20 files completed by the native-template path. Those
20 source texts totaled 110,579 bytes. The count includes jobs
logged after the browser closed. Both runs left 164 complete files,
zero partial files, and 56,814,138 bytes of bytecode cache after
their helpers drained. All 164 cache paths and SHA-256 values matched.
The native preparation therefore replaced helper work for those files. Work handed off after close can also move beyond the PNG
checkpoint.

A fresh browser process reopened 2,664 compiled bodies with
`/usr/bin/false` as its compiler. It ran 223,298 native entries and
8,719,729 direct steps with zero completed compiler invocations.
It matched the same page and PNG, queued zero helper jobs, and kept
the 164 complete files. All three browser exits and the diagnostic
guard exit were zero. The guard adopted three browser PIDs and
reported peak RSS of 781,139,968 bytes without adoption errors.

### Same-build cold instructions

A separate eight-run strategy diagnostic used the sealed original
archive, the unchanged unfocused 2× document reference, five
seconds of settling, and fresh private profiles and caches.
Vox alternated separate and shared preparation in two-trial blocks,
reversing the order on successive blocks. Native compilation
remained enabled in every trial. Both engines used exclusive
coalition readings from launch through PNG capture. The benchmark
also launched Brave alongside each Vox trial, but these alternating
Vox policies form a component comparison within Vox.

| Trial | Bytecode preparation | Vox coalition at encoding | Vox process instructions | Native bodies at capture | Completed native-template modules |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | Separate | 50,084,751,959 | 28,321,762,190 | 525 | 19 |
| 2 | Shared | 41,568,845,920 | 27,748,649,075 | 265 | 18 |
| 3 | Shared | 39,316,774,146 | 27,805,393,533 | 400 | 19 |
| 4 | Separate | 45,311,149,080 | 28,327,923,253 | 528 | 19 |
| 5 | Separate | 43,719,817,752, ownership rejected | 28,395,474,685 | 528 | 20 |
| 6 | Shared | 38,470,229,145 | 28,271,777,189 | 400 | 19 |
| 7 | Shared | 39,500,102,258 | 28,189,799,214 | 400 | 18 |
| 8 | Separate | 42,936,447,206, ownership rejected | 28,314,882,354 | 528 | 20 |

All 16 captures independently matched full content, original
bootstrap and exact pixels. All browsers exited zero. The two
admitted matched Vox pairs saved **8,515,906,039** and
**5,994,374,934** instructions. Their medians were
47,697,950,519.5 for separate and 40,442,810,033.0 for shared
preparation, a **15.21%** reduction. Ownership
rejected the separate-preparation capture in each of the last two
blocks. All other captures passed the ownership audit. One-minute
launch loads were 4.13–6.10 on 18 logical CPUs. The diagnostic driver
and guard exited 1, and independent verification exited zero.
The guard reported 77 adopted processes, no adoption errors, and
871,235,584 bytes peak sampled RSS.

A separate live guest visit loaded the composer in LibJS with
JavaScriptCore uninitialized. It installed 5,776 native bodies and
executed 90 native entries and 1,363 direct steps at capture. The
live page still reported `lightweight_web_app_entry_transport_failed
initial transport_error`. Browser and guard exited zero. Prompt
submission remains unverified.

### Default cold comparison against Brave

The first default attempt retained a Vox encoding checkpoint of
37,764,328,289 instructions with exact content and PNG. Brave failed
to create its startup socket directory and never opened the debugger.
The driver and guard exited 1 with one attempted pair, and Brave
had no capture or kernel status. The fresh cohort supplied the same
private RAM-volume `TMPDIR` to both LaunchServices launches.

The new seven-pair cohort used unchanged original-origin author
scripts, fresh private browser profiles and caches, and five
seconds of settling at an unfocused 1024×768 viewport and 2× scale.
OS filesystem and shader caches were retained. Exclusive coalition
counts start at browser creation. Vox samples after PNG encoding.
Brave's lower and upper readings bracket CDP capture and delivery.
The manifest and retained PNG SHA-256 were
`7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`
and `6e81a153394cf640168483ae1979025df0271c4886a6f44e83792d548106028e`.
Brave 158.1.100.59 reported Chrome/158.0.8127.92. The launcher and
framework SHA-256 were
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
One-minute launch loads were 5.77–7.30 on 18 logical CPUs.

| Pair | Vox coalition at encoding | Brave coalition interval | Vox process instructions | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 37,495,287,694, ownership rejected | 16,758,893,461–16,771,418,907 | 28,118,065,219 | 528 |
| 2 | 41,321,781,024 | 16,665,407,941–16,698,331,804 | 29,227,524,461 | 528 |
| 3 | 37,483,241,882 | 16,693,236,013–16,718,377,911 | 28,099,868,445 | 528 |
| 4 | 40,407,514,839 | 16,647,945,030–16,675,556,829 | 28,266,009,166 | 528 |
| 5 | 42,213,150,005 | 16,627,743,267–16,669,893,608 | 28,249,251,970 | 269 |
| 6 | 41,844,937,809 | 16,647,554,084–16,660,605,432 | 28,345,543,001 | 272 |
| 7 | 41,925,592,461 | 16,641,818,169–16,650,966,036 | 29,661,402,833 | 656 |

All 14 captures independently passed full content, author bootstrap
and exact pixels. Every browser exited zero. The ownership audit
rejected the first Vox task set. The six admissible pairs had medians
of **41,583,359,416.5 Vox instructions** and **16,647,749,557.0
Brave lower-bound instructions**. The highest admissible Vox count
divided by the lowest Brave lower bound was **2.5387×**.
The benchmark and guard exited 1. The guard reported 67 adopted
process identities, peak sampled RSS of 868,958,208 bytes, and no
adoption errors. The result remains above the Brave target.

### Broader verification

The admitted same-build differences exceeded the 5,000,000
instruction checkpoint. Six pixel-comparer controls passed.
Of 20 production screenshot and reftest cases, 16 matched exactly,
including all nine SVG cases. `canvas-text` passed its retained
fuzzy limits. The three existing upstream differences were 6,106
pixels in `inline-node`, 2,345 in `ordered-list`, and 9,976 in
`text-decorations`. Each rerender with the separate helper policy
matched the same-build candidate pixels exactly. The visual
guard exited zero.
All 11 staged GG renderer suites passed, and their guard exited
zero. The two exact AST checks retained the existing `classes.js`
difference.

## Binary operand tables for LibJS native compilation on December 3, 2026

On Apple silicon, commit `53e0b07f8` passes bulk FastISel operand
tables to system Clang in one little-endian file. The compiler assembles
it into read-only storage and the generated native functions use
32-bit-aligned aliases. The library key hashes the bytes as well
as the generated program. The private absolute path is added to
the compiler input after deriving the key. The portable C emitter
is retained for other compilers and build modes.
`VOX_LIBJS_NATIVE_BINARY_TABLES=0` selects it on the same executable.

### Compiler component

A guarded cold visit on the 33-unit `899adb932` production build
captured the generated C inputs for the original ChatGPT script
archive. The browser exited zero and its active PNG matched the
existing `3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`
reference. The initial content audit omitted button ARIA labels
and failed the complete content gate. The batch files are used for
the compiler diagnostic only. The browser had 3,597 installed
bodies in 29 compiler invocations at shutdown.

Three matched 128-entry translation units used Apple Clang
`2100.4.1.1`, arm64, the macOS 27.2 SDK, `-O0 -std=c11
-fno-strict-aliasing`, and FastISel. The translation kept the order
and numbers of operands in each table. Each object exported all 128
native entries. Hardware readings cover the direct `clang -cc1`
process through object emission and precede zombie reaping. The
linker and browser were outside this component. All final compiler
invocations and their guard exited zero.

| Batch | C literals | Binary operand tables | Median reduction |
| --- | ---: | ---: | ---: |
| 1 | 489,415,400 / 491,112,433 / 482,228,078 | 456,350,407 / 449,525,798 / 454,320,012 | 7.17% |
| 2 | 518,858,908 / 527,026,096 / 527,349,770 | 482,289,608 / 489,800,306 / 480,306,061 | 8.49% |
| 3 | 516,384,979 / 517,868,385 / 517,727,660 | 456,644,324 / 455,815,474 / 457,432,585 | 11.80% |

Control C inputs had SHA-256 values
`630312cf39cd82ea97caa7625373110f83fed895552735710f35be2d038ba2ab`,
`b21d441df85d4debe15781e30316b3c09d33277619530cc8c050b51c2a8b1665`,
and `38bf31826ae637fb04455b12c382e14bd22355860eee6e2cd239e6f4efa51c11`.
The C source sizes were 434,225, 543,539, and 800,490 bytes.
Candidate C plus binary bytes were 113,937 + 161,296,
124,630 + 209,196, and 117,485 + 339,972. Object bytes were
247,368 to 243,192, 302,920 to 298,800, and 427,680 to 423,488.

### Focused verification

V `0.5.2 3c6a222` ran the native tables, whole-function plans,
helper spans and background completion tests with `-enable-globals
-memory-limit 10G -cc clang`. All four files passed in default GC,
`-gc none`, and staged `-prod -prealloc -gc none -d vox_js_heap`
with both arena and retired-heap poisoning. The three emitter and
execution suites also passed with the portable control enabled.
The regression checks that two libraries with identical generated
programs and different table bytes have different identities. It
loads the published output through a cache hit and exercises an
absolute private path containing spaces, quotes and non-ASCII text.
The exact upstream AST checks returned 99 of 100 in both GC modes,
with the existing `classes.js` mismatch.

### Published cold and warm replay

The 33-unit parallel `-prod` build verified its inputs and had
executable SHA-256
`3842acd3c744e38154618aca0051552d2873d225fa1890bc747d053b2c969913`.
The build inputs included local changes. LibJS headless smoke and
its guard exited zero.

Separate fresh-profile diagnostics trained both emitters at active
1× scale with 21 seconds of observation. Each installed 7,952
bodies through shutdown. The observer independently recovered 63
binary payloads from the candidate's private compiler jobs and
found the exact bytes in the published libraries. The candidate
cache contained 63 128-body receipts and one 16-body receipt. At
capture the candidate had executed 16 native entries and 534
native steps. The portable control executed zero native entries
in its training capture.

Fresh revisits reopened 3,910 bodies with the portable emitter and
3,920 with binary tables. The latter executed 361,694 native
entries and 13,267,288 direct steps. The former executed 362,519
native entries and 13,181,989 direct steps. Both used
`/usr/bin/false` as the compiler and recorded zero completed
compiler invocations. Uncovered cache entries reached the
intentionally failing compiler command during both revisits.
These activation checks used independently trained caches.

Four alternating cold pairs on the same executable used a fixed
five-second observation setting, active 1× render, and fresh
browser, HTTP, bytecode and native caches. Every capture passed
full content, author bootstrap, and the retained exact active PNG
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.
Every visit executed with LibJS and JavaScriptCore uninitialized.
The counters cover the Vox process from launch through PNG
encoding. External compiler instructions are outside this interval.

| Pair | Portable C tables | Binary tables | Installed bodies at capture, portable / binary |
| --- | ---: | ---: | ---: |
| 1 | 28,459,622,960 | 27,791,020,460 | 400 / 272 |
| 2 | 28,131,848,755 | 27,788,241,611 | 656 / 656 |
| 3 | 28,110,561,089 | 27,770,154,852 | 656 / 527 |
| 4 | 29,690,934,795 | 28,996,956,871 | 654 / 784 |

The medians were 28,295,735,857.5 and 27,789,631,035.5, a **1.79%**
reduction. The four within-pair savings were 668,602,500,
343,607,144, 340,406,237 and 693,977,924 instructions. The overall
ranges overlapped. Host launch loads were 6.28–7.60 on 18 logical
CPUs, and the fixed observation window included different numbers
of completed batches. All browser exits and the guard exit were
zero. The guard adopted 12 browser PIDs and sampled a peak aggregate
RSS of 857,079,808 bytes without adoption errors.

The separate live guest visit loaded the composer and installed
7,184 bodies. LibJS executed 6,836 native entries and 161,196
direct steps by capture. The startup transport warning
`lightweight_web_app_entry_transport_failed initial transport_error`
recurred. The browser and guard exited zero. This visit verified
composer load and left prompt submission unverified.

### Cold comparison against Brave

Seven alternating pairs used unchanged original-origin replay,
fresh private profiles and caches, five seconds of settling, and
an unfocused 1024×768 viewport at 2× scale. The OS filesystem and
shader caches were retained. Exclusive coalition counts start at
browser creation. Vox's counter follows PNG encoding. Brave's
lower and upper readings bracket CDP capture and delivery.
The manifest and retained PNG SHA-256 were
`7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`
and `6e81a153394cf640168483ae1979025df0271c4886a6f44e83792d548106028e`.
Brave 158.1.100.59 reported Chrome/158.0.8127.92. The launcher and
framework SHA-256 were
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
One-minute launch loads were 6.46–8.47 on 18 logical CPUs.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions | Vox compiled bodies at capture |
| --- | ---: | ---: | ---: | ---: |
| 1 | 50,016,000,609, ownership rejected | 16,641,597,755–16,658,077,150 | 29,586,332,518 | 784 |
| 2 | 48,644,243,354 | 16,600,386,773–16,613,547,541 | 28,476,151,785 | 656 |
| 3 | 50,019,390,683 | 16,570,464,807–16,597,063,673 | 28,321,811,888 | 527 |
| 4 | 47,840,675,335 | 16,733,927,937–16,746,264,905 | 28,221,794,726 | 656 |
| 5 | 46,875,275,371 | 16,585,470,106–16,594,870,300 | 28,537,978,306 | 784 |
| 6 | 45,587,286,489, ownership rejected | 16,655,736,849–16,673,720,121 | 28,407,794,100 | 784 |
| 7 | 51,160,632,485 | 16,548,346,545–16,567,243,990 | 28,425,612,946 | 656 |

All 14 browsers exited zero. The independent verifier passed all
14 captures for full content, original bootstrap, and exact
pixel equality. Vox executed the page under LibJS without a
JavaScriptCore context. The ownership audit rejected Vox pairs
1 and 6. The five admissible pairs had medians of
**48,644,243,354 Vox instructions** and **16,585,470,106 Brave
lower-bound instructions**. The highest admissible Vox count
divided by the lowest Brave lower bound was **3.0916×**. The
benchmark and guard exited 1. The guard reported 65 adopted
process identities, a peak sampled RSS of 858,537,984 bytes, and
zero adoption errors. The Brave performance target remains open.

The first preflight ended before either browser launched because
the existing `pixel_diff` executable aborted. A fresh guarded
build of `tools/pixel_diff.v` passed the sealed-reference preflight
and was pinned across all seven pairs. Fixture references and
limits were retained.

### Bytecode completion diagnostic

Four extra same-build cold comparisons alternated the separate
bytecode-cache completion helper in enabled, disabled, disabled,
and enabled order. Native compilation stayed enabled throughout.
The environment switch for this diagnostic was
`VOX_LIBJS_CODE_CACHE_COMPLETE=0`. The four pairs used the same
original-origin archive, 2× reference and launch-through-PNG
boundaries as the Brave comparison.

| Pair | Bytecode completion | Vox coalition checkpoint | Vox process instructions | Compiled native bodies |
| --- | --- | ---: | ---: | ---: |
| 1 | Enabled | 47,981,850,981 | 29,626,858,312 | 784 |
| 2 | Disabled | 38,309,329,736 | 28,129,329,467 | 528 |
| 3 | Disabled | 39,363,968,391, ownership rejected | 28,115,956,172 | 656 |
| 4 | Enabled | 46,332,020,880 | 28,360,126,760 | 656 |

All eight captures passed full content and exact pixel checks.
All browsers exited zero. The driver and guard exited 1, and
independent verification exited zero. The guard adopted 41
process identities and sampled a peak RSS of 869,105,664 bytes.
One-minute launch loads were 5.19–7.04. The one admitted helper-off
run remained slower than its Brave lower bound of 16,595,545,395
instructions. Compiler progress and browser-process work also
varied, so these four trials do not isolate the helper's CPU cost.
The shipped bytecode completion policy stays enabled.

### Broader verification

The paired process differences each exceeded the 5,000,000
instruction checkpoint. Six pixel-comparer controls passed.
Of 20 production screenshot and reftest cases, 16 were exact,
including all nine SVG tests. `canvas-text` passed its existing
fuzzy limits. The three existing upstream differences were
6,106 pixels in `inline-node`, 2,345 in `ordered-list`, and 9,976
in `text-decorations`. On the pinned build, all three rerenders
using portable tables matched the candidate PNGs exactly. The
visual guard exited zero.
The 11 staged GG renderer suites and their guard passed. Both
exact AST checks kept the existing `classes.js` difference.

## Origin-thread LibJS compiler completion on December 3, 2026

Commit `d0e137428` notifies the browser when a background native
library is ready. A document installs it at the next idle boundary
without keeping a repeating 50 ms poll active while Clang runs.
The timer still handles quiet-period scheduling, work queued after
installation, and any installation deferred by an active VM.
The document cancels its notification before releasing the timer's
capture. A detached result can still publish to disk.
`VOX_LIBJS_NATIVE_COMPLETION_POLL=1` selects timer polling.

The opt-in eager startup path now uses the faster bulk compiler
settings for its bounded early batches. Other startup compilation
retains the existing optimized first batch. Eager startup remains
opt-in through `VOX_LIBJS_NATIVE_CACHE_EAGER_STARTUP=1`.

On the preceding build, native diagnostics showed no compiled
entries at capture in two ordinary cold replays. Enabling eager
startup produced 3,309 and 317 native entries, with 32,526 and
3,314 direct steps. The corresponding browser-process counts were
28,531,427,974 and 29,973,358,747 instructions, versus
28,099,444,783 and 28,197,158,151 for the matched ordinary visits.
All four captures matched the sealed archive's exact active pixels
and full content. This was an instrumented baseline.

Origin-thread delivery and cancellation passed in default GC and
`-gc none`. The eager-batch and completion tests passed with V
`0.5.2 3c6a222`, `-enable-globals -memory-limit 10G -cc clang`,
and the two GC modes. The completion suite and the focused
eager-startup test passed staged `-prod -prealloc -gc none
-d vox_js_heap` with arena and retired-heap poisoning enabled.
The older staged cold-queue test hit an array bounds panic with or
without the eager startup setting and also with both poison
checks disabled. A standalone browser test build
was stopped by the memory guard, and a separate check with staged
modules exhausted V's 10 GiB compiler limit. Both exact upstream
AST runs returned 99 of 100 and retained the `classes.js` mismatch.

### Published build and matched replay

The published executable SHA-256 was
`87da916b2ea52c2db527ca41bdc2387f4d5888ddacdf4d9d3432f82404f0abb6`.
The managed build used 33 C units with V `-prod -parallel-cc`.
Its verified checkout inputs included local changes. The LibJS
headless smoke and its guard exited zero.

Fresh one-scale replays of the sealed archive used default cold
private profiles and a fixed five-second observation setting.
Every visit executed in LibJS with JavaScriptCore uninitialized.
HTML bootstrap, full content, browser exits and exact active PNG
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`
passed throughout. The diagnostic notification run recorded nine
completion scopes at capture, 1,040 installed bodies, 189 native
entries and 1,022 direct steps. The diagnostic polling run recorded
zero completion scopes, 656 installed bodies and zero native
entries. A separate eager diagnostic installed 1,046 bodies and
ran 2,375 native entries with 41,136 direct steps. Its non-eager
control installed 654 bodies and ran zero native entries.

The unprofiled pairs below use the same executable. The counts
cover the Vox process from launch through document PNG
encoding. Each variant retains the same instruction endpoint.

| Pair | Timer polling | Completion notification |
| --- | ---: | ---: |
| 1 | 28,245,290,125 | 28,068,469,667 |
| 2 | 28,090,962,033 | 29,021,768,968 |
| 3 | 28,098,351,138 | 28,156,399,337 |
| 4 | 29,358,142,914 | 28,198,709,822 |

Medians were 28,171,820,631.5 and 28,177,554,579.5 instructions.
The notification median was **0.02% higher**, with overlapping
ranges. The two eager timing pairs on notification delivery used
28,135,682,109 and 29,746,814,431 instructions with eager startup
off, and 28,521,739,275 and 29,029,675,836 with it on. Eager
installed 1,180 and 1,064 bodies versus 784 in both controls. Its
process median was **0.57% lower**, with overlapping ranges. The
matched tests establish no page-level instruction saving, so the
5,000,000-instruction broad verification cadence does not advance.
The guard recorded all 16 browser PIDs across the instrumented
and unprofiled runs, with no adoption errors and 826,851,328 bytes
peak aggregate RSS. Both replay and guard exited zero.

The unprofiled launch loads were 5.89–9.18 on 18 logical CPUs.
The preceding instrumented baseline executable was
`96704c493b48d17fd3dc7136dd85349daaf8df7cde91dbab420d65cb323967ac`
at `a8dfdcf81`, also a 33-unit parallel build. Its four browsers
and guard exited zero.

A guarded loopback fixture held the external compiler before it
could run. The document delivered three successful heartbeats
with the expected arithmetic result while the compiler was blocked.
After release, the browser installed five bodies through completion
notification and executed 126 native entries and 657 direct steps.
The final DOM still showed `42`. Browser and guard exited zero.

### Cold comparison against Brave

Seven alternating original-origin pairs used unchanged author
scripts and the sealed archive, fresh private browser profiles,
five seconds of settling at an unfocused 1024×768 viewport and 2×
scale, and retained OS filesystem and shader caches. Exclusive
coalition counts start at browser creation. Vox samples after PNG
encoding. Brave's two readings bracket CDP capture and delivery.
The replay manifest and reference PNG SHA-256 were
`7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`
and `6e81a153394cf640168483ae1979025df0271c4886a6f44e83792d548106028e`.
Brave 158.1.100.59 reported Chrome/158.0.8127.92. Its launcher and
framework SHA-256 were
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
One-minute launch loads were 4.95–6.06 on 18 logical CPUs.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions | Vox compiled bodies at capture |
| --- | ---: | ---: | ---: | ---: |
| 1 | 47,646,988,125 | 16,448,920,079–16,458,739,890 | 29,850,485,286 | 656 |
| 2 | 51,362,198,010 | 16,531,970,235–16,562,309,610 | 29,745,446,338 | 528 |
| 3 | 47,425,751,779, ownership rejected | 16,587,093,488–16,603,767,495 | 28,539,411,502 | 528 |
| 4 | 47,765,260,214 | 16,568,966,814–16,584,126,406 | 28,721,474,644 | 784 |
| 5 | 46,160,500,129, ownership rejected | 16,533,519,281–16,575,287,241 | 28,746,405,311 | 656 |
| 6 | 49,229,243,493, ownership rejected | 16,553,756,545–16,586,135,540 | 29,888,757,905 | 784 |
| 7 | 50,641,265,031 | 16,368,106,921–16,383,083,588 | 28,753,634,097 | 528 |

All 14 captures independently passed exact pixels, full content,
and author bootstrap. The Vox captures executed LibJS with no
JavaScriptCore context. All fourteen browsers exited zero. The
observer could not match the Vox coalition task counts at PNG
encoding in pairs 3, 5, and 6. Two additional tasks were live in
those endpoint readings and were gone by the later stable scans.
The four admissible pairs had medians of **49,203,262,622.5 Vox
instructions** and **16,490,445,157 Brave lower-bound instructions**.
The highest admissible Vox count divided by the lowest Brave
lower bound was **3.1379×**. The benchmark and guard exited 1.
The guard had no adoption errors and recorded 71 process
identities and a peak aggregate RSS of 859,897,856 bytes. The
cohort falls short of the seven-pair requirement and of the 5%
Brave target. Its timings do not establish a cold page saving.

On the live guest homepage, the same build loaded the composer
and recorded 7,184 compiled bodies, 2,733 native entries and
64,395 direct steps at capture. JavaScriptCore remained
uninitialized. The page reported
`lightweight_web_app_entry_transport_failed initial transport_error`.
Browser and guard exited zero. This visit verified homepage load
and left live prompt submission unverified.

## Shared native plans for bulk LibJS functions on December 3, 2026

Commit `56826c797` emits a native entry and an immutable operand
table for bulk-compiled functions of at least twelve instructions.
Entries share compiled code for primitive arithmetic, comparisons,
branches, frame writes, and property reads. A failed guard delegates
the original bytecode PC to the VM. Exceptions and suspension keep
their existing exit positions. The small optimized startup batch
and short bulk functions keep their existing lowering.
`VOX_LIBJS_NATIVE_WHOLE_PLANS=0` selects the per-function emitter.

The guarded fixture checked exact results through native and
interpreted runs, including coercion, length and index guards,
throwing getters, generator suspension and resume, and 224
instruction limits. The final focused function-plan, property
length and property index tests passed with V `0.5.2 3c6a222` in
default GC and `-gc none`. The new fixture also passed in staged
`-prod -prealloc -gc none -d vox_js_heap` with arena and retired-heap
poisoning. The earlier six-file selections covered native primitive
operations, helper runs and cache reuse in both GC modes. Two
property test files initially ran out of disk space when V sent
their temporary caches to `/tmp`. They passed after honoring
`TMPDIR` and running on the private RAM volume. Both exact upstream
AST runs returned 99 of 100 with the existing `classes.js`
mismatch.

### Matched compiler and warm replay

The production checkout inputs were verified and included local
changes. Its 33-unit parallel `-prod` executable SHA-256 was
`3c13dffd6796d5f2d4a101fa8e5d28f1231cc66ec13f94b475de242ab7aa76f5`.
The explicit LibJS headless smoke and its guard exited zero.
Original-origin training at 1024×768 used the retained active 1×
PNG `3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`
and a fixed 20-second observation window. Control and candidate
installed 3,856 and 5,136 bodies in 31 and 41 compiler invocations
by shutdown. Both captures passed content and exact pixel checks
and recorded zero cold native entries. The amounts installed depend
on which background jobs finished in the observation window.

The two production captures shared 3,834 bulk functions by native
cache key. Their emitted sources were assembled in the same key and
export order into 30 pairs of libraries. The candidate used shared
plans for 2,592 of those functions. Three matched 128-body batches
were compiled three times per variant, alternating order. Apple
Clang `2100.4.1.1` used arm64, the macOS SDK, `-O0 -std=c11
-fno-strict-aliasing` and FastISel. The direct `clang -cc1` counts
cover object emission and use the final reading before process
reaping. All compiler and guard exits were zero and every object
retained its 128 entry symbols.

| Batch | Control retired instructions | Shared plans retired instructions | Median reduction |
| --- | ---: | ---: | ---: |
| 1 | 1,413,608,377 / 1,404,037,724 / 1,414,354,927 | 487,472,644 / 485,020,066 / 480,527,629 | 65.69% |
| 2 | 1,642,334,537 / 1,642,287,195 / 1,641,637,904 | 493,310,684 / 493,223,554 / 493,004,861 | 69.97% |
| 3 | 1,979,242,201 / 1,988,891,013 / 1,984,267,429 | 559,877,430 / 552,215,452 / 552,284,627 | 72.17% |

The control and candidate object sizes were 484,808 and 272,080,
584,944 and 307,696, and 878,760 and 587,912 bytes. The paired
generated C sizes were 855,654 and 485,905, 1,024,242 and 557,056,
and 1,710,804 and 1,128,683 bytes. The respective ordered-key
SHA-256 values were
`12fa105c439f428f5a0c48a1858abdc9ca72e495f6fefb715757f7ed955ea49a`,
`ef7c0c07b37a28eaf07408c5f51b6a6c0114089d34505a82bd0575cf2b916e95`
and `d1967d304a6806f75a79df34ecfae1246087b3488a5e53878dc946e48836f63c`.

The warm visits used the matching compiled libraries with Clang,
disk bytecode caching, background parsing and the native lookup
index disabled. Separate eligibility visits each reopened 2,147
compiled bodies and executed exactly 154,379 native entries and
7,933,308 direct steps. The control and candidate recorded
1,075,092 and 1,075,098 specialized property steps. LibJS executed
the archive with JavaScriptCore uninitialized and matched the
original PNG and full content in both variants.

The two eligibility processes loaded all 30 libraries. A separate
stack sample observed the compiled shared runner under LibJS native
entry dispatch. Four
alternating timing pairs measured process instructions from launch
through PNG encoding. Every capture passed the same pixel and
content checks, and both the browsers and guards exited zero.

| Warm pair | Control | Shared plans |
| --- | ---: | ---: |
| 1 | 28,664,068,139 | 29,649,769,768 |
| 2 | 29,122,420,585 | 29,371,580,345 |
| 3 | 29,156,891,678 | 29,872,235,457 |
| 4 | 29,656,149,591 | 29,558,735,691 |

Medians were 29,139,656,131.5 and 29,604,252,729.5 instructions.
The candidate median was **1.59% higher**, and the distributions
overlapped. These are warm process counts with child compilation
disabled.

### Cold comparison against Brave

Seven alternating pairs used the original author scripts over
original-origin replay, fresh private profiles and caches, and
five seconds of settling at an unfocused 1024×768 viewport and 2×
scale. OS filesystem and shader caches were retained. Exclusive
coalition counts begin at browser creation. Vox's checkpoint is
PNG encoding, and Brave's lower and upper readings bracket CDP
capture and delivery. The manifest and reference PNG SHA-256 were
`7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`
and `6e81a153394cf640168483ae1979025df0271c4886a6f44e83792d548106028e`.
Brave 158.1.100.59 reported Chrome/158.0.8127.92. The launcher and
framework SHA-256 were
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
Launch load was 3.53–4.23 on 18 logical CPUs.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions | Vox compiled bodies at capture |
| --- | ---: | ---: | ---: | ---: |
| 1 | 46,795,152,579 | 16,513,552,231–16,554,237,077 | 29,065,382,732 | 400 |
| 2 | 48,733,100,481 | 16,466,476,697–16,473,957,603 | 28,103,032,798 | 267 |
| 3 | 43,545,571,554 | 16,508,951,384–16,542,491,830 | 28,514,978,974 | 528 |
| 4 | 48,169,277,495, ownership rejected | 16,519,996,105–16,528,146,440 | 28,679,020,894 | 656 |
| 5 | 48,631,331,309 | 16,369,006,161–16,369,385,712 | 28,382,192,315 | 272 |
| 6 | 49,122,871,254 | 16,536,600,731–16,547,175,415 | 29,785,682,860 | 528 |
| 7 | 49,957,017,466 | 16,537,300,816–16,547,133,558 | 28,539,812,238 | 400 |

Independent verification confirmed exact pixels and full content
for all fourteen captures. Every browser had kernel exit zero.
Pair 4 was rejected because the owned Vox task set could not be
verified at the encoding boundary. The benchmark and guard exited
1, and the guard reported no adoption errors and recorded 69
process identities with peak sampled RSS of 863,436,800 bytes.
The six admissible pairs had medians of **48,682,215,895** Vox
instructions and **16,511,251,807.5** Brave lower-bound instructions.
The highest admissible Vox count divided by the lowest Brave lower
bound was **3.0519×**. This cohort leaves the Brave target open
and does not establish a cold page-level saving from the compiler
change.

### Live and broader checks

The live guest homepage and composer loaded through the configured
connection with JavaScriptCore uninitialized. LibJS installed 6,800
bodies by shutdown and recorded 512 native entries, 9,710 direct
steps and 938 specialized property steps. The browser and guard
exited zero. The startup `lightweight_web_app_entry_transport_failed`
diagnostic recurred. Live prompt submission remains unverified.

Six pixel controls passed. Of 20 visual cases, 16 were exact and
`canvas-text` passed its existing tolerance. All nine SVG mutation
cases were exact. The existing upstream differences were 6,106
pixels for `inline-node`, 2,345 for `ordered-list`, and 9,976 for
`text-decorations`. The two modes produced identical PNGs for all
three. The 11 staged native renderer test files and both guards
exited zero.

### Compiler setting experiment

On the same three planned sources, one process per batch measured
plain `-O1` at 2,312,630,501, 2,438,893,993 and 2,651,114,747
instructions through object emission. With inlining disabled,
the `-O1` counts were 1,518,301,138, 1,554,694,477 and 1,692,719,385.
All six objects exported the expected 128 symbols and had zero
compiler and guard exits. The existing `-O0` FastISel counts for
these sources were about 0.49–0.55 billion. Neither tested `-O1`
setting retained the measured bulk compiler saving.

A follow-up recompiled all 30 matched candidate libraries with
`-O1 -fno-inline-functions` and kept the same cache keys. The
eligibility process reopened 2,147 compiled bodies and executed
154,380 native entries and 7,933,311 direct steps. Three independent
alternating warm pairs matched the original content and exact
pixels. The browsers and guards exited zero.

| Warm pair | Shared plans at `-O0` | Shared plans at `-O1 -fno-inline-functions` |
| --- | ---: | ---: |
| 1 | 29,507,132,578 | 28,960,780,371 |
| 2 | 29,745,290,781 | 29,095,998,271 |
| 3 | 28,832,954,538 | 28,167,080,097 |

The optimized libraries used **1.85% fewer median warm process
instructions** than the shared `-O0` libraries in this follow-up.
The distributions overlapped. The shipped optimization level remains
`-O0` because the tested compiler settings gave up most of the bulk
compilation saving.

## Shared bulk property and VM helper dispatch on December 3, 2026

Commit `8da32bfe1` uses one byte per instruction to route ordinary VM
steps and named-property reads through a shared helper run in bulk native
libraries. The table indexes existing property plans. Directly lowered
length and index reads keep their dedicated guards. A helper that changes
control flow returns its exact next bytecode position to the VM. Native
branch targets and entries into the middle of a helper run still use
their original PCs. The change applies to bounded `-O0` native batches.
`VOX_LIBJS_NATIVE_COMBINED_HELPERS=0` selects the previous emitter.

The first component experiment transformed three generated 128-body
translation units captured from the sealed ChatGPT homepage. Their C
inputs were 844,279, 1,079,485 and 1,895,803 bytes. Apple Clang
`2100.4.1.1` used FastISel, arm64 macOS 15.0, `-O0 -std=c11
-fno-strict-aliasing` and the macOS SDK. Direct `clang -cc1` counts
include object emission and the finished process sample before reaping.
The prototype reduced median compiler instructions by 6.62%, 4.99%
and 9.91%. Each variant retained all 128 exported native entry symbols.
The training browser, compiler processes and guard exited zero.

### Production emitter and native-cache replay

The managed 33-unit `-prod -parallel-cc` build had verified input
fingerprints from the dirty shared checkout. Its executable SHA-256
was `e468cccd3d8e33a04a16d99722ad67a6e45c2d2caffccc5482405d9539bb46aa`.
Its explicit LibJS smoke and guard exited zero. Two offline training
runs used the original homepage with active 1× capture at 1024×768,
private profiles and HTTP caches, and background parsing disabled.
Clang was enabled with the production FastISel flags, and JavaScriptCore
stayed uninitialized. The control installed 4,880 bodies across 39
batches by shutdown. The candidate installed 5,008 bodies across 40.
Both cold captures matched the active reference PNG
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.
The cold diagnostics recorded zero native execution entries by capture.
The throughput counts depend on how many batches finished during the
fixed 20-second observation window.

Dynamic batch order differed between training runs, so the initial
ordered-batch matcher rejected both captures for this comparison.
The final component and warm measurements matched 4,782 common bulk
bodies by native cache key. They reassembled the two emitted forms in
the same key order into 38 verified library pairs, preserving the
language code and each export's key-to-symbol mapping. These three
128-body batches cover the compiler process through object emission.

| Batch | Control instructions | Shared routes instructions | Median reduction |
| --- | ---: | ---: | ---: |
| 1 | 1,584,868,894 / 1,576,628,085 / 1,578,877,067 | 1,462,150,173 / 1,457,805,244 / 1,470,525,221 | 7.39% |
| 2 | 1,742,277,465 / 1,742,068,269 / 1,743,819,059 | 1,634,164,325 / 1,625,238,683 / 1,626,081,629 | 6.67% |
| 3 | 2,212,079,076 / 2,210,863,533 / 2,197,607,803 | 1,965,765,574 / 1,970,762,453 / 1,984,032,743 | 10.86% |

For these batches generated C sizes fell from 898,179 to 817,477 bytes,
1,069,523 to 987,954 bytes, and 1,962,300 to 1,772,957 bytes. Control
source SHA-256 values were
`144926997ff51104f6a40032039b93f448a5995db9dbdaf4bed1c58f67113838`,
`4ca3ad7b1d862c4bea4d9134ba424dc5daec528a4587f803161957e1c701d01a`
and `bb106b33d37afd80332320a0611de1dd4ee38f7fa2b106e145424a26c8aaa237`.
Every object retained all 128 entry symbols. Compiler and guard exits
were zero.

Fresh warm launches restored the paired native libraries and used
`/usr/bin/false` as the compiler, with both disk bytecode caching and
the native lookup index disabled. The launch-through-PNG process
instruction medians were 29,876,795,984.5 and 29,137,618,237.5, a
**2.47% reduction** with overlapping distributions. All eight
captures passed full page content and exact pixel checks and exited
zero with their guards.

| Warm pair | Control | Shared routes |
| --- | ---: | ---: |
| 1 | 30,347,814,654 | 29,231,822,731 |
| 2 | 29,888,936,554 | 29,008,337,788 |
| 3 | 29,864,655,415 | 29,043,413,744 |
| 4 | 28,738,402,666 | 30,002,551,679 |

Two separate eligibility visits loaded all 38 paired libraries and
reopened 2,479 native bodies in LibJS. The control and candidate
executed 190,856 and 190,798 native entries, 8,181,749 and 8,182,025
direct steps, and 977,822 and 978,029 specialized property steps.
JavaScriptCore stayed uninitialized. The observers and guards exited
zero. This process comparison excludes child-process compiler work.

### Cold comparison against Brave

The seven alternating pairs used the original author scripts and
original-origin offline replay, fresh private profiles and caches,
an unfocused 1024×768 viewport at 2× scale, and five seconds of
settling. OS filesystem and shader caches were retained. The
exclusive coalition counter starts at browser creation. Vox's
checkpoint is PNG encoding, and Brave's lower and upper readings
bracket CDP capture and delivery. The manifest and unchanged 2×
PNG SHA-256 were
`7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`
and `6e81a153394cf640168483ae1979025df0271c4886a6f44e83792d548106028e`.
Brave 158.1.100.59 reported Chrome/158.0.8127.92. Launcher and
framework SHA-256 were
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
Launch loads were 3.03–3.90 on 18 logical CPUs.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions | Vox compiled bodies at capture |
| --- | ---: | ---: | ---: | ---: |
| 1 | 47,345,296,879 | 16,477,120,122–16,498,736,442 | 28,367,948,383 | 272 |
| 2 | 45,891,977,121 | 16,446,259,006–16,452,815,232 | 28,512,825,833 | 400 |
| 3 | 50,878,031,823 | 16,429,044,894–16,441,298,042 | 28,565,671,456 | 137 |
| 4 | 46,274,428,280 | 16,636,156,103–16,645,711,109 | 28,584,287,323 | 272 |
| 5 | 46,455,081,278 | 16,487,572,746–16,519,412,603 | 28,039,162,985 | 272 |
| 6 | 51,095,158,031 | 16,627,865,182–16,650,270,304 | 28,589,200,354 | 140 |
| 7 | 49,251,647,060 | 16,525,659,007–16,552,450,179 | 28,566,731,396 | 272 |

All 14 observations passed content, exact pixel and ownership checks,
with normal browser exits. Vox ran the requested LibJS backend without
a JavaScriptCore context. The medians were **47,345,296,879** for Vox
and **16,487,572,746** for Brave's lower bound. Worst Vox divided by
the smallest Brave lower bound was **3.1101×**. The benchmark and
guard exited 1 because the instruction target failed. The guard
reported no adoption errors, recorded 83 process identities and
observed peak sampled RSS of 869,220,352 bytes.

### Live and focused verification

A fresh live guest visit on the configured connection loaded the
ChatGPT homepage and its composer. LibJS installed 5,776 native
bodies by shutdown and recorded 2,006 native entries, 19,942 direct
steps and 2,294 specialized property steps. JavaScriptCore stayed
uninitialized. The browser and guard exited zero. The startup
`lightweight_web_app_entry_transport_failed` diagnostic recurred.
No prompt was submitted during this check.

The focused native cache, bulk table, property, index, length and
helper-control-flow suites passed with V `0.5.2 3c6a222` in default
GC and `-gc none`. The new regression enters at a static branch
target, checks the mixed property and VM callback order, returns a
nonsequential PC, and resumes at the second property step. It also
passed staged `-prod -prealloc -gc none -d vox_js_heap` with arena
and retired-heap poisoning enabled. On that staged build an existing
property backing-storage test panicked on a missing optional failure
value in both dispatch modes. The other seven property tests passed
in both modes. Both exact upstream AST runs returned 99 of 100,
with the existing `classes.js` mismatch and exit 1.

All six pixel comparison controls passed. Of 20 visual cases, 16
were exact and `canvas-text` passed its existing tolerance. All
nine SVG mutation cases were exact. The three existing upstream
differences were 6,106 pixels for `inline-node`, 2,345 for
`ordered-list`, and 9,976 for `text-decorations`. The two dispatch
modes produced byte-identical PNGs for all three. The 11 staged
native renderer test files and both guards exited zero.

Commit `8f0858056` includes the combined-helper source in the
production native-cache identity. The staged fresh-VM reuse and
bad-library receipt regressions passed. The final 33-unit parallel
`-prod` executable SHA-256 was
`7847021e8ca41576573a17dec84b8cd45181df14af75882ce70c6f46d23e0678`.
Its LibJS smoke passed. A fresh archive training visit under the new
ABI installed 5,648 bodies. A second browser with Clang disabled
reopened 2,884 native bodies, executed 252,321 native entries and
7,572,776 direct steps, and matched the original active PNG and
content. The two browsers and guards exited zero.

## LibJS simple parameter plans on December 3, 2026

Commit `971073205` prepares ordinary parameters once per compiled
function body. Calls use its saved register slots or owned environment
binding names. Closure instances share the plan, and releasing or
restoring the parse arena preserves it. Complex parameters still
initialize through their existing bytecode. The same-binary control
was `VOX_LIBJS_SIMPLE_PARAMETER_PLAN=0`.

The standalone fixture alternated six pairs in fresh processes built
with V `0.5.2 3c6a222`, `-prod -prealloc -gc none -d vox_js_heap`.
It trained eight native bodies, then ran with `/usr/bin/false` in
place of Clang. The measured interval was one script calling ordinary,
captured, mapped and duplicate-parameter functions 240,000 times. It
checked the exact result 7,202,040,000. The two eligibility runs each
entered native code 240,033 times and executed 1,620,209 direct steps.
All final fixture and guard exits were zero.

| Pair | Original parameter setup | Shared parameter plan |
| --- | ---: | ---: |
| 1 | 1,286,267,055 | 1,278,481,307 |
| 2 | 1,286,239,063 | 1,278,608,034 |
| 3 | 1,286,161,130 | 1,278,941,177 |
| 4 | 1,286,353,172 | 1,278,579,176 |
| 5 | 1,286,311,526 | 1,278,651,114 |
| 6 | 1,286,724,596 | 1,278,507,634 |

Median retired process instructions fell from 1,286,289,290.5 to
1,278,593,605, a **0.60%** saving. The lowest control exceeded the
highest candidate by 7,219,953 instructions. The first fixture
harness rejected the exact result because it was printed in scientific
notation. The final harness accepts that representation and also
asserts the exact result inside the VM.

The five focused call-plan, syntax-release, register metadata,
parameter and mapped-arguments test files passed in default GC and
`-gc none`. The call-plan and syntax-release tests also passed with
`-prod -prealloc -gc none -d vox_js_heap`, `VOX_ARENA_POISON=1`, and
`VOX_JS_HEAP_POISON_RETIRED=1`. Every V test used `-enable-globals
-memory-limit 10G -cc clang` under a 3 GiB guard. The initial default-GC
run exited 1 on a test that required the missing global eval
intrinsic. The replacement calls a lexically bound `eval` and checks
the conservative scope path. The exact upstream AST comparison
exited 1 with 99 passing fixtures and the existing `classes.js`
difference.

### Matched archived replays within Vox

The managed build finished with 33 C units, literal `-prod
-parallel-cc`, and executable SHA-256
`bcd3c698a1d1784b7703524d1f763d0533f6fc31e833837ba922233df8014556`.
Both managed build receipts record a dirty shared checkout and
verified input fingerprints. Each comparison pinned its executable.
Its explicit LibJS smoke and guard exited zero. Every measured replay
used the original v2 author scripts, fresh private profiles and HTTP
caches, active 1× capture at 1024×768 and five seconds of settling.
The process counter measured launch through PNG encoding.
Background parsing and the native lookup index were disabled in both
variants. Each capture passed full content checks and matched the
unchanged active PNG
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.
A preliminary training capture left the consent banner visible and
failed the active-reference button check. The final series used the
retained active-reference settings. It trained 5,648 native bodies.

| Pair | Warm control | Warm plan | Cold control | Cold plan |
| --- | ---: | ---: | ---: | ---: |
| 1 | 30,521,208,072 | 24,905,747,374 | 28,296,108,086 | 28,420,567,177 |
| 2 | 30,494,004,939 | 26,300,888,566 | 28,494,665,132 | 28,247,929,028 |
| 3 | 29,287,751,034 | 25,623,938,027 | 28,224,854,152 | 28,276,285,143 |
| 4 | 30,112,018,004 | 25,124,441,606 | 28,091,934,567 | 29,350,041,246 |

Warm launches restored the same bytecode seed and native library and
receipt hashes before every run. Clang and cache completion were
disabled. The control eligibility run reopened 2,865 bodies and
executed 248,889 native entries and 7,478,914 direct steps. The plan
run reopened 2,863 bodies and executed 248,837 native entries and
7,477,318 direct steps. Both used LibJS with JavaScriptCore
uninitialized. Warm medians were 30,303,011,471.5 and
25,374,189,816.5 instructions, a **16.27%** saving in this cohort.
The lowest control exceeded the highest plan count by 2,986,862,468
instructions. Cold launches used empty compiled caches with Clang
enabled and installed 272–528 bodies by shutdown. Cold medians were
28,260,481,119 and 28,348,426,160, a **0.31% increase**, with
overlapping runs. Training, both eligibility launches, all sixteen
timed browsers, and their guards exited zero. The warm and cold
guards adopted all ten and eight browser PIDs respectively. Launch
load averages across these timings were 6.77–11.09 on 18 logical
CPUs.

A new live guest visit using the configured connection loaded the
homepage and composer. LibJS installed 4,240 native bodies, entered
native code 6,823 times and executed 428,175 direct steps.
JavaScriptCore stayed uninitialized. The browser and guard exited
zero. The existing `lightweight_web_app_entry_transport_failed`
diagnostic recurred, and prompt submission remains unverified on
this build.

### Cold comparison against Brave

Seven alternating pairs used fresh private profiles and caches while
retaining OS filesystem and shader caches. The original author
scripts ran over original-origin offline replay in a 1024×768
unfocused viewport at 2× scale, with five seconds of settling.
Exclusive coalition readings start at creation. Vox's endpoint is
PNG encoding, and Brave's lower and upper readings bracket CDP
capture and delivery. The manifest and unchanged PNG SHA-256 were
`7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`
and `6e81a153394cf640168483ae1979025df0271c4886a6f44e83792d548106028e`.
Brave 158.1.100.59 reported Chrome/158.0.8127.92. Its launcher and
framework SHA-256 were
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
Launch load was 5.38–8.12 on 18 logical CPUs.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions | Vox compiled bodies at capture |
| --- | ---: | ---: | ---: | ---: |
| 1 | 48,559,408,551 | 16,825,608,911–16,833,317,636 | 28,719,616,225 | 400 |
| 2 | 48,871,814,728 | 16,767,706,968–16,782,001,449 | 28,841,763,982 | 400 |
| 3 | 49,192,505,344 | 16,778,336,804–16,787,720,155 | 28,887,288,278 | 272 |
| 4 | 51,008,576,623 | 16,876,745,962–16,899,964,767 | 28,740,909,099 | 272 |
| 5 | 51,614,220,937, ownership rejected | 16,815,797,763–16,830,815,108 | 28,836,807,336 | 272 |
| 6 | 47,854,855,577 | 16,789,684,283–16,814,398,081 | 28,815,705,019 | 272 |
| 7 | 47,634,798,768 | 16,778,980,691–16,801,435,343 | 28,706,030,263 | 272 |

An independent check confirmed exact pixels and full content for
all fourteen captures. Vox used LibJS without a JavaScriptCore
context in every trial. All browsers had kernel exit 0. Pair 5 was
rejected because the live set of owned tasks could not be verified
at encoding. Both the comparator and guard exited 1. The guard
reported no adoption errors and recorded 78 process identities,
with peak sampled RSS of 879,542,272 bytes.
The six admissible pairs had medians of **48,715,611,639.5** Vox
instructions and **16,784,332,487** Brave lower-bound instructions.
The highest admissible Vox count divided by the lowest Brave lower
bound was **3.0421×**. The cohort leaves the Brave target open.

### Separate warm profiling

The instrumented warm pair matched all content and pixels, with
Clang disabled. Its main-thread instruction totals were
39,430,108,855 for the control and 34,384,060,224 for the plan.
Its largest exclusive differences were source preparation
(2,233,677,611 versus 192,992,113 instructions), eight collections
(2,668,676,539 versus 1,496,643,183), and bytecode-cache writes and
encoding (975,378,658 combined in the control and no calls observed
with the plan). The control requested 157 modules and the plan
requested 86. These variations account for much of the warm
cohort's observed difference and limit attribution to parameter setup.
Both diagnostic browsers and the guard exited zero.

The follow-up disabled disk bytecode caching in both variants while
keeping the already compiled native libraries and disabling Clang.
The original production bundle had been replaced after the Brave
cohort. This follow-up used descendant `b5bd1d466`, another 33-unit
parallel `-prod` build, SHA-256
`cdcc05b4fd0ee7d5057478411511d91127ed45bcd0aeaad6f6fcebf83b4905eb`.
The checkpoint, profiles, archive and exact content and pixel gates
were the same as the earlier active replays.

| Pair | Control with disk bytecode off | Plan with disk bytecode off |
| --- | ---: | ---: |
| 1 | 28,548,724,942 | 28,422,151,735 |
| 2 | 29,843,386,432 | 29,356,237,649 |
| 3 | 29,909,619,143 | 29,809,585,559 |
| 4 | 29,721,694,918 | 28,473,715,782 |

Process medians were **29,782,540,675** and **28,914,976,715.5**,
a **2.91%** saving. All four candidate counts were below the
corresponding controls. The distributions overlapped.
Two separate eligibility visits reopened 2,863 and 2,865 native
bodies, executed 248,835 and 248,895 entries, and ran 7,477,074 and
7,478,966 direct steps. Both ran in LibJS with JavaScriptCore
uninitialized. All ten browsers and the guard exited zero.
The follow-up supports a smaller runtime saving than the ordinary
warm-cache cohort showed. The cold pairs showed no consistent gain.

### Broader regression checks

The visual checks used the same descendant as the native-cache
follow-up. Six pixel controls passed after the initial combined
check corrected its missing explicit exact-match arguments. Of 20
visual cases, 16 were exact and `canvas-text` passed its existing
tolerance. All nine SVG mutation cases were exact. Three upstream
screenshot comparisons differed by 6,106 pixels (`inline-node`),
2,345 (`ordered-list`) and 9,976 (`text-decorations`). The plan and
control produced identical PNGs for each of those three cases.
The final visual guard exited zero with those existing differences
retained. The 11 staged native renderer test files passed and
their guard exited zero. The additional exact upstream AST check
in `-gc none` also returned 99 passing fixtures and the same
`classes.js` difference with exit 1.

## LibJS repeated href resolution on December 3, 2026

Commit `bbfa37ef1` retains successful LibJS `href` resolutions for
UTF-8 HTTP(S) inputs in the owning document. A hit checks the current
attribute text and effective base URL. Blob URLs, other URL schemes,
legacy encodings and invalid results still use the existing parser and
fallback. The cache admits up to 128 entries and 64 KiB of logical text
and keeps its allocations under the document lifetime. The same-binary
control was `VOX_LIBJS_HREF_CACHE=0`.

The release DOM fixture used all 27 link values from the sealed homepage,
including 16 distinct values. Each of six alternating pairs first read
all links and then repeated them 4,000 times. All resolved strings and
the repeated checksum `11020009850721328512` matched. The measured
process intervals were limited to the first 27 resolutions and the
separate 108,000 repeats, including the result checksum. The timed
runs disabled hit diagnostics. A separate diagnostic recorded 108,011
hits across the two intervals. All fixture and guard exits were zero.

| Pair | First reads, uncached | First reads, cached | Repeated, uncached | Repeated, cached |
| --- | ---: | ---: | ---: | ---: |
| 1 | 521,508 | 365,441 | 1,855,676,141 | 81,882,655 |
| 2 | 521,614 | 348,618 | 1,856,800,512 | 81,897,654 |
| 3 | 522,202 | 360,523 | 1,856,439,973 | 81,848,314 |
| 4 | 534,036 | 364,297 | 1,857,627,318 | 81,902,544 |
| 5 | 522,226 | 359,993 | 1,856,021,209 | 81,957,153 |
| 6 | 531,181 | 348,227 | 1,855,428,774 | 82,221,149 |

First-read medians were 522,214 and 360,258 instructions. Repeated-read
medians were 1,856,230,591 and 81,900,099 instructions, a **95.59%**
reduction. The component used `-prod -prealloc -gc none -d vox_js_heap`.
The work here measures DOM URL resolution rather than browser startup.

The href cache tests passed with V `0.5.2 3c6a222` in default GC,
`-gc none` and staged `-prealloc -gc none -d vox_js_heap`. The staged
poison run and the URL workspace tests passed. Compiler calls used
`-enable-globals -memory-limit 10G -cc clang` under the 3 GiB guard.
The broader LibJS DOM test build reached that guard and exited 125
with its compiler process at 137. The upstream AST comparison exited 1
with 99 of 100 fixtures passing and the existing `classes.js` mismatch.

The first managed production build ran out of disk space writing C
objects. A guarded retry placed compiler scratch on a private RAM
volume and published the 33-unit parallel `-prod` executable with
SHA-256
`65f213419a5087ed3d0913be448c160630d0e9065a2452c5befad58fc27b9eb3`.
The explicit LibJS headless smoke and its guard exited zero.

### Warm compiled replay

Training the sealed original homepage in an active 1× window installed
4,752 bodies. The warm trials shared those libraries and receipts and
restored the same bytecode seed, with private profiles and HTTP caches.
Clang, background parsing, and the separate native lookup index were
disabled. The eligibility trials each reopened 2,492 bodies in LibJS
with JavaScriptCore uninitialized. The control ran 220,347 native
entries and 7,104,411 direct steps. The candidate ran 220,227 entries
and 7,102,323 direct steps and recorded **29,471 href cache hits**.
Both matched the original active 1× PNG
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.

| Warm pair | Uncached href | Cached href |
| --- | ---: | ---: |
| 1 | 26,076,659,695 | 24,721,579,467 |
| 2 | 25,403,143,668 | 24,683,676,583 |
| 3 | 25,369,259,396 | 24,510,977,149 |
| 4 | 25,306,941,382 | 24,759,414,330 |

Process medians from launch through PNG encoding were **25,386,201,532**
and **24,702,628,025**, a **2.69%** saving. The conservative separation
between the lowest control and highest candidate was 547,527,052
instructions. All eight timings used exact unchanged content and pixels,
with normal browser and guard exits. The native libraries and receipts
kept their initial hashes. Neither mode installed new code on a revisit. Both reported the expected unsuccessful `/usr/bin/false` invocation for
uncovered bodies.

### Cold comparison against Brave

The sealed v2 archive retained the original author scripts and byte,
content, and PNG references. The manifest SHA-256 was
`7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`,
and the 2× PNG SHA-256 was
`6e81a153394cf640168483ae1979025df0271c4886a6f44e83792d548106028e`.
All trials used private fresh profiles and caches, retained OS
filesystem and shader caches, a 1024×768 viewport, five-second unfocused
settling and original-origin offline replay. Exclusive coalition
counters started at creation and ended at PNG encoding for Vox and
in the CDP capture-and-delivery bracket for Brave. Brave 158.1.100.59
reported Chrome/158.0.8127.92. The launcher and framework SHA-256 were
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
Launch loads were 8.75–10.12 on 18 logical CPUs.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions | Vox installed bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 52,094,671,835 | 16,762,216,928–16,783,787,387 | 29,791,449,743 | 528 |
| 2 | 53,350,030,366 | 16,644,046,385–16,653,084,318 | 28,463,770,234 | 268 |
| 3 | 51,668,709,634 | 16,567,992,180–16,612,876,581 | 28,543,206,569 | 269 |
| 4 | 51,718,876,245 | 16,650,470,855–16,675,289,119 | 28,656,423,668 | 528 |
| 5 | 52,758,402,152 | 16,706,853,394–16,715,104,317 | 28,492,439,914 | 144 |
| 6 | 51,326,258,380, ownership rejected | 16,559,531,242–16,593,271,140 | 28,438,263,776 | 400 |
| 7 | 49,777,813,345 | 19,630,830,277–19,635,259,729 | 28,573,044,597 | 400 |

All 14 browser processes exited zero and passed independent full
content and exact pixel rechecks. Pair six had a Vox ownership mismatch
at encoded PNG. The six audited medians were **51,906,774,040** for Vox
and **16,678,662,124.5** at Brave's lower bound. The conservative ratio
was **3.2201**. The observer and guard exited 1. The guard adopted
83 identities and sampled 868,286,464 bytes peak aggregate RSS.
Compiler work and launch loads differed from the earlier cohort. The
same-build control comparison is the basis for attributing a change to
the href cache.

The local production binding fixture passed in fresh LibJS processes
with caching enabled and disabled. It checked repeated reads, insertion,
mutation and removal of `<base>`, Blob URLs, invalid URLs and absent
attributes. The candidate recorded 32 hits and the control zero.
JavaScriptCore stayed uninitialized and every browser and guard exit
was zero.

### Cold same-build control and live guest check

A separate control kept the original active 1× page, five-second settle,
fresh private profiles and HTTP caches, and Clang enabled in both modes.
Both started with empty native and bytecode caches. Background parsing
and the separate native lookup index were disabled. The browser-process
counter includes startup and PNG encoding and excludes child compiler
instructions. All eight browser and guard exits were zero, and every
capture matched the unchanged content and PNG.

| Cold pair | Uncached href | Cached href | Installed bodies, uncached / cached |
| --- | ---: | ---: | ---: |
| 1 | 28,646,019,489 | 28,229,350,413 | 400 / 400 |
| 2 | 28,894,831,109 | 28,092,899,042 | 400 / 400 |
| 3 | 28,706,908,720 | 28,052,554,768 | 400 / 400 |
| 4 | 28,770,119,598 | 28,025,007,560 | 400 / 528 |

The cold process medians were **28,738,514,159** and **28,072,726,905**,
a **2.32%** reduction. The conservative separation was 416,669,076
instructions. The fourth candidate installed one additional batch by
capture. This comparison measures the href change within Vox.

A fresh live guest visit used the configured connection and rendered
the composer with LibJS and JavaScriptCore uninitialized. It installed
5,776 compiled bodies, ran 53,499 native entries and recorded 32,044
href cache hits. Its browser and guard exited zero. The startup
transport error persisted. The check covered page load and composer
readiness.

### Broader regression checks

The conservative page savings crossed the 5,000,000-instruction
checkpoint. Six pixel-difference controls passed. Of 20 screenshot
and reftest cases on the measured bundle, 16 were exact and
`canvas-text` passed its existing fuzzy limits. All nine SVG mutation
cases were exact. Three upstream screenshot comparisons failed.
The shared production bundle changed before their control rerenders,
so the first control stopped at its executable pin. Both modes were
then rendered on the newer 33-unit `404ae4996` build, executable SHA-256
`ed3b16136fed50883f3d942e91e2fd039d4bcf3d3ef5c721784ba92f175d575a`.
Each cache-enabled and cache-disabled PNG was pixel-identical to the
original output from the measured bundle. The upstream differences
were 6,106 pixels for `inline-node`, 2,345 for `ordered-list` and
9,976 for `text-decorations` in both modes. References and tolerances
were unchanged.

The first current-renderer checks used unstaged GG modules and failed
to compile. Using the production staging helper and module path, all
11 selected GG clipping, shadow, surface and shape test files compiled
as one suite and passed. Both exact AST modes returned 99 passing cases
and the existing `classes.js` difference. The broad checkpoint therefore
retains the three upstream screenshot mismatches and the AST difference.

Separate default-GC and no-GC standalone LibJS DOM compile retries
reached the 12 GiB guard, as did a split-C retry of the changed binding
test. Each compiler exited 137 and its guard exited 125. The separate
production fixture exercised the changed binding in both modes.

### Follow-up runtime profile

The newer `404ae4996` executable reused the same trained code with
Clang disabled. Two launch attempts stopped before browser execution,
one at the earlier executable pin and one in the diagnostic wrapper.
The corrected visit reopened 2,497 compiled bodies, executed 220,235
native entries and 7,104,495 direct steps, recorded 29,471 href hits,
and matched the active content and PNG. Its browser and guard exited
zero.

The instrumented main thread retired 33,884,521,539 instructions through
PNG encoding. The exclusive scopes accounted for 6,070,267,312 in
520 Promise jobs, 5,134,913,794 in 44 user-queued microtasks,
2,215,145,307 in source preparation, and 2,088,407,600 in seven heap
collections. Function executable preparation accounted for 828,075,471
exclusive instructions with a total of 1,624,856,486 including its
instrumented children. In a separate wall-stack view from the same
instrumented visit, 61 of 63 Promise-job samples included a native
entry and 33 included document style updating. Instrumentation is
included in both views. These counts provide stage attribution only.

## Native cache batch receipts on December 3, 2026

Commit `3e807f8d9` publishes one atomic receipt per compiled library
batch. The ordered keys share the existing ABI, library name and
library digest. The reader verifies the receipt's content hash and
keeps its map in the owning LibJS cache. A changed batch directory can
supply new keys from another publisher. Individual JSON receipts
remain readable, and the cache-grouping tool can consume mixed caches.
The same-binary control `VOX_LIBJS_NATIVE_BATCH_RECEIPTS=0` uses
individual receipts.

The release fixture compiled 513 executable bodies and checked the
same result, 131,328, on every launch. The test seeded identical library
bytes for both modes and disabled Clang for all measured trials.
Publication installed the same bodies from already-built libraries and
wrote 513 individual files or five batch receipts. Separate diagnostic
revisits reopened all 513 bodies, ran 513 native entries and 2,051
direct steps per mode, and confirmed 513 batch hits in the candidate.
Timing used unprofiled process instruction snapshots around cache
flush for publication and around script execution for loading and
execution. Every completed fixture process and its guard exited zero.
An exploratory counter wrapper exited 1 when it parsed the printed
checksum as an integer; the fixture itself had returned successfully.

| Pair | Individual publication | Batch publication | Individual reopen and run | Batch reopen and run |
| --- | ---: | ---: | ---: | ---: |
| 1 | 881,298,952 | 262,701,142 | 302,590,519 | 117,304,595 |
| 2 | 885,510,891 | 58,896,374 | 299,376,698 | 116,613,333 |
| 3 | 1,096,789,316 | 57,404,506 | 300,898,858 | 116,063,788 |
| 4 | 1,082,247,172 | 57,007,753 | 302,804,917 | 116,465,183 |
| 5 | 878,873,402 | 58,912,508 | 246,045,406 | 116,110,565 |
| 6 | 880,053,822 | 57,687,269 | 302,181,499 | 116,071,919 |

Publication medians were 883,404,921.5 and 58,291,821.5 instructions,
a **93.40% reduction**. Reopen and execution medians were 301,540,178.5
and 116,287,874, a **61.44% reduction**. These component intervals
exclude Clang execution.

Focused receipt and persistent-cache tests passed under V `0.5.2
3c6a222` in default GC, `-gc none`, and staged `-prealloc -gc none -d
vox_js_heap` with 4 MiB collection triggers. The staged poison test
passed for receipt decoding and scratch recycling. The tests covered
sibling publication, repair after truncation, digest rejection,
reopening without Clang, and legacy JSON receipt loading. Generated-code
cache, lookup-index, load-workspace and startup-batch tests passed.
All 33 native-cache packaging and GitHub observer tool tests passed.
V checks used `-enable-globals -memory-limit 10G -cc clang` under a
3 GiB process-tree guard. The AST corpus exited 1 with the existing
`classes.js` mismatch and 99 of 100 fixtures passing.

### ChatGPT archive replay

The managed parallel C build used 33 units at `-prod` and published
executable SHA-256
`3de2736fe8424a742b73cc2fd9f1fcac222822eea56b14b53da382c1e22ff7f2`.
The explicit LibJS headless smoke and guard exited zero. The original
active 1× homepage training run installed 4,368 bodies and matched
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.
For the warm comparison, equivalent JSON receipts were produced from
the same batch receipts. Both modes reused the same libraries and
restored bytecode seed, with Clang, background parsing, and the separate
native lookup index disabled. Each process started with a fresh
profile and HTTP cache. The diagnostic visits each reopened 2,327
compiled bodies with JavaScriptCore uninitialized. The individual
format executed 218,710 native entries and 6,902,315 direct steps. The
batch format executed 218,660 entries and 6,902,611 direct steps, and
all its hits used a batch receipt.

| Warm pair | Individual receipts | Batch receipts |
| --- | ---: | ---: |
| 1 | 26,049,074,756 | 25,103,649,069 |
| 2 | 25,932,773,514 | 25,272,101,182 |
| 3 | 25,948,513,911 | 26,285,164,633 |
| 4 | 25,914,725,835 | 25,210,687,142 |

The warm browser-process medians from launch through PNG encoding
were 25,940,643,712.5 and 25,241,394,162 instructions, **2.70% lower**
with batch receipts. Three pairs improved and one regressed. All eight
captures passed the unchanged active PNG and full content checks, and
the browsers and guards exited zero. All library and receipt files
kept their initial hashes. Neither mode installed new code on a revisit.
Both reported the expected unsuccessful `/usr/bin/false` invocation for
uncovered bodies.

### Cold comparison against Brave

Seven alternating pairs used the same sealed v2 archive, original
author scripts and unchanged references. The manifest SHA-256 was
`7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`, the
reference audit SHA-256 was
`613b9899ab3a07d6cb77b5ec6dd0448efde45e9ae9a27da1b8289a2170d1dbc2`,
and the 2× PNG SHA-256 was
`6e81a153394cf640168483ae1979025df0271c4886a6f44e83792d548106028e`.
The 1024×768 captures used five-second unfocused settling, retained
OS filesystem and shader caches, fresh private profiles and caches,
and original-origin offline replay. The exclusive process-coalition
endpoint was creation through PNG encoding for Vox and through the
CDP capture-and-delivery bracket for Brave. Brave 158.1.100.59 reported
Chrome/158.0.8127.92. Its launcher and framework SHA-256 values were
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
Launch loads ranged from 3.42 to 4.09 on 18 logical CPUs.

The first preflight exited 1 before launching either browser because
the existing pixel binary aborted while comparing the reference to
itself. The completed cohort used a freshly built `tools/pixel_diff.v`
executable with SHA-256
`c35fc76df8b7c80ade60d4eccd70c05efaa063c94850c7f733820759afd61cf6`.
The reference and pixel-equality requirements were identical.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions | Vox installed bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 47,511,346,539 | 16,917,893,865–16,944,932,510 | 29,284,846,566 | 400 |
| 2 | 49,844,285,985 | 16,490,992,358–16,505,191,460 | 29,296,685,585 | 400 |
| 3 | 52,035,890,532, ownership rejected | 16,548,308,537–16,554,050,947 | 29,273,528,989 | 272 |
| 4 | 47,451,002,342 | 16,505,818,807–16,544,435,473 | 29,033,201,938 | 400 |
| 5 | 51,692,495,516 | 16,537,423,787–16,559,741,386 | 29,180,261,483 | 144 |
| 6 | 48,789,623,077 | 16,493,960,172–16,506,927,668 | 29,136,423,768 | 272 |
| 7 | 47,375,168,597 | 16,524,582,690–16,546,235,502 | 29,080,780,826 | 272 |

All 14 browsers exited zero. Independent rechecks passed the full
content audit and exact PNG equality for every capture. The third
pair's Vox task set did not match the encoded-PNG checkpoint, so
its recorded reading did not qualify. The six audited medians were
**48,150,484,808** for Vox and **16,515,200,748.5** at Brave's lower
bound. The conservative ratio among those pairs was **3.1346**.
The benchmark and guard exited 1. The guard adopted 72 process
identities and sampled 864,796,672 bytes of peak aggregate RSS.
This cohort compares cold production defaults with Brave. It used
fresh private caches throughout, and no Vox capture showed a batch
receipt hit at the endpoint.

A separate fresh live guest navigation over the configured connection
rendered the composer with LibJS and JavaScriptCore uninitialized. It
installed 5,648 compiled bodies and executed 28,015 native entries.
The browser and guard exited zero. The site reported the startup
transport error, and the check covered page load and composer readiness.

### Same-build cold receipt control

A separate four-pair Vox-only comparison used the active original 1×
page, five-second settling, the same executable and fresh private
profiles and HTTP caches. Both modes enabled Clang, started without
native or bytecode entries, and disabled background parsing and the
separate native lookup index. The process counter runs through PNG
encoding and excludes child compiler instructions. Browser and guard
exits were zero, and every capture passed the full content audit and
matched the unchanged active PNG.

| Cold pair | Individual receipts | Batch receipts | Bodies installed at capture, individual / batch |
| --- | ---: | ---: | ---: |
| 1 | 29,277,820,957 | 28,712,607,103 | 400 / 400 |
| 2 | 29,506,869,672 | 28,686,020,403 | 400 / 400 |
| 3 | 29,272,768,620 | 28,741,755,050 | 400 / 400 |
| 4 | 28,971,149,262 | 28,600,461,082 | 272 / 266 |

The process medians were 29,275,294,788.5 and 28,699,313,753, a
**1.97% reduction**. The candidate used fewer instructions in all four
pairs. The first three pairs installed the same number of bodies by
capture. The fourth installed six fewer in the batch mode. Several
individual-mode profile directories kept a partly published final
128-body batch after teardown. The batch-mode directories contained
complete receipts per published library.

A separate default cold diagnostic installed 400 bodies by capture
and recorded zero native entries. The existing optional early compiler
was checked with its one-batch setting. That visit installed 528
bodies by capture and executed 26 native entries and 301 direct steps.
Both visits matched the active content and PNG, and both browsers and
guards exited zero. These instrumentation runs do not give a timing
comparison. The default cold benchmark retained the existing schedule.

## Heap collection attribution and object shape reuse on December 3, 2026

Commit `7c3f642cb` adds an opt-in instruction trace around LibJS
heap collections. The 33-unit parallel C build had executable SHA-256
`2cba3711b29e2ad5af908d33a9e1754a4b552dd5d700a8bfd796ff8912696950`.
One warmed, active 1× archive diagnostic retired 36,128,832,005
main-thread instructions through PNG encoding. Collection accounted for
1,204,788,405 inclusive instructions in six calls. The three largest
user-queued microtasks took 4,946,238,886 instructions. Only one ran a
collection, which took 258,889,728 instructions. All 42 user-queued
microtasks took 5,584,864,585 inclusive instructions. A separate three-second
wall-stack sample caught 65 of 1,090 main-thread samples in user-queued
microtasks and found object-shape transitions in closure and property creation.

Restoring the same bytecode seed and compiled cache across visits gave the
following instrumented counts. The task trigger starts at 16 MiB and adjusts with live heap size up
to 64 MiB. The allocation trigger is at least 64 MiB. The wider
threshold experiment fixes those triggers at 128 MiB and 256 MiB.

| Heap setting | Native entries | Main-thread instructions | Collections | Collection instructions | User microtask instructions |
| --- | ---: | ---: | ---: | ---: | ---: |
| Default | 204,441 | 36,128,832,005 | 6 | 1,204,788,405 | 5,584,864,585 |
| Wider thresholds | 204,415 | 35,612,599,574 | 4 | 905,229,674 | 5,333,600,761 |
| One GC marker | 204,487 | 35,913,531,225 | 6 | 1,107,441,802 | 5,552,241,968 |
| Count JS allocations only | 204,487 | 35,948,880,205 | 5 | 1,123,638,566 | 5,580,681,442 |

Earlier exploratory visits had different compiled execution counts and
missing bytecode in the initial cache. Their process counts were
44,719,881,611 for default, 36,591,582,557 for wider thresholds, and
36,794,036,006 when counting only JavaScript allocations. These visits
cannot isolate an effect from the settings.

A separate unprofiled comparison for the thresholds used fresh processes,
private profiles and HTTP caches, the same restored bytecode and read-only
native lookup index, and Clang disabled. Every trial reopened 2,408
compiled bodies. Process instructions through PNG encoding were:

| Pair | Default | Wider thresholds |
| --- | ---: | ---: |
| 1 | 26,664,599,342 | 26,608,171,115 |
| 2 | 26,723,144,500 | 26,264,689,072 |
| 3 | 27,571,493,895 | 26,596,156,156 |
| 4 | 26,751,305,144 | 26,606,450,766 |

The medians were 26,737,224,822 and 26,601,303,461, a 0.51% reduction
with 22.6–36.7 MB more mapped heap at the endpoint. The default thresholds
remain in use. A guarded C collector fixture reached the same live-object
checksum and explicitly collected at idle. Across five matched pairs,
retaining pages after automatic collections used a median 1,330,484,854
instructions and kept 143,360,000 bytes mapped. The existing aggressive
unmap used 1,328,157,316 and kept 123,502,592 bytes mapped. Both had
61,751,296 bytes mapped after explicit idle collection. The experiment
was reverted. A first fixture compilation exited nonzero on a C type name.
The corrected fixture and its guard exited zero.

Commit `6c27e0357` keeps a weak hint for the most recent verified append
on each immutable property shape. A hit checks the appended key and
attributes before reusing the child shape. Other additions and attribute
changes use the existing layout hash and full descriptor check. The
runtime control `VOX_LIBJS_REUSE_SHAPE_APPEND=0` uses the same bytecode
and native-cache entries.

A matched compiled fixture created 160,000 four-property objects and
checked the result 12,802,640,000. With Clang disabled, both eligibility
runs reopened three native bodies, executed 160,002 native entries and
2,400,011 direct steps. The candidate reused 640,985 shape transitions.
The control reused zero. Six alternating pairs with execution diagnostics
disabled measured process instructions through native-code close:

| Pair | Full transition lookup | Reused append transition |
| --- | ---: | ---: |
| 1 | 1,251,678,826 | 1,089,605,057 |
| 2 | 1,247,958,510 | 1,089,374,102 |
| 3 | 1,251,460,428 | 1,089,331,225 |
| 4 | 1,250,284,044 | 1,089,890,551 |
| 5 | 1,250,270,176 | 1,089,328,817 |
| 6 | 1,253,170,116 | 1,089,346,841 |

The component medians were 1,250,872,236 and 1,089,360,471.5 instructions,
a **12.91%** reduction. The fixture and guard exited zero. The shape
regressions passed in default GC, `-gc none`, staged `-prealloc -gc none
-d vox_js_heap` with 4 MiB collection triggers, and no-GC control mode
with the hint disabled. Tests used V `0.5.2 3c6a222`, `-enable-globals
-memory-limit 10G -cc clang` under a 3 GiB process-tree guard. The
collector C syntax check and thread-substage test passed. WeakRef tests
passed in the same three memory configurations, and the no-GC code-cache
test passed. The AST corpus exited 1 with 99 of 100 fixtures passing and the existing `classes.js`
mismatch.

### Published browser comparisons

The 33-unit parallel C build for `6c27e0357` had executable SHA-256
`ebf7640811336109f87792de694300c256f69cc46d3107cae9e776740856d4e2`.
The explicit LibJS headless smoke passed. The active original homepage
training visit installed 4,496 native bodies and matched the unchanged
1× PNG `3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.
Warm visits restored the same bytecode seed, launched with fresh profiles
and HTTP caches, and shared the trained native cache with Clang disabled.
Both eligibility visits executed LibJS with JavaScriptCore uninitialized.
The control reopened 2,472 compiled bodies and executed 235,162 native
entries and 7,832,831 direct steps. The candidate reopened 2,470 and
executed 235,158 entries and 7,832,687 direct steps. It reused 186,179
shape appends. The control recorded zero reuses. All eight timed
visits and both eligibility visits matched the active PNG and content.
Browser and guard exits were zero.

| Warm pair | Full transition lookup | Reused append transition |
| --- | ---: | ---: |
| 1 | 26,735,999,656 | 27,145,378,008 |
| 2 | 26,851,708,820 | 26,759,456,245 |
| 3 | 26,851,529,067 | 26,753,207,974 |
| 4 | 27,004,621,361 | 27,069,289,208 |

The warm browser-process medians through PNG encoding were
26,851,618,943.5 and 26,914,372,726.5. The candidate median was
0.23% higher and the paired changes went in both directions. There
is no measured page-level improvement from the transition hint.

The earlier instrumented trace also found 520 Promise jobs using
7,727,810,880 exclusive main-thread instructions. Its three heaviest
jobs used 3,151,911,800, 1,364,071,687, and 786,299,411 exclusive
instructions. All three ran inside networking-task microtask
checkpoints. Near the end of the longest job the page queued its
presentation callback from the composer hydration path. Among
instrumented child stages, that job only entered four short
JavaScript-and-bindings scopes. The counters leave the rest of that
job unattributed to individual VM or browser operations.

A separate three-second wall-stack sample used the new executable,
its warmed native cache and disabled load-stage logging. It caught
169 of 973 main-thread samples under the Promise job runner, including
132 with an invoked native entry, 65 with module-frame evaluation,
35 with a native-cache load and 21 with document URL parsing. The
URL parsing came through the element `href` getter. These counts include nested stacks and elapsed-time samples. The compiled
cache had an unprimed lookup index, so this check included ordinary
per-body record loads. The original 1× content and pixels passed,
and the browser and guard exited zero. The diagnostic reopened
2,470 compiled bodies.

The existing native lookup index was then primed in one separate visit,
which stored 2,471 verified mappings. Four alternating warm pairs read
the frozen index or disabled it on the same executable. Each process
started with fresh profile and HTTP state and the same restored bytecode.
Clang was disabled. The diagnostic with the index reopened 2,471 native
bodies, used 2,477 index hits and verified 36 libraries by file identity.
All eight timed visits matched content and pixels and exited zero under
the guard. Every trial preserved the initial index hash.

| Warm pair | Per-body record lookup | Primed lookup index |
| --- | ---: | ---: |
| 1 | 26,918,046,090 | 25,767,098,170 |
| 2 | 27,009,657,516 | 25,880,758,029 |
| 3 | 26,848,276,958 | 25,711,565,653 |
| 4 | 26,701,460,470 | 26,906,434,535 |

The existing index used **3.94% fewer median process instructions**
through PNG encoding, 25,823,928,099.5 versus 26,883,161,524, with
overlapping ranges. The index was primed separately and this comparison
adds no cold-start savings or new feature credit.

### Cold comparison against Brave

Seven alternating pairs used the sealed original v2 archive,
manifest SHA-256
`7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`,
with its original author scripts and unchanged content and PNG
references. The 2× PNG SHA-256 was
`6e81a153394cf640168483ae1979025df0271c4886a6f44e83792d548106028e`.
Both browsers used a 1024×768 viewport, five-second unfocused settling,
private profiles and caches, retained OS filesystem and shader caches,
and original-origin sealed replay. Vox used its default persistent
native compiler and an empty profile per launch. The exclusive
coalition endpoints were creation through PNG encoding for Vox and
creation through the CDP capture-and-delivery bracket for Brave.
Brave 158.1.100.59 reported Chrome/158.0.8127.92. Its launcher and
framework SHA-256 were
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
One-minute launch loads ranged from 4.61 to 5.81 on 18 logical CPUs.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions | Vox installed bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 50,872,808,842 | 17,633,928,369–17,645,395,898 | 31,178,016,228 | 272 |
| 2 | 51,639,127,599 | 17,034,804,052–17,045,139,661 | 31,273,439,791 | 272 |
| 3 | 50,884,665,846 | 17,386,652,316–17,419,375,650 | 31,414,661,069 | 272 |
| 4 | 49,073,796,350 | 17,572,652,862–17,582,371,212 | 30,923,073,180 | 144 |
| 5 | 51,545,228,202 | 17,614,169,183–17,625,480,517 | 32,132,849,860 | 144 |
| 6 | 53,104,002,135 | 17,838,072,946–17,853,708,816 | 31,889,929,881 | 272 |
| 7 | 49,652,789,807 | 17,666,976,221–17,688,173,943 | 31,581,033,523 | 272 |

All 14 browsers exited zero. Ownership, unchanged inputs, full content,
LibJS selection and pixel equality passed where applicable, including
an independent recheck of the captures. The medians were
**50,884,665,846** Vox instructions and **17,614,169,183** Brave
lower-bound instructions. The conservative highest-Vox to
lowest-Brave ratio was **3.1174**. The benchmark and guard exited 1
because the comparison exceeded the target. The guard adopted 81
process identities and sampled 873,316,352 bytes of peak aggregate RSS.
The cold comparison has no paired transition-disabled Vox runs and
cannot attribute differences from historical cohorts to the hint.

Two live guest navigations over the configured connection loaded the
composer and executed LibJS with JavaScriptCore uninitialized. The first
installed 1,680 compiled bodies, executed 39,233 native entries and
exited zero, with guard exit 125 for a remaining child. The longer visit
installed 5,008 bodies and executed 14,250 native entries. Its browser
and guard exited zero. Both reported the startup transport error.
The live check covered page load and composer readiness.

## Accessor lookup and HTML task attribution on December 3, 2026

A cold archive visit on the 33-unit `dd4518f4e` executable, SHA-256
`0d08e947062686e523ac152137795e33272529c8b4538360dc43c4a048511845`,
installed 4,624 native bodies. A subsequent managed documentation
build published while the diagnostic was running. The original
training visit verified its own unchanged inputs. The next launch
rejected the earlier executable pin before opening a browser. The
33-unit `79dc77eba` executable,
`af44d6903df63dfe36319951de5d1deaca177c0b0b1cab2b5d0ed4f7c86bbd9f`,
reopened 2,814 compiled bodies from that cache with Clang disabled,
ran 261,455 native entries and 7,936,949 direct steps, and matched the
retained active 1× PNG. Its browser and guard exited zero.

On that warm trace the main thread retired 37,053,535,312 instructions
through PNG encoding. The 1,042 other HTML task scopes accounted for
14,721,748,918 exclusive instructions. Module frontend work accounted
for 2,115,806,534. These are instrumented, calling-thread counts.
The early wall-stack sample had 623 main-thread observations, including
nine leaves in the hinted property read and seven in own string
property lookup. The VM counted 3,485,930 compact property reads.

Commit `f72b33c1d` names more HTML task sources in the trace and
measures the LibJS Promise job body within its HTML microtask.
Commit `320d4004d` reuses a live accessor already selected by a
property hint. It reads that accessor using the existing receiver and
private-cache checks. An inherited accessor keeps the stack-space
check. Proxies, host properties, changed or shadowing descriptors, and
deeper holders still follow the relevant [[Get]] path. The runtime
control `VOX_LIBJS_HINTED_ACCESSOR_DISPATCH=0` redoes lookup and
can use the same compiled cache and bytecode.

The property-hint and direct-accessor regressions passed with
V `0.5.2 3c6a222` using `-enable-globals -memory-limit 10G -cc clang`
in default GC, no GC and staged preallocation with 4 MiB collection
triggers. The no-GC control passed. The exact AST corpus passed
99 of 100 and retained the existing `classes.js` mismatch.

### Matched compiled accessor fixture

The release preallocation fixture checked the result 1,080,000
across 360,000 own or inherited accessor reads. Both eligibility
visits used the same five compiled bodies with Clang disabled and
ran 720,002 native entries and 2,880,016 direct steps. All
360,000 accessor reads used the new path in the candidate and
zero did in the control. The timed fixture visits turned off
execution diagnostics and measured process instructions through
native-code close. All visits and the guard exited zero.

| Pair | Repeated accessor lookup | Reused accessor lookup |
| --- | ---: | ---: |
| 1 | 2,060,596,681 | 1,963,743,176 |
| 2 | 2,060,685,344 | 1,963,878,942 |
| 3 | 2,060,627,056 | 1,963,733,952 |
| 4 | 2,060,534,224 | 1,963,785,929 |
| 5 | 2,060,630,754 | 1,963,712,146 |
| 6 | 2,060,486,477 | 1,963,740,052 |

The component medians were **2,060,611,868.5** and
**1,963,741,614** instructions, a **4.70%** reduction.

### Published replay and warm comparison

The 33-unit executable SHA-256
`0ed8f36079a5e953d2508edf93342ca6162dda35a5846e6ed203125e5e33f35d`
was published under `f72b33c1d` with the accessor edits present.
The later managed request at `320d4004d` failed its source membership
check. Its build-input and source digests exactly matched the published
receipt, and the production eligibility test executed both changes.
The explicit LibJS headless smoke passed.

A fresh active archive visit trained 4,112 native bodies. Each
warm trial reopened the same trained native cache with Clang
disabled, a read-only lookup index, and the same restored bytecode
seed; each used a fresh profile and HTTP cache. All author scripts
ran and the page matched the unchanged active 1× PNG
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.
The eligibility runs reopened 2,248 bodies and executed 190,509 and
190,511 native entries, with 7,325,655 and 7,325,661 direct steps.
The control observed zero reused accessor lookups and the candidate
observed 15,021. Both ran LibJS with JavaScriptCore uninitialized.

| Pair | Repeated lookup, Vox process instructions | Reused lookup, Vox process instructions |
| --- | ---: | ---: |
| 1 | 26,488,145,079 | 26,374,057,866 |
| 2 | 26,525,978,047 | 26,478,442,865 |
| 3 | 26,763,209,730 | 26,571,626,461 |
| 4 | 26,532,667,937 | 26,552,453,319 |

The medians were **26,529,322,992** and **26,515,448,092**
launch-through-PNG process instructions, a difference of **0.05%**.
Three pairs improved and one regressed. The measured replays did
not establish a reliable page-level gain. They recorded 2,248 to
2,250 native cache hits and 281 to 282 frontend misses. The
one-minute host load ranged from 10.04 to 12.24 on 18 logical CPUs.
All eight browsers and guards exited zero.

### Warm microtask attribution

The separate instrumented warm visit used the unchanged PNG,
reopened 2,248 compiled bodies, and executed 190,464 native entries
and 7,329,292 direct steps. The observer recorded **32,844,111,146**
main-thread instructions through PNG encoding. The 565 HTML microtasks
accounted for **14,175,638,416 inclusive** instructions and
5,648,295,001 exclusive instructions. Within them, the 519 timed
LibJS Promise job bodies accounted for **8,525,033,549 inclusive**
and 7,602,039,855 exclusive instructions. Of the 46 microtasks without
that Promise body scope, three accounted for 1,775,098,458,
1,621,997,100, and 1,496,102,367 inclusive instructions. This pinpointed
where to split the remaining callback trace. The categories overlap
and use the main-thread counter. The direct process shares its
parent's coalition, so its coalition remainder is excluded.
The browser and guard exited zero.

### Cold Brave comparison and live guest page

The seven alternating pairs retained the original v2 archive
scripts and references, fresh private profiles and caches, 1024×768
at 2×, and five-second unfocused settling. OS filesystem and shader
caches were retained. The exclusive coalition boundaries were creation
through PNG encoding for Vox and the CDP PNG capture bracket for Brave.
Brave reported Chrome/158.0.8127.92. Launcher and framework SHA-256
values were `16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
One-minute launch loads ranged from 7.90 to 16.29 on 18 logical CPUs.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions | Vox installed bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 52,307,197,563 | 17,417,261,071–17,438,959,134 | 30,022,829,324 | 272 |
| 2 | 51,715,846,208 | 16,956,511,770–16,957,289,571 | 30,867,678,272 | 400 |
| 3 | 49,540,278,335 | Rejected, ownership audit | 30,653,870,523 | 400 |
| 4 | 51,472,295,630 | 17,405,533,430–17,422,878,345 | 30,352,964,272 | 272 |
| 5 | 55,395,542,264 | 17,043,510,670–17,059,117,186 | 31,710,600,300 | 272 |
| 6 | 47,859,468,225 | 17,374,777,215–17,375,668,374 | 30,051,618,799 | 144 |
| 7 | 51,808,467,963 | 17,237,193,951–17,270,517,991 | 30,490,712,946 | 272 |

Six pairs had medians of **51,762,157,085.5 Vox instructions**
and **17,305,985,583 Brave lower-bound instructions**. The
conservative highest-Vox to lowest-Brave ratio among those pairs
was **3.2669**. Brave's third observation had unstable exclusive
coalition membership and its kernel exit status was unavailable.
Independent rechecks matched full content and exact pixels for
all 14 captures. The other 13 browser processes exited zero.
The cohort and guard exited 1. The guard adopted 80 process
identities and sampled a peak aggregate RSS of 1,075,216,384 bytes.

The separate live guest page loaded its composer in LibJS.
It installed 1,552 compiled bodies and ran 6,534 native entries.
The browser and guard exited zero. This check covered page load.

### Callback source and browser microtask order

After commit `57d24b530`, the 33-unit executable had SHA-256
`1cb91905188c554dddfc69cb36e43f1ccc6486db4f4e124dd873e919861b59a2`.
The warm diagnostic reopened 2,250 bodies and ran 190,514 native
entries and 7,330,024 direct steps. It matched the active PNG
and the browser and guard exited zero. The 42 `queueMicrotask`
callbacks accounted for **5,860,873,221 inclusive main-thread
instructions**. The five LibJS MutationObserver deliveries
accounted for **60,286,663 inclusive** instructions in that trace.
These instrumented visits used different published executables and
their totals do not establish an optimization effect.

The separate browser ordering fixture exposed an observable
difference on the previous published browser. LibJS delivered the
observer ahead of an earlier Promise reaction. JavaScriptCore
delivered the earlier reaction, then the observer, then the later
reaction and the user-queued callback. Commit `549ad2a54` queues
LibJS browser observer notifications directly on the owning HTML
microtask queue. This also removes the extra browser callback that
used to drain them. Standalone VMs use their own Promise job queue.
Commit `c1806fa44` associates traced `queueMicrotask` callbacks
with their JavaScript enqueue positions.

The processmetrics thread-scope test and the LibJS WeakRef
regressions passed. The latter used default GC, no GC, and staged
preallocation. Standalone V builds of the broader HTML and
browser Promise-job test modules reached the memory guard, including
separate compile attempts with the default 12 GiB cap.

The 33-unit build at `c1806fa44` had executable SHA-256
`8b575984c8c43cd2c17d6c3d702f24c4bfdb28179d13efa9b3640e5a0b715fb5`.
Fresh LibJS and JavaScriptCore processes passed both ordering
fixtures, including a second mutation created during observer
delivery. Each process and guard exited zero. The LibJS fixture
audits confirmed execution with JavaScriptCore uninitialized.

The warm trace on that build matched the active PNG, reopened
2,250 native bodies with Clang disabled, and ran 190,554 native
entries and 7,326,180 direct steps. Three calls to the same presentation
script's `queueMicrotask` scheduler accounted for
**5,237,269,760** of the **5,892,079,492** inclusive instructions
across 44 user-queued callbacks. The three enqueue positions
resolve to two scheduler call sites in the archived
`a-BalXqa4Y.js` module, both queuing `WO`. The module's positions
were cross-checked against the archived bytes. This identifies
the callbacks whose execution dominated the remaining microtask
stage. These are instrumented main-thread counts.
The browser and guard exited zero.

A separate 750 ms sample attach on the same binary recorded 531
main-thread wall samples, including 27 leaves in collector marking,
22 in array access, and 18 in the interpreter entry. Trace writes
and filesystem reads also appeared in the sample. That visit
reopened 2,249 compiled bodies, executed 190,470 native entries,
matched the active PNG and exited zero under the guard.

### Cold comparison with the ordering fix

The seven alternating pairs on `c1806fa44` kept the same launch,
profile, archive, display, content, pixel and instruction-counter
policy as the earlier cohort. One-minute launch loads ranged from
11.08 to 23.87 on 18 logical CPUs.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions | Vox installed bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 51,245,939,383 | 17,235,220,365–17,245,564,781 | 30,177,244,811 | 143 |
| 2 | 54,637,121,294 | 17,038,529,274–17,066,043,750 | 31,545,799,414 | 528 |
| 3 | 54,723,815,163 | 17,065,540,694–17,102,846,056 | 30,425,832,708 | 270 |
| 4 | 50,731,579,544, ownership rejected | 17,085,073,566–17,108,270,284 | 31,282,990,553 | 400 |
| 5 | 52,393,010,280 | 17,082,826,452–17,088,714,631 | 30,932,720,211 | 272 |
| 6 | 53,728,017,034 | 17,591,545,716–17,600,149,596 | 31,003,113,720 | 272 |
| 7 | 49,806,672,657 | 17,065,156,504–17,086,053,042 | 30,561,958,734 | 272 |

The six audited pairs had medians of **53,060,513,657 Vox
instructions** and **17,074,183,573 Brave lower-bound instructions**.
The conservative highest-to-lowest ratio among those pairs was
**3.2118**. The fourth Vox capture failed the task ownership audit.
All browsers exited zero and the independent exact pixel and full
content recheck passed all 14 captures. The cohort and guard
exited 1. The guard adopted 88 process identities and sampled
peak aggregate RSS of 882,737,152 bytes. Differences between these
cold cohorts include host load and installed body counts.

The fixed browser passed the explicit LibJS headless smoke.
A fresh live guest visit displayed the composer with LibJS, installed
1,296 compiled bodies and ran 100 native entries. The startup
transport error did not recur. The browser and guard exited zero.
This check covered page load. The final exact upstream AST corpus
passed 99 of 100 with the existing `classes.js` mismatch.

## Stack storage for LibJS call operands on December 3, 2026

A fresh active archive visit on the 33-unit baseline at `1a4e63703`
verified executable SHA-256
`9662bc99d824458048722609ab2200e2e62368d28a63e896aff5317ac80f1e1a`.
It installed 4,238 native bodies during the 18-second observation.
This first visit recorded zero native entries. The browser and
memory guard exited zero, and the active document PNG matched
SHA-256 `3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.

Commit `dd4518f4e` copies small non-adjacent operand lists from the
rooted caller frame into bounded C stack storage. Ordinary and native
callees already copy that view before executing code. Exposed callers
and checked operand dispatch keep the reusable heap workspace.
Adjacent registers and empty calls retain their existing paths.
The runtime switch `VOX_LIBJS_STACK_ARGUMENT_SNAPSHOTS=0` selects the
pooled path and uses the same bytecode and compiled cache.

The focused tests passed with V `0.5.2 3c6a222`,
`-enable-globals -memory-limit 10G -cc clang`, in default GC,
`-gc none`, and staged `-prealloc -gc none -d vox_js_heap` with
4 MiB task and allocation collection triggers. An initial version
using a V fixed array was rejected by the preallocation test because
the compiler moved 64 bytes per call to the heap. The version above
passed that allocation bound. Both the pooled and checked-operand
controls passed. The staged native-tier and bytecode-cache tests
passed. The exact upstream AST corpus passed 99 of 100 fixtures,
with the existing `classes.js` mismatch and exit 1.

### Matched native call fixture

A release preallocation fixture ran 190,000 mixed constant/register
calls and verified the exact integer checksum 36,103,040,000. In
separate eligibility visits with Clang disabled, both paths reopened
the same three bodies and recorded 190,002 native entries and
2,660,011 direct steps. The stack path used 190,001 snapshots and
the pooled path used none. The measurement visits disabled the
execution diagnostics and read the current process counter after
closing the native code. Each visit and the memory guard exited zero.

| Pair | Pooled argument workspace | Stack argument snapshot |
| --- | ---: | ---: |
| 1 | 662,678,827 | 636,434,796 |
| 2 | 662,659,366 | 636,383,012 |
| 3 | 662,628,793 | 636,383,901 |
| 4 | 662,576,709 | 636,431,289 |
| 5 | 662,615,702 | 639,432,997 |
| 6 | 662,632,042 | 636,397,515 |

The medians were **662,630,417.5** and **636,414,402** instructions,
a **3.96%** reduction on the call fixture. The initial fixture
driver rejected a rounded checksum print format and exited before
paired measurement. The measured driver used a fresh trained cache
and the fixture continued to assert the complete checksum internally.

### Matched warm ChatGPT replays

The published build trained 3,728 native bodies in an active
archive replay. The matched warm visits used that same native
cache with the compiler set to `/usr/bin/false`, a read-only native
lookup index, and the same seed bytecode files. Fresh processes
started with fresh profiles and HTTP caches. Background parsing
and bytecode completion were disabled for all warm trials, to
keep the seed and compiler conditions matched. Each visit executed
LibJS and checked the frozen page content and the unchanged
active 1× PNG. The active capture retained Vox's ordinary cookie
banner policy. The cold comparison below retained its separate
unfocused reference and both cookie controls.

An initial active training attempt explicitly enabled the banner.
Its PNG differed from the retained active image by 102,892 pixels
and was rejected. The next active training replay matched the
PNG exactly but was rejected by a content gate that was still
using the unfocused button list. Inspecting both audits identified
the two banner controls as the difference. The matched trials
used the correct active-view list. No timed warm trial was
discarded.

Both separate eligibility visits reopened 2,396 compiled bodies.
The pooled path ran 220,388 native entries and 6,219,853
direct steps. The stack path ran 220,379 native entries,
6,219,791 direct steps and 377,323 argument snapshots. The
browser exits were zero, and neither visit initialized
JavaScriptCore. The measured visits disabled those diagnostics.

| Pair | Pooled, Vox process instructions | Stack, Vox process instructions |
| --- | ---: | ---: |
| 1 | 30,426,918,266 | 31,324,549,817 |
| 2 | 31,566,027,551 | 30,818,481,158 |
| 3 | 30,440,307,398 | 30,516,843,241 |
| 4 | 30,457,835,843 | 30,309,551,632 |

The medians were **30,449,071,620.5** and **30,667,662,199.5**
launch-through-PNG process instructions. The stack median was
0.72% higher, with two pairs faster and two slower. This cohort
does not establish a page-level gain. The warm processes reopened
2,396 to 2,399 bodies and recorded zero new compilations and
281 frontend misses each. One-minute launch loads ranged from
5.89 to 10.39 on 18 logical CPUs. All eight browser processes
exited zero. The first warm driver exited 1 after its first
timed capture because it expected execution counters that were
disabled for timing. The fixed driver rechecked that capture
and kept it in the original pair. The remaining seven launches
and their guard exited zero.

A separate stage trace reopened 2,396 compiled bodies, executed
220,379 native entries and matched the active PNG. The main thread
retired 36,332,841,695 instructions through PNG encoding.
Other HTML tasks accounted for 14,078,814,500 exclusive instructions
and module frontend work for 2,114,700,537. The trace includes
its own counter overhead. The direct launch shares its parent
coalition, so these figures use the independent main-thread counter.
The browser and guard exited zero.

### Cold ChatGPT replay and live startup

The 33-unit parallel-C production receipt verified `dd4518f4e`
with executable SHA-256
`0d08e947062686e523ac152137795e33272529c8b4538360dc43c4a048511845`.
The explicit LibJS headless smoke passed. Both cold cohorts used the
unchanged v2 archive and references, original author scripts, fresh
private profiles and caches, 1024×768 at 2×, and five-second unfocused
settling. OS filesystem and shader caches were retained. Both use
exclusive coalition instructions from launch through PNG encoding
for Vox and the CDP capture bracket for Brave. Brave reported
Chrome/158.0.8127.92. The launcher and framework SHA-256 values were
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.

The first cold cohort retained seven browser pairs. All seven Brave
attempts stopped before browser launch because CoreGraphics had no active
display. Its only online display was asleep. The Vox coalition PNG
checkpoints were 47,654,795,632, 50,473,474,835, 48,072,480,737,
49,088,782,450, 50,715,143,717, 48,622,520,458 and 51,909,275,672.
The fourth Vox attempt failed the task ownership check. The six
audited Vox attempts matched the full content and exact pixels.
Independent rechecks also matched pixels and content on the fourth
Vox attempt. All Vox processes exited zero. The comparison and guard
exited 1.

A temporary display wake assertion restored the existing test window
placement and allowed a fresh seven-pair cohort. The one-minute host loads
ranged from 9.65 to 19.24 on 18 logical CPUs.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions | Vox installed bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 50,005,647,914 | 16,905,010,948–16,941,524,827 | 29,545,331,381 | 272 |
| 2 | 48,226,890,445 | 16,792,047,892–16,806,482,796 | 29,920,956,577 | 400 |
| 3 | 52,597,086,236 | 16,914,256,780–16,926,925,139 | 29,941,976,394 | 272 |
| 4 | 50,762,967,288 | 16,776,571,086–16,786,000,917 | 30,166,242,131 | 272 |
| 5 | 50,570,532,808 | 16,807,020,489–16,816,509,238 | 29,489,409,853 | 272 |
| 6 | 48,782,840,334 | 16,787,412,616–16,804,241,326 | 29,743,833,944 | 144 |
| 7 | 50,462,992,349 | 17,201,319,813–17,215,387,390 | 30,553,794,480 | 400 |

The medians were **50,462,992,349 Vox instructions** and
**16,807,020,489 Brave lower-bound instructions**. The conservative
highest-Vox to lowest-Brave ratio was **3.1352**. All 14 browser
processes and the independent full content and exact pixel recheck
exited zero. The cohort and guard exited 1 on the performance target.
The guard adopted 72 process identities and sampled peak aggregate
RSS of 868,286,464 bytes.

A separate live visit displayed the guest heading and composer
under LibJS, with 1,808 bodies installed and 237 native entries.
JavaScriptCore stayed uninitialized. The startup transport error
did not recur during this page-load check. The browser and guard
exited zero.

## Bytecode completion helper batches on December 3, 2026

Two instrumented cold archive visits on the 33-unit parallel-C baseline
at `cb2f8405a` used executable SHA-256
`9611e5ba74d6c3a15487915d640cde0188d1634df59627f4234e9f9fa6dcb08c`.
They reported 148 and 7 syntax reparses with bytecode completion
enabled and disabled, respectively. The corresponding reparse logs
covered 2,503,107 and 16,359 source bytes. The enabled run loaded 140
bytecode-cache files through completion while the disabled run loaded
none. The differing helper policy and tracing make these startup
diagnostics. Both browsers executed LibJS, matched the retained active
1× PNG, and exited zero under the memory guard.

Commit `664cae490` reuses one LibJS VM per helper process image, with
a fresh realm per source. It raises the per-image job ceiling from 16
to 64 and keeps the existing 128 MiB footprint checkpoint after every
job. If the sample is unavailable, the worker still uses one job per
image. The helper processes all queued work without executing author
code. The focused regression completes two independent module sources
and verifies their nested functions and isolated state on reopen.

The code-cache tests passed under V `0.5.2 3c6a222` with
`-enable-globals -memory-limit 10G -cc clang` in default GC,
`-gc none`, and staged `-prealloc -gc none -d vox_js_heap`.
The staged fresh-VM control also passed, with 4 MiB allocation and task
triggers. The native inherited-lock regression passed. The exact
upstream AST corpus passed 99 of 100 and retained the existing
`classes.js` mismatch.

### Fixed archived helper queue

The explicit LibJS headless smoke passed on the 33-unit production
executable at `664cae490`, SHA-256
`4c4cc7a46f1d946d6a904c12c4ea18df00ad08badf4f95b0b08a1b9083c5a07d`.
An archived cold seed with the completion worker disabled supplied
136 incomplete bytecode files with 24,711,992
total bytes and original source bodies totaling 2,456,283
bytes. The ordered key set had SHA-256
`f3c72333f1c6fa48246b6a133aa9a9f0acdca4034e69e7ce05db4b2e348eb674`.
Each trial started with private copies of the same files and jobs.
The direct helper count used `proc_pid_rusage` at process exit, before
reaping. All jobs finished and all completed files matched byte for
byte. The aggregate output SHA-256 was
`1436db0be4075a7015a896f1c8cc0c26bdd3f10283a1b7fdfe71a4812bb3241b`.

| Maximum jobs per image | VM policy | Process images | Diagnostic helper instructions | Largest end-of-batch footprint, bytes |
| --- | --- | ---: | ---: | ---: |
| 16 | Per job | 9 | 5,387,301,437 | 68,321,904 |
| 64 | Per image | 3 | 4,082,861,521 | 92,045,984 |
| 16 | Per image | 9 | 5,338,047,477 | 66,716,272 |
| 64 | Per job | 3 | 4,229,889,898 | 98,763,400 |

The eligibility comparison observed three images with the new settings
and nine with the legacy settings. The new setting's largest sampled
batch-end footprint was 92,045,984 bytes. Measurement runs disabled
batch logging.

| Pair | 16 jobs and fresh VMs | 64 jobs and reused VMs |
| --- | ---: | ---: |
| 1 | 5,539,616,045 | 4,202,314,716 |
| 2 | 5,470,280,141 | 4,128,754,936 |
| 3 | 5,438,128,027 | 4,168,723,419 |
| 4 | 5,411,577,776 | 4,282,128,400 |

The medians were **5,454,204,084.0** and **4,185,519,067.5** helper instructions,
a **23.26%** reduction. The helper and memory guard
exited zero. This isolates the completion worker from page startup.

### Browser comparison and the restored batch limit

Two four-pair same-binary browser comparisons on `664cae490` varied
the helper settings with fresh private profiles and caches. Both used
the unchanged archive, original scripts, 1024×768 at 2×, five-second
unfocused settling, and launch-through-PNG coalition counters.
All 16 browser captures passed ownership, full content, exact pixels,
and normal browser exit checks. Both memory guards exited zero.
One-minute launch loads ranged from 7.96 to 12.68
on 18 logical CPUs.

| Pair | Legacy 16 jobs, fresh VM | 64 jobs, reused VM | Legacy 16 jobs, fresh VM | 16 jobs, reused VM |
| --- | ---: | ---: | ---: | ---: |
| 1 | 49,722,166,618 | 50,475,706,123 | 50,478,801,186 | 54,109,968,774 |
| 2 | 50,846,436,815 | 51,945,112,160 | 55,021,489,356 | 49,389,907,348 |
| 3 | 50,596,276,840 | 53,062,000,488 | 53,624,879,882 | 54,062,520,228 |
| 4 | 49,666,796,789 | 51,580,143,421 | 54,120,262,412 | 51,090,711,487 |

In the larger-batch comparison, the medians were
50,159,221,729 and 51,762,627,790.5. The larger batches raised
launch-through-PNG instructions in every pair, with a median
**3.20%** increase. Commit `7583fa0b5` restores
the 16-job default and retains VM reuse. At 16 jobs, the checked
medians were 53,872,571,147 and 52,576,615,857.5. Individual pairs
moved in both directions and the two modes installed different
native body counts in two pairs. These page measurements leave
the effect of VM reuse on cold launch unresolved.

A separate fresh 136-job seed isolated VM reuse with both configurations
limited to 16 jobs. Its original sources totaled 2,443,472
bytes. Every completed file matched across the helper modes.

| Pair | 16 jobs, fresh VM | 16 jobs, reused VM |
| --- | ---: | ---: |
| 1 | 5,588,429,116 | 6,567,268,545 |
| 2 | 5,707,424,531 | 5,670,532,107 |
| 3 | 5,676,281,224 | 5,639,220,763 |
| 4 | 5,723,692,168 | 5,641,804,305 |

The helper medians were **5,691,852,877.5** and **5,656,168,206**,
a **0.63%** reduction. All jobs, processes and the
memory guard completed. The initial component attempt discovered
that the native-reopen diagnostic had already completed the seed
cache and exited before any helper trials. The measured comparison
used a fresh seed with a fixed bytecode queue.

### Cold Brave comparison with the experimental larger batches

The seven alternating pairs used the same verified `664cae490` browser
and the same archive, rendering and capture policy. Brave's capture
bracket includes CDP PNG delivery.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions | Vox installed bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 49,914,189,550 | 17,208,085,646–17,223,503,972 | 30,321,738,287 | 272 |
| 2 | 48,780,304,954 | 16,758,837,720–16,758,855,510 | 29,967,438,027 | 272 |
| 3 | 51,590,671,019 | 16,803,009,352–16,825,507,699 | 30,303,097,549 | 272 |
| 4 | 49,215,358,998 | 16,698,561,555–16,827,124,468 | 30,350,721,282 | 400 |
| 5 | 50,347,341,220 | 16,804,284,911–16,804,444,942 | 30,626,621,670 | 400 |
| 6 | 49,129,199,668 | 16,782,695,147–16,822,917,981 | 30,259,379,296 | 272 |
| 7 | 49,033,781,307, ownership rejected | 16,766,416,743–16,775,481,455 | 30,028,761,438 | 272 |

The six audited pairs had medians of 49,564,774,274 Vox and
16,792,852,249.5 Brave lower-bound instructions. The seventh Vox capture
failed the process-ownership audit. The comparison and guard exited 1.
All 14 browsers exited zero, and independent full content and exact
pixel rechecks passed every capture. A separate fresh process with Clang
disabled reopened 827 compiled bodies and
executed 98,082 native entries and
2,397,543 direct steps. The browser,
PNG, and guard checks passed on that reopen.

### Cold Brave comparison with the published 16-job limit

The 33-unit parallel-C production receipt verified `7583fa0b5` with
executable SHA-256
`ff14e218010ed60a610e660b82762059260d742b118f6f58d21bf127ad82f0d2`.
Brave's CDP product was Chrome/158.0.8127.92. Its launcher SHA-256 was
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and its framework SHA-256 was
`eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
Both browsers ran the original v2 archive scripts at 1024×768 and 2×
with fresh private profiles and caches and five-second unfocused
settling. OS filesystem and shader caches were retained. Counters span
exclusive coalition creation through the encoded Vox PNG and through
the Brave CDP capture bracket, including window and target setup.
The one-minute launch load ranged from 5.42 to 9.73 on 18 logical CPUs.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions | Vox installed bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 53,910,610,468 | 17,183,256,024–17,190,175,508 | 32,087,376,867 | 528 |
| 2 | 55,576,393,084 | 22,541,582,872–22,549,650,142 | 31,358,511,802 | 400 |
| 3 | 50,789,533,533 | 16,806,894,081–16,813,356,151 | 30,175,490,018 | 272 |
| 4 | 48,976,821,940 | 16,789,447,336–16,803,175,902 | 29,629,211,728 | 272 |
| 5 | 49,190,712,320 | 16,776,810,310–16,782,082,020 | 30,140,266,632 | 272 |
| 6 | 51,907,539,862 | 16,825,862,302–16,845,266,814 | 29,958,413,670 | 272 |
| 7 | 48,126,298,709 | 16,838,691,766–16,867,569,496 | 30,264,004,088 | 400 |

All seven pairs passed the ownership, content, exact pixel and normal
browser exit checks. The independent content and pixel recheck also
passed. The medians were **50,789,533,533 Vox instructions** and
**16,825,862,302 Brave lower-bound instructions**. The highest Vox
checkpoint divided by the lowest Brave lower bound was **3.3127**.
The cohort and guard exited 1 on the comparison target, while all
14 browser processes and the independent recheck exited zero. The
cohort guard adopted 72 process identities and sampled a peak
aggregate RSS of 1,084,407,808 bytes.

The explicit LibJS headless smoke passed on this executable. A fresh
archive revisit using pair 1's native cache and `/usr/bin/false` as
the compiler reopened 463 bodies and executed 73,703 native entries
and 1,189,262 direct steps. JavaScriptCore stayed uninitialized, the
active 1× PNG matched, and the browser and guard exited zero.
A separate live guest visit displayed the composer and heading,
installed 1,808 compiled bodies, and executed 19,933 native entries
with JavaScriptCore uninitialized. Its 29 logged completion batches
contained at most 16 jobs each. The live browser and guard exited zero.
The earlier large-batch live run logged a startup transport error,
which did not recur in this visit. The live check covered page load.

Two warm wall-stack diagnostics ran with the same native cache and
Clang disabled. The 1.2-second attach on `7583fa0b5` saw 582 of 663
main-thread samples waiting in the AppKit event loop. A 250 ms attach
on the subsequent 33-unit build at `1a4e63703` (executable SHA-256
`9662bc99d824458048722609ab2200e2e62368d28a63e896aff5317ac80f1e1a`)
sampled startup work. Of its 616 main-thread observations, 349 had
`VM.run_executable` on the stack, including 333 with
`execute_reused_argument_call`. These are overlapping stack counts.
Both visits reopened 463 compiled bodies, executed 73,703 native
entries, and matched the same active 1× PNG. Browser and guard exits
were zero.

## Validated compiled property reads on December 3, 2026

The 33-unit parallel-C baseline at `916793972`
had executable SHA-256
`d8e2298ea24d6c704a41d575dfb0f94c9e351310f860cb2b86837b14375ebb33`.
A cold archive visit installed 4,240 compiled bodies. Two fresh reopens
with Clang disabled executed 262,043
and 262,033 native entries, including
1,095,407 and
1,094,913 specialized
property reads. Both matched the active 1× reference PNG. The early
main-thread sample included the checked property callback. Browser and
guard exits were zero for training and both reopens.

Commit `cb2f8405a` reuses the entry's compiler-owned validation for
native property reads. The compiler's immutable executable contract
covers the cached instruction, layout, and destination. The callback
reads the live frame and uses its checked bounds, including after
getters and host calls. Embedders using mutable executables retain the
plan comparisons and post-getter destination lookup.
`VOX_LIBJS_NATIVE_CHECK_PROPERTY_PLANS=1` selects that callback
for the same-binary control.

The standalone component used V `0.5.2 3c6a222`, `-prod -prealloc
-gc none -d vox_js_heap -enable-globals -memory-limit 10G -cc clang`.
Every process produced the expected checksum and ran 320,000 reads.
Eligibility runs counted four native entries and all 320,000 specialized
reads in both modes. The measured processes opened the same compiled
library with the compiler disabled. The process counter spans
launch through exit.

| Pair | Checked property plans | Reused validation |
| --- | ---: | ---: |
| 1 | 308,997,841 | 282,951,858 |
| 2 | 308,942,244 | 282,643,243 |
| 3 | 309,088,705 | 282,724,748 |
| 4 | 309,075,630 | 282,799,970 |
| 5 | 308,980,026 | 282,903,113 |

The component medians were **308,997,841** and **282,799,970**,
a **8.48%** reduction. Every process and its guard exited zero.

Focused native property tests passed in default GC, no GC and staged
preallocation with 4 MiB allocation and task triggers. The staged
checked control passed too. Coverage includes getter throws, exact
instruction budgets, cache reuse, mutable destinations and live frame
storage changed by a getter. The specialized index and length tests
also passed in default GC. The exact AST corpus passed 99 of 100 and
retained the existing `classes.js` mismatch.

### Matched warm archive replays

The production receipt verified `cb2f8405a`
in 33 parallel-C units with executable SHA-256
`9611e5ba74d6c3a15487915d640cde0188d1634df59627f4234e9f9fa6dcb08c`. The explicit LibJS headless smoke
passed. Training installed 3,344
bodies through capture. All paired visits used its same native cache
and restored the same initial bytecode files, with a read-only native
lookup index, disabled background parsing and a disabled compiler.
Each fresh process started with an empty profile and HTTP cache.
They matched the active 1× PNG SHA-256
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.

Both eligibility runs reopened 2,174
compiled bodies. The checked and reuse cases ran
217,644 and 217,648
native entries with 848,228
and 848,232
specialized property reads. JavaScriptCore stayed uninitialized.
The timed visits disabled those execution diagnostics.

| Warm pair | Checked, Vox process instructions | Reused, Vox process instructions |
| --- | ---: | ---: |
| 1 | 30,585,828,873 | 30,180,744,972 |
| 2 | 30,505,465,702 | 30,389,725,370 |
| 3 | 30,442,885,065 | 30,245,297,895 |
| 4 | 30,641,051,878 | 30,081,403,645 |

Median launch-through-PNG process instructions fell from
**30,545,647,287.5** to **30,213,021,433.5**, a **1.09%** reduction.
All four pairs moved in the same direction. The paired browsers
recorded zero background parses and 281–282 frontend cache misses
each. One-minute launch loads ranged from 8.62 to
11.13 on 18 logical CPUs. Browser and guard exits were zero.

A separate traced warm revisit showed the shared native property
callback on the main-thread stack and matched the same PNG. The full
stage trace recorded 36,953,605,207 main-thread instructions. It
attributed 14,199,082,383 exclusive instructions to other HTML tasks
and 2,117,118,538 to the module frontend. The stage counters include
instrumentation overhead. Both traces and their guards exited zero.

### Cold Brave comparison and live guest load

The seven alternating cold pairs used the same verified production
executable and the default property callback policy. The protocol
retained the v2 archive, original author scripts, private profiles
and caches, five-second unfocused settle, and 1024×768 at 2×.
The counter starts with exclusive resource coalition creation and
ends at Vox PNG encoding or Brave's bracketed CDP PNG delivery.
Across both browsers, one-minute launch loads ranged from 7.30 to
10.66 on 18 logical CPUs.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions | Vox installed bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 51,820,986,829 | 17,248,710,042–17,254,789,598 | 30,539,832,725 | 400 |
| 2 | 49,257,974,462 | 16,865,342,078–16,872,914,267 | 29,638,624,342 | 272 |
| 3 | 50,411,040,266 | 16,848,797,425–16,864,270,713 | 30,155,790,833 | 272 |
| 4 | 52,661,510,455 | 16,852,398,378–16,862,415,918 | 30,103,446,512 | 272 |
| 5 | 49,540,134,446 | 16,851,832,375–16,852,584,230 | 30,343,543,121 | 400 |
| 6 | 50,057,989,849, ownership rejected | 16,773,722,729–16,796,093,290 | 30,484,774,624 | 400 |
| 7 | 47,804,404,707 | 16,787,889,295–16,803,215,110 | 30,310,693,121 | 400 |

The six audited pairs had medians of **49,975,587,356 Vox** and
**16,852,115,376.5 Brave lower-bound** instructions. The conservative
ratio for those pairs was **3.1369**. The sixth Vox
capture failed to establish a stable process ownership set at its PNG
checkpoint. The comparison and guard exited 1. The guard adopted
81 processes and sampled
867,057,664 bytes aggregate peak RSS.
Each browser exited zero. The separate recheck passed all 14 full
content and exact pixel checks and its guard exited zero.

The fresh live guest page over the configured connection rendered one
heading and one composer. LibJS installed
1,936 native bodies and executed
5,618 native entries, including
44,669 specialized
property reads. JavaScriptCore stayed uninitialized. The startup
transport error recurred. The browser and guard exited zero. No prompt
was submitted during this check.

## Bulk native plan literals on December 3, 2026

A cold archive capture installed 2,448 bodies in 20 compiler
invocations on the 33-unit parallel-C build at `c6e59cc93` with executable SHA-256
`7bc36d816dc8b55cb48aeb1c650a1044546924692cb95e76ea431bf7f7632a1a`.
The browser performed zero native entries by capture. It matched the
retained active 1× PNG SHA-256
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.
The compiler wrapper retained source bytes and forwarded the production
arm64 FastISel flags. Browser and guard exits were zero.

Commit `4a4ef5481` emits the bulk move, operation and property tables
as adjacent C byte literals on little-endian builds. A C union keeps the
word view aligned. Its exact length and the explicit loop sentinel preserve
the old table layout. Optimized startup code uses its existing lowering.
`VOX_LIBJS_NATIVE_INTEGER_TABLES=1` selects the previous bulk encoding.

Three matched prototype pairs per 128-body capture compiled the integer
and union encodings with Apple Clang `2100.4.1.1`. Instructions cover
the direct `clang -cc1` invocation through object emission.

| Original generated C bytes | Integer compiler median | Union compiler median | Fewer instructions |
| --- | ---: | ---: | ---: |
| 760,300 | 1,907,895,928 | 1,705,034,215 | 10.63% |
| 987,025 | 2,499,046,845 | 2,256,897,040 | 9.69% |

The prototype used original source SHA-256
`b4ceea009258d8bf5f076565eda905c1538e2c2f19c97daf6a33e19680cf54fb`
and
`4f3acec09de0c1b143bb409da66ae4504a6554fb0801131fdd6fd8b46309ba0f`.
An earlier cast-based prototype also saved about 9% while nearly
doubling the C input size. The union experiment used shorter escapes
and retained typed access. All compiler and guard exits were zero.

The focused native move, branch, property, and cache tests passed
with V `0.5.2 3c6a222` and `-enable-globals -memory-limit 10G -cc clang`.
The move, branch, property, and byte-encoding checks ran in default GC,
no GC and staged preallocation, with 4 MiB task and allocation
triggers in the staged run. The native disk cache check also ran in
staged preallocation. The staged integer control passed the branch
and property regressions. The new test compiles and executes the C
table with all 256 byte values, a literal chunk boundary, and its
zero sentinel. The exact upstream AST corpus passed 99 of 100 and
retained the existing `classes.js` mismatch.

### Production compiler and native execution

The managed production receipt verified `4a4ef5481` in 33 parallel-C
units with executable SHA-256
`4fe7bc5066776cb3f14c2ff325633c35b494bfee29b05d78a16bf88447198bcc`.
Its explicit LibJS smoke passed. Matched frozen-page training profiles
installed 2,064 integer-table bodies and 2,320 literal-table bodies,
with distinct batch completion counts at the fixed capture time.
Both active PNGs matched and JavaScriptCore stayed uninitialized.
The cold diagnostics recorded zero native entries.

The production capture had three complete common 128-body batches in
the same export order. The two largest by control source size ran
three object-emission pairs each with matching compiler flags.

| Ordered key SHA-256 | Integer compiler median | Literal compiler median | Fewer instructions |
| --- | ---: | ---: | ---: |
| `b2d01a48a7596bc51605a06d99ffb3c73e1edea46666fb21bdd75c7dd76cbdb6` | 1,872,978,135 | 1,709,250,087 | 8.74% |
| `3ba8f0fae58cd15c0b008c0f77b7f94ac62395146a8d1238fcc401201dfb2c8b` | 2,163,635,720 | 1,929,419,493 | 10.83% |

The outputs were byte-identical for each pair, with respective object
SHA-256 hashes `b2f5cd40e59546b92e53dd5555d850f01aa455802fbdb8c4fc96ca3a28edeb47`
and `4a8a76c180dbc84de8129e66543fd0735c044bc96bdd3e4cc1febd3ebd0d79dc`.
Generated C grew from 756,540 to 1,040,299 bytes and from 867,136 to
1,251,005 bytes. Object sizes stayed at 577,216 and 685,352 bytes.
All compiler, browser, and guard exits for these diagnostics were zero.

The warm comparison rebuilt libraries with identical group membership
across 2,030 shared function keys in 16 libraries per mode. Each
fresh process started with the same bytecode files and empty private
profile and HTTP cache. Both modes disabled background parsing and
used the same generator settings. The compiler was disabled and the
lookup index was read-only. The eligibility visits reopened 1,339
and 1,341 bodies and executed 114,983 and 114,988 native entries,
with 2,281,049 and 2,281,351 direct operations. Timed visits each
reopened 1,339 bodies. All active PNGs matched.

| Pair | Integer tables, Vox process instructions | Byte literals, Vox process instructions |
| --- | ---: | ---: |
| 1 | 29,280,363,953 | 29,175,426,878 |
| 2 | 29,457,099,549 | 29,321,285,054 |
| 3 | 29,325,484,689 | 29,377,538,628 |

Launch-through-PNG browser-process medians were
29,325,484,689 and 29,321,285,054. The ranges overlap.
The timed runs recorded zero background parses and 281 frontend
cache misses each, with 14–18 frontend hits. One-minute launch loads
ranged from 10.02 to 14.45 on 18 logical CPUs. All browser and guard
exits were zero.

A separate experiment combined consecutive labels into C case ranges
in the two literal-table translation units. Its compiler medians were
1,689,442,238 versus 1,713,460,770 on one unit and 1,944,847,883
versus 1,926,501,482 on the other. Both objects grew. The guard and
all compiler processes exited zero. The case-range change was discarded.

### Cold Brave comparison and live guest load

All seven alternating pairs used the same production executable with
byte literals enabled, empty private profiles and caches, the sealed v2
archive with original author scripts, unfocused 1024×768 at 2× and
a five-second settle. The counter spans creation of the exclusive
resource coalition through encoded PNG capture. Brave's bracket includes
CDP PNG delivery. Brave reported Chromium `158.0.8127.92` and V8
`15.8.62.31`. One-minute launch loads ranged from 9.22 to 11.85 on 18
logical CPUs.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions | Vox installed bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 51,675,026,671 | 17,065,195,284–17,175,100,209 | 30,069,313,691 | 272 |
| 2 | 48,612,276,947 | 16,769,608,528–16,799,723,430 | 30,130,504,699 | 272 |
| 3 | 51,836,084,511 | 16,743,828,992–16,752,423,088 | 30,068,792,065 | 272 |
| 4 | 48,537,366,916 | 16,807,565,479–16,858,506,915 | 30,150,238,770 | 272 |
| 5 | 49,921,769,323 | 16,702,289,960–16,739,974,033 | 29,945,829,454 | 272 |
| 6 | 49,993,252,844 | 16,826,413,409–16,827,359,615 | 30,394,319,051 | 400 |
| 7 | 50,936,861,648 | 16,766,017,843–16,782,413,095 | 30,594,999,079 | 400 |

The medians were **49,993,252,844 Vox** and **16,769,608,528 Brave
lower-bound** instructions. The conservative ratio was **3.1035**.
All 14 browsers exited zero and all seven pairs passed task ownership,
full content, and exact pixel verification. Independent rechecks passed
and their guard exited zero. The comparison and guard exited 1 on the
performance threshold. The comparison guard adopted 78 processes,
reported no adoption error, and sampled 864,665,600 bytes aggregate
peak RSS. This cohort shows no page-level improvement over the earlier
measurements on different builds.

A fresh live profile using the configured connection displayed one
guest heading and one composer. It installed 1,936 native bodies,
executed 5,612 native entries and ran 69,128 direct steps before
shutdown. JavaScriptCore stayed uninitialized. The startup transport
error recurred. The browser and guard exited zero. No prompt was
submitted during this check.

## Eager native batches and bytecode completion on December 3, 2026

### Later hot bodies during startup

The cold diagnostic on the 33-unit parallel-C build at `cb03a1528`
used executable SHA-256
`c7306a38395bf758dfd79d340f9252be088dd5081e16a8b32a4043c1d5d36bfd`.
The active 1× original archive replay used private profiles and caches,
five seconds after the bootstrap marker, and the stable document SHA-256
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.
The compiler diagnostic forwarded the stock bulk flags in every visit.
The FastISel variant changed Clang's instruction selection for the
first batch while keeping the optimized generator's C. The first-launch
timestamps include the browser driver's setup. All browser and guard
exits were zero.

| Order | Mode | First Clang start, seconds | Installed bodies at shutdown | Native entries at shutdown | Browser process instructions |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | Quiet | 3.546 | 272 | 0 | 30,060,990,638 |
| 2 | Eager, O2 | 0.799 | 528 | 197 | 30,437,102,264 |
| 3 | Eager, O0 FastISel | 0.904 | 656 | 198 | 30,705,866,647 |
| 4 | Eager, O0 FastISel | 0.971 | 784 | 9 | 31,136,762,497 |
| 5 | Eager, O2 | 0.862 | 528 | 197 | 30,232,413,085 |
| 6 | Quiet | 3.382 | 272 | 0 | 29,599,989,452 |

Commit `f665c9ae0` lets LibJS's opt-in early scheduler start up to
three small batches during the existing startup window. The additional
batches require 16 observed calls for each body. The cap allows the
ordinary queue to resume. The normal quiet scheduler remains the default.
The one-batch control uses `VOX_LIBJS_NATIVE_CACHE_ONE_EAGER_BATCH=1`.
The regression executes the successive bodies in the same VM and verifies
that the cold key backlog survives and that the cap stops early jobs.

The candidate's 33-unit production executable had SHA-256
`3cf1d7d92a4381f8b0fd3c9982bab3b87e72ad4a58074567c6cac74354406287`.
Both diagnostic eligibility visits used the unwrapped compiler and entered
native code with JavaScriptCore uninitialized. The one-batch replay ran
198 native entries and 1,847 direct steps. The multiple-batch replay ran
534 native entries and 4,165 direct steps. At shutdown they had installed
528 and 544 native bodies in five and seven compiler invocations.

| Pair | One eager batch, process instructions | Multiple eager batches, process instructions |
| --- | ---: | ---: |
| 1 | 30,013,163,695 | 29,958,368,884 |
| 2 | 30,218,333,948 | 30,037,805,597 |
| 3 | 29,950,331,494 | 32,422,557,203 |

The process medians were 30,013,163,695 and 30,037,805,597. Extra
batches showed no page-level saving. Every browser exited zero and the
active 1× PNGs matched. The initial checker and its guard exited 1 because
the unfocused Brave button reference includes two cookie-banner buttons
outside this active diagnostic workload. A separate check verified the
expected headings, links, editor, bootstrap, and consistency of the
nine other viewport button identities across all eight active visits.
This diagnostic excludes Clang's instructions. A fresh process reopened
401 bodies from the multiple-batch cache and executed 70,545 native
entries and 3,538,970 direct steps. Its exact PNG and guard passed.
The deliberate `/usr/bin/false` compiler rejected the remaining misses.

### Avoid completion jobs for bytecode already written

The first startup stack sample took 483 main-thread observations.
Seventy-one landed under idle syntax release, including 45 under
`write_code_cache`. These wall samples include filesystem waiting.
A cold archive run with the completion helper disabled wrote 160
bytecode files. Seventeen already contained all ordinary function bodies.

Commit `256125916` marks bytecode complete when the writer already
has every ordinary and synthesized body. A missing executable still
queues the completion helper. The regression covers a warm reopen and
an uncompiled class field initializer in a module without ordinary
function bodies. The startup and bytecode-cache tests passed under V
`0.5.2 3c6a222` with `-enable-globals -memory-limit 10G -cc clang`
in default GC, no GC and staged preallocation with 4 MiB JS-heap task
and allocation triggers. The one-batch, quiet and prior cache-writer
controls also passed. The exact upstream AST corpus passed 99 of 100
and retained its existing `classes.js` mismatch.

The 33-unit parallel-C production executable at `256125916` had SHA-256
`53ce002f6cecfe725e5882a793c45d73c413c607e79d1cf4b94b018cc2820dcb`.
The explicit LibJS headless smoke passed. Two fresh archive visits on
that executable held the completion helper off and alternated
`VOX_LIBJS_CODE_CACHE_COVERED_WRITE=0` and `1`. Both wrote the same 158
cache files, with 25,375,594 total bytes. Seventeen changed their
completion marker and header integrity hash only. All other bytes in
all files matched. Their sorted key set had SHA-256
`c67632b758c1db18f3fbb8bbf242048b99f88bc890ef20aa52b81af867a78492`.
Both active PNGs matched and the browser and guard exits were zero.

A separate component measurement directly invoked the completion helper
on the same 16 queued archived sources and bytecode cache files. Only
the completion marker and corresponding header hash differed. All jobs
were consumed and all files ended complete. The counts use
`proc_pid_rusage` after process exit and before reaping the helper.

| Pair | Incomplete marker, helper instructions | Complete marker, helper instructions |
| --- | ---: | ---: |
| 1 | 327,061,157 | 269,600,829 |
| 2 | 326,449,912 | 270,810,774 |
| 3 | 325,409,016 | 268,750,848 |

The helper medians were 326,449,912 and 269,600,829 instructions.
This diagnostic deliberately queued both sets. Normal visits avoid
queuing the already complete files. All helper and guard exits were zero.

### Cold Brave comparison and live guest load

The seven alternating pairs on the `256125916` bundle used the unchanged
v2 archive, original author scripts, five-second unfocused settling,
1024×768 viewport at 2×, and fresh private profiles and caches. The
counter starts at exclusive coalition creation and ends at encoded
document PNG capture for Vox. Brave's bracket includes CDP capture
delivery. Brave reported Chromium `158.0.8127.92` and V8 `15.8.62.31`.
Across both browsers, one-minute launch loads ranged from 5.93 to 7.47
on 18 logical CPUs.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions | Vox installed bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 49,172,842,647, ownership rejected | 17,173,940,025–17,189,804,183 | 29,810,457,965 | 400 |
| 2 | 50,024,559,069 | 16,818,077,684–16,822,349,755 | 30,187,893,700 | 400 |
| 3 | 48,998,039,959 | 16,957,196,646–16,965,186,367 | 29,954,286,125 | 272 |
| 4 | 48,331,350,564 | 16,798,912,107–16,846,184,332 | 29,901,590,318 | 272 |
| 5 | 48,714,719,243 | 16,819,144,898–16,927,772,240 | 30,188,097,991 | 400 |
| 6 | 51,240,682,229 | 16,878,871,258–16,906,097,643 | 29,473,309,741 | 272 |
| 7 | 52,742,246,891 | 16,814,035,584–16,823,609,697 | 29,799,373,711 | 143 |

The six audited pairs had medians of **49,511,299,514 Vox** and
**16,818,611,291 Brave lower-bound** instructions. The conservative
ratio for those pairs was **3.1396**. The first Vox sample failed
the process-ownership audit. All 14 browser exits were zero. The
independent recheck passed all 14 unchanged reference PNGs and full
content checks, including the rejected capture. That recheck's guard
exited zero. The comparison and guard exited 1. The comparison guard
adopted 85 PIDs, reported no adoption error and sampled 878,084,096 bytes
aggregate peak RSS. The previously installed pixel tool aborted before
the browser launch. A build of the unchanged tool verified the exact
reference and a one-pixel control before the cohort ran.

A separate fresh live visit using the configured connection rendered
one guest heading and one composer. It installed 1,808 native bodies
and recorded 4,440 entries and 103,248 direct native steps at shutdown.
JavaScriptCore stayed uninitialized. The startup transport error
recurred. The live browser and guard exited zero. No prompt was submitted
during the check.

## Cookie profile snapshots and compiled branches on December 3, 2026

The cold archive trace recorded 34,370,246,663 main-thread
instructions through PNG encoding, including 11,886,623,803 exclusive
to other HTML tasks. The sampled module fetch stack included the
cross-process cookie profile lock. The instrumented browser installed
784 native bodies in seven compiler invocations and recorded zero
native entries by shutdown. The instrumented guard and browser exited
zero. The stage tracing and stack sampling had their own costs.

### Read an unchanged cookie snapshot without the profile lock

Commit `982a6964b` checks the on-disk version under the local jar
mutex. An unchanged or still-absent profile can use the current
in-memory snapshot. Profile changes trigger a refresh under the
cross-process lock, and writes still use that lock with atomic
publication. All cookie tests passed in default GC, no GC and
preallocation. The profile tests also ran in both modes with the
staged production allocator. They cover a newly created profile,
a same-size replacement, deletion, session-cookie retention and
updates made by concurrent writers.

Three alternating pairs on a release preallocation fixture each
read 25,000 cookie headers. Every read returned the same expected
header in both modes.

| Profile | Lock every read | Reuse current snapshot | Fewer instructions |
| --- | ---: | ---: | ---: |
| No persistent file | 7,057,392,663 | 342,846,686 | 95.14% |
| Existing persistent file | 7,409,089,003 | 490,755,000 | 93.38% |

The warm page comparison used the 33-unit parallel-C production
executable at `982a6964b`, SHA-256
`ca07208d6dfba9d24a15d2b42fe8f6ea01e5472607aaca0d217189e9e44dc12c`.
Each visit began with the same native and bytecode cache contents,
a read-only native lookup index, fresh profile and empty HTTP cache.
Clang and the bytecode completion helper were disabled.
`VOX_COOKIE_PROFILE_LOCK_READS=1` selected the previous lock path.
The two eligibility visits each reopened 1,057 native bodies and
recorded 141,782 and 141,784 native entries. JavaScriptCore stayed
uninitialized. All captures matched the 1× PNG SHA-256
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.

| Warm pair | Lock each read, Vox process instructions | Snapshot fast path, Vox process instructions |
| --- | ---: | ---: |
| 1 | 25,582,194,664 | 25,672,096,230 |
| 2 | 25,511,264,928 | 26,205,436,878 |
| 3 | 25,618,084,471 | 25,514,315,433 |
| 4 | 25,581,993,054 | 25,738,849,820 |

The launch-through-PNG Vox process medians were **25,582,093,859**
and **25,705,473,025**. The snapshot median was **0.48% higher**,
so the large component saving did not produce a page-level saving
in this comparison. One-minute launch loads were 20.49–28.44 on 18
logical CPUs. A pilot's harness stopped when new scratch bytecode
entries changed its cache manifest. The measured comparison restored
identical bytecode inputs between visits and verified the retained
native cache. All browser exits were zero. The final guard adopted
10 PIDs, sampled 580,911,104 bytes peak RSS and exited zero.

### Conditional branches in the bulk compiler

Commit `174e27aca` puts conditional jumps and logical negation in
LibJS's shared bulk instruction plan. A taken jump inside the table
continues there. A jump outside it returns to native dispatch, and
a failed guard hands the original PC to the VM without charging the
operation. `VOX_LIBJS_INLINE_BULK_BRANCHES=1` selects inline emission
for these operations.

A branch-only prototype on two captured ChatGPT C translation units
replaced inline branch code for 798 and 233 sites, respectively.
Three alternating Clang `-cc1` pairs per input used arm64 FastISel
and counted through object emission. The compiler and guard exited
zero.

| Captured C SHA-256 | Inline compiler median | Table prototype median | Fewer instructions |
| --- | ---: | ---: | ---: |
| `8fb28f6f6460ad6989193b677dbbbc9f80740df352ff46609ace1eab669144d3` | 3,548,146,275 | 3,292,812,599 | 7.20% |
| `60e58600ac5c30e9f0e7ef95d64fe069028a6f5595c08f52696d1de7e572c595` | 2,103,676,040 | 2,040,097,586 | 3.02% |

The focused native dispatch, primitive operation, interpreter and
cache tests passed with V `0.5.2 3c6a222` and
`-enable-globals -memory-limit 10G -cc clang` in default GC, no GC and
the staged `-prealloc -gc none -d vox_js_heap` runtime. Both inline and
table modes passed the dispatch tests. The regression checks jumps
inside and out of the plan, resuming at a nonzero PC, budget
exhaustion and uninitialized operands. The exact AST corpus retained
the existing `classes.js` mismatch, with 99 of 100 passing.

The production capture then compiled the same archive twice with the
same compiler flags. Matching the cache keys and exported symbol
order identified two complete 128-body bulk batches shared by both
runs. The measured inputs were the actual generated C files.

| Ordered cache-key SHA-256 | Inline median Clang instructions | Table median Clang instructions | Fewer instructions |
| --- | ---: | ---: | ---: |
| `34d176617e38d0d7ff671e9b274c310bb4663c49c57401361e4d747f30085db2` | 1,810,766,112 | 1,604,658,338 | 11.38% |
| `7a25ae4ed63b730b4932d8bd454852bed3190120db7e56707c63cb274124e074` | 2,442,406,610 | 2,135,105,848 | 12.58% |

A separate component diagnostic selected two sets of 128 shared bodies
whose branch emission changed. It rebuilt each set in the same order.
Clang's medians fell from 17,283,649,556 to 14,354,048,925 instructions
for the largest affected bodies and from 2,546,763,206 to 2,187,363,229
for a set closer to the middle by size. These selected sets measured
16.95% and 14.11% fewer compiler instructions. All measured compiler
and guard exits were zero.

### Matched warm native execution

Both modes used the same ordered 3,571 native body keys, matching
library boundaries across 28 cached libraries, and the same initial
bytecode files. The native index was read-only and Clang was disabled.
The endpoint was main-process launch through PNG encoding. The captures
matched the same 1× reference. Two eligibility runs verified 184,693
native entries each, about 7.30 million direct operations each, and
no JavaScriptCore initialization.

| Pair | Inline branch instructions | Table branch instructions |
| --- | ---: | ---: |
| 1 | 31,521,008,113 | 26,175,293,812 |
| 2 | 30,228,004,003 | 26,136,921,998 |
| 3 | 30,867,543,526 | 26,274,857,782 |

The inline and table medians were 30,867,543,526 and
26,175,293,812. The inline runs recorded 258–259 speculative
background parses, while the table runs recorded 96. That frontend
difference confounds attribution to native branch execution.

A follow-up used the same precompiled libraries with speculative
background parsing disabled and set the same generator environment
in both modes. The eligibility runs recorded 184,696 and 184,691
native entries with about 7.30 million direct operations each.
Every timed run reopened 2,262 bodies and recorded zero background
parses. Frontend cache hits varied from 14 to 18 and misses from 281
to 282. The capture and browser exit checks passed throughout.

| Pair | Inline branch instructions | Table branch instructions |
| --- | ---: | ---: |
| 1 | 30,593,455,545 | 30,483,225,739 |
| 2 | 30,604,388,770 | 30,372,316,854 |
| 3 | 30,307,468,973 | 30,439,895,260 |

The follow-up medians were **30,593,455,545** and
**30,439,895,260**, a **0.50%** reduction. Individual
pairs ranged from a small regression to a small gain. One-minute
launch loads ranged from 14.27 to 22.05 on 18 logical CPUs.
Both warm guards exited zero and adopted all browser PIDs.

### Cold comparison after the two changes

The published production executable at `174e27aca` used 33 parallel-C
units and had SHA-256
`0155f98971bb6d52b504c03f301f320698f0004d03bd0bdb0fa8de1a7114b3cf`.
It passed the explicit LibJS smoke. The seven alternating cold pairs
used the frozen v2 homepage, original author scripts, the unchanged
reference, private profiles, a 1024×768 viewport at 2×, and a five-second
settle with `--vox-js-engine libjs --unfocused`. One-minute launch loads
ranged from 8.67 to 16.04 on 18 logical CPUs. The endpoint remained
exclusive coalition creation through document PNG encoding, with
Brave's window and CDP delivery interval.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions | Vox installed bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 57,024,717,495 | 17,238,599,527–17,257,168,144 | 30,136,931,303 | 270 |
| 2 | 54,490,012,793, ownership rejected | 16,941,999,758–16,957,781,006 | 30,243,665,992 | 400 |
| 3 | 55,282,119,130 | 16,814,675,410–16,817,621,963 | 29,799,506,907 | 272 |
| 4 | 54,584,275,824 | 16,990,857,129–16,999,846,359 | 30,440,734,552 | 400 |
| 5 | 54,167,987,867 | 16,828,523,077–16,829,317,443 | 29,827,430,316 | 267 |
| 6 | 50,784,719,889 | 16,917,422,967–16,924,029,102 | 29,991,992,773 | 272 |
| 7 | 53,202,139,145 | 16,757,677,036–16,765,768,304 | 30,003,587,710 | 272 |

Six audited pairs had medians of **54,376,131,845.5 for Vox** and
**16,872,973,022 for Brave's lower bound**. The highest audited
Vox upper bound divided by the lowest Brave lower bound was **3.4029**.
All 14 browsers exited zero. The separate content and pixel recheck
passed all captures, including the pair rejected by the task-ownership
audit. Its guard exited zero. The comparison and guard exited 1.
The comparison guard adopted 89 PIDs and sampled 876,986,368 bytes
peak RSS. The cohort fell below the seven-pair acceptance minimum.

Separate training visits installed 3,600 bodies with inline branches
and 3,728 bodies with table branches. A fresh process using the
table cache with Clang disabled reopened 2,409 bodies, executed
259,768 native entries, and ran 8,801,888 direct native steps.
The archived visits matched the active 1× reference and exited
zero. JavaScriptCore stayed uninitialized.

A separate fresh live visit over the configured connection rendered
the guest heading and composer. It installed 2,448 native bodies and
recorded 3,916 native entries, while JavaScriptCore stayed uninitialized.
The startup transport error recurred. No prompt was submitted in this
visit. The browser and guard exited zero.

## Packed native libraries and shared bulk returns on December 3, 2026

The preceding warm profile found 602 of 713 main-thread stack samples
in a system call made by dyld while mapping LibJS's cached native
libraries. Those samples include time waiting for the call. Commit
`9b1bd7e71` lets the cache capture and packaging tools preserve the
compiler flags for each batch, including startup `-O2`, bulk `-O0`,
and the Apple arm64 FastISel flags. Older receipts and object
checkpoints retain their original `-O2` interpretation.
All 32 packaging and benchmark-receipt tests passed under the memory
guard. The focused tests check mixed flags, equivalent entry results
and rejection of altered flags in an existing checkpoint.

### Same-browser packed cache comparison

The 33-unit parallel-C production executable at `0918144a4` had
SHA-256 `7254b2834cb429ec8ce4599935c2dbeffcc8a2bad9b127c3f563c49198aa9edd`.
Cold archive training installed 3,600 native bodies. The loaded set
contained one optimized library and 28 bulk libraries. With each
batch's original optimization flags, the packer linked the selected
objects into one 16,395,560-byte image. Their separate images totaled
17,039,640 bytes. All 3,600 cache keys and entry bindings were preserved.

The separate and grouped caches each had their lookup indexes primed
before measurement. The first grouped visit verified the new image
and learned its index. Its recorded native load time was 405.19 ms.
The first separate-cache reopen loaded and learned its index in
147.10 ms. Those first opens were diagnostics and used separate loader
tracing settings. The matched warm visits used the read-only index,
fresh browser profiles and HTTP caches, identical initial bytecode
cache inputs, and `/usr/bin/false` in place of Clang. Both layouts
reported the expected compiler rejection when missing bodies reached
that disabled compiler. There were zero successful compiler
invocations and zero invalid cache entries.

In the separate eligibility reopens the loader traced 29 and one
native libraries, respectively. They executed 223,220 and 223,172
native entries, with 8,152,742 and 8,151,994 direct native steps.
JavaScriptCore stayed uninitialized. Every warm capture matched the
original active 1× PNG with SHA-256
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.

| Warm pair | Separate-library Vox process instructions | Grouped-library Vox process instructions | Separate native lookup and loading | Grouped native lookup and loading |
| --- | ---: | ---: | ---: | ---: |
| 1 | 26,118,205,957 | 25,842,370,381 | 12.293 ms | 1.790 ms |
| 2 | 25,979,428,632 | 25,808,752,011 | 12.669 ms | 1.988 ms |
| 3 | 26,134,343,551 | 25,856,686,330 | 11.922 ms | 1.957 ms |
| 4 | 26,119,846,543 | 25,879,038,940 | 12.684 ms | 2.035 ms |
| 5 | 25,921,968,756 | 25,970,342,786 | 12.876 ms | 2.158 ms |

Grouped native lookup and loading took a median **1.99 ms**, down
from **12.67 ms**. From launch through PNG encoding, the Vox process
median fell from **26,118,205,957** to **25,856,686,330** instructions,
a **1.00%** reduction. These are warm Vox process results. The grouped
cache was built offline. One-minute launch loads ranged from 14.22 to
24.65 on 18 logical CPUs. All observed browser exits were zero. The
two initial observer exits were 1 because the harness rejected the
deliberate compiler rejection and then required absent execution
diagnostics in a timed run. The corrected observer resumed with the
successful first timed capture and exited zero under the memory guard.
Its guard adopted nine new PIDs and sampled 586,465,280 bytes peak RSS.

### Shared return emission

Commit `f6f608fe2` emits one C helper for returns in bulk LibJS
compilation. The helper preserves the returned value, clears the
exception register and accounts for the instruction once. An empty
operand or exhausted budget goes through the existing VM callback.

Using Clang's arm64 FastISel flags, three alternating compiler pairs on
each of two archived ChatGPT translation units measured from `-cc1`
entry through object emission. The prototype changed only the emitted
return sequence. The guard and all compiler processes exited zero.

| Captured C SHA-256 | Shared return sites | Previous median compiler instructions | Shared-helper median | Fewer instructions |
| --- | ---: | ---: | ---: | ---: |
| `96462ec66eeeffa26198558e2ec30a2960bbc0af7f56f16dba2dfe02af7ed39e` | 256 | 3,623,364,832 | 3,528,180,660 | 2.63% |
| `5c88ec32f617cff0df234d9b26df5adee5c3c74dfbc3a504f5007415d6042095` | 267 | 2,129,662,760 | 2,027,505,338 | 4.80% |

In a separate execution fixture, three alternating pairs ran one
million calls each through the same compiled return body. Every
process produced checksum `3999998000000` and verified return
registers, budget and direct-step counts. With an active budget the
median fell from 127,037,566 to 126,006,887 instructions. With an
unlimited budget it rose from 117,006,887 to 119,006,887. These are
isolated execution results.

The focused native dispatch, interpreter and cache tests exited zero
with V `0.5.2 3c6a222` and `-enable-globals -memory-limit 10G -cc clang`
in default GC, `-gc none`, and staged `-prealloc -gc none -d vox_js_heap`
with 4 MiB collection triggers. The dispatch test also passed standard
`-prealloc -gc none`. The exact AST comparison exited 1 with 99 of
100 passing and the existing `classes.js` mismatch.

### Cold comparison with shared returns

The production receipt verified `f6f608fe2` and its unchanged build
inputs across the build. Compilation started at `9b1bd7e71` with the
return change already present in the working checkout. The published
33-unit parallel-C executable had SHA-256
`7fbaa5885a000a41ad967e99ea1cbdab15fe9fd3a1beedf40b6ab6db8d8edb2c`
and passed the explicit LibJS smoke.

The official driver used the original v2 archive, 1024×768 viewport at
2×, 5-second settle, cold private profiles and caches, and seven
alternating pairs with `--vox-js-engine libjs --unfocused`. It pinned
1,409 inputs. One-minute launch loads were 6.46–12.01 on 18 logical
CPUs. Counts cover the exclusive coalition from launch through document
PNG encoding, with Brave's setup and CDP delivery interval as before.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions | Vox installed bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 60,315,260,491 | 17,215,816,614–17,254,862,303 | 31,553,820,689 | 528 |
| 2 | 52,568,231,499 | 16,766,541,386–16,780,073,124 | 29,931,647,049 | 272 |
| 3 | 50,904,575,326 | 16,816,494,411–16,823,077,546 | 29,802,721,725 | 400 |
| 4 | 51,526,202,464 | 16,679,124,523–16,712,749,228 | 29,560,666,778 | 272 |
| 5 | 53,496,408,835 | 16,742,487,057–16,742,487,057 | 29,821,086,684 | 272 |
| 6 | 52,238,970,133, ownership rejected | 16,946,663,333–16,972,321,556 | 30,439,179,954 | 400 |
| 7 | 53,880,659,365 | 17,177,590,590–17,188,211,601 | 30,677,387,038 | 400 |

The six audited pairs had medians of **53,032,320,167 for Vox** and
**16,791,517,898.5 for Brave's lower bound**. The highest audited Vox
upper bound divided by the lowest paired Brave lower bound was **3.6162**.
The rejected pair leaves the cohort below the acceptance minimum. All
14 browser kernel exits were zero. A separate guarded recheck confirmed
full document content and exact pixel equality for every pair, including
the ownership-rejected capture. The comparison observer and guard exited
1. The guard adopted 90 PIDs and sampled 876,363,776 bytes peak RSS.
The independent content and pixel guard exited zero.

A separate training visit installed 4,240 bodies in 34 compiler
invocations. A fresh process using the cache with Clang disabled
reopened 2,666 bodies, executed 286,610 native entries and recorded
9,967,108 direct native steps. JavaScriptCore stayed uninitialized.
Both sessions matched the active 1× reference and exited zero under
the memory guard.

The separate live guest visit rendered the composer, installed 2,832
native bodies and executed 240 native entries. The site still logged the
startup transport error. The browser and guard exited zero, and prompt
delivery remains unverified.

## LibJS link serialization and first-match selectors on December 3, 2026

The warm archive stack profile on executable
`603305b40f297e8b40f7aed6c5c87e13b7e98e51154794fca47c7705e42f44e4`
recorded 553 main-thread samples. The microtask checkpoint accounted for
242, including 236 in a LibJS Promise job. The document URL parser was on the
`href` getter's stack in 93 samples. A separate trace in
the same visit counted 32.512 billion main-thread instructions through
PNG encoding, including 12.835 billion exclusive to other HTML tasks.
This was an instrumented visit and used an inherited coalition. Only
sampled stack counts and the main-thread counter are used here.

Commit `dd31707f6` serializes links in the URL parser's scratch scope and
retains the resulting string. Blob finish callbacks still receive an owned
record when they run. The getter looks up the attribute once. In the
same-binary preallocation fixture, 40,000 resolutions of eight inputs
produced the same checksum `2744875000` in every process. Three alternating
pairs had medians of **654,573,952** instructions for parsing and keeping
the record and **586,851,566** for serializing inside the parser, a
**10.35%** decrease in that fixture.

The URL workspace suite exited zero with V `0.5.2 3c6a222` using
`-enable-globals -memory-limit 10G -cc clang` in default GC, `-gc none`,
`-prealloc -gc none`, and the staged allocator with `-d vox_js_heap`.
The poison run for the URL parser and workspace reuse exited zero. The
standalone LibJS DOM test reached the 3 GiB guard in both GC modes and
exited 137. Both production link fixture runs exited zero, with the
LibJS audit and a script-set readiness marker confirming absent and
empty attributes, fallback, URL encoding, base changes, and Blob URLs.
The exact AST comparison exited 1 with 99 of 100 passing and the existing
`classes.js` mismatch.

### Link serialization on the archived page

The 33-unit parallel-C executable
`56865dab305da68fd5d92f43577a00c0fc5c79cb44e78a3db98d87049dd7d29d`
was built from a dirty checkout. The receipt's recorded HEAD preceded
the link commit. The binary contained the link-control flag introduced
by that commit and passed both branches of the production fixture.
A fresh training visit installed 3,344 native bodies in 27 compiler
invocations. In the two separate eligibility visits, each mode reopened
2,135 bodies, used zero compiler invocations and executed 212,635
native entries. The record and direct modes ran 6,664,364 and 6,664,392
direct native steps. JavaScriptCore stayed uninitialized.

Each timed visit used a fresh profile and HTTP cache and an identical
copy of the primed native cache, with a read-only lookup index and both
Clang and bytecode completion disabled. The only per-pair switch was
`VOX_DOM_SERIALIZE_VIA_URL_RECORD`. The three pairs retained the exact
active 1× PNG, SHA-256
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.
One-minute launch loads ranged from 17.96 to 29.88 on 18 logical CPUs.

| Warm pair | Keep parsed URL record | Serialize in parser |
| --- | ---: | ---: |
| 1 | 26,250,938,020 | 26,304,294,036 |
| 2 | 27,317,642,142 | 26,780,281,673 |
| 3 | 26,551,531,248 | 26,622,079,249 |

The median Vox process count from launch through PNG was **0.27% higher**
with the new path. The pairs varied in both directions. The browser
cohort establishes no page-level savings for this change. The warm
guard adopted 10 PIDs and exited zero, with a sampled peak of
784,236,544 bytes.

### Cold comparison after link serialization

The driver ran seven alternating pairs with
`--vox-js-engine libjs --unfocused --repeat 7 --settle-seconds 5`
and the original v2 archive and pixel reference. The launch-through-PNG
endpoint covers the exclusive browser coalition. Brave's interval
includes window setup and CDP delivery. Both used empty private profiles
and caches with the original author scripts, a 1024×768 viewport, 2×
backing scale, and existing OS filesystem and shader caches.
The archive manifest SHA-256 was
`7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`.
The Brave 1.100.59 framework SHA-256 was
`eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
The observer pinned 1,409 inputs. One-minute launch loads ranged
from 11.90 to 28.65 on 18 logical CPUs.

| Pair | Vox coalition instructions | Brave coalition interval | Vox installed bodies at capture |
| --- | ---: | ---: | ---: |
| 1 | 55,658,090,283 | 16,856,893,714–16,863,719,593 | 269 |
| 2 | 56,509,401,184 | 16,792,900,756–16,802,964,150 | 271 |
| 3 | 59,679,044,898 | 16,852,645,082–16,888,638,611 | 400 |
| 4 | 57,446,911,467 | 16,764,351,427–16,793,125,271 | 528 |
| 5 | 56,270,614,484 | 16,839,420,219–16,845,690,947 | 528 |
| 6 | 56,205,420,878 | 16,795,654,480–16,826,931,553 | 528 |
| 7 | 52,518,626,054 | 17,051,200,335–17,053,551,287 | 272 |

All 14 browsers exited zero and passed content and exact pixel checks.
All pairs passed the measurement checks. Median counts were
**56,270,614,484 for Vox** and **16,839,420,219 for Brave's lower
bound**. The highest Vox upper bound divided by the lowest Brave
lower bound was **3.5599**. The observer and guard exited 1 because
Vox missed the speed target. The guard adopted 103 PIDs and sampled
885,522,432 bytes peak RSS.

A separate live visit through the configured connection rendered the
guest homepage and composer. The audit verified LibJS and a disabled
JavaScriptCore context. The page still logged the startup transport
error, and prompt delivery remains unverified during this visit.
The live browser and guard exited zero.

### First-match selector queries

Commit `5381d70ec` reuses the existing subject buckets for direct
first-match queries through the LibJS DOM binding. The optimized
standards-mode path opens one scratch scope for the whole walk.
It still evaluates candidates in tree order and queries live DOM state.
The sample showed the LibJS binding reaching the previous general walk.
`VOX_RETAIN_UNBUCKETED_FIRST_QUERY=1` selects the previous direct walk
without changing the shared DOM query hook.

A preallocation comparison made 1,500 first-match queries per process
against the same 256-element tree, with three alternating control and
candidate pairs. Every call returned the intended last element. The
medians below describe the isolated fixture.

| Query | Previous walk | Subject buckets | Fewer instructions |
| --- | ---: | ---: | ---: |
| One selector with a child combinator and ID | 697,644,495 | 37,031,096 | 94.69% |
| Five grouped selectors | 1,080,780,477 | 312,877,553 | 71.05% |

The focused CSS suite passed in default GC, `-gc none`, and preallocation
using V `0.5.2 3c6a222` with `-enable-globals -memory-limit 10G -cc clang`.
The staged `-d vox_js_heap` check passed both switch settings, including
a run that poisoned the general-query scratch arenas. The repository
test compares first matches with the previous walker for selectors with
combinators, namespaces, and pseudo-classes in standards and quirks mode.
The production browser passed the LibJS smoke and both versions of the
selector fixture, including attribute mutation and element-scoped first
matches.

The published 33-unit parallel-C executable at `5381d70ec` had SHA-256
`2fea9a6dddfcf8a2080bcc82e9346568005aaa5a71793a7592c7fc99b8a9c49d`.
The full page test used the same archived inputs, original scripts, cold
profiles, capture endpoints and references as the preceding cohort.
One-minute launch loads ranged from 13.50 to 48.46. All seven pairs
passed content, exact pixel and ownership checks. All browsers exited
zero.

| Pair | Vox coalition instructions | Brave coalition interval | Vox process instructions | Vox installed bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 53,075,199,016 | 17,345,835,274–17,369,440,096 | 31,228,304,056 | 272 |
| 2 | 52,392,601,950 | 16,988,394,211–16,988,394,211 | 30,993,153,679 | 144 |
| 3 | 54,735,503,984 | 17,348,146,526–17,350,855,796 | 30,745,029,778 | 400 |
| 4 | 52,546,001,085 | 16,660,083,733–16,668,706,829 | 29,978,453,939 | 272 |
| 5 | 56,280,178,626 | 16,921,222,325–16,932,272,253 | 31,157,154,512 | 268 |
| 6 | 53,444,753,962 | 16,908,662,662–16,920,113,592 | 30,027,553,335 | 272 |
| 7 | 56,292,901,745 | 16,811,363,491–16,827,831,976 | 30,757,453,867 | 400 |

The launch-to-PNG coalition medians were **53,444,753,962 for Vox**
and **16,921,222,325 for Brave's lower bound**. The highest Vox upper
bound divided by the lowest Brave lower bound was **3.3789**. Vox's
coalition median is lower than the preceding cohort's, and compiler
installations and host loads varied between the cohorts. The matched
same-binary warm trials below isolate the selector change. The observer
and guard exited 1 because Vox missed the speed target. The guard adopted
99 PIDs and sampled 878,395,392 bytes peak RSS.

The warm selector comparison used the same executable, fresh profiles
and private copies of one native cache. The training visit installed
2,960 bodies in 24 invocations. With Clang and bytecode completion
disabled and the lookup index read-only, the two eligibility visits
reused 1,882 and 1,881 bodies and executed 185,584 and 185,540 native
entries in the previous and bucketed modes. They recorded 5,889,353
and 5,888,621 direct steps. JavaScriptCore stayed uninitialized.
The six timed visits omitted execution diagnostics and matched the 1×
PNG above. One-minute launch loads ranged from 15.84 to 22.73.

| Warm pair | Previous first-match walk | Subject buckets |
| --- | ---: | ---: |
| 1 | 26,727,455,552 | 26,294,545,899 |
| 2 | 27,084,170,978 | 27,024,266,522 |
| 3 | 26,719,218,677 | 25,717,162,136 |

The median Vox process count from launch through PNG encoding fell by
**1.62%** in the matched warm trials. All three pairs favored the
candidate. The guard adopted 10 browser PIDs, sampled 771,588,096
bytes peak RSS, and exited zero along with every browser.

A separate live check on this executable rendered the guest composer.
It installed 1,808 bodies and recorded 520 native entries. The same
startup transport error appeared and prompt delivery remained
unverified. The live browser and guard exited zero.

A separate stage trace on the same build kept the 1× reference and
executed 185,542 native entries. It measured 32,391,156,843 main-thread
instructions through PNG encoding, including 12,595,259,865 exclusive to
other HTML tasks. In the early wall-time stack sample, 602 of 713
main-thread samples ended in `fcntl` under dyld's mapping of cached
LibJS libraries. Those samples include time spent waiting for the
system call. The profile and guard both exited zero.

## Pointer-free heap buffers and branch truth tests on December 3, 2026

An archived cold capture spent 104 of 254 main-thread stack samples in
one idle heap collection. Of those, 97 were in the collector's mark loop.
The sample measures time on the stack. Commit `2c6ee2d66` preserves
V's pointer-free allocation contract for UTF-8, UTF-16 and other buffers
allocated with `malloc_noscan` in the production heap. It keeps zero fill,
interior pointers, and retired document scope ownership. `VOX_JS_HEAP_SCAN_NOSCAN=1`
selects the previous scanning behavior for a matched diagnostic.

The staged runtime passed the allocation-kind check in both modes.
The test checks ordinary and collected document scopes, known
pointer-free bytes and string storage, a regularly scanned pointer
allocation, and contents kept across collection. The heap, value and
string checks used V `0.5.2 3c6a222` with
`-enable-globals -memory-limit 10G -cc clang`. The ordinary string,
UTF-16 and trigger tests exited zero in default GC, `-gc none` and
`-prealloc -gc none`. The staged `-d vox_js_heap` string, UTF-16,
collection and native-cache lookup checks also exited zero with 4 MiB
task and allocation triggers. The AST corpus exited 1 with 99 of 100
passing and the existing `classes.js` mismatch.

### Matched native-cache revisits

The 33-unit parallel-C production executable had SHA-256
`f85f95f10352feab9f282ff66fd13e623b21755f02526a26312a05cb50fcec3b`.
The receipt verified `2c6ee2d66`, and the explicit LibJS smoke exited
zero. A cold training process installed 2,960 compiled bodies in 24
invocations. A fresh process reopened 1,979 bodies and executed 208,101
native entries, priming the cache index. All three unprofiled pairs
used copies of this seed, read-only index mode, no bytecode completion
helper and `/usr/bin/false` for Clang. The only change between the
paired browser processes was the allocation mode. Every document
passed active-mode inspection and matched the 1× PNG SHA-256
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.

| Warm pair | Scanning pointer-free buffers | Pointer-free buffers excluded from marking |
| --- | ---: | ---: |
| 1 | 27,129,981,620 | 26,893,101,409 |
| 2 | 27,132,051,834 | 26,910,315,493 |
| 3 | 28,352,484,952 | 27,956,869,626 |

Median Vox process instructions from launch through PNG encoding fell
by **0.82%**. In two separate instrumented eligibility visits the scanning
and pointer-free modes executed 208,105 and 208,104 native entries and
7,962,548 and 7,962,551 direct steps, respectively. JavaScriptCore stayed
uninitialized. The cold, prime, eligibility and timed browsers exited
zero. The guard adopted ten browser PIDs, sampled 785,711,104 bytes
of peak RSS, and exited zero. The preliminary active diagnostic used
the unfocused comparison's button reference, which includes two
cookie-banner buttons suppressed in the active diagnostic. Its browser
exited zero and its PNG matched the active reference. The reference
check and guard exited 1. The unfocused comparison below retains its
original buttons and reference.

### Cold comparison with Brave

The archive manifest SHA-256 was
`7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`.
The driver used `--vox-js-engine libjs --unfocused --repeat 7
--settle-seconds 5` with the original author scripts, cold private
profiles and caches, a 1024×768 CSS viewport at 2×, and the unchanged
pixel reference. The cohort pinned 1,409 inputs, including Brave
158.1.100.59. OS filesystem and shader caches remained warm.
Scope was exclusive resource-coalition creation through native PNG
encoding in Vox and through the CDP screenshot delivery bracket in
Brave. The cohort ran from 08:26 to 08:28 MSK on 18 logical CPUs.
One-minute launch loads ranged from 8.16 to 26.54.

| Pair | Vox coalition instructions | Brave coalition interval | Vox process instructions | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 56,605,537,307 | 16,853,866,212–16,866,332,653 | 30,887,315,209 | 400 |
| 2 | 57,996,243,650 | 16,842,586,307–16,858,341,338 | 31,785,029,772 | 400 |
| 3 | 56,187,466,773 | 16,990,443,381–16,994,416,078 | 32,365,588,183 | 400 |
| 4 | 55,674,640,221 | 16,896,374,501–16,904,026,648 | 30,502,775,652 | 272 |
| 5 | 53,170,388,965 | 17,103,169,372–17,118,268,111 | 30,718,722,805 | 400 |
| 6 | 51,550,597,252 | 16,882,771,769–16,898,017,736 | 30,322,012,713 | 144 |
| 7 | 56,639,401,701 | 17,134,124,018–17,134,352,480 | 31,756,390,021 | 272 |

All 14 browsers exited zero and passed ownership, content and exact
pixel checks. The guard adopted 90 PIDs and sampled 867,385,344 bytes
peak RSS. The benchmark and guard exited 1 on the instruction target.
Vox's median was **56,187,466,773**. Brave's lower-bound median was
**16,896,374,501**, and the conservative ratio was **3.4434**. This
cohort includes the separate large-script preload change and varying
amounts of compiler work at capture. The same-binary warm pairs above
isolate the allocator setting.

The live check on this executable used a fresh profile and the saved
proxy settings. The document completed and exposed the fallback editor.
ChatGPT reported `initial transport_error`. The interactive composer
never took focus, so the native driver sent no input. The browser used
LibJS without JavaScriptCore, ran 235 native entries and exited zero.
The live-check guard exited 1 on its functional assertion.

### Encoded truth tests

Commit `b73dc49f7` uses one value conversion for interpreted branches
and negation. The emitted native primitive helper uses the encoded
double's magnitude to check zero and NaN. Reserved empty operands
still reach the interpreter's exception path.

A guarded standalone `-prod -prealloc -gc none` diagnostic compared
the previous tag-based conversion with the new method in the same
executable. Every run performed 5.1 million conversions over numbers
and cells with the same result. The seven control counts ranged from
218,212,633 to 218,457,906 instructions. The candidate range was
121,331,337 to 121,423,963. The medians were **218,261,043** and
**121,372,295**, a **44.39%** reduction for this conversion fixture.
This measurement covers the conversion and its loop.

The interpreter, value and generated primitive tests passed with V
`0.5.2 3c6a222`, `-enable-globals -memory-limit 10G -cc clang`,
in default GC, `-gc none`, `-prealloc -gc none`, and the staged
`-d vox_js_heap` runtime with 4 MiB task and allocation triggers.
The generated-code cases check BigInt, NaN, infinities, subnormals
and both signs of zero. The exact AST corpus retained 99 of 100
and exited 1 on `classes.js`. A fresh standalone native-cache
fixture verified branches, negation, a Promise callback, and an
exception. The initial interpreted execution returned 3,333, then
the same VM ran four compiled entries. A new process with Clang
disabled reopened five compiled bodies and exercised 18,005 native
entries and 130,032 direct steps. Both processes and the guard exited
zero.

The later parallel-C production bundle verified `35904e523`, which
includes the value and generated-helper changes. Its executable
SHA-256 was `6e758cc4488f69b340f34ef140ff316fadebbd9fecc73af5d78f4f2fe128255a`.
The LibJS smoke exited zero. An archived cold capture compiled 656
bodies in six invocations. A fresh process with Clang disabled
reopened 445 bodies and executed 87,730 native entries and 1,247,177
direct steps. Both browsers and guards exited zero, both PNGs
matched the 1× diagnostic reference, and JavaScriptCore stayed
uninitialized.

The same seven-pair comparison protocol at 2× retained these
launch-to-PNG observations. Five Vox endpoint task sets could not
be verified. The other two pairs were rejected because the
observer could not verify Brave's private helper ownership.
No pair qualifies for statistics. Raw Vox checkpoints and the
first Brave observation are retained. One-minute launch loads
ranged from 56.80 to 76.81 on 18 logical CPUs.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions |
| --- | ---: | ---: | ---: |
| 1 | 56,801,758,485, ownership rejected | 43,185,373,801–43,193,591,914 | 32,115,404,819 |
| 2 | 53,138,387,659, ownership rejected | 16,443,717,638–16,458,071,156 | 30,710,384,121 |
| 3 | 51,888,904,158, ownership rejected | 16,256,729,971–16,273,389,383 | 30,859,636,444 |
| 4 | 53,936,519,642, ownership rejected | 16,097,300,393–16,105,580,425 | 30,976,021,223 |
| 5 | 55,331,258,092 | Ownership rejected | 31,845,139,415 |
| 6 | 54,618,286,458 | Ownership rejected | 30,811,556,131 |
| 7 | 54,523,289,346, ownership rejected | 16,293,703,066–16,300,178,603 | 31,949,521,364 |

All 14 browser kernel exits were zero. The comparison and guard
exited 1. The guard adopted 67 PIDs and sampled 1,003,700,224 bytes
of aggregate peak RSS.

An independent rerun of the content audit and pixel diff matched
all 14 outputs, including the rejected counter observations. On
the same production executable, fresh live guest visits with LibJS
and JavaScriptCore displayed the fallback editor and reported
`initial transport_error`. Neither reached the interactive composer
and the driver sent no prompt. The LibJS process ran 1,040 native
entries with JavaScriptCore uninitialized. Both browsers exited
zero. The LibJS functional check exited 1 because the composer was
unavailable. Its guard exited 125 after detecting remaining children.
The JavaScriptCore control and guard exited zero.

A separate instrumented warm replay on that executable reused 447
bodies, ran 87,728 native entries and 1,247,396 direct steps, and
matched the 1× PNG. The main thread used 31,168,089,658 instructions
through PNG encoding, including 13,045,440,635 exclusive instructions
across 1,042 `html_other_task` scopes. The scopes include JavaScript
and host callbacks. The browser and guard exited zero. The separate
wall-stack sampler timed out while resolving symbols.

### Native lookup key encoding

The persisted native lookup key now writes its text prefix, fixed
frame fields and operand words into one buffer. The fixed-width
words use the existing little-endian writer. The regression compares
an exact digest with and without that writer's accelerated mode.
The sample includes an inline filename suffix, tagged operands and
an argument range starting after the first operand.

A same-executable `-prod -prealloc -gc none` fixture performed 96
key encodings over 4,096 instructions per timed run. The original
encoder and the replacement returned identical digests for all
prefixes. Every timed run produced checksum `5504839169502961175`.
The seven reference runs had a median of **261,151,570** instructions
(range 260,730,297–261,572,697). The seven replacement runs had a median
of **68,174,425** (range 67,795,796–68,406,436). This is **73.89%** less
work in the key-encoding fixture. The first pilot left the digests
unobserved within the timed loop and measured scratch overhead.
The reported repeat consumes each digest. Both guards exited zero.

Commit `f1e940758` passed the index and encoding checks with
V `0.5.2 3c6a222`, `-enable-globals -memory-limit 10G -cc clang`,
in default GC, `-gc none`, `-prealloc -gc none`, and the staged
`-d vox_js_heap` mode with 4 MiB task and allocation triggers.
The final test guard exited zero. The exact AST corpus again
passed 99 of 100 and exited 1 on the existing `classes.js` difference.

After the host restarted during the prior managed build, the renewed
33-unit parallel-C build published at `f1e940758`. Executable
SHA-256 was `603305b40f297e8b40f7aed6c5c87e13b7e98e51154794fca47c7705e42f44e4`.
The explicit LibJS smoke exited zero. Two fresh archive visits
used an existing native cache and disabled Clang. The first process
learned 445 index records. The second loaded and matched all 445
records, with no drops. Both processes executed 87,730 native
entries and 1,247,177 direct steps with JavaScriptCore uninitialized.
Both matched the 1× diagnostic PNG and exited zero under the
memory guard.

The fresh-build comparison used the same cold-profile launch-to-PNG
protocol, seven alternating pairs and 1,409 pinned inputs. One-minute
launch loads ranged from 11.43 to 25.47 on 18 logical CPUs.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox process instructions | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 52,062,610,732 | 16,880,778,026–16,890,319,631 | 30,918,868,566 | 272 |
| 2 | 56,505,098,519 | 16,954,734,327–16,958,046,470 | 30,911,092,491 | 400 |
| 3 | 51,038,402,384, ownership rejected | 16,806,932,928–16,851,786,968 | 30,339,180,079 | 272 |
| 4 | 56,239,940,890 | 16,945,059,596–16,955,791,591 | 31,428,894,360 | 528 |
| 5 | 54,015,883,381 | 17,242,052,657–17,251,099,030 | 30,619,586,141 | 272 |
| 6 | 57,811,027,832 | 16,891,957,937–16,935,627,787 | 30,552,634,470 | 269 |
| 7 | 56,392,450,430, ownership rejected | 16,892,021,783–16,905,350,191 | 30,838,610,218 | 400 |

The five audited pairs had medians of **56,239,940,890** for Vox
and **16,945,059,596** for Brave's lower bound. The conservative
ratio across those five was **3.4247**. Two Vox endpoints failed
the ownership check. The observer and guard exited 1. The guard
adopted 89 PIDs and sampled 879,476,736 bytes peak RSS. These cold
observations leave the performance goal open, and the complete
seven-pair result above remains the latest fully audited cohort.

All 14 browser kernel exits were zero. The separate recheck passed
content and exact RGBA pixel comparisons for every capture, including
the two rejected endpoint observations. Its guard exited zero.

## Native operation runs and cache-batch installation on December 3, 2026

The previous production executable,
`aa08f55c2d03f0e9b17154174540bb03327dad832d9a877523f65c20b1b3ffa7`,
compiled 2,960 bodies in 24 invocations in a guarded cold ChatGPT replay.
The compiler wrapper saved the C inputs and used the production arm64
FastISel flags. The browser completed the archive replay and recorded
zero native entries on that cold visit. Browser and guard exited zero.

A prototype routed the existing helper and move cases through the default
dispatch arm. It removed 6,117 and 3,560 switch cases from the two sampled
128-body files. Apple Clang 2100.4.1.1 used 1.35% and 1.03% fewer
instructions. Moving that decision ahead of the switch saved less than
0.35%. Both approaches increased object size. The experiment used
`clang -cc1 -O0 -mllvm -global-isel=0 -mllvm -fast-isel=1` through object
emission. The comparison counts exclude the driver and linker.

The shared operation prototype lowers binding and callee reads, argument
loads, and numeric additions into operand tables for a shared compiled C
loop. The broad form groups bodies with at least two eligible operations.
The narrow form groups bodies with at least eight, with an additional
density check for both. Guards keep the original bytecode PC for the
VM on failure, and each successful operation charges the shared budget.
The optimized startup tier uses its regular emission.

| 128-body input | Variant | Retired Clang instructions, two runs | Object bytes |
| --- | --- | ---: | ---: |
| 1,348,243 bytes | Broad control | 3,396,500,705 and 3,384,437,624 | 960,352 |
| 1,348,243 bytes | Broad operation runs | 2,896,125,850 and 2,894,407,063 | 909,344 |
| 857,554 bytes | Broad control | 2,263,098,883 and 2,273,591,544 | 614,304 |
| 857,554 bytes | Broad operation runs | 2,004,440,360 and 2,009,556,490 | 603,744 |
| 1,348,243 bytes | Narrow control | 3,391,894,434 and 3,381,236,415 | 960,352 |
| 1,348,243 bytes | Narrow operation runs | 2,922,983,873 and 2,921,991,854 | 912,496 |
| 857,554 bytes | Narrow control | 2,269,597,564 and 2,267,929,003 | 614,304 |
| 857,554 bytes | Narrow operation runs | 2,049,260,055 and 2,057,293,479 | 608,144 |

The large input SHA-256 was
`a2da89ff2ae1fe099c5c61ec07ce8dfcf13d5af97ae43daaca917be701c606e4`.
The other input SHA-256 was
`9c85e05a84db5e65162fc475c7b9d72b9c0f609cdcd893e286b12e2a2531eb78`.
All compiler and memory guard exits were zero. The narrow version
saved **13.70%** and **9.50%** at the median and grouped 1,679 and 819
lowered operations in these inputs.

Each warm experiment replaced 23 libraries with identical export sets
of 2,944 compiled entries. A fresh browser process received a private
copy of the same cache seed. Clang and bytecode-cache completion were
disabled. Every viewport audit and pixel comparison passed, and all
16 browser and both guard exits were zero. The guard adopted every
browser PID. Separate narrow eligibility runs reopened 1,887 and 1,889
bodies and executed 190,626 and 190,671 native entries. The uninstrumented
narrow runs all reopened 1,887 bodies.

| Experiment and pair | Control browser-process instructions | Operation-runs instructions |
| --- | ---: | ---: |
| Broad 1 | 28,910,243,460 | 29,103,944,216 |
| Broad 2 | 28,095,066,178 | 29,266,328,948 |
| Broad 3 | 27,940,101,661 | 27,925,905,221 |
| Narrow 1 | 28,018,549,676 | 28,320,861,899 |
| Narrow 2 | 28,024,357,026 | 27,840,878,505 |
| Narrow 3 | 27,872,400,129 | 27,975,531,586 |

Counts cover the Vox process from launch through PNG encoding. The broad
median was 3.59% higher. The narrow median was 0.15% lower, with
overlapping ranges. Commit `906e53051` applies the narrow lowering.

Commit `dbcf1c629` attaches each compiled entry to the executables
waiting on that batch's key. Aliases share the machine code and keep
each executable's live constants. Batch installation refreshes an
existing cache slot only when it names that exact executable. The
regressions cover same-key aliases returning different values and cache
slot collisions.

The focused files passed with V `0.5.2 3c6a222`,
`-enable-globals -memory-limit 10G -cc clang` in default GC,
`-gc none` and `-prealloc -gc none`. The staging compiler passed
the native-run, binding and generated-code regressions with
`-d vox_js_heap` and 4 MiB task and allocation triggers. The exact
upstream AST corpus exited 1 with 99 of 100 passing and the existing
`classes.js` mismatch.

### Browser comparison

The shared 33-unit parallel-C production executable had SHA-256
`d818534432ae90685b8dde4563915da94fdc086eabdc462c27d4219fc73a45c0`.
The build receipt verified `dbcf1c629`. The embedded versions of
`native_bulk_steps.v`, `native_binding_read.v`, `native_code_cache.v`
and `native_tier.v` matched the committed sources byte for byte. The
fresh explicit LibJS smoke check and guard exited zero.

The comparison used the original ChatGPT archive at manifest SHA-256
`7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`,
fresh private profiles and caches, and an unfocused 1024×768 CSS
document at 2× with a five-second settle. The scope was exclusive
coalition creation through native PNG encoding in Vox and through
the CDP screenshot delivery bracket in Brave. The managed worker
compiled a later bundle during part of this cohort. The recorded
launch load range was 66.36–90.98 on the 18-logical-CPU host.

| Pair | Vox coalition instructions | Brave coalition interval | Vox main-process instructions | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 54,242,201,916 | 16,944,887,463–16,955,293,609 | 30,356,921,041 | 272 |
| 2 | 54,893,792,949 | 16,826,034,986–16,842,160,908 | 30,104,285,488 | 266 |
| 3 | 54,893,664,097 | 16,889,989,336–16,902,908,633 | 31,450,438,136 | 400 |
| 4 | 55,099,127,868, ownership rejected | 16,873,913,365–16,883,090,115 | 30,261,554,417 | 272 |
| 5 | 55,475,720,755 | 16,696,272,092–16,705,121,848 | 30,258,920,742 | 272 |
| 6 | 55,098,764,932 | 16,764,724,966–16,775,031,162 | 31,260,085,624 | 270 |
| 7 | 55,721,224,231 | 17,017,442,436–17,025,077,035 | 29,944,530,906 | 133 |

All browser kernel exits were zero, and an independent recheck matched
the sealed content and exact pixel references for all 14 captures.
The fourth Vox observation had a PNG instruction checkpoint whose
task set could not be verified. The driver and guard exited 1. The
guard adopted 82 PIDs and sampled 903,217,152 bytes peak RSS from
08:08 to 08:11 MSK.

Across the six audited pairs, Vox used a median **54,996,278,940.5**
instructions and Brave's lower-bound median was **16,858,012,161**.
The highest audited Vox result divided by the lowest matched Brave
lower bound was **3.3373**. The archived homepage still uses more CPU
instructions in Vox.

### Compiled-cache replay and live chat

In a separate guarded replay on the pinned production executable,
LibJS installed 1,168 bodies in ten compiler invocations. The cold
process executed three native entries by capture. A fresh process with
Clang disabled reopened 820 bodies and executed 130,924 native entries,
2,847,009 direct steps and 768,037 helper steps. Both runs executed
LibJS with JavaScriptCore uninitialized. Their 1× document PNGs matched
the retained SHA-256
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.
The browser and guard exits were zero.

A fresh live guest profile on the same build submitted “reply with
exactly hello” using native input and displayed both conversation rows.
The reply “hello” had a 732×26 CSS-pixel rectangle. The browser executed
315,866 native LibJS entries and 4,440,041 direct steps. JavaScriptCore
stayed uninitialized. The native screenshot SHA-256 was
`1b3133afdf7b5f6deec0dc51f7b2830f1bca5737bd2cc84ff610c228aa186498`.
The browser and its memory guard exited zero.

## Bytecode validation and cache headers on December 3, 2026

The [preceding compiled replay](#shared-native-register-moves-on-december-3-2026)
sampled reads of bytecode cache prefixes and executable payloads. Commit
`982c1648c` reuses the opcode facts table to validate operand reads,
destination writes, and the opcode-specific checks for arguments, function
indices, identifiers and jump targets. It checks the opcode range before
indexing the table.

A standalone fixture validated a 4,091-instruction stream 2,500 times per
process. Its stream contains register moves, calls, property and binding
access, arithmetic and branches. The body is above the validation snapshot
limit, so each iteration performs a full check. Both builds used V
`0.5.2 3c6a222`, `-enable-globals -memory-limit 10G -cc clang -prod -gc none`.
Four alternating pairs returned 4,091 in all eight launches. Task
instructions were read after kernel exit and before reaping. Compiler and
measurement guard exits were zero.

| Pair | Control instructions | Opcode-facts instructions |
| --- | ---: | ---: |
| 1 | 1,724,246,378 | 1,488,596,643 |
| 2 | 1,717,740,415 | 1,479,767,779 |
| 3 | 1,716,158,903 | 1,482,773,646 |
| 4 | 1,715,862,339 | 1,479,972,659 |

Median instructions fell from 1,716,949,659 to 1,481,373,152.5
(**13.72%**). This fixture measures validation and process startup.
The one-minute load was 97.50 on the 18-logical-CPU measurement host.
The task counter is independent of the sampled wall-clock intervals.

Commit `25dc5abe8` reads the fixed portion of the code-cache header with
one extent check and compares the magic and source digest against stored
bytes. Executable headers load the length and reserved word together.
The reader checks both the bounds and digest of each executable payload
and uses the mapped bytes by reference. The executable validator checks
decoded opcodes in its operand-validation pass.

Commit `98359a417` reuses the same VM's existing compiler validation for
native batch selection when the embedding VM has enabled immutable
compiler-owned executables. The startup, bulk, explicit warmup and
synchronous cache paths keep full validation for candidates without the
current owner token and matching layout. The startup regression verifies
that current-owner selection reuses its completed validation. The stale
and foreign owner regressions verify that invalid operands still fail.

Ten focused files passed in default GC. The five validation, code-cache
and startup-batch suites passed in both `-gc none` and
`-prealloc -gc none`. The staged production compiler also ran the
code-cache and startup-batch regressions with `-d vox_js_heap` and 4 MiB
task and allocation triggers. Focused and staged guard exits were zero.
Earlier test attempts exhausted APFS scratch and were rerun with
`VTMP` and compiler output on the private RAM volume. The exact upstream
AST corpus passed 99 of 100 with the existing `classes.js` difference
and exited 1.

### Browser comparison with a signed private build

Two shared production attempts exhausted disk space during C compilation.
A managed RAM-scratch attempt compiled and signed the app, then
exhausted disk space copying the signed executable into the shared
staging directory. All three builders returned 1. The repository pruner
identified an expired 575 MiB scratch bundle with owner-immutable flags.
macOS denied changing those flags.

The private build used the same production recipe at `98359a417`
with all output on RAM. It compiled 33 parallel C units in 111.53
seconds. The build guard, strict signature verification and fresh LibJS
smoke check exited zero. Production input fingerprints matched before
and after compilation. The measured executable SHA-256 was
`75f8c30f00d4f4ae56d51ed38dfe5a89b48f405e65d93d0c708c278fcfd4e3c7`.
At the start of the comparison the canonical published bundle still
identified the older executable.

The benchmark used the original-script ChatGPT archive with manifest
SHA-256 `7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`,
at 1024×768 CSS pixels and 2× scale, with an unfocused document and
five seconds of settling. Both engines launched fresh processes with
fresh private profiles. The counts start at exclusive coalition
creation. Vox ends at native PNG encoding. Brave's lower and upper
counts bracket CDP screenshot delivery. The driver pinned both
application bundles and the sealed resources through each trial.

| Pair | Vox coalition instructions | Brave coalition interval | Vox main-process instructions | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 76,484,001,761, ownership rejected | 16,854,068,582–16,864,314,248 | 30,776,054,095 | 784 |
| 2 | 56,783,090,918 | 16,757,861,321–16,759,707,713 | 31,457,227,954 | 272 |
| 3 | 55,418,824,447 | 17,079,491,604–17,081,417,883 | 30,894,766,131 | 144 |
| 4 | 58,308,170,223, ownership rejected | 16,714,848,998–16,728,339,976 | 31,135,046,432 | 272 |
| 5 | 58,633,936,790, ownership rejected | 16,763,736,549–16,767,374,830 | 31,117,425,402 | 272 |
| 6 | 56,538,898,798, ownership rejected | 16,805,193,698–16,809,433,518 | 30,414,092,151 | 400 |
| 7 | 58,775,997,038 | 16,763,574,468–16,772,549,208 | 30,148,572,896 | 272 |

Every browser kernel exit was zero. An independent recheck matched the
sealed content and exact pixel references in all 14 captures. The audit
could not verify the Vox task set at PNG encoding in four pairs. The
driver and memory guard exited 1. The guard adopted 94 PIDs, with
865,107,968 bytes peak sampled RSS. One-minute launch loads ranged
16.06–53.21 on 18 logical CPUs during the 07:46–07:49 MSK comparison.

The three audited pairs had medians of **56,783,090,918** instructions
for Vox and **16,763,574,468** for Brave's lower bound. The highest
audited Vox result divided by the lowest matched Brave lower bound was
**3.5074**. The archived page still uses more CPU instructions in Vox.

### Compiled cache and live guest chat

A separate guarded cold archive replay on the private build installed
1,168 native bodies in ten compiler invocations. A fresh process with
Clang disabled reopened 774 bodies, executed 98,452 native entries,
4,004,727 direct steps and 1,183,930 helper steps, and recorded zero
compiler invocations. Both runs executed LibJS with JavaScriptCore
uninitialized. Their 1× document PNGs had the retained SHA-256
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.
The browsers and memory guards exited zero.

A fresh guest profile on the private build loaded live ChatGPT over
Vox's configured connection. Native input submitted “reply with exactly
hello”. Both conversation rows were visible, and the reply “hello”
had a 732×26 CSS-pixel rectangle. The browser recorded 137,558 compiled
entries and 6,635,809 direct LibJS steps. JavaScriptCore stayed
uninitialized. The 1024×768 document PNG had SHA-256
`1b3133afdf7b5f6deec0dc51f7b2830f1bca5737bd2cc84ff610c228aa186498`.
The browser and memory guard exited zero.

## Shared native register moves on December 3, 2026

A cold LibJS replay of the original ChatGPT archive retained nine
generated translation units and installed 1,040 compiled bodies by
shutdown. The parallel-C production executable at `b835cf861` had
SHA-256 `2d2e5a50e87e9be4e6c06789ca7dac3afaa48f744d8d81099cde9f1e8516d086`.
The diagnostic enabled LibJS, observed zero compiled entries on the
cold visit, and left JavaScriptCore uninitialized. The browser and guard
exited zero. The private Clang wrapper recorded the generated C and used
the production arm64 bulk compilation flags.

The C prototype packed per-bytecode move operands into a shared loop
while preserving the native entries, frame slots and resumable PCs.
Two alternating runs for each variant used the same Apple Clang
`2100.4.1.1` bulk flags, including `-O0 -mllvm -global-isel=0 -mllvm
-fast-isel=1`. These are retired `clang -cc1` instructions through
object emission. The driver, linker and browser are outside this scope.

| 128-body input | Control instructions | Packed prototype instructions | Object bytes, control and packed |
| --- | ---: | ---: | ---: |
| Large | 4,006,590,735 and 3,999,098,032 | 3,294,760,622 and 3,290,824,647 | 1,054,352 and 921,320 |
| Medium | 2,891,667,507 and 2,892,991,310 | 2,496,697,042 and 2,489,670,959 | 752,568 and 679,608 |

The 1,511,870-byte large input had SHA-256
`fe655c2c712f0aaaa5ec47e02146e5050718b8591568a169224392d0b037f665`.
The 1,054,161-byte medium input had SHA-256
`3d2a6328dbada289fbad922aef42b90d6f9c504dea911646d4f591bd065e9f5b`.
Compiler and memory guard exits were zero. Median compiler instructions
fell by **17.74%** and **13.80%**, respectively.

The revisit experiment kept the startup library and replaced eight bulk
libraries with versions that exported the same 1,024 entry symbols.
Each visit used a fresh profile and private cache snapshot, with Clang
and bytecode-cache completion disabled. Two instrumented checks both
reopened 720 compiled bodies. Control and prototype ran 122,659 and
122,657 native entries, 4,571,005 and 4,570,999 direct steps, and
1,296,493 and 1,296,486 helper steps. All eight PNGs matched the unchanged
reference and had SHA-256
`409a3fc3752fafef8f4c6b00327a9f6fbbf7e73bb7ae49f0e45853edafa48a0a`.
All eight browser PIDs were adopted and browser and guard exits were zero.

| Pair | Control browser-process instructions | Packed prototype instructions |
| --- | ---: | ---: |
| 1 | 27,832,105,086 | 27,382,063,170 |
| 2 | 27,213,970,504 | 28,259,029,000 |
| 3 | 27,011,387,620 | 27,082,250,483 |

The uninstrumented, launch-through-PNG browser-process ranges overlapped
and all visits reopened 720 bodies. The prototype median was 0.62%
higher. These observations establish compiler savings on the captured
inputs and leave the warm browser effect unresolved.

Commit `178f5ac6e` applies the packed representation to dense move runs
in bulk-generated C. Branches and resumes can enter a run at any original
destination PC. Each move charges the shared budget and returns to the
VM at the exact failed PC on an empty read or exhausted budget. Bodies
with fewer than two eligible moves, sparse tables and wide operands use
the regular lowering. The small optimized startup batch uses its existing
lowering.

The focused native move, slow helper, binding read, startup batch and
property read tests passed in default GC, `-gc none` and
`-prealloc -gc none` with V `0.5.2 3c6a222`,
`-enable-globals -memory-limit 10G -cc clang`. The staged production
allocator also passed the move regressions with `-d vox_js_heap` and
4 MiB task and allocation triggers. Guard and test exits were zero.
The exact upstream AST corpus returned 1 with 99 of 100 cases passing
and the existing `classes.js` difference.

A separate UTF-16 property hash prototype was dropped after four
standalone dynamic property read pairs. Both builds returned 629,488
on every run. Control instructions were 214,726,215, 202,730,740,
202,589,465 and 202,999,688. Candidate instructions were 215,009,365,
203,365,200, 202,491,181 and 202,924,359. All processes and the guard
exited zero. The interpreted component fixture's candidate median was
0.14% higher.

### Production replay, live chat and ownership correction

The production receipt verified `178f5ac6e` in the 33-unit parallel-C
bundle at executable SHA-256
`aa08f55c2d03f0e9b17154174540bb03327dad832d9a877523f65c20b1b3ffa7`.
The explicit LibJS headless smoke exited zero. The archive comparison
used the same sealed original-response input, empty per-trial browser,
HTTP and native caches, unfocused 1024×768 CSS viewport at 2×, five-second
settle and the installed Brave 158.1.100.59. Both metrics read the
exclusive resource coalition from launch. Vox ends at native PNG
encoding; Brave is bracketed around CDP screenshot delivery. The
unchanged content audit and per-engine reference pixels were required.

| Pair | Vox coalition instructions | Brave coalition interval | Vox main-process instructions | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 55,651,227,817 | 16,576,691,602–16,590,057,507 | 30,594,259,903 | 400 |
| 2 | 55,173,514,243, ownership rejected | 16,796,537,257–16,808,002,981 | 31,161,216,688 | 272 |
| 3 | 56,913,406,291 | 16,758,654,444–16,799,577,063 | 31,775,400,839 | 272 |
| 4 | 55,396,889,793 | No audited endpoint | 30,107,700,565 | 144 |

The first run stopped after four planned pairs due to a Brave ownership
rejection before capture. It reported comparison failure. The wrapper
returned zero to the guard because it did not propagate the driver's
return code. The guard adopted 49 PIDs, observed 863,223,808 bytes of
peak sampled RSS and had no adoption error. Launch loads ranged
29.97–92.12 on 18 logical CPUs. Every captured document independently
matched the content checks and exact pixels. All browser kernel status
values were zero, including Brave's confirmed cleanup on pair four.
The two complete pairs had medians of 56,282,317,054 for Vox and
16,667,673,023 for Brave's lower bound. The conservative observed ratio
was 3.4333.

The failed Brave root was a macOS `code_sign_clone` of the installed
binary. The two executable SHA-256 hashes matched
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`.
Commit `bee3ab282` resolves the OS directory through `getconf`, independent
of benchmark `TMPDIR`, and retains the root PID, argv, path and full
binary checks. The corrected lookup authenticated the originally
rejected root. The driver can collect subsequent pairs after a rejected
trial with a confirmed zero cleanup status. A rejected observation still
invalidates acceptance.

Separate guarded native diagnostics on the same published bundle
installed 1,552 bodies in 13 compiler invocations. The cold visit made
7 native calls before capture. A fresh process with Clang disabled
reopened 1,089 bodies, executed 121,156 native entries, 2,772,742 direct
steps and 897,789 helper steps, and recorded zero compiler invocations.
Both processes executed LibJS and left JavaScriptCore uninitialized.
Both 1× document PNGs had the retained SHA-256
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.
Both browser and guard exits were zero.

A new signed-out live profile on the same production build used Vox's
configured connection. Native key events submitted “reply with exactly
hello”. The user message and completed “hello” were visible, and the
reply had a 732×26 CSS-pixel rectangle. LibJS recorded 218,492 native
entries and 4,735,708 direct steps, with JavaScriptCore uninitialized.
The browser exited zero and captured the 1024×768 document at SHA-256
`1b3133afdf7b5f6deec0dc51f7b2830f1bca5737bd2cc84ff610c228aa186498`.
The memory guard adopted the browser and returned 125 for a remaining
background child during teardown.

### Seven pairs with the corrected observer

The same executable and workload ran seven alternating pairs. Brave
passed the ownership check every time. The third Vox capture was
rejected because no stable verified task set matched the native
PNG endpoint. All 14 independently rechecked captures matched the
sealed content and pixels. Every browser kernel exit was zero.
The driver and guard returned 1 for the rejected observation.
The guard adopted 93 PIDs, reported no adoption error, and sampled
864,796,672 bytes peak RSS. Launch loads ranged 8.74–19.21 on the
18-logical-CPU host from 07:19 to 07:22 MSK.

| Pair | Vox coalition instructions | Brave coalition interval | Vox main-process instructions | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 58,566,567,367 | 16,689,036,718–16,730,110,329 | 31,513,013,302 | 400 |
| 2 | 54,889,268,795 | 16,772,065,619–16,783,051,166 | 30,460,389,515 | 139 |
| 3 | 56,852,283,840, ownership rejected | 16,833,449,750–16,834,367,783 | 31,540,667,444 | 400 |
| 4 | 53,532,740,996 | 16,662,515,920–16,673,510,269 | 30,668,998,710 | 272 |
| 5 | 55,256,163,406 | 16,620,405,592–16,629,956,292 | 30,044,579,374 | 272 |
| 6 | 52,594,041,555 | 16,662,131,708–16,696,315,338 | 30,688,847,134 | 272 |
| 7 | 51,593,930,755 | 16,660,559,893–16,676,048,357 | 30,688,053,512 | 272 |

The six complete pairs had medians of **54,211,004,895.5** for Vox
and **16,662,323,814** for Brave's lower bound. The conservative observed
ratio was **3.5238**, from the highest audited Vox count and lowest
audited Brave lower bound. Vox's main process alone used
30,044,579,374–31,540,667,444 instructions in the seven captures.
The archived homepage target remains open.

The 73 focused ChatGPT and Hacker News observer tests passed. The
wider observer run passed 357 of 359 under Python 3.15. Its two Linux
image tests needed Pillow and passed when rerun under the system
Python 3.9 with Pillow.

A separate early stack diagnostic reopened 1,100 bodies and ran
123,708 compiled entries and 3,504,129 direct steps with Clang disabled.
Its render reproduced the 1× archive PNG, and its browser and guard
exited zero. Of 448 main-thread wall samples, 18 ended in the
collector's mark loop and 13 in the 32-bit cache scalar reader. The
latter included eight during a cache prefix string read and five
during a cached executable payload read. Waiting on the adblock worker
and reading dyld code signatures also appeared in the sample.

## Share repeated C in bulk LibJS compilation on December 3, 2026

A guarded cold diagnostic on the 33-unit production executable
`f40aa3a15e3a1e185b01cf65d31ef2f778d29ceb46c88b45de8552552f1d7a3b`
captured the translation units from an original-script ChatGPT archive
replay. The private compiler wrapper retained the C and passed the
production arm64 bulk flags to Clang. The browser installed 271 native
bodies in three batches through shutdown. The browser and memory guard
exited zero. This was a diagnostic launch with a private cache.

Two captured 128-body inputs had these SHA-256 hashes:

- 2,204,277 bytes, `44ad1cc1baed06f1ce002db44fbcba93a3bba051da9c8afb17bb004374dfbed0`
- 1,068,667 bytes, `18af7b03b85c050a84977ea51b0b305769d7e80c8c8029a716732a226458b01f`

Matched `clang -cc1` runs measured front-end and object emission with
Apple Clang `2100.4.1.1`, `-O0 -mllvm -global-isel=0 -mllvm -fast-isel=1
-std=c11 -fno-strict-aliasing`. The diagnostic transformed a
copy of each captured source, keeping the same bodies,
PCs and frame slots. The combined version shares the helper loop,
lexical binding read and store, truth conversion, logical negation and
numeric addition. The computed-jump-table prototype was discarded.

| Input | Generated code | Retired compiler instructions | Object bytes |
| --- | --- | ---: | ---: |
| Large | Control, dispatch experiment | 6,232,109,726 and 6,219,983,905 | 1,571,184 |
| Large | Shared helper loop | 5,893,228,096 and 5,847,772,487 | 1,521,792 |
| Large | Computed jump table | 6,929,794,247 and 6,909,988,335 | 1,535,824 |
| Large | Shared loop and computed table | 6,582,358,344 and 6,561,508,688 | 1,497,920 |
| Medium | Control, dispatch experiment | 3,081,834,035 and 3,080,128,680 | 760,408 |
| Medium | Shared helper loop | 2,909,876,197 and 2,911,095,884 | 732,832 |
| Medium | Computed jump table | 3,357,489,038 and 3,364,106,828 | 750,480 |
| Medium | Shared loop and computed table | 3,185,552,861 and 3,188,422,942 | 726,928 |
| Large | Control, combined experiment | 6,184,439,234 and 6,201,946,838 | 1,571,184 |
| Large | Shared loop, binding and truth branches | 5,272,011,522 and 5,251,208,861 | 1,379,720 |
| Large | Combined prototype | 4,126,715,765 and 4,140,673,354 | 1,108,944 |
| Medium | Control, combined experiment | 3,072,477,692 and 3,079,559,983 | 760,408 |
| Medium | Shared loop, binding and truth branches | 2,502,382,929 and 2,496,780,939 | 647,984 |
| Medium | Combined prototype | 2,347,443,019 and 2,353,965,802 | 614,080 |

All compiler and guard exits in these tables were zero. The combined
prototype cut median compiler instructions by **33.25%** and **23.58%**.
The compiler-only count excludes the driver, linker and browser.

### Revisit diagnostics with the same compiled bodies

The same installed browser reused variants of two bulk libraries with
the same 256 entry symbols. One input was the large batch above, and the
other was a 964,638-byte installed batch with SHA-256
`8894652584dc3e60df09c05887455fede1a0294cc03ba8ea8915e7765f1ca353`.
Each visit received an independent copy of
one trained bytecode and native cache. The test rebuilt the two
candidate libraries, verified the symbols and validated the updated
library hashes against the cache records. The optimized 15-body
startup library stayed the same. Clang was disabled during the visits.
All saved document pixels matched the sealed 2× reference. The first
attempt compared PNG file hashes across different encoders and exited
1 despite a valid capture. The rerun used exact pixels.

With the shared loop, binding and truth branches, separate
instrumented visits each reopened 192 bodies and ran 53,078 compiled
entries, 872,866 direct steps and 287,414 helper steps. The four
uninstrumented browser-process counts through PNG encoding were
26,243,218,386 and 27,317,516,796 for the control, and 26,190,612,767
and 26,111,337,289 for the prototype. One control had 193 cache hits.
The complete lowering prototype reopened 192 bodies in all six visits.
Its uninstrumented controls used 26,962,287,175 and 26,366,107,016,
while its candidates used 27,284,724,568 and 26,951,497,105.
The median candidate was 1.70% higher in those four samples.
All browser and guard exits in the successful replays were zero.

A second eight-visit set disabled both Clang and completion of the
bytecode cache. The two eligibility diagnostics reopened 192 bodies each
and executed 53,075 and 53,076 compiled entries. The uninstrumented
browser-process observations were:

| Pair | Control instructions | Combined prototype instructions | Cache hits, control and prototype |
| --- | ---: | ---: | ---: |
| 1 | 26,850,877,536 | 26,714,826,525 | 192 and 193 |
| 2 | 26,854,986,224 | 26,253,618,455 | 192 and 193 |
| 3 | 26,385,968,263 | 26,903,043,694 | 192 and 192 |

The median candidate was 0.51% lower in this set. Control and prototype
ranges overlap, and native-cache coverage varied by one entry. Across
these warm replays there is no established change in browser-process
instructions. All document PNGs had SHA-256
`409a3fc3752fafef8f4c6b00327a9f6fbbf7e73bb7ae49f0e45853edafa48a0a`
and matched the reference pixels. The guard adopted all eight
browser PIDs. Browser and guard exits were zero.

Commit `1ac02b474` applies the shared C to the bulk code generator.
Each native body keeps its own bytecode-PC dispatch. A byte mask lets
the VM-helper loop run across consecutive callback-only instructions.
A nonsequential result returns to the VM at the original boundary.
Compiled numeric addition, truth conversion and binding reads preserve
their guards, destination stores and shared budget. The initial small
`-O2` batch keeps its existing lowering.

Focused tests for native helper spans, binding reads, startup
compilation and property reads passed with V `0.5.2 3c6a222`,
`-enable-globals -memory-limit 10G -cc clang`, in default GC,
`-gc none` and `-prealloc -gc none`. Coverage includes resumes inside
helper spans, falling off the last helper instruction, branch targets,
BigInt and coercion fallbacks, native binding receivers, TDZ and
accessor behavior, and fresh-VM reuse with the compiler disabled.
The binding and span files also passed with the staged production
allocator and 4 MiB task and allocation triggers. The exact upstream
AST corpus exited 1 with 99 passing cases and the existing
`classes.js` mismatch.

### Production build and comparison

The managed automatic requests failed while writing generated C to the
system volume. A foreground build using the private RAM volume compiled
and passed smoke, then returned without a publication receipt. The
next RAM-backed attempt stopped when V's font-runtime probe could not
write its generated C under `/tmp`. The shared worker subsequently
published the 33-unit parallel-C build at verified revision
`b835cf861`, which includes `1ac02b474`. Its executable SHA-256 was
`2d2e5a50e87e9be4e6c06789ca7dac3afaa48f744d8d81099cde9f1e8516d086`.
The explicit LibJS smoke ran in a fresh process.

The guarded seven-pair comparison used fresh RAM-backed
profiles and caches, the original sealed archive, a 1024×768 CSS-pixel
viewport at 2× and the five-second unfocused settle. Brave was
158.1.100.59. OS filesystem and shader caches were retained. The
scope was exclusive resource-coalition creation through native PNG
encoding for Vox and CDP PNG delivery for Brave. No profiler was
attached to the cohort.

The comparison stopped during pair three. The first Vox capture's
checkpoint listed 49 starts and 46 exits, with no stable ownership scan
matching that task set. The third Brave capture recorded a private
helper outside its resource coalition. Its unaudited screenshot
bracket was 16,859,499,319–16,883,780,463. The third Brave browser
exited zero during cleanup.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox main process | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 53,078,579,379 (ownership rejected) | 16,803,348,305–16,813,635,189 | 30,197,392,011 | 136 |
| 2 | 57,361,473,522 | 16,745,689,823–16,756,237,253 | 31,728,117,605 | 272 |
| 3 | 55,369,412,169 | — (ownership rejected) | 30,117,619,352 | 144 |

All six saved captures passed independent content and exact pixel
verification. The driver and its guard exited 1. The verifier and its
guard exited zero. The comparison guard adopted 38 PIDs and observed
a 918,142,976-byte sample peak. One-minute launch loads were
59.51–68.64 on 18 logical CPUs. The sole audited pair puts Vox at
3.4254 times Brave's lower bound. The full-page target remains open.

Two separate native-cache diagnostics used the new production
executable. The cold run installed 912 bodies in eight compiler
invocations by the capture. The fresh-process revisit disabled Clang,
reopened 631 bodies and ran **124,629 compiled entries, 4,611,426
direct steps and 1,273,096 helper steps**. Their matched 1× PNG had
SHA-256 `3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.
Both browsers and the guard exited zero. JavaScriptCore stayed
uninitialized in both processes.

A fresh live guest profile on the same executable loaded the composer,
submitted “reply with exactly hello” and displayed “hello” at a nonzero
layout size. Its 1024×768 capture had SHA-256
`1b3133afdf7b5f6deec0dc51f7b2830f1bca5737bd2cc84ff610c228aa186498`.
The runtime recorded 151,075 compiled LibJS entries and 5,118,450
direct native steps and left JavaScriptCore uninitialized. The browser
logged the initial transport diagnostic and delivered the reply. The
browser and guard exited zero.

## Single-code-unit strings on December 3, 2026

The early two-second wall sample of the sealed ChatGPT replay recorded
624 main-thread samples. Of 114 leaves in `GC_mark_from`, 44 occurred
inside `String.fromCharCode` allocations. The same sample recorded
12 leaves below string concatenation. Sample counts include wall-time
waiting. The profiled 33-unit parallel-C executable was published at
`9995afe70` with SHA-256
`6b88691d0cbdd24cecc63c151721d6f3b45f40578db9fb4396a007d575e4e23d`.

Two paired diagnostic replays compiled 272 bodies apiece, verified LibJS
execution without initializing JavaScriptCore, and matched the unchanged
2× content and pixel reference in both engines. The sampler attached only
to the first Vox process. This was a two-pair profiling diagnostic.

| Pair | Vox coalition instructions | Brave coalition interval | Vox main process |
| --- | ---: | ---: | ---: |
| 1 | 65,300,211,196 | 17,365,452,482–17,376,145,333 | 34,232,720,116 |
| 2 | 61,575,441,819 | 17,144,262,163–17,177,370,936 | 34,966,290,666 |

Every browser kernel exit was zero. The comparison and guard exited 1 on
the minimum sample requirement, with 31 PIDs adopted and a peak sample of
1,056,161,792 bytes RSS. The initial launch attempt was rejected before
running a browser because the driver requires two pairs. A second attempt
stopped in reference preflight because the old pixel tool aborted. A
fresh build of the unchanged pixel tool verified the retained PNG.

Commit `dadbda53e` returns the existing ASCII cell directly for one ASCII
code unit and reuses the fly string table for Latin-1 units. Other units
use a single cell with interior character storage. Multiple arguments
are coerced in order into exact-size UTF-16 storage. The tagged-integer
conversion uses its low 16 bits. Indexed character reads, `at` and
`charAt` share single-unit creation.

A guarded process fixture called `String.fromCharCode` and read its result
24,000 times. Both standalone builds used V `0.5.2 3c6a222`,
`-enable-globals -memory-limit 10G -cc clang -prod -gc none`. The
fixture returned 3,053,856 in all six processes. The task counter was
read at exit before reaping. This fixture exercised the builtins from
the bytecode interpreter.

| Pair | Control retired instructions | Candidate retired instructions |
| --- | ---: | ---: |
| 1 | 145,993,394 | 136,913,774 |
| 2 | 133,357,741 | 125,596,646 |
| 3 | 134,067,317 | 121,649,191 |

The median dropped from 134,067,317 to 125,596,646 (**6.32%**). Both
builds and all measured processes exited zero. The candidate's first
link attempt hit the host's disk-space limit. A guarded retry used a
private RAM volume for compiler output. The guarded run exited zero.

The character constructor, iterator and integer conversion tests passed
in default GC, `-gc none` and `-prealloc -gc none`, with
`-enable-globals -memory-limit 10G -cc clang`. The constructor tests
verified a fresh VM reopening compiled JavaScript with Clang disabled,
including signed wrapping, lone surrogates, throwing coercions and the
order of user code. The staged production allocator passed the constructor
tests with `-d vox_js_heap` and 4 MiB task and allocation triggers. The
exact AST corpus exited 1 with 99 of 100 cases passing and the existing
`classes.js` mismatch.

### Production comparison after single-unit reuse

The 33-unit parallel-C build at `dadbda53e` had SHA-256
`7b2eed7089040229921aa2d961b8c13575d1334b40500c142a224c4ad1e5a77b`. Its explicit LibJS smoke exited zero.
Two managed build attempts hit the host's disk-space limit. A guarded
foreground managed build used private RAM scratch and published.
The initial cold cohort also hit the disk limit during Vox's first
cache build. It emitted no PNG endpoint. The Brave launch did not
reach the debugger before the driver was interrupted, and the scoped
browser was terminated. The interrupted guard returned 254.

A fresh seven-pair cohort placed profiles, caches and outputs on
RAM-backed scratch. It used the original sealed scripts and resources,
separate cold caches, the 1024×768 viewport at 2× and the unfocused
five-second settle. Both browser bundles were pinned, including Brave
158.1.100.59. The counter covered launch through Vox PNG encoding or Brave
CDP PNG delivery. All 14 captures matched their pixel and content
references and every browser kernel exit was zero.

| Pair | Vox coalition instructions | Brave coalition interval | Vox main process | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 59,394,670,578 | 16,698,046,164–16,708,197,119 | 31,752,151,861 | 144 |
| 2 | 63,660,946,343 | 52,399,727,283–52,412,873,394 | 32,975,879,615 | 272 |
| 3 | 58,246,666,613 | 17,097,212,614–17,107,282,164 | 32,591,035,310 | 144 |
| 4 | 60,845,918,748 | 16,728,955,084–16,738,927,983 | 32,275,226,711 | 142 |
| 5 | 61,635,118,154 | 16,642,103,645–16,669,489,726 | 33,386,331,916 | 142 |
| 6 | 64,025,547,413 | 16,633,654,106–16,654,749,664 | 33,919,367,712 | 269 |
| 7 | 60,851,278,963 | 16,715,514,189–16,724,825,439 | 33,070,868,169 | 272 |

The median was **60,851,278,963** instructions for Vox and
**16,715,514,189** for Brave's lower bound. The
highest Vox count divided by the lowest Brave lower bound was
**3.8492**. Pair two's higher
Brave count remains included. The driver and guard exited 1 on the
performance target. The guard adopted 97 PIDs and sampled 946,749,440
bytes of peak RSS. The one-minute launch loads were
11.13–28.88 on 18 logical CPUs. Focused compile
jobs overlapped part of the cohort. This comparison measures the
published build against Brave.

A separate instrumented replay trained a cold native cache and installed
1,040 bodies in nine compiler invocations by capture. A fresh process
with Clang disabled reopened 722 bodies and ran 100,368 compiled entries,
2,514,333 direct steps and 759,179 helper steps. The browser and guard
exits were zero, both captures matched the 2× reference and JavaScriptCore
stayed uninitialized. A fresh live guest process reached the composer and
submitted the test prompt. It logged the startup transport error and timed
out waiting for the completed reply. The browser was terminated and the
guard reported remaining children.

## Repeated single-unit appends on December 3, 2026

Commit `b48da9211` lets consecutive one-unit appends extend a UTF-16
allocation after its visible prefix. Each string keeps its own length.
Older prefixes can branch to separate storage, and growth beyond capacity
copies to a larger allocation. String reads, clones and empty-string
concatenations preserve their existing UTF-16 behavior.

A guarded standalone fixture appended 12,000 values from
`String.fromCharCode(i & 255)`, saved the prefix after 6,000 appends
and verified the prefix and output checksum. Both builds used V
`0.5.2 3c6a222` with `-enable-globals -memory-limit 10G -cc clang
-prod -gc none`. The first control exited zero and returned the expected
value, but the harness had omitted the CLI's string quotes in its output
assertion. That recorded control used 215,350,610 instructions. The
restarted matched diagnostic passed all six output checks.

| Pair | Control retired instructions | Candidate retired instructions |
| --- | ---: | ---: |
| 1 | 202,551,523 | 110,821,031 |
| 2 | 201,361,130 | 98,734,522 |
| 3 | 204,263,215 | 98,406,796 |

The median dropped from **202,551,523 to 98,734,522 instructions
(51.25%)**. Median peak task physical footprint dropped from
173,654,664 to 6,930,936 bytes in this no-GC fixture. The control
already contained single-unit cell reuse. The process and guard exits
were zero.

The concatenation suite passed with the current V in default GC,
`-gc none` and `-prealloc -gc none`. It checked branching, growth, lone
surrogates, retention through a code-unit span and a fresh VM reopening
compiled code with Clang disabled. The staged production allocator passed
with `-d vox_js_heap` and 4 MiB task and allocation triggers. The exact
AST run exited 1 with 99 of 100 cases and the existing `classes.js`
mismatch.

### Published append-code replay

The installed 33-unit parallel-C build had a verified head of
`bcf692b3e` and executable SHA-256
`f40aa3a15e3a1e185b01cf65d31ef2f778d29ceb46c88b45de8552552f1d7a3b`.
Its certified build-input digest
`70646e39870026bf35b1d2298e253ebf6e745605e69a1a5708b433b609ccc998`
matches the inputs from the later build request at `b48da9211`. The
published executable exports `libjs__append_single_code_unit`, and
the explicit LibJS smoke exited zero. The commit's automatic build
hit the disk limit while writing C. The first RAM-backed build passed
compilation and smoke before shared input changes superseded it. The
replacement compiled but ran out of disk space while localizing the
staged application's library search paths.

The same RAM-backed, cold, unfocused launch-to-PNG protocol attempted
three pairs before a Brave ownership failure prevented further
observations. Vox's first pair had a PNG checkpoint and no matching
stable task-set scan. The second pair passed the audit. The third
Brave visit failed before writing a document artifact because the
driver could not establish exclusive coalition membership.
Cleanup confirmed a zero Brave kernel exit on that visit.

| Pair | Vox coalition checkpoint | Brave coalition interval | Vox main process | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 60,168,321,554 (ownership rejected) | 16,841,707,630–16,864,120,170 | 31,411,701,024 | 139 |
| 2 | 58,692,242,621 | 16,679,808,743–16,685,861,401 | 31,066,140,362 | 144 |
| 3 | 60,173,875,062 | — | 31,095,385,270 | 144 |

All five saved captures passed independent pixel and content checks.
The first independent verifier expected a launch interval for every
capture and stopped on the rejected Vox row. Its retry handled the
recorded ownership failures and exited zero. The comparison and guard
exited 1. The guard adopted 36 PIDs, reported no adoption error and
sampled 928,923,648 bytes peak RSS. The one-minute launch loads ranged
from 95.40 to 114.92 on 18 logical CPUs. This interrupted cohort does
not establish a full-page improvement.

A separate instrumented replay installed 784 native bodies in seven
compiler invocations. Its two-second startup sample did not catch the
append helper. A fresh process reopened 537 bodies with Clang disabled
and ran 73,716 compiled entries, 1,322,400 direct steps and 388,517
helper steps. Both runs passed the original-content and 2×
pixel checks, with JavaScriptCore uninitialized. Both browser exits
and the guard exit were zero.

The first live visit with this executable submitted the prompt and
rendered it in the conversation. The broad capture selector fired on
an empty completed-message container. The PNG had no visible assistant
text. The browser exited zero and the diagnostic returned 1. This
visit recorded 112,992 compiled LibJS entries and 3,796,079 direct
steps, with JavaScriptCore uninitialized.

A fresh guest profile waited for nonempty reply text in the completed
message. The same executable submitted “reply with exactly hello”
through the visible composer and rendered “hello” at a nonzero layout
size. Its 1024×768 PNG SHA-256 was
`1b3133afdf7b5f6deec0dc51f7b2830f1bca5737bd2cc84ff610c228aa186498`.
LibJS recorded 662 native-cache hits, 311,779 compiled entries and
8,847,370 direct native steps through shutdown. JavaScriptCore stayed
uninitialized. The browser logged the initial transport diagnostic
and completed the reply. The browser and driver exited zero. The memory
guard returned 125 for remaining children during teardown.

## Prioritize hot cold-cache compilation on December 3, 2026

Commit `6592bfe54` moves frequently interpreted executables to the
front of the new document cache's deferred key queue. The first
background batch can start as soon as its hot keys have been resolved.
It retains the existing 16-body and 1,024-bytecode-instruction limits.
The remaining keys still resolve in bounded batches, with the ordinary
lookup checking for publications by sibling documents.

The cold archive trace on executable
`3108334d262ad10e05decf7734e0b0583a3acb7815d79c32e53d4d57b08d2181`
installed 2,064 bodies in 17 compiler invocations through the 13-second
capture, with one compiled entry and 12 direct steps. Its diagnostic
PNG SHA-256 was
`3faf525aefa6274f5bc59eac6b63d327fda680015c4a3316a170651268bf83e3`.
The cold browser and guard exited zero. A later control on the
33-unit parallel-C executable
`60799caaa424e5d8db9a3280c35a9b5748bba422548bace13b8c24719c71f89c`
first observed the readiness marker after 4.573 seconds, empty
deferred keys after 6.899 seconds, and the first installed batch
after 9.508 seconds. It installed 144 bodies and executed zero
compiled entries. Its browser and driver exited zero and the guard
returned 125 for remaining children. These are instrumented
diagnostics with different observation durations and host loads.

The startup fixture placed a frequently called function behind more than
128 deferred entries. The function ran from compiled code in the same
VM while the backlog remained. A fresh VM reused the function from disk
with `/usr/bin/false` as the compiler. The startup batch, native disk
cache and abandonment test files passed with V `0.5.2 3c6a222`,
`-enable-globals -memory-limit 10G -cc clang` and default GC, `-gc none`
and `-prealloc -gc none`. Running several files within one guard
exceeded 3 GiB during compilation. Each per-file guard passed.
The staged production allocator also passed the startup fixture
with `-d vox_js_heap` and 4 MiB task and allocation triggers. The
exact AST corpus passed 99 of 100 and exited 1 for the existing
`classes.js` mismatch.

### Priority-only production comparison

The 33-unit parallel-C build at verified revision `d472f2afc` had
SHA-256 `2ab32bcfcab591e026cafad3571aec7c3c51f583c8b5ef41d7726b8d1f0d8577`.
Its explicit LibJS smoke exited zero. Six instrumented replays alternated
`VOX_LIBJS_NATIVE_CACHE_PRIORITIZE_STARTUP=0` and `1` with fresh profiles
and empty caches. Each matched the 1× diagnostic PNG. Recorded times are
the first audit observation after process launch. All browser and guard
exits were zero. One-minute launch loads ranged from 49.35 to 93.72.

| Visit | Priority | Ready, s | First compiled batch, s | Compiled bodies at shutdown | Main-process instructions through PNG |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | Off | 4.523 | 8.861 | 272 | 34,534,663,836 |
| 2 | On | 4.514 | 7.880 | 272 | 34,434,602,091 |
| 3 | On | 4.953 | 7.098 | 400 | 34,700,894,755 |
| 4 | Off | 5.393 | 7.166 | 528 | 35,156,536,903 |
| 5 | Off | 3.785 | 7.026 | 528 | 35,037,028,612 |
| 6 | On | 4.454 | 5.682 | 528 | 35,160,877,654 |

All six cold replays entered compiled code zero times. First-batch
medians were 7.166 and 7.098 seconds. Main-process instruction ranges
overlap. A separate fresh process with Clang disabled reopened 381 of
the trained bodies and executed 75,672 native entries and 1,869,423
direct steps. Its PNG matched, JavaScriptCore stayed uninitialized and
the browser and guard exited zero.

Seven alternating cold pairs used the same executable with priority
enabled and Brave 158.1.100.59. They used the unchanged sealed archive,
original author scripts, fresh caches and 1024×768 viewport at 2× with
five seconds of unfocused settling. OS filesystem and shader caches
were retained. Counts span launch through Vox PNG encoding or Brave CDP
delivery. Independent verification passed all 14 content and pixel
checks and every browser kernel exit was zero.

| Pair | Vox launch checkpoint | Brave launch interval | Vox main process | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 70,745,579,605 | 16,914,145,344–16,914,991,605 | 33,999,096,337 | 395 |
| 2 | 62,771,822,520 (ownership rejected) | 16,894,428,405–16,910,746,248 | 33,608,427,760 | 272 |
| 3 | 59,960,727,940 | 17,033,575,543–17,038,490,878 | 33,257,285,561 | 272 |
| 4 | 60,078,510,026 | 16,966,182,750–16,987,580,985 | 33,438,285,244 | 271 |
| 5 | 61,261,195,680 | 17,675,713,456–17,689,683,910 | 33,584,428,629 | 400 |
| 6 | 60,723,636,373 | 16,924,742,047–16,931,542,587 | 33,787,770,802 | 272 |
| 7 | 59,684,645,572 | 16,967,983,667–16,992,328,735 | 33,377,321,625 | 272 |

The six audited pairs had median counts of **60,401,073,199.5** for Vox
and **16,967,083,208.5** at Brave's lower bound. The highest audited Vox
count divided by the smallest paired Brave lower bound was **4.1826**.
The comparison and guard exited 1. The guard adopted 96 PIDs and
sampled 917,340,160 bytes peak RSS. Launch loads were 14.21–39.52 on
18 logical CPUs. Prior cohorts used different browser builds and
compiled different numbers of bodies by capture.

### Start the bounded batch during active loading

Commit `d83df3b75` arms the existing short compiler timer after a
function in a large fresh cache has been interpreted 16 times. Its
startup-only worker prepares the bounded batch without enumerating
module templates. Ordinary background compilation uses the
document's quiet deadline.

The 33-unit parallel-C production executable at `d83df3b75` had SHA-256
`3d8b23e30e866ed2e89e52f0963fc8f82c38ac6d9d24b9b0a2bde021718c79ab`.
Its explicit LibJS smoke exited zero. Six fresh cold replays alternated
`VOX_LIBJS_NATIVE_CACHE_EAGER_STARTUP=0` and `1`, with priority held on.
The timestamps come from the same periodic native audit. All six
captures matched the diagnostic PNG and browser and guard exits were
zero. One-minute host loads were 35.57–63.70.

| Visit | Early timer | Ready, s | First compiled batch, s | First native entry, s | Native entries at shutdown | Main-process instructions through PNG |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 1 | Off | 5.102 | 7.297 | — | 0 | 34,078,749,423 |
| 2 | On | 5.354 | 3.603 | 5.354 | 1,872 | 34,533,226,726 |
| 3 | On | 5.336 | 3.269 | 3.476 | 2,128 | 35,757,227,216 |
| 4 | Off | 4.641 | 8.145 | — | 0 | 34,647,114,158 |
| 5 | Off | 5.427 | 5.427 | 5.642 | 862 | 36,563,084,989 |
| 6 | On | 5.073 | 2.953 | 3.301 | 197 | 35,864,077,473 |

The median first installation moved from 7.297 to 3.269 seconds.
The readiness observation moved from 5.102 to 5.336 seconds and the
median main-process count rose from 34,647,114,158 to 35,757,227,216.
Enabling the timer installed 400 bodies in each replay. The controls
installed 144, 144 and 400. The instruction counts cover the observed main process through PNG encoding.

The first early-timer build ran the seven-pair cold comparison with
that timer enabled and the same protocol. All browser and kernel
statuses were zero. Independent pixel and content verification passed
all 14 captures.

| Pair | Vox launch checkpoint | Brave launch interval | Vox main process | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 71,906,537,400 | 17,080,380,986–17,090,404,498 | 34,051,981,508 | 528 |
| 2 | 76,252,700,739 | 17,401,944,738–17,415,764,570 | 34,444,404,924 | 656 |
| 3 | 78,483,582,794 | 17,261,858,366–17,272,358,534 | 34,612,345,944 | 784 |
| 4 | 78,202,549,835 | 17,069,638,362–17,076,120,720 | 34,407,031,085 | 784 |
| 5 | 83,822,875,504 | 16,964,997,987–16,973,734,823 | 33,996,104,086 | 784 |
| 6 | 77,054,475,485 | 16,916,909,919–16,917,661,686 | 34,281,407,611 | 656 |
| 7 | 72,131,409,476 | 17,107,908,915–17,122,311,558 | 35,929,694,746 | 528 |

Median counts were **77,054,475,485** for Vox and **17,080,380,986**
at Brave's lower bound. The conservative ratio was **4.9550**. The
comparison and guard exited 1 on the performance target. The guard
adopted 132 PIDs and sampled 930,168,832 bytes RSS at peak. Launch
loads were 25.73–94.23 on 18 logical CPUs.

### Keep later keys deferred while the first batch runs

Commit `97898ee07` keeps newly discovered cold keys deferred while the
small compiler batch is active. The regression runs another script while
that batch is prepared and checks that its key is deferred. The startup
test passed in default GC, `-gc none` and `-prealloc -gc none`, and with
the staged production allocator at 4 MiB task and allocation triggers.
The exact AST corpus retained the 99/100 result and the same
`classes.js` mismatch.

The 33-unit parallel-C executable at `97898ee07` had SHA-256
`df3d22f395ce2966c720cd963c4bbc325597e46e2cee8b8fef559e487eb72325`.
Its explicit LibJS smoke passed. Four cold instrumented replays used
the same PNG, fresh profiles and the same startup switches as the
six-trial comparison. All browser and guard exits were zero. Both
eager replays observed the first installed batch with 936 keys still
deferred.

| Visit | Early timer | Ready, s | First compiled batch, s | First native entry, s | Native entries at shutdown | Main-process instructions through PNG |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 1 | Off | 4.903 | 7.965 | — | 0 | 34,987,686,208 |
| 2 | On | 4.672 | 3.135 | 4.672 | 26 | 35,522,417,642 |
| 3 | On | 4.548 | 3.281 | 4.548 | 26 | 35,752,012,648 |
| 4 | Off | 4.602 | 6.460 | — | 0 | 35,541,776,261 |

The early timer moved the median first install from 7.213 seconds to
3.208 seconds. The main-process median rose by **1.06%**, from
35,264,731,234.5 to 35,637,215,145. Commit `5ea031dac` consequently
makes the early timer opt-in through `VOX_LIBJS_NATIVE_CACHE_EAGER_STARTUP=1`.
The opt-in and default checks passed with the current V in
`-prealloc -gc none` and `-gc none`, respectively.

Seven cold pairs on `97898ee07` used that build's early timer default.
Four Vox samples failed the process ownership check. The retained
captures had these launch counts.

| Pair | Vox launch checkpoint | Brave launch interval | Vox main process | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 63,427,184,652 | 17,015,449,329–17,023,394,778 | 33,770,671,732 | 400 |
| 2 | 61,586,505,920 (ownership rejected) | 17,110,287,559–17,119,950,908 | 33,385,744,390 | 272 |
| 3 | 63,305,047,197 | 17,158,682,065–17,177,562,996 | 33,822,850,223 | 272 |
| 4 | 64,669,253,890 (ownership rejected) | 17,307,662,036–17,307,823,092 | 34,267,546,986 | 272 |
| 5 | 63,755,518,154 (ownership rejected) | 17,762,984,778–17,769,947,290 | 35,399,645,016 | 272 |
| 6 | 60,807,637,058 | 18,144,649,587–18,160,566,214 | 33,666,961,446 | 272 |
| 7 | 63,298,785,379 (ownership rejected) | 17,090,371,078–17,097,007,366 | 34,934,657,869 | 400 |

The audited medians were **63,305,047,197** for Vox and
**17,158,682,065** for Brave's lower bound. The highest audited Vox
count divided by the lowest paired Brave lower bound was **3.7276**.
The comparison and guard exited 1. The guard adopted 96 PIDs and
sampled 963,969,024 bytes peak RSS. Launch loads were 40.85–61.01 on
18 logical CPUs. Independent content and pixel verification passed all 14
captures, and all browser kernel exits were zero.

### Default production comparison and live reply

The 33-unit parallel-C production build at `5ea031dac` had
SHA-256 `e99877da1b144a5170f0d0f9cbd9debe81b725d32eda2dd84e91bd67f7aa8230`.
Its explicit LibJS smoke exited zero. The same seven-pair cold protocol used
the default compiler schedule and kept the native code cache enabled.
The guarded `tools/chatgpt_browser_instructions.py` command used `--repeat 7`,
`--settle-seconds 5`, `--unfocused`, `--vox-js-engine libjs`, the sealed
`chatgpt-home-20261104-v2` archive and its reference PNG and content audit.
All 14 captures passed independent checks against their engine references
and full content audits. Every browser kernel exit was zero. The second Vox
capture failed to establish a stable owned task set at the PNG endpoint.

| Pair | Vox launch checkpoint | Brave launch interval | Vox main process | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 62,459,233,811 | 17,075,525,152–17,097,427,800 | 34,318,027,262 | 144 |
| 2 | 61,523,899,542 (ownership rejected) | 17,027,652,696–17,036,584,161 | 34,078,058,110 | 137 |
| 3 | 60,599,970,042 | 16,937,162,194–16,944,225,587 | 33,214,363,968 | 144 |
| 4 | 60,719,173,726 | 16,952,791,348–16,953,410,249 | 32,685,455,274 | 272 |
| 5 | 59,559,336,071 | 16,895,023,890–16,931,907,469 | 32,729,310,509 | 272 |
| 6 | 60,746,402,245 | 16,976,923,551–16,984,773,737 | 33,160,143,564 | 272 |
| 7 | 62,961,701,267 | 16,995,023,434–17,001,877,114 | 33,287,632,305 | 272 |

Across the six audited pairs, the median was **60,732,787,985.5**
instructions for Vox and **16,964,857,449.5** at Brave's lower bound.
The highest audited Vox count divided by the lowest paired Brave lower
bound was **3.7266**. The comparison and its guard exited 1 because the
second Vox checkpoint failed the ownership audit. Independent verification
exited zero. The comparison guard adopted 91 PIDs, reported no adoption error
and sampled 927,383,552 bytes peak RSS. Launch loads were 36.81–69.01
on 18 logical CPUs. These results leave the performance goal open.

A separate fresh guest profile on the same executable visited
`https://chatgpt.com/` over the configured connection with a private
trained LibJS cache. Vox submitted “reply with exactly hello” through the
visible composer. The completed reply was “hello” with nonzero layout at
1024×768. The captured document PNG SHA-256 was
`1b3133afdf7b5f6deec0dc51f7b2830f1bca5737bd2cc84ff610c228aa186498`.
The document used LibJS without initializing JavaScriptCore. It recorded
30 native cache hits, 1,040 compiled bodies, 214,469 compiled entries
and 7,367,767 direct native steps through shutdown. The browser and memory
guard exited zero. The browser logged one early transport diagnostic and
completed the prompt and reply. The live run is a functionality check.

## Compiled global and module reads on December 3, 2026

Commit `46f294987` uses the running realm for statically resolved global
data reads and calls. Compiled ES modules read their declarations and
live imports through the same binding coordinates and exporter slots
as the VM. The native callback returns to ordinary lookup for lexical
shadows, getters, dynamic scopes, unresolved bindings and TDZ errors.

A V `0.5.2 3c6a222` optimized no-GC fixture trained a private native cache.
Six fresh processes used the same executable and cache with Clang disabled.
Each measurement covered 60,000 iterations and verified the JavaScript
result. The control disabled direct scoped reads while retaining native
compilation and the existing lexical hint path. Both modes verified
cached native execution in a separate 600-iteration interval. The compile
and successful measurement guards exited zero. The host had 18 logical
CPUs and one-minute load 144.70. The first fixture failed to link its
synthetic module and supplied no timing result.

| Fixture | Control retired main-thread instructions | Direct reads |
| --- | ---: | ---: |
| Global read and call inside nested closures | 394,877,154, 393,503,068, 393,812,404 | 340,626,961, 340,852,045, 341,420,258 |
| Module declaration and live import | 132,940,259, 132,552,766, 132,857,154 | 80,322,541, 79,897,554, 80,325,837 |

The median component savings were **13.45%** and **39.54%**, respectively.
The native binding, global lookup and module graph suites passed with the
current V compiler in default GC, `-gc none` and `-prealloc -gc none`.
The native binding and module graph suites also passed with the staged
production allocator and a 4 MiB stress trigger. The staged V test
subcommand could not find the V source tree, so the successful retry
compiled the test binaries directly and ran them separately. The exact
upstream AST corpus passed 99 of 100 and retained its `classes.js`
mismatch.

The managed 33-unit parallel-C executable had SHA-256
`878b872b272dca5cd17816fbef03e31e773be61676410665edcc3b0de2804b76`.
The verified revision was `eb87206a5`. Its inputs included the direct
binding change and the cache persistence fix later committed as
`0ba500191`. A fresh explicit LibJS headless smoke exited zero. The
guarded cold archive replay compiled 912 bodies in eight batches and
finished the page before entering compiled functions. Two fresh revisits
with Clang disabled reopened 780 bodies each. They made 97,023 and
97,024 native entries, including 17,653 direct global reads and
160,404 direct module reads in each replay. All three browser exits and
the guard exit were zero, all PNGs matched the earlier diagnostic,
and JavaScriptCore stayed uninitialized.

### Retain verified lookup entries after a compiler failure

An early two-second sample of the preceding production build recorded
621 main-thread samples, with 113 in the ordinary native cache receipt
read path. Fresh processes reopened compiled bodies and learned the
lookup index from those receipts. A later failed compile kept their
runtime from writing any of those verified entries at shutdown.

Commit `0ba500191` keeps the compilation failure state and saves the
verified lookup index during document close. In the published
production replay, the first revisit logged a compiler failure, rendered
the matching document and persisted 780 verified entries. The next
fresh process loaded all 780 and resolved them from the index. Both
revisits used `/usr/bin/false` as the compiler. The standalone
`browserjs/native_cache_index_failure_test.v` attempt exceeded the
3 GiB compiler guard. Separate stock and staged production builds of
that standalone test reached the 12 GiB aggregate limit before
execution. The three-process production replay exercised the failure
and recovery path.

An indexed lookup experiment used the earlier production binary
`4886e5e7669c1e690caeb57f601570e83a0f15fdb08809d7b832a8199c347014`.
A training revisit with Clang enabled wrote 1,893 lookup records and
compiled 1,548 more bodies. The browser exited zero and the guard
returned 125 for remaining children. All eight subsequent diagnostic
and timed launches used the same trained cache with Clang and
bytecode-cache completion disabled, fresh profiles and empty private
HTTP caches. PNGs were byte-identical, the index file was unchanged, and
all browser and guard exits were zero. The diagnostic with the index
read-only recorded 1,902 index hits, 311,391 native entries, and 24
libraries reopened by file identity. The disabled diagnostic made
311,336 native entries with zero index hits.

| Warm lookup mode | Launch through PNG, main-process instructions |
| --- | ---: |
| Index disabled | 31,815,608,725, 31,406,720,223, 30,801,341,397 |
| Index read-only | 30,285,485,644, 30,843,619,481, 30,348,289,346 |

The read-only median was **3.37% lower**. The visits reopened 3,429–3,437
compiled bodies. One-minute load at launch was 110.93–127.88 on 18
logical CPUs. These measurements cover warm lookup modes in the older binary.

### Cold launch through PNG encoding and delivery

The seven alternating pairs used the same 33-unit production executable
and Brave 158.1.100.59. The observer pinned 1,409 inputs and retained the
same sealed archive, 1024×768 CSS viewport, 2× image, five-second
unfocused settle, author scripts and empty private per-trial caches.
OS filesystem and shader caches were retained. The launch endpoint is
native PNG encoding in Vox and CDP PNG delivery in Brave. The
verification of all 14 images and content audits exited zero, including
the two Vox captures rejected by the process-ownership audit. All 14
browser kernel exits were zero.

| Pair | Vox launch checkpoint | Brave launch interval | Vox main process | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 64,853,457,158 | 17,187,371,104–17,199,017,913 | 33,473,008,605 | 400 |
| 2 | 62,946,900,577 (ownership rejected) | 16,909,770,437–16,922,994,760 | 34,033,395,872 | 272 |
| 3 | 61,653,921,956 | 17,144,900,119–17,148,208,344 | 33,372,492,706 | 272 |
| 4 | 59,025,229,884 | 16,890,984,855–16,914,842,541 | 32,791,710,738 | 400 |
| 5 | 61,663,072,724 (ownership rejected) | 17,036,717,593–17,046,259,246 | 33,417,366,302 | 400 |
| 6 | 66,336,301,196 | 17,188,828,081–17,202,877,608 | 33,153,332,353 | 400 |
| 7 | 67,103,291,170 | 17,051,190,258–17,060,483,715 | 33,361,525,913 | 398 |

The five audited pairs had medians of **64,853,457,158** instructions for
Vox and **17,144,900,119** at Brave's lower bound. The highest audited
Vox count divided by the smallest paired Brave lower bound was **3.9727**.
The guard adopted 97 PIDs and sampled 944,652,288 bytes peak RSS. The
comparator and guard exited 1. One-minute launch loads ranged from
27.40 to 90.59 on 18 logical CPUs. Cold cohort medians were higher than
the previous audited subset. The two cohorts installed different
numbers of compiled bodies by capture and include different browser
builds, limiting attribution to an individual change.

### Live signed-out conversation

The first live visit displayed a completed, laid-out `hello` reply.
Its diagnostic looked for message-role attributes that the live page
did not use. A native view capture recorded the reply and the driver
closed the browser. The browser exited zero and the diagnostic and
guard exited 1. The corrected live audit uses the page's completion
attribute and requires a positive layout size.

The next managed 33-unit executable at verified revision `e32098c7e`
had SHA-256
`3108334d262ad10e05decf7734e0b0583a3acb7815d79c32e53d4d57b08d2181`.
A fresh signed-out profile used the saved route and the trained live
native cache. The input view typed `reply with exactly hello` and
pressed Return. The completed `hello` reply had positive layout size
and the browser wrote the document PNG. It reopened 7,047 compiled
bodies, made 1,850,057 native entries and executed 60,340,543 direct
steps, including 473,623 global reads and 3,650,182 module reads. Clang
was available and no compiler invocation completed before exit.
JavaScriptCore stayed uninitialized. The browser, driver and guard
exited zero. The startup transport diagnostic was still present.

## Lexical binding hints in compiled LibJS on December 3, 2026

Commit `3408603c0` lets compiled reads at statically resolved binding
sites reuse the bytecode executable's existing lexical coordinates.
Each coordinate stores an environment distance and a binding position.
The native callback uses the bytecode position carried by the compiled
instruction, checks the concrete environment chain and live name, and
reads the current slot. Its ordinary lookup handles changed coordinates.
The VM still handles scope hooks, uninitialized bindings and other slow
reads. The shared name check dereferences the validated slot once and
compares its UTF-16 storage directly before a content comparison.

The retained browser executable SHA-256 was
`ecbe7b2dc243ae7123510ebd180d61beea2b9052276cdd0db00db98e77fd7d3d`.
A cold archive diagnostic installed 1,422 bodies in 12 compiler
invocations. Its browser exited zero and the guard reported exit 125
with remaining children. Two fresh processes used this compiled cache
with Clang disabled. Their native execution counters recorded
107,599 and 107,660 compiled binding reads, alongside 145,617 and
145,649 native entries. Both browsers and guards exited zero.
A one-second stack sample on the earlier attach collected 437 main-thread
samples. All 11 `array__get` leaves came from layout, CSS or canvas paint,
and the collector's mark routine accounted for 38 leaves. The separate
native counters established the binding reads exercised during startup.

A same-executable `-prod -gc none` fixture trained four native bodies,
then reopened the same cache across six fresh processes with Clang
disabled. Each timed interval ran 60,000 iterations across two compiled
closures and verified return value 5,250,000. The control and candidate
used the same generated libraries, with only lexical hint reuse toggled.
All runs and both guards exited zero. One-minute launch load was 110.38
on 18 logical CPUs.

| Native closure mode | Retired main-thread instructions |
| --- | ---: |
| Control | 299,960,829, 299,347,647, 299,768,277 |
| Reused binding coordinates | 216,145,255, 216,354,237, 216,014,647 |

The change used **27.90% fewer** median instructions in this fixture.
A separate diagnostic after each interval made 3,600 compiled binding
reads. All matched the new coordinate path in candidate runs and the
control made zero hint hits.

The native binding, ordinary binding hint and binding lookup suites
passed with V `0.5.2 3c6a222`, `-enable-globals -memory-limit 10G -cc
clang`, default GC, `-gc none` and `-prealloc -gc none`. The native
binding suite also passed in the staged production runtime with
`-prealloc -gc none -d vox_js_heap` and a 4 MiB stress trigger.
The focused module coverage included live imports, re-exports, and
local binding hints in all three memory modes. All 13 focused guards
exited zero. Tests cover reused executable bodies
across distinct closures, updated values, stale or deleted slots, dynamic
scope hooks and exact budget errors. The first run of the earlier fixture
hit an undefined `eval` before compilation. The fixture now checks
that ReferenceError when the intrinsic is absent and direct evaluation
when the intrinsic is installed. The exact AST corpus passed 99 of 100
and retained the existing `classes.js` mismatch.

The managed 33-unit parallel-C executable published at verified revision
`2c0473013` had SHA-256
`8fd682f0e597e7b1d618c5ed07a0407eb9da5f360f76bd88537777298ae36df2`.
It includes the binding change and the separate fresh-cache key deferral.
Several earlier build receipts recorded successful compilation and smoke
followed by supersession after changes in shared inputs.

Explicit LibJS headless smoke exited zero. The cold diagnostic installed
1,037 bodies in nine compiler invocations before capture. It completed
startup before entering those bodies. A fresh process with Clang disabled
reopened 707 bodies and ran 90,858 native entries, 2,207,524 direct steps,
1,051,564 helper steps and 72,242 compiled binding reads. The new hint
path handled 67,349 of those reads. Both diagnostic browsers and guards
exited zero, and JavaScriptCore stayed uninitialized.

A live signed-out visit on the same executable submitted a prompt through
the native input view and displayed the completed `hello` reply. It made
181,700 native entries and 310,184 binding-hint hits. The browser and
driver exited zero, with JavaScriptCore uninitialized. The guard reported
exit 125 with a remaining background process at shutdown.

### Original capture protocol

The original seven cold pairs used the unchanged archive and 2×
reference, fresh profiles and caches and the five-second unfocused settle.
Counts start at launch and end at Vox PNG encoding or Brave CDP PNG
delivery. All 14 browser kernel statuses were zero. The separate guard
verified complete content on all 14 captures and exact pixels on all
seven Vox captures. Pairs 2, 5 and 6 failed Vox's endpoint ownership
audit. All seven Brave captures differed from the reference in 11,870
pixels within a 24×831 physical-pixel strip at the right edge. The cohort
has zero accepted pairs. The guard adopted 76 PIDs, observed peak RSS of
870,924,288 bytes and returned the comparator's exit 1. One-minute launch
loads ranged from 83.68 to 135.30 on 18 logical CPUs.

| Pair | Vox launch checkpoint | Brave launch interval, pixel rejected | Vox main process | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 56,369,362,022 | 16,448,234,795–16,457,792,185 | 33,907,161,718 | 144 |
| 2 | 60,217,099,340 (ownership rejected) | 16,087,949,027–16,096,719,736 | 34,644,191,146 | 272 |
| 3 | 61,902,820,046 | 15,845,388,663–15,845,640,546 | 34,949,683,996 | 13 |
| 4 | 61,193,215,765 | 16,346,147,413–16,376,559,511 | 35,536,562,798 | 144 |
| 5 | 61,716,795,686 (ownership rejected) | 15,757,108,195–15,763,098,541 | 35,135,656,028 | 144 |
| 6 | 57,482,979,912 (ownership rejected) | 15,776,572,608–15,783,511,850 | 34,224,841,249 | 144 |
| 7 | 58,904,063,890 | 16,840,230,547–16,847,891,030 | 34,269,584,745 | 144 |

### Explicit full-viewport capture

A separate diagnostic ran on the benchmark display and reproduced the
11,870-pixel difference with the original CDP command. The page reported
an emulated width of 1,024 CSS pixels, while
`Page.getLayoutMetrics.cssLayoutViewport.clientWidth` returned 1,012.
Adding a 1,024×768 clip alone still lost the strip. Pairing the same clip
with `captureBeyondViewport=true` captured every reference pixel.
The original capture and both diagnostic variants used the retained
reference and browser exit checks. The diagnostic guard exited zero.

Commit `c4f3e5016` applies the explicit CSS viewport rectangle to the
ChatGPT comparison and records the CDP request in its results. The
comparison continues to count until CDP delivers the 2× PNG. All 72
ChatGPT and shared observer Python tests passed under the guard.

The corrected seven-pair cohort used executable SHA-256
`6dc18dce2d17dc10fc23d6bd9a69260bb0cdeaedf26908d42877dd4f95f9b289`
from the same verified revision, build-input digest and 33-unit parallel
C mode. It kept the five-second unfocused settle and fresh profile policy.

| Pair | Vox launch checkpoint | Brave launch interval | Vox main process | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 55,150,497,824 | 16,511,911,964–16,521,576,012 | 33,031,894,488 | 272 |
| 2 | 55,535,078,285 (ownership rejected) | 16,528,707,424–16,536,156,726 | 32,879,459,599 | 144 |
| 3 | 56,070,441,837 | 16,838,535,649–16,846,174,769 | 34,073,487,221 | 272 |
| 4 | 57,721,133,100 | 17,379,728,888–17,392,756,294 | 34,131,128,386 | 272 |
| 5 | 61,361,145,421 (ownership rejected) | 16,560,140,649–16,577,639,250 | 34,555,766,311 | 272 |
| 6 | 58,366,470,430 | 17,108,520,012–17,136,112,435 | 34,240,929,435 | 272 |
| 7 | 63,325,300,251 | 16,494,177,095–16,521,971,466 | 34,200,371,606 | 143 |

All browser kernel statuses were zero. Vox's endpoint ownership audit
rejected pairs 2 and 5. A separate guard confirmed complete content
and exact pixels for all 14 captures. Its first attempt ran out of disk
space. The verification completed after retiring the finished trial
caches. For the five audited pairs, median launch counts
were **57,721,133,100** for Vox and **16,838,535,649** at Brave's lower
bound. The highest audited Vox count divided by the lowest paired Brave
lower bound was **3.8393**. The guard adopted 86 PIDs, observed peak RSS
of 871,383,040 bytes and returned the comparator's exit 1. One-minute
launch loads ranged from 37.21 to 71.52 on 18 logical CPUs. The engine
build also includes fresh-cache key deferral, and compiler progress
varied across visits. The cohort supplies no isolated page saving for
the binding change.

On that corrected-cohort executable, a fresh signed-out browser reused
1,067 bodies from the trained live cache with Clang disabled. It
submitted a prompt and displayed the completed `hello` reply with
JavaScriptCore uninitialized. It ran 241,389 native entries, 6,855,194
direct steps and 482,638 binding-hint hits. The browser and guard both
exited zero.

## Single-allocation LibJS string concatenation on December 3, 2026

Commit `36822894a` places the cell and its UTF-16 code units in the same
allocation for concatenations above the short-string cache length. The
cell layout and the native tier's UTF-16 offsets stay compatible. The
result's code-unit pointer is an interior pointer that the collector
follows when a consumer retains only the span. Binary addition and
`String.prototype.concat` use the same copying path, with their
respective empty-operand behavior. The existing source-based native cache
identity changes when the string sources change.

An archived warm profile on executable SHA-256
`ab24e26f68aacabc2d5ed4b19fc819c4f7063dc2dedc629ead7caef394b83509`
reopened 381 native bodies and executed 24,789 native entries, with
1,602,609 direct steps and 409,443 helper steps. The early four-second
stack sample recorded 1,950 main-thread samples. Of these, 1,217 had
`VM.run_executable` on the stack, 144 had it as the leaf, 84 were in the
collector's mark routine and two had `VM.concatenate_strings` on the
stack. The instrumented main thread retired 45,554,530,228 instructions
through PNG encoding. The 1,051 HTML other-task scopes accounted for
14,225,621,785 exclusive instructions, including instrumentation
overhead. The browser inherited the launcher coalition in this probe,
so only the process and thread observations are used.

A separate same-executable `-prod` fixture measured 400,000 binary
concatenations across five fixed strings, including non-ASCII and
supplementary UTF-16 data. The checksum of the resulting lengths and
boundary units was 4,636,640,000 in all six fresh processes. Launches
used control, candidate, candidate, control, control and candidate order.
The main-thread hardware counter covers the operations and checksum
accumulation with input creation outside the interval.

| Concatenation implementation | Retired instructions |
| --- | ---: |
| Two allocations | 179,040,104, 179,061,081, 179,686,555 |
| One allocation | 140,819,614, 140,795,060, 141,189,454 |

The median decreased by **21.36%** in the component fixture. The
fixture build, all processes and the measurement guard exited zero.
One-minute host load was 210.98 on 18 logical CPUs.

The focused concatenation, `String.prototype.concat`, UTF-16 storage,
native primitive and native cache revisit suites passed with V `0.5.2 3c6a222` and
`-enable-globals -memory-limit 10G -cc clang` in default GC,
`-gc none` and `-prealloc -gc none`. The concatenation suite also
passed with the staged production V runtime using
`-prealloc -gc none -d vox_js_heap` and a 4 MiB stress trigger.
All 16 focused guards exited zero. The exact upstream AST corpus
passed 99 fixtures and exited 1 on the existing `classes.js` mismatch.

Two warm controls recorded native execution counters without sampling or
load-stage tracing. With Clang and bytecode-cache completion disabled they used 30,303,521,295 and 30,505,313,473 main-process instructions
through PNG encoding. They reopened 381 and 382 bodies, ran 23,819 and
23,821 native entries, and matched every pixel of the unchanged 2×
reference. JavaScriptCore was uninitialized. Both browsers and guards
exited zero. One earlier cold training replay installed 400 bodies and
made six native entries. The browser exited zero. The observer's first
attach failed and its 1× PNG hash differed from the expected 1× hash.
That guard reported exit 125 with remaining children. The cache from
that attempt was used to isolate the later warm runs.

The same retained baseline also rendered a live signed-out prompt and the
completed `hello` reply over the saved proxy route. Native input and DOM
audits observed both rendered rows. At observation it had executed
57,980 native entries and 1,571,876 direct steps with JavaScriptCore
uninitialized. The browser exited zero. The live harness expected an
additional close-time audit after its injected driver exited directly,
and the guard returned 125 with remaining children.

The first managed build completed its 33 C units and startup smoke,
then the worker marked the result superseded because shared build inputs
had changed. The existing Sokol cache link was stale because its target
was pruned. It was refreshed to the same V header before the build.

The next managed build published a 33-unit parallel-C executable with
SHA-256 `8df516184886c18efeb9d83bb2d59054e7953647d46278e648f2bde753dfc660`
at `fe2c4f221`. It includes the string change, single-buffer executable
cache records, and batched native cache key fields. Explicit LibJS
headless smoke exited zero. All three separate 2× archive diagnostics
matched the reference pixels and content, used LibJS with JavaScriptCore
uninitialized, and had zero browser and guard exits.

| Visit | Vox main-process instructions through PNG encoding | Bodies installed or reopened | Native entries | Direct native steps |
| --- | ---: | ---: | ---: | ---: |
| Cold | 35,486,040,723 | 528 installed | 36 | 461 |
| Fresh warm 1 | 30,378,022,246 | 509 reopened | 58,320 | 2,872,382 |
| Fresh warm 2 | 30,812,885,278 | 509 reopened | 58,310 | 2,876,800 |

The cold visit invoked Clang five times. Both warm visits disabled
Clang and the bytecode completion helper, with a private copy of the
trained cache for each process. The retained warm controls and published
warm visits used different trained sets of native bodies, and the
published executable includes multiple LibJS changes. These observations
give execution coverage and the cost of each observed run.

Seven alternating cold pairs used the unchanged archive and 2×
reference, fresh browser profiles and caches, and the five-second
unfocused settle. The launch counters include Vox PNG encoding and
Brave CDP PNG delivery. The process totals below use the cumulative
launch endpoint for Vox and Brave's lower and upper capture bounds.

| Pair | Vox launch checkpoint | Brave launch interval | Vox main process | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 73,757,758,696 (ownership rejected) | 15,461,876,098–15,474,442,557 | 34,850,288,932 | 528 |
| 2 | 67,903,778,642 | 15,833,406,063–15,842,185,524 | 34,064,459,262 | 264 |
| 3 | 67,944,320,898 | 15,162,330,813–15,162,330,813 | 34,469,926,213 | 269 |
| 4 | 72,688,261,743 (ownership rejected) | 14,970,367,876–14,988,409,490 | 35,982,534,256 | 400 |
| 5 | 67,700,157,751 | 15,146,608,812–15,158,191,056 | 32,967,702,072 | 400 |
| 6 | 69,203,144,160 (ownership rejected) | 15,255,184,735–15,255,494,609 | 32,785,474,268 | 400 |
| 7 | 67,485,160,693 | 15,076,017,407–15,081,284,073 | 33,952,034,321 | 268 |

The four fully audited pairs had median launch counts of **67,801,968,196.5**
for Vox and **15,154,469,812.5** at Brave's lower bound. The highest valid
Vox count divided by the lowest paired Brave lower bound was 4.5068.
All browser kernel exits were zero, and a separate guarded check verified
all fourteen content audits and all 3,145,728 pixels per image. The
comparison guard adopted 99 PIDs, sampled peak RSS of 892,895,232 bytes
and returned the comparator's exit 1. One-minute launch loads were
68.23–90.04 on 18 logical CPUs. Completed trial caches were removed
between observations when disk space fell below 600 MiB. The last
fully audited seven-pair comparison remains 67.14 billion versus
16.02 billion, with Brave leading.

An initial postprocessing print mistakenly used the two browsers'
navigation fields and gave 67,576,815,551 and 9,356,524,789. Recomputing
from the retained cumulative launch endpoints produced the values above.
The comparator itself used launch scope throughout this cohort.

The published executable submitted a live signed-out prompt through the
native input view and displayed the completed `hello` reply. The audited
reply had a positive layout size and `data-message-complete`. LibJS
installed 1,040 bodies across nine compiler invocations and recorded
166,722 native entries and 6,519,115 direct steps. JavaScriptCore stayed
uninitialized. The browser and test driver exited zero. The guard
reported exit 125 with background processes remaining after teardown.

The shared bundle changed before the first warm live preflight, which
ended before launch. The replacement publication at the same verified
Git revision had SHA-256
`ecbe7b2dc243ae7123510ebd180d61beea2b9052276cdd0db00db98e77fd7d3d`
and contained the concatenation code. A fresh signed-out profile with a
copy of the trained native cache submitted a prompt and displayed the
completed `hello` reply. The capture and shutdown audits recorded 970
cache hits, 285,586 native entries and 11,776,108 direct steps. Clang was
disabled and JavaScriptCore stayed uninitialized. The browser and guard
both exited zero.

## Shared bulk LibJS control flow on December 3, 2026

Commit `3374e449a` shares the generated C for moves, argument reads, jumps
and no-ops in bulk native compilation. Uninitialized operands and exhausted
budgets still go through the original VM instruction. Isolated slow
instructions now share the existing fallback and redispatch by bytecode
position. Property fallbacks use a table of immutable plans and a single
callback site per function. A callback that throws or changes control flow
returns its next position to the VM. The changes apply to bulk emission.

A cold diagnostic on the retained LibJS compiler captured two adjacent
128-body ChatGPT archive batches. The browser compiled 912 bodies in eight
invocations, executed 133 native entries, matched the 1× diagnostic PNG and
exited zero under the guard. The captured C inputs had SHA-256
`70736339884952fa9d106646754168dc8a30bf5b120b140701f3ff90eb9188f9`
and `19b729a0fb5af34387b0a20a339244217485356802e435ee6b695821d6114351`.
The private native compiler wrapper used the production bulk FastISel
flags and kept these two inputs for component measurements.

Each component observation counted one Apple Clang 21.0.0 `-cc1` process from
launch through arm64 object emission and read its final instructions before
reaping it. The trials used `-O0 -std=c11 -fno-strict-aliasing`, the macOS
SDK, a 15.0 deployment target, and FastISel. Every object exported the
original 128 entry symbols. A comparison script stopped between batches
because a local variable shadowed a regular expression. The completed
first batch was retained and the second ran under a new guard.

| C variant | First batch retired instructions | Second batch retired instructions |
| --- | ---: | ---: |
| Switch control for dispatch experiments | 5,795,372,067 and 5,836,396,004 | 6,254,227,749 and 6,280,441,098 |
| Label-offset table | 6,019,739,918 and 6,040,636,092 | 6,481,698,437 and 6,497,905,451 |
| Ranged switch | 5,816,539,093 and 5,835,583,759 | 6,243,023,155 and 6,261,009,928 |
| Switch control for helper experiments | 5,850,151,256 and 5,796,193,229 | 6,230,018,153 and 6,246,770,846 |
| Shared simple operations | 5,129,143,835 and 5,127,462,168 | 5,448,439,473 and 5,455,960,121 |
| Shared isolated slow calls | 5,567,493,912 and 5,583,306,040 | 6,015,869,579 and 6,050,005,533 |
| Both changes | 4,913,631,952 and 4,919,765,508 | 5,235,926,985 and 5,233,747,798 |
| Both changes rerun for property experiment | 4,910,068,377 and 4,899,934,421 | 5,218,831,196 and 5,224,987,288 |
| Shared property dispatch added | 4,667,394,388 and 4,665,568,128 | 4,915,015,001 and 4,930,872,466 |

The move, argument, and budget helpers combined with the isolated slow
fallback saved 15.57% and 16.09% at the median. Sharing the property
fallback saved another 4.86% and 5.73% against its own control. The combined
variant used about 20–21% fewer instructions than the earlier switch
controls. Direct label-offset tables increased the counts, and ranged
switches were effectively even. Component launch loads ranged from 51.98
to 120.88 on 18 logical CPUs.

The matched warm diagnostics pinned executable SHA-256
`073c8e83563af49616ad0a70378614ad344e29cc6de60b877a958138340cb862`.
Each used a fresh copy of the trained cache with Clang and bytecode-cache
completion disabled. The only per-cohort replacements were the two
captured libraries and the digests in their receipts. All eight launches
executed LibJS with JavaScriptCore uninitialized, reopened 872–873 native
bodies, and matched PNG SHA-256
`4f70c80b06fe657e73dab9ba3e462b34e7dd516f96236a3c3b3744640207e0a5`.
The browsers and guards exited zero.

| Matched warm cohort | Variant | Vox main-process instructions through PNG encoding |
| --- | --- | ---: |
| Simple operations and isolated slow calls | Control | 33,665,202,800 and 34,400,072,575 |
| Simple operations and isolated slow calls | Shared | 33,641,277,016 and 33,381,440,914 |
| Property dispatch | Shared operations and slow calls | 35,135,024,610 and 35,353,562,186 |
| Property dispatch | Shared operations, slow calls and properties | 33,365,418,579 and 34,983,819,147 |

Both candidate medians were lower. Variation across launches and
execution generations limits page-level attribution.

A separate instrumented replay confirmed that both substituted libraries
ran the new paths. Across the two batches, the counters recorded 265,823
move-helper calls, 17,180 argument-helper calls, 48,496 calls to the jump
and no-op helper, 161,872 shared slow fallbacks and 66,015 shared property
callbacks. Diagnostic instrumentation and reporting were outside the
comparison cohort. A
separate one-second wall sample of the original cache recorded 197
main-thread marking samples out of 435. The instrumented replay counted
42,499,303,324 main-thread instructions through PNG encoding, including
14,789,142,686 exclusive instructions across 1,045 HTML other-task scopes.
The thread totals include profiling overhead.

With V `0.5.2 3c6a222` and `-enable-globals -memory-limit 10G -cc clang`,
the native slow-span, primitive operation, startup batch, disk cache
batch and property-read suites ran under default GC, `-gc none` and
`-prealloc -gc none`. All relevant focused guards exited zero. Bulk
regressions cover missing arguments, one charge per direct step,
sequential and nonsequential fallbacks, multiple property plans, getter
exceptions and exact limits. The upstream AST corpus passed 99 of 100
and retained the existing `classes.js` difference.

The published 33-unit parallel-C executable had SHA-256
`ab24e26f68aacabc2d5ed4b19fc819c4f7063dc2dedc629ead7caef394b83509`.
Its LibJS headless smoke passed. The seven alternating cold pairs used
the existing archive, unchanged 2× reference and unfocused five-second
settle with fresh profiles and native caches. The comparison counted
from launch through Vox PNG encoding or Brave CDP PNG delivery.

| Pair | Vox launch checkpoint | Brave launch interval | Vox main process | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 72,461,721,913 (ownership rejected) | 16,067,405,111–16,083,054,348 | 35,467,733,205 | 528 |
| 2 | 76,887,054,181 | 16,420,118,970–16,427,581,422 | 36,793,971,417 | 528 |
| 3 | 73,382,394,417 (ownership rejected) | 17,112,797,002–17,152,581,693 | 36,351,901,973 | 528 |
| 4 | 75,380,029,414 | 16,328,563,143–16,328,774,457 | 36,452,573,348 | 528 |
| 5 | 72,640,415,540 | 16,112,217,266–16,123,765,478 | 36,205,329,795 | 400 |
| 6 | 71,337,777,107 (ownership rejected) | 16,008,795,408–16,021,738,950 | 34,701,544,154 | 400 |
| 7 | 68,778,921,363 | 16,159,797,690–16,172,979,148 | 33,745,375,855 | 400 |

The four fully audited pairs had median launch counts of **74,010,222,477**
for Vox and **16,244,180,416.5** at Brave's lower bound. All browser kernel
exits were zero. In pairs one, three and six the observer could not match
a stable task scan to the Vox PNG endpoint. Separate guarded checks
verified the rejected captures' active LibJS, document content and all
3,145,728 pixels. The comparison guard adopted 104 PIDs, sampled
863,879,168 bytes peak RSS and returned exit 1. One-minute launch loads
ranged from 49.99 to 109.07 on 18 logical CPUs. Vox had compiled 400–528
bodies by capture. The last fully audited cohort remains at 67.14
billion versus 16.02 billion. Differences in compiler progress and host
load limit attribution across the two cohorts.

The separate cold diagnostic compiled 1,552 bodies in 13 invocations and
made 221 native entries. The fresh process with Clang disabled reopened
1,452 bodies, learned their index records and made 137,280 native entries,
5,358,020 direct steps and 1,992,962 helper steps. Both diagnostic PNGs
matched the 1× reference and both browser and guard exits were zero.

On the same published executable, a fresh live signed-out session
submitted a prompt through native key events and displayed the completed
`hello` reply. It reopened 97 native bodies and made 5,199 native
entries and 901,781 direct steps with JavaScriptCore uninitialized. The
browser and guard exited zero.

## LibJS dispatch, cache headers and frame clearing on December 3, 2026

An instrumented warm archive replay on executable
`aa617c99ca9af8b9733d4e9982406e2294326355aa77af410108a9e94d0ceca9`
reopened 544 native bodies with Clang disabled. It ran 65,978 native
entries, 2,566,209 direct steps and 1,049,710 helper steps with
JavaScriptCore uninitialized. The PNG matched the diagnostic reference.
Main-thread stage logging counted 34,955,742,526 instructions through PNG
encoding. The HTML other-task bucket accounted for 15,314,619,137 across
1,040 scopes and includes Promise microtasks and several other task sources.
A four-second wall sample from that replay recorded 2,355 main-thread
samples. Collector marking and interpreter dispatch were the largest leaves.
Forty-one of 51 samples in `CodeReader.u32` came directly from executable
decoding. Disassembly identified the return address as its first header read.

Commit `07a301b52` reads validated operands directly and adds interpreter
fast paths for reading an argument, branching on a nullish value, and
returning. The budget, empty operands, exceptions and saved program counter
remain covered. With V `0.5.2 3c6a222` and
`-enable-globals -memory-limit 10G -cc clang`, the interpreter and native
primitive tests passed in default GC, `-gc none`, `-prealloc -gc none`, and
`-gc none` with checked operands. The guard exited zero. The exact AST suite
passed 99 of 100 and exited 1 on the existing `classes.js` result.

A focused `-prod -gc none` fixture ran 225,000 calls per sample and
checked result 1,275,000. The four observations per execution mode
alternated control, candidate, candidate and control. The native paths
were compiled before the counter. Compile and runtime guards exited zero.

| Fixture path | Control retired instructions | Candidate retired instructions |
| --- | ---: | ---: |
| Interpreter | 1,049,685,711 and 1,049,307,119 | 1,001,467,657 and 1,001,447,984 |
| Native | 1,076,696,941 and 1,077,027,263 | 1,076,796,413 and 1,076,266,158 |

The interpreter fixture used 4.58% fewer median instructions. Native
runs differed by 0.03% at the median. The managed 33-unit parallel-C
executable for this change had SHA-256
`c968e0748286c2a64e066431c5f58eae6e27c1dd34413b8001b19cf7d195e46e`.
The LibJS smoke passed. A cold archive process installed 272 bodies in
three compiler invocations and executed 70 native entries. A fresh
process with Clang disabled reopened 265 bodies and executed 19,144 native
entries, 1,163,565 direct steps and 352,705 helper steps. Both processes and
guards exited zero, matched the 1× PNG and used LibJS without JavaScriptCore.

The first cold comparison passed one full pair. Brave's teardown watchdog
stopped pair two after its capture and audit. All four PNGs and content
audits matched the reference, including the rejected Brave capture in a
separate guarded check. Guard exit was 1 with 35 adopted PIDs and sampled
peak RSS of 1,017,167,872 bytes. One-minute launch loads were 191.49–206.32
on 18 logical CPUs.

| Pair | Vox launch endpoint | Brave launch interval |
| --- | ---: | ---: |
| 1 | 74,676,393,527 | 15,874,209,285–15,886,386,140 |
| 2 | 75,580,364,870 | 16,073,382,290–16,084,229,551 (kernel status 512, rejected) |

Commit `6016934eb` replaces the duplicate cache registry lookup and
three separate scalar reads with a single validated executable-header
span. A checked length and the existing payload hash protect the borrowed
cache bytes. The format is unchanged. The focused codec and cache suites
passed in default GC, `-gc none` and `-prealloc -gc none`, 78 test
executions and zero guard exits. Cases include unaligned headers,
every truncation point, incorrect reserved bits, incorrect digests and
payload corruption. The view must point into the original cache data.

A separate `-prod -gc none` experiment made 5,120,000 checked reads of
256 varied records per observation, with the same payload bytes and
checksum verification. In control, candidate, candidate, control order,
the main thread retired 2,026,719,166, 1,100,587,557, 1,100,449,212 and
2,023,697,072 instructions. The primary path used 45.66% fewer median
instructions in this component. The guard exited zero. A preliminary
build used an assertion disabled by `-prod`; the final fixture verified
the result with a conditional failure.

Commit `625e62b1e` clears bounded spans of reusable frame values in bulk.
The all-zero encoding represents JavaScript undefined. Active constants
survive recycling, and a later frame can clear them even if the logical
length has shrunk. The normal first write for the no-constants case still
honors V array storage rules. The frame clearing and context reuse tests
passed in all three GC modes with a zero guard exit. The production
disassembly confirmed the per-slot calls to `js_undefined` were removed.

The managed 33-unit parallel-C build with both changes had executable
SHA-256 `f5a0f51f057c9b042966fd45b0034b65fdd57ef2b6d882fb1f98f60c87f91b70`.
LibJS smoke passed. It installed 272 bodies in three invocations and
executed 4,507 native entries during the cold diagnostic. Its browser
exited zero and the guard exited 125 after detecting a remaining child.
A fresh process with Clang disabled reopened 265 bodies and ran 31,849
native entries, 489,085 direct steps and 312,038 helper steps. Its browser
and guard exited zero. Both images matched diagnostic PNG SHA-256
`4f70c80b06fe657e73dab9ba3e462b34e7dd516f96236a3c3b3744640207e0a5`.

Six fresh warm launches copied the same trained cache input,
SHA-256 `d2d67d84fa5a6b974f40a90e789342d6c2630555c3b4a443db7da4a95d13df73`.
Both Clang and the bytecode-cache completion helper were disabled during
this probe. Each trial reopened 544 native bodies, ran 65,975–65,997
native entries and matched the diagnostic PNG. Browser and guard exits
were zero. Main-process instructions were measured through PNG encoding.

| Build | Main-process instructions | One-minute launch loads |
| --- | ---: | ---: |
| Control `2ebde3a56` | 33,964,388,318 and 33,183,544,828 | 138.04–148.70 |
| Dispatch `07a301b52` | 34,492,330,581 and 33,903,859,245 | 210.37–212.47 |
| Cache and frames `625e62b1e` | 33,270,544,852 and 33,212,109,108 | 190.31–190.52 |

The observed combined median was 0.99% below the control. Differences in host load limit attribution across builds.
One warm-control preflight stopped before launching when the shared
executable changed. The two recorded control runs used executable
`d478bf2138bca61b209632b6a4fd2c864b76259750eac3cbabdd64721facd635`.

The combined cold comparison passed four pairs. Brave's teardown
watchdog rejected pair five, and the observer stopped the cohort there.
The four valid medians were 74,119,011,323 Vox and 16,122,271,332 Brave
lower bound. The guard returned the comparison's exit 1, adopted 82
PIDs and sampled 1,018,560,512 bytes peak RSS. A separate guarded check
confirmed the rejected Brave content and all 3,145,728 pixels. One-minute launch loads
were 37.57–122.57 on the 18 logical CPUs. Each Vox capture had compiled
400 bodies. Earlier failures remain part of the reported record.

| Pair | Vox launch endpoint | Brave launch interval |
| --- | ---: | ---: |
| 1 | 74,866,539,206 | 16,324,608,780–16,333,365,356 |
| 2 | 80,967,637,572 | 16,179,651,498–16,180,181,118 |
| 3 | 71,882,190,831 | 16,064,891,166–16,064,891,166 |
| 4 | 73,371,483,440 | 16,017,725,873–16,032,717,030 |
| 5 | 75,416,333,834 | 15,969,108,238–16,001,261,531 (kernel status 512, rejected) |

A separate live guest check on each of the two builds used the saved
proxy route and a fresh private profile. The native input view typed
`reply with exactly hello` and pressed Return only after the editor
audit reflected the prompt. The browser rendered the submitted prompt
and `hello` in visible layout boxes, with the assistant row marked
complete. Clang was disabled, the browser and guard exited zero, and
the runtime confirmed LibJS execution with JavaScriptCore uninitialized.
The dispatch build reopened 34 bodies and ran 7,493 native entries. The
cache-and-frame build reopened 31 and ran 5,647 native entries.

## Verified native cache records and Brave shutdown on December 3, 2026

The warm stack profile recorded 26 main-thread samples in native lookup
index learning, including 19 inside the second read of an on-disk receipt.
Commit `24b5f0760` retains the library name, verified digest and symbol with
the loaded entry and uses them to populate the lookup index. Replacing the
receipt after a library has loaded cannot make the index record a symbol
different from the one the VM bound. The load-workspace, native lookup index
and native cache suites passed in default GC, `-gc none` and
`-prealloc -gc none` with V `0.5.2 3c6a222`. The first runner ended after
seven successful suite executions. A fresh guarded invocation ran the
remaining two modes and rechecked the final workspace test in default GC,
with guard exit zero. The exact AST run still passed 99 of 100 and exited 1
on `classes.js`.

Commit `a65843363` applies the existing Chromium page cleanup to the
coalition-counter Brave harness. Once the PNG, instruction brackets,
content audit and ownership are recorded, the harness stops the loaded
page, disables Fetch interception, navigates it to `about:blank` and
closes the DevTools sockets. The observer still waits for the kernel exit
event and rejects an abnormal exit. The instruction endpoint stays at
Brave's PNG delivery and Vox's PNG encoding. The first observer unit-test
run lacked Pillow and had two errors. All 113 tests passed with Pillow in
a private Python 3.11 environment under the 3 GiB guard.

A diagnostic with the previous `625e62b1e` executable used the revised
observer. A one-pair preflight stopped before launching because the tool
requires at least two pairs. In the resulting two pairs the blank
document committed before shutdown, every browser exited zero, and all
content, ownership and exact pixel checks passed. The guard adopted 29
PIDs, peaked at 980,959,232 bytes sampled RSS and returned exit 1 because
this diagnostic was below the minimum acceptance sample. The host had 18
logical CPUs and one-minute launch loads of 34.73–45.30.

| Diagnostic pair | Vox launch endpoint | Brave launch interval | Vox main process |
| --- | ---: | ---: | ---: |
| 1 | 69,437,523,661 | 16,364,922,275–16,374,569,124 | 35,441,025,988 |
| 2 | 69,568,845,429 | 16,083,493,291–16,097,708,099 | 33,815,573,307 |

The managed 33-unit parallel-C build at `a65843363` had executable
SHA-256 `dfdf357792fd6a48337cb9d1ae5fac0833eca794d6c6be2b921046d432ca8ac4`.
Its explicit LibJS smoke passed. The seven-pair comparison used the
original ChatGPT archive and unchanged reference at 1024×768 CSS pixels
and 2× scale, with five seconds of unfocused settlement. Each trial used
a fresh profile and default cold caches. OS filesystem and shader caches
were retained. All fourteen browsers exited zero and passed ownership,
content and exact pixel checks. Brave completed its blank navigation
before each exit. All Vox trials executed LibJS with JavaScriptCore
uninitialized and compiled author JavaScript.

| Pair | Vox launch endpoint | Brave launch interval | Vox main process | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 77,430,029,329 | 15,790,863,237–15,803,867,573 | 35,028,548,889 | 400 |
| 2 | 71,913,578,667 | 16,201,233,671–16,224,581,737 | 33,849,227,569 | 400 |
| 3 | 67,141,616,940 | 16,006,953,568–16,021,530,595 | 33,576,925,404 | 272 |
| 4 | 70,416,183,127 | 16,019,854,512–16,020,199,109 | 33,970,938,872 | 400 |
| 5 | 63,839,301,029 | 16,363,106,862–16,372,193,152 | 34,249,818,848 | 144 |
| 6 | 66,230,261,695 | 16,291,893,279–16,297,677,403 | 32,810,324,674 | 272 |
| 7 | 67,124,044,941 | 15,965,315,705–15,966,001,810 | 34,686,882,538 | 272 |

The median was **67,141,616,940** for Vox and **16,019,854,512** for
Brave’s lower bound. The conservative highest-Vox to lowest-Brave
ratio was **4.9035**. The comparison and guard exited 1 because the
instruction target was missed. The guard adopted 105 PIDs and sampled
859,684,864 bytes peak RSS. The cohort pinned 1,409 inputs and ran at
one-minute launch loads of 17.43–35.49 on 18 logical CPUs. Upper and
lower Brave endpoints bracket CDP screenshot delivery. The exclusive
coalitions count exited helpers and exclude GPU execution and services
outside the coalition. Differences in host load and native compilation progress
limit attribution across cohorts.

The cold diagnostic installed 656 native bodies in six compiler
invocations. The initial visit finished execution before it had entered
those native bodies. A fresh process with Clang disabled reopened 628
bodies, learned 628 index mappings and executed 81,360 native entries,
2,417,283 direct steps and 925,266 helper steps. Other bodies remained
uncached, and the disabled compiler rejected their request. Both
diagnostics matched the 1× PNG and completed with zero browser and guard
exits. The separate live guest visit reopened 36 bodies and executed
822 native entries and 13,260 direct steps. It submitted the prompt
through native key events and displayed the completed `hello` reply
with JavaScriptCore uninitialized. The browser and guard exited zero.

## Direct UTF-16 name hashes on December 3, 2026

The warm stack profile sampled the array getter inside property and
binding name hashing. The 33-unit parallel-C control called it once per
code unit in both functions. Commit `81744b76a` shares a lookup hash over
the existing UTF-16 span and preserves the prior hashes for strings,
numeric names and symbols. The focused property-name, property-lookup,
binding and indexed-property suites passed in all three memory modes,
with zero guard exits. One test fixes the expected hash of a name
containing a NUL, a surrogate pair and an unpaired surrogate.

A single-unit `-prod -gc none` component performed 2,560,000 hashes
per observation and checked the accumulated result. In control,
candidate, candidate, control order, it used 405,389,532, 408,065,945,
407,464,886 and 407,622,931 retired instructions. The 0.31% median
increase was smaller than the control spread. The guard exited zero.
The component used one C unit. The production build used 33.

The managed executable had SHA-256
`b053f7c11ee8a2cae3812bd2456bcc254339db566a4104590ccb9095d7df6941`.
Its explicit LibJS smoke passed. The compiled property and binding
functions both call the shared UTF-16 loop. That loop loads code units
directly.

The cold diagnostic installed 1,040 bodies in nine compiler
invocations. The revisit with Clang disabled reopened 985 bodies, learned
985 index mappings and executed 99,796 native entries and 2,837,269
direct steps. Both passed the archived visual check and exited zero
under the guard. The live guest test submitted the prompt and rendered
the completed `hello` reply with LibJS. It reopened 61 bodies, executed
1,546 native entries and exited zero under the guard.

Six separate warm replays used copies of the identical trained cache
input `b60ac308306e4388ee0d746fbc26159ffce2468dac2b10b1f4f27e821c2811ae`.
Clang and bytecode-cache completion were disabled. Every trial reopened
628 compiled bodies, executed 81,343–81,363 native entries, matched the
diagnostic PNG and exited zero under the guard.

| Build | Main-process instructions through PNG encoding | One-minute launch loads |
| --- | ---: | ---: |
| Control `a65843363` | 27,158,751,866 and 27,978,220,370 | 111.76–125.69 |
| Direct hash `81744b76a` | 32,915,325,726 and 32,862,839,786 | 18.18–21.40 |
| Restored control `ef74ccb3b` | 33,106,808,288 and 34,395,989,331 | 18.56–20.47 |

The first observed median increased from 27,568,486,118 to 32,889,082,756
instructions, or 19.30%, and prompted a revert. The two restored
controls ran at similar host loads to the candidate and used comparable
instruction counts. The active-page VM also reported 3,178–3,385
execution generations on the high-load controls and 3,500–3,555 on the
other four runs. These observations leave the change's page-level effect
unresolved. The revert retains the already verified implementation.

The restored commit's tracked tree matches `a65843363` exactly. All
12 property and binding test executions passed again. The restored
33-unit parallel-C executable had SHA-256
`0b1a8ccbb791989099bd9a637e4c9bc7c51b7db0fa962e67ece5c55fcd76acc3`.
Its LibJS smoke and both warm replays passed under the guard.

All seven cold pairs ran with the same archive, capture boundary and
retained reference. The ownership observer rejected Vox pairs one and
four. Separate checks verified their content, active LibJS and exact PNG
pixels. Each browser kernel exit was zero. The five valid pairs had
medians of 71,173,719,014 Vox instructions and 16,242,043,936 at Brave's
lower bound. The guard adopted 101 PIDs, sampled 909,000,704 bytes peak
RSS and returned the comparison's exit 1. Launch loads were
32.33–115.14 on 18 logical CPUs.

| Pair | Vox launch checkpoint | Brave launch interval | Vox main process | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 72,842,045,441 (ownership rejected) | 16,197,913,838–16,204,709,829 | 34,934,537,640 | 400 |
| 2 | 68,448,940,069 | 16,089,099,708–16,091,024,718 | 34,152,772,016 | 272 |
| 3 | 73,267,128,690 | 16,734,823,148–16,742,730,864 | 34,418,109,606 | 400 |
| 4 | 46,362,411,501 (ownership rejected) | 16,061,072,785–16,071,675,211 | 33,073,123,932 | 0 |
| 5 | 66,574,436,748 | 16,242,043,936–16,263,562,260 | 33,607,434,463 | 400 |
| 6 | 72,844,815,627 | 16,045,659,395–16,064,289,156 | 33,256,021,231 | 400 |
| 7 | 71,173,719,014 | 16,531,372,838–16,546,613,384 | 33,299,926,040 | 400 |

## Bytecode-cache helper launch on December 3, 2026

A five-second cold ChatGPT archive profile of the `6b46994a6` executable
(`11ce444606d3c568b0bb6f0cc061428751f91cdd74512b31578d85847e20fe4f`)
recorded 2,774 main-thread samples. Within bytecode-cache helper startup,
190 samples waited for dyld while resolving the executable path, and 21
were in `fork`. The cold visit compiled and installed 912 LibJS native
bodies in eight invocations, matched the 1× diagnostic PNG, and exited
zero under the memory guard. Wall samples include time spent waiting.

Commit `6d0932508` resolves the browser's executable before document
work and starts the bytecode-cache helper with `posix_spawn`. The
producer passes its held lock to the child atomically. The child verifies
that the descriptor belongs to the cache's lock file before draining the
queue. The standalone helper command and its bounded batch refresh are
still supported.

The native handoff test passed 25 consecutive executions under the 3 GiB
guard. It checks that a failed launch leaves the producer's lock held,
that a second process cannot acquire the lock during the handoff, and
that the lock is available once the child exits. `libjs/code_cache_test.v`
passed in default GC, `-gc none`, and `-prealloc -gc none`, all with
`-enable-globals -memory-limit 10G -cc clang` and zero guard exits. The
standalone `browserjs/frontend_only_cache_test.v` run reached the 3 GiB
guard and exited 137. The exact LibJS AST corpus passed 99 of 100 with
the existing `classes.js` mismatch.

The managed 33-unit parallel-C build for `6d0932508` had executable
SHA-256 `0763c22c2cbf307e865dc66f564476d2930ef32eeb533e651520429df82f786b`.
Its explicit LibJS headless smoke passed. The five-second cold profile
recorded 2,836 main-thread samples. Thirteen were in helper startup,
including 12 in `posix_spawn`, compared with 221 in helper startup in
the earlier profile. The sampled executable-path wait was absent.
The candidate browser installed 272 native bodies in three compiler
invocations and exited zero. The guard exited 125 after detecting a
remaining child. A fresh process with Clang disabled reopened 265 native
bodies and ran 63,019 native entries, 1,333,524 direct steps and 510,364
helper steps. Both replays matched the 1× PNG and executed with
JavaScriptCore uninitialized. The warm browser and guard exited zero.
The live guest composer loaded over the saved route and executed 595
native entries from 20 reopened bodies. The browser and guard exited
zero. The existing startup transport warning recurred.

Seven cold pairs used the original archive, retained 2× reference and
launch-through-PNG scope below. All browser kernel exits were zero.
The capture observer rejected Vox pairs 2 and 6 because its stable task
scans did not match the PNG checkpoint. Separate checks matched their
content, LibJS execution and all 3,145,728 pixels. The reported native
checkpoint counts for those two captures are retained in the table.
The guard adopted 99 PIDs, sampled a peak of 1,121,992,704 bytes and
returned the comparison's exit 1. One-minute launch loads were
43.56–167.12 on 18 logical CPUs.

| Pair | Vox launch checkpoint | Brave launch interval | Vox main process | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 78,855,476,030 | 45,405,960,982–45,468,188,344 | 34,416,995,592 | 399 |
| 2 | 74,505,725,132 (ownership rejected) | 16,048,704,645–16,049,288,561 | 33,735,916,620 | 270 |
| 3 | 72,309,309,084 | 16,129,642,306–16,135,556,783 | 33,785,016,505 | 272 |
| 4 | 82,035,694,624 | 15,828,044,918–15,843,280,770 | 35,127,761,178 | 400 |
| 5 | 75,529,833,120 | 15,903,885,223–15,919,495,012 | 34,968,342,231 | 400 |
| 6 | 72,075,264,472 (ownership rejected) | 16,114,217,878–16,136,990,987 | 33,945,612,774 | 400 |
| 7 | 72,641,589,866 | 15,781,313,708–15,792,518,859 | 34,266,581,852 | 400 |

The five fully audited pairs, retaining Brave's first-launch outlier,
had medians of **75,529,833,120** for Vox and **15,903,885,223** at
Brave's lower bound. The ownership failures invalidated acceptance.
The wall profiles identify the removed wait. Variation in host load and
completed compiler work limits cross-build CPU attribution.

## Reusing decoded LibJS module text on December 3, 2026

Commit `ad0385406` passes the decoded response text retained by the
LibJS background parser to HTML when module fetching resumes. HTML
still uses the response URL, status, MIME and cache metadata. Fetches
without background results use the raw body. If a background parser
reports a syntax diagnostic the main thread can retry parsing from the
same decoded text.

The focused HTML regression covers both consumed-body forms with a
UTF-8 BOM, an invalid byte, static requests and a redirect base URL.
The standalone run and a single-test `-gc none -no-parallel` run both
reached the 3 GiB guard during compilation and exited 137. The standalone
UTF-8 whole-input test passed under that guard. A separate sealed browser
fixture exercises a BOM-prefixed module, replacement of an invalid
source byte, a static re-export and a dynamic import. The `6d0932508`
control reached its JavaScript readiness marker and executed all four
modules via LibJS with four background parses. JavaScriptCore stayed
uninitialized.

A separate instrumented warm archive visit on `6d0932508` retired
33,117,480,186 main-thread instructions through PNG encoding. The
`html_other_task` scope, which includes microtasks, accounted for
14,435,550,641 exclusive instructions across 1,041 calls. The explicit
LibJS module frontend scope accounted for 153,084,973 exclusive
instructions across 263 calls. The browser and guard exited zero. The
totals include scope logging. `html_other_task` covers several task
sources, including the Promise microtasks.

The managed 33-unit parallel-C executable for `ad0385406` had SHA-256
`aa617c99ca9af8b9733d4e9982406e2294326355aa77af410108a9e94d0ceca9`.
The LibJS headless smoke passed. The sealed fixture reached its JavaScript
readiness marker, completed four modules through the background parser,
and compiled six native bodies with JavaScriptCore uninitialized. The
control and candidate PNGs had the same SHA-256
`5bdd144c462bbce5d1d8f623c6c02384c6b539591a2530b5bb64aa9b8ed96abe`.
The guard and browser both exited zero.

The cold ChatGPT diagnostic performed 258 background parses and
installed 905 bodies in eight compiler invocations before the capture.
The fresh revisit with Clang disabled reopened 925 bodies, made 97,082
native entries, and executed 3,621,440 direct steps and 1,340,420
helper steps. Both used LibJS with JavaScriptCore uninitialized and
matched the 1× diagnostic PNG. Both browser and guard exits were zero.
The live guest composer loaded over the saved route and ran 1,486 native
entries from 58 reopened bodies. The browser and guard exited zero.
The startup transport warning recurred. Live validation covered loading
and composer visibility.

All seven alternating cold pairs passed the same launch-through-PNG
ownership, content and exact pixel checks. Every browser kernel exit
was zero. The guard adopted 101 PIDs, measured 942,981,120 bytes of
peak RSS and returned the comparison's exit 1 for the missed target.
One-minute launch loads were 18.86–45.38 on 18 logical CPUs.

| Pair | Vox launch instructions | Brave launch interval | Vox main process | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 70,895,018,213 | 15,362,403,833–15,362,431,380 | 33,677,371,825 | 272 |
| 2 | 78,254,644,699 | 15,123,599,433–15,144,209,904 | 34,318,735,854 | 400 |
| 3 | 79,366,165,839 | 14,884,349,273–14,898,134,745 | 33,857,780,128 | 400 |
| 4 | 73,504,558,699 | 14,962,152,056–14,986,334,150 | 33,721,755,300 | 272 |
| 5 | 72,088,883,551 | 14,981,466,926–14,999,139,796 | 33,690,462,225 | 400 |
| 6 | 79,339,310,881 | 14,988,096,508–15,008,145,444 | 34,023,108,875 | 400 |
| 7 | 76,232,548,573 | 15,124,079,382–15,140,329,961 | 34,426,906,225 | 400 |

The medians were **76,232,548,573** for Vox and **14,988,096,508**
for Brave's lower bound. The conservative ratio was **5.3322**. Vox's
main-process median was 33,857,780,128. Host load and compiler progress
varied across builds, so the cohorts establish the current benchmark
result and the remaining gap, with no isolated estimate for reuse of
the decoded text.

## Bulk FastISel and module import lookup on December 2–3, 2026

Commit `f39a07f14` enables LLVM FastISel for bulk `-O0` LibJS native
compilation with system Clang on Apple silicon. Small startup batches
still use `-O2`. The bulk object key accounts for the selector flags.
Existing native entries remain usable because the generated ABI is unchanged.

Apple Clang 21.0.0 and the macOS 27.2 SDK compiled the same generated
2,062,288-byte C input in both orders. Its SHA-256 was
`4a3741d8cf46d2829ec25c3b9bb16331e13fa526963e1c501ecf23fc44a65ccd`.
Both forms emitted all 128 entry symbols. One-minute host loads were
62.34–70.84 on 18 logical CPUs. The compiler, training browser and memory
guard all exited zero.

| Instruction selector | Retired instructions through object emission | Object bytes |
| --- | ---: | ---: |
| Apple Clang default | 9,594,144,513 and 9,577,973,790 | 1,675,160 |
| FastISel | 6,316,878,945 and 6,334,343,600 | 1,634,136 |

FastISel retired **34.0% fewer** compiler instructions at the median.
Four fresh browser launches alternated copies of the same native cache,
swapping just the recorded 128-body library and leaving the 16-body
startup library unchanged. All reopened 144 bodies with Clang disabled,
made 55,793–55,805 native entries and matched the 1× diagnostic PNG
`4f70c80b06fe657e73dab9ba3e462b34e7dd516f96236a3c3b3744640207e0a5`.
JavaScriptCore stayed uninitialized. Launch-to-PNG main-process counts
were 29,219,864,127 and 29,789,397,377 for the default selector and
29,702,596,943 and 29,370,786,751 for FastISel. The 0.11% median increase
was smaller than trial variation. One-minute launch loads were 56.22–62.53.
All browser and guard exits were zero. The instrumented diagnostic covers
the cached subset and its main-process counter excludes compiler work.

The 33-unit parallel-C Vox executable for `f39a07f14` had SHA-256
`1ce96f9b5741777a655ecd31e92726d8170340197c33bdf61462e536c7d7415a`.
It passed `--headless-smoke --js-engine=libjs`. The cold production
diagnostic installed 1,165 bodies in ten compiler invocations before
capture. A fresh process with Clang disabled reopened 1,092 bodies and
ran 127,489 native entries, 2,895,552 direct steps and 1,227,305 helper
steps. Both diagnostics matched the 1× PNG and exited zero under the
guard. The live signed-out composer also loaded over the saved route,
reused 61 compiled bodies and ran 910 native entries. The browser and
guard exited zero. The startup transport warning recurred.

The seven-pair comparison used Brave `158.1.100.59`, executable SHA-256
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`.
Both browsers started fresh with empty private caches, the original
archived author scripts, an unfocused 1024×768 CSS viewport at 2×, and a
five-second settle. OS filesystem and shader caches were retained.
The archive manifest and retained PNG SHA-256 values were
`7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`
and `6e81a153394cf640168483ae1979025df0271c4886a6f44e83792d548106028e`.
The exclusive coalition counters included owned browser helpers and
ended at Vox's PNG encoding and Brave's CDP screenshot receipt. The
content audit and teardown followed the measurement. Every browser
exited zero and passed ownership, content and exact pixel checks against
the retained 2× reference. The ownership scans verified live Clang
processes using the FastISel flags. The guard adopted 117 PIDs, sampled a peak
869,662,720 bytes of RSS and returned the comparator's 1 for a missed
performance target. One-minute launch loads were 13.06–44.24.

| Pair | Vox launch instructions | Brave launch interval | Vox main process | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 80,602,168,172 | 15,943,632,220–15,956,397,957 | 37,395,283,382 | 528 |
| 2 | 84,788,168,047 | 15,887,796,568–15,901,660,200 | 37,404,995,359 | 528 |
| 3 | 84,125,976,468 | 15,893,957,717–15,909,109,123 | 37,151,814,497 | 528 |
| 4 | 82,572,607,517 | 16,066,050,829–16,078,395,412 | 38,963,703,951 | 528 |
| 5 | 83,446,087,178 | 15,996,502,382–16,027,308,232 | 37,871,381,264 | 656 |
| 6 | 80,719,570,053 | 16,045,603,257–16,061,690,265 | 37,028,110,505 | 528 |
| 7 | 81,377,078,020 | 16,010,100,967–16,014,880,835 | 37,228,143,748 | 656 |

The medians were **82,572,607,517** for Vox and **15,996,502,382** for
Brave's lower bound. The conservative ratio was **5.3367**. The prior
cohort compiled fewer bodies per launch, so the paired-batch diagnostic
isolates the compiler saving more closely than the two cold cohorts do.

A separate seven-second warm stack sample of the older `77f3fedd0`
executable completed with the same 1× PNG and zero browser and guard
exits. On the main thread, 1,197 of 4,004 samples sat in
`mach_msg2_trap`, 269 in `GC_mark_from` and 155 in `VM.run_executable`.
Import-name comparisons appeared repeatedly beneath
`ModuleEnvironment.has_binding` and `set_mutable_binding`.

Commit `551f6f1c9` indexes the immutable names in module environments
with eight or more named imports. Exact names still resolve on a hash
collision. The original import positions and live exporter lookups
remain authoritative. A guarded synthetic test used 64 imports and
384,000 lookups per trial, half absent and half present with distinct
UTF-16 storage. Comparing the same production-optimized test process
with and without the populated index gave 570,066,444 and 570,150,011
instructions for scans and 32,745,593 and 32,745,490 for the index, a
**94.3%** median reduction for the isolated lookup workload.

The 33-unit parallel-C production bundle for `551f6f1c9` had executable
SHA-256 `638aee122ee00c24eef97fcf4a8bf47e2510123d32692efee16492b15d2b9404`
and passed `--headless-smoke --js-engine=libjs`. Seven fresh cold pairs
used the same Brave and archive inputs, cache policy and capture scope.
All browser exits were zero and all pairs passed the ownership, content
and pixel checks. The guard adopted 116 PIDs and observed peak RSS of
985,989,120 bytes. Its exit was the comparator's 1 for a missed target.
One-minute launch loads were 10.44–72.35 on 18 logical CPUs.

| Pair | Vox launch instructions | Brave launch interval | Vox main process | Vox compiled bodies |
| --- | ---: | ---: | ---: | ---: |
| 1 | 77,540,711,130 | 15,856,576,891–15,884,906,101 | 35,883,596,413 | 268 |
| 2 | 87,972,461,776 | 15,783,136,025–15,791,311,002 | 36,244,398,035 | 527 |
| 3 | 81,338,015,244 | 15,996,831,965–16,017,020,864 | 35,523,254,097 | 528 |
| 4 | 88,988,620,390 | 15,952,839,245–15,961,053,258 | 36,104,674,204 | 649 |
| 5 | 80,860,532,084 | 15,881,327,007–15,895,707,287 | 35,534,772,450 | 528 |
| 6 | 74,746,742,570 | 16,022,737,765–16,033,135,031 | 36,740,062,197 | 271 |
| 7 | 73,934,889,807 | 15,958,241,311–15,958,894,787 | 35,439,096,048 | 272 |

The medians were **80,860,532,084** for Vox and **15,952,839,245** for
Brave's lower bound, with a conservative ratio of **5.6382**. The median
Vox main-process count fell from 37,395,283,382 to 35,883,596,413 across
the two cohorts. Compiler progress and host load varied between cohorts,
so this comparison does not isolate the import index's browser-wide saving.
The faster-than-Brave target remains open.

The indexed build's cold diagnostic installed 910 bodies in eight
invocations. A fresh process reopened 880 with Clang disabled, ran
103,091 native entries, 3,491,200 direct steps and 1,383,374 helper steps,
and matched the 1× diagnostic PNG. The native cache ABI was
`6ea6976097cd1c21167c831aef5b029e63ed9276d396f77a5c0e2b79ac674ea6`.
Both browsers and guards exited zero.
The same executable opened the live signed-out composer over the saved
route. It reopened 56 compiled bodies and ran 1,494 native entries with
JavaScriptCore uninitialized. The browser and guard exited zero. The
startup transport warning recurred. The live check covered page load
and composer visibility.

Six further warm diagnostics reopened copies of the indexed build's
same trained cache. These changed only the collection thresholds. The
main-process count ended at PNG encoding and included diagnostics.
All six reused 880 native bodies, ran 103,077–103,097 native entries,
matched the 1× diagnostic PNG and exited zero under the guard. The guard
sampled a peak 1,127,858,176 bytes of aggregate RSS. One-minute launch
loads ranged from 42.97 to 61.90. An earlier pilot opened 880 bodies and
retired 29,511,893,789 instructions, but the harness exited 1 because it
expected more than 1,000 hits. The six-run sequence corrected that
check before collecting a complete set.

| Visit | Task and allocation thresholds, MiB | Main-process instructions | Collections | Heap bytes at capture |
| --- | --- | ---: | ---: | ---: |
| 1 | Adaptive defaults | 29,109,609,003 | 12 | 175,292,416 |
| 2 | 128 and 256 | 28,388,763,925 | 7 | 198,197,248 |
| 3 | 256 and 512 | 28,205,537,226 | 4 | 221,216,768 |
| 4 | 256 and 512 | 27,863,247,931 | 4 | 206,798,848 |
| 5 | 128 and 256 | 28,291,699,933 | 7 | 196,526,080 |
| 6 | Adaptive defaults | 28,057,189,469 | 11 | 172,392,448 |

The overrides reduced the median by 0.85% and 1.92%, respectively, and
increased heap bytes at capture. The adaptive defaults stay in use.
This diagnostic exposed negative mapped values. The underlying Boehm
heap size already excludes unmapped pages, and Vox's audit had
subtracted them again. Earlier mapped-byte figures in this report used
the affected counter. The heap sizes in the thresholds table use the
separate counter for live and not yet collected objects.
Commit `6b46994a6` corrects the mapped statistic. The focused test
forces an unmap and compares Vox's count to the collector's mapped
size. The default V check and the staged `-prealloc -gc none -d
vox_js_heap` trigger and LibJS collection tests exited zero under
their 3 GiB guards. The published executable SHA-256 was
`11ce444606d3c568b0bb6f0cc061428751f91cdd74512b31578d85847e20fe4f`.
Its fresh guarded replay reported 223,281,152 mapped bytes and
221,904,896 bytes in live or not yet collected objects. It made
103,099 native entries and matched the 1× diagnostic PNG. The browser
and guard exited zero.

Focused native startup and resume, module graph, and import collision
checks passed with V `0.5.2 3c6a222` using `-enable-globals -memory-limit
10G -cc clang` in default GC, `-gc none`, and `-prealloc -gc none`. All
focused guards exited zero. The comparison driver's 28 Python tests
passed, including the exact bulk compiler command ownership check.
The exact `tools/libjs_ast_corpus.v --all` run at each change passed
99 of 100 fixtures, with the existing `classes.js` mismatch.

## Collector allocation and trigger diagnostics on December 2, 2026

Commit `d6ab959d5` tested preserving pointer-free allocations when the staged V
runtime routes them to the production collector. This covers V's explicit
`malloc_noscan` and `vcalloc_noscan` entry points and string byte storage.
Ordinary blocks remain scanned. Pointer-free blocks stay collectible,
count toward the same triggers, and retain any document arena owner.

The staging and restaging tests passed with V `0.5.2 3c6a222` and
`-enable-globals -memory-limit 10G -cc clang`. The actual staged V
runtime passed the allocation-kind, retained-scope, and LibJS collection
tests with `-prealloc -gc none -d vox_js_heap`. The LibJS collection test
also passed with a 4 MiB stress trigger. Concatenation and native primitive
tests passed with default GC and `-gc none`. All focused guards exited
zero.

Before that change, the published `d3fd90731` executable had SHA-256
`a1e6dd74cfbd8959a2c44c0240e18ccde3ecfca267920e511faee11e04800c13`.
It trained 1,168 native bodies across ten compiler invocations. Six
fresh launches used separate copies of that same cache, empty private
HTTP caches and `/usr/bin/false` for Clang. Launch-to-PNG main-process
instructions were collected in a separate instrumented diagnostic.
All visits hit 1,092–1,093 native bodies and made 126,506–126,531
native entries with JavaScriptCore uninitialized. The unchanged PNG had
SHA-256 `4f70c80b06fe657e73dab9ba3e462b34e7dd516f96236a3c3b3744640207e0a5`.
All browser and guard exits were zero. One-minute launch loads were
9.32–11.12 on 18 logical CPUs.

| Visit | Task and allocation thresholds, MiB | Main-process instructions | Collections | Heap bytes at capture | Mapped heap bytes at capture |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | 16 and 64 | 32,076,164,310 | 22 | 162,611,200 | 112,443,392 |
| 2 | 32 and 128 | 31,389,621,844 | 13 | 190,332,928 | 78,675,968 |
| 3 | 64 and 128 | 30,588,543,860 | 10 | 185,466,880 | 95,698,944 |
| 4 | 64 and 128 | 30,118,162,626 | 10 | 194,723,840 | 106,053,632 |
| 5 | 32 and 128 | 30,622,846,592 | 13 | 190,201,856 | 72,302,592 |
| 6 | 16 and 64 | 33,369,593,631 | 23 | 164,544,512 | 130,482,176 |

The 64/128 MiB override reduced median main-process instructions by
**7.24%** and the collection count by over half. The collector reported
about 21–32 MiB more heap bytes at capture in those visits. The
measurements describe a startup component and include the effects of
having allocated more bytes since the last collection.

Four cold main-process diagnostics used the same executable, fresh
caches and a wrapper that compiled at most two native batches per visit.
No compiled entries ran before capture in these four launches. All
browsers and the guard exited zero, and their PNGs matched the warm
diagnostic reference. One-minute launch loads were 15.93–19.24.

| Visit | Task and allocation thresholds, MiB | Main-process instructions | Collections | Compiled bodies | Heap bytes at capture |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | 16 and 64 | 39,448,125,610 | 22 | 144 | 189,939,712 |
| 2 | 64 and 128 | 36,375,681,908 | 12 | 144 | 221,462,528 |
| 3 | 64 and 128 | 36,809,831,808 | 12 | 141 | 223,019,008 |
| 4 | 16 and 64 | 38,996,850,593 | 23 | 144 | 188,432,384 |

The median component cost fell by **6.70%**. At capture the higher
thresholds added 30–33 MiB of reported heap bytes. Mapped heap bytes
ranged from 155,713,536 to 159,252,480, compared with 167,854,080 to
173,522,944 under the original thresholds.

The no-scan experiment's production executable at `d6ab959d5` had
SHA-256 `af7d1d3fe0e2fa9f2ca25fe306f6ed86ec25300a55949dbe5d3e3a37f7990d52`.
It passed the LibJS smoke. Alternating the collector mode within that
same executable gave main-process counts of 41,793,209,724 and
40,574,696,624 with scanning forced and 41,430,911,473 and 42,216,589,998
with no-scan buffers. All four fresh runs reopened the same training
cache, executed 126,505–126,530 native entries, and matched the PNG.
All browser and guard exits were zero. The no-scan mode used **1.55%**
more median instructions at one-minute loads of 23.16–29.64. The
experiment was reverted in `dbd2cd901`.

Commit `18ccf9cb7` adjusts the default growth thresholds after each
collection based on the live heap. The task trigger starts at 16 MiB,
with a 64 MiB maximum. The allocation trigger starts at 64 MiB, with
a 128 MiB maximum. Explicit threshold settings still take precedence.
The staged V tests covered a small heap collecting at 16 MiB, a retained
48 MiB buffer sustaining a 64 MiB task trigger, preservation of that
buffer through collection, retained-scope ownership, and LibJS collection
under both the production policy and a 4 MiB stress override. Their
guard exited zero. The exact AST corpus passed 99 of 100, with the
existing `classes.js` mismatch.

The managed 33-unit parallel-C bundle used for the warm comparison had
SHA-256 `bdf97c186d7fcaa8640a5461f6a5255426d32186a986b88a6cf583b612307841`.
Although the request was filed at `dbd2cd901`, the source inventory and
the verified inputs at publication contained `18ccf9cb7`'s collector.
The explicit LibJS production smoke passed. In the four warm runs,
environment thresholds forced the old policy on the fixed visits. All
four reused separate copies of the same trained cache, with 1,093 hits
and 126,504–126,551 native entries, and matched the diagnostic PNG. The
browsers and memory guard exited zero. Other compiler jobs contended for
the 18-CPU host, with one-minute loads of 225.15–232.42 at launch.

| Visit | Policy | Main-process instructions | Collections | Heap bytes at capture | Mapped heap bytes at capture |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | Fixed | 39,114,004,868 | 22 | 192,069,632 | 184,418,304 |
| 2 | Adaptive | 36,385,383,626 | 12 | 225,034,240 | 158,859,264 |
| 3 | Adaptive | 36,810,674,518 | 12 | 221,855,744 | 156,303,360 |
| 4 | Fixed | 39,074,735,124 | 23 | 188,104,704 | 180,682,752 |

Median main-process instructions fell by **6.39%**. The adaptive visits
had 28–35 MiB more reported heap bytes at capture, and mapped heap bytes
were about 21–27 MiB lower. These are endpoint observations on the archived
load. The collector growth limits apply between collections.

The initial default-cache comparison retained the original archive,
five-second settle, viewport, exact reference and 1,409 pinned inputs.
The capture observer accepted ownership, content and pixels in the first
five pairs. The run was interrupted during Brave's turn in pair six.
The guard's final report was empty, so the five observed pairs give an
incomplete comparison with no verified guard exit or RSS summary.

| Pair | Vox launch instructions | Brave launch interval |
| --- | ---: | ---: |
| 1 | 75,746,501,204 | 16,135,939,550–16,240,614,465 |
| 2 | 71,580,359,718 | 15,955,814,411–15,965,429,103 |
| 3 | 71,269,687,005 | 16,150,641,624–16,160,823,951 |
| 4 | 73,246,309,511 | 16,139,522,718–16,154,617,265 |
| 5 | 77,301,894,998 | 16,390,358,478–16,397,761,171 |

The observed medians were 73,246,309,511 for Vox and 16,139,522,718
for Brave's lower bound. Each accepted Vox capture reported 12
collections. Vox's main process alone used 36,812,819,203–37,688,370,502
instructions. The one-minute launch loads ranged from 224.11 to 250.80
on 18 logical CPUs.

The same executable opened the live signed-out composer in a fresh
profile over the saved route. It hit 63 native bodies and made 956
native entries with JavaScriptCore uninitialized. The browser and guard
exited zero. The existing startup transport warning recurred.

A separate instrumented archive revisit reported 41,032,757,354
main-thread instructions, including 18,691,706,541 exclusive instructions
in 1,044 `html_other_task` scopes. It made 126,507 native entries and
2,423,687 direct steps, matched the diagnostic PNG, and exited normally
under the guard. The external stack sampler timed out during symbol
processing. The task-stage breakdown includes profiling overhead and
does not isolate Promise work from other callbacks.

Commit `b998c741f` extends the collected scope to the full lifetime of a
host-scheduled LibJS Promise job. Settlement, thenable handling, and
native-only jobs can allocate before or after any nested bytecode entry.
The outer job now keeps those allocations in the collected heap.

The Promise job tests passed with default GC, `-gc none`, and the staged
`-prealloc -gc none -d vox_js_heap` runtime with and without a 4 KiB stress
override. They check that the original budget is restored, that native
job results reside in the collected heap, and that returned and thrown
values remain live after collection. An initial run exposed a stale
test fixture capturing the address of the VM pointer. The generated C
showed that the production budget remained active during the callback.
The fixture now captures the VM pointer directly.
The exact AST run again passed 99 of 100 with the existing `classes.js`
mismatch.

The 33-unit parallel-C production executable at `b998c741f` had SHA-256
`a9ce2a1e9166e6f3105fd12424a77bf5da6d9e06398e12f75bae11670b0ea1d8`.
It passed the LibJS headless smoke. A fresh archive process with Clang
disabled reused 1,093 compiled bodies and made 126,527 native entries,
2,423,145 direct steps and 1,018,328 helper steps. It matched the diagnostic
PNG with JavaScriptCore uninitialized. The browser and guard exited zero.
This visit measured 37,909,781,049 main-process instructions and 13
collections. It had uncached bodies outside the trained subset.

The subsequent seven-pair comparison ran the original archive with
`tools/chatgpt_browser_instructions.py --vox-js-engine libjs --unfocused
--repeat 7`, the same pinned references, default cold caches and five
seconds of settle. All fourteen browsers exited zero and passed
ownership, content and exact pixel checks. The memory guard adopted 118
PIDs and reported 861,962,240 bytes peak sampled RSS. It exited 1 because
the comparison missed its instruction goal.

| Pair | Vox launch instructions | Brave launch interval |
| --- | ---: | ---: |
| 1 | 86,723,466,438 | 15,900,439,041–15,923,246,048 |
| 2 | 86,456,592,375 | 15,932,371,932–15,945,115,666 |
| 3 | 84,708,008,335 | 15,815,888,978–15,852,399,643 |
| 4 | 90,719,286,038 | 15,894,547,656–15,908,812,804 |
| 5 | 86,501,989,157 | 16,038,830,056–16,052,092,611 |
| 6 | 89,759,510,482 | 15,854,230,084–15,890,607,093 |
| 7 | 80,647,409,955 | 15,900,922,206–15,940,753,564 |

The medians were **86,501,989,157** for Vox and **15,900,439,041** for
Brave's lower bound. The conservative ratio was **5.7360**. Vox's main
process alone used 36,182,276,914–37,338,555,647 instructions. Vox collected
11–12 times per capture and installed 397–528 native bodies. One-minute
launch loads ranged from 14.46 to 65.69 on 18 logical CPUs. The earlier
partial cohort ran at higher load and installed 140–272 bodies. The
whole-page counts do not isolate either the adaptive policy or the
Promise job scope change. The faster-than-Brave target remains open.

The live signed-out composer loaded in a fresh process over the saved
route. It reused 63 compiled bodies, made 959 native entries with
JavaScriptCore uninitialized, and exited zero under the guard. The
startup transport warning recurred. This check covered page load and
composer visibility.

A separate one-second warm archive sample began 350 ms after launch. On
the main thread, `array__get` accounted for 47 leaf samples spread across
the interpreter and host code, `VM.run_executable` for 43, and
`GC_mark_from` for 23, out of 642 samples. The profile hit 1,093 compiled
bodies, made 126,530 native entries, and matched the diagnostic PNG.
The browser and guard exited zero.

On the same `b998c741f` executable, a second alternating warm comparison
verified both collector policies with the same cache and PNG reference.
All four browsers and the guard exited zero. Each visit reopened
1,092–1,093 compiled bodies and made 124,554–126,531 native entries.
One-minute launch loads were 8.92–15.81.

| Visit | Policy | Main-process instructions | Collections | Heap bytes at capture | Mapped heap bytes at capture |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | Fixed | 33,259,600,679 | 24 | 165,871,616 | 126,173,184 |
| 2 | Adaptive | 30,113,840,202 | 11 | 176,340,992 | 32,653,312 |
| 3 | Adaptive | 30,652,545,589 | 11 | 193,576,960 | 84,557,824 |
| 4 | Fixed | 33,175,955,707 | 24 | 163,643,392 | 112,410,624 |

The adaptive policy reduced median main-process instructions by **8.53%**
in this cohort. Both comparisons used compiler-disabled warm revisits
with LibJS native execution counters enabled.

## Shared LibJS truthiness checks on December 2, 2026

Generated native branches and logical negation now use one truthiness
helper. It examines the value representation once and decodes a double
at most once. BigInt and empty values take the VM path before the fast
step can consume the instruction budget.

On a 128-body archive batch captured from the `ba24cf574` build,
the prototype replaced 647 copies of the truthiness expression. Apple
Clang 21.0.0 compiled both inputs using `-cc1 -O0 -std=c11
-fno-strict-aliasing` and the macOS 27.2 SDK, emitting all 128 entry
symbols in each of four runs. Control and candidate input hashes were
`9ed327be99393d0a277f93f2912a20e6522502ec403ded2ad2e988cc8cf5c440`
and `9d2ca7c381aa779aaf55ab48623240aa53fb03021fe13f8c44907d0fdf48a3af`.
One-minute load ranged from 94.33 to 96.27 on 18 logical CPUs. The
browser, compiler and memory guard exited zero.

| C form | Retired compiler instructions | Source bytes | Object bytes |
| --- | ---: | ---: | ---: |
| Repeated expressions | 8,283,508,841 and 8,308,578,729 | 1,564,073 | 1,397,208 |
| Shared helper | 6,817,701,009 and 6,802,292,302 | 1,448,276 | 1,179,056 |

The median compiler instruction count fell by **17.91%**. Four fresh
revisits used the same browser binary, cache receipts and startup library,
alternating the two forms of the bulk library with the compiler disabled.
Every revisit hit 143 native bodies, made 78,860–78,880 native entries,
and matched diagnostic PNG SHA-256
`4f70c80b06fe657e73dab9ba3e462b34e7dd516f96236a3c3b3744640207e0a5`.
All browsers and the 12 GiB guard exited zero. The cached subset did
not cover every discovered body. The two control visits retired
30,993,759,368 and 30,764,873,478 main-process instructions through PNG
encoding. The two prototype visits retired 31,211,406,884 and
30,502,052,860. The medians differed by **0.07%**, within the observed
run variation at launch loads of 76.01–87.00.

Commit `d00090d84` passed the primitive-operation, helper-span and
native-code cache tests with V `0.5.2 3c6a222` and `-enable-globals
-memory-limit 10G -cc clang` in default GC, `-gc none`, and
`-prealloc -gc none`. The 3 GiB guard exited zero. The separate exact
AST check again passed 99 of 100 and exited 1 on `classes.js`.

An instrumented early follow-up used the earlier `ba24cf574` executable
and the control native cache. It recorded 37,477,521,301 main-thread
instructions through PNG encoding. Across 1,043 calls, the exclusive
`html_other_task` bucket accounted for 17,899,301,489 of those instructions.
Five individual tasks made up 67.1% of that bucket.
The visit reopened 143 bodies and executed 78,876 native entries and
887,049 direct steps with JavaScriptCore uninitialized. The PNG matched,
both the browser and the guard exited zero, and the trace ran during a
background production build. These counters include profiling overhead.
The task bucket covers both VM work and host callbacks.

The 33-unit parallel-C build at `d00090d84` had executable SHA-256
`b505f33dbe6415a05b8f0926abcc675227a76c2bfd2acffe0e502e134cf6b08c`
and LibJS native ABI
`2b580697cee6b570570982f840d98b269057bb6433d6235d29ebee10602e03f6`.
Its explicit LibJS headless smoke passed. The cold diagnostic compiled
272 bodies before capture and exited zero. The guard exited 125 after
detecting a remaining descendant at teardown. The fresh process with
Clang disabled reopened 265 bodies and ran 62,797 native entries,
1,264,753 direct steps and 540,294 helper steps. That browser and guard
exited zero. Both visits matched the diagnostic PNG and recorded LibJS
execution with JavaScriptCore uninitialized.

The production comparison ran `tools/chatgpt_browser_instructions.py
--vox-js-engine libjs --unfocused --repeat 7` with the same pinned
archive, default cold caches, five-second settle, exact pixel reference,
and launch-through-PNG instruction endpoint used below. All fourteen
browsers exited zero and passed ownership, content and exact pixel
checks. LibJS executed on every Vox capture with JavaScriptCore
uninitialized. The guard adopted 96 PIDs and sampled 840,368,128 bytes
peak RSS. It exited 1 because the comparison missed the instruction goal.

| Pair | Vox launch instructions | Brave launch interval |
| --- | ---: | ---: |
| 1 | 79,424,200,972 | 15,967,852,773–15,967,872,850 |
| 2 | 80,122,966,606 | 15,908,954,759–15,917,874,746 |
| 3 | 79,099,566,001 | 15,970,033,713–15,985,217,162 |
| 4 | 81,418,237,948 | 16,310,845,147–16,334,572,230 |
| 5 | 87,125,999,114 | 16,031,760,741–16,035,926,989 |
| 6 | 85,072,627,789 | 15,911,592,190–15,923,928,506 |
| 7 | 86,992,821,066 | 15,873,648,336–15,881,567,532 |

The median was **81,418,237,948** for Vox and **15,967,852,773** for
Brave's lower bound. The conservative ratio was **5.4887**. Vox's
main process alone used 40,235,355,418–41,450,158,527 instructions.
The cohort used 1,409 pinned inputs. It ran with one-minute launch
loads between 36.01 and 153.95 on 18 logical CPUs and installed
143–272 bodies by capture. Different load and compilation progress
limit the comparison with earlier cohorts. The production result
still misses the faster-than-Brave target.

## Shared budget checks and fallbacks in bulk LibJS compilation on December 2, 2026

Commit `ba24cf574` shares the generated budget check, budget accounting,
and generic fallback blocks in bulk `-O0` batches. Successful fast steps
fall through to the next operation where possible. Shared fallbacks pass
their original bytecode position to the VM and redispatch sequential
returns. Nonsequential results still return to the caller. The startup
`-O2` batch uses the existing emission path.

The compiler diagnostic used one 128-body ChatGPT archive batch from
the 33-unit parallel-C production executable at `d4c0fcff3`, SHA-256
`cf758af7515a26111232f18befc033b269496f959849e2480a08d8f1db5c79bd`.
Each variant used the same Apple Clang 21.0.0 `-cc1 -O0` command,
`-std=c11 -fno-strict-aliasing`, and macOS 27.2 SDK. The counter covered
the compiler through object emission. Runs went in order down the table
and then in reverse, on 18 logical CPUs at one-minute loads of
33.18–35.00. All eight compiler exits and the training browser and guard
exits were zero. Each object exported 128 entry points.

| Generated C | Retired compiler instructions | Source bytes | Object bytes |
| --- | --- | ---: | ---: |
| Separate checks and fallbacks | 12,483,404,217 and 12,457,796,764 | 2,083,321 | 1,943,400 |
| Shared budget checks | 11,068,378,675 and 11,036,649,938 | 2,061,067 | 1,718,904 |
| Shared fallbacks | 11,053,952,344 and 11,050,997,499 | 1,907,441 | 1,892,520 |
| Both | 9,568,597,907 and 9,581,400,148 | 1,885,187 | 1,629,280 |

The control and combined C inputs had SHA-256
`218bfff8042a2c8bff46b41a75f0eb125af7185653d89803920b1b9b59529fa8`
and `4fe6ad878f1ac3772ac5deec84dc62547e9021b2d5a9acbefd1d398dfb2623ae`.
The combined prototype used **23.22% fewer** median compiler instructions.
The implementation also removes fall-through jumps that the prototype kept.

The same production binary trained a cache containing a 16-body startup
library and the 128-body control library. In four fresh processes, a
private compiler wrapper supplied the control or combined bulk library
and the same startup library. Clang was disabled during the revisits.
Each visit reopened all 144 cached bodies and ran 42,896 native entries
and 816,167–816,181 direct steps, with JavaScriptCore uninitialized.
Each visit matched the diagnostic PNG SHA-256
`4f70c80b06fe657e73dab9ba3e462b34e7dd516f96236a3c3b3744640207e0a5`.
The main-process counter runs from launch to document PNG encoding.
Browser exits and the 12 GiB guard exit were zero. The cache covered
only a subset of discovered bodies, so further compile attempts were
rejected by the disabled compiler. Launch loads were 25.25–31.34.

| Visit | Generated C | Main-process instructions |
| --- | --- | ---: |
| 1 | Separate checks and fallbacks | 30,837,829,292 |
| 2 | Shared checks and fallbacks | 30,844,662,525 |
| 3 | Shared checks and fallbacks | 30,561,465,617 |
| 4 | Separate checks and fallbacks | 31,428,420,734 |

The observed median was 1.38% lower with both changes. The component
diagnostic covers browser instructions only and enables native counters.
Differences between the two control launches exceed the median difference.

V `0.5.2 3c6a222` ran focused tests with `-enable-globals -memory-limit
10G -cc clang` in default GC, `-gc none` and `-prealloc -gc none`.
The 12 final test-file results passed. An initial default-GC test failed
because its frame contained `undefined` where the test needed the special
empty value. The corrected test passed in all three modes. The focused
guards completed below 1 GiB sampled RSS. `v -enable-globals
-memory-limit 10G run tools/libjs_ast_corpus.v --all` passed 99 of 100 and
exited 1 on the existing `classes.js` mismatch.

The published 33-unit parallel-C executable had SHA-256
`5e80b9c76aba7f2a9c3b61d53508467eae646e7fb7124d12a26993a0c0f328e1`.
The LibJS smoke passed. A guarded cold archive capture installed 1,040
bodies across nine compiler invocations and recorded 3,681 pending and
zero compiled entries executed before capture. The browser exited zero.
The guard exited 125 after detecting a remaining descendant at teardown.
A fresh process with Clang disabled reopened 974 cached bodies and ran
148,202 native entries, 3,539,405 direct steps and 1,199,424 helper steps.
Its browser and guard exited zero. Both captures matched the diagnostic
PNG and showed LibJS with JavaScriptCore uninitialized. The warm cache
still missed other discovered bodies and the disabled compiler rejected
the request for them.

The first comparison preflight stopped before launching either browser
because the older shared `Build/pixel-tools/pixel_diff` aborted. The run
with the verified, freshly compiled pixel tool used the same sealed
archive and exact reference as the previous cohort. With `--vox-js-engine
libjs --unfocused --repeat 7`, it alternated fresh profiles with default
Vox native compilation, original author scripts, five seconds of settle,
and the 1024×768 viewport at 2×. The 1,409 pinned inputs include Brave
158.1.100.59, the sealed archive, the reference and the native libraries.
The OS filesystem and shader caches remained warm. The measurement counts
retired instructions in exclusive resource coalitions from browser launch
through encoded document PNG availability, including exited helpers.
It excludes GPU execution and services outside either coalition.

| Pair | Vox launch instructions | Brave launch interval | Vox ownership at capture |
| --- | ---: | ---: | --- |
| 1 | 84,342,127,950 | 16,014,040,746–16,022,197,870 | Verified |
| 2 | 77,337,569,668 | 16,031,996,241–16,039,183,485 | Unverified |
| 3 | 84,724,292,011 | 16,022,766,831–16,030,109,772 | Unverified |
| 4 | 78,383,741,195 | 16,186,447,702–16,198,134,662 | Verified |
| 5 | 78,506,231,241 | 16,015,716,980–16,030,513,065 | Unverified |
| 6 | 77,361,400,109 | 16,044,286,435–16,044,322,285 | Unverified |
| 7 | 77,104,217,954 | 16,354,434,705–16,354,434,705 | Verified |

All fourteen browsers exited zero. Independent checks confirmed full
content, active LibJS without JavaScriptCore, and byte-identical PNGs
across the seven Vox captures, including those rejected by the observer.
Brave passed the content and exact pixel gates in every pair. Four Vox
captures lacked a stable live task scan matching the native endpoint's
start and exit totals. Their raw counters are retained in the table and
excluded from the audited statistic. The guard adopted 97 PIDs, sampled
838,189,056 bytes peak RSS, and exited 1 with the observer's failure.
Runs were at one-minute launch loads of 46.38–116.73 on 18 logical CPUs.

The three audited pairs had medians of **78,383,741,195** for Vox and
**16,186,447,702** for Brave's lower bound. Their worst ratio was **5.2668**.
Vox's main browser process alone used 40,225,337,029–41,953,429,201
instructions across all seven captures. These comparisons leave the
performance target open. Host load, differing bulk compiler progress
and the rejected pairs limit the cross-build comparison.

The same executable independently loaded the live signed-out page over
the existing SOCKS route. The composer appeared and the document reported
`complete`. It reopened 65 bodies and recorded 1,314 native entries with
JavaScriptCore uninitialized. The guard and browser exited zero. The
startup transport warning recurred. Live submission and reply rendering
were outside this check.

In a separate one-second warm stack sample started 180 ms after launch,
219 of 537 main-thread samples were in the allocator's collector call
under `VM.adopt_string` from concatenation. A second diagnostic instrumented
616 native `+` sites in five libraries and counted 2,028 nonempty
string/string additions across a warm archive visit. They copied 73,800
UTF-16 code units, and the largest left operand held 142 units. None met
the proposed append-buffer test of at least 256 units on the left and at
most one eighth as many on the right. This probe covers only two-string
additions in the compiled bodies. Both diagnostic captures matched the
PNG, and both browsers and guards exited zero.

## Shared VM helper loops in generated LibJS code on December 2, 2026

Commit `d4c0fcff3` emits one C loop for consecutive bytecodes that all use
the generic VM callback. Direct native branches still enter at their labeled
targets. Saved bytecode positions can enter partway through a loop, and a
nonsequential callback result returns control to the VM. Property plans and
directly lowered operations retain their own paths. The callback continues to
own each instruction's budget, exceptions and suspension state.

The compiler diagnostic used the original-archive browser executable
`606204c764804b28746640b50d300cc22fd3061cbbd1d04edcb6bb509d5e4e25`.
A wrapper built both forms of the same 128-body input from that browser.
The prototype grouped 339 spans and reduced the C source from 1,853,024
to 1,778,962 bytes. The respective input SHA-256 values were
`f8d57975cc372189d3ba44cc000dede8238bf223826aba7ae0f33096f32b526e`
and `20913b0c874ec47797a547c6dfb179ca0504c3e25c30e28a8d70b317812caf4c`.
The guard ran `/usr/bin/time -lp` around each Apple Clang 21.0.0 `-cc1`
invocation with `-O0 -std=c11 -fno-strict-aliasing` and the pinned macOS
27.2 SDK. Counts include the compiler through object emission. Both forms
exported all 128 entry symbols. All four compiler exits and the browser and
memory guard exits were zero.

| C form | Retired compiler instructions | Object bytes |
| --- | --- | ---: |
| Separate blocks | 11,199,820,862 and 11,221,799,005 | 1,726,808 |
| Shared loops | 10,829,450,173 and 10,827,291,792 | 1,671,040 |

The prototype reduced median compiler instructions by **3.31%** on this
batch. One-minute load was 25.80–26.92 on 18 logical CPUs.

V `0.5.2 3c6a222` ran the native tier, helper span, source identity and
native disk cache tests with `-enable-globals -memory-limit 10G -cc clang`.
Ten test-file runs passed across default GC, `-gc none` and selected
`-prealloc -gc none` checks. After the emitter switched to reusing its
dispatch buffer, the helper-span test passed again in all three modes.
The test invokes a compiled entry, branches to a helper span, redirects
from the callback and resumes at an interior bytecode position. The exact
upstream AST comparison passed 99 of 100 and exited 1 on the existing
`classes.js` mismatch.

The matched warm diagnostic used one executable, SHA-256
`b65087ffd3008f3044b60dce5849eecadde67b37ff815da78b55115f5e4e1a67`, and
the same two cached libraries in separate and grouped forms. With Clang
disabled, all four processes reopened 140 bodies, executed 50,369–50,370
native entries, and matched diagnostic PNG SHA-256
`4f70c80b06fe657e73dab9ba3e462b34e7dd516f96236a3c3b3744640207e0a5`.
All four browsers and the guard exited zero. At one-minute loads of
39.97–50.20, the separate blocks used 31,146,904,752 and 30,892,538,028
main-process instructions. The grouped loops used 31,336,641,547 and
30,986,976,492. The grouped median was **0.46% higher**.

The published `d4c0fcff3` bundle passed the explicit LibJS smoke. The
subsequent archive driver completed all seven alternating pairs with
exact pixels and content. Its per-capture ownership checks passed. The
memory guard's PID registry survived the session handoff, but its report
was empty. Guard adoption, RSS and the guard's final exit are unverified.
This limits the run to observed counts.

| Pair | Vox launch instructions | Brave launch interval |
| --- | ---: | ---: |
| 1 | 92,752,811,021 | 15,947,838,157–15,961,778,913 |
| 2 | 93,725,970,922 | 15,881,211,341–15,893,636,667 |
| 3 | 93,587,274,353 | 15,918,757,573–15,921,737,364 |
| 4 | 95,126,770,770 | 15,926,873,817–15,930,992,760 |
| 5 | 95,236,357,747 | 15,893,867,885–15,924,476,589 |
| 6 | 88,838,730,584 | 15,853,054,008–15,882,339,597 |
| 7 | 90,840,240,271 | 15,983,653,334–16,002,598,362 |

The medians were **93,587,274,353** for Vox and **15,918,757,573** for
the Brave lower bound. The worst ratio was **6.0074**. The run kept the
five-second settle, original scripts, empty profile and HTTP caches,
retained OS caches, 1024×768 viewport at 2×, and 1,409 pinned inputs.
Trials ran at one-minute loads of 24.85–65.07 on 18 logical CPUs.
Cold Vox captures installed 267–400 native bodies before the PNG endpoint.

## Immediate-value checks in generated LibJS code on December 2, 2026

With the `6bd2126ff` production executable, an 88-second archive visit
installed 7,720 native bodies covering 451,952 bytecode positions in
76 compiler invocations. It had 106 bodies pending at shutdown and
executed five native entries in the original VM. A fresh process with
the compiler disabled reused 4,395 bodies with zero misses and ran
391,779 native entries, 12,917,465 direct steps and 4,994,307 helper
steps. Its main-process counter from launch to PNG encoding was
37,362,586,899. Both browsers and guards exited zero and used LibJS
without initializing JavaScriptCore. Both PNGs matched the diagnostic
reference SHA-256
`4f70c80b06fe657e73dab9ba3e462b34e7dd516f96236a3c3b3744640207e0a5`.

A separate one-second sample on another fresh visit with the same
trained cache found the generated `tag` helper in 47 of 497 main-thread
leaf samples. The visit had 4,395 hits, zero misses and 391,777 native
entries. Its PNG, browser exit and guard exit matched the earlier visits.
Commit `41a43671b` emits direct checks of the encoded empty, undefined
and null values for operand guards, nullish control flow and equality.
The generated code still calls the shared tag helper for object and
other type checks. The production source identity invalidates old
native libraries for the updated emitter.

A synthetic replay performed 220,000 calls with both a nullish and an
integer operand and checked the resulting sum. The archive manifest
SHA-256 was `a59fdabd12d33aa8abf1b6b57c8d28b137d0e4fc8da1762314f7c349eb4d72fb`.
A private compiler wrapper compiled the tagged and immediate-check
variants from the same production executable `c32880f95b580e0e29be1886108ccf9ad7fab0ca1308c7229d90f2792f629c45`
with `-O0` for both. The immediate variant replaced 52 empty checks and
one nullish check across the two compilation batches. Disassembly counted
91 calls to the shared tag helper in the old libraries and 37 in the new
ones. Each cache had six compiled entries. The fresh visits ran one pair
in each order with `/usr/bin/false` as compiler and had 220,007 native
entries, 5,445,044 direct steps, 220,017 helper steps and zero misses.
All six browsers
and the 12 GiB guard exited zero. Their PNG SHA-256 was
`5bab1bf6781bf302e12ec354708de3c66ecb0fe93d3c77f19c7163223849ba26`.

| Warm visit | Generated checks | Main-process instructions |
| --- | --- | ---: |
| 1 | Tags | 3,012,925,041 |
| 2 | Immediate bits | 2,905,012,857 |
| 3 | Immediate bits | 2,869,026,299 |
| 4 | Tags | 2,966,332,676 |

The warm component median fell from 2,989,628,858.5 to 2,887,019,578
instructions, a **3.43%** reduction. Warm launches ran at one-minute
loads of 39.13–49.37 on 18 logical CPUs. The counts include process
startup and PNG encoding.

V `0.5.2 3c6a222` passed the primitive operation and native disk cache
test files with `-enable-globals -memory-limit 10G -cc clang` in default
GC, `-gc none` and `-prealloc -gc none`. The six test-file runs and
3 GiB guard exited zero. The exact upstream AST comparison passed
99 of 100 with exit 1 at the existing `classes.js` mismatch.

The 33-unit parallel-C production executable at `41a43671b` had
SHA-256 `606204c764804b28746640b50d300cc22fd3061cbbd1d04edcb6bb509d5e4e25`.
Its explicit LibJS headless smoke passed. It trained six bodies on the
synthetic fixture with the normal production compiler settings. A fresh
process with the compiler disabled hit all six and executed 220,005
native entries, 5,445,032 direct steps and 220,015 helper steps. Both
browsers and their guard exited zero, and the fixture result and PNG
matched the earlier component visits.

The full production comparison kept the same seven-pair launch scope,
five-second settle, original author scripts, cache policy, 1,409 pinned
inputs and exact reference gates as the cohort below. The driver used
`--vox-js-engine libjs --unfocused --repeat 7`. The Vox native ABI was
`39e78aec37a7b997dd1f6fd4bbdf4cd5078894cbb61d45667aaf1cae8d907943`.
Every browser exited zero and passed ownership, content and exact
pixel checks. Vox used LibJS on all seven captures.

| Pair | Vox launch instructions | Brave launch interval |
| --- | ---: | ---: |
| 1 | 92,870,691,808 | 15,879,036,419–15,891,215,087 |
| 2 | 88,730,554,943 | 15,810,352,548–15,811,119,312 |
| 3 | 92,359,160,935 | 15,833,138,736–15,858,906,052 |
| 4 | 92,577,066,121 | 15,857,624,054–15,867,733,377 |
| 5 | 91,775,894,930 | 15,765,841,420–15,802,968,723 |
| 6 | 83,840,709,238 | 15,810,542,054–15,810,567,129 |
| 7 | 93,096,499,312 | 15,845,400,447–15,885,409,974 |

The median was **92,359,160,935** instructions for Vox and
**15,833,138,736** for Brave's lower bound. The highest Vox count
divided by the lowest Brave lower bound was **5.9049**. The guard
adopted 105 PIDs, recorded 840,089,600 bytes peak sampled RSS and exited
1 with reason `completed` because the comparison missed its instruction
target. Visits ran 22:05–22:07 MSK on 18 logical CPUs with one-minute
launch loads of 9.84–16.47. Vox had 270–400 installed native bodies at
capture, compared with 140–144 in the previous cohort's accepted Vox
captures. The new main-process counts ranged from 39,667,221,931 to
40,708,898,102. Different launch loads and compilation progress limit
the cross-build comparison. The measured component savings establish
no whole-page gain.

On the archive, a separate 80-second training visit installed 2,192
bodies across 18 compiler invocations and had 3,299 bodies pending at
shutdown. The browser exited zero and the guard exited 125 for a
remaining compiler descendant. One-minute load rose from 10.82 to
80.44 during the visit. The fresh process with the compiler disabled
then reused 1,800 bodies, ran 205,273 native entries, 4,919,275 direct
steps and 1,950,133 helper steps.
Its 2,611 cache misses and rejected compiler request failed the strict
reuse gate. The browser exited zero and the guard exited 1. Both visits
used LibJS and matched the diagnostic archive PNG SHA-256 above.

The production live check used a fresh guest profile over the saved
SOCKS route. The fully loaded page had one composer and one heading.
LibJS reused 107 trained bodies and ran 1,786 native entries with
JavaScriptCore uninitialized. The browser and guard exited zero.
The same page-view telemetry warning appeared. The trace recorded
316 completed libcurl transfers with HTTP 200 and no page-view POST
completion. It leaves the reason that the request failed unresolved.
Live conversation submission remains unverified.

## LibJS call dispatch and native entry on December 2, 2026

Commit `209701a40` keeps the resolved callable across argument-workspace
selection and dispatch. It preserves argument getter ordering and lets
`Reflect.apply` observe a target callable changed by a getter. Commit
`6bd2126ff` passes the interpreter's compiler-ownership proof into the
native entry. Revoking compiler ownership disables the binding shortcut
while leaving the native entry and its normal binding helper available.

The warm archive profile used production executable
`9b1d3ebaef8a9d6d1f42aea5da8c4a6652b54f54051b734e4398fd965fae0db0`.
A private training run used 12 successful compiler invocations and
installed 1,424 bodies before a wrapper limited further compilation.
The two fresh visits used copies of the trained cache, `/usr/bin/false`
for Clang and empty HTTP caches. Both used LibJS with JavaScriptCore
uninitialized. The counter covers the main process from startup to
document PNG encoding. All three browsers and both guards exited zero.

| Visit | Main-process instructions | Native cache hits | Native entries | Direct steps | Helper steps | Argument-workspace calls |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 34,298,461,192 | 1,286 | 141,151 | 3,342,873 | 1,570,968 | 377,948 |
| 2 | 34,332,750,417 | 1,286 | 141,145 | 3,342,821 | 1,570,911 | 377,947 |

Both visits produced PNG SHA-256
`4f70c80b06fe657e73dab9ba3e462b34e7dd516f96236a3c3b3744640207e0a5`.
Two separate short samples mostly caught the main thread waiting. A
10-second sample on the next published executable, SHA-256
`287d138adc358d9edbe6917bda7f65b1d871a53784fa12b5ded0aba01e8b1dd0`,
used interpreter execution because the saved native ABI did not match.
Of 1,847 main-thread samples, 1,341 were waiting in `mach_msg2_trap`
and 138 were in `GC_mark_from`. String concatenation appeared in 78
stacks, with 69 of those in a collector call triggered by allocating
the resulting string cell. The PNG and browser exit matched the warm
runs. The sample command exited 1 on its native-cache-hit assertion.

A private synthetic replay performed 220,000 calls with three arguments
and asserted the numerical result before publishing its readiness marker.
Its manifest SHA-256 was
`ddb5754ecaf9af04271da746bced0db0069c425ff0f089fbf1dab22d485484d3`.
The previous executable above already contained the resolved-callable
code. The candidate was the 33-unit parallel-C executable
`c32880f95b580e0e29be1886108ccf9ad7fab0ca1308c7229d90f2792f629c45`
at `6bd2126ff`. Each build trained its own six-body cache and reopened
separate copies with `/usr/bin/false` for the compiler. Each warm visit
recorded 220,002 argument workspace calls, 440,003 native binding steps,
at least 220,005 native entries and zero compiler invocations. The
observable result and PNG SHA-256
`60f3cfaa428ff85a7ab74ba73ae1d7fe7c7d8a75d91649736ce6e20e76ad30a6`
matched across all six launches. All six browsers and both 12 GiB
guards exited zero.

| Build | Warm main-process instructions | Median |
| --- | --- | ---: |
| Previous | 2,693,598,928 and 2,681,225,258 | 2,687,412,093 |
| Candidate | 2,652,320,465 and 2,635,368,093 | 2,643,844,279 |

The candidate's median was 1.62% lower. The visits ran in build order
at one-minute launch loads around 12 and 34 on the 18-logical-CPU host.
These are component diagnostics from two production binaries with
other changes. They supply no isolated or whole-page speedup estimate.

V `0.5.2 3c6a222` ran focused tests with `-enable-globals -memory-limit
10G -cc clang`. Eight argument storage, workspace and native execution
test-file runs, eight selected binding, invocation and property runs,
and two complete property test-file runs passed across default GC,
`-gc none` and selected `-prealloc -gc none` checks. Their 3 GiB guards
exited zero. One unfiltered binding test still stops at the missing
global `eval`, confirmed with a standalone LibJS run. The exact upstream
AST comparison with `-gc none` passed 99 of 100 and exited 1 on
`classes.js`. The candidate's guarded `--headless-smoke --js-engine=libjs`
passed bytecode execution, DOM mutation and click dispatch.

The committed build's bounded archive training installed 1,424 bodies
covering 108,653 bytecode positions in 12 compiler invocations. The wrapper
then stopped further work. The fresh process with Clang disabled loaded
1,300 cached bodies and executed 174,117 native entries, 5,519,706
direct steps and 2,052,720 helper steps. It recorded 3,102 misses and a
rejected compiler request, so the strict cache-reuse diagnostic exited
1. The training guard and both browsers exited zero. Both visits used
LibJS without initializing JavaScriptCore and matched the warm replay's
PNG hash above.

The production comparison ran seven alternating pairs with
`tools/chatgpt_browser_instructions.py --vox-js-engine libjs --unfocused
--repeat 7`. It pinned 1,409 inputs, including the sealed original-script
archive, unchanged content and pixel references, both browser bundles,
and Clang. The Brave 158.1.100.59 executable and reference hashes matched
the previous cohort. Each browser started with empty
private caches and profiles. The 1024×768 CSS-pixel viewport used a 2×
scale and five-second settle. OS filesystem and shader caches were
retained. The counter covered exclusive resource-coalition creation
through native PNG encoding in Vox and delivery of the encoded PNG over
CDP in Brave.

| Pair | Vox launch instructions | Brave launch interval |
| --- | ---: | ---: |
| 1 | 88,767,021,533 | 16,271,514,326–16,280,205,194 |
| 2 | 85,148,295,634 | 16,015,744,921–16,017,879,230 |
| 3 | 84,993,210,159 | 15,882,031,034–15,904,684,429 |
| 4 | 84,137,647,735 | 15,869,259,022–15,891,705,536 |
| 5 | 84,252,542,986 | 15,948,871,826–15,989,124,778 |
| 6 | 89,416,036,626 (ownership rejected) | 16,005,283,419–16,035,104,169 |
| 7 | 85,085,466,647 | 16,074,531,779–16,084,727,641 |

All 14 browsers returned zero kernel exit status. Pair six's native
PNG marker had 92 started and 89 exited tasks, with no stable matching
ownership scan. Separate checks of the saved capture passed the exact
pixel, full content and LibJS execution gates. The guard adopted 99
PIDs, observed 856,883,200 bytes of peak sampled RSS and exited 1 with
reason `completed`. The attempts ran 21:53–21:55 MSK with one-minute
launch loads of 29.51–37.99 on 18 logical CPUs.

The six complete pairs had medians of **85,039,338,403** Vox instructions
and **15,982,308,373.5** for the Brave lower bound. The highest accepted
Vox count divided by the lowest Brave lower bound was **5.5936**. The
Vox main process alone ranged from 39,827,951,530 to 40,752,586,518
instructions across all seven captures. The six accepted captures had
140–144 installed native bodies at capture, and the rejected capture
had 272. Pair six invalidates cohort acceptance. The observed gap leaves
the performance target open.

The same Vox executable rendered the live guest landing page with the
sidebar and composer in a fresh profile using the saved SOCKS route.
It loaded 84 archive-trained bodies and recorded 3,634 native entries
and 841,712 direct steps without starting JavaScriptCore. The browser
and guard exited zero. The page still reported
`lightweight_web_app_entry_transport_failed initial transport_error`.
The live page's `octane-shell-shared-cKafChzp.js` module emits this warning
when the initial page-view telemetry request fails. The transport cause
remains unresolved.
Live conversation submission remains unverified.

## Bulk native compilation and bytecode cache completion on December 2, 2026

Bulk background jobs now compile generated C with `-O0`. The small startup
batch and synchronous native compilation still use `-O2`. The library
identity includes the flags. Existing validated cache records can keep
using the libraries they already name.

Apple Clang 21.0.0 compiled a captured 128-body bulk input with 9,615
bytecode positions, 2,431,749 C source bytes and SHA-256
`254c221c4d29eaf6d7ba931d645ea8d3bb40cf181cc3ddf97fe21b761e5df0c6`.
The guard ran four alternating `clang -cc1` trials on the same file
with the pinned macOS SDK. The counts cover compilation to an object.
Every compiler invocation and the 3 GiB guard exited zero.

| Options | Retired instructions | Object bytes |
| --- | --- | ---: |
| `-O1 -fno-inline-functions` | 56,129,692,042 and 55,779,158,382 | 1,266,816 |
| `-O0` | 14,876,441,441 and 14,836,650,360 | 2,357,664 |

The median compiler instruction count fell by 73.4%. Object size grew
by 86.1%. One-minute load was 106.30–129.00 on the 18-logical-CPU host.

For the warm diagnostic, a wrapper built both versions of a separate
2,434,034-byte 128-body bulk batch, source SHA-256
`467b906f38dbec3088f1b13906924e07d4da81c498b805187a16f9d20cea9a50`.
It also built the same 16 startup bodies with `-O2` for both variants.
The bulk dynamic libraries were 1,116,360 and 2,190,024 bytes. The
training and warm runs used executable
`87eae8d4acc1de74a2a1b461dc6ea414e82d99146418229bccd6858fbaebf290`.
The first wrapper attempt lacked the macOS SDK and installed zero bodies.
The next installed the startup library and left a running bulk compiler
at capture, which the guard rejected with exit 125. The final training
run installed all 144 selected bodies, limited later compilation with
a wrapper exit, and returned zero browser and guard statuses.

The four fresh revisits used separate copies of the same 164 cached
bytecode files and the same 144 native records with their verified
library hashes. The compiler was `/usr/bin/false` in each visit.
The main-process counter ran from startup to document PNG encoding.
One-minute load at launch ranged from 104.69 to 109.49.

| Trial | Bulk flags | Main-process instructions |
| --- | --- | ---: |
| 1 | `-O1 -fno-inline-functions` | 31,062,062,044 |
| 2 | `-O0` | 31,112,499,925 |
| 3 | `-O0` | 31,105,310,370 |
| 4 | `-O1 -fno-inline-functions` | 30,997,868,639 |

Each visit had 144 native cache hits, 11,225 native entries, 927,961
direct steps and 211,227 helper steps. Both flag settings executed with
LibJS and left JavaScriptCore uninitialized. The four PNGs had SHA-256
`4f70c80b06fe657e73dab9ba3e462b34e7dd516f96236a3c3b3744640207e0a5`.
All browser and guard exits were zero. The median warm count increased
by about 0.25% with `-O0`. The matched revisit covers a subset of the
compiled site and excludes the compiler from the process counter.

A separate instrumented revisit of the `-O0` cache recorded
42,050,752,245 main-thread instructions through encoding. The
`html_other_task` scope accounted for 17,746,058,879 exclusive instructions
across 1,040 tasks. This trace includes scope logging overhead and
uses the main-thread counter because the diagnostic launch inherited
its caller's coalition. The browser and guard exited zero.

The bytecode-cache helper scans the job directory once per bounded
batch. Later arrivals stay in the queue for the next snapshot. Job
verification and lookup share a single source digest, and macOS uses
the same accelerated SHA-256 implementation as the native cache. The
key derivation and cached file format are unchanged. A regression
exercises a job that names the wrong key for an existing cache entry.

The fresh-process helper diagnostic invoked the production
`--vox-complete-code-cache-v1` role with 64 deliberately mismatched
256 KiB source jobs per visit. All four launches drained their private
queues and exited zero. The input SHA-256 was
`3167d4fa80f2ad886cf64514577aa1494dace2136f6c2d8dc39233fcc865f5f9`.
The earlier parallel-C executable above retired 1,734,509,624 and
1,716,782,682 instructions. The new 33-unit parallel-C executable
`a3608efae2ac936c2aa1386c48b6008af470db848f4b46e0eb6a80e99f3a249c`
retired 938,612,518 and 938,776,908, 45.6% lower at the median.
The process counter includes helper startup and process image
replacement. The synthetic queue exercises validation and directory
scanning. The results compare two production binaries with other
changes, and the guards exited zero.

The comparison driver retains later planned pairs after an observation
rejection with clean browser kernel exits. A rejected observation
still invalidates cohort acceptance.

V `0.5.2 3c6a222` ran the native startup batch, bytecode cache and digest
tests with `-enable-globals -memory-limit 10G -cc clang` in default GC,
`-gc none` and `-prealloc -gc none`. The native tests checked the startup
and bulk libraries in the original VM and in a fresh VM with the compiler
disabled, including a caught exception in a bulk-compiled function.
All 10 focused test-file runs and their 3 GiB guards exited zero.
All 106 focused observer tests passed, including checks for the exact
new Clang command. The upstream AST comparison passed 99 of 100 and
exited 1 at the existing `classes.js` mismatch.

The new production executable passed `--headless-smoke --js-engine=libjs`.
In a cold archive visit with an 18-second settle it installed 1,168
bodies in ten completed invocations and had 3,646 bodies pending at
shutdown. The same VM executed 158 native entries, 882 direct steps
and 724 helper steps. A fresh revisit with `/usr/bin/false` for Clang
loaded 1,082 bodies and executed 120,635 native entries, 2,027,642
direct steps and 991,054 helper steps. Both visits used LibJS with
no JavaScriptCore context and produced the diagnostic reference PNG
hash above. Both browsers exited zero. The cold guard exited 125
for remaining descendants. The smoke and warm guards exited zero.

The production comparison ran all seven planned alternating pairs with
`tools/chatgpt_browser_instructions.py --vox-js-engine libjs --unfocused
--repeat 7`, the bundle lease, and a private PID registry. It used the
same original-script archive, unchanged reference PNG and audit, and
Brave 158.1.100.59 with the hashes in the section below. The counter
started at exclusive resource-coalition creation for both engines.
Vox finished at native document PNG encoding, before file write.
Brave included CDP target/window setup and delivery of the encoded PNG.
Profiles and browser caches started empty. OS filesystem and shader
caches were retained. The driver checked 1,409 pinned inputs.

| Pair | Vox launch instructions | Brave launch interval |
| --- | ---: | ---: |
| 1 | 82,194,489,410 | 16,779,954,822–16,789,198,627 |
| 2 | 80,726,324,349 (ownership rejected) | 16,171,706,765–16,179,504,269 |
| 3 | 89,244,239,696 | 16,074,489,626–16,089,195,012 |
| 4 | 91,942,722,967 | 15,889,964,794–15,899,916,208 |
| 5 | 79,185,167,224 | 16,175,940,831–16,184,334,862 |
| 6 | 85,017,177,668 | 15,974,369,214–15,981,729,819 |
| 7 | 77,973,910,676 (ownership rejected) | 16,047,140,790–16,049,372,045 |

All 14 browser kernel exits were zero. The accepted ownership scans
identified the `-O0` compiler against the private profile's generated
input. The two rejected markers had 82 started and 78 exited tasks
and 67 started and 63 exited tasks respectively. Neither had a stable
scan with matching totals. Separate checks of their saved artifacts
passed the LibJS, full content and exact pixel gates.

The five complete pairs had medians of **85,017,177,668** Vox instructions
and **16,074,489,626** for the Brave lower bound. The highest Vox count
over the lowest Brave lower bound was **5.7862** for these five pairs.
The Vox main process alone ranged from 39,788,306,584 to 42,190,600,888
instructions across the seven captures. The complete observations had
144 or 272 installed native bodies at capture. The attempts ran
21:30–21:34 MSK with one-minute launch load of 17.90–52.89 on the
18-logical-CPU host. The guard adopted 93 PIDs, measured 889,733,120
bytes of peak sampled RSS and exited 1 with reason `completed`. The
rejections invalidate the cohort, and the component savings establish
no whole-page speedup.

## UTF-16 lookup and native property callbacks on December 2, 2026

The warm replay profile used the archived ChatGPT homepage, a fresh
LibJS browser and HTTP cache for each visit, and production executable
`83c3110453c071d3b840003246c5cf9ec0f4f57603ed52b1afb6bde6b1b71932`.
The private training run used a Clang wrapper selecting `-O0`. It
installed 2,320 native bodies and executed 1,344 native entries in the
same VM. Two fresh processes with their compiler disabled loaded 1,839
and 1,837 native bodies. They executed 171,540 and 170,934 native entries,
4,673,130 and 4,668,135 direct steps, and 1,743,866 and 1,740,043 VM
helper steps. All three PNGs had SHA-256
`4f70c80b06fe657e73dab9ba3e462b34e7dd516f96236a3c3b3744640207e0a5`.
All three browsers and the guard exited zero.

The early stack sample found 43 of 207 main-thread samples in the
collector's mark loop. The later sample had 568 main-thread samples and
included repeated UTF-16 comparisons through property and declarative
binding lookups. Native cache entry loading included 107 samples in a
file read and six in a file open. Index learning included seven file-open
samples. The changed lookups compare the stored code units
directly. The tests cover equality across storage owners, lone
surrogates, empty property keys, and the array-index range and spelling.
The packed-array argument path copies the contiguous prefix into the
rooted call workspace and uses ordinary property access for the
remaining elements. A regression checks that an inherited getter can
change an earlier array element while the already-read argument retains
its original value.

The collector experiment ran alternating stock and JavaScript-only
allocation accounting on four independent copies of the same warmed
cache. The counts cover the main browser process through native PNG
encoding. PNGs matched and all processes and the guard exited zero.

| Trial | Allocation accounting | Retired instructions | Collections | Mapped bytes |
| --- | --- | ---: | ---: | ---: |
| 1 | Stock | 34,506,432,997 | 22 | 110,641,152 |
| 2 | JavaScript only | 34,371,513,399 | 19 | 103,497,728 |
| 3 | JavaScript only | 34,933,842,351 | 20 | 106,676,224 |
| 4 | Stock | 34,458,523,170 | 22 | 114,229,248 |

The one-minute load was 39.92–49.99 on the 18-logical-CPU host.
The experiment yielded fewer collections and mixed CPU results. The
production collector retains its existing allocation policy.

The native emitter now sends a planned property read through a single
VM callback. The callback owns the generic fallback, budget charging and
exception handling. A compiler-only experiment applied that change to
822 property sites in a captured 128-body batch. The control had 1,737,409
source bytes and SHA-256
`9bb483786b99ac17d1a73e2136a94ebebc4e789b36da20df0a58188ee65f4c3d`.
The changed input had 1,679,289 bytes. The alternating
`-O1 -fno-inline-functions` frontend and backend compilation trials
retired 36,227,430,977 and 36,293,049,301 instructions on the control,
and 34,783,281,935 and 34,825,294,130 on the candidate. The object shrank
from 904,984 to 887,488 bytes. All four Clang processes and the guard
exited zero. These counters cover `clang -cc1` compiling one translation
unit to an object, before linking or executing the resulting code.

On the same input, a shared generic callback continuation increased Clang
instructions from 36,086,563,513 and 36,205,730,983 to 42,597,422,017 and
42,570,620,329. The object shrank from 904,984 to 816,456 bytes. Splitting
long generated functions into 128-instruction chunks reduced the two
compiler counts from 36,206,242,859 and 36,112,319,295 to 33,849,188,010
and 33,887,476,195 while increasing object size to 919,848 bytes.
Neither prototype was installed. The completed compiler experiments and
their 3 GiB guards exited zero.

V `0.5.2 3c6a222` ran the focused tests with `-enable-globals -memory-limit
10G -cc clang`. The lookup and array-index tests passed with default GC,
`-gc none` and selected `-prealloc -gc none` runs. The same matrix covered
native property execution, exceptions, persistent reuse, and the apply
argument workspace. The 28 focused test-file runs and their 3 GiB guards
exited zero. The exact upstream AST comparison passed 99 of 100 cases
and exited 1 for the existing `classes.js` mismatch.

Fresh live direct HTTPS launches on the previous production bundle
returned ChatGPT's “Unable to load site” page under both LibJS and
JavaScriptCore. Both browsers and their guards exited zero. The separate
live Brave check exited 1 before opening a debugging port. The result
below covers the archived homepage. Live prompt submission remains
unverified.

The first production candidate used 33 parallel C units and executable
`fa9517beb1d30c4f8ff9ad1d7ada37c434dec9c54fa09cb9ea4ff43233ccdcb7`.
The explicit LibJS smoke passed. A cold 23-second replay installed 272
bodies in three completed compiler invocations and had 4,146 pending
bodies at shutdown. It executed 72 native
entries, 989 direct steps, and 650 helper steps. A fresh process using
`/usr/bin/false` in place of Clang found 271 cached bodies, produced no
new ones, and executed 22,541 native entries, 1,098,605 direct steps and
313,951 helper steps. It ran 110,440 specialized object property steps.
Both browsers selected LibJS with no JavaScriptCore context and rendered
the diagnostic PNG hash above. Both exited zero. The cold guard exited
125 for a compiler descendant still running after the browser closed.
The revisit and smoke guards exited zero.

The first attempted launch-through-PNG pair used that binary and the
original archived scripts. The Vox endpoint recorded 77,876,553,506
instructions and 59 started and 53 exited tasks. The last complete
ownership scan had 57 started and 53 exited tasks. The scan spanning
the endpoint saw three exits before its final reading and was
rejected. The Vox PNG matched the unchanged reference on a separate
exact comparison. Brave passed content and pixels with an interval of
31,431,164,625–31,445,797,068 instructions. Both browser kernel exits
were zero. The comparison and its guard exited 1. One-minute load at
the two launches was 23.33 and 28.58 on the 18-logical-CPU host.

The capture observer now requests a 500 ms hold after both encoded-PNG
checkpoints and before the file write, audit and teardown. The ownership
gate still requires a stable, complete same-coalition scan with the exact
endpoint task totals. The hold gives the observer time to inspect the live
browser and is outside the Vox instruction endpoint. Native capture tests
verified checkpoint, hold, write and callback ordering in ARC and non-ARC
builds, with sRGB and Display P3 output. All 148 observer tests passed
under Python 3.11 with Pillow in a private environment. The native
capture and final observer guards exited zero.

The post-checkpoint hold candidate was the 33-unit parallel C executable
`87eae8d4acc1de74a2a1b461dc6ea414e82d99146418229bccd6858fbaebf290`.
Both comparison attempts used the managed bundle lease and a private PID
registry with `tools/chatgpt_browser_instructions.py --vox-js-engine
libjs --unfocused --repeat 7`. The sealed manifest hash was
`7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7`.
The unchanged reference PNG and audit hashes were
`6e81a153394cf640168483ae1979025df0271c4886a6f44e83792d548106028e`
and `613b9899ab3a07d6cb77b5ec6dd0448efde45e9a27da1b8289a2170d1dbc2`.
Brave 158.1.100.59 used executable
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and framework
`eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`
in both attempts. Both used private cold profiles and HTTP caches.

The second attempt ran at 21:05 MSK. Its Vox PNG marker recorded
78,722,772,229 instructions with 68 started and 63 exited tasks.
The bytecode-cache completion helper exited during the first scan
with those totals. The observer subsequently verified 68 started and
64 exited tasks while Vox was still alive. The native marker and the
post-checkpoint scan could not be paired. The Vox PNG matched the
unchanged reference in a separate exact comparison. Brave passed
the content and pixel gates and recorded
16,389,007,515–16,410,212,126 instructions. Both browsers returned
zero kernel exit status. One-minute load at launch was 19.83 for
Vox and 24.37 for Brave. The first comparison guard adopted 12
PIDs and observed 1,090,650,112 bytes peak sampled RSS. The second
adopted 12 PIDs and observed 848,773,120 bytes. Both guards exited 1
with reason `completed`. Both attempts stopped after one pair.
The latest complete cohort therefore remains the seven-pair bulk
compiler comparison below and the performance target remains open.

The hold candidate also loaded the live guest landing page over the user's
existing SOCKS route in a fresh profile. The document audit found the editor,
navigation and heading. LibJS kept JavaScriptCore uninitialized, installed
16 native bodies and executed 4,598 native entries with 54,419 direct steps.
The page still reported `lightweight_web_app_entry_transport_failed initial
transport_error`. The browser exited zero and the guard exited 125 for
remaining compiler work.

Fresh LibJS and JavaScriptCore launches over the same configured route
both rendered the guest page and reported the same transport error.
The LibJS control used `/usr/bin/false` for Clang. The Fetch trace
logged 316 completed LibJS transfers, all HTTP 200, and 517 completed
JavaScriptCore transfers, with 516 HTTP 200 and one HTTP 204. All had
libcurl result zero. The trace leaves the cause of the application
transport error unresolved. Both browsers and the guard exited zero.

## Compiled callbacks and cache decoding on December 2, 2026

The archive and readiness checks below were reused, with fresh browser
processes, private HTTP caches and explicit LibJS. A training run used a
private compiler wrapper that replaced `-O2` with `-O0`. It installed
4,880 native bodies in 30,792.78 ms of aggregate compiler time. A fresh
process with its compiler disabled found 3,361 bodies, missed 1,037, and
ran 298,937 native entries, 8,892,714 direct native steps and 3,795,943 VM
helper steps. Both browsers and the guard exited zero.

That revisit's separate instruction trace recorded 46,765,327,404 main-thread
instructions. The `html_other_task` bucket accounted for 23,643,982,590
exclusive instructions across 1,040 tasks. In the one-second stack sample,
127 main-thread samples were in an HTML microtask checkpoint during module
completion. Of those, 77 were under a host microtask callback and 50 were
under a LibJS Promise job. Both paths ran nested compiled calls through the
VM helpers. The sample contained 33 leaves in the cached bytecode scalar
reader and 38 in the generic array accessor. The timings and counters use
the browser process or main thread because these diagnostic launches
inherit their caller's coalition.

The decoder now checks each complete scalar before loading it, including
unaligned fields and little-endian disk order. Compiled dynamic calls use
the layout already validated at entry and still check live frame bounds,
including stores after reentrant calls. A third change removes redundant
program-counter stores before entering VM callbacks. The callbacks install
the instruction's PC before executing author code, preserving exceptions,
budget checks and resume behavior.

Clang compiled an unchanged 2,207,446-byte batch in two trials per flag
configuration. The input SHA-256 was
`67aa793fa35eda36d9eb7597365320faea2358c25aa28fdf971b837d8b349d06`.
All compiler processes and the 3 GiB guard exited zero.

| Compiler options | Retired instructions in the two trials | Object bytes |
| --- | --- | ---: |
| `-O2` | 69,548,691,773 and 69,312,313,274 | 1,163,864 |
| `-O1` | 61,527,572,483 and 61,809,961,338 | 1,240,880 |
| `-O1 -fno-inline-functions` | 46,442,758,366 and 46,346,016,798 | 1,122,808 |
| `-O0` | 13,275,074,449 and 13,268,173,160 | 2,084,560 |

A separate alternating `-O2` experiment removed 10,344 duplicate PC stores
from that exact input in memory. The control used 69,664,301,330 and
69,487,171,814 instructions. The changed input used 68,580,317,411 and
68,772,280,565 instructions. The object shrank from 1,163,864 to 1,087,768
bytes. All four trials and the guard exited zero. One-minute load ranged
from 34.08 to 107.07 on the 18-logical-CPU host, so the comparison uses
retired instructions rather than wall time.

The optional exact generated-code identity variant reached 3,344 compiled
bodies in its 45-second observation and its fresh revisit loaded 2,591 and
ran 9,832,657 direct native steps. The revisit used 38,000,598,942
main-process instructions. Its cache coverage and binary differed from the
source-identity runs, so the data do not establish a performance advantage.
Both browsers and the guard exited zero. The default source identity
remains the basis for production measurements.

The decoder and call changes ran on production executable
`dc72392b226312a3dd5d1e87a4166fd9b9c5be956bd5570685eba83ad0f9e2c7`.
Two compiler-disabled revisits of that build used 35,587,817,703 and
35,106,621,456 main-process instructions, compared with 37,762,731,408 and
37,676,994,043 on the earlier parallel-C executable
`e0565b251460c6a52ac103c2b2cef9efd3ab3cc61c9418cf9624b0db02ffe2fd`.
The four PNGs were byte-identical at
`4f70c80b06fe657e73dab9ba3e462b34e7dd516f96236a3c3b3744640207e0a5`.
The separately trained caches had 2,434 candidate hits per visit and
3,363 and 3,360 control hits, so these data do not isolate the changes.
The host's one-minute load at those launches was 31.18–35.12 on the
candidate and 14.63–16.83 on the control. A candidate visit with diagnostics
enabled ran 234,910 native entries, 8,650,648 direct steps and 3,118,694
helper steps. Its training run executed 424 native entries in the same VM,
and the explicit LibJS headless smoke passed. Both browser guards exited
zero.

The PC-store change ran on production executable
`9b6e7af7f58e6104d4bbf36e69571e5d02d7b82fc060f2651c58145cecd114f6`.
A compiler wrapper built each captured C input with both flag sets before
the training run installed its primary library. Three completed batches
contained the same 272 bodies and symbols in both variants. The libraries
totaled 2,449,320 bytes at `-O2` and 2,186,288 bytes with
`-O1 -fno-inline-functions`. The four alternating revisits used independent
copies of the same bytecode seed, the same native records with each
library's verified hash, and a disabled compiler. All had 268 native cache
hits and the same PNG hash shown above. These diagnostic counts stop
at native PNG encoding in one process.

| Trial | Flags | Main-process instructions | Native entries | Direct native steps |
| --- | --- | ---: | ---: | ---: |
| 1 | `-O2` | 32,684,893,867 | 59,916 | 939,441 |
| 2 | `-O1 -fno-inline-functions` | 32,190,521,177 | 59,914 | 939,427 |
| 3 | `-O1 -fno-inline-functions` | 32,029,923,886 | 59,916 | 939,441 |
| 4 | `-O2` | 32,218,249,322 | 59,911 | 939,400 |

The production LibJS smoke, five diagnostic processes and memory guard
exited zero. The two `-O2` runs spanned 467 million instructions with the
same compiler output, so the smaller counts establish neither a page-level
runtime improvement nor performance parity. The reduced compiler cost
motivates using `-O1 -fno-inline-functions` for bulk background batches.
A small first batch and synchronous native compilation use `-O2`. The
library key includes the optimization flags, and cached machine code keeps
its original library digest and validation.

The production build for the bulk change initially failed while staging
generated C on the nearly full system volume. The managed retry kept
`-prod -parallel-cc` and moved compiler scratch to the RAM volume using
`VOX_BUILD_SCRATCH_DIR` and `VTMP`. It published executable
`83c3110453c071d3b840003246c5cf9ec0f4f57603ed52b1afb6bde6b1b71932`.
The 18-second replay logged an `-O2` compiler job followed by two
`-O1 -fno-inline-functions` jobs and installed 144 bodies before capture.
The fresh process with the compiler disabled reused all 144 cached bodies
and ran 61,475 native entries, 693,421 direct steps and 308,853 helper
steps. Both PNGs matched the diagnostic reference hash above. The browser
processes, explicit LibJS smoke and guard all exited zero.

The cold-cache comparison used the decoder and call candidate executable, Brave
158.1.100.59 and the sealed archive and references from the previous
sections. It ran `tools/chatgpt_browser_instructions.py --vox-js-engine libjs
--unfocused --repeat 7` through the bundle lease and memory guard, with job
output and the PID registry on a private RAM volume. The existing
launch-through-PNG endpoints and exact content and pixel gates were used.

| Pair | Vox launch instructions | Brave launch interval |
| --- | ---: | ---: |
| 1 | 85,106,687,996 | 15,907,208,670–15,921,200,284 |
| 2 | 80,488,538,295 | 15,712,105,976–15,726,508,127 |
| 3 | 84,255,220,458 | 15,865,701,606–15,871,305,273 |
| 4 | 83,403,474,056 | 15,921,664,837–15,930,483,530 |
| 5 | 86,351,001,028 | 15,885,677,001–15,894,073,273 |
| 6 | 82,687,984,741 (ownership rejected) | 15,738,039,666–15,748,658,615 |

The five complete pairs matched the reference pixels and content and had
medians of 84,255,220,458 Vox instructions and 15,885,677,001 for the
Brave lower bound. The highest Vox count over the lowest Brave lower
bound was 5.4958. The sixth Vox PNG marker's 79 started and 74 exited
tasks had no matching stable ownership scan. Its PNG matched the reference
in a separate exact comparison. All browser kernel exits were zero. The
guard adopted 72 PIDs, recorded 889,585,664 bytes peak sampled RSS, and
exited 1 with reason `completed`. The attempted pairs ran from 16:00 to
16:03 MSK at one-minute load 10.66–20.52. This partial cohort does not
reach the required seven pairs or the 5% advantage target.

The bulk compiler build then completed all seven alternating cold pairs
under the same launch scope, original author scripts, cache policy and
unchanged references. Both browsers passed every content and pixel audit
and returned zero kernel exit status. The Vox ownership audit accepted
the exact compiler and frontend processes with either flag set.

| Pair | Vox launch instructions | Brave launch interval |
| --- | ---: | ---: |
| 1 | 82,287,688,446 | 16,054,773,069–16,062,556,437 |
| 2 | 79,222,917,801 | 15,811,631,659–15,811,783,010 |
| 3 | 81,339,761,641 | 15,965,158,597–15,974,935,945 |
| 4 | 78,437,074,008 | 15,767,224,779–15,774,783,664 |
| 5 | 87,836,887,794 | 15,765,380,774–15,780,986,158 |
| 6 | 82,984,424,324 | 15,810,970,189–15,811,134,208 |
| 7 | 92,616,276,319 | 15,859,421,402–15,868,798,168 |

The Vox median was **82,287,688,446** instructions and the Brave median
lower bound was **15,811,631,659**. The conservative ratio was **5.8747**.
The guard adopted 87 PIDs, recorded 893,648,896 bytes of peak sampled
RSS, and exited 1 with reason `completed` because the performance target
failed. The attempts ran from 16:17 to 16:21 MSK. One-minute load at
Vox launch ranged from 11.63 to 17.09 on the 18-logical-CPU host.
The seven-pair cohort grants zero site-level optimization credit.

V `0.5.2 edda834` ran `code_cache_codec_test.v`, `code_cache_test.v`,
`native_dynamic_dispatch_test.v`, `native_call_execution_test.v`,
`native_tier_test.v`, `native_property_read_test.v` and
`native_code_cache_test.v` with `-enable-globals -memory-limit 10G -cc clang`.
The bulk compiler change also exercised `native_startup_batch_test.v`,
`native_compile_workspace_test.v` and `native_code_cache_batch_test.v`.
The first bulk run exposed a workspace test still calling the seven-argument
native ABI. The test now supplies the argument count and passes. All 29
final focused test-file runs passed in default GC, `-gc none`, and the
selected `-prealloc -gc none` variants. The four 3 GiB guards exited zero.
All 70 ChatGPT and shared measurement-tool unit tests passed, including
ownership verification for both exact compiler configurations.
The upstream AST corpus reported 99 of 100 and exited 1 at the existing
`classes.js` mismatch.

## LibJS native compilation on December 2, 2026

The archived ChatGPT homepage still exceeds Brave's launch-through-PNG
instruction cost. These comparisons used the explicit LibJS runtime and its
default persistent native cache, starting each browser process with empty
private caches and profiles. The benchmark kept the archive, author-script
policy, bootstrap marker, viewport, scale, settle period and PNG reference
from the preceding comparison. The counter covers the exclusive browser
coalition from creation through PNG encoding in Vox and through receipt of
the CDP screenshot response in Brave.

The initial browser compiled 512 bodies over a 60-second observation and
executed zero native entries. A fresh process with the compiler disabled
executed 16,940 native entries, 1,416,120 direct native steps and 446,934 VM
helper steps. Compiling frequently executed bodies first brought the initial
batch of 16 bodies to 1,491.97 ms. That visit executed 22 native entries
and a fresh process with the compiler disabled executed 3,924 entries and
749,355 direct native steps. Later batches still include bodies discovered
without running author code.

A Clang pass profile of a 2,073,799-byte batch from the archive attributed
24,906,461,580 instructions to loop-invariant code motion. Generated code
now keeps sequential steps and direct branches in the native function and
returns to the VM for a nonsequential helper result. An uninstrumented
alternating compiler-only diagnostic fed the same batch to Clang with
`-O2 -std=c11 -fno-strict-aliasing`. The original dispatch graph took
123,803,365,116 and 124,116,693,844 instructions. The prototype of the new
graph took 77,181,650,767 and 77,367,674,797 instructions, about 38% fewer.
All four compiler invocations and the guard exited zero. This measures batch
compilation in isolation. The captured input hash was
`e81ae60b5fc25b62c4a4ee2a735f36d812b52284fb581db952d3c4298eb1a6f7`.

The combined build's 105-second training visit compiled 912 more bodies.
On a fresh visit with `/usr/bin/false` as the compiler, 851 cached bodies
supplied 103,089 native entries, 4,078,386 direct steps and 1,541,640 VM
helper steps. The instrumented child recorded 41,272,929,617 main-thread
instructions, including 19,959,975,477 exclusive instructions across 1,040
`html_other_task` calls. A separate stack sample of the baseline showed
LibJS executing promise jobs through both native entries and the interpreter.
These diagnostics use per-process or per-thread counters because their
direct launches inherit the caller's coalition. Both training and revisit
browsers exited zero. The shared guard for the two visits exited 125 with a
compiler descendant still running.

Compiled reads of object properties now share the interpreter's validated
position hints. On the baseline native revisit, 291,829 planned property
reads had an object receiver and a string key. The focused regression checks
that repeated native reads hit the hint and that a changed receiver or key
still yields the correct result.

| Build | Pair | Vox launch instructions | Brave launch interval |
| --- | ---: | ---: | ---: |
| Baseline | 1 | 92,305,801,412 | 16,468,593,112–16,473,909,625 |
| Baseline | 2 | 94,168,661,356 | 16,045,426,042–16,055,133,311 |
| First-batch priority | 1 | 86,288,319,243 | 16,342,672,427–16,357,806,315 |
| First-batch priority | 2 | 83,900,046,476 | 16,063,489,284–16,073,614,927 |
| First-batch priority with audited teardown | 1 | 74,931,857,632 | 16,195,162,503–16,206,008,221 |
| First-batch priority with audited teardown | 2 | 77,763,325,232 | 16,686,836,134–16,686,926,720 |
| Native control-flow change | 1 | 82,120,786,114 | 16,152,558,053–16,167,114,057 |
| Native control-flow change | 2 | 81,097,223,664 | 16,090,298,845–16,103,924,583 |
| Native control-flow change | 3 | 76,586,854,966 (ownership rejected) | 16,196,847,422–16,200,698,483 |
| Compiled property hints | 1 | 85,394,035,732 | 17,720,006,963–17,732,051,204 |
| Compiled property hints | 2 | 82,992,283,936 | 17,556,014,842–17,562,762,135 |
| Compiled property hints | 3 | 93,102,293,582 (ownership rejected) | 16,526,190,763–16,529,350,263 |

The first two guards exited 125 because compiler descendants were still
running after browser teardown. The benchmark now waits for audited
descendants after the existing PNG endpoint. The repeated priority run and
both subsequent runs exited 1 with guard reason `completed`. Both browsers
exited zero on every attempt. Every complete pair passed the unchanged
content and pixel checks. The control-flow run stopped at pair 3 because
the live ownership scan could not match the PNG marker's 59 started and
54 exited tasks. The property-hint run stopped for the same reason with
74 started and 69 exited tasks. Both rejected captures matched the reference
in a separate exact pixel check. The property-hint run's two valid pairs
had medians of 84,193,159,834 Vox instructions and 17,638,010,903 for the
Brave lower bound. The higher Vox count divided by the lower Brave bound
was 4.8641. These runs fall short
of the seven-pair requirement. The two priority runs on the same binary
varied substantially under changing host load and compiler activity.

Production builds used parallel C on an 18-logical-CPU arm64 Mac. The pinned
Vox executable hashes in table order were
`46fcb780bddbfd0da7ae4f4a4862d3a19bf1207c88846512f47db2bbdf66781d`,
`300df370a574db024c1ef13b3b5f8f6951f7674980f7e33aab548aa2fc766fb2`
for both priority runs,
`702b2eeffcf070cbfff937d935c7c3a0c204b476437dbd12a10fceaabc2ed947`, and
`d91da747db8384ba21d31251a9beae4dc8987bb3fe094f48623d899f529ede3a`.
The Brave 158.1.100.59, manifest and PNG hashes match the section below.
The Brave framework hash was
`eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
The retained reference audit was
`613b9899ab3a07d6cb77b5ec6dd0448efde45e9a27da1b8289a2170d1dbc2`.
The runs started between 15:08 and 15:32 MSK. Vox one-minute load at launch
ranged from 11.79 to 86.23. The final cohort's guard adopted 39 PIDs and
observed 1,021,181,952 bytes peak sampled RSS. The driver was
`tools/chatgpt_browser_instructions.py --vox-js-engine
libjs --unfocused`, launched through the production bundle lease and memory
guard with a per-job PID registry.

An optimization-level diagnostic used Apple Clang 21.0.0
(`clang-2100.4.1.1`) and a 2,561,522-byte batch emitted after the control-flow
change. Two uninstrumented `clang -cc1` trials at `-O2` retired
89,304,603,748 and 89,661,489,629 instructions. The alternating `-O0` trials
retired 15,593,108,384 and 15,599,855,150 instructions and produced
2,453,744-byte objects versus 1,402,248 bytes at `-O2`. The input hash was
`1810731c60de36be1d3d9da9ce9f76d18f01cb973afda6359017c1f92f669981`.
All four compiler invocations and the guard exited zero.

An instrumented production replay used `tools/libjs_browser_diagnostic.py
--native-diagnostics --document-capture --render-device-scale 2
--observe-ms 5000` and the same readiness selector. The `-O2` and `-O0`
variants compiled 16 and 272 bodies respectively. Their fresh-process
revisits with the compiler disabled took 32,679,006,559 and 33,448,648,327
main-process instructions and ran 372,961 and 1,303,982 direct native steps.
The `-O2` revisit exercised 33,325 specialized object property reads. All
four browsers and the guard exited zero, as did the explicit LibJS headless
smoke. The variants differed in cache coverage, so these are diagnostic
counts. The production compiler still uses `-O2`.

The live landing page rendered in a private LibJS profile seeded with the
existing site's connection settings. After 25 seconds it showed the composer
and sidebar, with 34 compiled entries and 335 direct native steps. The console
reported `lightweight_web_app_entry_transport_failed initial transport_error`.
The browser exited zero and the guard exited 125 for a surviving compiler
descendant. A separate direct connection showed the site's “Unable to load
site” page, with browser and guard exits zero. Live prompt submission remains
unverified.

Focused V tests used `edda834`, `-enable-globals -memory-limit 10G`, default
GC and `-gc none`. Preallocation checks used `-prealloc -gc none` and
covered first-batch installation, exception handling, async and generator
resumes, cached dynamic dispatch, and native property reads. The guard
exited zero for these checks and for the 70 benchmark-tool unit tests.
The upstream AST comparison reported 99 of 100 fixtures passing and exited
1 for the previously recorded `classes.js` difference.

## Explicit LibJS on December 2, 2026

The 5% advantage over Brave remains unmet. The benchmark now selects LibJS
explicitly and requires the runtime audit to show LibJS execution with the
JavaScriptCore context uninitialized. Both browsers wait for the author
bootstrap marker before the five-second settle. The original response bytes,
1024×768 viewport at 2× scale, unfocused capture, and PNG reference from
`chatgpt-home-20261104-v2` were used throughout. Each launch used a fresh
private profile and HTTP cache. OS filesystem and shader caches were retained.

LibJS skips lookup-key encoding when its native index is empty and remembers
resolved cache misses until a native entry replaces them. Declarative binding
scans compare owned UTF-16 spans. The bytecode cache helper skips launches
while another worker holds its cache lock. Each process handles up to 16 jobs
and refreshes its process image when the batch ends or its memory sample reaches
128 MiB. Queued jobs can still wake a helper on a later visit.

| Default-cache attempt | Vox main-process instructions | Raw Vox coalition instructions | Vox tasks started / exited | Brave coalition interval |
| --- | ---: | ---: | ---: | ---: |
| Initial build | 42,207,477,388 | 119,132,790,656 | 225 / 220 | 16,282,838,854–16,294,814,247 |
| Cache lookup and helper lock changes | 41,601,920,004 | 103,720,720,588 | 186 / 181 | 16,547,964,519–16,557,101,672 |
| Batched helper | 43,188,821,565 | 88,502,170,733 | 61 / 57 | 16,126,969,041–16,135,001,501 |
| Batched helper with compiler ownership checks | 41,674,077,941 | 77,802,761,120 | 63 / 59 | 15,817,669,005–15,826,063,174 |

Every row stopped after one attempted pair. The capture audit verified LibJS
execution on each Vox launch. Both browsers exited zero and their captures
matched the unchanged PNG reference. The Vox coalition gate rejected every
row because no stable ownership scan matched the task counts at the PNG
endpoint. The last attempt verified the running Clang driver and frontend by
executable, process ancestry and private input paths. Helper task counts still
changed across the final membership scan. The default-cache attempts grant zero
optimization credit. The first guard exited 1 after the rejected comparison.
The remaining guards exited 125 for compiler descendants present at teardown.

The Vox executable hashes were
`cce190bde3b0c420c6128b759ac7e8234c98f39910cdfc1256f0ecb35beb58bd`,
`d9230168d6f51694c6a6800a36b805307a281f59df35e2df28b59c69fb653de7`, and
`ac4fbdf39e055d412c38cdcbd93cc39fecebcfbd5412322d98166e73eaf83f67` for
both batched rows. All were managed parallel C production builds. Brave was
158.1.100.59. The host had 18 logical CPUs, with one-minute load at Vox launch
between 12.28 and 17.31 across these four attempts. Both counters start at
process or exclusive coalition creation. Vox stops at native PNG encoding.
Brave stops when the CDP screenshot response arrives.

The first interpreter-only diagnostic used the initial build and explicitly
set `VOX_LIBJS_NATIVE_CACHE=0`. Both browser processes and the guard exited
zero. Vox retired 37,408,677,302 and 37,777,486,594 instructions. Brave's
intervals were 16,016,035,281–16,057,670,787 and
15,952,443,841–15,968,729,960. This run isolated the foreground cost from
the optional native and bytecode caches.

The next interpreter-only diagnostic used the batched production executable.
Six alternating pairs passed content, pixel, ownership and browser exit
checks. The system volume ran out of space while publishing the seventh
Brave PID registry. That browser reached PNG capture, then the driver failed
before it could validate conformance and the kernel exit. The guard exited
120. This is a partial cohort.

| Pair | Vox launch instructions | Brave launch interval |
| --- | ---: | ---: |
| 1 | 38,919,405,917 | 15,789,079,936–15,797,460,623 |
| 2 | 39,009,176,517 | 15,849,096,945–15,862,020,022 |
| 3 | 37,981,397,376 | 15,600,858,417–15,622,735,265 |
| 4 | 38,203,498,156 | 16,082,639,901–16,094,743,528 |
| 5 | 39,106,355,862 | 15,849,114,233–15,860,496,834 |
| 6 | 38,178,139,511 | 15,970,234,060–15,987,648,126 |
| 7 | 37,784,859,594 | PID registry write failed |

The follow-up put the job output, PID registry and guard report on a private
RAM volume. All seven alternating interpreter-only pairs completed. All
fourteen browsers exited zero and passed the content and unchanged pixel
checks. The guard recorded 51 adopted PIDs and 842,448,896 bytes peak sampled
process-tree RSS. It exited 1 because the instruction target failed. Host
one-minute load at Vox launch ranged from 13.93 to 23.34. The Vox median
was **37,944,608,664** instructions and the Brave median lower bound was
**15,838,308,234**. The highest Vox count divided by the lowest Brave lower
bound was **2.4214**. This was a CPU-cost diagnostic with native caching
disabled. It grants no optimization credit for the default-cache workload.

| Pair | Vox launch instructions | Brave launch interval |
| --- | ---: | ---: |
| 1 | 37,664,875,394 | 15,865,324,476–15,908,161,751 |
| 2 | 37,982,257,981 | 15,761,314,368–15,768,033,419 |
| 3 | 37,767,896,420 | 15,834,661,454–15,835,191,574 |
| 4 | 38,101,512,691 | 15,736,208,451–15,737,395,023 |
| 5 | 38,103,681,528 | 15,838,308,234–15,851,822,791 |
| 6 | 37,683,182,430 | 15,887,755,874–15,896,303,423 |
| 7 | 37,944,608,664 | 15,898,516,114–15,901,960,036 |

The benchmark used `tools/chatgpt_browser_instructions.py --vox-js-engine
libjs --unfocused` with the archived manifest, unchanged document PNG and
retained Brave audit. Both interpreter cohorts set `VOX_LIBJS_NATIVE_CACHE=0`
in the private Vox launch environment. The pinned Brave executable hash was
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`. The
archive manifest hash was
`7b13757f970e2f615267938bd52f902b852da239962fa265660db813622923f7` and the
PNG reference hash was
`6e81a153394cf640168483ae1979025df0271c4886a6f44e83792d548106028e`.

A separate instrumented replay with native caching disabled recorded
41,551,313,302 main-thread instructions. `html_other_task` accounted for
19,844,957,074 exclusive instructions over 1,041 calls. That bucket covers
several event-loop task sources. The explicit JavaScript entry scopes measured
717,585,078 exclusive instructions over 100 calls. These scopes leave task
callbacks and other unclassified work outside the JavaScript total. The
diagnostic used a direct launch and inherited its caller's coalition, so only
the main-thread scopes are used here. The browser and guard exited zero.

The batched executable passed the LibJS headless smoke and a helper process
check that held the cache lock, verified that 20 jobs stayed queued, then
released the lock and verified that the whole queue drained. A separate
preallocation check compiled cold code, executed native code in the same VM,
and reopened the cache in a fresh process with `/usr/bin/false` as compiler.
The reopening had four native entries and four cache hits. The callback
result and the caught exception matched in both processes.

V `edda834` ran `native_code_cache_test.v`, `native_entry_cache_test.v`,
`native_lookup_index_test.v`, `binding_lookup_test.v` and `code_cache_test.v`
with `-cc clang -enable-globals -memory-limit 10G` in default GC and `-gc none`.
The native cache and bytecode completion suites also passed with
`-prealloc -gc none`. All 69 benchmark unit tests passed. The upstream AST
comparison matched 99 of 100 fixtures. `classes.js` still differs in the
class constructor's `uses-this-from-environment` metadata. No whole-page
optimization credit was established, so the broad performance verification
threshold did not advance.

The live homepage loaded with the configured SOCKS route in a fresh guest
profile, with 3,008 LibJS execution generations and the JavaScriptCore context
uninitialized. The browser exited zero and logged a lightweight web app
transport error. The guard exited 125 for remaining compiler descendants. A
direct run without the route timed out waiting for the composer. No live
conversation or live performance comparison was part of this checkpoint.

## Earlier JavaScriptCore measurements

The target was **20B instructions** for the frozen ChatGPT launch-through-PNG workload. The absolute-descendant measurement diagnostic observed a **24.237B** candidate median and **24.223B** for its full-layout control. Ranges overlapped and no page savings were credited. All 20 captures passed content and exact pixels, and 416 final focused test executions passed. The four-pair cohorts fell below seven-pair acceptance. The [verification receipt](performance/chatgpt-absolute-measurements-verification-20261106.json) retains every observation.

The requested 5% advantage over Brave remains **unmet**. The latest complete
seven-pair cohort uses executable
`8a1e86fa09d39144053b74e3df2b6703701d67d85c2b6dfdae02656fd12a2dcb`.
All fourteen fresh browser captures pass content, readiness, JavaScriptCore
bootstrap, unchanged reference pixels and browser/kernel exits.

| Launch through encoded document PNG | Retired CPU instructions |
| --- | ---: |
| Vox median | 30,006,382,557 |
| Brave median lower bound | 16,334,249,687 |
| Highest Vox upper bound | 30,273,445,119 |
| Lowest Brave lower bound | 16,231,931,273 |

The conservative observed ratio is **1.8651**. The exact gate fails:
`100 * 30273445119 > 95 * 16231931273`. No samples are excluded. Both engines
use exclusive coalition counters and the original single SOCKS capture, author
scripts, five-second unfocused settle, empty private profiles/caches, 1024×768
viewport and scale 2. OS filesystem/shader caches remain retained. The boundary
includes browser/window startup and PNG encoding; Brave also includes CDP PNG
delivery. GPU execution and outside services remain excluded.

Host contention is substantial: starting load averages for Vox captures span
35.76–91.49 on 18 CPUs, while frame checkpoints range 212–310. An instrumented
compiler and other host work ran concurrently. This verifies a failed target on
this pinned build; it does not attribute historical count differences to an
individual optimization or establish live-site performance. The guard adopts
51 process identities and peaks at 1,846,689,792 bytes. Driver/guard child exit
one reflects the failed target, with all browser/kernel exits zero. No broad
checkpoint is due and no qualifying catalog entry is added.

The [sealed-profile and seven-pair receipt](performance/chatgpt-sealed-profile-20261105.json)
links all counters, PNGs, ownership audits, host observations, commands, guards
and build identities in verified durable archives. Earlier cohorts remain below.

A newer four-pair animation-clock diagnostic observes 1.860% fewer candidate
instructions than its matched control, with exact pixels and 47 broad checks
passing. It remains below seven-pair acceptance and above Brave's count; see
[HTML animation clock ownership](#november-5-html-animation-clock-ownership).

The latest four-pair URL-input-cache diagnostic observes **3.432% fewer
instructions than its matched base-only control**, with exact page pixels and
32 focused plus 47 broad check jobs passing. Its production bundle uses parallel
C/ThinLTO; the comparison pins one executable for both variants. Each diagnostic
has its own control. The Brave target remains unmet; see
[admitted URL input caching](#november-5-admitted-url-input-caching).

## Previous complete baseline

The requested 5% advantage over Brave remains **unmet**. The earlier complete
cohort uses production executable `95bb7c3db15e05f49facaac092c1e83c012adddaed3c24c3ad74d4a452b21240`
and seven alternating fresh Vox/Brave pairs. All fourteen observations exited
successfully and matched the retained document PNG exactly, with complete content,
readiness, bootstrap and ownership audits.

It uses the authorized replacement fixture, now committed under
[`Tests/Browser/Brave/archives/chatgpt-home-20261104-v2`](../Tests/Browser/Brave/archives/chatgpt-home-20261104-v2).
Its reference was established once and validated in two additional fresh Brave
replays before measurements. Raw evidence is also packaged in version control
so another `Build/` cleanup will not remove it.

| Launch through document PNG encoding | Retired CPU instructions |
| --- | ---: |
| Vox median | 33,643,398,375 |
| Brave median lower bound | 20,843,396,122 |
| Highest Vox upper bound | 33,852,620,702 |
| Lowest Brave lower bound | 16,834,385,510 |

The conservative observed ratio is 2.0109. The exact gate fails:
`100 * 33852620702 > 95 * 16834385510`. Every sample is retained, including the
lower-count seventh Brave observation. All browser/kernel exits are zero; driver
and guard child exits are one solely because the requested threshold fails.
Exact counts, commands, identities, ownership audits and boundaries are in the
[replacement receipt](performance/chatgpt-baseline-20261104-v2.json), with
[complete controlled-job evidence](performance/chatgpt-baseline-20261104-v2-evidence.zip).
No qualifying entry is added to `OPTIMIZED_SITES.md`.

The workload replays the new anonymous homepage captured through SOCKS; all
measurement runs use disk replay without forwarding. Original author scripts remain
enabled under JavaScriptCore; the homepage bootstrap executes. Both engines
use a 1024×768 CSS viewport, scale 2, unfocused documents, five-second settle
period and fresh private profiles/caches. OS filesystem and shader caches are
retained. Exclusive resource-coalition counters include startup and exited
helpers; GPU execution and outside services are excluded. Brave's endpoint
also includes CDP PNG delivery. These are startup/capture workflow counts,
with no live-site, signed-in conversation, isolated-render-time or FPS claim.

The earlier `401745782b25...` cohort recorded Vox/Brave medians of
32,363,448,715 / 16,375,554,889 and a conservative ratio of 2.0535. Its raw
`Build/` inputs were deleted by disk cleanup; historical counts survive in the
[earlier receipt](performance/chatgpt-instructions-20261104.json). The replacement
does not reconstruct those deleted source bytes. Its reference PNG happens to
have the same `6e81a153...` byte hash, but differing archives prevent crediting
instruction changes across these workloads.

The first replacement attempt timed out at the CDP socket's generic fifteen-second
limit before recording any response. The corrected watchdog completed the page
and saved 311 response URLs. The raw capture remained unsealed because the
homepage and two preparation endpoints varied during that navigation. Disk-only
sealing preserved the first response for each URL and all alternate bodies;
no further fetch or body substitution was used. This frozen-response fixture
does not emulate request-dependent APIs or establish chat-submission behavior.

The capture fixes pass 34 tooling tests and a real loopback Brave check of HTML,
module JavaScript, binary bodies and redirects. Browser profiles remain in
`Build/`; the source fixture, reference and capture provenance are committed.

The probed native ink scan showed a 144,206,062-instruction conservative saving
in its matched component-library page trials. Its broad checkpoint passed ten
native scripts, SVG ASan, 100 exact upstream AST cases and twenty screenshot
checks with unchanged references/tolerances. Literal media-query caching and
primitive URL string projection are committed and execute in the production
page. Their focused checks pass in both GC modes, including controls. URL
projection improves the isolated component test, but whole-page trial ranges
overlap, so it receives no conservative page-level instruction credit.

An earlier seven-pair attempt failed because a preexisting interactive Brave
window spawned a new renderer during measurement. Commit `9dfcb790e` verifies
the new helper's pinned ancestry, creation times, executable and separate
coalition before excluding it; ninety counter/harness tests pass. The failed
cohort is retained. This audit correction earns no engine optimization credit.

## V compiler profile

The requested `v -profile` diagnostic now completes on the same saved page with
the original scripts, bootstrap marker and **zero differing pixels**. It uses
`-profile - -profile-no-inline -profile-fns main__main`, an instrumented `-O1`
standalone executable, and the canonical installed native libraries. Generated
compiler inputs and the executable are pinned; the shared source checkout
changed during generation, so this identifies an executable rather than a clean
source commit. No app bundle or source tree was copied.

| V function boundary | Calls | Inclusive ms | Self ms |
| --- | ---: | ---: | ---: |
| `end_chromium_text_scroll_layer` | 43 | 3,779.516 | 3,779.516 |
| `array.get` | 166,018,177 | 1,592.800 | 1,592.800 |
| `ModuleHost.supply` | 265 | 12,975.292 | 1,157.963 |
| `Runtime.call_engine_function` | 2,887 | 8,312.833 | 924.719 |
| `BrowserApp.draw_command` | 609 | 1,198.354 | 836.845 |

These are instrumented elapsed times. Self time includes native/JavaScriptCore
calls, waits and instrumentation overhead; it cannot separate CPU work from
GPU or OS waits. Inclusive rows overlap, and a recursive function's aggregate
inclusive time can exceed the run's wall time. The main-thread scope excludes
V module initialization and unscoped background-thread counters.

Short-settle captures ended before the author bootstrap and are retained as
failures. The successful diagnostic explicitly uses a **30-second settle**,
versus five seconds for acceptance. Its standalone filter-worker entry also
differs from the production minimal helper. It earns no instruction or Brave
acceptance credit. The [profile receipt](performance/chatgpt-v-profile-20261104.json)
records all attempts, rankings from the 11,269-function report, input identities,
compiler flags, memory guards and the raw report hash. The original 5% goal remains open.

Summarize the retained raw report with:

```sh
python3 tools/summarize_v_profile.py \
  Build/chatgpt-v-profile-20261104-1230/current-settled/profile.txt \
  --output Build/chatgpt-v-profile-20261104-1230/current-settled/summary.json
```

The summary tool's eight tests cover units, independent rankings, mixed-process
duplicate rejection, malformed counters and negative-self diagnostics.

## Selective performance collection experiment

An offline audit of 292 saved scripts found four review candidates. Existing
EasyPrivacy rules already block ChatGPT's event endpoints. The analytics module
has eight static importers, and native telemetry also performs service-worker
cleanup and lifecycle work, so a filename-based block would remove required
behavior. The [tracking audit](performance/chatgpt-tracking-audit-20261104.json)
retains the dependency graph and rule decisions.

The comparison tool now accepts `--script-policy chatgpt-home-performance` for
an explicit experiment on the sealed anonymous homepage. It verifies the exact
manifest and script hashes, creates an independent derived fixture, and bypasses
performance collection while preserving the module's exports, promise contract,
queue/observer cleanup and original fallback for other pages and authenticated
users. The HTML and other scripts retain their original bytes. Both browsers
receive the same changed script policy; this supplies no engine optimization
credit or live-site result. Default production filtering is unchanged.

A separate `--policy-diagnostics` run confirms that the guard executes in both
engines, with bootstrap completion and exact pixels in all four captures. Eight
uninstrumented observations then alternate original/suppressed/suppressed/original
policy pairs, using production executable
`19356cf6d7702f408fcb22c0a4a9ebdd40d069d6c3da630ecdd3af77ff80619e`.

| Two-trial diagnostic median | Original instructions | Suppressed instructions |
| --- | ---: | ---: |
| Vox | 33,536,277,314.5 | 33,139,297,591 |
| Brave lower bound | 16,369,831,910 | 16,358,415,242.5 |

The observed Vox median reduction is 1.184%; the small cohort's conservative
reduction is 205,996,983 instructions (0.616%). Brave's ranges overlap. All eight
browser/kernel exits are zero and every content/pixel check passes, with stable
inputs. Each one-pair API invocation retains its ordinary summary error because
that summary requires two pairs. Aggregating the two retained pairs per policy
provides diagnostic statistics only; the seven-pair acceptance minimum remains
enforced. Host load is 42–45 on 18 logical CPUs, limiting attribution.

Both original trials request the performance module twice and web-vitals once;
suppression requests neither, while native telemetry and service-worker cleanup
remain requested in both engines. Complete original web-vitals execution in Vox
is unproven. Visible homepage correctness does not establish signed-in or chat
submission behavior. Suppressed Vox still costs about twice Brave. The
[experiment receipt](performance/chatgpt-performance-policy-20261104.json)
preserves exact counts, all attempts, hashes, ownership audits, commands and guard
exits. The original 5% goal remains open.

## URL ASCII classification

The next engine change replaces repeated character-array scans with bounded
64-bit membership masks. It covers forbidden host characters and all nine
percent-encode sets. Unicode, invalid code-point values and the boundary between
the two ASCII words retain their original behavior. The earlier V profile
recorded 1,057,335 host checks and 2,798,357 extra-character membership checks.
The original implementations remain available with
`VOX_DISABLE_URL_ASCII_MEMBERSHIP=1` for matched controls; a separate
`VOX_URL_ASCII_MEMBERSHIP_DIAGNOSTICS=1` run verifies both optimized paths.

All 103 URL cases pass in both GC modes with both implementations, including an
independent exhaustive comparison across U+0000–U+10FFFF and large invalid
values. Candidate verification combines twenty passing files with the recovered
file-origin test. That preexisting test required sum-type method dispatch before
narrowing for the current compiler; every assertion is retained. The initial
cached bridge-link failures and original narrowing failures remain recorded.

A separate optimized component benchmark parses and serializes the saved
archive's 305 response URLs one hundred times. Its matched
control/candidate/candidate/control trials preserve the same result checksum.

| 30,500 URL parse/serialize operations | Retired CPU instructions |
| --- | ---: |
| Control median | 1,957,572,915.5 |
| Candidate median | 1,817,028,482 |
| Conservative reduction | 134,270,407 |

The component median falls 7.18%. These counters cover the parsing loop only,
excluding launch and input loading; they do not establish a page or Brave gain.
Original author scripts remain unchanged. The
[URL optimization receipt](performance/chatgpt-url-ascii-20261104.json)
records the exact commands, raw counts, checks and production validation status.

The initial production page validation was pending. The first shared replacement failed at
linking when the disk filled; the next attempt also failed with insufficient
space and could not finish its guard receipt. Space later became available and
another shared build began. The completed bundle available during the bounded
wait lacks the URL masks, so it cannot validate this code. The failed attempts
and the pending build are recorded; one earlier failed receipt disappeared
during external disk cleanup, and the receipt distinguishes its captured
transcript from original files. No page instruction saving, broad-cadence
advance or Brave acceptance credit is claimed for this change yet.

Production executable
`0994c97bdcaddf9dedbcbcea73c1b6c97e1d41323c10b0324df0867284787d7f`
now contains the URL masks. A fresh process passes the embedded JavaScript DOM
mutation/click checks and native wheel-routing checks with stable executable and
runtime input identities. This is startup evidence, not a ChatGPT page result.

The first page-test preflight found that cleanup had also removed the old
pixel-diff helper. Its replacement passes independent exact/mismatch controls.
A recovery survey then found the original sealed archive and retained PNG/audit
missing, with no matching copy in the surveyed repository manifests, document
PNGs, named ChatGPT directories or default Vox page caches. No browser comparison
launched, no page was downloaded again, and no reference was regenerated.

The comparison driver now verifies retained input files and archived body hashes
before creating an output directory or starting browser setup. Twenty-eight
focused tooling tests pass, including missing inputs, corrupt/deleted bodies,
the audit's companion PNG, executable checks and input preservation. The
[production follow-up receipt](performance/chatgpt-url-ascii-production-20261104.json)
records the startup, recovery, preflight failure and exact missing-input hashes.
The original single-download restriction requires authorization before replacing
the lost fixture with a fresh SOCKS capture and a separately labelled baseline.

That authorization was subsequently supplied by the user's continuation. The
replacement above now completes production page validation. A separate two-pair
diagnostic confirms both URL mask paths execute on this exact production build.
All four diagnostic captures and eight uninstrumented matched captures pass the
same pixel/content checks with stable inputs.

| Two matched Vox trials per implementation | Launch-to-PNG instructions |
| --- | ---: |
| Scanning control median | 33,693,295,061.5 |
| Mask candidate median | 33,621,009,236.5 |
| Conservative reduction | −115,247,033 |

The median point reduction is 72,285,825 instructions, but the trial ranges
overlap. The URL masks receive zero conservative page credit, and the cumulative
5,000,000-instruction broad-check cadence does not advance. Their isolated 7.18%
component gain is not a whole-page gain. The replacement receipt retains every
control, candidate and diagnostic observation separately from the seven-pair
Brave comparison. No reference or tolerance was changed to obtain credit.

## Contoured compositor leaves

Commit `6d335d14a` avoids a redundant leaf raster when an isolated compositor
picture already owns the complete contoured fill, border or shadow. The existing
clip, ink-bound and deferred-publication guards retain the ordinary fallback,
including a full redraw if publication fails. The focused native checks cover
162 exact scenes and guard/failure cases, plus 24 existing exact Brave
picture/native cases, at both raster scales.

Two separate page diagnostics verify that each capture records 32 contour calls
and defers three eligible leaves: two shadows and one border. Loader logs verify
the candidate native library. Four uninstrumented captures then alternate
control/candidate/candidate/control in the same installed executable and candidate
bridge. All twelve Vox/Brave diagnostic and matched captures retain the original
author scripts and pass unchanged pixel/content checks, with stable inputs.

| Two matched Vox trials per implementation | Launch-to-PNG instructions |
| --- | ---: |
| Ordinary leaf control median | 33,255,021,540 |
| Deferred leaf candidate median | 33,050,893,475 |
| Conservative reduction | −127,861,982 |

The median point reduction is 204,128,065 instructions, but the ranges overlap.
This change receives zero conservative whole-page credit and does not advance
the 5,000,000-instruction broad-check cadence. The selected library is unpublished;
these fresh production-executable processes establish component validation, not
production-bundle acceptance. The original 5% Brave goal remains open.

The [contour receipt](performance/chatgpt-contour-defer-20261104.json) retains
every count, command, guard exit and identity, including the two preflight failures
that occurred before compilation/browser launch. Its linked evidence archive
preserves raw logs, counters, audits and PNGs independently of `Build/` cleanup.
No additional live download or reference/tolerance change was made.

## CSS numeric dimension iteration

The retained V profile recorded 713,035 calls to numeric-type entry selection.
Commit `22f933332` replaces the repeatedly allocated seven-dimension vector with
a fixed array, retaining the order and all eleven callers' numeric algorithms.
The profile used the earlier archived page; a production run on the replacement
fixture is still required before attributing a whole-page gain.

All 78,125 combinations of absent, zero, negative and positive exponents pass in
default GC, `-gc none`, and `-prealloc -gc none` modes. The checks cover dimension
matching, copying, inversion, percentage hints, cancellation and serialization
order. Another 32 existing calculation/resolution tests pass in both GC modes.
Under `-prealloc`, 4,096 visits to the dimension list consume zero arena bytes.

An optimized component benchmark compares the old dynamic-list selector with
the public fixed-array selector in one executable. All four alternating trials
verify equal results over the complete exponent corpus before measurement.
Counters surround 781,250 selections, excluding corpus construction and launch.

| Two component trials per implementation | Retired CPU instructions |
| --- | ---: |
| Dynamic-list control median | 126,292,238.5 |
| Fixed-array candidate median | 24,950,272.5 |
| Conservative component reduction | 100,538,370 |

The component median falls 80.24%. This is not a page or Brave gain and receives
zero whole-page credit or broad-cadence advance. The latest completed production
bundle recorded in the receipt predates this CSS change. Shared builds own the
pending replacement; no duplicate production build was queued.

The first optimized component compile also exposed a deprecated `usize` in an
existing allocator helper. Commit `1d90f6b86` uses explicit 64-bit address
arithmetic. Production-mode idle-page retirement and cross-thread pool tests
pass, followed by the successful optimized component build.

The [numeric iteration receipt](performance/chatgpt-numeric-iteration-20261104.json)
and its linked evidence archive preserve every compile attempt, command, guard,
counter, checksum and source identity, including the one-off benchmark input.
Production ChatGPT validation and the requested 5% Brave advantage remain open.

Production executable
`8eeafcba18c3a7fa5b216063dc3b3785eb1c179d9cd9ff6e5015088f0e064269`
now contains the numeric-array change. Five fresh Vox observations pass the
unchanged pixel, complete content and author-bootstrap checks. Their surrounding
browser comparison attempts are both invalid and receive no instruction credit.

The first seven-pair attempt stopped after pair two: its ownership audit rejected
new renderers of a pinned, unrelated interactive Brave root whose command had no
arguments. Commit `c1dd3bbc5` recognizes an exact executable command as well as
one with arguments, retaining creation-time, ancestry, executable and separate
coalition checks. Twelve focused ownership tests and 264 instruction-tool tests
pass. A live identity check confirms three surviving rejected helpers belong to
the older interactive root and its separate coalition.

The corrected protocol completed three pairs and a fourth Brave observation,
then rejected the cohort because a new shared production bundle replaced its
pinned inputs. All eleven observations across both attempts remain recorded;
neither partial cohort can satisfy the seven-pair acceptance rule. The
[production follow-up](performance/chatgpt-numeric-production-20261104.json)
preserves the failures, tool checks, input identities and raw evidence. There is
no isolated page credit for the numeric change: these different browser builds
do not supply a matched control.

## Animation arena ownership scans

The earlier V profile recorded 495,660 conservative scans of retained animation
style records. Commit `0ab6f0528` reads each settled arena's address envelope once
per record, rejects words outside it, and keeps the exact block-ownership check
for possible matches inside it. Holes between mapped blocks remain unowned.
`VOX_DISABLE_ANIMATION_SAMPLE_WORD_PREFILTER=1` retains the original scalar loop
for matched controls.

Sixteen focused runtime executions pass: byte boundaries at every candidate word
position, block starts/ends, unrelated pointers, partial words, empty/reset/
released arenas, and existing typed-payload, property-page, density-projection
and target-storage lifetime cases. Candidate, scalar-control and poisoned-arena
runs preserve the same ownership decisions. Default GC, `-gc none` and production
`-prealloc` platform checks also pass.

| Two component trials per implementation, 256,000 records | Retired CPU instructions |
| --- | ---: |
| Scalar control median | 233,335,805 |
| Prefilter candidate median | 201,916,609 |
| Conservative component reduction | 31,275,652 |

The component median falls 13.47%; it excludes browser launch and rendering.
Separate fresh production processes on executable
`666161a760ca7d580cfba54d07d4a2cc1a24ab465065dafb18f53980e3b9d968`
confirm that the optimized CSS branch executes on the replacement ChatGPT page.
Both diagnostic pairs and all four uninstrumented matched pairs pass unchanged
pixels, complete content, script bootstrap and kernel-exit checks with stable
inputs. Both browsers use their canonical installed bundles and the original
author-script bytes; no library is injected.

| Two matched Vox trials per implementation | Launch-to-PNG instructions |
| --- | ---: |
| Scalar control median | 33,088,309,954.5 |
| Prefilter candidate median | 33,073,731,227 |
| Conservative reduction | −299,880,878 |

The whole-page ranges overlap. The median point reduction is only 14,578,727.5
instructions, so this change receives zero conservative page credit and no
5,000,000-instruction broad-cadence advance. The 5% Brave target remains unmet.

A subsequent native stack sample used a different 15-second settle. Its Vox
document retained exact content/bootstrap but differed in 25,320 pixels within
a 334×80 device-pixel cookie-button rectangle, with maximum channel error 13.
That exploratory attempt stopped after one pair and receives no performance
credit; its native trace and both browser observations are retained. The
five-second diagnostic and matched captures above remain separate and exact.

The [arena scan receipt](performance/chatgpt-arena-words-20261104.json) and its
linked evidence archive preserve every test, failed compile, diagnostic,
control/candidate count, PNG, audit, native sample, input identity and guard exit.

## Tab favicon discovery

The exploratory native trace also showed repeated document-head walks and
`link_relations` parsing beneath chrome favicon updates. That failed sampled
capture supplied a hypothesis only. Commit `1f8baee0b` caches discovery using
document identity, tree and attribute versions, document/base URLs and encoding.
The new DOM attribute version tracks edits that leave tree structure unchanged.
Chrome retains owned strings and scalar identities, and reuses the strings when
an unrelated attribute edit invalidates discovery without changing either URL.
The original live scan remains available with
`VOX_DISABLE_TAB_FAVICON_DISCOVERY_CACHE=1`.

Five focused cache cases pass with default GC and the production allocator,
including the original control and poisoned-memory runs. They cover live href,
rel and node-backed attribute edits, head tree order/removal, base/document/about-
base URL changes, encoding, empty results, navigation and retired caller/document
storage. The allocation checks verify 128 warm lookups add zero arena bytes and
128 unrelated invalidations retain fewer than 1,024 base-arena bytes. Separate
DOM-version, base-element lifecycle and existing favicon image/fallback checks
also pass. The final cache suite was recompiled after the string-retention
refinement; prerequisite results retain their earlier source identities.

Production executable
`7aa5ec34a86aaf97eb46225343d5b608d9d01b74901b9c82c192790ecce0b489`
contains the final retention guards, verified in its frozen generated function.
Two separate diagnostic pairs confirm both initial scanning and cached lookups
execute on ChatGPT. All four captures pass unchanged pixels, complete content,
author bootstrap and kernel-exit checks with stable inputs. Four captures from
the preceding implementation revision remain separately labelled.

The uninstrumented control/candidate cohort stopped in its first pair. Vox's
control observation completed, but Brave's ownership audit rejected a transient
crash handler and code-sign cleanup helper outside the measured coalition. Both
were observed with parent PID 1 and had exited before a later identity survey;
their earlier ownership cannot be established. No candidate observation,
instruction reduction or acceptance statistic can be computed from that cohort.
It receives zero page credit and no broad-cadence advance. The 5% Brave goal
remains unmet.

Commits `9c4f681b5` and `8fb5d3f23` enrich future failure receipts with creation
times, executable paths and coalition identities through two observations. These
extra reads run only for rejected helpers; every ownership rejection remains in
place. The final 268 instruction-tool tests and 15 helper-identity tests pass.
This diagnostic improvement does not repair the earlier cohort.

The [favicon discovery receipt](performance/chatgpt-favicon-discovery-20261104.json)
links durable raw commands, compiler/runtime identities, guards, audits, PNGs and
every attempt. Trials use the retained SOCKS capture and original author-script
bytes, with no additional live download or reference/tolerance change.

The subsequent [favicon follow-up receipt](performance/chatgpt-favicon-followup-20261104.json)
records a complete, separately pinned cohort using production executable
`5aea11987f231d53605b77e66b3e53ea13be353e0a585710cd86be6e774fddf4`.
The ownership checks remain unchanged. Two diagnostic pairs confirm live
discovery and cached lookup, and four uninstrumented alternating browser pairs
complete with exact pixels, content and author bootstrap. All browser and kernel
exits are zero, adopted browser RSS is accounted for, and inputs stay unchanged.
Vox's implementation order is control, candidate, candidate, control.

| Two matched Vox trials per implementation | Launch-to-PNG instructions |
| --- | ---: |
| Original discovery median | 33,730,590,481.5 |
| Cached discovery median | 33,454,034,495 |
| Conservative reduction | 72,701,625 |

The median reduction is 276,555,986.5 instructions, or 0.820%. The conservative
reduction subtracts the highest candidate count from the lowest control count.
This is a small matched experiment on one pinned build; shared host contention
and every raw count remain recorded. It does not establish seven-pair acceptance
against Brave. The mixed control/candidate cohort's worst Vox/Brave ratio is
1.7934, and the 5% Brave target remains unmet.

The saving crosses the 5,000,000-instruction regression threshold. The completed
47-job checkpoint includes six pixel-diff controls, 20 visual cases, 11 native
renderer tests, and all 100 upstream AST fixtures with default GC and `-gc none`.
Seventeen visual cases are exact, including all nine SVG mutation cases; the
other three pass their existing canonical tolerances. Every compile and runtime
guard exits zero. Visual checks pin a later completed production bundle
independently; they do not replace the performance cohort's executable identity.
The broad-check instruction cadence resets after this checkpoint. The earlier
ownership-rejected attempt remains retained in its original receipt.

## Overlapping scroll-raster rows

Commit `19ab7a17f` forms the union of exposed and damaged device-row intervals
before storing the final canvas in the scroll raster ring. Damage rectangles can
cover the same rows even when they are separate horizontally. The planner uses
a fixed 49-entry stack array, bounds every interval, and merges adjacent or
overlapping ranges without allocating. The existing pitched ring-copy helper
stores each resulting range once.

The planner passes 39,000 coverage/canary cases plus `SIZE_MAX` boundaries.
Another 395,136 scalar/union pixel cases exercise every tested ring origin,
padded pitches, zero/full/partial exposed strips, and zero through 48 damage
rectangles. Both suites pass normally and with AddressSanitizer and
UndefinedBehaviorSanitizer. Existing scroll-raster regression checks pass too.

Production executable
`4d55ec4468623f9d2449dd9fef4c3a34515da8ce9a0a99faf33035cab142bc34`
contains the development implementation, verified against its frozen compiler
input. Two separate diagnostic pairs pass exact content, author bootstrap,
pixels and exits; each Vox run reports an initial union avoiding 72 duplicate
rows across 16 input ranges. The optional diagnostic in this bundle predates
the extra owner/dimension fields; its uninstrumented planner and copying work
match the committed implementation.

| Two matched Vox trials per implementation | Launch-to-PNG instructions |
| --- | ---: |
| Original separate stores median | 31,527,939,267.5 |
| Union stores median | 32,154,424,113.5 |
| Conservative reduction | −701,563,198 |

All eight uninstrumented browser captures pass with stable inputs. The candidate
median regresses by 626,484,846 instructions, or 1.987%. It also completes 250
and 266 settling frames, compared with controls' 196 and 220. A layout checkpoint
differs too, and shared host load is high and variable. These differences leave
causal attribution unresolved; reduced duplicate copying has not established a
whole-page gain. No saving or broad-cadence advance is credited.

Commit `4debf9168` therefore keeps the original default and requires
`VOX_ENABLE_SCROLL_RASTER_ROW_UNION=1` to opt into the experiment.
`VOX_DISABLE_SCROLL_RASTER_ROW_UNION=1` still forces the original path. The final
focused suites repeat every case and compare default, forced scalar and explicit
union results in both sanitizer modes. They all pass. At that point, production
validation of the final opt-in gate was pending; the earlier measured executable
could not validate code added afterward.

The [row-union receipt](performance/chatgpt-row-union-20261104.json) links both
focused revisions, all diagnostic and matched observations, PNGs, counters,
commands, host loads, frozen function excerpts and memory-guard exits. The
original 5% Brave goal remains unmet.

The subsequent [production gate receipt](performance/chatgpt-row-gate-20261104.json)
closes that validation gap using completed production executable
`6e17496ff30b300a11d6d015d162d4e8a9ed40e5b6717f6ecd0c96d12724d332`.
Its frozen planner, ring-copy helper and complete store function match the final
opt-in source. Four fresh Vox processes run default/opt-in/opt-in/default,
interleaved with four Brave references. All eight captures pass exact pixels,
content, bootstrap and zero browser/kernel exits, and every input identity stays
stable. Default runs report no union execution; both explicit opt-in runs report
72 duplicate rows avoided across 16 input ranges merged into 13 at 2048×1536.
The diagnostic confirms the final gate and content, with no performance credit.
The original page regression remains retained, and the broad cadence stays zero.

## Follow-up diagnostic boundaries

The [frame-phase receipt](performance/chatgpt-frame-phases-20261104.json) preserves
two new instrumented pairs with the same five-second frozen workload and
production executable `4d55ec4468623f9d2449dd9fef4c3a34515da8ce9a0a99faf33035cab142bc34`.
`VOX_DIAGNOSTIC_FRAME_PARTS=1` records explicit frame boundaries, while
`VOX_DIAGNOSTIC_STYLE_REASONS=1` records cumulative style-update visit counts.
All four captures pass unchanged pixels, content, bootstrap and exits, with
stable executable, library, fixture and tool identities.

| Process instructions within frame intervals | First Vox run | Second Vox run |
| --- | ---: | ---: |
| Completed frames | 169 | 177 |
| Document replay intervals | 5,960,598,681 | 5,833,710,358 |
| Chrome update intervals | 35,274,221 | 41,735,361 |

These are differences of current-process cumulative counters at ordered frame
boundaries. Concurrent threads in that process can contribute. They are not
exclusive function costs or the separately measured coalition totals. Other
consecutive log intervals ending at `build_boxes` accumulate 12.16–12.32 billion
instructions, but include preceding style, event-loop and concurrent work; those
numbers cannot be attributed to the box builder alone. Full-document style
updates visit 2,681 elements in each run, and node-specific updates visit 1,925.
The measurements identify replay and style/layout preparation as further areas
to investigate. They provide no optimization credit.

Three additional native sample files contain process/image metadata but no
thread stacks or call graph. The first twelve-second sampler also exceeded its
twenty-second finish wait. Two later three-second samplers exit zero and their
four browser captures pass, but their empty graphs remain unusable for hotspot
attribution. The receipt retains the failed attempt and both subsequent files;
a successful sampler exit or present output file is not profiling evidence.

## Unit-opacity integer compositing

Commit `ba84455e0` replaces float normalization and fused arithmetic with an
exact NEON integer calculation for mixed-alpha spans at group opacity 1 and
round-to-nearest mode. It computes `s + round(d * (255 - a) / 255)` with bounded
16-bit products and saturating byte addition. The odd denominator has no
half-level ties. Empty and fully opaque vector blocks retain their existing
shortcuts; scalar tails, other opacities and other rounding modes retain the
previous arithmetic. `VOX_DISABLE_UNIT_OPACITY_INTEGER=1` selects the original
float SIMD control.

The independent float/FMA oracle matches all 134,217,728 exhaustive pixels in
both ordinary and AddressSanitizer/UndefinedBehaviorSanitizer runs. Coverage
includes every source/background byte and source coverage at eight opacities,
varying backdrop alpha, invalid premultiplication, saturation, unaligned buffers,
in-place output, vector tails, runtime control selection and rounding modes.
Each run also passes 33,280 ink-bound cases. Native integration passes 144
shared-layer scenes, 720 exact raster comparisons and empty-prefix ownership,
backdrop and cleanup checks.

Tooling commit `336f4cf49` adds a component benchmark. Every scene composites
2,097,152 pixels across repeated 2048×128 surfaces. Process instruction snapshots
bracket the compositing loops; input construction, checksums, startup and
teardown are excluded. Two uninstrumented observations per implementation run
in control/candidate/candidate/control order, followed by a separate diagnostic.
All scene checksums match.

| Component scene | Float control median | Integer candidate median | Conservative reduction |
| --- | ---: | ---: | ---: |
| Mixed alpha | 53,838,610 | 14,168,321.5 | 39,418,080 |
| Mixed, empty and opaque blocks | 22,545,696 | 9,355,027 | 13,184,623 |
| Sparse mixed alpha | 9,467,415.5 | 7,012,723 | 2,440,446 |
| Opaque | 7,870,157.5 | 7,861,708.5 | 0 |
| Empty | 6,551,063.5 | 6,550,963.5 | −25 |

The mixed-alpha median reduction is 73.684%; mixed blocks improve by 58.506%
and sparse blocks by 25.928%. The unchanged and negative controls remain in the
report. These component results do not establish a ChatGPT saving.

A separately compiled current graphics library was inserted into the latest
completed browser for two diagnostic Vox/Brave pairs. All four captures pass
unchanged pixels, content, bootstrap and exits with stable inputs. The selected
library is logged, but neither Vox run reports an executed mixed-alpha integer
span. The older main executable still contains its previous static compositor;
these diagnostics cannot establish eligibility of the new main-executable path.
At that point no unprofiled page comparison or broad-cadence advance was
credited, and whole-browser validation required a newer shared production build.
The production follow-up below establishes execution of the integer path, with
no confirmed page-level saving. The 5% Brave target remains unmet.

The [unit-opacity receipt](performance/chatgpt-unit-opacity-20261104.json) links
all focused checks, component counts, both exact diagnostic pairs, source and
library identities, commands, host loads and actual memory-guard exits. It also
retains the initial benchmark compile failure caused by a POSIX macro hiding
Darwin libproc types; the same source compiles after removing that flag. No
additional live download, altered script, reference or tolerance was used.

## Refreshed V profile

The [fresh V profile receipt](performance/chatgpt-v-profile-refresh-20261104.json)
records a separate `v -profile - -profile-no-inline -profile-fns main__main`
diagnostic. It uses a standalone signed executable, C `-O1`, thread-local profile
scope and a thirty-second diagnostic settle. JavaScriptCore executes the original
author bootstrap, all content checks pass, and the document is pixel-exact to the
unchanged retained reference. All 11,305 function rows are unique and no self
time is negative. No production bundle or source tree was copied.

Initial source sealing rejected a repository input change during V generation.
That failure remains retained. A separate diagnostic sealed the unchanged
generated C and its native/link inputs with normal checks. Its generated,
preprocessed and executable hashes identify the diagnostic; it cannot attribute
cost to a single source commit or establish an unprofiled speedup.

| Instrumented function | Calls | Self time |
| --- | ---: | ---: |
| Text-scroll layer completion | 91 | 2,564.017 ms |
| Contoured corner drawing | 632 | 2,220.060 ms |
| `array.get` | 140,315,258 | 1,367.449 ms |
| `CSSRuleList.evaluate_media_queries` | 6,704,997 | 525.429 ms |

Self time includes native/JSC callees and waits. Recursive inclusive rows overlap
and must not be added or treated as CPU instruction partitions. The thirty-second
settle and profiling instrumentation differ from acceptance conditions. The
repeated media-query traversal is a lead for a focused empty-child-list guard;
this profile gives no page credit or broad-cadence advance.

## Production follow-up and evidence retention

An initial production unit-opacity follow-up completed its captures, but its
raw `Build/` directory disappeared before durable archival. The separately
[qualified historical record](performance/chatgpt-unit-opacity-production-20261104-missing.json)
retains the values previously printed by the tools: control and candidate
medians of 31,447,108,311 and 32,142,181,927 instructions, respectively. The
original counters, PNGs, audits and guards cannot now be independently checked.
Those figures receive no independently verified credit and have not been
reconstructed as raw evidence.

Fresh [production diagnostics](performance/chatgpt-media-diagnostic-20261104.json)
pin executable
`2550c9ecb64182bed1badb761c10ca6f11bdf116d0cfbf8a4a10d64a58428a44`.
Both Vox processes independently report an executed integer mixed-alpha span
of 1,596 pixels. All four Vox/Brave captures pass exact pixels, content, author
bootstrap and browser/kernel exits with stable inputs. This closes the path
eligibility gap without granting performance credit.

The new controllers atomically journal the raw evidence under `docs/performance`
after every observation, outside `Build/`. Their ZIPs retain earlier checkpoints,
production and frozen compiler receipts, commands, logs, counters and PNGs.
Archive writes occur after each browser's capture and teardown, outside its
instruction interval. The initial preflight failure caused by a removed diff
binary is retained too; the replacement diff tool passes strict unchanged and
one-pixel-change controls. Actual controller and memory-guard exits are zero.
The comparison driver returns one for the unmet Brave gate, separately from
successful browser exits.

## Empty nested media-query lists

Commit `1c32ec1ef` checks each nested rule list's live length before recursing
into it. Empty lists contain no media state to evaluate. The containing rule's
condition and imported stylesheet media still run, and later CSSOM insertions
and removals require no cache invalidation. Nonempty lists retain the previous
traversal. `VOX_RETAIN_EMPTY_MEDIA_QUERY_RECURSION=1` selects the original control;
`VOX_EMPTY_MEDIA_QUERY_LIST_DIAGNOSTICS=1` reports an executed skip once.

Four new tests exercise first evaluation, viewport transitions, later nested
insertion/removal/reinsertion, inactive supports groups, and imported empty
stylesheets. They run in both GC modes with the guard enabled and disabled.
Five existing media-query tests also pass in both GC modes, covering color
scheme, fractional viewport units and display density: 26 test-function
executions in total. Current V compilation and runtime guards all pass. The
initial fixture compile error and its correction remain retained.

Tooling commit `4aaa57922` measures 512 media evaluations on the two original
archived CSS bodies after parsing and warmup. Their graph contains 10,159 child
lists, including 8,436 empty ones. Control/candidate/candidate/control component
runs produce identical zero-change checksums. Median instructions fall from
194,624,178 to 166,144,462, a 14.633% reduction; the conservative component
reduction is 27,907,522 instructions. Parsing, startup and teardown are excluded,
so these figures do not establish a browser saving.

The production diagnostic reports the empty-list skip only when enabled. A
subsequent [unprofiled matched comparison](performance/chatgpt-media-matched-20261104.json)
pins the newer completed executable
`abd2573bff7d8b855a48fdf8822e1f1a381be2a6e2e669ede9144fa259cc8927`.
Both builds' sealed media traversal and guard functions are byte-identical.
Four fresh Vox processes run control/candidate/candidate/control, interleaved
with four Brave references. Original scripts, private caches, viewport, five-second
settle and launch-to-encoded-PNG boundaries remain matched.

| Whole-page Vox result | Launch-to-PNG instructions |
| --- | ---: |
| Original recursion median | 32,177,240,225.5 |
| Empty-list guard median | 32,309,902,899 |
| Conservative reduction | −343,709,729 |

All eight captures pass unchanged pixels, complete content, bootstrap and zero
browser/kernel exits. Counts overlap, and the candidate median is 0.412% higher.
Shared host load and settling work vary. No whole-page gain is established,
and the broad-check cadence remains zero after the prior favicon checkpoint.
This four-pair diagnostic cohort is not the required seven-pair acceptance
cohort and does not meet the 5% Brave goal.

The [empty-list receipt](performance/chatgpt-empty-media-20261104.json) links
focused checks, component observations, both production identities, source
excerpts, complete diagnostic and matched journals, memory guards and all failed
attempts. No additional live download, author-script change, pixel reference or
tolerance change was used. Results remain limited to the frozen anonymous
homepage; live sign-in and submission behavior have not been established.

## Media-query candidate lists

Commit `65ad25a94` caches the ordered rules that can reach a media condition or
an import, avoiding repeated traversal through ordinary style-only branches.
Media rules remain eligible even when empty. Imports remain eligible before
their stylesheet arrives. Inactive grouping branches are included so their
first evaluation still occurs when the parent condition becomes active.
Match results are never cached.

Every CSSOM structural change increments an atomic process-wide epoch before
change callbacks. This invalidates summaries even for detached or shared lists
without parent links. Candidate buffers are reused and old references cleared;
publication uses the existing retained/persistent allocation boundaries so
scratch retirement cannot leave dangling summaries, including in shared UA
sheets. `VOX_DISABLE_MEDIA_RULE_CANDIDATES=1` selects the previous traversal.
`VOX_MEDIA_RULE_CANDIDATE_DIAGNOSTICS=1` reports a pruned list once.

Eight new tests cover filtering, nested detached/shared edits, same-length
replacement, inactive conditions, live media-text edits, late imports, ignored
group types, callback ordering and allocation lifetime. Together with the nine
existing empty-list and media-evaluation tests, they pass 68 test-function
executions in default GC and no-GC modes with both implementations. Another 16
test-function executions pass with preallocation and poisoned retired arenas;
the storage assertions execute in both of those variants. Initial compiler and
fixture failures remain retained separately from the final stable checks.

The same fixed-work archived-CSS component benchmark observes:

| 512 warmed stylesheet evaluations | Retired instructions |
| --- | ---: |
| Previous traversal median | 168,388,656.5 |
| Candidate-list median | 118,937,107.5 |
| Conservative reduction | 48,979,711 |

The median reduction is 29.368%. All evaluations retain the zero-change
checksum. Parsing, summary construction, startup and teardown are excluded;
this is a warmed traversal result, not a page-level claim.

[Production diagnostics](performance/chatgpt-media-candidates-diagnostic-20261104.json)
pin executable
`d83a3d8367719c90a632deaaabc068210b57d9dcac3104a5f7136bf7b6bf3c6e`.
The enabled process reports 155 of 206 rules pruned in its first large eligible
list; the control reports no pruning. All four captures pass exact pixels,
content, author bootstrap and exits. Sealed function excerpts establish the
candidate iteration, allocation boundaries and invalidation before callbacks.

The [first matched attempt](performance/chatgpt-media-candidates-matched-20261104.json)
is rejected because a shared production build replaced the executable during
capture. All seven observations and the failing controller/guard exit remain
retained; no partial-cohort benefit is extracted.

A [new complete cohort](performance/chatgpt-media-candidates-matched2-20261104.json)
pins completed executable
`62b566b5d18cc6658acf55c2d23b9605aad23ee1fe1ea08ee8ecd1a58147f62c`.
Its sealed candidate, traversal and change-hook functions are byte-identical to
the diagnostic's. Control/candidate/candidate/control Vox runs interleave with
four Brave references under the unchanged launch-to-encoded-PNG protocol.
All eight captures pass unchanged pixels, complete content, bootstrap and zero
browser/kernel exits, with stable inputs and successful guard PID adoption.

| Observed whole-page Vox result | Launch-to-PNG instructions |
| --- | ---: |
| Previous traversal median | 32,417,125,422 |
| Candidate-list median | 31,304,223,405 |
| Conservative observed reduction | 999,069,050 |

The observed median is 3.433% lower. However, controls complete 269 and 276
frames, while candidates complete 180 and 170; paint checkpoints vary too.
All four runs retain eleven box-building checkpoints. Host load ranges from
29.1 to 33.7 at the Vox launches on eighteen CPUs. The
[frame-work analysis](performance/chatgpt-media-candidates-frame-work-20261104.json)
retains these differences and the ordered current-process frame intervals.
Those intervals are not exclusive function costs or coalition totals. The
entire observed saving cannot be assigned to CSS traversal alone, and no
isolated engine saving is credited or acceptance endpoint changed.

The observed count difference crosses the regression threshold. All 47 broad
jobs pass: six diff controls, twenty visual cases, eleven compiled native
renderer tests, and all one hundred upstream AST fixtures in both GC modes.
Seventeen visual cases are pixel-exact, including all nine SVG mutation cases;
the other three pass their existing tolerances. Visual and feature identities
remain stable, and every compile/runtime guard exits zero. The broad cadence
is zero after this checkpoint.

Evidence review found that the six diff controls wrote their result array to
the guard's report filename. The mixed file and original zero-exit guard log
remain retained. A control-only rerun uses separate result and guard paths;
all six expected outcomes pass. This makes 48 job attempts for the 47 selected
checks, with no visual or native test retried to obtain a pass.

The [candidate-list receipt](performance/chatgpt-media-candidates-20261104.json)
links all checks, raw observations, rejected attempts, function proofs, PNGs,
guards and per-observation evidence journals. The four-pair cohort remains
diagnostic; it neither supplies seven-pair acceptance nor meets the 5% Brave
goal. Original author scripts, the single SOCKS capture and all references and
tolerances remain unchanged. No additional live download was performed.

## UTF-16 ASCII-prefix encoding

Commit `b92a8c9f1` copies the current ASCII prefix directly into a length-sized
byte buffer, then preserves the existing Unicode/WTF-8 encoding loop for the
remaining units. An empty input returns immediately. The bounded copy does not
depend on mutable storage metadata. Raw unchecked ASCII storage retains its
existing separate byte-preservation behavior.

The retained V profile reports 96,954 `encode_utf16` calls. This is a shared
string utility used by JavaScriptCore bindings; the browser's scripting backend
has not changed to LibJS. The instrumented row identifies the lead without
establishing exclusive CPU cost or runtime parity.

Sixty-four focused test-function executions pass: normal GC and no-GC runs
with both paths, plus AddressSanitizer/UndefinedBehaviorSanitizer and
preallocation runs with both paths. They exercise all 65,536 individual UTF-16
units, all 1,048,576 valid surrogate pairs in both encoding modes, nulls, prefix
boundaries, mixed tails, stale private units and returned-byte ownership.
The canonical AST driver also matches all one hundred upstream fixtures in
each GC mode, with no case overrides.

Both complete LibJS selections finish at **235/237 files passing**. The failing
files are `regex_matching_corpus_test.v` and `string_case_test.v`; both Greek
casing mismatches reproduce with the ASCII path enabled and disabled. A
separate C probe using literal bytes and units, without this encoder, reproduces
the same system-ICU results under `en_US_POSIX`. These are independent
ICU/retained-fixture mismatches. Actual nonzero test and guard exits remain
retained; no full-suite pass, skipped case or reference correction is claimed.

Tooling commit `4c5139eb8` measures conversions after input construction using
current V, C `-O2` and Boehm. The scalar control uses the same buffer setup and
trim while disabling prefix copying and the empty return. The result isolates
those paths within the shared entrypoint; it is not an earlier-release
allocation baseline. Two observations per variant run in
control/candidate/candidate/control order, followed by a separate diagnostic.

| Component scene | Scalar control median | Candidate median | Conservative reduction |
| --- | ---: | ---: | ---: |
| 311 archived URLs, 39,808 conversions | 95,520,547 | 56,272,888.5 | 38,458,289 |
| Long ASCII | 134,255,906 | 60,565,502 | 71,647,888 |
| Unicode first | 92,659,174 | 97,495,762 | −11,084,285 |
| ASCII with surrogate tail | 42,269,415.5 | 25,776,870 | 15,196,165 |
| Empty | 17,689,206.5 | 8,989,923 | 8,402,720 |

The archived-URL median falls 41.088%, and long ASCII falls 54.888%. All encode
counts and checksums match. The Unicode-first median is 5.220% higher, with
overlapping observation ranges; that regression remains in the report. These
are current-process conversion/checksum intervals including allocator and GC
work, excluding input construction, launch and teardown. They provide no
whole-page credit.

The initial prototype's empty-string median regressed 8.732%. Its in-progress
LibJS selection was deliberately stopped before adding the explicit empty
return. The prototype measurements, completed focused checks and actual
interrupted exit remain retained separately from the complete final selections.
A continuation-wrapper path error occurred before any additional test launch;
that failed preflight is retained too.

The [production prefix diagnostic](performance/chatgpt-utf16-prefix-diagnostic-20261104.json)
pins completed executable
`b3e9470671f7a1e315a7ab093c7b24492b97d8cfcbfc1d443a8c2c0abd6fefeb`.
Its enabled Vox process reports prefix execution, while its control does not.
All four captures pass exact pixels, content, bootstrap and browser/kernel exits
with stable inputs and successful guard PID adoption. The sealed encoder still
lacks the final empty-return branch. This validates the present nonempty copier
only; final production integration and an unprofiled matched page comparison
remain pending a completed bundle containing the final branch. The existing
shared build worker remains active; no separate build was launched for this
experiment.

The [UTF-16 receipt](performance/chatgpt-utf16-prefix-20261104.json) links complete
module selections, focused and AST checks, native ICU reproductions, both
component revisions and the qualified production journal. Original author
scripts, fixture bytes and references remain unchanged, with no additional
live download. Whole-page credit and the broad-check cadence remain zero.
The 5% Brave target remains unmet.

### Final encoder production validation

The later completed production bundle
`487c784603bfc8b057dce64c7107540f174b08c8e4b07cfc7c51dadcfdfefb4e`
contains the final empty-return branch in its sealed C source. Four separate
diagnostic captures verify execution of the prefix path only in the candidate.
All four pass exact pixels, content and JavaScriptCore bootstrap checks.

An unprofiled control/candidate/candidate/control sequence, interleaved with
four fresh Brave captures, also passes all eight pixel/content checks. The
launch-through-encoded-PNG Vox median falls from **33,140,397,993.5** to
**32,489,529,756.5** observed instructions, a **1.964%** reduction. The highest
candidate is 140,485,707 instructions below the lowest control. Both paths
share the new buffer setup; this is not a comparison against the complete
previous-release allocation path.

Work varies across those four Vox captures: frame-completion checkpoints are
350, 369, 386 and 359; box-building checkpoints are 11, 11, 10 and 11. The
second candidate performs one fewer box-building pass. Starting load averages
range from 113.1 to 115.1 on 18 CPUs. These differences limit attribution of
the whole-page saving to encoding, so isolated engine credit remains zero.
All browser/kernel exits and the enclosing guards are zero, input identities
remain stable, and both guards successfully account for adopted browser PIDs.
The comparison driver returns one because the Brave target remains unmet.

The observed conservative saving crosses the broad-check threshold. All
47 follow-up jobs pass: twenty visual cases (seventeen exact and three at their
existing tolerances), all nine SVG mutation cases exact, eleven native tests
compiled and executed, six diff controls, and one hundred upstream AST fixtures
in each GC mode. Every job guard exits zero. The cadence resets to zero; the
earlier 235/237 LibJS module results and independent ICU failures remain
qualified above.

The [final encoder receipt](performance/chatgpt-utf16-final-20261104.json)
links source proofs, original commands, raw counters, PNGs, host conditions,
guards and completed broad checks. This four-pair diagnostic does not establish
seven-pair acceptance or the requested 5% advantage over Brave. Original author
scripts and the single SOCKS capture remain unchanged.

## Owned URL input filtering

Commit `6f1b280b2` compacts the freshly decoded rune array instead of allocating
a second filtered array. Normal parsing still trims leading/trailing C0 controls
and spaces; state-override setters retain them. Both remove only TAB, LF and CR
internally. The UTF-8 decoder and parsed URL ownership remain unchanged.

Thirty-eight focused test-function executions pass across normal/no GC,
preallocation with poisoned arenas, and AddressSanitizer/UndefinedBehaviorSanitizer
with both implementations. All 22 URL module files also pass in each GC mode.
Cases cover every byte, BMP scalars, invalid UTF-8, control policies, independent
returned arrays and component setters. Every selected guard exits zero.

Tooling commit `d4c61162a` validates full serialized output against the 311 frozen
canonical resource URLs and fixed setter references. Separate branch diagnostics
confirm that the corrected control disables compaction.

| Component scene | Copy control median | Candidate median | Median reduction |
| --- | ---: | ---: | ---: |
| 9,952 archived URL parses | 542,639,021 | 524,037,532.5 | 3.428% |
| 9,952 parses with edge controls | 530,725,659 | 513,217,162.5 | 3.299% |
| 16,384 path overrides | 164,989,355 | 155,540,969.5 | 5.727% |

These current-process intervals include parsing, serialization, full reference
comparison, checksum, allocation and GC. Input construction and warm validation
precede the counters. They do not establish a whole-page saving. An initial C
compile failed before measurement; a subsequent controller used the wrong
environment-variable names, making every variant a candidate. Its branch check
rejected the entire cohort. Both attempts remain retained with zero credit.

Production diagnostics on two successive shared builds pass all eight exact
pixel/content captures and confirm compaction only in the candidate. The first
matched preflight rejects an executable replacement before collecting a capture.
The replacement is independently revalidated, then pinned as
`f7a36b29f87e6b334ac7aa14e177598eeb5e6ec18648f4af26e8c973090ea18c`
throughout a fresh unprofiled four-pair comparison.

All eight matched captures pass unchanged pixels, content, JavaScriptCore
bootstrap and browser/kernel exits. The Vox control median is
**32,620,265,294**, versus **32,763,713,289** for the candidate: a **0.440%
regression**, with overlapping ranges. The conservative reduction is
−639,452,640 instructions. Frame checkpoints are 339, 389, 364 and 355;
all four have eleven box-building passes. Starting host load ranges from 31.1
to 37.8 on 18 CPUs. This result earns zero page-level credit and leaves the
broad cadence at zero after the prior encoder checkpoint. It does not meet
the 5% Brave target.

The [URL input receipt](performance/chatgpt-url-input-20261104.json) retains
the component failures, rejected preflight, all successful observations, source
proofs, guards and raw PNGs. It also corrects the initial diagnostic controller's
inherited implementation tag without modifying that raw report. Original author
scripts, fixture bytes and references remain unchanged; no additional live
download was performed.

## Bulk URL authority encoding

Commit `26d7b1f24` replaces repeated rune-string allocation and prefix
concatenation while rebuilding a URL authority with V's bulk rune encoder.
Both use the same underlying UTF-32 encoder. The temporary rune slice does not
escape; the result owns its bytes. The existing parser and decoded input remain
unchanged. `VOX_RETAIN_URL_AUTHORITY_CONCAT=1` selects the scalar control, and
`VOX_URL_AUTHORITY_DIAGNOSTICS=1` reports candidate execution separately.

The retained V profile records 96,958 calls to `parser_runes_to_string`.
Thirty focused test-function executions pass across both GC modes, both paths,
poisoned preallocation arenas and AddressSanitizer/UndefinedBehaviorSanitizer.
They cover all 1,114,112 code-point values (including surrogate halves), further
invalid rune values, mixed-string subranges, embedded nulls, independent result
bytes and authority parsing. All 23 URL files pass in each GC mode. All 24
compile/runtime guards exit zero with unchanged source identities.

The existing canonical-reference benchmark supplies two unprofiled observations
per path in control/candidate/candidate/control order, followed by separate
positive and negative execution diagnostics.

| Component scene | Scalar control median | Candidate median | Conservative reduction |
| --- | ---: | ---: | ---: |
| 9,952 archived URL parses | 523,618,631 | 509,860,353.5 | 9,666,108 |
| 9,952 parses with edge controls | 517,168,700 | 501,376,831.5 | 14,031,640 |
| 16,384 path overrides | 159,696,026.5 | 159,555,202 | −366,303 |

The archived-URL median falls **2.628%**, and the edge-control median falls
3.054%. Every full serialized reference, parse count and checksum matches.
The path-override interval uses an already parsed seed and does not encode an
authority; its overlapping variation supplies a neutral control. These remain
current-process parse/serialize/reference/checksum intervals including allocation
and GC, with input construction and warm validation outside the counters.

The [authority receipt](performance/chatgpt-url-authority-20261104.json) retains
raw observations, source and generated-helper proofs, pinned V encoder inputs,
guards and test logs. The latest completed production executable
`f7a36b29f87e6b334ac7aa14e177598eeb5e6ec18648f4af26e8c973090ea18c`
still contains the scalar helper. The already-running shared build also sealed
inputs without this change. No separate production build was queued. Production
path verification, exact browser rendering and matched page measurements remain
pending a completed bundle containing the bulk helper. Page credit and the
broad cadence remain zero; the 5% Brave target remains unmet.

### Authority production follow-up

Subsequent production diagnostics verify the bulk helper in completed builds
`fb66bde798d3ee02b96daca3c25cd11d97e33ca270e086a21a9ce6b02f07c2f2`
and `c71667cf92e9fb20f67cf74e5f172c00fc80f41251f786cdb3a2a104ee8f6c37`.
All eight diagnostic captures pass exact pixels, content and JavaScriptCore
bootstrap checks, with the execution marker present only for the candidate.

The first unprofiled attempt stops after Brave's ownership audit cannot verify
an exiting renderer from another session's headless WIRED replay, rooted at PID
86450. Its successful Vox control and failed Brave attempt remain retained;
neither supplies a complete pair or performance credit. No ownership gate was
relaxed. After that foreign root exits, a separately identified four-pair cohort
requires no other Brave root at preflight and uses the same strict counters.

On executable `c71667cf…`, all eight subsequent captures pass exact pixels,
content, bootstrap and browser/kernel exits. Both authority variants also enable
the later direct USV encoder. Vox's control median is **32,977,936,176.5** and
the candidate median **32,960,169,798.5**, a **0.054%** observed reduction.
The ranges overlap: the conservative reduction is **−85,584,681**. Frame
checkpoints are 376, 408, 388 and 384; every capture has eleven box-building
passes. Starting load averages range from 17.1 to 19.4 on 18 CPUs.

The [authority production receipt](performance/chatgpt-url-authority-production-20261104.json)
links both execution diagnostics, the rejected attempt, the later cohort,
source proofs, raw counts, PNGs and actual guards. It earns zero conservative
page credit and leaves the broad cadence at zero. Four pairs do not establish
seven-pair acceptance, and the 5% Brave target remains unmet.

## Direct USV string encoding

Commit `afeca8bd5` makes URL and URLSearchParams bindings encode UTF-16 directly
with replacement of unpaired surrogates. This replaces their
`to_well_formed().str()` composition, avoiding a separate validation pass and,
for malformed input, an intermediate repaired UTF-16 allocation. It preserves
the unchecked ASCII byte-view contract and leaves JavaScript coercion, exception
ordering and the other string callers unchanged.

The retained separate V profile recorded 96,381 `is_well_formed` calls. That
instrumented row supplies the lead; the browser still executes page scripts
through JavaScriptCore. The optimization does not substitute the translated
LibJS VM.

All **116 focused test-function executions** pass: 56 pure UTF-16 executions
across GC modes and control/candidate paths, poisoned preallocation arenas and
AddressSanitizer/UndefinedBehaviorSanitizer; plus 60 actual JavaScriptCore
binding executions. Cases include every UTF-16 unit and valid surrogate pair,
589,824 two-unit adjacency combinations, prefix boundaries, nulls, unchecked
bytes, stale metadata, independent output ownership, URL components,
URLSearchParams conversion, object coercion and original exceptions.

Complete LibJS selections finish at **236/238 files passing in each GC mode**.
The same `regex_matching_corpus_test.v` and `string_case_test.v` Greek casing
mismatches remain. Their independent system-ICU reproduction is retained in the
earlier encoder evidence. Actual nonzero module/guard exits are preserved; no
fixture changes, skipped cases or full-suite pass is claimed. All one hundred
upstream AST fixtures match exactly in each GC mode.

Tooling commit `cf766a1dd` compares complete output against the existing
repair-then-encode path, after constructing and warming the input. Both variants
keep the prior ASCII-prefix encoder enabled. Two unprofiled observations per
variant run in control/candidate/candidate/control order, with separate positive
and negative execution diagnostics.

| Component scene | Repair control median | Direct median | Median reduction |
| --- | ---: | ---: | ---: |
| 39,808 archived URL encodes | 101,748,826.5 | 72,700,084.5 | 28.549% |
| Long ASCII | 112,575,130.5 | 66,110,142.5 | 41.275% |
| Unicode first | 123,850,749.5 | 113,492,062.5 | 8.364% |
| ASCII with surrogate tail | 78,896,209.5 | 21,204,546 | 73.123% |
| Empty | 16,395,408.5 | 10,103,990 | 38.373% |
| Unchecked byte storage | 23,882,526 | 20,873,575.5 | 12.599% |

All serialized references, encode counts and checksums match. These are
current-process conversion/reference/checksum intervals, including allocation
and GC, rather than whole-page costs.

Sealed executable
`c71667cf92e9fb20f67cf74e5f172c00fc80f41251f786cdb3a2a104ee8f6c37`
contains this helper and both binding callers before the source commit. Its
function excerpts identify the implementation independently of the dirty build
head. Four separate production diagnostic captures pass exact pixels, content
and bootstrap checks; the execution marker occurs only with direct encoding.

An unprofiled four-pair comparison on that same executable passes all eight
captures with unchanged inputs, successful PID adoption and zero browser/kernel
exits. The repair-control median is **32,927,840,011** instructions; direct
encoding measures **32,759,483,554.5**, a **0.511%** observed reduction. Ranges
overlap, with a conservative reduction of **−63,243,445**. Frame checkpoints are
386, 385, 380 and 380, with eleven box-building passes each. Starting load ranges
from 17.1 to 21.0 on 18 CPUs. No conservative page saving is credited; the broad
cadence remains zero.

The [USV encoding receipt](performance/chatgpt-usv-encoding-20261104.json)
links all focused/full selections, actual failures, AST logs, component controls,
sealed source proofs, raw page counters, PNGs, host conditions and guards.
Original author scripts and the single SOCKS fixture remain unchanged, with no
new live download. This frozen replay does not establish live sign-in or chat
submission support. Four pairs do not establish acceptance; the requested 5%
advantage over Brave remains unmet.

## Shared layout reuse eligibility

The separate [layout eligibility diagnostic](performance/chatgpt-layout-eligibility-verified-20261104.json)
uses completed executable
`f029d0f4ec0b2648879303914eff0cc151932e08a50bf2903258a52aded645e3`.
It confirms actual flex-measurement replay, including unshifted relative boxes;
the grid replay marker remains absent. Disabling both flex/grid replay produces
none of those markers. All four captures pass unchanged pixels, content,
JavaScriptCore bootstrap and browser/kernel exits, with stable identities and
successful guard PID adoption.

Instrumented launch counts are 32,947,401,474 for the candidate and
32,673,424,561 for its control. They provide no unprofiled optimization credit
or broad-cadence advance. This audit establishes execution of the shared path,
not that layout reuse closes the ChatGPT/Brave gap. The initial preflight used
an incorrect generated C symbol spelling and stopped before any browser launch;
its failed script, log and actual guard exit remain in the diagnostic archive.

## Per-binding parsed-base cache

Commit `cb055fe71` retains one parsed base URL per URL binding, keyed by the
converted raw base string. Inputs above 4096 bytes and calls without a base keep
the original parser path. Invalid bases retain their negative result, including
when the requested URL is absolute. JavaScript coercion and exceptions still
occur before lookup. Each binding owns a separate arena, recycled on replacement
and released on close; returned URL records survive producer retirement,
eviction and cache release.

All **106 focused test-function executions** pass: 40 parser executions across
both GC modes and paths, poisoned preallocation arenas and sanitizers; plus 66
actual JavaScriptCore executions, including poisoned-arena binding close checks.
All six DOMURL files pass in each GC mode. Tests cover raw-key changes, invalid
bases, oversized bypass, independent paths, warm arena usage, coercion reentry,
fresh wrappers, live Blob ownership and native URLs surviving runtime close.
All 36 selected compile/runtime guards exit zero with stable source identities.

Tooling commit `dd030a748` validates complete canonical output, parse counts and
checksums. Inputs and warm validation precede the measured current-process
parse/serialize/reference/checksum interval; allocation and GC are included.
Each variant has two observations in control/candidate/candidate/control order,
followed by separate positive and negative cache diagnostics.

| Component scene | Original median | Cache median | Median reduction |
| --- | ---: | ---: | ---: |
| 9,952 archived absolute URLs, common base | 627,354,534.5 | 528,907,566 | 15.692% |
| 16,384 relative inputs, common base | 613,651,489 | 176,570,765.5 | 71.226% |
| 9,952 rotating bases | 591,032,310 | 606,229,390.5 | −2.571% |
| 128 oversized-base parses | 2,378,420,000.5 | 2,396,245,505.5 | −0.749% |

The rotating-base regression is retained; oversized observations overlap.
These component results supply no whole-page credit. The browser hit pattern
and a complete matched comparison are required before attributing page savings.

A production diagnostic on executable
`efbd9bb05ad26dc97a1954934d4be54f0b7f2ffd9ef7eae1c273fa47fd396a2f`
confirms an actual candidate cache hit. Its Vox and Brave captures both pass
exact pixels, content, bootstrap and browser/kernel exits. The canonical app is
then replaced before the control trial, so the identity guard rejects the
partial cohort. Its actual nonzero guard exit and both observations remain
retained, with zero performance credit.

A subsequent nonblocking publication-lease attempt finds the shared build lock
busy and exits 75 before launching a browser. It neither waits for that build,
copies an app nor enqueues a separate production request. The prepared lease
would protect one complete diagnostic and matched cohort while preserving
wake-ups for any existing queued requests. Complete control-path rendering and
matched page validation remain pending an available stable publication interval.

The [base-cache receipt](performance/chatgpt-url-base-cache-20261104.json)
links all checks, regressions, raw component observations, source proofs,
partial browser evidence and the busy-lock report. Original author scripts,
fixture bytes and references remain unchanged, with no new live download.
Page credit and the broad cadence remain zero. The requested 5% Brave advantage
remains unmet.

### Completed base-cache production comparison

A second nonblocking lease attempt also exits 75 without launching a browser.
The next attempt acquires the publication lock and holds it across a separate
diagnostic and unprofiled four-pair comparison, then releases it. No app is
copied and no new build request is enqueued. Completed executable
`6c57297b8944be97201dec4dc929ac71a75f5be8272f8419830a81070942621b`
remains unchanged throughout both phases.

All four diagnostic and eight unprofiled captures pass exact pixels, content,
JavaScriptCore bootstrap and browser/kernel exits. The cache-hit marker occurs
only with caching enabled. The enclosing guard exits zero, successfully adopts
43 process identities and observes a peak aggregate RSS of 1,977,843,712 bytes.

The original-parser Vox median is **33,613,803,772.5** instructions, versus
**33,591,232,705** with the cache, a **0.067%** observed reduction. Ranges overlap;
the conservative reduction is **−302,609,715**. Frame-completion checkpoints are
472, 477, 465 and 474; all four Vox captures have eleven box-building passes.
Starting load averages range from 4.45 to 5.39 on 18 CPUs. No conservative page
saving is credited, and the broad cadence remains zero.

Disk exhaustion initially prevented a shell here-document. Cleanup removed
only this work's completed generated test outputs, retaining durable source
proofs, commands, logs, raw counters and PNGs. Two handwritten ICU source probes
are restored byte-exact from their verified archives. The production bundle,
frozen receipts, repository source and single SOCKS fixture remain intact.

The [completed production receipt](performance/chatgpt-base-cache-production-20261104.json)
links the successful phases, lease and guard records, second busy-lock attempt
and exact cleanup receipt. Earlier partial and busy attempts remain unpooled in
their prior receipts. This four-pair diagnostic does not establish seven-pair
acceptance or the requested 5% Brave advantage.

### Production-condition V profile

A fresh `v -profile` executable uses `-prod`, `vox_production` and the current
prealloc compiler. C compilation remains `-O1` for this instrumented diagnostic.
The generated profiler gate is thread-local, enabled at main entry and disabled
on worker threads. `-profile-no-inline` skips instrumentation of V-inline
functions; it does not disable inlining. The frozen compile and build guard
complete successfully with unchanged source-input identity. Executable SHA-256:
`0cef98e602e068bdc9b041a5368f660ee59b5e820c1ff9b847b9eaff60bc4e83`.

The five-second run exits normally but fails full content identity: deferred
cookie-consent buttons have not appeared. Its controller and guard exit 1;
its raw profile, audit and PNG remain retained as an incomplete-page diagnostic.
A separately identified thirty-second diagnostic passes bootstrap, full content
identity and all 3,145,728 reference pixels. Its browser and guard exit zero,
with 11,309 unique profile rows and no negative self times. The guard adopts
the browser and observes peak aggregate RSS of 1,905,246,208 bytes.

The valid profile records 518 calls to the preload/display-eligibility helper,
16,419 animation-retirement element scans and 63,853,284 arena-membership checks.
These are investigation leads. Instrumented elapsed times include native calls
and waits; recursive inclusive rows overlap, and profiling can retain otherwise
empty production guard helpers. They establish neither instruction savings nor
unprofiled performance. Both runs use the existing disk-only SOCKS replay and
original author scripts; no new downloads occur. The thirty-second diagnostic
does not change the five-second acceptance protocol.

The [production-condition profile receipt](performance/chatgpt-v-profile-production-20261104.json)
links both attempts, raw profiles, audits, PNGs, commands, frozen compile proof,
memory guards and the receipt for removing completed private benchmark caches
during disk-pressure cleanup. Profile credit and the broad cadence remain zero;
the requested 5% Brave advantage remains unmet.

Later disk exhaustion also blocks shared publication and a shell log
redirection before a benchmark can start. The first attempt to archive all
generated profile sources at once runs out of space without removing a source.
A separate recovery archives and verifies each file before removing its
redundant `Build/` copy. All 763,874,213 raw bytes of generated and preprocessed
C remain recoverable from four lossless archives totaling 77,925,886 bytes.
Both instrumented executables, native inputs, receipts, raw profiles, audits,
PNGs and the captured fixture remain intact. The
[source-storage receipt](performance/chatgpt-profile-generated-sources-20261105.json)
links the four archives, successful memory guard, initial failure and separate
cleanup of this work's completed generated test outputs.

### Shared property pages during animation retirement

Commit `f1f9a4867` avoids rechecking a fully inspected clean property page during
one synchronous inspection of one retiring animation arena. A bounded table
compares exact page identities; collisions cause rescans and partial pages do
not establish full-page cleanliness. No memo survives the call. Typed payloads,
page ownership, animated/custom properties, layout snapshots and retained
density projections keep their existing checks. V heap-promotes the memo, so
the caller supplies a temporary scope and releases it before returning.

All **44 final check jobs, with 110 test-function executions**, pass. These
cover poisoned preallocation, every longhand slot, shared pages, collisions,
partial pages, mutations between inspections, retained projections, typed
payloads and unchanged caller-arena usage. Ordinary-GC/no-GC property-store and
alignment checks pass, as do both page-scan variants under address and
undefined-behavior sanitizers.

The initial sanitizer run in both variants exposed a separate tokenizer
alignment bug before the test bodies: an odd number of 32-bit code-point slots
misaligned the following 64-bit offset table. Commit `fb0373636` adds alignment
padding and a focused ASCII/Unicode regression test. Commit `64ccbb9bf` corrects
the existing property-page footprint assertion from 144 to 152 bytes to account
for its previously added semantic hash. Initial failed exits and source proofs
remain retained; the full final selection is rerun after these fixes.

A synthetic C-`-O2` preallocation component measures complete ownership
inspections, including the temporary scope, with identical checked results.
Control/candidate/candidate/control medians are:

| Scene | Scalar instructions | Candidate instructions | Observed reduction |
| --- | ---: | ---: | ---: |
| Shared clean pages | 1,075,378,490 | 67,428,587 | 93.730% |
| Distinct pages | 109,458,103.5 | 106,865,990.5 | 2.368% |
| Sample held in first target | 452,166.5 | 463,802 | −2.573% |
| Sample held in last target | 1,074,191,753 | 67,339,677 | 93.731% |

These are component results, including the early-return regression; they do not
establish browser savings or advance the whole-page broad-check cadence. The
[page-scan receipt](performance/chatgpt-animation-page-scan-20261105.json)
links raw observations, all final checks and retained initial failures. A final
production-path diagnostic and matched browser comparison require a completed
shared bundle containing the temporary-scope fix. The previous completed
bundle contains the unscoped prototype, so it supplies no final validation.
The frozen fixture, original author scripts and references remain unchanged,
with no new downloads. The requested 5% Brave advantage remains unmet.

#### Completed production comparison

Completed executable
`809de706df254e9eae5e050935001349e3f398daf97ab433a7225f55ffffe30d`
contains the final temporary-scope fix. A nonblocking publication lease pins
that bundle across a separate execution diagnostic, unprofiled comparison and
broad verification, then releases it without enqueuing a build. Sealed source
excerpts identify the final scanner. All four diagnostic and eight unprofiled
captures pass full content, JavaScriptCore bootstrap, exact reference pixels
and browser/kernel exits. A shared-page hit is reported only with the memo
enabled.

In control/candidate/candidate/control order, scalar Vox counts are
**33,788,710,254** and **33,514,183,574**, versus candidate counts
**32,984,374,144** and **32,763,543,127**. Medians fall from
**33,651,446,914** to **32,873,958,635.5**: **2.310%** fewer observed instructions.
The conservative separation is **529,809,430** instructions. The scalar control
shares the new temporary scope and memo allocation while retaining the original
per-property loop; it isolates scan reuse rather than reproducing every
instruction of an older release.

Frame checkpoints are 457, 477, 475 and 474, with eleven box-building passes
in every capture. Starting load averages range from 5.13 to 5.43 on 18 CPUs;
shared source/build activity and source-archive/Git work also occur on the host.
Candidate captures complete slightly more frame checkpoints while using fewer
instructions, but this remains a small frozen-page cohort. It does not establish
isolated rendering time, a fixed-frame CPU cost or scrolling FPS.

The observed separation crosses the 5,000,000-instruction verification
threshold. **All 47 broad checks pass**, including twenty screenshot/reftest
cases, live image and SVG paint-server mutations, eleven compiled/executed
native Skia checks, diff controls and exact 100-case AST comparisons with both
GC modes. The broad cadence resets to zero. The enclosing memory guard exits
zero, adopts 42 process identities and observes peak aggregate RSS of
1,928,331,264 bytes.

Both canonical comparison drivers retain exit 1 because the Brave target and
seven-pair minimum are unmet; their validation controllers exit zero. The worst
candidate count divided by the lowest Brave lower bound is **1.822**, well above
0.95. These four pairs provide no seven-pair acceptance or live ChatGPT
interaction claim. The
[completed production receipt](performance/chatgpt-animation-pages-production-20261105.json)
links every raw count, PNG, audit, source proof, guard, lease and broad result.
The original author scripts, five-second settle, fixture and references remain
unchanged, with no new download. The requested 5% Brave advantage remains unmet.

### Reuse of ancestor class hashes

Commits `bad13c8f1` and `e768f1d1f` add bounded reuse for substantial ancestor
class attributes. The final path memoizes only 64–8192-byte class strings with
at most 128 token hashes. Tag, ID and attribute-name hashing stays live. Each
style computer owns 128 slots containing scalar hashes, keyed by full live
node/document identities, attribute epoch, class-source address/length and
quirks mode. Foreign documents bypass the cache. Slot buffers use the caller's
retained document storage and keep their reservation across replacement;
the scalar payload is capped at 65,536 bytes, plus descriptors and allocator
storage.

The first whole-sequence prototype regresses the captured ancestor chain by
5.0% and full traversal by 10.3%. Restricting it to long classes initially
still regresses traversal by 5.2%. A separate diagnostic explains the misses:
Vox node IDs are aligned addresses, and selecting their low bits collapses
the table. It records 256 hits versus 2,304 misses for the chain, and zero hits
versus 30,464 misses for traversal. The final table mixes address bits above
alignment and keeps the first admitted node within an epoch, avoiding repeated
copies for colliding cold nodes. Earlier results remain retained and unpooled.

**All 36 final focused jobs, with 118 test-function executions, pass.** These
cover epoch changes, named-map/token-list edits, adoption, quirks changes,
collisions, empty vectors, byte/token limits, reentrant attribute callbacks,
foreign-document bypass, scratch retirement and stable warm storage. Existing
ancestor and computed-query tests pass with both variants, ordinary GC and no
GC. Poisoned preallocation and address/undefined-behavior sanitizers also pass.
The initial zeroed fixed-array vector descriptors produced wrong buckets and
hit the 3 GiB runtime guard; explicit typed vector initialization fixes that
attempt. Its actual failure and source remain in evidence.

The final C-`-O2` preallocation component uses V's default source conditions,
the staged production allocator and the captured HTML's 36-element
deepest chain and all 833 elements. Each measured pass resets buckets, balances
push/pop and checks every scalar hash against an independent reference. Input
construction, launch and teardown are excluded. Control/candidate/candidate/
control medians are:

| Scene | Scalar instructions | Candidate instructions | Observed reduction |
| --- | ---: | ---: | ---: |
| Captured ancestor chain | 59,268,600 | 49,121,546.5 | 17.120% |
| Captured full traversal | 450,852,929.5 | 401,665,134.5 | 10.910% |
| Attribute epoch changes every pass | 31,936,001 | 32,212,901.5 | −0.867% |
| Oversized class input | 36,955,532 | 36,980,035.5 | −0.066% |

The [ancestor class-cache receipt](performance/chatgpt-ancestor-class-cache-20261105.json)
links complete final and prototype observations, original failures, source
proofs, diagnostics and guards. These component counts provide no browser
instruction credit. A separate final production diagnostic and matched page
comparison are required; the requested 5% Brave advantage remains unmet.

#### Completed ancestor-cache production comparison

The first production preflight rejects parenthesized shift operands in the
generated C, before any browser launches. A corrected nonblocking lease attempt
finds the build lock busy and exits 75 without collecting observations. The
next attempt uses the available completed bundle immediately: all four
diagnostic captures pass and verify a class-cache hit, but publication changes
the bundle during the matched phase. Its partial cohort is rejected, retained
and given no instruction credit.

After publication, a nonblocking lease pins completed executable
`1bf1abc80e1129b5ed9a2a731288de2a109921c9341f160a43145d960a04856f`
across the final diagnostic and unprofiled comparison, then releases it. No
bundle is copied and no separate build request is enqueued. All four diagnostic
and eight unprofiled captures pass full content, JavaScriptCore bootstrap,
exact reference pixels and browser/kernel exits. The marker occurs only with
class reuse enabled.

Scalar Vox counts are **33,092,910,315** and **32,395,850,447**, versus candidate
counts **32,154,424,930** and **32,969,935,129**. Medians are
**32,744,380,381** and **32,562,180,029.5**, an observed **0.556%** reduction.
Ranges overlap substantially: the conservative separation is **−574,084,682**.
No whole-page saving is credited. Frame checkpoints are 476, 489, 472 and 487;
box-building checkpoints are 11, 10, 11 and 11. Starting loads range from 3.22
to 4.61 on 18 CPUs. The work and host variation prevent a page-level attribution
from this small cohort.

The guard exits zero, adopts 42 process identities and observes peak aggregate
RSS of 1,925,365,760 bytes. Both canonical drivers retain exit 1 because the
Brave target and seven-pair minimum are unmet; validation controllers exit zero.
The highest candidate count divided by the lowest Brave lower bound is 1.744,
above the requested 0.95. No new broad checkpoint is due, and the broad cadence
remains zero.

The [completed ancestor-cache production receipt](performance/chatgpt-ancestor-production-20261105.json)
links every attempt, raw counter, PNG, audit, source proof, guard and identity
change. The original author scripts, fixture, five-second settle and references
remain unchanged, with no new live download. This frozen-page diagnostic
establishes neither the requested 5% Brave advantage nor live interaction parity.

## November 5: direct numeric unit checks

`225685a15` replaces NumericType's seven-dimension dispatch loop with direct
optional-exponent reads and a scalar unit sentinel. Invalid powers and duplicate
units still reject immediately; missing entries, explicit zeros and percent hints
retain their behavior. The original loop remains available through
`VOX_RETAIN_NUMERIC_DIMENSION_ITERATION` for matched controls. A separate
`VOX_NUMERIC_DIMENSION_DIAGNOSTICS` marker verifies execution during the complete
startup-through-capture workload, without claiming document-local call counts.

The retained production-condition V profile reported 1,367,119 calls to this
method, with 249.414 ms self and 337.277 ms inclusive instrumented time. Those
timings selected the work and receive no performance credit. All 33 focused jobs
pass: 124 test-function executions across both branches, including poisoned
preallocation, ordinary GC, no GC, AddressSanitizer and UndefinedBehaviorSanitizer.
The new cases cover all 78,125 optional/negative/zero/one/two combinations, wide
signed exponents, percent hints, immutability and allocation-free arena use.

The final component uses V `-prod`, C `-O2`, the production preallocation runtime
and current-process hardware counters. Every result is checked against an
independent oracle. Construction, the oracle, startup and teardown lie outside
the measured interval. Two control and two candidate observations run in
control/candidate/candidate/control order, followed by separate diagnostics.

| Component | Median instruction reduction |
| --- | ---: |
| Single unit, all seven dimensions and optional-zero masks | 19.904% |
| Dimensionless | 25.948% |
| Invalid first exponent | **−1.580%** |
| Invalid final exponent | 25.298% |
| Two nonzero unit entries | 10.488% |
| Exhaustive mixed entries | 4.213% |

The initial whole-vector OR/sum prototype improved some cases but regressed
immediate rejection by 44.44% and mixed entries by 20.18%. Its raw results remain
unpooled. Initial option-unwrapping compile errors, the consequent missing-binary
run and a source-proof regex rejection also remain retained with no pass credit.
The revised code avoids exponent arithmetic and preserves early rejection.

The [numeric-dimension receipt](performance/chatgpt-numeric-dimension-20261105.json)
links both prototypes, commands, counters, source/executable identities and every
focused-check guard. These component results grant no whole-page instruction
credit and do not advance the broad-check cadence. The original single SOCKS
capture, author scripts and pixel references remain unchanged. The requested
5% advantage over Brave remains open pending production browser measurements.

## November 5: numeric predicate production comparison

The latest completed canonical production executable
`0265539a5c31ef86517916e4870b19e0161a3562345694249a07da6a2f632d2b`
contains the final direct predicate, scalar sentinel and original-loop control,
verified from its sealed compiler input. No separate build was requested for
this comparison. Its identity stayed unchanged throughout all captures while
another shared build was running.

Two preflights remain retained: the first rejected a source-proof assumption
that V stored the diagnostic message inline, before any browser launch; the
second could not acquire the nonblocking publication lease and launched nothing.
The completed run uses the available bundle with full input fingerprints. Its
four diagnostic and eight unprofiled captures all pass the unchanged content
and pixel audits, JSC bootstrap and browser/kernel exits. The direct-path marker
appears only in the candidate diagnostic.

Original-loop control counts are **33,051,566,692** and **32,839,599,342**;
direct-predicate counts are **32,973,831,878** and **33,819,350,563**. Medians
are **32,945,583,017** and **33,396,591,220.5**: the observed candidate is
**1.369% more expensive**. The conservative separation is **−979,751,221**,
so no whole-page saving is credited. Frame checkpoints vary 426–467 and one
candidate has twelve box-building checkpoints rather than eleven. Starting
loads range 6.07–6.94 on 18 CPUs; the ranges and differing frame/layout work
prevent attributing this page difference to the predicate.

The enclosing guard exits zero, adopts 42 process identities and observes peak
aggregate RSS of 1,931,575,296 bytes. Both canonical drivers retain exit 1 for
the Brave target and seven-pair minimum; validation controllers exit zero. The
highest candidate divided by the lowest Brave lower bound is **1.640**, above
the requested 0.95. Broad verification is not due and its cadence remains zero.

The [production receipt](performance/chatgpt-numeric-production-20261105.json)
retains both rejected preflights, all counters, PNGs, audits, source proofs,
identities and guard exits. These four alternating Vox/Brave pairs are a
diagnostic cohort, below seven-pair acceptance. The original single SOCKS
capture and author scripts, empty private profiles/caches, five-second settle,
viewport/scale and references remain unchanged. This result establishes neither
the requested 5% Brave advantage nor live interaction parity.

## November 5: bounded animation sample batching

Commit `d0b4a8c58` extends the animation sample arena's rotation threshold to
64 updates' estimated demand, while retaining the original 256 KiB floor and
16-update lower bound. Expansion stops at a 16 MiB threshold; larger original
thresholds stay unchanged. This bounds the expansion, not total live memory:
an update can overshoot, and retiring/spare arenas have separate lifetimes.
`VOX_RETAIN_SHORT_ANIMATION_SAMPLE_BATCH` selects the original policy.
The diagnostic marker confirms a deferred rotation on the ChatGPT document.

**All 48 final focused jobs pass**: sixteen compilations and thirty-two test
executions, covering both policies, poisoned preallocation, ordinary GC, no GC,
AddressSanitizer and UndefinedBehaviorSanitizer. Cases cover threshold floors,
signed extremes, bounded repeated rotation/reuse, inherited selector context,
property pages, typed payloads, retained projections, timelines and compositor
sampling. The initial stress test accidentally used V's array-initializer
`index` instead of its outer loop counter; both failed runs and the corrected
source remain retained. A component compile interrupted by session migration
also remains recorded without a completed-guard claim.

The component compares 512 fixed 16 ms animation updates across 49 elements
per scene. Every color, opacity, transform and width value matches independently
precomputed ordinary-storage frames. It uses V `-prod`, C `-O2`, production
preallocation and current-process hardware counters, excluding construction,
reference generation, startup and teardown. Control/candidate/candidate/control
observations retain this tradeoff:

| Scene | Median instruction reduction | Rotations, control → candidate | Peak sample bytes used, control → candidate |
| --- | ---: | ---: | ---: |
| Inherited color | **−1.714%** | 22 → 9 | 276,271 → 651,247 |
| Opacity and transform | 4.392% | 25 → 10 | 282,656 → 732,336 |
| Registered custom-property width | 1.608% | 35 → 9 | 1,030,911 → 3,737,053 |

These byte peaks include current and retiring arenas, excluding spares and
allocator overhead. They are not RSS limits. Component runtime guards stay
below 3 GiB, with a highest observed peak of 2,272,673,792 bytes across the six
measured/diagnostic executions. The page receives no credit from these results.

The first production diagnostic passes all four captures, but its controller
searches for an incorrectly copied numeric-predicate marker. An independent
audit of the archived logs verifies the actual marker, document URL and
`original <= used < expanded <= 16 MiB`, preserving the initial parser failure.
Publication then changes the bundle during the first unprofiled cohort; all its
partial observations remain invalid for performance credit. A second attempt
finds the nonblocking publication lease busy and launches no browsers.

The final attempt uses completed canonical executable
`e4705bb167d9077304bc62a8d547a392c2a9dbd98b6be5a61015fe43ce6c70fe`
with unchanged identities throughout both phases. All four diagnostic and eight
unprofiled captures pass full content, JavaScriptCore bootstrap, exact reference
pixels and browser/kernel exits. The deferred-rotation marker appears only with
the extended policy. No bundle was copied or production build requested.

Control counts are **32,424,475,410** and **31,762,255,706**; candidate counts
are **30,465,291,451** and **30,933,120,910**. Medians are
**32,093,365,558** and **30,699,206,180.5**, an observed **4.344%** reduction,
with **829,134,796** instructions separating the observed ranges.

This difference has a material qualification: control captures complete
416/350 frame checkpoints, versus 297/352 for candidates, with eleven
box-building checkpoints in each. Starting load averages range 14.99–16.41 on
18 CPUs. The candidate's lower frame volume and host contention prevent
attributing the whole difference to batching. **Causal page savings credit is
zero.** This is a capture-workflow observation, not an isolated render cost,
fixed-frame efficiency result or scrolling FPS claim.

The observed-count separation triggers the verification checkpoint. **All 47
broad jobs pass**, including twenty screenshot/reftest cases with unchanged
references and tolerances, live image and SVG paint-server mutations, eleven
compiled/executed native graphics checks, diff controls and all 100 exact AST
fixtures in each GC mode. The cadence resets to zero. The enclosing guard exits
zero, adopts 49 process identities and observes peak aggregate RSS of
1,937,096,704 bytes. Canonical comparison driver exits remain one because the
Brave threshold and seven-pair minimum are unmet; final validation controllers
exit zero.

The worst candidate divided by the lowest Brave lower bound is **1.891**,
above 0.95. These four alternating pairs do not establish seven-pair acceptance
or live ChatGPT behavior. The original single SOCKS capture, author scripts,
private profiles/caches, five-second settle, viewport/scale and references stay
unchanged. The [batching receipt](performance/chatgpt-animation-batch-20261105.json)
links every attempt, source proof, component result, raw counter, PNG, ownership
audit, memory guard and broad check in verified durable archives. The requested
5% advantage over Brave remains unmet.

The following fresh-profile attempts both finish V code generation but fail
source sealing because canonical build inputs change before C preprocessing.
Neither produces a profiled executable or launches a browser. The
[profile-refresh receipt](performance/chatgpt-profile-refresh-blocked-20261105.json)
retains both generated C inputs, commands, source identities, failures and memory
guards. New profiling remains pending a stable canonical input window; neither
failed build changes the measured workload or supplies optimization credit.

## November 5: profiling the completed sealed build

Tooling commits `5274bb629` and `af68bcf86` add
`tools/sealed_browser_profile.py` and its separate native callback helper.
The builder consumes the completed production receipt's immutable preprocessed
C and sealed link objects. It injects the profiling gate after module
initialization, compiles with Clang's after-inlining instrumentation and C
`-O1`, and pins every consumed input before and after compilation. No V source
regeneration, source-tree copy or production build request is involved.
The callback helper is compiled separately without instrumentation.

The first preflight rejects the signed bundle's changed dylib bytes. The final
resolver finds the byte-identical unsigned linker input in the canonical build
cache, preserving strict digest checks. It does not accept a newer or merely
similarly named library. Seven focused tooling tests pass, including real
compiler callbacks, recursion, background-thread exclusion, partial exits,
entry-point formats, changed-input rejection and library identity. The initial
callback test's symlink-spelling assertion failure remains retained; its final
assertion compares resolved executable paths.

The instrumented executable compiles successfully in 696.85 seconds within the
default guard, peaking at 9,662,185,472 bytes. A planned stop finds compilation
already finished; no process is cancelled. The fresh thirty-second diagnostic
capture exits zero with complete bootstrap/content and **zero differing
pixels**, using the same original author scripts and fixture. Its 3 GiB guard
exits zero and peaks at 1,772,044,288 bytes. Input identities remain unchanged.

The profile contains **4,270 uniquely addressed functions**, no unresolved
symbols and zero callback faults. Three still-active frames are closed at
shutdown and explicitly marked partial. Selected observations are:

| Function | Calls | Instrumented self ms |
| --- | ---: | ---: |
| `native_end_css_effect_layer` | 186 | 3,723.595 |
| `native_draw_contoured_box_srgb` | 33 | 1,742.533 |
| `native_draw_rounded_rect_srgb` | 86 | 1,720.982 |
| `string__eq` | 46,036,873 | 899.556 |
| `css__string_to_length_unit` | 1,170,716 | 858.522 |

These are elapsed diagnostic timings, including instrumentation and native
waits. Inlined work belongs to its caller, recursive inclusive totals overlap,
and main-thread timing excludes background work. Module initialization is
outside the gate. The standalone adblock self-worker fallback also differs from
the production minimal helper. The thirty-second settle differs from the
five-second acceptance protocol. None of these timings or call counts supplies
instruction, frame-rate or optimization credit.

The [combined receipt](performance/chatgpt-sealed-profile-20261105.json)
preserves the profiler inputs, source transformation, guards, initial failures,
full raw profile, exact capture and the separate seven-pair production cohort.
This resolves the earlier V-source regeneration blocker without relaxing the
measurement or memory guards. The requested 5% Brave advantage remains unmet.

## November 5: packed CSS length-unit lookup

Commit `ef58a6de6` replaces the length-unit parser's lowercase/string comparison
chain with a bounded scalar key. All 49 supported spellings contain ASCII
letters and at most five bytes. Folding bit 5 and shifting each byte into an
explicit position preserves ASCII case matching independently of native byte
order. No other byte can become a supported lowercase letter. Empty and longer
inputs reject before packing, and no normalized string or borrowed input is
retained. The original implementation remains selectable with
`VOX_RETAIN_LENGTH_UNIT_ITERATION`; diagnostics have a separate opt-in marker.

**All 27 focused jobs pass**, including both implementations, poisoned
preallocation, ordinary GC, no GC and AddressSanitizer/UndefinedBehaviorSanitizer.
The tests cover all 49 spellings and ASCII case permutations, every possible
byte substitution at every position, Unicode, NUL, whitespace and length
boundaries, and allocation-free mixed-case lookup in a caller arena. Existing
length resolution, arithmetic, Typed OM and calculation-context checks also
pass. The current staged compiler matches the canonical compiler byte for byte,
with fallback disabled and the required compiler/runtime memory guards.

The unprofiled component uses V `-prod`, C `-O2`, production preallocation and
current-process hardware counters. Every public lookup is checked against the
original iteration. Construction, tokenization, oracle preparation, startup,
scratch retirement and teardown are outside the measured interval. Two control
and two candidate observations run in control/candidate/candidate/control order,
with separate branch diagnostics.

| Component | Lookups per observation | Control median instructions | Candidate median instructions | Reduction |
| --- | ---: | ---: | ---: | ---: |
| Original archived CSS dimension tokens | 656,600 | 455,410,008.5 | 62,751,473 | 86.221% |
| All 49 lowercase units | 490,000 | 246,543,257.5 | 50,818,181.5 | 79.388% |
| All 49 uppercase units | 490,000 | 373,591,171 | 50,930,532 | 86.367% |
| Original first-match `cap` | 500,000 | 72,586,795.5 | 57,618,843.5 | 20.621% |
| Invalid and out-of-range spellings | 600,000 | 453,446,147 | 44,023,694.5 | 90.291% |

The captured-token scene repeats the 6,566 dimension-unit spellings from the
two original archived CSS responses one hundred times. It represents authored
token frequency, **not runtime lookup frequency**. The initial component file
list included its test source twice and failed compilation before collecting
observations. Its original list, command, hashes and errors remain retained;
the corrected component and all subsequent result checks pass.

These are component results. No browser instruction saving, Brave acceptance
or broad-cadence advance is credited. The latest completed bundle inspected
after the feature commit lacks the packed lookup, while the shared production
lock is busy with a pending request. No separate production build is queued.
The production diagnostic and matched cohort are prepared for an eligible
completed bundle; an older binary cannot validate this feature.

The [length-unit receipt](performance/chatgpt-length-unit-20261105.json)
links source proofs, complete component counts, the initial failure, all focused
checks, compiler/fixture identities, memory guards and verified durable archives.
The original single SOCKS capture, scripts, pixel references and five-second
acceptance workload remain unchanged. The requested 5% Brave advantage remains
unmet. The subsequent whole-page validation is recorded below.

## November 5: packed lookup production validation and selected instruction scopes

The latest completed single-C-unit bundle, executable
`557eb0c8a7012096e4002361f9b66f873bd6ac15c97d5e151f127f4e876f4dcf`,
contains the packed lookup. Sealed source proofs and separate execution markers
confirm both the candidate and original iteration control. All 12 production
captures pass bootstrap, complete content identity and the unchanged pixel
reference. Per-capture executable, dependency, tool and fixture identities stay
stable. No separate build or app copy was needed.

The unprofiled four-pair diagnostic retains control/candidate/candidate/control
Vox order and alternating Brave captures. Control counts are 30,411,172,659 and
30,449,275,864; candidate counts are 30,598,811,866 and 30,123,102,072. Their
medians are **30,430,224,261.5 versus 30,360,956,969**, an observed 0.228%
reduction. The ranges overlap: conservative separation is **−187,639,207**.
There is **zero whole-page savings credit** and no new broad-check checkpoint.
The candidate completes 193/168 frame checkpoints versus the controls' 240/213;
all four record 11 box-build checkpoints. Host load ranges roughly 62–81 on 18
CPUs. These differences prevent attributing the median change to the lookup.
Every browser and kernel exit is zero; the underlying driver's exit 1 records
the unmet target. Four pairs also remain below seven-pair acceptance.

The [production receipt](performance/chatgpt-length-unit-production-20261105.json)
preserves every observation, source proof, content/pixel check, ownership audit,
raw counter interval, host condition and verified evidence archive. The memory
guard adopts 46 processes without errors and peaks at 1,904,001,024 bytes under
12 GiB. Original scripts, the saved SOCKS fixture, private profiles/caches,
five-second settle, 1024×768 viewport, scale 2 and launch-through-encoded-PNG
coalition boundary remain unchanged. OS filesystem/shader caches are retained.
The requested 5% advantage over Brave remains unmet.

Tooling commit `c072bc10f` adds selected current-process instruction scopes to
the sealed-source diagnostic profiler. All nine focused tooling tests pass,
including real recursive/partial scopes, background-thread exclusion, strict
counter validation and the optional no-inline compiler mode. The separately
instrumented browser builds from the same completed production receipt in
96.36 seconds, peaking at 3,852,615,680 bytes under 12 GiB. Its thirty-second
diagnostic passes bootstrap, full content and exact pixels with stable inputs,
zero profiler faults and one partial root frame. Runtime peak is 1,729,249,280
bytes under 3 GiB.

The [selected-scope profile](performance/chatgpt-targeted-profile-20261105.json)
records 352,666,095,950 process instructions while its gate is active. Selected
self scopes include animation-style updates (94,996,573,420), retained layout
contexts (69,812,481,469), module delivery (59,093,683,054) and drawing
(35,068,195,619); the native effect-layer completion scope records
3,689,908,341. These are leads for component experiments. C `-O1`, disabled
optional inlining and callback overhead change the workload substantially.
Scopes include concurrent process threads, and self subtracts only selected
children. Recursive inclusive totals overlap and cannot be summed. Module
initialization is excluded and the standalone adblock worker differs from the
production helper. This profile establishes neither production function costs
nor an unprofiled saving; it receives no acceptance or instruction credit.

## November 5: HTML animation clock ownership

Commit `1ff3be42a` removes a second animation sample from native drawing when
the displayed document belongs to the BrowserApp's actual Page and local-root
navigable. HTML's rendering task already samples animations before rAF and
layout, as upstream `HTML/EventLoop/EventLoop.cpp` does. Native sampling after
that task advanced another timestamp and dirtied the newly produced styles.
The native callback still requests future display ticks. Standalone documents
and mismatched or uninstalled page roots retain their native clock. Hidden and
render-blocked documents keep HTML's eligibility rules. The original native
sample remains selectable with `VOX_RETAIN_NATIVE_ANIMATION_TICK`; a separate
opt-in diagnostic marks clock ownership.

**All 14 final focused jobs pass**, covering 168 case executions. The 26-case
main-module selection passes with both clock modes under poisoned production
preallocation, ordinary GC and no GC. It covers real HTML rendering tasks,
unchanged timestamps through native paint, adoption of current animated
geometry, subsequent frames, hidden/blocked eligibility, standalone fallback,
existing paint batching, rAF delivery, font deferral and live image replacement.
The three new clock cases also pass with AddressSanitizer/UndefinedBehaviorSanitizer
in both modes at densities 1 and 2. Peak compile RSS is 9,123,495,936 bytes under
12 GiB; peak runtime RSS is 638,828,544 bytes under 3 GiB.

The [focused receipt](performance/chatgpt-animation-clock-20261105.json)
retains the initial optional-unwrapping/UI2-path compile error, the duplicated
grouped-source list, and a Retina run that exposed coordinate assumptions in
two existing tests and the new geometry assertion. The grouped selection then
passes at an explicit logical density of 1; the new assertion now normalizes
device coordinates and passes at density 2 as well. A sanitizer compile also
stopped when the shared disk filled. Only completed generated outputs and
private benchmark profiles/caches were retired; archived generated-C copies
were hash-verified before removal. The identical sanitizer flags subsequently
pass. Every original failure and corrected run remains retained.

The completed single-C-unit executable
`e9b0f545f8f76ca40e0702a144698e401df74cac834dd27cbde11be8d7300a24`
contains the final clock policy. Source proofs and a separate two-pair execution
diagnostic pass. All twelve captures across that diagnostic and the unprofiled
comparison pass JavaScriptCore bootstrap, complete content identity and the
unchanged pixel reference. Browser/kernel exits are zero and input identities
remain stable throughout. No separate production build or app copy is used.

| Four-pair diagnostic, launch through encoded document PNG | Observed instructions |
| --- | ---: |
| Native duplicate-sample control observations | 30,544,793,863; 30,709,289,768 |
| HTML-clock candidate observations | 29,950,837,855; 30,164,074,824 |
| Control median | 30,627,041,815.5 |
| Candidate median | 30,057,456,339.5 |
| Observed median reduction | 1.860% |
| Conservative control/candidate separation | 380,719,039 |

The positive separation triggers the 5,000,000-instruction checkpoint:
**all 47 broad checks pass**, including the screenshot set, live image/SVG
mutation reftests, native rendering checks and 200 exact AST comparisons across
the two GC modes. The cadence resets to zero. This cohort keeps
control/candidate/candidate/control Vox order and alternating Brave captures.
It uses the same saved SOCKS fixture, original scripts, private profiles/caches,
five-second unfocused settle, 1024×768 viewport, scale 2 and exclusive coalition
launch-through-PNG boundary. OS filesystem/shader caches remain retained.

Control frame checkpoints are 377/283; candidate checkpoints are 343/349.
All four record 11 box-build checkpoints. Starting Vox load averages range
12.56–15.45 on 18 CPUs. Sanitizer compilation overlaps part of the cohort and
the shared disk fills during that compile. These conditions and the differing
frame counts qualify causal attribution: the result is an observed four-pair
diagnostic, with no acceptance credit. Brave's four lower bounds range
17,576,370,228–19,477,715,158. Vox still exceeds them; four pairs, including only
two candidate observations, also fall short of the required seven-pair cohort.
The [production receipt](performance/chatgpt-animation-clock-production-20261105.json)
links every count, ownership audit, capture, source proof, memory guard and broad
check. Its guard adopts 46 processes without errors and peaks at 1,932,427,264
bytes under 12 GiB. Driver exit 1 records the unmet Brave target.

A separate [clock-advancement diagnostic](performance/chatgpt-animation-clock-timeline-20261105.json)
verifies that the displayed page continues animating. Observations at the
Document update and native-tick entries join the displayed document pointer to
**2,470 strictly increasing timestamps**, from 1,783.9 to 35,238.7 ms. The profile
records exactly 2,470 HTML rendering updates, Document animation updates and
animation-style callbacks, alongside 2,516 native-tick entries. Full content,
bootstrap and pixels pass exactly. The first observation compile used an
unavailable macro in preprocessed C and launched no browser; its failure and
corrected recipe are retained. C `-O1`, disabled optional inlining, observation
printing and the thirty-second settle make this eligibility evidence only.
It receives no timing or instruction acceptance credit.

The requested **5% advantage over Brave remains unmet**. These frozen-page
results establish neither live-site performance nor isolated rendering time or
scrolling FPS, and no qualifying catalog entry is added.

## November 5: production stack and frame-stage diagnostics

Two fresh production launches collect native stack samples; a third enables
the existing frame-stage instruction checkpoints. All three pass bootstrap,
full content, exact pixels and stable input identities. `xctrace` is unavailable
on this host, so these runs use `/usr/bin/sample`. The first sampler recipe
performs symbol lookup before collection; the second defers it. Their requested
windows and actual command durations are retained. Waiting threads dominate
the reports, and neither recipe establishes production instruction costs.

The checkpoint capture records 1,724 ordered cumulative readings with no
decreases. Its 312 context-ready/document-replayed intervals total
6,049,734,466 current-process instructions. Eight frame-complete/build-boxes
gaps total 8,016,038,231, but include intervening style and other work before
the box marker; they do not isolate tree construction. Frame-complete/prepared
gaps total another 5,110,390,928. These are leads for a finer profile, with
concurrent process threads included and no optimization credit. The
[production diagnostic receipt](performance/chatgpt-production-diagnostics-20261105.json)
retains every command, sample, checkpoint, PNG, identity, guard and host condition.

Tooling commit `c19ede019` adds `--optimization production` to the sealed C
profiler. It preserves the completed receipt's optimization and inlining flags;
the original `O1` mode remains the default. All eleven tooling tests pass,
including exact compiler-option preservation, CLI forwarding, invalid-mode
rejection and real recursive/partial callback execution under C `-O3`. Profiles
remain diagnostic because their callbacks and counters add work.


## November 5: profile with production compiler flags

The completed single-unit receipt for executable
`fc1b35e2a33b03af8106ca59b65b3f4961ed02cad05a2abff8fa1953c6135c1a`
supplies the sealed source and link inputs for a separate diagnostic executable.
The profiler retains the original C `-O3` and inlining flags. Compilation takes
1,360.49 seconds under heavy host contention and peaks at 10,358,833,152 bytes
under the 12 GiB guard. No production bundle is rebuilt or copied.

Both five-second captures pass bootstrap, complete content identity, unchanged
pixels and stable input identities. The selected-counter capture has zero
profiler faults and one partial root frame. Its active gate records
41,144,053,373 current-process instructions. Selected self scopes include module
fulfillment (11,106,078,835), retained layout (6,598,737,046), the document style
callback (5,155,118,184) and native CSS effect-layer completion (2,672,909,818).
Self excludes only selected children; concurrent process threads and callback
costs remain included. Recursive inclusive totals overlap. Module fulfillment
includes JavaScriptCore jobs and native binding calls, so it does not isolate
JavaScript parsing or execution. These counts cannot be compared directly with
the unprofiled launch-through-PNG coalition totals.

The second capture collects surviving function call counts and elapsed scopes,
with zero faults and three partial frames. It observes 48,237 URL constructions,
101,292 protected-value registrations and 155,050 host-function dispatches.
Counts alone establish neither redundant inputs nor an optimization opportunity.
A separate production leaf diagnostic passes the same rendering gates. Its
labels charge grouped handlers to their first command; elapsed times include
host waits at load averages above 100 on 18 CPUs. These observations guide
component experiments and receive no performance credit.

The [profile receipt](performance/chatgpt-production-optimized-profile-20261105.json)
links the verified archive containing compiler inputs, commands, raw profiles,
leaf observations, captures, guards and all eleven tooling-test results. Runtime
peaks stay below the 3 GiB guards. Original author scripts and the saved SOCKS
capture remain unchanged. The broad-check cadence stays at zero, and the
requested 5% advantage over Brave remains unmet.


## November 5: admitted URL input caching

Commit `cf91de94e` adds a binding-local memo of successful converted URL input
and optional-base pairs. It keeps 512 entries in two-way sets, compares the full
raw strings and base presence on every hit, and returns independent copies of
all record components. URL objects and searchParams owners remain fresh. A
32,768-bit admission filter avoids copying first-seen inputs into storage and
clears after 4,096 successful misses. Inputs or bases above 2,048 bytes bypass
the memo. Production preallocation resets replaced storage at a 2 MiB threshold
plus one bounded entry. Closing the binding clears both this memo and its
existing parsed-base cache. `VOX_RETAIN_URL_INPUT_PARSE` selects the base-only
control; separate diagnostics report cache hits.

A source-injected diagnostic records **48,258 constructions and 1,354 distinct
input/base pairs**, all in one binding. It prints after both WebIDL conversions,
so the engine still executes conversion order, reentry and exceptions. The
thirty-second C `-O1`/no-inline capture passes bootstrap, complete content and
unchanged pixels with stable identities. Its printing and instrumentation earn
no instruction credit. A separate five-second production style-invalidation
trace also passes those gates and is retained as a diagnostic lead.

**All 32 final focused jobs pass**, covering **572 case executions** with the
current compiler. Forty-five DOM URL cases and 25 JavaScriptCore binding cases
pass in both cache modes under poisoned preallocation, ordinary GC, no GC and
AddressSanitizer/UndefinedBehaviorSanitizer. Three workspace ownership cases pass
in each mode. Coverage includes raw keys, invalid and absent bases, hash
collisions, admission-filter saturation, oversized inputs, producer retirement,
cache resets/close, independent paths and query owners, coercion reentry,
original exceptions and unmodified upstream URL/query fixtures. Compile peak is
9,772,597,248 bytes under 12 GiB; runtime peak is 922,157,056 bytes under 3 GiB.
V frontend invocations retain their 10G limit.

The first no-GC stress run exceeded its 3 GiB guard at 3,275,014,144 observed
bytes. Arena retirement is inactive in that mode, leaving long-input parser
allocations unreclaimed. Final ordinary/no-GC runs use 64 short stress inputs;
poisoned preallocation and sanitized runs retain all 4,096 long inputs. The
failed run stays archived. An early component controller also ran before its
binary was published and stopped in preflight without samples. The prototype's
8.54% unique-input regression is retained with its source and counters.

Benchmark commit `4509b41d6` compares the same observed constructor sequence
against canonical parse/serialization results. Each scene uses alternating
control/candidate/candidate/control executions of one C `-O2` preallocated
component binary, with separate execution diagnostics. Reference setup and cache
teardown lie outside the measured parse/serialize intervals. The final observed
component medians are:

| Component scene | Fewer observed instructions |
| --- | ---: |
| Observed constructor sequence, empty memo | 60.733% |
| Observed constructor sequence, warm memo | 63.283% |
| Repeated relative inputs | 69.324% |
| Unique inputs | 0.339% |
| Oversized inputs | −0.157% |

The admission filter removes the prototype's material unique-input regression.
The small oversized-input regression is preserved. These component results do
not establish browser costs. The [focused/component receipt](performance/chatgpt-url-input-cache-20261105.json)
links all versions, raw observations, compiler/source proofs, guards, host
conditions, the observed input sequence and verified archives.

The latest completed production executable is
`f2762ca3223ba199dab08c476096c61accdd00ac812f125c9a6da279f9708b4d`,
compiled as 33 parallel C units with ThinLTO. Its completed receipt has identical
aggregate build-input hashes before and after compilation. Parallel builds do
not publish sealed preprocessed C; retained parser disassembly verifies the
admission filter, 4,096-miss reset, 2 MiB retirement threshold and independent
record-copy path. Separate candidate/control diagnostics confirm cache hits
only with the memo enabled. All twelve captures across diagnostics and the
unprofiled cohort pass bootstrap, full content, exact reference pixels and zero
browser/kernel exits. Executable, dependency, tool and fixture identities stay
stable. No separate production build or app copy is used.

| Four-pair launch-through-encoded-PNG diagnostic | Observed instructions |
| --- | ---: |
| Base-only control observations | 30,700,369,364; 30,605,155,434 |
| Input-memo candidate observations | 29,148,338,369; 30,052,916,083 |
| Control median | 30,652,762,399 |
| Candidate median | 29,600,627,226 |
| Observed median reduction | 3.432% |
| Conservative control/candidate separation | 552,239,351 |

The positive separation triggers the 5,000,000-instruction checkpoint:
**all 47 broad checks pass**. The screenshot set has 17 exact cases and three
within its existing bounds (`inline-node`: 13 pixels; `text-decorations`: 1,341;
`canvas-text`: 2,033). Native rendering checks and all 200 exact upstream AST
comparisons pass. No references or tolerances change; the cadence resets to zero.

The cohort retains the saved SOCKS fixture, original scripts, empty private
profiles/caches, five-second unfocused settle, 1024×768 viewport, scale 2 and
exclusive resource-coalition launch-through-encoded-PNG boundary for both
browsers. OS filesystem/shader caches remain retained. The guard adopts 45
process identities without errors and peaks at 1,770,110,976 bytes under 12 GiB;
controller/guard exit is zero. Driver exit 1 records the unmet target.

Controls complete 292/280 frame checkpoints and 10/11 box builds; candidates
complete 255/312 frames and 10/11 box builds. Starting Vox load averages range
22.64–33.19 on 18 CPUs, with focused sanitizer compilation overlapping the
cohort. Different frame counts and host load qualify causal attribution. This
is an observed four-pair diagnostic with only two candidate observations, below
seven-pair acceptance. Brave's four lower bounds range
16,235,663,407–16,433,599,280, still below Vox. No historical single/parallel-C
comparison receives optimization credit.

The [production receipt](performance/chatgpt-url-input-cache-production-20261105.json)
links every capture, raw count, ownership audit, disassembly proof, broad check
and verified archive. The requested **5% advantage over Brave remains unmet**.
These frozen-page results establish neither live-site performance, isolated
rendering time nor scrolling FPS, and no qualifying catalog entry is added.


## November 5: uniform-border effect surfaces and eligibility rejection

Commit `0413bb099` lets the effect-bounds pass enclose a uniform rounded border
instead of treating it as unknown ink. It retains a full stroke width and an
antialiasing fringe, covers both transformed native/SVG strokes and the portable
line renderer's screen-space width, and rejects non-finite geometry, unsupported
radii and native precision loss. Unknown operations and spatial filters keep
unbounded surfaces. `VOX_RETAIN_UNBOUNDED_BORDER_EFFECTS` selects the original
behavior; an opt-in diagnostic reports bounded groups.

All **12 final focused jobs pass**, covering **224 case executions** across
both variants, poisoned preallocation, ordinary GC, no GC and ASan/UBSan.
Checks include nesting, ancestor clips, fractional/rotated/shrinking/collapsed
transforms, scrolling, prior recording ownership and existing paint/border
regressions. Compile peak is 9,055,305,728 bytes under 12 GiB; runtime peak is
351,092,736 bytes under 3 GiB. The native static fixture is pixel-exact between
control and candidate at capture/backing scales 1 and 2, with full title,
readiness, viewport and element-count audits on all four fresh captures.

The isolated native scan benchmark (`6835e42ea`) uses identical synthetic ink
and exact expected bounds. Narrow versus full-viewport regions reduce observed
scan instructions by 12.74%/12.22% in the sparse-write scenes and 65.73%/64.87%
after full zero writes, at scales 1/2. This bypasses V lowering and excludes
painting, compositing and browser startup/output. It establishes no browser
saving or physical-residency guarantee.

The production diagnostic uses completed single-unit executable
`c21405463324fee09b119a326f4c2e047c30225650af19f8ee44763464b1cd57`.
Sealed-source checks confirm the final portable extent, guards and control.
All four frozen-page captures pass JavaScriptCore bootstrap, full content,
unchanged pixels, stable input identities and zero browser/kernel exits. Both
Vox variants report **zero eligible bounded border groups**. The harness rejects
eligibility and starts no unprofiled optimization comparison. **No whole-page
instructions are credited**, and no broad checkpoint is due.

A separate valid production command trace explains the rejection: each visible
effect group containing a uniform border also contains an SVG path, whose ink
remains unknown to this pass. The trace omits some offscreen commands and is a
diagnostic lead, not a complete rejection audit. Original scripts, the saved
SOCKS capture, pixel/content references and five-second page protocol remain
unchanged. Historical single/parallel compiler modes are not compared for credit.

The [receipt and verified archives](performance/chatgpt-effect-border-20261105.json)
retain the initial test's missing Chromium painting policy, the precursor
selection stopped after the portable-extent source refinement, a component
compile's unused shared-header function error, and a fixture audit using the
wrong selector JSON shape. All corrected final focused and native fixture
checks pass; every original failure remains retained. The broad-check cadence
stays at zero. The requested **5% advantage over Brave remains unmet**.


## November 5: solid SVG-fill effect surfaces

Commit `4cfd616db` lets solid SVG fills contribute a known ink envelope to an
opacity group. It reuses the serialized native path bounds, including both
transforms, curve controls and arc extrema, with a screen-space antialiasing
fringe. Strokes, gradients, patterns, malformed/non-finite paths and unsupported
effects retain the original unbounded behavior. The existing border envelope
can now participate in groups that also contain an eligible SVG fill.
`VOX_RETAIN_UNBOUNDED_SVG_EFFECTS` selects the original SVG behavior.

All **15 focused jobs pass**, covering **192 case executions**: the 23-case
selection runs in both variants under poisoned preallocation, ordinary GC,
no GC and ASan/UBSan, followed by two fresh four-case executions after the
format-only test commit `73471acda`. Sanitizers use C `-O0`. Compile peak is
5,531,303,936 bytes under 12 GiB; runtime peak is 282,001,408 bytes under 3 GiB.
Tests cover transformed bounds, curve/arc envelopes, rejected geometry, nesting,
clipping and live path replacement without altering an earlier recording.
The native static fixture is pixel-exact between variants at scales 1 and 2;
all four fresh captures pass title, readiness, viewport and element-count audits.
The original formatter verification and optional-comma classifier failures are
retained with the corrected verification and fresh executions.

Completed parallel executable
`e987541d3c1f1285d790a9886f45292a64c9a4671eb627d152f731f6b2e62cae`
uses 33 C units. Its receipt has identical aggregate build-input hashes before
and after compilation. Exact owned-source blobs at its recorded Git head and
available bounds-function disassembly are retained; this is not a sealed-C
proof. A nonblocking shared publication lease pins the canonical bundle through
the four native fixture captures, eligibility diagnostic and matched cohort.
No production build or app copy is made. The lease is released on completion.

All twelve frozen-page captures pass JavaScriptCore bootstrap, full content,
unchanged reference pixels, stable input identities and zero browser/kernel
exits. Separate diagnostics confirm bounded SVG groups with the candidate and
none with the control; diagnostics are disabled in the matched comparison.

| Four-pair launch-through-encoded-PNG diagnostic | Observed instructions |
| --- | ---: |
| Unbounded-SVG control observations | 29,615,362,005; 29,294,512,158 |
| Bounded-SVG candidate observations | 29,562,561,612; 29,137,324,292 |
| Control median | 29,454,937,081.5 |
| Candidate median | 29,349,942,952 |
| Observed median reduction | 0.356% |
| Conservative control/candidate separation | −268,049,454 |

The count ranges overlap, so **no whole-page instruction saving is credited**.
No broad checkpoint is due and the cadence stays at zero. Controls complete
348/300 frame checkpoints; candidates complete 358/375. Starting Vox load
averages range 21.97–30.37 on 18 CPUs. Those differences qualify causal
attribution. Brave's four lower bounds range 16,131,979,373–19,398,305,754,
below Vox; four pairs also remain below seven-pair acceptance.

The cohort retains the saved SOCKS fixture, original author scripts, empty
private profiles/caches, five-second unfocused settle, 1024×768 viewport,
scale 2 and exclusive-coalition launch-through-encoded-PNG boundary. OS
filesystem/shader caches remain retained. The memory guard adopts 50 process
identities without errors and peaks at 1,715,683,328 bytes under 12 GiB;
controller/guard exit is zero. Driver exit 1 records the unmet Brave target.

The [receipt and verified archives](performance/chatgpt-effect-svg-20261105.json)
retain the focused checks, source proofs, every raw count, ownership audit,
capture, command, guard and host condition. The requested **5% advantage over
Brave remains unmet**. These frozen-page results establish neither live-site
performance, isolated rendering time nor scrolling FPS; no catalog entry is added.


## November 5: shared JavaScript protection links

Commit `e537b584c` replaces the per-handle protection-index arrays with links in
a shared dense array and a map to each handle's newest protection. Every
JavaScriptCore protection still owns one root. Releasing a root updates both
neighbors and any moved root after swap removal, including when an older
duplicate moves into its removed tail's slot. Runtime close clears the links
and releases every actual JSC protection. The original array index remains
available with `VOX_RETAIN_PROTECTED_VALUE_ARRAY_INDEX=1`; the pre-existing
scalar control also remains available.

All **16 final focused jobs pass**, covering **384 case executions** across
candidate, array control and scalar control in poisoned preallocation, ordinary
GC, no GC and C `-O0` ASan/UBSan. The 32-case selection covers duplicate chains,
multiset churn and full drains, absent releases, actual JSC collection, runtime
close, WebIDL bindings, idle callbacks, custom elements and native host functions.
The earlier three-variant preflight also passes its 15 case executions. Final
focused compile peak is 6,366,199,808 bytes under 12 GiB; runtime peak is
233,259,008 bytes under 3 GiB.

The component benchmark (`ea384f9fa`) uses real JSC protection APIs on a bank of
objects independently kept alive by a JS global. Each measured interval excludes
bank setup, final bank verification and runtime close. One executable, compiled
with production C `-O3` and preallocation, runs array/candidate/candidate/array;
two additional diagnostic runs confirm branch execution separately. Checksums
match the exact number of protections in every run.

| Component scene | Median instruction reduction |
| --- | ---: |
| Distinct-handle churn | 9.405% |
| One handle with many protections | 0.112% |
| Duplicate fanout | 1.736% |
| Absent-handle releases | −0.388% |

The absent-handle ranges overlap; the small regression remains retained. These
component results do not establish browser savings or trigger a whole-page broad
checkpoint. The initial benchmark compile's deprecated cast and the archive
finalizer's incorrect generated-C path are retained; corrected independent
compilation, measurements and archive verification pass without rerunning or
dropping successful observations.

The [focused/component receipt](performance/chatgpt-protected-value-links-20261105.json)
links the raw counts, source proofs, guards, host conditions and verified archive.

The earlier browser-validation checkpoint was blocked. Its completed executable,
`d0eac328379f92fcaef0206c83caad98113c17c97b78748df06f1995ba79758e`,
predated the linked registry. Shared builds failed first on an unfinished
navigation method, then on a generated-C optional CSP request-pointer conversion
in navigation embedding policy. The availability receipt, harness and failed
builds remain retained; that checkpoint launched no browser captures.

The subsequent completed production executable is
`142853c750815d0bf22b98526a0bca75806620c7c58e768b2e1f9c58364eb0f0`,
compiled as 33 parallel C units. Its aggregate build-input hashes match before
and after compilation. Exact owned-source blobs at its recorded Git head and
available registry-function disassembly are retained; no sealed-C proof is
claimed. A nonblocking shared publication lease pins the canonical bundle
through the separate execution diagnostic, matched cohort and broad checks.
The lease is released after completion. No separate production build or app
copy is used.

All twelve frozen-page captures pass JavaScriptCore bootstrap, full content,
unchanged reference pixels, stable inputs and zero browser/kernel exits. Separate
diagnostics confirm the linked registry only in the candidate and the original
array registry only in the control. Diagnostics are disabled in the matched runs.

| Four-pair launch-through-encoded-PNG diagnostic | Observed instructions |
| --- | ---: |
| Array-registry control observations | 30,015,745,038; 30,214,494,522 |
| Linked-registry candidate observations | 29,933,821,350; 29,528,988,360 |
| Control median | 30,115,119,780 |
| Candidate median | 29,731,404,855 |
| Observed median reduction | 1.274% |
| Conservative control/candidate separation | 81,923,688 |

The positive separation triggers the 5,000,000-instruction checkpoint:
**all 47 broad checks pass**. The screenshot set has 17 exact cases and three
within existing bounds (`inline-node`: 13 pixels; `text-decorations`: 1,341;
`canvas-text`: 2,033). Native rendering checks and all 200 exact upstream AST
comparisons pass. No references or tolerances change; the cadence resets to zero.

Controls complete 484/471 frame checkpoints; candidates complete 468/476.
Starting Vox load averages range 5.85–7.91 on 18 CPUs. The frame and host-load
differences qualify causal attribution. This is a four-pair diagnostic with two
candidate observations, below seven-pair acceptance. Brave's four lower bounds
range 18,526,748,178–19,454,558,194, still below Vox. No historical compiler-mode
comparison receives instruction credit.

The cohort retains the saved SOCKS fixture, original scripts, empty private
profiles/caches, five-second unfocused settle, 1024×768 viewport, scale 2 and
exclusive-coalition creation-through-encoded-PNG boundary. OS filesystem/shader
caches remain retained. The memory guard adopts 42 process identities without
errors and peaks at 1,751,695,360 bytes under 12 GiB. Controller/guard exit is
zero; driver exit 1 records the unmet Brave target.

The [production receipt](performance/chatgpt-protected-value-links-production-20261105.json)
links every count, capture, source proof, ownership audit, broad check, guard,
host condition and verified archive, including the earlier unavailable-bundle
checkpoint. The requested **5% advantage over Brave remains unmet**. These
frozen-page results establish neither live-site performance, isolated rendering
time nor scrolling FPS, and no qualifying catalog entry is added.


## November 5: byte percent encoding and nested cache initialization

Commit `78a6b88be` percent-encodes valid UTF-8 with an exact-sized owned byte
buffer. All encode sets escape non-ASCII code points, so their original UTF-8
bytes can be escaped directly. Unchanged ASCII still returns an owned clone;
malformed UTF-8 keeps the original rune decoder and its replacement behavior.
`VOX_RETAIN_RUNE_PERCENT_ENCODING` selects the original encoder for comparisons.

The native binding sanitizer uncovered a bug in the earlier input cache,
reproduced with both encoders. An explicit fixed pointer-array default became
an array expression inside a nested C aggregate initializer. Clang treated that
expression as the first pointer element, leaving cache slot zero pointing to
stack storage. Generated-C probes and a small strict Clang reproducer confirm
the conversion. Commit `3d1dba1a8` removes the explicit default and uses aggregate
zero initialization. The nested-owner regression fails before this change and
passes afterward, including all 512 initial slots, bucket-zero admission and
clear/reuse. The direct constructor alone did not reproduce the bug. The native
owner's generated constructor and actual JSC sanitizer checks confirm the fix.

The combined **48-job focused verification passes 1,488 case executions**. It
carries 24 successful URL and isolated file-policy jobs with unchanged encoder
sources; those generated programs do not include DOMURL. It freshly runs 24
DOMURL/native binding jobs after the cache fix, covering 576 executions in both
encoder modes. Poisoned preallocation, ordinary GC, no GC and C `-O0` ASan/UBSan
pass. Checks cover every ASCII byte, all nine sets and both space policies,
Unicode boundaries, malformed sequences, random scalar sequences, input-arena
retirement, actual JSC coercion/reentry, cache eviction and close. Compile peak
is 5,411,192,832 bytes under 12 GiB; runtime peak is 947,634,176 bytes under 3 GiB.

The component benchmark (`25fb5ec5c`) uses production C `-O3`, **unpoisoned**
preallocation, exact rune-based output oracles and one executable for
control/candidate/candidate/control observations. Setup and oracle creation are
outside the instruction interval; output checks and scratch retirement remain
inside, with workspace setup amortized across 64 repetitions. Two additional
execution diagnostics remain separate from the unprofiled summary.

| Component scene | Median instruction reduction |
| --- | ---: |
| Single ASCII path characters | 62.042% |
| Single escaped query characters | 63.010% |
| Unchanged ASCII string | 86.641% |
| Mixed query | 46.670% |
| Space-as-plus form input | 52.881% |
| Unicode | 80.761% |
| Malformed UTF-8 | −3.655% |

The malformed-input regression remains retained. Preliminary cohorts used a
workspace per repetition and/or poisoned allocation; all their observations and
source versions remain preserved. A preliminary summary accidentally included
the diagnostic control and is corrected from the unchanged raw observations.
Changes in benchmark boundaries or poisoning receive no engine optimization
credit. The initial whole-URL selection also combined a process-wide file-origin
test with tests requiring default policy; the final selection isolates it without
changing assertions. The costly full-DWARF diagnostic build was stopped after
the relevant IR/assembly was retained and receives no validation credit.

The [encoder receipt](performance/chatgpt-percent-encoding-bytes-20261105.json)
and [cache correctness receipt](performance/url-input-slot-initialization-20261105.json)
link the focused checks, raw observations, failing controls, source proofs,
guards, host conditions and verified archives. The cache fix is shared by both
encoder modes and receives no percent-encoder performance attribution.

Browser validation remains pending. Completed executable
`e05f01a6c41853464760ce4b59cf1782813fca8b9b1e45de22d7fe22be7a1b5c`
contains the encoder marker, but its recorded source head and aggregate input
hash do not establish the final encoder and cache fix. The current source hash
is stable across two reads and differs from that receipt. Another shared build
is active; no separate production build or app copy is made. No page captures
or instruction trials are launched for this change. The prepared comparison
retains the original SOCKS fixture, author scripts and content/pixel references.
The [availability receipt](performance/chatgpt-percent-encoding-bytes-production-20261105.json)
preserves that preflight and harness. **No whole-page saving is credited**, no
broad checkpoint is due, and the cadence stays at zero. The requested **5%
advantage over Brave remains unmet**.


## November 5: tracking audit of the current frozen capture

The existing read-only detector now audits the current v2 SOCKS capture:
**293 scripts, 3,610,641 bytes, four name-based review candidates and no parse
errors**. No archived script matches an existing script-blocking rule. All 380
unresolved imports are computed dynamic imports; an empty direct-importer list
therefore does not establish an unused module.

| Review candidate | Bytes | Direct static importers | Source files mentioning its filename |
| --- | ---: | ---: | ---: |
| `analytics-C3m-dpbI.js` | 4,171 | 8 | 14 |
| `analytics-ces-business-context-DAjYxggM.js` | 112,410 | 0 | 1 |
| `native-telemetry-CLXxBfSg.js` | 10,679 | 0 | 1 |
| `performance-metrics-CiFEOZ7n.js` | 46,391 | 0 | 1 |

Each of the three candidates with no direct importer appears in a wrapped
dynamic-import expression. Telemetry also contains `visibilitychange`,
`pagehide` and `pageshow` listener code. These are dependency and lifecycle
review leads, not proof of execution or of a resolver's semantics. **No safe
additional script removal is established**, and filtering is not changed.

Existing rules block both XHR and Ping probes for the business, performance and
stats-flush event endpoints. These are explicit policy probes: retained replay
logs do not distinguish Fetch from Beacon and do not by themselves establish
which browser blocked a request. All script, manifest, request-log, detector,
lexer and filter-engine hashes remain stable throughout the audit. It executes
no author code, downloads nothing and launches no browser. The
[receipt and verified archive](performance/chatgpt-tracking-audit-v2-20261105.json)
retain the dependency graph, wrapped-import contexts, exact decisions and guards.

The requested **5% advantage over Brave remains unmet**.


## November 5: encoder production availability follow-up

Two newer parallel builds completed compilation and smoke checks but were
superseded after their source inputs changed. The next attempt failed in
`native/include/native_graphite_canvas.h`: the pinned Skia API has no
`SkCanvas::writePixels(SkPixmap, int, int)` overload. That graphics file belongs
to concurrent work and is not changed by this task. The
[availability receipt](performance/chatgpt-percent-encoding-bytes-production-20261105.json)
retains the completed/superseded attempts, compiler failure, memory guards and
verified archives. A read lease confirmed that the available executable still
has SHA-256 `e05f01a6c41853464760ce4b59cf1782813fca8b9b1e45de22d7fe22be7a1b5c`;
its receipt still cannot prove the final encoder and nested-cache source.

The shared build guard remains busy. No separate build is queued, no app is
copied and no browser trial is launched. The 48 focused jobs and component
results remain valid in their separate receipts; final production comparison
is pending. No whole-page saving is credited, broad-check cadence stays at
zero, and the requested **5% advantage over Brave remains unmet**.


## November 5: completed byte-encoder production comparison

Completed parallel executable
`4cd3e2050a02a7bead8658f1c6dbe031cb1dd446feddd757a31c3cb12fe45d35`
contains the final byte encoder and nested URL-cache initialization fix. Its
33-unit receipt has matching before/after aggregate build-input hashes. The
four owned source blobs match the receipt's recorded Git head; available
encoder disassembly is retained. A nonblocking shared publication lease pins
the canonical bundle throughout the comparison. No app is copied or separate
production build requested.

All **12 fresh captures pass bootstrap, complete content and exact unchanged
pixels**. Separate diagnostics show the byte-encoder marker only in the
candidate. The matched captures disable that marker and keep the original
rune encoder as the control. The cache initialization fix remains enabled in
both variants and receives no encoder performance attribution.

| Unprofiled frozen-page variant | Observed launch-through-PNG instructions |
| --- | ---: |
| Rune control 1 | 29,659,100,317 |
| Byte candidate 1 | 29,697,680,502 |
| Byte candidate 2 | 29,246,617,410 |
| Rune control 2 | 29,672,904,438 |
| Control median | 29,666,002,377.5 |
| Candidate median | 29,472,148,956 |

The median is **0.653% lower**, but the observed ranges overlap: the conservative
separation is **−38,580,185 instructions**. One candidate regresses against both
controls. Therefore **no whole-page saving is credited**, no broad checkpoint
is triggered and the cadence stays at zero. Frame checkpoints are 362/361 for
controls and 363/359 for candidates. Host one-minute load rises from 82.35 to
132.75 on 18 CPUs; that contention and frame variation further limit attribution.
The four Brave references range from 16,096,373,487 to 16,358,539,431 observed
instructions across their lower/upper bounds. Four matched pairs are below
seven-pair acceptance and remain far from the requested 5% advantage.

The original frozen SOCKS capture and author bytes, private profiles/caches,
five-second unfocused settle, 1024×768 viewport, backing scale 2 and exclusive
coalition creation-through-encoded-document-PNG scope remain unchanged. OS
filesystem/shader caches are retained; GPU and outside-coalition service work
are excluded. This is frozen-page evidence, with no live-site, isolated-rendering
or scrolling claim. The outer guard exits zero, adopts 47 process identities
without errors and peaks at 1,739,374,592 sampled RSS bytes under 12 GiB. Both
phase controllers exit zero; the browser comparison driver's separate exit one
records the unmet Brave gate.

The [completed receipt](performance/chatgpt-percent-encoding-bytes-production-20261105.json)
links counters, audits, PNGs, commands, source proofs, actual exits and six
verified archives. It preserves the earlier pending receipt and all inspected
superseded/failed build attempts. The publication lease is released. **The
requested 5%-below-Brave target remains unmet**.


## November 5: direct compact DOM identity replies

Commit `e3a4a961c` serializes already-materialized element replies directly as
`{"bridgeKey":...}` instead of constructing a one-property JSON map. The
existing JSON string encoder still owns escaping and byte behavior. Keys over
256 bytes keep the original map encoder. First-use hydration, non-element
node states, wrapper identity, live mutation replay and collection reply arenas
retain their existing behavior. `VOX_RETAIN_IDENTITY_REPLY_MAP=1` selects the
map control; `VOX_IDENTITY_REPLY_DIAGNOSTICS=1` reports direct execution once.

All **24 final focused jobs pass**, comprising eight compile jobs and sixteen
runtime jobs: both reply modes under poisoned preallocation, ordinary GC,
no GC and AddressSanitizer/UndefinedBehaviorSanitizer. Generated-C test calls
confirm **296 test-function executions**: seven query-wire cases and thirty
native bridge cases, each in both reply modes and all four allocation/check
modes. New cases cover arbitrary/escaped/invalid byte keys, the size boundary,
input-arena retirement, first hydration, non-element state and actual
JavaScriptCore wrapper identity after live mutations. Existing collection
checks also retain temporary reply bytes only until the JavaScript copy.

Tooling commit `31d22d688` runs four alternating unprofiled component trials,
with separate execution diagnostics and exact output/checksum checks. Setup,
oracle construction and warmup are outside the interval; allocation, batched
scratch scopes and output checks are counted.

| Synthetic reply-key component | Median observed instruction reduction |
| --- | ---: |
| Generated element/query/created keys | 70.305% |
| Empty key | 74.108% |
| Escaped keys | 55.360% |
| Unicode keys | 69.108% |
| 255-byte key | 37.415% |
| 256-byte key | 45.304% |
| 257-byte map fallback | −0.244% |
| 16 KiB map fallback | −0.872% |
| Malformed UTF-8 key | 69.417% |

The unrestricted prototype regressed 7.227% on the 16 KiB key, prompting the
bounded fallback. That cohort and all 24 prototype checks remain retained.
The initial fixture compile error and an unregistered-parent fixture crash,
also reproduced with the map control, are retained as failures. The final
fixture registers the parent before querying child node state. No failed
attempt is relabeled as a passing check.

The [focused/component receipt](performance/chatgpt-identity-reply-20261105.json)
links the exact counts, source/executable hashes, commands, guards and verified
archives. Component gains establish no whole-page saving or Brave acceptance;
production validation is recorded separately below.


## November 5: compact identity reply production comparison

The first production attempt rejects during source preflight: the available
bundle contains the marker, but neither recorded Git head proves the final
owned source. Its controller and guard failure are retained, with **zero
browser launches and no instruction credit**. A later completed canonical
bundle supplies the final twelve owned implementation blobs at its recorded
head and stable before/after aggregate build-input hashes. Available reply
and caller disassembly is retained, without a sealed-C claim.

The valid cohort pins 33-unit parallel executable
`c5a048a5d30aeb1f1acde7e869d3c6a3a2335657f1499a6964db0b1300b7203f`
under a nonblocking shared publication lease. All **12 fresh captures pass
bootstrap, complete content and exact unchanged pixels**. The separate
diagnostic confirms direct reply execution only in the candidate; matched
captures disable diagnostics. Both modes preserve hydration and oversized-key
fallback. No author script or resource bytes are changed.

| Unprofiled frozen-page variant | Observed launch-through-PNG instructions |
| --- | ---: |
| Map control 1 | 30,055,670,421 |
| Direct candidate 1 | 29,358,366,728 |
| Direct candidate 2 | 29,770,021,754 |
| Map control 2 | 30,154,698,113 |
| Control median | 30,105,184,267 |
| Candidate median | 29,564,194,241 |

The observed median reduction is **1.797%**. The ranges separate by a
conservative **285,648,667 instructions**, triggering the required broad
checkpoint. All **47 checks pass**: twenty screenshot cases (seventeen exact,
three within existing fuzzy limits), twenty-two native compile/runtime jobs,
four AST compile/runtime jobs covering 100 exact fixtures in each GC mode,
and one pixel-diff control job. References and tolerances remain unchanged.
The existing fuzzy cases differ in 13 inline-node pixels, 1,341 text-decoration
pixels and 2,033 canvas-text pixels (578 sparse outliers).

Control frame checkpoints are 450/472 versus 478/472 for candidates. One-minute
host load falls from 19.21 to 10.06 on 18 CPUs over the matched cohort. Frame
variation, changing contention and only two observations per variant limit
causal attribution. The four Brave reference intervals span 18,488,464,895 to
19,318,261,884 observed instructions. The candidate's highest observed count
is still about 1.61 times the lowest Brave count. Four matched pairs remain
below seven-pair acceptance; **the requested 5% advantage remains unmet**.

The original SOCKS capture and author scripts, fresh private profiles/caches,
five-second unfocused settle, 1024×768 viewport, scale 2 and exclusive-coalition
creation-through-encoded-document-PNG scope remain unchanged. OS filesystem/
shader caches are retained; GPU and outside-coalition services are excluded.
There is no live-site, isolated-rendering or scrolling claim. The outer guard
exits zero, adopts 46 process identities without error and peaks at
1,744,633,856 sampled RSS bytes under 12 GiB. Both phase controllers and broad
checks exit zero; the comparison driver's separate exit one records the unmet
Brave gate.

The [completed production receipt](performance/chatgpt-identity-reply-production-20261105.json)
links raw counters, audits, PNGs, source proofs, host conditions, commands,
actual exits and six verified archives. The rejected preflight, prototype
regression and corrected fixture failures remain preserved. The publication
lease is released and broad-check cadence resets to zero. **No 5%-below-Brave
acceptance is claimed**.


## November 5: media-feature name dispatch

Commit `6dd324679` replaces repeated media-feature name chains with a lookup by
byte length followed by a `MediaFeatureID` switch. The original inexpensive
hover branch stays ahead of general dispatch. There is no name/value cache:
each call observes the current feature name, viewport, display density and
preferences. The original complete name-chain function body remains unchanged
as a control, selected with `VOX_RETAIN_MEDIA_FEATURE_NAME_CHAIN=1`.
`VOX_MEDIA_FEATURE_LOOKUP_DIAGNOSTICS=1` reports an executed new path once.

All **12 final focused jobs pass**: four compilations and both lookup modes
under poisoned preallocation, ordinary GC, no GC and AddressSanitizer/
UndefinedBehaviorSanitizer. Generated-C call sites confirm **344 test-function
executions** (43 cases × four allocation/check modes × two lookup modes).
The new cases cover all 37 supported identifiers, case-sensitive and arbitrary
byte names, zero/fractional viewports, live preference/density changes, direct
expression-name edits and caller-storage retirement. Existing media-query,
CSSOM, shadow-root, precision, owned-value and parse-retention cases pass too.

Tooling commit `8fd13f0fb` measures the public parsed-query evaluator, including
lookup, result checks, allocation and batched scratch scopes. Parsing, oracle
creation and warmup are excluded. Four alternating unprofiled trials retain
every observation, with separate execution diagnostics.

| Synthetic query component | Median observed instruction reduction |
| --- | ---: |
| Width queries | 34.256% |
| Early feature names | −1.818% |
| Preference queries | 33.403% |
| Resolution and ratio queries | 28.239% |
| Boolean queries across every supported name | 18.724% |

The first version regressed 2.979% on early-name queries. Preserving the hover
branch reduces that regression but does not eliminate it. Both cohorts and
their passing correctness matrices remain in verified archives; the regression
is not excluded from the report. These are synthetic query-evaluation costs,
not isolated classifier costs or whole-page savings, and do not advance the
broad-check cadence.

The [focused/component receipt](performance/chatgpt-media-feature-lookup-20261105.json)
links source/executable hashes, generated test calls, counters, checksums,
commands, memory guards and verified archives. The production comparison
below uses the existing original-script SOCKS capture and unchanged references.


## November 5: media-feature lookup production comparison

The completed 33-unit parallel bundle supplies final source proof for the
lookup, original name chain and enum definition. Its before/after aggregate
build-input hashes match; the three owned/dependency blobs match the recorded
Git head. Available feature/caller disassembly is retained, without a sealed-C
claim. A nonblocking shared publication lease pins canonical executable
`9a2431f805058be888099948b5299edebb507a36db306d4eb2703eeef9ded69e`.
No app is copied or separate production build requested.

All **12 fresh captures pass bootstrap, complete content and exact unchanged
pixels**. The separate diagnostic marker confirms entry into the candidate
lookup only when enabled; individual name/enum branch counts are not collected.
Matched captures disable diagnostics and retain the original chain as control.

| Unprofiled frozen-page variant | Observed launch-through-PNG instructions |
| --- | ---: |
| Name-chain control 1 | 29,772,715,411 |
| Dispatch candidate 1 | 29,718,826,655 |
| Dispatch candidate 2 | 29,890,442,132 |
| Name-chain control 2 | 29,792,562,184 |
| Control median | 29,782,638,797.5 |
| Candidate median | 29,804,634,393.5 |

The candidate median is **0.074% higher**. The ranges overlap, with conservative
separation **−117,726,721 instructions**. Therefore **no whole-page saving is
credited**, no broad checkpoint is triggered and the cadence stays at zero.
Both candidates are retained, including the one that regresses against both
controls. Component gains and their early-name regression remain separate.

Control frame checkpoints are 472/466 versus 458/452 for candidates. One-minute
host load ranges from 10.85 to 15.66 on 18 CPUs. The four Brave reference
intervals span 16,187,500,778 to 19,233,554,705 observed instructions. Variation,
only two observations per variant and four total pairs limit attribution and
fall short of seven-pair acceptance. **The requested 5% advantage over Brave
remains unmet**.

The original frozen SOCKS capture, author scripts and pixel/content references,
fresh private profiles/caches, five-second unfocused settle, 1024×768 viewport,
scale 2 and exclusive-coalition creation-through-encoded-document-PNG scope
remain unchanged. OS filesystem/shader caches are retained; GPU and services
outside the coalition are excluded. This establishes no live-site,
isolated-rendering or scrolling improvement. The outer guard exits zero,
adopts 43 process identities without error and peaks at 1,763,131,392 sampled
RSS bytes under 12 GiB. Both phase controllers exit zero; their comparison
driver's separate exit one records the unmet Brave gate.

The [completed production receipt](performance/chatgpt-media-feature-lookup-production-20261105.json)
links raw counters, audits, PNGs, source proof, host conditions, commands,
actual exits and five verified archives. Every component and page observation
is retained. The publication lease is released; **no 5%-below-Brave acceptance
is claimed**.


## November 5: one snapshot and scan for animation property changes

Commit `566c5cb96` takes one owned snapshot of the current animated-property
map and scans the old/new union once for invalidation, compositor eligibility
and local/background paint classification. Previously the callback cloned the
current map three times and repeated overlapping value comparisons. Public
snapshot callers still receive independent maps, and no map/sample reference
escapes in the new result. Custom-property handling, sample retirement and
subsequent descendant/style updates retain their existing ownership rules.

The three original classifiers are byte-identical and remain the control via
`VOX_RETAIN_SEPARATE_ANIMATION_CHANGE_SCANS=1`.
`VOX_ANIMATION_CHANGE_SCAN_DIAGNOSTICS=1` reports an executed nonempty candidate
scan once. All **12 final focused jobs pass**, with **376 test-function
executions**: 47 cases × four allocation/check modes × two variants. The matrix
covers every longhand's addition/change/removal, non-longhand and added-key
classification, mixed insertion orders, public snapshot isolation, inherited
values, compositor behavior and sample-arena retirement/projection. Both
variants run with poisoned preallocation, ordinary GC, no GC and ASan/UBSan.

Tooling commit `ed8c5e961` measures 128 deterministic animation/style updates
on 64 targets. Each counted update checks five computed properties against an
ordinary-storage reference frame. Setup, reference construction, layout, paint
and teardown are excluded; updates, snapshot/scanning work and value checks are
included. Four unprofiled control/candidate/candidate/control runs retain every
observation, with separate execution diagnostics.

| Animation/style component | Median observed instruction reduction |
| --- | ---: |
| Opacity and transform | 3.539% |
| Inherited color | 0.756% |
| Mixed layout and paint properties | 2.445% |
| Unchanged opacity | 2.262% |

The separate correctness preflight and its raw counts are retained outside
that prescribed comparison: it lacked before/after fingerprints and a
host-before receipt. Component gains establish no page or Brave result.

### Correcting the focused test runtime

The first poisoning run faults in V's closure live directory. It omitted the
explicit staged-runtime module search path, so the compiler used its default
closure runtime. The unchanged standalone
`platform/closure_metadata_arena_test.v` independently reproduces the same
poisoned-directory failure without this optimization. The corrected command
uses the production overlay path; that standalone probe and the entire final
matrix pass. Generated-C initialization/lock excerpts confirm the metadata
arena hooks in the corrected tests and their absence in the first binary.
The component's module path and metadata globals confirm the overlay helper.
The staged runtime manifest and all its owned-file hashes also verify exactly.

The production build already uses this overlay. This is a test-configuration
correction, with **no engine/runtime change or instruction credit**. Earlier
commands in this log that omitted the module search path identify compiler
bytes but do not establish use of the production closure overlay. Historical
raw results are preserved; no prior result is silently rewritten.

The [focused/component receipt](performance/chatgpt-animation-change-scan-20261105.json)
links source/executable hashes, all 376 generated test calls, both closure
probes and their actual exits, the failed initial matrix, counters, checksums,
commands, guards and the verified archive. No whole-page saving is credited by
this component evidence, and the broad-check cadence remains unchanged.


## November 5: animation change-scan production comparison

The first standalone source check stops before launching a browser because a
concurrent `RuleCache` field addition changes a dependency file. An intended
harness edit does not match the spaced source list; the first guarded controller
therefore rejects the same overbroad preflight, also with zero browsers. Both
records and the incorrect harness are retained. The corrected controller proves
the two owned feature blobs at the completed receipt head, checks the snapshot/
invalidation functions against current text, and archives the receipt-head
dependency as a **reference, not a sealed copy of a dirty dependency**. Unrelated
RuleCache work receives no validation credit.

The valid cohort pins 33-unit parallel executable
`9078cb555e014f8651a73ef59b2219fc924b41bc0adcc12b901908cb7f4c2ad6`
with a nonblocking shared publication lease. Before/after aggregate build-input
hashes match, and available scan/callback disassembly is retained. There is no
sealed-C claim. All **12 fresh captures pass bootstrap, complete content and
exact unchanged pixels**. A separate nonempty-scan marker appears only in the
candidate; matched captures disable diagnostics. Both variants use the same
production runtime overlay, so the focused-test correction gets no credit.

| Unprofiled frozen-page variant | Observed launch-through-PNG instructions |
| --- | ---: |
| Separate-scan control 1 | 30,126,652,599 |
| Single-scan candidate 1 | 29,982,530,837 |
| Single-scan candidate 2 | 28,789,416,597 |
| Separate-scan control 2 | 29,610,304,198 |
| Control median | 29,868,478,398.5 |
| Candidate median | 29,385,973,717 |

The candidate median is **1.615% lower**, but ranges overlap substantially:
the conservative separation is **−372,226,639 instructions**. Therefore **no
whole-page saving is credited**, no broad checkpoint is triggered and the
cadence remains zero. Every sample is retained, including the first candidate
that exceeds the second control. The component result remains separate.

Control frame checkpoints are 476/479 versus 473/479 for candidates. One-minute
host load ranges from 20.81 to 24.81 on 18 CPUs. The four Brave reference
intervals span 16,215,913,246 to 17,001,783,414 observed instructions. Variation,
only two observations per variant and four total pairs limit attribution and
fall short of seven-pair acceptance. **The requested 5% advantage remains unmet**.

The original SOCKS fixture, author scripts and pixel/content references,
fresh private profiles/caches, five-second unfocused settle, 1024×768 viewport,
scale 2 and exclusive-coalition creation-through-encoded-document-PNG scope
remain unchanged. OS filesystem/shader caches remain retained; GPU and
outside-coalition services are excluded. No live-site, isolated-rendering or
scrolling improvement is established. The outer guard exits zero, adopts 42
process identities without error and peaks at 1,737,506,816 sampled RSS bytes
under 12 GiB. Both phase controllers exit zero; the comparison driver's
separate exit one records the unmet Brave gate.

The [completed production receipt](performance/chatgpt-animation-change-scan-production-20261105.json)
links counters, audits, PNGs, source proofs, host conditions, commands, actual
exits and four verified archives. It preserves the failed preflights, test-runtime
mismatch and independent closure probes. No app is copied or duplicate build
queued. The publication lease is released; **no 5%-below-Brave acceptance is
claimed**.


## November 5: direct matrix field multiplication

Commit `4073ac8c1` replaces indexed `FloatMatrix4x4` multiplication with sixteen
direct field dot products. Each preserves the original zero-initialized,
left-to-right accumulation, including zero terms. It introduces no identity or
affine shortcut and no floating-point reassociation. The original accessor
loop is byte-identical apart from its method name and remains the control via
`VOX_RETAIN_ACCESSOR_MATRIX_MULTIPLY=1`. The diagnostic flag
`VOX_MATRIX_MULTIPLY_DIAGNOSTICS=1` reports the executed candidate once.

All **15 focused arithmetic jobs pass**, with **40 test-function executions**:
four cases × five modes × both variants. The cases cover noncommuting
transforms, all 256 basis pairs, 1,024 randomized finite/raw-bit matrix pairs,
signed zero, subnormals, infinities and NaNs, and no preallocation-arena growth.
Non-NaN results match the original loop bit for bit; NaN classification is
checked without claiming equal NaN payloads or floating-point exception flags.
The five modes include poisoned preallocation, ordinary GC, no GC, production
C `-O3`, and ASan/UBSan. Every compiler invocation uses the explicit production
runtime overlay, its 10 GiB compiler limit and a memory guard.

The complete wider CSS selection is retained and **does not pass**. Its 768
test-function calls have identical failure sets in both variants: the existing
geometry-provenance expectation and extrapolated-opacity expectation fail
under preallocation and sanitizers; opacity also fails under ordinary GC and
no GC. The initial failed selection and a separate accessor-control execution
are retained as well. No case is removed or weakened, and these failures are
not counted as passing arithmetic checks.

Tooling commit `f46fe400c` measures 32,768 products per scene through the public
method. Each counted product checks all sixteen results against the accessor
oracle. Fixture/oracle construction and warmup are excluded; a common
non-inlined wrapper, result checks and checksum remain included. Four
unprofiled control/candidate/candidate/control observations have matching
checksums, with two execution diagnostics kept separately.

| Matrix component | Median observed instruction reduction |
| --- | ---: |
| Identity | 2.976% |
| Affine | 3.224% |
| Perspective and rotation | 2.807% |
| Dense | 2.481% |
| Nonfinite | 2.525% |

The [focused/component receipt](performance/chatgpt-matrix-multiply-20261105.json)
links all raw jobs, failures, test-call counts, source/executable hashes,
counters, checksums and the verified archive. These are component results,
with **no whole-page instruction credit**. The broad-check cadence remains
zero. Browser validation requires a completed bundle whose source receipt
proves the final change; the original SOCKS capture, scripts and references
remain unchanged. **The 5%-below-Brave target remains unmet**.


## November 5: matrix multiplication production comparison

The initial available bundles contain a matrix diagnostic string, but their
recorded source heads do not match the owned feature files. No browser samples
are launched against them. A later shared build completes with identical
before/after aggregate build-input hashes and exact owned-source blobs at its
recorded head. The harness acquires a nonblocking shared publication lease on
33-unit parallel executable
`25c6fc5a0763e211baa538fe8746649a58381e25b62ab603e5dc1ee45b5e081e`.
Available multiplication/accessor disassembly is retained; no sealed-C claim
is made. No browser bundle is copied and no additional build is requested.

All **12 fresh production captures pass bootstrap, complete content and exact
unchanged pixels**. The direct-field marker appears only in the candidate
diagnostic. Matched captures disable diagnostics and retain the original
accessor loop as their control.

| Unprofiled frozen-page variant | Observed launch-through-PNG instructions |
| --- | ---: |
| Accessor control 1 | 29,692,488,336 |
| Direct-field candidate 1 | 29,703,629,551 |
| Direct-field candidate 2 | 29,587,253,808 |
| Accessor control 2 | 29,421,808,702 |
| Control median | 29,557,148,519 |
| Candidate median | 29,645,441,679.5 |

The candidate median is **0.299% higher**. The observed ranges overlap, with a
conservative separation of **−281,820,849 instructions**. Therefore **no
whole-page saving is credited**, no broad checkpoint is triggered and the
cadence remains zero. Both candidates and controls remain retained; the
component reductions do not establish a whole-page improvement.

Control frame checkpoints are 420/360 versus 378/376 for candidates. One-minute
host load ranges from 19.80 to 71.23 on 18 CPUs. The four Brave reference
intervals span 16,395,030,859 to 17,237,823,506 observed instructions. Heavy
contention, varying frame work and only two samples per variant limit causal
attribution. Four total matched pairs fall short of seven-pair acceptance,
and **the requested 5% advantage over Brave remains unmet**.

The original SOCKS fixture, author scripts, content/pixel references, fresh
private profiles/caches, five-second unfocused settle, 1024×768 viewport,
scale 2 and exclusive-coalition creation-through-encoded-document-PNG scope
remain unchanged. OS filesystem/shader caches are retained; GPU and
outside-coalition services are excluded. The outer guard exits zero, adopts
47 process identities without error and peaks at 1,736,146,944 sampled RSS
bytes under 12 GiB. Both phase controllers exit zero; the comparison driver's
separate exit one records the unmet Brave gate. No live-site,
isolated-rendering or scrolling improvement is established.

The [completed production receipt](performance/chatgpt-matrix-multiply-production-20261105.json)
links all raw counters, audits, PNGs, source proofs, commands, actual exits and
four verified archives. It retains the unavailable source-proof checks and
the wider CSS provenance/opacity failures in both variants; **no overall CSS
suite pass is claimed**. The publication lease is released. This result earns
no page instruction credit or 5%-below-Brave acceptance.


## November 5: refreshed production-condition profile

A fresh standalone V `-profile` executable uses the current canonical source,
`-prod`, the explicit production runtime module overlay and C `-O1` with the
generated LTO flags. It retains the main-thread TLS profiling gate and
thirty-second diagnostic settle. Source sealing succeeds before compilation;
generated and preprocessed C are preserved. Later repository changes are
recorded separately and do not alter those sealed inputs. The build, signing
and memory guard exit zero, with 8,808,333,312 bytes peak sampled RSS under
12 GiB. The signed executable SHA-256 is
`a16878db7d45e6b32cc355728b462d461a1680e3ac1d3256b06ba82d51a50889`.

The fresh process passes JavaScriptCore bootstrap, the complete content/button
audit and every unchanged reference pixel. Browser and guard exit zero; the
guard adopts the browser identity and peaks at 1,819,869,184 sampled RSS bytes.
All input fingerprints remain unchanged throughout capture. One-minute host
load falls from 8.48 to 7.08 on 18 CPUs. There are **11,421 unique profile rows
and no negative self times**.

The profile records 481 preload/display-eligibility calls, 3,862 animation
retirement element inspections and 6,414 property computations. These remain
investigation leads. Recursive inclusive intervals overlap, self intervals
include native/JSC work and waits, and instrumentation and C optimization
settings change the workload. In particular, high counts for array/string
accessors do not establish that those calls survive production inlining.
The standalone executable also uses an adblock self-worker fallback rather
than the canonical minimal helper. No engine instruction saving is assigned
from this profile.

The [refreshed profile receipt](performance/chatgpt-v-profile-refresh-20261105.json)
links the raw rows, audits, PNGs, commands, actual exits, guarded source seal,
generated/preprocessed C and verified evidence archive. Native libraries and
sealed link objects are identified by hashes; no app bundle or source tree is
copied. The original disk-only SOCKS replay and author scripts are retained,
with no new download. Thirty seconds applies only to this instrumented
diagnostic; the unprofiled five-second protocol and references remain unchanged.
Instruction credit stays zero, the broad cadence stays zero and **the requested
5% advantage over Brave remains unmet**.

After archive verification, a separate guarded cleanup removes only this job's
redundant generated and preprocessed main C files. Their exact bytes remain
recoverable from the 58,110,030-byte lossless archive. The source-storage receipt
records each removed hash and requires restoration before recompiling or
rerunning the frozen-source validator. The signed diagnostic, canonical bundle,
raw measurements and original fixture remain in place.


## November 5: reuse of clean computed styles during retirement

Commit `2e547acea` adds a bounded 256-slot memo for complete clean root
`ComputedProperties` inspections. The live element and its last-applied layout
snapshot often share that owner. Reusing its completed result avoids repeating
the struct, property, layout-cache and projection checks. Address collisions
fall back to scanning. Recursive projections retain the original depth limit;
only a fully scanned root enters the memo. The memo lives inside one existing
temporary inspection scope and is discarded before returning, so later
mutations at the same addresses are rescanned.

`VOX_RETAIN_ANIMATION_SAMPLE_COMPUTED_SCAN=1` retains the full root scan;
the previous property-page memo remains enabled in both modes.
`VOX_ANIMATION_SAMPLE_COMPUTED_DIAGNOSTICS=1` reports an actual reuse once.
All **12 focused jobs pass**, covering **416 test-function executions**:
52 cases × four modes × both variants. The modes are poisoned preallocation,
ordinary GC, no GC and ASan/UBSan; preallocation-specific assertions run in the
preallocation/sanitizer builds. The new cases force memo coverage in either
environment and check collisions, mutable payloads between inspections,
root-only caching, projection depth/cycles and caller-arena lifetime. Existing
selected cases exercise the environment-selected paths and retained sample
pages, typed values, density projections, inherited and custom properties.
All compiles use the explicit production runtime overlay, 10 GiB compiler
limits and guards; runtimes use 3 GiB guards.

Tooling commit `f943f703a` measures 128 actual retirement inspections per
scene with live DOM styles and applied layout owners. A separate nonmemoizing
oracle verifies each scene before counting. Setup, the oracle and warmup are
excluded; scan allocation, temporary lifetime and result checks are included.
Four unprofiled control/candidate/candidate/control observations retain all
results, with execution diagnostics kept separately.

| Retirement component | Median observed instruction reduction |
| --- | ---: |
| Shared live/applied owners | 41.897% |
| Repeated targets | 82.646% |
| Live-only owners | −0.438% |
| First target holds a sample | 0.087% |
| Last applied owner holds a sample | 41.394% |

The live-only regression remains retained. Both modes use the extended scan
record, including its extra bounded 2 KiB memo, so this algorithm control on
one executable is not an older-binary memory comparison. The benchmark source
is renamed without content changes after compilation and before measurement
to keep it outside ordinary test discovery; that receipt and the original
generated assertion locations are retained.

The [focused/component receipt](performance/chatgpt-animation-computed-scan-20261105.json)
links all commands, actual exits, raw counters, checksums, generated test-call
lists, source hashes and the verified archive. It establishes no whole-page,
overall CSS-suite, live-site, scrolling or Brave result. No page instructions
are credited and the broad cadence stays zero. The browser comparison awaits
a completed bundle proving the final source. **The 5%-below-Brave target remains
unmet**.


## November 5: computed-style memo rejected and reverted

The first production diagnostic confirms a candidate reuse and exact
content/pixels. Its final control launch is stopped by the unchanged ownership
audit: an independent new Vox window for `https://vlang.io/` appears outside
the capture's resource coalition. That attempt remains rejected, with all four
observations retained and zero instruction credit. No missing helper is
silently excluded or added to the count.

A later standalone cohort uses fresh processes/profiles and the unchanged
ownership checks after that external launch. It pins 33-unit parallel executable
`01ba55f53219901430ef3478f3661a69e7837c85ec0588c8db8aadfa235401f4`.
Exact owned-source blobs at a recorded receipt head, stable aggregate build
inputs and available scan disassembly verify the code; there is no sealed-C
claim. All twelve captures in this complete cohort pass bootstrap, complete
content and exact unchanged pixels. Separate diagnostics confirm reuse only
in the candidate; matched captures disable diagnostics. The rejected first
attempt is not pooled into these observations.

| Unprofiled frozen-page variant | Observed launch-through-PNG instructions |
| --- | ---: |
| Full-root-scan control 1 | 29,104,997,099 |
| Clean-style memo candidate 1 | 29,874,670,960 |
| Clean-style memo candidate 2 | 30,532,235,947 |
| Full-root-scan control 2 | 29,111,159,071 |
| Control median | 29,108,078,085 |
| Candidate median | 30,203,453,453.5 |

The candidate median is **3.763% higher**, with both candidates exceeding both
controls. Conservative separation is **−1,427,238,848 instructions**. The
component gains do not justify retaining this page regression. No whole-page
credit or broad checkpoint follows; the cadence remains zero. Control frame
checkpoints are 479/482 versus 452/452 for candidates, and one-minute host load
ranges from 7.15 to 8.29 on 18 CPUs. The four Brave reference intervals span
18,669,631,228 to 19,658,003,181 observed instructions. Only two observations
per variant and four matched pairs limit attribution and fall short of
seven-pair acceptance. No 5%-below-Brave result is claimed.

Commit `cf8124f26` **reverts the memo and its internal benchmark**. Both engine
files are byte-identical to before the experiment; the prototype, its focused
tests and measurements remain in linear history and durable archives. All
eight rollback jobs pass, with 188 test-function executions across poisoned
preallocation, ordinary GC, no GC and ASan/UBSan. Preallocation-only ownership
assertions remain conditional in the other modes.

A fresh completed rollback bundle
`ccefa34b26745cef0c79af04d915b5f9bb0b5ee019488dba531d7488fcdcfb9d`
proves the restored source at its verified receipt head. A fresh Vox/Brave pair
passes bootstrap, full content and exact pixels. The removed memo's flag and
execution string are absent from the image. This validates restored rendering
only, with no new performance credit. Its guard exits zero and adopts seven
process identities without error.

The [complete experiment receipt](performance/chatgpt-animation-computed-scan-production-20261105.json)
links both cohorts, raw counters, audits, PNGs, commands, actual exits and six
verified archives. The [rollback checks](performance/chatgpt-animation-computed-scan-rollback-20261105.json)
and [rollback production validation](performance/chatgpt-animation-computed-scan-rollback-production-20261105.json)
preserve their separate evidence. A postprocessor initially read the retained
first-cohort paths; that metadata-only error is recorded and corrected before
the final statistics, without changing any capture or counter.

Every run keeps the original SOCKS fixture and author scripts, unchanged
references, fresh private profiles/caches, five-second unfocused settle,
1024×768 viewport, scale 2 and exclusive-coalition creation-through-encoded-PNG
scope. OS filesystem/shader caches are retained; GPU and outside-coalition
services are excluded. No app bundle is copied or extra build requested.
Publication leases are released. **The requested 5% advantage remains unmet**;
this experiment is not an optimized-site entry or a live-site, isolated-rendering
or scrolling improvement.


## November 5: current optimized C profile

Commit `230673dc5` fixes the diagnostic entry injector for current V's tab
indentation before `_vinit()`. Twelve Python tests pass, including preservation
of every other source byte across spaces, tabs and CRLF, and rejection of
missing or duplicate initialization boundaries. The initial attempt generates
C but stops at that boundary before native compilation or any browser launch;
its raw generated source, command, log and failed guard remain archived.

A later diagnostic regenerates current canonical source with `-prod` and the
explicit production runtime module overlay, seals its compiler inputs, and
compiles with C `-O3`, inlining threshold 1500 and Clang's instrumentation after
inlining. Its one generated C unit with ThinLTO differs from the canonical
33-unit layout, so it supplies diagnostic leads only. No app bundle or source
tree is copied. The main-thread gate starts after module initialization;
helpers compile separately without instrumentation.

Build, signing, browser and guards exit zero. The thirty-second frozen-page
capture passes JavaScriptCore bootstrap, complete content/button identity and
every unchanged reference pixel. All runtime input fingerprints stay stable.
There are **3,496 resolved function rows, no unresolved functions and zero
profiler faults**. Three open frames are explicitly closed and marked partial
at shutdown. Native waits and profiling overhead enter self time, and recursive
inclusive intervals overlap. The standalone adblock self-worker fallback also
differs from the canonical minimal helper.

The profile records 112,480 keyframe-value computations and 3,195,930 general
map writes. These identify temporary keyframe lookup construction for further
measurement; they establish no savings. The 26.12-second `sapp_run` self
interval includes idle waits and must not be treated as CPU work. Thirty seconds
applies only to this diagnostic; the unprofiled five-second protocol, original
SOCKS fixture, author scripts and references remain unchanged.

The [current optimized profile receipt](performance/chatgpt-current-c-profile-20261105.json)
links raw rows, source seals, generated/preprocessed C, commands, actual exits,
guards, the initial failed attempt and three verified archives. Its generated
source duplicates and eight completed test-source duplicates are removed only
after individual lossless-archive verification. The combined storage receipts
account for 711,784,647 removed raw bytes; all exact source bytes remain
recoverable. Executables, native inputs, audits, PNGs, canonical app/source and
the original fixture remain in place. No instruction credit or broad checkpoint
is assigned, and **the requested 5% advantage over Brave remains unmet**.


## November 5: ordered keyframe property unions

Commit `6cec4f7e3` replaces a temporary bool-map union with an ordered
property-ID vector during keyframe-value computation. Explicit keys come
first, followed by initial-value keys absent from the explicit map. The bool
payload does not affect presence. Specified/computed value resolution,
substitution, keyword handling and physical/logical alias overwrite order stay
on the existing path. There is no cross-frame cache or new invalidation rule.

The original function is byte-identical apart from its name and remains the
control via `VOX_RETAIN_KEYFRAME_ID_UNION_MAP=1`.
`VOX_KEYFRAME_ID_UNION_DIAGNOSTICS=1` reports an executed nonempty vector path
once. All **12 final focused jobs pass**, with **408 test-function executions**:
51 cases × four modes × both variants. These cover union order, false-valued
initial keys, explicit duplicates, shorthand IDs, live input-map changes,
independent vectors, temporary storage lifetime, substitutions, inheritance,
relative fonts and logical-alias collisions in horizontal/vertical writing
modes. Existing selected cases retain the animation sample ownership guards.
Modes include poisoned preallocation, ordinary GC, no GC and ASan/UBSan, with
preallocation-specific assertions conditional in the other modes. Every
compile uses the explicit production runtime overlay, 10 GiB compiler limit
and memory guard; runtimes use 3 GiB guards. The first fixture uses a nonexistent
enum name and fails compilation before executing any test; its log is retained.

The unchanged, pinned animation/style component tool from `ed8c5e961` checks
five computed properties on 64 targets during each of 128 updates against
ordinary-storage frames. Fixture/reference construction, layout, paint and
teardown are excluded; updates and result checks are counted. Four unprofiled
control/candidate/candidate/control observations have equal checksums, with
execution diagnostics kept separately.

| Animation/style component | Median observed instruction reduction |
| --- | ---: |
| Opacity and transform | 2.391% |
| Inherited color | −0.265% |
| Mixed layout and paint properties | 3.147% |
| Unchanged opacity | 1.573% |

The inherited-color regression remains retained. The
[focused/component receipt](performance/chatgpt-keyframe-union-20261105.json)
links all commands, actual exits, test-call counts, raw counters, source hashes,
checksums and the verified archive. This establishes no whole-page or overall
CSS-suite pass. Browser attribution still requires a completed bundle proving
the final source, an executed-path diagnostic and unprofiled comparison.
Page instruction credit and the broad cadence remain zero; **the requested
5% advantage remains unmet**.


## November 5: keyframe-union production comparison

The shared build first supersedes a compilation whose aggregate source inputs
change. A later completed 33-unit parallel bundle contains exact owned-source
blobs at its recorded head with stable aggregate build inputs. The harness pins
executable `a7182e18afe3dc48049af878dc9ab78951e2a1e26f07b5a19f5b17b17f812698`
with a nonblocking publication lease and retains available function disassembly;
no sealed-C claim is made for this production bundle.

All **12 fresh captures pass bootstrap, complete content and exact unchanged
pixels**. Separate diagnostics confirm the ordered-vector path executes only
in the candidate. Matched captures disable diagnostics and retain the original
map-union function as their control.

| Unprofiled frozen-page variant | Observed launch-through-PNG instructions |
| --- | ---: |
| Map-union control 1 | 30,148,694,411 |
| Ordered-vector candidate 1 | 29,961,008,966 |
| Ordered-vector candidate 2 | 30,512,891,249 |
| Map-union control 2 | 30,318,805,723 |
| Control median | 30,233,750,067 |
| Candidate median | 30,236,950,107.5 |

The candidate median is **0.0106% higher**, with overlapping ranges and
conservative separation of **−364,196,838 instructions**. Therefore **no
whole-page saving is credited**, no broad checkpoint is triggered and the
cadence remains zero. The first candidate's reduction and second candidate's
regression both remain retained. Component gains and the inherited-color
regression remain separate from this page result.

Control frame checkpoints are 427/425 versus 440/445 for candidates. One-minute
host load ranges from 14.97 to 22.62 on 18 CPUs. The four Brave reference
intervals span 16,476,347,924 to 19,503,680,438 observed instructions. Variation,
different completed frame work, only two observations per variant and four
total matched pairs limit attribution and fall short of seven-pair acceptance.
**The requested 5% advantage over Brave remains unmet**.

The original SOCKS fixture, author scripts and content/pixel references,
fresh private profiles/caches, five-second unfocused settle, 1024×768 viewport,
scale 2 and exclusive-coalition creation-through-encoded-document-PNG scope
remain unchanged. OS filesystem/shader caches are retained; GPU and
outside-coalition services are excluded. The outer guard exits zero, adopts
42 process identities without error and peaks at 1,739,046,912 sampled RSS bytes
under 12 GiB. Both phase controllers exit zero; the comparison driver's separate
exit one records the unmet Brave gate. No live-site, isolated-rendering or
scrolling improvement is established.

The [completed production receipt](performance/chatgpt-keyframe-union-production-20261105.json)
links raw counters, audits, PNGs, source proofs, commands, host conditions,
actual exits and four verified archives. No app bundle is copied or duplicate
build requested, and the publication lease is released. No optimized-site
entry or 5%-below-Brave acceptance is claimed.

### Native counter attribution remains pending

An optional selected-function counter probe is attempted only after the
unprofiled cohort finishes. Restoring the archived C sources first runs out
of disk space. The exact full/prefix reconstruction files are verified against
the durable archive before removal, reclaiming 306,501,949 bytes; the originals
remain recoverable.

A separate archive-backed verifier passes five tests for changed existing
inputs, missing unlisted inputs, archive/blob/length mismatches and valid
missing-source authentication. It checks the same explicitly archived source
hashes without materializing duplicates, retaining every live linker-input
and library-resolution check. The subsequent probe rejects a changed shared
`libLadybirdVSkiaText.dylib` before launching any browser. It accepts no changed
library and produces no native function instruction counts. The earlier
elapsed-time profile remains valid for its own pinned inputs; it cannot fill
this attribution gap.

The [rejected counter-probe receipt](performance/chatgpt-native-counter-probe-rejected-20261105.json)
preserves both actual failed exits, the verifier tests, cleanup hashes and
source. No instruction credit, broad checkpoint or 5%-below-Brave claim follows.

### Byte-unit opacity compositing (2026-11-05)

The native profile's effect-layer lead prompted an exact CPU compositor change
in `e33f08b32`. Long nonunit-opacity spans reuse the original normalized alpha
coverage while computing RGB in byte units. An analytical error bound below
2^-14 byte levels permits the result only outside a wider 2^-10 exclusion
around half levels. Ambiguous blocks retain the original float32/FMA and
double-precision quantization; repeated ambiguity stops probing. Short spans,
scalar tails, unusual opacity values and nondefault rounding retain the old
arithmetic. Mutable diagnostic state uses `VOX_NATIVE_STATE`.

Five focused executions pass: optimized candidate/control, scalar-only, and
ASan/UBSan candidate/control. Each checks 134,217,728 exhaustive pixels,
2,103,144 additional large-span/alias pixels, tails, all rounding modes and
33,280 ink-bound comparisons against the unchanged independent oracle. Both
native SVG integration builds pass another 304 total scope, float-opacity GPU
and image/mask GPU comparisons. The first integration link failure exposed
the fixture's missing `-fno-rtti`; `5d5639bc5` corrects that harness separately.
The original failed commands remain retained.

`80dab8d51` adds a component benchmark with an independent scalar oracle.
Two unprofiled samples per mode, ordered control/candidate/candidate/control,
cover 2,097,152 pixels per scene. Median observed instruction reductions are
12.256% for mixed pixels, 7.469% for mixed empty/opaque spans and 3.389% for
opaque spans. Short spans regress 0.021%. The halfway fallback, unit-opacity
and empty controls also remain in the receipt; environment lookup overhead
and system work can affect these counts, so their reductions receive no
compositing credit. Two separate diagnostics establish branch execution;
all output checksums and exact oracle comparisons agree. The first benchmark
compile's unused-function warning is retained with the corrected command.

The [focused/component receipt](performance/chatgpt-byte-opacity-20261105.json)
links authenticated source, commands, raw counts, logs and memory guards.
These are component results. Production page validation is pending, the broad
cadence remains zero, and the 5%-below-Brave target remains unmet. The original
SOCKS capture, author scripts and pixel references are unchanged.

### Opacity refinement and production eligibility (2026-11-05)

The final compositor (`d5f611436`) admits spans from 32 pixels, caches its
process-start control policy in atomic shared native state, and leaves half
opacity on the original path. A widened prototype regressed repeated halfway
ties by 14.266% at 32 pixels; that full failed experiment and its exact source
remain retained. The final halfway control is essentially neutral, varying
by at most 0.007% across the measured widths.

Two unprofiled samples per mode at each of 32, 64, 128, 256 and 2048 pixels
show 10.968–11.997% lower mixed-pixel medians, 5.508–6.655% lower mixed
empty/opaque medians, and 1.779–2.723% lower opaque medians. Every output
matches the independent oracle. Unit-opacity negative-control reductions
receive no credit: its existing per-row environment lookup scans the extra
control flag. Five final focused executions also pass 512 concurrent
first-use/span-boundary comparisons each, alongside all previous exhaustive
checks. Both native integration builds pass with the identical final header.
The [refined component receipt](performance/chatgpt-byte-opacity-refined-20261105.json)
retains every prototype result, source hash, test and raw sample.

Both production attempts finish four valid captures apiece, passing complete
content/bootstrap audits and unchanged pixel checks. Neither candidate emits
the byte-opacity execution marker, despite its recorded launch environment
enabling diagnostics. The first long-span attempt uses executable
`19d7298d57c459d32684ed6761a9d3d9327923c88fb78278960eaf5fb22c3902`;
the final 33-unit production bundle is
`df6e738381e56ff1829e20e7ccb0ff5a195cf88e459101d8bd1f49e97671528d`,
with exact owned-header bytes at its recorded `494ae2fd1` source head.
Each cohort pins its own executable/native inputs with a nonblocking shared
publication lease; no app copy or manual production build is used. The first
attempt additionally authenticates its initially uncommitted header through
an identical aggregate-input receipt after that header is committed.

The eligibility gate rejects both attempts. No matched page comparison or
broad checkpoint follows, and no component gain is attributed to ChatGPT.
The [production receipt](performance/chatgpt-byte-opacity-production-20261105.json)
and [verification receipt](performance/chatgpt-byte-opacity-verification-20261105.json)
retain both actual nonzero controller exits, successful finalizers, adopted
browser memory accounting and six authenticated archives. The verification
checks all eight render captures and confirms the absent candidate markers.
Whole-page instruction credit and the broad cadence remain zero. The
5%-below-Brave target remains unmet; the original frozen SOCKS capture,
author scripts, settle period and references are unchanged.

### Optimized selected-function instruction diagnostic (2026-11-05)

A fresh selected-function diagnostic uses ordinary `-prod` V source conditions,
the explicit production runtime overlay, C `-O3` with inlining threshold 1500,
and a single generated C unit with ThinLTO. It remains distinct from the shared
33-unit production bundle. One nonblocking publication lease pins native
libraries across code generation, sealing, compilation and capture. No
production build, browser app copy or source-tree copy is requested.

The initial attempt runs out of disk space during preprocessing, then also
encounters ENOSPC while reporting and archiving the failure. It launches no
browser. A streaming archival follow-up verifies each complete generated or
partial preprocessing file against a durable gzip before removing its
duplicate, reclaiming 344,772,016 bytes. All failed commands and the first
incomplete archive remain preserved in the
[rejected-attempt receipt](performance/chatgpt-selected-native-profile-r1-rejected-20261105.json).

The second attempt compiles and captures successfully under the 12 GiB guard,
peaking at 9,272,672,256 sampled RSS bytes over 302.12 seconds. Its signed
executable is
`71316e5e1c63380dcbe9428ac934786fdb14345ef7656135f4bfacb3b3aadba5`.
The thirty-second frozen-page capture passes JSC bootstrap, the complete
content/button audit and every unchanged reference pixel. All runtime input
hashes remain stable; browser and guard exits are zero. Selected counters
record 64,822,160,774 process instructions with zero faults and one explicit
partial root frame.

| Selected self scope | Calls | Instrumented process instructions |
| --- | ---: | ---: |
| Animation style callback | 3,443 | 9,836,119,633 |
| Keyframe value computation | 114,650 | 9,613,578,846 |
| Document layout update | 6,910 | 8,894,694,618 |
| Module delivery | 288 | 8,812,667,606 |
| Preload/display eligibility | 518 | 4,902,838,828 |
| Native effect-layer completion | 156 | 3,180,481,447 |
| Rounded-rectangle native bridge | 103 | 694,147,899 |
| Contoured-box native bridge | 36 | 531,364,762 |

These are investigation leads. Counters include other process threads and
instrumentation; self subtracts only selected children, recursive inclusive
totals overlap, and module initialization precedes the gate. The standalone
adblock self-worker differs from production's minimal helper. Native elapsed
time also includes waits. No unprofiled speedup or Brave acceptance follows.
The [selected-profile receipt](performance/chatgpt-selected-native-profile-20261105.json)
retains source seals, raw rows, commands, actual exits, audits and PNGs.
It also authenticates 399,053,950 bytes of generated C/preprocessing output
before deleting the duplicates. Profile credit and the broad cadence remain
zero; the 5%-below-Brave target remains unmet.

### Context-free keyframe values (2026-11-05)

`099584b70` avoids building font, viewport and query-container computation
context for keyframe values whose computation cannot use it. It reuses the
cascade's existing resolved-scalar allowlist. Numeric/percentage opacity still
runs the original clamping/conversion algorithm. Constant transforms admit
only numbers, angles, percentages and pixel lengths. Other lengths,
calculations, contextual colors and special property algorithms retain the
full path and its dependency tracking. Substitutions, CSS-wide keywords and
logical aliases resolve before this shortcut. There is no endpoint cache or
additional retained owner; temporary lookup and result ownership are unchanged.

All 12 focused compile/runtime jobs pass. The generated runners authenticate
61 selected test calls per execution in candidate/control across ordinary GC,
no-GC, poisoned preallocation and ASan/UBSan: 488 function executions total.
Native arena assertions remain conditional in the other modes. Five new cases
cover scalar/transform equivalence, contextual rejection, opacity clamping,
substitutions, CSS-wide keywords, logical aliases, initial-key presence, live
mutations, viewport dependencies and retained values after scratch retirement.

The unchanged animation/style component benchmark checks five output properties
for 64 targets over 128 updates against ordinary-storage reference frames.
Two unprofiled observations per variant, control/candidate/candidate/control,
and two separate path diagnostics produce matching outputs and checksums.

| Component median | Control instructions | Candidate instructions | Reduction |
| --- | ---: | ---: | ---: |
| Opacity/transform | 220,434,159 | 170,162,066 | 22.806% |
| Inherited color | 2,984,512,840 | 2,985,797,466.5 | -0.043% |
| Mixed layout/paint | 298,737,597 | 285,458,498.5 | 4.445% |
| Unchanged opacity | 118,256,807.5 | 100,817,353.5 | 14.747% |

One early component-driver invocation started before compilation finished and
failed its executable preflight. It launches no sample and remains retained;
the subsequent cohort waits for the successful compile. The
[focused/component receipt](performance/chatgpt-keyframe-scalar-20261105.json)
authenticates every command, guard, raw count, generated runner and source.
It verifies the archived generated C before removing 61,837,680 duplicate bytes.
These component results receive no whole-page credit. The production comparison
below completes validation; the broad cadence remains zero and the
5%-below-Brave target remains unmet.

### Context-free keyframes: production comparison (2026-11-05)

The latest completed 33-unit production bundle contains the exact final sources
at its recorded `099584b70` head. Executable SHA-256 is
`02254e17c54bcee6b71f8f4d2d0f813f156cad0eade69c344c41863b6e864aa4`.
A nonblocking shared publication lease pins that executable and its native
inputs throughout four diagnostic and eight unprofiled captures. Candidate-only
execution markers establish that ChatGPT uses the shortcut. Every capture
passes bootstrap, the complete content/button audit, kernel/browser exits and
the unchanged pixel reference. The original single SOCKS capture and author
scripts are retained.

The matched order is control/candidate/candidate/control, each paired with a
fresh Brave reference. Scope remains exclusive-coalition creation through
encoded document PNG, including startup/window setup, with fresh private
profiles/caches, 1024×768 viewport, scale 2 and an unfocused five-second settle.
OS filesystem/shader caches are retained; GPU and outside-coalition services
are excluded.

| Unprofiled observed instructions | Control | Candidate |
| --- | ---: | ---: |
| First observation | 30,356,841,053 | 30,749,907,172 |
| Second observation | 30,091,508,057 | 29,842,790,436 |
| Median | 30,224,174,555 | 30,296,348,804 |

The candidate median is **0.239% higher**, with overlapping ranges. The
conservative separation is negative, -658,399,115 instructions, so no page
reduction is credited and no broad checkpoint is triggered. Controls complete
477 frame checkpoints each; candidates complete 476 and 489. One-minute host
load declines from 6.38 to 4.14 on 18 CPUs. These counts are retained without
normalizing the instruction endpoint by frame count or dropping the outlier.

The highest Vox observation divided by the lowest Brave lower bound is 1.7291,
far above the requested 0.95. Four pairs also remain below the seven-pair
acceptance minimum. The 5%-below-Brave target remains unmet.

The outer guard and controller exit zero over 110.69 seconds, peaking at
1,727,545,344 sampled RSS bytes with 44 adopted process identities and no
adoption error. Finalization and independent verification also exit zero.
The [production receipt](performance/chatgpt-keyframe-scalar-production-20261105.json)
links every raw observation, command, PNG, audit, source proof and guard.
The [verification receipt](performance/chatgpt-keyframe-scalar-production-verification-20261105.json)
authenticates all four archives, 488 focused calls, 12 valid captures, source
hashes, branch selection, exact median/separation arithmetic and the failing
integer Brave gate. Whole-page credit and broad cadence remain zero. No live
site, isolated rendering-time or scrolling improvement is claimed.

### Production JSC entry and native callback diagnostics (2026-11-05)

`88d37101d`, `53c55ddf7` and `9cd883093` add a separately injected,
opt-in diagnostic library. It records main-thread C API and Objective-C
entry scopes with current-process retired instructions. Public registration
APIs also wrap native callable callbacks, preserving receivers, arguments,
private data and exception identity. Selected labels come from native
constructor arguments; the probe never reads JavaScript `.name` getters or
author source text. Immutable wrapper slots hold original callbacks and labels,
without an object-address cache, extra JS root or private V-record ABI access.
Private Objective-C method encodings are checked before installing wrappers.
Caller addresses resolve through their actual `dladdr` image and Mach-O text
range; callback rows explicitly identify a function entry rather than a return
site. Background entries forward unchanged and do not enter the scope stack.

The final focused selection passes seven guarded jobs: both warning-clean
compiles, both signatures, baseline, inactive injection and active injection.
It verifies recursion, original exceptions, private data, UTF-16 metadata,
Unicode registration labels, a throwing `.name` getter, original observable
output, address ranges and complete scope retirement. Earlier rejected runs
are retained: syntax errors can be deferred until evaluation; injecting the
guard also injected Python; an Objective-C `out` qualifier needed ABI handling;
and JSC may supply a non-null argument pointer with zero arguments. None of
these failed checks supplies performance evidence.

Two independent production cohorts each capture the frozen page at five and
thirty seconds, using fresh canonical processes, the original SOCKS replay and
author scripts, private profiles/caches, 1024×768 viewport and scale 2. Both
cohorts acquire nonblocking shared publication leases and pin bundle, libraries,
probe and fixture identities throughout. All four captures exit normally and
pass bootstrap, full content/button identity and exact unchanged pixels.
No manual production build or app copy is used.

Entry-only probe: executable SHA-256
`8d0d0946f3a2939554782046edb7e73008ed47fa1ddb7b7e5f166322fd7c3a6a`,
33 C units.

| Settle | Process diagnostic instructions | Script factories | Native callable callbacks |
| --- | ---: | ---: | ---: |
| 5 s | 29,832,556,690 | 290 | unobserved |
| 30 s | 40,049,473,702 | 290 | unobserved |

Native-callback probe: executable SHA-256
`c9d2093c14326096351d04f7b00931de87f33b5adbaa6008ba294ed0ae0e75ec`,
33 C units.

| Settle | Process diagnostic instructions | Script factories | Native callable callbacks |
| --- | ---: | ---: | ---: |
| 5 s | 39,681,181,054 | 289 | 232374 |
| 30 s | 49,721,766,676 | 289 | 232433 |

Script factories use about 9 million observed instructions per capture;
compilation can be deferred into evaluation, so this does not establish total
parse/compile cost. Module delivery enters large synchronous JSC work scopes.
With callback observation enabled, the five-second capture records 232,374
native callable invocations. Their self scopes total 11.33 billion instructions,
including observer cost; generic string/value host trampolines dominate these
rows. Named selector wrappers contribute a small part. These are leads for
investigation, not isolated VM or native engine costs.

The callback probe substantially increases process work at this call volume.
The cohorts use different pinned builds and instrumentation and must not be
compared as a speedup. Current-process counts include concurrent threads;
self subtracts only observed nested scopes and leaves unobserved native
property callbacks in their parent. Inclusive totals overlap. Constructor-to-
atexit process counts differ from the exclusive-coalition capture endpoint;
neither profile supplies unprofiled optimization or Brave acceptance credit.
The entry and callback guards exit zero, adopt both browser PIDs, and peak at
1,672,642,560 and 1,678,229,504 sampled RSS bytes respectively under 3 GiB.

The [entry receipt](performance/chatgpt-jsc-entry-profile-20261105.json),
[callback receipt](performance/chatgpt-jsc-native-profile-20261105.json) and
[verification receipt](performance/chatgpt-jsc-probe-verification-20261105.json)
authenticate raw rows, all development attempts, source revisions, commands,
guards, original PNGs and audits in content-addressed ZIP archives. Whole-page
credit and the broad cadence remain zero. The 5%-below-Brave target remains
unmet; no live-site, rendering-time or scrolling improvement is claimed.

### Bounded stack storage for JSC string conversion (2026-11-05)

`a91326b15` avoids a temporary heap array when JavaScriptCore reports that a
string's maximum UTF-8 C-string capacity fits in 256 bytes. JSC writes into a
fixed stack buffer; the exact result is copied into the caller's allocation
owner before returning. Longer strings retain the old heap-array conversion.
The returned string has no stack dependency or extra retained capacity.
ToString ordering, original conversion failures, embedded NULs and JSC's
Unicode handling are unchanged. There is no retained cache or JS root.

All 12 final focused compile/runtime jobs pass. Generated runners authenticate
30 selected test calls in candidate/control under ordinary GC, no-GC, poisoned
preallocation and ASan/UBSan: 240 function executions. Three new cases compare
every UTF-16 unit, empty and large values, NULs, surrogates and the 85/86-unit
capacity boundary against an independent copy of the old path. They also verify
results after stack reuse and context release and the caller-arena allocation.
Existing native ABI, raw-value, coercion/reentry, temporary input/reply and
exception ownership tests pass in the same selection. Generated C confirms
`u8 buffer[256]` on the stack and a cloned result before `JSStringRelease`.

An earlier broader selection failed `runtime_json_test.v:63`: script depth is
2 where the test expects 1. The same executable with the original heap control
fails identically. Both failures are retained; this unrelated test was omitted
from the final focused selection without changing its assertion.

The unprofiled component uses one executable with production source conditions,
C O3 and poisoned preallocation. Setup/teardown are excluded; each measured
conversion compares every output byte and contributes to an invariant checksum.
Two observations per variant run control/candidate/candidate/control, followed
by separate path diagnostics. Small scenes use 20,000 conversions and the long
fallback uses 2,000. This single-C-unit component differs from the parallel
production browser and receives no page credit.

| Component median | Control instructions | Candidate instructions | Reduction |
| --- | ---: | ---: | ---: |
| empty | 19,961,230.5 | 16,360,325.0 | 18.0395% |
| short-ascii | 39,726,360.5 | 36,056,200.5 | 9.2386% |
| query-envelope | 56,312,982.0 | 51,015,553.5 | 9.4071% |
| nul-unicode | 40,353,785.0 | 36,602,731.5 | 9.2954% |
| inline-boundary | 60,253,442.5 | 54,650,077.5 | 9.2997% |
| heap-boundary | 60,843,411.0 | 60,804,674.5 | 0.0637% |
| long-fallback | 170,637,753.0 | 170,642,038.0 | -0.0025% |

The heap-boundary ranges overlap; the long fallback has a 0.0025% higher median.
Neither is represented as an improvement. The
[focused/component receipt](performance/chatgpt-jsc-string-buffer-20261105.json)
links all raw counts, failed selections, commands, guards, source and generated
runners. Its content-addressed archive is fully verified before removing
294,114,785 bytes of redundant generated C from Build. Whole-page credit and
the broad cadence remain zero pending the production comparison below. The
5%-below-Brave target remains unmet.

### JSC stack conversion: production path and rejected comparison (2026-11-05)

The completed 33-unit production executable has SHA-256
`55161b147ee98fa38d061a01f8a95bdb7ec999e02211f41f129783c89208b14a`.
A nonblocking shared publication lease keeps its executable and native inputs
stable through the separate path diagnostic and attempted four-pair comparison.
The source receipt matches the exact final owned blobs at `a91326b15`.
ThinLTO inlines the conversion helper, so its enclosing function disassembly is
joined to Mach-O import stub addresses for both JSC string conversion APIs.
The two rejected source preflights are retained: the first required an absent
inlined symbol; the second expected imported function names in an objdump view
that printed numeric stub addresses. Neither attempt launches a browser.

All four diagnostic captures pass bootstrap, complete content/button identity,
unchanged pixels and normal exits. The stack-copy marker appears only in the
candidate Vox process. This establishes that the final production code executes
on the original frozen page. The subsequent unprofiled cohort is incomplete:

| Attempted pair | Variant | Observed Vox instructions | Observed Brave interval |
| --- | --- | ---: | ---: |
| 1 | Control | 30,009,849,443 | 19,245,343,734–19,264,343,483 |
| 2 | Candidate | 29,968,283,759 | 19,137,299,578–19,199,059,460 |
| 3 | Candidate | 30,502,945,091 | Rejected ownership audit |
| 4 | Control | Not launched | Not launched |

The third Brave capture rejects with `A private browser helper is outside its
resource coalition`. Its raw ownership receipt identifies renderer PID 3735
with another private profile and parent 3716; it exits before identity
rechecking. That suggests concurrent benchmark churn, but its final identity
cannot be established. The original ownership gate remains unchanged and the
sample is neither replaced nor excluded to obtain a result. Three Vox and two
Brave observations before rejection pass all render/content/exit checks, in
addition to the four path diagnostics: nine valid captures over ten attempts.
The partial Vox samples also overlap. No complete-cohort median, conservative
saving, Brave ratio or acceptance result is assigned.

Scope remains exclusive-coalition creation through encoded document PNG,
including startup and window/target setup, original SOCKS replay and author
scripts, fresh private profiles/caches, 1024×768 viewport, scale 2, an unfocused
five-second settle, retained OS filesystem/shader caches, and excluded GPU and
outside-coalition services. All inputs remain pinned; the controller/guard exit
1 for the ownership rejection after 99.50 seconds, peaking at 1,707,638,784
sampled RSS bytes with 39 adopted identities and no adoption error. The
publication lease is released. No manual production build or app copy is used.

The [production receipt](performance/chatgpt-jsc-string-buffer-production-20261105.json)
and [verification receipt](performance/chatgpt-jsc-string-buffer-production-verification-20261105.json)
authenticate four archives, every raw attempt, source proof, command, actual
exit, counter, original PNG and content audit. Finalization and independent
verification exit zero; production comparison status remains rejected.
Whole-page credit and the broad cadence stay at zero, so no broad checkpoint
is due. The 5%-below-Brave goal remains unmet. The component gain is not a
live-site, isolated rendering or scrolling claim.

### Current production stack sampling (2026-11-05)

A fresh canonical 33-unit executable, SHA-256
`1a354e7f5f3e54dbf9e84e6f3d2943ed5ca5fd3a7e712aaa4b0b49374ec7ac61`,
is sampled through macOS `/usr/bin/sample` under a nonblocking shared publication
lease. The first requested five-second sample starts immediately after launch;
the second starts ten seconds after launch. Both request 1 ms sampling cadence.
These are sampling diagnostics, not instruction or timing acceptance. They
include idle and worker threads, recursive stack counts and unsymbolized JIT
frames; no sampled percentage is assigned to engine instruction cost.

The early sample still shows substantial nested grid/flex layout work. The
settled sample mostly waits in the main event loop, with animation keyframe
substitution, calculation parsing and compositor style refresh among the active
stacks. This supports investigating calculation parsing without assuming that
the older profile's preload visibility cost remains representative after the
SVG device-layout changes. No visibility policy is changed by this diagnostic.

The original SOCKS fixture, author scripts, private profiles/caches, 1024×768
viewport, scale 2 and unfocused window are retained. The separate diagnostic
capture uses a thirty-second settle and passes bootstrap, complete content and
button identity, exact unchanged pixels, normal exit and all input hash checks.
Both sampler commands exit zero. The outer controller/guard exit zero over
32.04 seconds, adopt the actual browser PID and peak at 1,759,608,832 sampled RSS
bytes under 3 GiB. Host one-minute load is about 7.3 on 18 CPUs. Sampling changes
scheduling, so no speedup, Brave acceptance or live-site claim follows.

The [receipt](performance/chatgpt-production-native-sample-20261105.json)
authenticates raw stack reports, commands, browser/guard exits, executable and
library identities, original audit and PNG in a verified content-addressed
archive. No app copy or manual production build is used. Whole-page credit and
the broad cadence remain zero; the 5%-below-Brave target remains unmet.

### Direct folding of calculation terms (2026-11-05)

`3eac0d2ac` folds the validated CSS calculation term sequence directly into
products and sum children. It removes the temporary operands, operators,
sum-operands and sum-operators arrays. A single operand returns its existing
node. Products retain one invert node per divided operand; subtraction retains
one negate node around the entire following product. The parser still consumes
and validates the complete alternating sequence before folding, and the exact
unsimplified tree is unchanged. This adds no retained cache or owner.

All 12 focused compile/runtime jobs pass. Generated runners authenticate 68
selected test calls per candidate/control execution under ordinary GC, no-GC,
poisoned preallocation and ASan/UBSan: 544 function executions. Four new tests
cover all 1,365 operator sequences for one through six operands against the
original fold, exact unsimplified trees and serialization, signed zero/nonfinite
leaf bits, nested operands, unchanged input, invalid grammar, nonassociative
numeric results and output survival after the input workspace is poisoned.
Existing calculation resolution, NumericType, Typed OM, syntax contexts,
keyframe substitution, scalar values and arena ownership cases also pass.

Two separate component workloads retain every observation. The first retires
and poisons a workspace for each calculation. Its original result calls it
unprofiled because it has no function profiler, but poisoning is diagnostic
instrumentation and its 0.4–2.7% point reductions receive no unprofiled credit.
That scope is retained explicitly and is not pooled with the next workload.

The second workload disables poisoning and parses 100 calculations per
workspace, retaining all 100 retirements per 10,000-calculation scene inside the
counter interval. Immutable component input is prepared before measurement;
parsing, exact unsimplified AST comparisons and serialized-output checks are
included. Each variant has two observations in control/candidate/candidate/
control order, followed by separate path diagnostics. C O3, production source
conditions and the explicit runtime overlay are used in a single-C-unit
component executable, which differs from the parallel production browser.

| Batched component median | Control instructions | Candidate instructions | Reduction |
| --- | ---: | ---: | ---: |
| singleton | 23,555,525.0 | 17,025,499.5 | 27.7218% |
| nested-length | 117,911,683.0 | 96,374,763.0 | 18.2653% |
| mixed-precedence | 174,443,846.5 | 143,892,579.5 | 17.5135% |
| division-chain | 73,605,921.5 | 62,683,048.5 | 14.8397% |
| long-sum | 260,570,413.0 | 218,908,276.0 | 15.9888% |
| function | 83,070,520.0 | 63,323,048.5 | 23.7719% |
| invalid-tail | 15,620,385.0 | 15,640,050.5 | -0.1259% |

Invalid-tail rejection never reaches the changed fold. Its observed median is
0.1259% higher and is retained without attributing that difference to a branch
that cannot execute. Valid calculations show 14.8–27.7% lower component medians.
The [focused/component receipt](performance/chatgpt-calc-fold-20261105.json)
authenticates both complete workloads, commands, every guard, generated runner,
source and raw count. Its verified content-addressed archive preserves
385,535,771 generated C bytes before deleting redundant Build outputs.
Whole-page credit and the broad cadence remain zero pending the production
comparison. The 5%-below-Brave goal remains unmet.

### Calculation term folding: complete production comparison (2026-11-05)

The completed canonical 33-unit executable has SHA-256
`29fbee8c8ef36b55aad8f9f95037b2ab6cc8ed0fbe57440269ea3f1d8ee24d91`.
Its stable build-input receipt matches the final owned sources at `3eac0d2ac`;
raw available parser/fold disassembly is retained. A separate source check
confirms that the control fold body is byte-for-byte identical to its original
body before extraction. No manual production build or app copy is used.

A nonblocking shared publication lease pins the bundle through four diagnostic
and eight unprofiled captures. All twelve pass bootstrap, complete content and
button identity, unchanged pixels, normal browser/kernel exits and input-hash
checks. The separate fold marker appears only in the candidate diagnostic,
confirming that the changed parser executes on the captured page.

The matched order is control/candidate/candidate/control, each paired with a
fresh Brave reference. Scope is exclusive-coalition creation through encoded
document PNG, including startup/window and target setup. Original SOCKS replay,
author scripts and references, fresh private profiles/caches, 1024×768 viewport,
scale 2 and an unfocused five-second settle remain unchanged. OS filesystem and
shader caches are retained; GPU execution and outside-coalition services are
excluded. These remain observed CPU counts for the full startup/capture workflow.

| Unprofiled observed Vox instructions | Control | Candidate |
| --- | ---: | ---: |
| First observation | 30,582,191,856 | 30,544,345,135 |
| Second observation | 30,541,903,415 | 30,356,128,928 |
| Median | 30,562,047,635.5 | 30,450,237,031.5 |

The observed candidate median is **0.3658% lower**, but the ranges overlap:
30,544,345,135 candidate instructions exceed the lower control by 2,441,720.
Conservative separation is therefore **-2,441,720**, so no whole-page gain is
credited and no 5,000,000-instruction broad checkpoint is triggered. Controls
complete 454 and 455 frame checkpoints; candidates complete 453 and 460.
The counts are not normalized by frame count. One-minute host load spans about
13.4–26.6 on 18 CPUs, further limiting attribution of a small point difference.
No attempt is dropped or repeated to improve the result.

The mixed diagnostic cohort's highest Vox upper bound divided by its lowest
Brave lower bound is 1.8693, far above 0.95. Every candidate also exceeds its
Brave reference. Four pairs remain below seven-pair acceptance. The requested
5%-below-Brave target remains unmet.

The controller and outer guard exit zero over 119.99 seconds, peak at
1,734,328,320 sampled RSS bytes, and adopt 44 process identities without an
adoption error. The publication lease is released. Finalization and independent
verification also exit zero. The
[production receipt](performance/chatgpt-calc-fold-production-20261105.json)
and [verification receipt](performance/chatgpt-calc-fold-production-verification-20261105.json)
authenticate all four archives, 544 focused test calls, both component workloads,
12 valid captures, raw counters, commands, source/control proof, original PNGs,
audits, actual exits and exact comparison arithmetic. Whole-page credit and the
broad cadence remain zero. No live-site, isolated rendering-time or scrolling
improvement is claimed.

### Owned export of closed calculated values (2026-11-05)

`3d2562f6f` avoids reparsing a calculated property after its temporary grammar
workspace has already produced a complete numeric tree. The exporter rebuilds
each numeric/sum/product/negate/invert/math-function payload and child vector,
clones unit/function/strategy strings and serialization, clones the accepted
range map, and copies inline NumericType and calculation-context fields.
Relative units and percentages keep their original trees and are resolved later
with the ordinary context. No new retained cache or allocation owner is added.

An allocation-free scan accepts one-root trees up to 64 levels and 4,096 nodes.
Empty/malformed, saturated, anchor, tree-counting and random graphs keep the
original reparse path. Unsupported parent values, including transformations,
retain their complete path even when a numeric child would be exportable.
Parent graph validation finishes before publishing any caller-owned payload.

All 12 final focused compile/runtime jobs pass. Generated runners authenticate
80 test calls per candidate/control execution under ordinary GC, no-GC,
poisoned preallocation and ASan/UBSan: 640 test-function executions. Five new
cases cover every supported payload and numeric unit kind, signed zero and
nonfinite bits, copied context maps, source mutation and arena retirement,
normal/resolved serialization, lists and ratios, unsupported leaves, exact
inspection limits and malformed trees. Existing parser, calculation, Typed OM,
keyframe substitution and value-workspace ownership tests pass in the same
selection. Generated C confirms a stack-local inspection budget. Native arena
assertions remain conditional outside preallocation.

Two development rejections are preserved separately. The first compile used a
mutable primitive budget, which V rejects; it was replaced with a stack record.
The next test incorrectly expected the `rotate` transformation wrapper to be
eligible. Its existing fallback is retained and the expectation corrected.
Neither rejected selection supplies performance credit.

The unprofiled component measures complete property parsing from text, including
its real tokenizer and grammar workspaces, equality, normal/resolved serialization
and exact calculation-tree/type/context comparisons where present. The parsed
value cache is disabled. One hundred published values share each outer workspace;
all internal and outer retirements remain in the instruction interval. Poisoning
and profiling are disabled. Two observations per variant use control/candidate/
candidate/control order, followed by separate execution diagnostics. This C O3
single-unit component uses production source conditions and the explicit runtime
overlay, and differs from the parallel production browser.

| Component median | Reparse control instructions | Candidate instructions | Reduction |
| --- | ---: | ---: | ---: |
| unchanged-scalar | 95,471,300.0 | 94,663,649.5 | 0.8460% |
| calculated-number | 339,580,608.0 | 230,521,386.5 | 32.1159% |
| substituted-length-shape | 571,552,625.5 | 366,380,163.5 | 35.8974% |
| mixed-units-function | 588,608,347.0 | 377,865,880.5 | 35.8035% |
| calculated-ratio | 769,220,419.0 | 505,768,762.0 | 34.2492% |
| dependent-fallback | 401,458,071.5 | 403,280,480.0 | -0.4539% |
| wrapper-fallback | 359,881,159.0 | 359,664,053.5 | 0.0603% |
| invalid | 153,425,246.5 | 153,093,034.0 | 0.2165% |

Supported calculated values use 32.1–35.9% fewer observed component instructions.
The dependent-leaf fallback regresses 0.4540% and is retained. Unchanged scalar,
wrapper and invalid-input ranges overlap, so those point differences receive
no savings credit. Complete browser attribution still requires a source-verified
published bundle and an unprofiled matched page cohort.

The [focused/component receipt](performance/chatgpt-calculated-export-20261105.json)
authenticates all attempts, source revisions, commands, guards, generated runners
and raw counts in verified content-addressed archives. It preserves 242,570,562
generated C bytes before removing redundant Build outputs. Whole-page credit and
the broad cadence remain zero; the 5%-below-Brave goal remains unmet.


### Closed calculated-value export: production comparison (2026-11-05)

The published parallel production bundle contains `3d2562f6f` at recorded source
head `ec04bb475bb717ca490de0c4d41219b73480b506`. Its executable SHA-256 is
`988088f68706ab0abf9b602f06ee2b433bb31b902f5afd362334b9e041a0fa57`, with 33
C compilation units. A nonblocking shared publication lease pins this executable,
its native libraries, tools, fixture and unchanged pixel references throughout.
No additional production build or page download is requested.

Four separate diagnostic captures verify the candidate-only closed-tree export
marker; the reparse control does not emit it. Eight subsequent unprofiled
captures make four alternating Vox/Brave pairs with the control/candidate order
control/candidate/candidate/control. All 12 captures pass script bootstrap, full
content and button identity, unchanged per-engine exact pixel references and
normal browser/kernel exit checks. Cross-browser pixel equality is not claimed.

The original SOCKS archive and author scripts remain unchanged. This is the
fresh-launch exclusive-coalition interval through completed document PNG capture,
including startup, native window/target setup, the unfocused five-second settle
and encoded PNG delivery, with the existing per-engine audit/teardown endpoints.
The viewport is 1024 by 768 CSS pixels at backing scale two; each process uses a
fresh private profile and cache. OS filesystem/shader caches remain retained;
GPU execution and services outside the owned coalition remain excluded. This is
a frozen-page diagnostic, not a live-site or isolated rendering-time result.

| Unprofiled Vox observation | Reparse control instructions | Export candidate instructions |
| --- | ---: | ---: |
| First | 30,565,709,827 | 30,414,734,040 |
| Second | 29,572,954,030 | 30,539,363,129 |
| Median | 30,069,331,928.5 | 30,477,048,584.5 |

The candidate median is **1.3559% higher**. Observed ranges overlap substantially:
the highest candidate exceeds the lowest control by 966,409,099 instructions.
Conservative separation is therefore **-966,409,099**; whole-page credit remains
zero and no 5,000,000-instruction broad checkpoint is due. The component gains
and dependent-fallback regression above remain valid component observations.
No attempt is excluded or repeated to improve the result.

Controls complete 456 and 473 frame checkpoints; candidates complete 465 and
463. Counts are not normalized by frame count. One-minute host load falls from
about 28.1 to 13.4 on 18 CPUs during the matched cohort, limiting attribution of
the point difference. The highest Vox upper bound divided by the lowest Brave
lower bound is 1.7871, far above the requested 0.95. Four pairs also remain below
the seven-pair acceptance requirement. The **5%-below-Brave target remains unmet**.

The controller and memory guard exit zero over 115.37 seconds, peak at
1,702,363,136 sampled RSS bytes and adopt 42 process identities without an
adoption error. The publication lease is released. Finalization and independent
verification exit zero. The
[production receipt](performance/chatgpt-calculated-export-production-20261105.json)
and [verification receipt](performance/chatgpt-calculated-export-production-verification-20261105.json)
authenticate five archives, 640 focused test calls, both rejected development
attempts, all component scenes, 12 valid captures, source/control proof, original
PNGs, audits, raw counters and exact comparison arithmetic. Whole-page credit
and the broad cadence remain zero. No live-site or scrolling improvement is
claimed.


### Owned export of numeric transform arguments (2026-11-05)

`013c9d6b9` extends completed property-workspace export to
`TransformationStyleValue`, including transform lists and the individual rotate,
scale and translate properties. A bounded allocation-free scan accepts one to
sixteen scalar or closed calculated arguments. Publication rebuilds the concrete
transform payload and its argument vector in caller storage. Calculated children
use the existing bounded deep exporter; relative lengths and percentages retain
their original specified trees until ordinary absolutization or matrix resolution.
There is no additional retained cache or owner.

Dependent calculations, unsupported leaves such as `perspective(none)`, empty or
oversized vectors and unresolved inputs retain reparsing. The independent
`VOX_RETAIN_TRANSFORM_VALUE_REPARSE` control disables transform export;
`VOX_RETAIN_CALCULATED_VALUE_REPARSE` independently disables calculated children.
A separate diagnostic marker reports actual transform export once.

All 20 final compile/runtime jobs pass: 87 test functions execute in four modes
(ordinary GC, no GC, poisoned preallocation and ASan/UBSan) with four combinations
(candidate, transform control, calculation control and both controls), for
**1,392 authenticated test calls**. Five new tests cover all 21 transform functions,
individual transform properties, normal/resolved serialization, matrices with
multiple reference-box sizes, relative-unit and density computation, argument
mutation and arena retirement, recursively owned calculations and copied range
maps, rejection/fallback behavior and allocation-free inspection. Existing
calculation, parser, Typed OM, substitution and ownership regressions pass in the
same selection. Generated C authenticates each selected runner call.

The unprofiled single-unit C O3 component measures complete property parsing from
text, including internal token and grammar workspaces, equality, normal/resolved
serialization and all outer batch retirements. Setup and reference parsing are
excluded. The parsed-value cache, poisoning and profiling are disabled. Each
scene parses 10,000 values in batches of 100; checksums match across all trials.
Control/candidate/candidate/control observations precede separate execution
diagnostics. This component differs from the 33-unit production browser.

| Component median | Reparse control instructions | Export candidate instructions | Reduction |
| --- | ---: | ---: | ---: |
| unchanged-scalar | 95,644,921.0 | 95,623,800.5 | 0.0221% |
| scalar-transform-list | 431,664,843.0 | 331,063,092.5 | 23.3055% |
| calculated-transform-list | 798,808,365.5 | 543,900,156.0 | 31.9111% |
| matrix3d | 891,635,030.5 | 672,742,853.5 | 24.5495% |
| individual-translate | 468,576,739.5 | 331,832,479.0 | 29.1829% |
| individual-rotate | 361,932,709.0 | 242,272,491.5 | 33.0615% |
| dependent-fallback | 466,687,311.5 | 468,687,651.5 | -0.4286% |
| keyword-fallback | 219,428,477.0 | 219,597,562.0 | -0.0771% |
| invalid | 179,556,577.5 | 179,491,616.5 | 0.0362% |

Supported transforms use 23.3–33.1% fewer observed component instructions.
The dependent fallback regresses 0.4286%; the keyword fallback point estimate is
0.0771% higher with overlapping ranges. Unchanged scalar ranges overlap; invalid
input has a small 0.0362% point difference. Those ineligible cases supply no
transform-path credit. Every observation and regression is retained.

The first test compile rejected an immutable struct alias; the fixture was fixed
before execution. Sanitizer linking and the first component staging/link attempts
failed under disk exhaustion; a later component link reported LLVM's bad file
descriptor error. No failed build supplied runtime samples. The unchanged final
sources pass all modes, and the final production-condition component compiles
with the exact Clang command recorded. Generated C, completed test binaries and
private benchmark profiles were archived and verified before duplicate removal.
Later cleanup removed generated shader caches only from completed private Brave
benchmark profiles after reauthenticating their retained PNGs/logs against committed
archives; no default/user profile, counter, audit, fixture or reference was removed.

The [focused/component receipt](performance/chatgpt-transform-export-20261105.json)
authenticates source revisions, the rejected attempts, all final jobs, generated
runners, component commands, counts, guards, host load and cleanup receipts.
The latest completed browser contains the transform diagnostic flag but predates
its committed source proof; the newer shared build failed. A source-verified
production comparison remains pending. Whole-page credit and broad cadence remain
zero. The **5%-below-Brave target remains unmet**.


### Numeric transform export: production comparison (2026-11-05)

The subsequent completed parallel bundle includes `013c9d6b9` at recorded source
head `6ccf1b4998d0d6863e98b500d269e870f4e4ddcf`. Its executable SHA-256 is
`2ef9f79d170a63c3a26e413cd8bd387760928564e671be48e61ceef2724ad1c7`, with 33
C units. Exact owned-source Git blobs, stable aggregate build-input hashes and
available parser/export disassembly authenticate the candidate and independent
transform-only reparse control. A nonblocking shared publication lease pins the
canonical executable and native libraries throughout all captures. The previous
shared build failure remains retained; no manual or duplicate build is requested.

Four separate diagnostic captures verify actual transform export only in the
candidate. Eight subsequent unprofiled captures form four alternating Vox/Brave
pairs with Vox control/candidate/candidate/control order. All 12 captures pass
script bootstrap, full content/button identity, unchanged per-engine exact pixel
references and normal browser/kernel exits. Cross-browser pixel equality is not
claimed. The original SOCKS fixture and author scripts remain unchanged.

The workload retains the fresh-launch exclusive-coalition interval through
completed encoded document PNG capture, including startup and native target/window
setup, with the existing audit/delivery/teardown endpoints. Each process uses a
fresh private profile/cache, 1024 by 768 CSS-pixel viewport, backing scale two and
unfocused five-second settle. OS filesystem/shader caches remain retained; GPU
execution and outside-coalition services remain excluded. This is a frozen-page
diagnostic rather than live-site, isolated rendering or scrolling evidence.

| Unprofiled Vox observation | Reparse control instructions | Export candidate instructions |
| --- | ---: | ---: |
| First | 30,171,170,996 | 29,699,357,426 |
| Second | 29,676,642,247 | 30,026,960,878 |
| Median | 29,923,906,621.5 | 29,863,159,152.0 |

The candidate median is 0.2030% lower, but the ranges overlap. The highest
candidate exceeds the lowest control by 350,318,631 instructions, making
conservative separation **-350,318,631**. Whole-page credit remains zero;
no 5,000,000-instruction broad checkpoint is due and cadence remains zero.
The supported component gains and fallback regressions remain component results.
No attempt is dropped or repeated to improve these counts.

Control captures complete 456 and 457 frame checkpoints; candidates complete
455 and 460. Counts are not normalized by frame count. One-minute host load spans
about 8.1–16.0 on 18 CPUs, further qualifying attribution of the small point
difference. The observed Vox/Brave bounds remain well above the requested 0.95,
and four pairs remain below seven-pair acceptance. The **5%-below-Brave target
remains unmet**.

The controller and outer guard exit zero over 116.95 seconds, peak at
1,679,917,056 sampled RSS bytes and adopt 42 process identities without an
adoption error. The publication lease is released. Finalization and independent
verification also exit zero. The
[production receipt](performance/chatgpt-transform-export-production-20261105.json)
and [verification receipt](performance/chatgpt-transform-export-production-verification-20261105.json)
authenticate eight archives, all 1,392 focused calls, every failed development and
infrastructure attempt, all component scenes, 12 valid captures, raw commands and
counters, source/control proof, original PNGs, audits and exact comparison
arithmetic. No whole-page, Brave, live-site or scrolling improvement is claimed.


### Singleton media-rule groups (2026-11-06)

The retained all-function profile records 399,601 recursive
`CSSRuleList.evaluate_media_queries` calls. Instrumentation changes scheduling and
includes waits; these counts are a lead, not current production cost or instruction
credit. Inspection shows that container, function, layer, scope and style groups
are unconditional during media evaluation, while media/supports conditions and
imported stylesheet evaluation are observable live gates.

`e372241a6` initially flattens unconditional groups with a 256-slot expansion
limit. Its 576 focused calls pass, but the component's deep summary-rebuild case
regresses 15.16% despite 17.01% lower warmed instructions. The original archived
CSS shows only a 0.3192% warm reduction and a 0.1373% rebuild regression. These
results, the initial source, generated C and all raw observations remain retained.

The refinement `7b39ce38d` replaces only an unconditional group with exactly one
candidate by that live descendant. It never widens a candidate vector. Wider
groups keep recursive evaluation, and order, duplicate/shared rule identities,
live media/supports/import gates, delayed first evaluation and the existing
structural epoch remain intact. Existing reusable buffers and retained/persistent
owners are unchanged. No match-result cache or new allocation owner is added.
The independent `VOX_RETAIN_MEDIA_GROUP_RECURSION` control retains recursion while
leaving candidate filtering enabled; `VOX_DISABLE_MEDIA_RULE_CANDIDATES` supplies
a separate full-traversal correctness control. A consumer-side diagnostic marker
confirms that a flattened list actually reaches evaluation.

All 16 final compile/runtime jobs pass. Forty-eight test functions execute in
ordinary GC, no GC, poisoned preallocation and ASan/UBSan under all three variants:
**576 authenticated calls**. Five new cases cover every unconditional group type,
ordered single-candidate chains and wider boundaries, current viewport/preferences,
inactive supports and media ancestors, delayed first evaluation, nested CSSOM
replacement, late imports and imported-sheet media, retained owner lifetime and
allocation-free warmed lookup. Existing candidate, empty-list, media precision,
font/viewport-cache, display-density, link mutation and registered shadow/adoption
checks pass in the same selection. Generated C verifies all selected runner calls.

The benchmark tool `a549c1474` uses the two unchanged original archived CSS bodies
and fixed synthetic grouping shapes. Its unprofiled C O3/LTO single-unit executable
measures warmed evaluation or explicit same-rule CSSOM replacement, summary rebuild
and evaluation. Parsing, first evaluation, match-state checks, startup and teardown
are excluded. Match-state checksums and zero-change results agree across every
control/candidate/candidate/control observation. Poisoning and profiling are off;
separate execution diagnostics follow. This component differs from the parallel
production browser.

| Refined component median | Recursive control instructions | Candidate instructions | Reduction |
| --- | ---: | ---: | ---: |
| archived-warm | 97,424,046.5 | 97,386,473.5 | 0.03857% |
| archived-rebuild | 349,672,043.5 | 349,606,694.5 | 0.01869% |
| flat-warm | 1,544,013.0 | 1,544,000.5 | 0.00081% |
| deep-warm | 1,860,428.5 | 1,570,385.5 | 15.59012% |
| deep-rebuild | 2,986,393.5 | 2,951,168.5 | 1.17952% |
| oversized-warm | 12,458,846.0 | 12,168,723.0 | 2.32865% |
| oversized-rebuild | 19,406,359.0 | 19,369,564.5 | 0.18960% |

The deep synthetic case now uses 15.59% fewer warmed instructions and 1.18% fewer
rebuild instructions. The original archived CSS improvement is only 0.0386% warm;
its rebuild ranges overlap, as do the unchanged flat warm ranges. The oversized
nested shape still bypasses single-candidate ancestors while retaining its wide
leaf boundary; it is not an ineligible control. Every observation is retained,
including the initial deep-rebuild regression; no component supplies page credit.

The first compile rejected a mutable-array descriptor and an incorrect stylesheet
media accessor. A later new fixture incorrectly expected an imported-sheet media
edit to report a change instead of resetting its baseline; both candidate and
recursive control reject that expectation. The corrected test independently
checks later import-gate transitions. A final component build exhausts disk before
runtime; its controller rejects without samples. The unchanged final sources then
compile and run successfully. Generated C from completed jobs is archived and
verified before removing duplicates; counters, raw logs, fixtures, audits and
references remain intact.

The [focused/component receipt](performance/chatgpt-media-groups-20261106.json)
and [initial receipt](performance/chatgpt-media-groups-initial-20261106.json)
authenticate both policies, every rejected attempt, commands, guards, source
revisions, generated runners, raw measurements, host load and verified cleanup.

### Singleton media groups: production comparison (2026-11-06)

The source-matched 33-unit parallel bundle has executable SHA-256
`25daa7b67a9a345998128325be4795c68bd552fc8439f6e8717cbeec22690c8d` at recorded
source head `a549c1474e017cd9860d1515efb555e3d2462ba8`. Exact owned-source Git
blobs, stable aggregate build-input hashes and available media candidate/evaluation
disassembly authenticate the final code and recursive control. A nonblocking shared
publication lease pins the canonical executable, native libraries, tools, fixture
and references throughout. No bundle is copied, additional production build is
manually queued or page downloaded.

Four separate diagnostic captures verify candidate-only consumption of flattened
groups. Eight subsequent unprofiled captures form four alternating Vox/Brave pairs,
with Vox control/candidate/candidate/control order. All 12 pass script bootstrap,
complete content and button identity, unchanged per-engine exact pixel references
and normal browser/kernel exits. Cross-browser pixel equality is not claimed.

The original SOCKS fixture and author scripts remain unchanged. The scope remains
fresh exclusive-coalition creation through completed encoded document PNG capture,
including startup and native window/target setup, with the established audit,
delivery and teardown endpoints. Each process has a fresh private profile/cache,
1024 by 768 CSS-pixel viewport, backing scale two and unfocused five-second settle.
OS filesystem/shader caches remain retained; GPU execution and services outside
the owned coalition remain excluded. These are frozen-page observations.

| Unprofiled Vox observation | Recursive control instructions | Candidate instructions |
| --- | ---: | ---: |
| First | 30,482,784,771 | 30,212,061,756 |
| Second | 30,256,143,599 | 30,561,870,363 |
| Median | 30,369,464,185.0 | 30,386,966,059.5 |

The candidate median is **0.05763% higher** and the ranges overlap. The highest
candidate exceeds the lowest control by 305,726,764 instructions, so conservative
separation is **-305,726,764**. Whole-page credit and broad cadence remain zero;
no 5,000,000-instruction broad checkpoint is due. No attempt is dropped or repeated
to improve the comparison.

Controls complete 458 and 475 frame checkpoints; candidates complete 465 and 459.
Counts are not normalized by frame count. One-minute host load spans about 6.0–8.9
on 18 CPUs. The highest observed Vox upper bound divided by the lowest Brave lower
bound is 1.7227, far above the requested 0.95. Four pairs also remain below seven-pair
acceptance. The **5%-below-Brave target remains unmet**.

The controller and outer guard exit zero over 113.43 seconds, peak at
1,691,910,144 sampled RSS bytes and adopt 46 process identities without an adoption
error. The publication lease is released. Finalization and independent verification
exit zero and authenticate eight archives. The
[production receipt](performance/chatgpt-media-groups-production-20261106.json)
and [verification receipt](performance/chatgpt-media-groups-production-verification-20261106.json)
preserve all focused/component evidence, the initial regression, failed attempts,
12 valid captures, original PNGs, commands, counters, audits, source/control proofs
and exact comparison arithmetic. No whole-page, Brave, live-site, isolated rendering
or scrolling improvement is claimed.


## Fixed document reply encoding (2026-11-06)

Implementation `fde9a1f40` avoids rebuilding a four-entry JSON map for each
Document identity reply. The root document returns its static envelope; ordinary
bridge keys use the existing JSON string encoder inside the same fixed envelope.
The original map encoder remains available for keys over 256 bytes and through
`VOX_RETAIN_DOCUMENT_REPLY_MAP`. Output preserves the original exact bytes,
including sorted field order. Document lookup and foreign-document registration
still run on every request; no owner or document identity is cached. This applies
to ownerDocument, detached document creation and generic document-node replies.

All 24 final focused jobs pass: eight compilations and sixteen executions, with
408 authenticated test-function calls across ordinary GC, no GC, poisoned
preallocation and address/undefined-behavior sanitizers, in both control and
candidate modes. Coverage includes every single-byte key, Unicode/control/invalid
byte sequences, randomized keys, 255/256/257-byte boundaries, large fallback,
input/reply arena retirement, root allocation behavior, foreign registration,
native adoption and actual JavaScriptCore ownerDocument identity after adoption.
Existing document, identity, fragment, template, shadow-root, child, form-control,
hit-testing and parent-cache checks are included. Preallocation-specific ownership
assertions remain conditional; this is a selected test pass, not a full repository
suite claim.

The first focused attempt rejected the prototype's different JSON field order.
That failure and its source are retained. A later native compilation exhausted disk
space before execution; its successful preceding jobs and failed generated source
are retained separately. The final run uses the explicit preallocation runtime
module overlay in every mode. Completed generated outputs were removed only after
archive hash verification. Cleanup receipts also retain the initial incomplete
receipt assertion and report-name collision; neither represents a passing check.

Tool `ddbcf74c2` reads keys from a pinned runtime manifest, preventing compile-time
specialization of a literal root key. The component interval includes encoding,
exact output comparison, checksum and scratch-workspace retirement every 100
replies. Native lookup/registration, request decoding, JavaScriptCore, input/oracle
setup and startup/teardown are excluded. It uses production V conditions with
single-unit C O3/LTO, distinct from the parallel production browser. Two control
and two candidate executions alternate, with separate branch diagnostics:

| Encoder scene | Calls per execution | Control median instructions | Candidate median instructions | Observed change |
| --- | ---: | ---: | ---: | ---: |
| Root document | 128,000 | 711,792,747 | 6,446,103 | 99.0944% fewer |
| Foreign document keys | 64,000 | 365,362,381.5 | 38,449,909 | 89.4762% fewer |
| Escaped keys | 32,000 | 190,717,888.5 | 27,719,200.5 | 85.4659% fewer |
| Oversized fallback | 8,000 | 85,834,967.5 | 85,910,807 | 0.0884% more |

The first component cohort's oversized fallback regressed 0.1325%; the final
length-first guard reduces that observed regression but does not erase it.
Encoder-only reductions supply no page-level credit. The
[focused/component receipt](performance/chatgpt-document-reply-20261106.json) and
[initial component receipt](performance/chatgpt-document-reply-initial-20261106.json)
retain all observations, failed attempts, runner authentication, source snapshots,
commands, guards and cleanup evidence.

### Production comparison and required broad checkpoint

The latest completed parallel production bundle has executable SHA-256
`90def6833d5d2a238dd36a10a7eb8030e8cab0a2470d51d7a034682862224075`, receipt
source head `781b3aefabc1c9be49f249ef9750492eb4b426bf`, and 33 C units. Stable
aggregate build-input hashes, exact owned-source Git blobs and available function
disassembly establish identity. A nonblocking shared publication lease pins the
canonical bundle and libraries through diagnostics, matched captures and broad
checks. No manual production build, app copy or new download was requested.

The original SOCKS capture, author scripts, references and tolerances remain
unchanged. Each browser starts fresh with private profiles/caches, a 1024×768
logical viewport, backing scale two and an unfocused five-second settle. The
observed exclusive-coalition scope runs from creation through encoded document
PNG, with the existing engine-specific audit/delivery/teardown boundaries recorded
in the raw receipts. OS filesystem/shader caches remain warm; GPU execution and
services outside the owned coalition are excluded. These are frozen-page workflow
counts, not isolated rendering or scrolling measurements.

All four diagnostic and eight unprofiled captures pass complete bootstrap,
content/button identity, normal exits and unchanged per-engine pixel references.
The candidate-only document-encoder marker verifies execution separately. Vox
control order is control/candidate/candidate/control across four alternating
Vox/Brave pairs:

| Vox variant | Observed launch-through-PNG instructions |
| --- | ---: |
| Control 1 | 30,196,324,014 |
| Candidate 1 | 29,986,944,196 |
| Candidate 2 | 29,290,709,194 |
| Control 2 | 30,437,510,317 |

The control median is **30,316,917,165.5**, the candidate median
**29,638,826,695**, an observed **2.2367% reduction**. The conservative separation
`min(control) - max(candidate)` is **209,379,818 instructions**. This exceeds the
5,000,000-instruction broad-check threshold. All **47 required jobs pass**: 20
screenshot comparisons including live image replacement and SVG paint-server
mutations, 22 native compile/runtime jobs, four LibJS AST compile/runtime jobs
with all 100 fixtures exact in both modes, and one pixel-diff control. The credited
conservative page saving is 209,379,818 and the cadence resets to zero.

Controls complete 476 and 466 frame checkpoints; candidates complete 478 and 484.
Counts are not normalized by frames. One-minute host load spans about 4.69–5.54
on 18 CPUs during the matched cohort. The highest Vox upper bound divided by the
lowest Brave lower bound is about 1.7468, far above 0.95; the exact requested gate
fails: `608750206340 > 331061504794`. Four pairs also remain below seven-pair
acceptance. The **5%-below-Brave target remains unmet**.

The controller and outer guard exit zero over 275.43 seconds including the broad
checkpoint, peak at 1,710,751,744 sampled RSS bytes and adopt 43 process identities
without an adoption error. The publication lease is released. Finalization and
independent verification exit zero and authenticate eight archives. The
[production receipt](performance/chatgpt-document-reply-production-20261106.json)
and [verification receipt](performance/chatgpt-document-reply-production-verification-20261106.json)
preserve exact counts, source/control proofs, all 12 captures and original PNGs,
commands, guards, audits, raw failed attempts and the required broad checkpoint.
No live-site, cross-browser pixel equality or Brave advantage is claimed.


## Live root document owner read (2026-11-06)

Implementation `bde01623f` adds a synchronous JavaScriptCore boolean read for
registered nodes whose current native owner is the binding's root document. The
facade returns the existing root Document only when there are no pending DOM
operations or dirty element states. Foreign or unknown identities, Documents,
unmaterialized nodes and pending edits retain the existing ownerDocument query
and mutation replay. Ownership is read on every call; there is no identity cache
or DOM write. The host borrows its key inside a temporary scratch scope and
returns only a boolean. The native callback and intrinsic Set size getter are
captured before author scripts. `VOX_RETAIN_DOCUMENT_OWNER_QUERY` retains the
ordinary query path; other engine optimizations remain enabled in both variants.

All 24 focused jobs pass: eight compilations and sixteen executions, with **296
authenticated test-function calls** across ordinary GC, no GC, poisoned
preallocation and address/undefined-behavior sanitizers, for both variants.
Coverage includes native Element/Text/Comment/DocumentFragment ownership, foreign
adoption and adoption back, unchanged identity maps, exact boolean results,
non-string argument rejection without coercion, separate runtime owners, close
behavior, temporary-key retirement, branding, replaced native/Set intrinsics,
foreign and unknown fallbacks, and pending unrelated edits that adopt the queried
node synchronously during replay. Existing document, identity, fragment, parent,
child, template, shadow-root and actual-value host tests are included.
Preallocation-specific ownership assertions remain conditional.

The focused controller and 12 GiB guard exit zero over 219.24 seconds, peaking at
8,919,171,072 sampled RSS bytes. Runtime jobs use separate 3 GiB guards. Runner
verification authenticates the exact generated-C call sets against each selected
source file. Its first parser assumed a module prefix for main-package test calls;
it rejected before archiving or deleting anything. The corrected parser preserves
that failed attempt and verifies all eight runners. After archive readback and
hash checks, 270,234,967 bytes of generated C duplicates were removed. The
[focused receipt](performance/chatgpt-document-owner-20261106.json) retains source
hashes, all commands, logs, guards, generated C and runtime evidence. These focused
checks supply no page-level instruction credit.

The available production executable `304c4496bc6c2fa36ce9b5e161cf4cc956ca50f273bca19a2e79e42e5739b78d`
exposes the new feature flag and marker, but its receipt points to `b4402f9a2`,
before these owned sources were committed. It is not used to validate the final
change. The already coalesced build at `bde01623f` contains the exact final owned
source blobs, uses 33 parallel C units, and passes compilation and headless smoke.
Canonical publication is waiting behind another session's broad-browser lease.
No additional build or app copy is requested.

The [pending production receipt](performance/chatgpt-document-owner-production-pending-20261106.json)
archives that availability check, build/smoke receipts and prepared source/branch,
matched-capture and conditional 47-job broad harnesses. They have not launched a
browser for this optimization. **Page validation remains pending, with zero new
page instruction credit and unchanged zero broad carry.** The preceding 2.2367%
document-envelope result remains separate. The **5%-below-Brave target remains
unmet**.


## Production validation of live root document owner read (2026-11-06)

The pending comparison above is now complete on canonical executable SHA-256
`69f5f5130505252da73043d304375ffe1009e2a5b0555854fb21c2813f25fdd7`, source
head `bde01623f70f4caba3d1737f0f5654f6a043edc4`, using 33 parallel C units.
The owned source blobs match exactly, and the before/after aggregate build-input
hashes agree. A nonblocking shared publication lease pins the executable and all
native libraries through separate diagnostics, matched captures and broad checks.
No additional build, app copy or download is requested.

All four diagnostic and eight unprofiled captures pass JavaScriptCore bootstrap,
complete content/button identity, normal browser exits and unchanged per-engine
pixels. The native root-owner marker appears only in the candidate. The original
SOCKS fixture, author scripts, references, tolerances, private profiles/caches,
1024×768 logical viewport, scale two and unfocused five-second settle are unchanged.
The scope remains exclusive-coalition creation through encoded document PNG,
including startup and the existing documented per-engine audit/delivery/teardown
boundaries. OS filesystem/shader caches remain warm; GPU execution and services
outside the owned coalition are excluded.

| Vox variant | Observed launch-through-PNG instructions | Frame checkpoints |
| --- | ---: | ---: |
| Control | 30,135,767,733 | 417 |
| Candidate | 28,708,687,125 | 494 |
| Candidate | 28,988,902,700 | 485 |
| Control | 29,423,835,325 | 483 |

The control median is **29,779,801,529** instructions and the candidate median
**28,848,794,912.5**, an observed **3.1263% reduction**. Conservative separation
`min(control) - max(candidate)` is **434,932,625 instructions**, exceeding the
5,000,000-instruction broad-check threshold. All **47 required jobs pass**:
20 screenshot comparisons including live image replacement and SVG paint-server
mutations, 22 native compile/runtime jobs, four AST compile/runtime jobs with all
100 fixtures exact in both GC modes, and one pixel-diff control. The credited
conservative page saving is 434,932,625 and broad carry resets to zero.

One-minute host load spans about 8.35–14.51 on 18 CPUs during the matched cohort.
Controls complete 417 and 483 frame checkpoints; candidates complete 494 and 485.
The first control's smaller frame count and substantial host contention qualify
this four-pair observation. Counts are not normalized by frames, and no confidence
interval or seven-pair acceptance is inferred. Every observation remains retained.
The cohort's highest Vox upper bound divided by the lowest Brave lower bound is
about 1.6577, far above 0.95. Candidate counts alone also exceed Brave's counts.
The exact cohort gate fails: `602715354660 > 345399281412`. The **requested
5%-below-Brave target remains unmet**.

The controller and outer 12 GiB guard exit zero over 278.32 seconds including the
broad checkpoint, peaking at 1,576,730,624 sampled RSS bytes and adopting 42 process
identities without an adoption error. The publication lease is released.
Finalization and independent verification exit zero and authenticate six archives,
including the earlier pending attempt. The
[production receipt](performance/chatgpt-document-owner-production-20261106.json)
and [verification receipt](performance/chatgpt-document-owner-production-verification-20261106.json)
retain exact raw counts, all 12 captures and original PNGs, source/control proofs,
commands, guards, audits, focused evidence and the complete broad checkpoint.
The earlier document-envelope saving remains separate; no live-site, cross-browser
pixel equality, isolated rendering or scrolling claim is added.


## Scalar href URL text (2026-11-06)

Implementation `b6463ad4c` lets the HTML href getter use the existing native URL
parser and USVString conversion to return copied text without creating a DOMURL
or JavaScript URL wrapper. Native constructor, prototype and original href-getter
witnesses authenticate this path. Author replacements, non-string inputs and
invalid URLs keep ordinary construction; foreign owners keep their existing
native query. Value/owner/base handling and setters remain unchanged, including
existing base-resolution limitations. There is no new URL or DOM identity cache.
Temporary input/result storage retires only after the JavaScript string is copied.
`VOX_RETAIN_HREF_URL_OBJECTS` retains ordinary construction. Bootstrap capture runs
before element facades can invoke the new hook.

All 24 final focused jobs pass: eight compilations and sixteen executions, with
**304 authenticated test-function calls** across ordinary GC, no GC, poisoned
preallocation and address/undefined-behavior sanitizers, in both modes. Cases
compare native URL results across relative, absolute, escaped, Unicode, lone
surrogate, opaque and invalid inputs; reject non-strings without coercion; verify
unchanged URL wrapper/owner map sizes during repeated scalar reads; retire caller
inputs and churn/evict parser entries; close independent runtimes; and exercise
actual HTML href getters, pending writes, foreign adoption, replaced constructors,
replaced accessor/data properties and exact constructor read counts. Existing URL,
URLSearchParams, document, owner, identity, fragment and parent tests are included.
Preallocation-specific ownership assertions remain conditional.

The first compilation used the DOM URL serialization signature for a parser
record; it rejects before running tests. That source and failure are retained.
The next integration run exposes a bootstrap ordering error: element construction
can invoke the hook before its captured constants initialize. Its failed execution,
preceding successful jobs and generated C are preserved. Moving capture before
facade construction fixes the ordering; every final focused job passes. The final
focused controller and guard exit zero over 290.43 seconds, peaking at
9,732,915,200 sampled RSS bytes under 12 GiB. Runtime guards use 3 GiB. After
lossless archive readback and hash checks, 450,519,963 bytes of generated C
duplicates are removed. No app bundle or source tree is copied.

Tool `46d61a75e` loads inputs from a pinned manifest, including 108 href values
extracted from the original frozen HTML. The same-executable JavaScriptCore
component includes evaluation/result delivery, exact per-read output checks,
parsing/serialization and scratch retirement every 100 reads. Oracle/setup,
runtime startup/close and HTML ownership/replay/constructor guards are excluded.
The oracle warms the existing parser for both modes before measurement. It uses
production V conditions and single-unit C O3/LTO preallocation, distinct from the
parallel browser, without poisoning or profiling. Two control and two candidate
executions alternate, followed by separate path diagnostics:

| Scene | Reads | Control median instructions | Candidate median instructions | Observed change |
| --- | ---: | ---: | ---: | ---: |
| Archived hrefs | 16,000 | 498,548,596 | 330,792,258 | 33.6489% fewer |
| Relative and escaped | 8,000 | 237,281,830.5 | 168,369,853.5 | 29.0422% fewer |
| Rotating bases | 8,000 | 335,225,803.5 | 257,762,346 | 23.1078% fewer |
| Invalid fallback | 2,000 | 73,987,321.5 | 94,304,698 | 27.4606% more |

Invalid inputs still take ordinary construction after scalar parsing refuses them;
that regression is retained. Component results supply no page-level credit. The
[focused/component receipt](performance/chatgpt-href-text-20261106.json) links all
six component executions, exact output checksums, authenticated runners, source
snapshots, guards, both failed development attempts and verified archives.

### Scalar href production comparison

The completed canonical executable SHA-256 is
`04ea81d85142b2d71de231567d6e70ff4aa615d0def376e1bb7635667c916d6f`, using 33
parallel C units. Its receipt starts at `44b8ffd4a32efa032c39f6f264ff1683b1ef103e`
and verifies at `c82ce8a13e8d0ec094355778edf12cc5905ad4c8`: aggregate build-input
hashes are identical, and the latter head contains exact final owned source blobs.
Available disassembly and a separate candidate-only execution marker provide
additional source/path evidence. A nonblocking shared publication lease pins all
browser/native inputs through the entire comparison; no extra build is requested.

All four diagnostic and eight unprofiled captures pass JavaScriptCore bootstrap,
complete content/button identity, normal browser exits and unchanged per-engine
pixels. The original SOCKS fixture, author scripts, references and tolerances,
fresh private profiles/caches, 1024×768 viewport, scale two and unfocused five-second
settle are unchanged. Scope remains exclusive-coalition creation through encoded
document PNG, including startup and the documented per-engine capture/audit/delivery/
teardown boundaries. OS filesystem/shader caches remain warm; GPU execution and
services outside the owned coalition are excluded.

| Vox variant | Observed launch-through-PNG instructions | Frame checkpoints |
| --- | ---: | ---: |
| Control 1 | 29,055,580,148 | 463 |
| Candidate 1 | 28,826,962,375 | 461 |
| Candidate 2 | 28,348,216,390 | 473 |
| Control 2 | 28,166,051,765 | 470 |

The control median is **28,610,815,956.5**, the candidate median
**28,587,589,382.5**, an observed **0.0812% reduction**. Conservative separation
`min(control) - max(candidate)` is **−660,910,610 instructions**. The observed
ranges overlap substantially: **no whole-page saving is credited**. Broad carry
remains zero and no additional 5,000,000-instruction broad checkpoint is due.
The prior owner-read checkpoint remains complete and separate.

One-minute host load spans about 4.88–6.63 on 18 CPUs. Frame counts are retained
without normalization. Four pairs remain diagnostic only, below seven-pair
acceptance. The highest observed Vox upper bound divided by the lowest Brave
lower bound is 1.5991, far above 0.95. The **5%-below-Brave target remains unmet**.

The controller and outer guard exit zero over 113.99 seconds, peaking at
1,575,698,432 sampled RSS bytes and adopting 42 process identities without an
adoption error. The publication lease is released. Finalization and independent
verification exit zero and authenticate six archives. The
[production receipt](performance/chatgpt-href-text-production-20261106.json)
and [verification receipt](performance/chatgpt-href-text-production-verification-20261106.json)
retain exact counters, commands, actual exits, audits, all 12 captures and original
PNGs, source/control proofs, focused/component checks and development failures.
No observation is dropped or repeated to improve the result, and no whole-page,
Brave, live-site, isolated rendering or scrolling gain is claimed for this change.


## Detailed loading instruction budget (2026-11-06)

The requested stage table is measured with opt-in process-counter boundaries,
implemented in `8bc8e1f68`, summarized by `23199e8c5`, and extended for asynchronous
module completion in `5dee51672`. **JavaScript-related scopes are the largest
combined bucket: 9,071,443,857 instructions, or 30.3244%**. This combines module
compilation/completion and the other engine evaluation/callback scopes below.
It includes native DOM bindings inside those entries, while separately measured
style/layout work is charged to its own rows. It is not a pure JavaScript VM
instruction count. Native replay is also large at 21.3657%, and document style
updates consume another 14.5511%.

The detailed diagnostic totals **29,914,657,752 instructions**. This is a fresh
instrumented capture, not a retroactive subdivision or scaling of the earlier
**29,055,580,148** control sample. That exact historical sample is fully reconciled
by the [historical checkpoint CSV](performance/chatgpt-load-stages-historical-20261106.csv)
and [JSON](performance/chatgpt-load-stages-historical-20261106.json). Its 1,090
cumulative checkpoints name the ends of non-overlapping gaps; a gap can include
unmarked parent work, so those labels cannot establish exclusive function costs.
The original archived browser log and its hashes remain linked in the evidence.

The table covers exclusive-coalition creation through encoded document PNG,
including startup, window setup and the unfocused five-second settling/rendering
period. It measures CPU instructions rather than elapsed network waiting time.
The original SOCKS-captured fixture and author scripts, private profiles/caches,
1024×768 viewport, scale two and existing per-engine references are unchanged.
No new live download is made. OS filesystem/shader caches remain retained.
GPU execution and services outside the owned coalition remain excluded.

| Stage (measured child scopes subtracted) | Instructions | Share | Calls |
| --- | ---: | ---: | ---: |
| Native document replay / retained raster handling | 6,391,481,365 | 21.3657% | 443 |
| Async JavaScript module compilation, execution and bindings | 5,309,660,307 | 17.7494% | 288 |
| Document style updates | 4,352,914,044 | 14.5511% | 882 |
| Other browser startup / native event-loop work (residual) | 4,044,932,744 | 13.5216% | 1 |
| Other JavaScript evaluation, callbacks and bindings | 3,761,783,550 | 12.5751% | 1,883 |
| Absolutely positioned descendants | 2,219,264,679 | 7.4187% | 13 |
| Owned helpers + process/coalition endpoint remainder | 693,367,685 | 2.3178% | — |
| CSS parsing / stylesheet conversion | 595,660,990 | 1.9912% | 11 |
| Background resource completion, excluding measured children | 324,871,080 | 1.0860% | 443 |
| Document installation, including HTML/navigation work | 301,653,948 | 1.0084% | 1 |
| Document layout coordination | 279,503,528 | 0.9343% | 870 |
| Frame setup / completion, excluding measured children | 247,065,571 | 0.8259% | 443 |
| Frame preparation, excluding measured children | 224,732,255 | 0.7512% | 443 |
| Viewport relayout coordination | 188,535,731 | 0.6302% | 10 |
| Normal flow layout | 170,208,736 | 0.5690% | 13 |
| Layout tree construction | 144,567,280 | 0.4833% | 11 |
| Process startup before/between instrumented roots | 136,394,595 | 0.4559% | — |
| Paint command recording | 118,085,931 | 0.3947% | 20 |
| Apply JavaScript document state | 106,809,575 | 0.3570% | 882 |
| JavaScript runtime setup, excluding measured children | 85,459,284 | 0.2857% | 1 |
| Browser chrome | 63,350,800 | 0.2118% | 449 |
| HTML rendering opportunity scheduling | 47,045,927 | 0.1573% | 443 |
| Animation driver | 40,105,473 | 0.1341% | 443 |
| Other layout geometry | 33,889,771 | 0.1133% | 13 |
| PNG encoding | 18,025,983 | 0.0603% | 1 |
| Separately traced style computation / interpolation | 7,939,932 | 0.0265% | 29 |
| Document snapshot | 5,845,115 | 0.0195% | 1 |
| Relative-position offsets | 1,454,731 | 0.0049% | 13 |
| Snapshot pixel conversion | 47,142 | 0.0002% | 1 |
| **Total** | **29,914,657,752** | **100%** | |

Every row is additive: **29,221,290,067 root-process instructions plus
693,367,685 coalition/endpoint remainder equals 29,914,657,752**. The
[full CSV](performance/chatgpt-load-stages-final-traced-20261106.csv) and
[JSON](performance/chatgpt-load-stages-final-traced-20261106.json) retain exact
counts, shares, calls and overlapping inclusive counts. Never add the inclusive
column. Scope calls are entries rather than distinct frames, modules or DOM
objects. The open browser-main scope is clipped at the encoded-PNG endpoint.

The 4,044,932,744 browser-main residual is outside finer measured scopes:
startup, native event-loop/platform work and concurrent process activity. It is
not attributed to JavaScript or a specific native subsystem. The additional
136,394,595 instructions precede/between instrumented root scopes. The
693,367,685 remainder includes owned helpers and differences between process and
coalition endpoint reads; it is not a separately measured helper total. Thus all
instructions reconcile, but this table does not pretend every instruction has
been identified down to a function. Process counters include other threads active
during a main-thread scope and the tracer's own work.

HTML decoding/parsing and navigation-document setup use the compact embedder's
entry point rather than the standalone HTML parser scopes; their unseparated
cost is inside document installation, with measured CSS/style/layout children
subtracted. Native replay includes retained-raster reuse and frame graphics
handling; 443 replay entries do not mean 443 complete rerasterizations. Only 20
paint-command-recording entries and 13 geometry-layout entries execute in this
capture. These are workload counts, not displayed FPS.

### Diagnostic validation and limits

The final canonical executable SHA-256 is
`cecb4831bb22703167e25ea23d1f2bcccfe5c34f7ba2a17776f74286eead16ac`, using 33
parallel C units. Both receipt heads are
`b54c3d910de4a4424bec106496c4b29ce577b297`, aggregate build-input hashes match,
and all 18 owned implementation source blobs match that completed head exactly.
Source snapshots, receipt, helper/main disassembly and branch events are retained.
A nonblocking shared publication lease pins the bundle for all four final captures
and is released afterward. No separate production build or app copy is made.

The initial tracer misses asynchronous module completion entered directly from a
network callback. Its complete diagnostic is retained, including its larger
unattributed browser-main row; it cannot establish that JavaScript is small.
Tracing `ModuleHost.supply` captures source transformation, JavaScriptCore module
compilation/evaluation, drained jobs and native bindings, with nested scopes
subtracted. The final diagnostic proves that path executes 288 times. The
5,309,660,307 module-exclusive instructions are combined with 3,761,783,550
other JavaScript-exclusive instructions for the 30.3244% headline.

| Attempt | Traced Vox instructions | Untraced Vox instructions | Qualification |
| --- | ---: | ---: | --- |
| Initial scopes | 29,881,013,517 | 28,719,717,898 | Async module path not yet isolated; retained |
| Final module-aware scopes | 29,914,657,752 | 27,177,417,699 | Detailed additive table above |

All eight captures across both attempts (four Vox and four Brave) pass bootstrap,
complete content/button identity, unchanged per-engine pixels and normal browser
exits; executable/native-library/fixture/tool identities remain stable within each
attempt. Per-engine stability does not imply cross-browser pixel equality. A fresh
process is launched each time. Generic driver summaries mix traced/untraced Vox
variants and return one for the unmet Brave threshold; they are retained raw and
are not performance acceptance results. The custom diagnostic controllers and
memory guards exit zero because all four captures in each attempt are valid.

The two traced and two untraced observations use different instrumentation and
completed builds; their differences are not optimization savings or a calibrated
tracer-overhead estimate. One-minute host load spans roughly 10.28–14.25 across the
attempts on 18 CPUs. Tracing changes scheduling/frame opportunities and contributes
instructions. No values are normalized by frame count or rescaled to 29B.
These runs explain a frozen loading workload; they do not establish live-site
network time, pure VM cost, displayed FPS, or the 5%-below-Brave target.

All 24 final stage/native check jobs pass with **152 authenticated test-function
executions**, across ordinary GC, no GC, poisoned preallocation and address/
undefined-behavior sanitizers, with tracing on and off. The module addition passes
all 12 jobs and **48 authenticated test-function executions** in the same modes.
All **22 parser tests** pass, covering nesting, clipping, PID ownership, invalid
counters, capture transfers and exact additive reconciliation. An earlier broader
processmetrics selection fails the existing inherited shared-coalition monotonicity
assertion (2,156,917,076,108,014 then 2,156,917,073,946,191). The final focused selection
excludes that unrelated assertion, retains its failure/source/logs, and makes no
whole-processmetrics-suite pass claim. Browser captures use their audited exclusive
coalition instead of that inherited shared-coalition test.

The final capture guard exits zero over 39.42 seconds, peaking at 1,362,313,216
sampled RSS bytes under 12 GiB. It adopts 14 process identities without error.
The independent finalizer exits zero, authenticating five indexed archives and
all eight captures, exact historical/final totals, actual compiled test runners
and source groups. The original 119,553,554-byte focused container is replaced by
two smaller archives only after verifying an identical union of every indexed
payload path, length and SHA-256 value. All earlier failures and superseded
profiles remain retained. Finalization guards and full provenance are included.

See the [verification receipt](performance/chatgpt-load-stages-verification-20261106.json),
[focused receipt](performance/chatgpt-load-stages-focused-20261106.json),
[initial production diagnostic](performance/chatgpt-load-stages-production-r1-diagnostic-20261106.json)
and [final production diagnostic](performance/chatgpt-load-stages-production-r2-diagnostic-20261106.json).
**Instruction optimization credit is zero; broad-check carry remains zero.** This
is diagnostic tooling and a CPU budget table; the overall Brave target remains unmet.


## Refined native and HTML stage budget (2026-11-06)

Implementation `3339c9466` adds opt-in boundaries around native frame bitmap
setup/finalization, native layer publication, HTML event-loop processing and
individual networking/rendering/timer/posted-message/other tasks. It also splits
graphics-context setup from raster replay and instruments the compact navigation
parser and initial resource path actually used by this page. Native callbacks
share V identities and carry the previous JavaScript nesting state in a scalar
token; Objective-C `@finally` closes them on early return and exceptions.
Callbacks use `VOX_NATIVE_STATE` and install only when both diagnostics and
instruction counters are enabled.

The fresh diagnostic totals **30,368,705,509 instructions**. **JavaScript-related
scopes total 9,130,285,975 (30.0648%)**. The largest native scope is **document
raster replay: 6,843,019,533 (22.5331%)**. Native bitmap/presentation self work
outside the V frame totals **206,869,453**, and HTML task/loop self work totals
**716,847,402**, with measured children subtracted. The browser-main residual is
still **3,171,913,355 (10.4447%)**; it remains unattributed to a specific subsystem.

| Stage (measured children subtracted) | Instructions | Share | Calls |
| --- | ---: | ---: | ---: |
| Document raster replay, caches, filters and compositing | 6,843,019,533 | 22.5331% | 381 |
| Async JavaScript module compilation, execution and bindings | 5,331,851,467 | 17.5571% | 288 |
| Document style updates | 4,139,431,519 | 13.6306% | 741 |
| Other JavaScript evaluation, callbacks and bindings | 3,798,434,508 | 12.5077% | 1,850 |
| Other browser startup / native event-loop work (residual) | 3,171,913,355 | 10.4447% | 1 |
| Absolutely positioned descendants | 2,249,604,394 | 7.4076% | 13 |
| Owned helpers + process/coalition endpoint remainder | 712,069,331 | 2.3447% | — |
| CSS parsing / stylesheet conversion | 578,580,082 | 1.9052% | 11 |
| Background resource completion, excluding measured children | 326,932,343 | 1.0765% | 381 |
| HTML networking task, excluding measured children | 318,087,630 | 1.0474% | 581 |
| Document layout coordination | 255,705,586 | 0.8420% | 730 |
| Frame setup / completion, excluding measured children | 214,158,477 | 0.7052% | 381 |
| HTML event-loop coordination, excluding tasks | 206,883,370 | 0.6812% | 1,133 |
| Frame preparation, excluding measured children | 196,606,469 | 0.6474% | 381 |
| HTML response decoding and navigation parsing | 183,705,630 | 0.6049% | 1 |
| Viewport relayout coordination | 179,713,859 | 0.5918% | 10 |
| Normal flow layout | 168,403,145 | 0.5545% | 13 |
| Process startup before/between instrumented roots | 163,553,915 | 0.5386% | — |
| Layout tree construction | 154,406,446 | 0.5084% | 11 |
| HTML rendering task, excluding measured children | 151,188,189 | 0.4978% | 353 |
| Native bitmap setup/finalization outside V frame | 143,846,137 | 0.4737% | 381 |
| Native replay wrapper/checkpoints, remaining work | 118,680,476 | 0.3908% | 381 |
| Paint command recording | 117,351,047 | 0.3864% | 18 |
| Apply JavaScript document state | 100,531,279 | 0.3310% | 758 |
| JavaScript runtime setup, excluding measured children | 81,032,450 | 0.2668% | 1 |
| Initial resource preload planning/installation | 67,292,367 | 0.2216% | 1 |
| Native layer publication and transactions | 63,023,316 | 0.2075% | 381 |
| Browser chrome | 58,914,959 | 0.1940% | 388 |
| Document installation, including HTML/navigation work | 58,025,428 | 0.1911% | 1 |
| HTML rendering opportunity scheduling | 39,824,274 | 0.1311% | 381 |
| Animation driver | 36,247,412 | 0.1194% | 381 |
| Other layout geometry | 34,921,258 | 0.1150% | 13 |
| Other HTML tasks | 33,812,375 | 0.1113% | 178 |
| Native frame graphics-context setup | 29,400,838 | 0.0968% | 381 |
| PNG encoding | 18,223,797 | 0.0600% | 1 |
| Separately traced style computation / interpolation | 8,244,181 | 0.0271% | 29 |
| HTML posted-message tasks | 6,072,584 | 0.0200% | 17 |
| Document snapshot | 5,882,975 | 0.0194% | 1 |
| Relative-position offsets | 2,277,575 | 0.0075% | 13 |
| HTML timer tasks | 803,254 | 0.0026% | 5 |
| Snapshot pixel conversion | 48,279 | 0.0002% | 1 |
| **Total** | **30,368,705,509** | **100%** | |

All 41 rows sum exactly: **29,656,636,178 root-process instructions plus
712,069,331 coalition/endpoint remainder equals 30,368,705,509**. Native bitmap
and presentation rows exclude V frame children; they do not duplicate the 6.84B
raster count. Inclusive counts overlap and must not be added. See the
[full CSV](performance/chatgpt-load-stages-refined-traced-20261106.csv) and
[JSON](performance/chatgpt-load-stages-refined-traced-20261106.json).

Scope remains exclusive-coalition creation through encoded document PNG, using
the original SOCKS fixture and scripts, private profiles/caches, 1024×768 viewport,
scale two and unfocused five-second settle. No new live download is made.
OS filesystem/shader caches are retained; GPU execution and outside-coalition
services are excluded. Process scopes include concurrent threads and tracer
work. The residual includes startup, native platform/event-loop and concurrent
activity outside measured scopes. These are CPU instructions, not network wait
or isolated navigation/rendering time.

The canonical executable SHA-256 is
`2108b479b0b4af86534077ae60bb8e7851ec19c4c1c8f76c58432d07d827d452`.
The shared worker publishes a **single C unit with explicit V `-prod`**, with
**C O2, full LTO and inline threshold 75** in its sealed compiler command.
This differs from the previous parallel build/source conditions. These counts
are not an optimization comparison or a rescaling of the prior 29.915B table.
The untraced reference is **28,957,081,479 instructions**; traced/untraced frame
checkpoints are **381/425**. No normalization or calibrated tracer-overhead claim
is made.

The receipt begins at `ae97a4d456afa662af57b87005d7192d5ba2d0d6`, verifies at
`aac02463bfd1d01227cbddf0c00831e1789639dd` and records after-build head
`bc97e794141d0df8d2769992db2b2fc0bb9ba18d`. All three aggregate build-input hashes
are identical. The source commit occurs after the verified-head metadata read;
all 17 focused source/test blobs match the after-build head exactly. SHA-verified
sealed preprocessed compiler input supplies excerpts of the native finally
wrappers, scalar ABI and HTML task/loop functions. Actual events prove all new
required paths execute. The latest completed matching bundle is reused under a
nonblocking shared publication lease, released after capture. No extra build
request or app/source-tree copy is made.

All four captures (traced Vox, two Brave references, untraced Vox) pass bootstrap,
complete content/button identity, unchanged per-engine pixels and normal exits.
Executable/native-library/resource/tool identities remain stable. Per-engine
stability does not imply cross-browser pixel equality. The generic driver mixes
traced/untraced variants and exits one for the unmet Brave threshold; its summary
is retained without acceptance interpretation. The diagnostic controller and
guard exit zero over **47.38 seconds**, peaking at **2,057,682,944 sampled RSS
bytes** under 12 GiB and adopting 14 process identities without error. One-minute
host load spans **7.10–8.92 on 18 CPUs**.

All **36 final focused jobs** pass: twelve compilations and twenty-four executions,
with **336 authenticated test-function calls**, across ordinary GC, no GC,
poisoned preallocation and address/undefined-behavior sanitizers, with tracing
both on and off. Tests cover native token/JavaScript restoration, worker
exclusion, callback nesting, early returns, Objective-C exceptions, callback
unregistration during a live scope, existing frame/capture/scale ownership,
navigation origin/readiness, initial image preload and HTML task ordering,
pausing, step-one callbacks and VM generation. Every final trace is balanced,
PID-owned and monotonic. The focused controller and guard exit zero over
**299.07 seconds**, peaking at **9,083,551,744 sampled RSS bytes** under 12 GiB;
runtime guards use 3 GiB.

The first focused attempt crashes in PNG decoding under the harness's unbounded
preallocation `v_realloc`. Starting the staged compiler from the repository root
selects the wrong builtin runtime. The corrected harness compiles from the
staged compiler directory, sets `VEXE` explicitly and verifies bounded copy code
in generated C before each preallocation/sanitizer execution. No engine allocator
change is made. The original failed source, C, stack, preceding successful jobs
and exit 139 are retained without whole-run pass credit. Final checks use the
bounded production-compatible allocator. Earlier results retain their original
compiler setup and are not silently relabeled.

The first finalizer expects an unparenthesized shift; V emits casts/parentheses.
That failure is retained, the predicate is corrected against sealed C, and the
finalizer succeeds without rerunning any browser capture. Independent parsing
reproduces every row and the exact endpoint; every published LF CSV row matches
JSON, while raw archived exports keep their original bytes. The
[focused receipt](performance/chatgpt-load-stages-refined-focused-20261106.json),
[production diagnostic](performance/chatgpt-load-stages-refined-production-r1-diagnostic-20261106.json)
and [verification receipt](performance/chatgpt-load-stages-refined-verification-20261106.json)
link raw commands, logs, counters, original PNGs, guards, actual exits, compiled
runners and failures. **Optimization credit and broad-check carry remain zero;
the Brave target remains unmet.**


## Raster-phase budget and bounded tracing (2026-11-06)

Implementation `cbb5b5cff` partitions raster replay into stationary-cache
eligibility/lookup, viewport planning, tile setup, scroll-damage lookup, command
dispatch, final GPU/CPU canvas handling and storage/publication. It also measures
timer delivery, tab-frame coordination and native window initialization outside
the old document-frame scope. Boundaries are opt-in and retain the original
rendering/resource/script policy.

The **55-stage diagnostic totals 30,551,514,602 instructions**. The largest single
row is **paint-command dispatch: 5,652,377,055 (18.5011%) over 19 passes**. It
includes native drawing/grouping/culling and any unseparated native work called
there. Final canvas synchronization/closing layers adds **718,200,266 (2.3508%)**.
Together these two rows account for **6,370,577,321 instructions**. The trace has
478 frame callbacks; 19 command passes can include retry attempts and do not
mean 19 unique changed/presented frames. No displayed-FPS inference is made.

Viewport planning (1,004,650), tile setup (4,115,307), stationary eligibility
(25,241,181) and stationary lookup self work (52,706,927) are much smaller than
command dispatch on this workload. The additive raster sub-buckets, including
the remaining wrapper and blank/scroll/storage paths, sum to **6,861,063,859**.
These are subdivisions within the new capture, not a scaling of the preceding
6.84B lead. **JavaScript-related scopes total 8,755,929,487 (28.6596%)**. The
broader main residual is still **3,013,123,881 (9.8624%)** and remains explicitly
unattributed. It includes activity outside measured scopes, concurrent threads
and tracer overhead; it is not a pure native-platform or JS total.

| Stage (measured children subtracted) | Instructions | Share | Calls |
| --- | ---: | ---: | ---: |
| Paint-command dispatch and native drawing | 5,652,377,055 | 18.5011% | 19 |
| Async JavaScript module compilation, execution and bindings | 5,057,918,889 | 16.5554% | 288 |
| Document style updates | 4,407,764,122 | 14.4273% | 951 |
| Other JavaScript evaluation, callbacks and bindings | 3,698,010,598 | 12.1042% | 1,846 |
| Other browser startup / native event-loop work (residual) | 3,013,123,881 | 9.8624% | 1 |
| Absolutely positioned descendants | 2,253,985,838 | 7.3777% | 13 |
| GPU/CPU canvas synchronization and finalization | 718,200,266 | 2.3508% | 19 |
| Owned helpers + process/coalition endpoint remainder | 689,644,695 | 2.2573% | — |
| Platform timer delivery, excluding measured children | 649,471,499 | 2.1258% | 2,591 |
| CSS parsing / stylesheet conversion | 557,350,895 | 1.8243% | 11 |
| Background resource completion, excluding measured children | 315,923,271 | 1.0341% | 478 |
| HTML networking task, excluding measured children | 295,790,154 | 0.9682% | 581 |
| Document layout coordination | 235,812,623 | 0.7719% | 941 |
| Frame setup / completion, excluding measured children | 212,850,585 | 0.6967% | 478 |
| HTML response decoding and navigation parsing | 182,339,750 | 0.5968% | 1 |
| Frame preparation, excluding measured children | 178,526,636 | 0.5843% | 478 |
| Viewport relayout coordination | 177,980,238 | 0.5826% | 10 |
| Normal flow layout | 164,951,212 | 0.5399% | 13 |
| Stationary raster finalization | 164,835,158 | 0.5395% | 478 |
| Process startup before/between instrumented roots | 159,288,514 | 0.5214% | — |
| HTML rendering task, excluding measured children | 158,736,741 | 0.5196% | 459 |
| HTML event-loop coordination, excluding tasks | 153,008,187 | 0.5008% | 1,298 |
| Layout tree construction | 149,997,415 | 0.4910% | 11 |
| Document raster replay, caches, filters and compositing | 123,184,129 | 0.4032% | 478 |
| Paint command recording | 120,830,592 | 0.3955% | 21 |
| Native replay wrapper/checkpoints, remaining work | 110,329,746 | 0.3611% | 478 |
| Apply JavaScript document state | 78,556,300 | 0.2571% | 952 |
| Native window/context initialization | 72,334,986 | 0.2368% | 1 |
| Initial resource preload planning/installation | 66,934,910 | 0.2191% | 1 |
| Native bitmap setup/finalization outside V frame | 63,285,879 | 0.2071% | 478 |
| Scroll-raster lookup and damage setup | 61,917,536 | 0.2027% | 19 |
| JavaScript runtime setup, excluding measured children | 61,146,877 | 0.2001% | 1 |
| Document installation, including HTML/navigation work | 56,834,269 | 0.1860% | 1 |
| Browser chrome | 54,590,565 | 0.1787% | 486 |
| Native layer publication and transactions | 53,012,119 | 0.1735% | 478 |
| Stationary raster lookup, excluding eligibility | 52,706,927 | 0.1725% | 471 |
| Tab-frame coordination, excluding document frame | 48,979,058 | 0.1603% | 478 |
| Raster storage/retirement and deferred publication | 38,552,703 | 0.1262% | 19 |
| HTML rendering opportunity scheduling | 38,320,845 | 0.1254% | 478 |
| Other layout geometry | 33,016,198 | 0.1081% | 13 |
| Animation driver | 30,927,385 | 0.1012% | 478 |
| Other HTML tasks | 27,443,885 | 0.0898% | 236 |
| Stationary raster command eligibility | 25,241,181 | 0.0826% | 471 |
| Native frame graphics-context setup | 24,119,003 | 0.0789% | 478 |
| Raster-frame setup, excluding measured children | 18,550,597 | 0.0607% | 19 |
| PNG encoding | 18,202,177 | 0.0596% | 1 |
| Separately traced style computation / interpolation | 7,412,163 | 0.0243% | 29 |
| Document snapshot | 5,836,687 | 0.0191% | 1 |
| HTML posted-message tasks | 4,145,418 | 0.0136% | 18 |
| Raster tile/image-decode setup | 4,115,307 | 0.0135% | 19 |
| Relative-position offsets | 1,118,892 | 0.0037% | 13 |
| Viewport raster plan check/update | 1,004,650 | 0.0033% | 19 |
| HTML timer tasks | 550,118 | 0.0018% | 5 |
| Blank stationary-raster lookup | 378,350 | 0.0012% | 7 |
| Snapshot pixel conversion | 46,928 | 0.0002% | 1 |
| **Total** | **30,551,514,602** | **100%** | |

Every row reconciles: **29,861,869,907 process instructions plus 689,644,695
coalition/endpoint remainder equals 30,551,514,602**. Inclusive values overlap
and must not be added. See the [55-stage CSV](performance/chatgpt-raster-stages-traced-20261106.csv)
and [JSON](performance/chatgpt-raster-stages-traced-20261106.json). The GPU-labelled
row measures CPU instructions around canvas synchronization/finalization; actual
GPU execution remains excluded. Input-delivery instrumentation is present, but
this capture observes no entries in that path and assigns it no separate cost.

### Tracer ownership correction and focused verification

Adding the timer scope exposes a diagnostic allocation problem: V interpolation
for each record accumulates **77,826 arena bytes**, failing the existing unchanged
**<8,192-byte** cooperative-timer bound. The logger now sends PID, IDs, counter,
and explicit-length label bytes directly to C stdio. It makes no V-arena string
for a record, and the original bound passes with tracing on and off. This is a
tracer correction, not an engine instruction optimization. `uint` replaces an
initial deprecated `usize` spelling rejected by production preflight.

A new ownership case retires both allocation owners from nested timer callbacks
and checks callback ordering, payload readability and complete arena retirement.
The final selected checks compose **36 passing jobs from r4** with **47 isolation
jobs from r9**: **83 jobs, thirteen compilations and seventy fresh executions**.
Generated-C runner/dispatch authentication proves **108 original test functions
run once in each of four GC/storage modes and both tracing settings: 864 original
test-function executions**. Dispatcher helpers earn no extra test credit. Modes
are ordinary GC, no GC, poisoned preallocation and address/undefined-behavior
sanitizers. Every final trace has monotonic counters, balanced nesting and one
PID. The existing timer allocation threshold and all runtime caps stay unchanged.

The original combined native sanitizer process exceeds 3 GiB. A tab-only process,
then half of its cases in one process, also exceed that cap. The final sanitizer
route runs all **23 tab cases individually**, in both trace settings, using one
compiled dispatcher that calls the unchanged canonical test bodies. Generated
main calls only that dispatcher, its body contains exactly all 23 original calls,
and each process logs its selected case's start/end. Every isolated execution
passes, with maximum sampled RSS **1,067,466,752 bytes**, below 3 GiB. This proves
per-case sanitizer coverage; it does not claim the earlier combined batches fit
within the cap or establish aggregate leak freedom across those batches.

All partial attempts remain retained: initial fixture mutability compilation
errors; the original arena-bound failure; the combined/tab/half-tab guard kills;
a wrong case-count preflight; and dispatcher preparation that explicitly included
disabled GG or Linux files. The final route makes the canonical tab test the
primary source and supplies only the dispatch fixture as an additional input,
letting V apply its normal platform/feature selection. No test body is copied,
modified, skipped or replaced with a stub. The final source hashes are identical
across the composed r4/r9 selections. The original failed controller exits remain
visible and are not presented as whole-run passes.

### Raster capture identity and limits

The latest completed matching canonical bundle has executable SHA-256
`e843423715b8f606d48616c9038b79f335cfb34cb1fa06d61ca105755598495b`, using a
single C unit and explicit V `-prod`; the sealed compiler command records O2,
full LTO and inline threshold 75. Before/verified heads are
`6e1874edca549e0dc9981387454ea7159a389365`; after-build head is
`b443fb926a3e4d67c7ba5cdce64cf3ba8e0db4fc`. Aggregate build-input hashes match.
The raster/logger source is captured before its final Git commit while the last
sanitizer cases finish. All nine captured implementation source files match the
final tested/committed bytes exactly. SHA-verified sealed preprocessed compiler
input contains the C logger and raster/timer/tab boundaries, and actual events
prove their execution. Receipt-head timing alone is not claimed as source proof.

All four captures (traced Vox, two Brave references, untraced Vox) pass bootstrap,
complete content/button identity, unchanged per-engine pixels and normal exits.
App/native-library/tool/fixture identities stay fixed under a nonblocking shared
publication lease, released afterward. No app/source-tree copy or extra build
request is made. The untraced reference counts **28,631,574,024 instructions**;
traced/untraced frame checkpoints are **478/479**. Differences do not calibrate
tracer overhead or establish engine savings. Instrumentation, scheduling and
other shared source/build changes prevent causal comparison with older captures.

The original frozen SOCKS archive, original author scripts, fresh private profiles
and caches, 1024×768 viewport, scale two, unfocused five-second settle and PNG
endpoint remain unchanged. No new live download is made. Scope includes startup,
window setup, audit/capture work and settling through encoded PNG, with existing
per-engine delivery/teardown qualifications. OS filesystem/shader caches remain
retained. Process intervals include concurrent threads and logging; external
services and GPU execution remain excluded. Counter totals describe CPU work,
not elapsed network waiting time, isolated VM cost, rendering time or scrolling.

The production controller and memory guard exit zero over **40.14 seconds**,
peaking at **2,052,489,216 sampled RSS bytes** under 12 GiB and adopting 14 process
identities without an error. Host one-minute load is **4.22–4.42 on 18 CPUs**.
The generic comparison driver mixes instrumented/uninstrumented variants and
returns one for the unmet Brave threshold; its raw result gets no acceptance
interpretation. The independent finalizer authenticates all source/runner groups,
raw logs, counters, PNGs, guards, actual exits and exact additive endpoints.
The [focused receipt](performance/chatgpt-raster-stages-focused-20261106.json),
[production diagnostic](performance/chatgpt-raster-stages-production-r1-diagnostic-20261106.json)
and [verification receipt](performance/chatgpt-raster-stages-verification-20261106.json)
retain those artifacts and every failed development attempt. **Optimization credit
and broad-check carry remain zero; the 5%-below-Brave target remains unmet.**

## 20B target, paint boundaries and transparent picture-cache experiment (2026-11-06)

The requested target is now **20,000,000,000 instructions** for the existing frozen ChatGPT launch-through-encoded-document-PNG workload. It remains unmet. This experiment uses the original SOCKS capture and author scripts, private profiles, 1024×768 viewport at scale 2, five-second unfocused settle, unchanged content audits and per-engine pixel references. No new live download occurred.

The pinned production executable is `86088fc0d93210cfdd8dcf4a60bed2a686d469fc1f68e4fd774a36867072c706` (single C unit, V `-prod`, existing O2/full-LTO configuration). Its native picture-cache prototype is compared with its own uncached path; all other code and libraries stay identical. The final opt-in policy is a later change and is verified separately by native tests.

| Untraced variant | Instructions, all four retained trials | Median |
| --- | --- | ---: |
| Uncached control | 28,370,885,450, 28,625,179,310, 28,244,585,034, 28,213,601,111 | 28,307,735,242 |
| Picture-cache prototype | 28,384,084,156, 28,093,519,327, 28,391,441,464, 28,272,716,090 | 28,328,400,123 |

The candidate median is **0.0730% higher**. The conservative separation is **-177,840,353 instructions**; the ranges overlap. Credit and broad-check carry remain **zero**, so no new broad checkpoint is due. The uncached control median is still **8,307,735,242 instructions above 20B**. All 20 diagnostic/matched browser captures pass bootstrap, complete content identity, exact retained pixels and normal browser exits. Both comparison drivers return 1 for the unmet Brave target; their successful capture wrappers/controller return 0. Four candidate trials do not constitute seven-pair acceptance.

`ee1be20e6` caches only successfully completed transparent picture rasters before current-backdrop composition. Its key owns serialized paint bytes and all raster geometry; exact equality, bounded entries/storage, padded rows, image mutations and release are checked. The production diagnostic records actual reuse. The page count provides no instruction gain, so `dbc3f5400` makes it **opt-in** with `VOX_ENABLE_PICTURE_RASTER_CACHE=1`; it is not an accepted default optimization.

`3a2f05b8c` independently fixes a sanitizer-detected NaN/out-of-range height conversion before raster-grid arithmetic. Its 22 valid/invalid native cases pass in both cache/control modes. Final cache checks pass ASan/UBSan: two vector/scalar snapshot unit modes, 48 exact current-backdrop/grid/phase/image/mutation scenes, 144 existing compositor pictures, 22 extent cases and 44 deferred-layer ownership/failure scenes. The later opt-in/default bypass checks also pass. Two nonblocking publication leases launch no runtime; a subsequent available-bundle check passes with library hashes verified before/after. No app or library copy is used.

`52223dfd4` adds separate paint-leaf, grouped-operation and compositor-transition scopes. Enabled checks caught repeated V environment-string allocations; the flag lookup now borrows the native environment value and preserves dynamic unset/empty/nonempty behavior. All 24 final diagnostic check jobs pass across four GC/storage modes with tracing enabled/disabled, including poisoned preallocation and ASan/UBSan. Failed fixture/driver/link attempts and the sanitizer finding remain archived.

The existing wall-time leaf lead includes a transition before the command; it cannot assign that cost to a rectangle. The existing GPU deferred-layer experiment produces no actual GPU layer composites, while the retained-tile experiment has misses but no cache hits. Both retain exact page pixels and receive no performance credit.

The following **63-row additive table** is the traced prototype candidate, totaling **28,828,843,071 instructions**, rather than the untraced median. JavaScript module completion plus JS execution/bindings totals **8,925,433,977**. Nested native work is subtracted from its JS parent. Tracing and concurrent-thread work remain in these process-counter intervals; inclusive columns overlap and must not be added. The process/coalition endpoint remainder is explicitly unassigned. No counts are scaled to 29B or to the untraced median.

| Stage | Calls | Exclusive instructions | Share | Inclusive instructions |
| --- | ---: | ---: | ---: | ---: |
| `javascript_module_completion` | 289 | 5,254,105,972 | 18.2252% | 8,177,646,590 |
| `style_update` | 286 | 3,724,352,503 | 12.9188% | 3,736,528,036 |
| `javascript_execution_and_bindings` | 1,757 | 3,671,328,005 | 12.7349% | 5,013,175,085 |
| `browser_main` | 1 | 2,843,623,225 | 9.8638% | 27,921,765,660 |
| `paint_layer_transition` | 145 | 2,618,300,810 | 9.0822% | 2,618,300,810 |
| `absolute_positioned_layout` | 13 | 2,276,223,094 | 7.8956% | 2,276,223,094 |
| `coalition_endpoint_remainder` | 0 | 728,289,869 | 2.5263% | — |
| `gpu_frame_finalization` | 13 | 686,586,669 | 2.3816% | 686,586,669 |
| `paint_leaf_text` | 290 | 644,663,158 | 2.2362% | 644,663,158 |
| `paint_leaf_shadow` | 35 | 578,060,348 | 2.0051% | 578,060,348 |
| `platform_timer_delivery` | 1,748 | 577,621,161 | 2.0036% | 11,554,501,259 |
| `css_parsing` | 11 | 560,997,153 | 1.9460% | 560,997,153 |
| `paint_leaf_fill` | 204 | 552,110,960 | 1.9151% | 552,110,960 |
| `paint_leaf_border` | 97 | 494,629,487 | 1.7157% | 494,629,487 |
| `paint_leaf_svg` | 198 | 391,291,293 | 1.3573% | 391,291,293 |
| `html_networking_task` | 581 | 284,787,206 | 0.9879% | 8,522,746,089 |
| `background_resource_completion` | 163 | 284,007,402 | 0.9852% | 4,562,608,316 |
| `paint_command_dispatch` | 13 | 220,675,465 | 0.7655% | 5,665,598,870 |
| `viewport_relayout` | 10 | 190,557,172 | 0.6610% | 3,672,786,493 |
| `navigation_html_parsing` | 1 | 182,963,339 | 0.6347% | 182,963,339 |
| `document_layout` | 275 | 178,069,563 | 0.6177% | 4,326,969,193 |
| `flow_layout` | 13 | 168,701,827 | 0.5852% | 168,701,827 |
| `paint_leaf_effect_end` | 44 | 164,168,500 | 0.5695% | 164,168,500 |
| `unscoped_process` | 0 | 160,144,121 | 0.5555% | — |
| `layout_tree_construction` | 11 | 156,007,587 | 0.5412% | 156,007,587 |
| `html_event_loop` | 880 | 115,225,829 | 0.3997% | 10,971,997,361 |
| `paint_command_recording` | 15 | 112,100,222 | 0.3888% | 112,100,222 |
| `stationary_raster_finish` | 163 | 89,805,546 | 0.3115% | 89,805,546 |
| `html_rendering_task` | 126 | 75,825,989 | 0.2630% | 2,226,941,642 |
| `native_window_initialization` | 2 | 72,148,594 | 0.2503% | 72,148,594 |
| `initial_resource_preload` | 1 | 68,754,198 | 0.2385% | 371,376,525 |
| `frame` | 163 | 68,341,810 | 0.2371% | 13,359,637,917 |
| `frame_preparation` | 163 | 66,520,678 | 0.2307% | 6,638,887,734 |
| `script_runtime_setup` | 1 | 61,076,604 | 0.2119% | 1,077,705,314 |
| `document_install` | 1 | 57,832,469 | 0.2006% | 2,961,716,615 |
| `script_state_replay` | 322 | 46,910,016 | 0.1627% | 1,588,401,167 |
| `native_raster_replay` | 163 | 37,195,085 | 0.1290% | 6,589,935,959 |
| `layout_geometry` | 13 | 33,608,278 | 0.1166% | 2,479,690,449 |
| `browser_chrome` | 174 | 30,457,227 | 0.1056% | 30,457,227 |
| `scroll_raster_probe` | 13 | 30,397,496 | 0.1054% | 30,397,496 |
| `raster_frame_commit` | 13 | 29,936,686 | 0.1038% | 31,290,374 |
| `native_frame_bitmap` | 163 | 29,129,027 | 0.1010% | 13,478,170,984 |
| `native_document_replay` | 163 | 27,176,926 | 0.0943% | 6,625,717,494 |
| `native_frame_presentation` | 163 | 22,342,932 | 0.0775% | 13,500,513,916 |
| `stationary_raster_probe` | 156 | 19,016,506 | 0.0660% | 27,763,992 |
| `png_encoding` | 1 | 18,223,809 | 0.0632% | — |
| `html_other_task` | 149 | 17,973,505 | 0.0623% | 81,590,594 |
| `browser_tab_frame` | 163 | 17,331,420 | 0.0601% | 13,376,969,337 |
| `raster_frame_setup` | 13 | 16,747,934 | 0.0581% | 50,947,041 |
| `html_rendering_opportunity` | 163 | 14,391,229 | 0.0499% | 14,391,229 |
| `animation_driver` | 163 | 13,609,262 | 0.0472% | 13,609,262 |
| `stationary_raster_eligibility` | 156 | 8,747,486 | 0.0303% | 8,747,486 |
| `native_frame_context` | 163 | 8,604,609 | 0.0298% | 8,604,609 |
| `style_computation` | 29 | 7,547,827 | 0.0262% | 7,547,827 |
| `capture_snapshot` | 1 | 5,895,587 | 0.0205% | — |
| `html_posted_message_task` | 18 | 4,239,431 | 0.0147% | 22,954,742 |
| `raster_tile_setup` | 13 | 3,122,068 | 0.0108% | 3,122,068 |
| `paint_leaf_effect_begin` | 44 | 3,052,537 | 0.0106% | 3,052,537 |
| `relative_positioned_layout` | 13 | 1,157,250 | 0.0040% | 1,157,250 |
| `stationary_blank_probe` | 7 | 748,382 | 0.0026% | 748,382 |
| `viewport_raster_plan` | 13 | 679,543 | 0.0024% | 679,543 |
| `html_timer_task` | 7 | 654,906 | 0.0023% | 2,698,020 |
| `capture_conversion` | 1 | 48,279 | 0.0002% | — |
| **Total (exclusive)** | | **28,828,843,071** | **100%** | |

The [verification receipt](performance/chatgpt-picture-cache-verification-20261106.json) links every authenticated archive, exact raw instruction count, command, guard, PNG, source witness, host condition and actual exit. The [candidate table](performance/chatgpt-picture-cache-candidate-stages-20261106.csv) and [control table](performance/chatgpt-picture-cache-control-stages-20261106.csv) are machine-readable. **The 20B target and the original 5%-below-Brave target remain open.**

## Lazy Wasm module lexer toward 20B (2026-11-06)

`c43317438` lazily initializes the pinned es-module-lexer 1.7.0 Wasm implementation when a specifier actually needs lexing. Keyword-free scripts initialize neither lexer. The original asm build remains available with `VOX_RETAIN_ASM_MODULE_LEXER=1` and is the fallback when Wasm is unavailable or initialization fails. The module declarations, linking, live bindings, cycles, author-script bytes and native JavaScriptCore backend remain unchanged.

The Wasm implementation reuses the exact strict string-literal decoder from the retained asm distribution. Its upstream eval-based decoder did not preserve every existing escape/error behavior; the failed candidate and its module/import-map errors are retained. Native Wasm constructors and instance/memory/global accessors are captured before author replacement. The private fixed-payload decoder adds no global Buffer/atob dependency. No runtime network request is added. The npm archive integrity, matching original asm bytes/license and pinned Wasm hash are recorded.

All **293 captured JavaScript responses (3,610,641 bytes)** produce byte-identical rewritten output in the actual native Runtime. These include archived resources outside any particular page execution path, so their component totals are not a page attribution. The separate fresh system-JSC CLI lexer comparison also has identical structural output.

| Native rewrite component, browser warm-up 10,000 | asm median | Wasm median | Reduction |
| --- | ---: | ---: | ---: |
| Factory creation | 7,563,185 | 7,568,128 | -0.0654% |
| First corpus rewrite, including lazy initialization | 11,812,075,210 | 5,844,158,200 | 50.5239% |
| Five warm corpus rewrites | 58,926,864,320 | 28,879,633,612 | 50.9907% |

The factory/cold/warm intervals exclude Runtime construction and corpus reads; they include V/JS conversion, the existing keyword filter, strict decoding, rewriting, and concurrent process-thread work. Factory construction slightly regresses and is retained. The system-default-JIT cohort, original CLI lead, oracles, checksums and all guarded processes remain archived. No component result receives whole-page credit.

Final focused selections pass **32 guarded jobs / 276 test-function executions**: normal GC, no GC, poisoned preallocation and ASan/UBSan, each with Wasm, retained asm and engine-disabled Wasm. They cover lazy initialization, escaped/invalid literals, unavailable/rejected Wasm, replaced constructors/accessors, linear-memory growth, native import maps/cycles/top-level-await, concurrent native transport, classic dynamic imports and module/classic worker ownership.

`2aae223d7` corrects the worker retention fixture: its receiving sender Runtime was itself created in the scratch arena that the test deliberately retired. Both the Wasm and retained-asm controls faulted on that fixture. The receiving Runtime now shares the persistent fixture lifetime; the agent payloads still cross both retired scratch arenas and every ownership assertion remains. Two earlier fixture/driver compile errors, disabled-Wasm fixture assumptions and the decoder mismatch are also retained.

| Untraced frozen-page variant | All four retained instruction counts | Median |
| --- | --- | ---: |
| Retained asm control | 28,175,907,519, 27,819,624,822, 27,686,796,850, 28,398,629,584 | 27,997,766,170 |
| Lazy Wasm candidate | 27,685,872,840, 27,587,051,242, 27,785,065,572, 26,840,437,789 | 27,636,462,041 |

The page median is **1.2905% lower**, but the conservative separation is **-98,268,722 instructions**, so the observed ranges overlap. Page credit, broad carry and cadence reset remain **zero**; no new 5M checkpoint is due. All **20** diagnostic/matched captures pass complete content/bootstrap identity, unchanged pixel references and normal browser exits. Separate candidate markers prove Wasm consumption without fallback, while control markers prove actual asm execution. The comparison drivers return 1 for the failed Brave threshold; guarded capture/controller wrappers return 0. Four candidate/control pairs are diagnostic, below seven-pair acceptance.

The measured production executable is `03bdf80d7cdd730a593b9a840cd086ddf35771bdf7a6cdd8f82a2f43ec44f41a` with its single-unit V `-prod` build receipt and pinned native libraries. The original SOCKS capture, five-second unfocused settle, viewport 1024×768 at scale 2, fresh profiles and encoded-document-PNG endpoint are unchanged. OS filesystem/shader caches remain warm; GPU work and outside-coalition services remain excluded. Host load and frame/checkpoint counts are retained in the raw logs rather than normalized away.

The candidate median remains **7,636,462,041 instructions above the 20B target**. This later cohort does not retroactively alter the preceding 63-row table, which belongs to its separately pinned instrumented executable. The [verification receipt](performance/chatgpt-wasm-lexer-verification-20261106.json) links every counter, source witness, PNG, guard, failure and authenticated archive. **Both the 20B goal and the original 5%-below-Brave goal remain unmet.**

## JIT warm-up retune with Wasm lexing (2026-11-06)

An unchanged production executable tests baseline JIT warm-up 500 against the current 10,000 default, with the new Wasm lexer active in both variants. Separate native option dumps confirm the actual thresholds; both diagnostic markers confirm Wasm consumption without fallback. This is a parameter experiment, with **no source change**.

| Warm-up | All four retained launch-through-PNG instruction counts | Median |
| --- | --- | ---: |
| 10,000 control | 27,556,826,297, 27,523,486,496, 28,078,183,661, 27,902,188,569 | 27,729,507,433 |
| 500 candidate | 27,106,339,036, 27,335,635,957, 28,188,922,531, 28,138,988,313 | 27,737,312,135 |

The candidate median is **0.0281% higher**. The conservative separation is **-665,436,035 instructions**, so the observed ranges overlap. Keep the 10,000 default; page savings credit and broad cadence stay zero. All 20 diagnostic/matched captures pass the complete content/bootstrap audit, exact unchanged pixel references and normal browser exits. Four control/candidate pairs are diagnostic, below acceptance requirements. The Brave threshold and 20B goal remain unmet.

Executable `ee6ae85297215e158de7326a57b72649c0aaf0706a6cf0dee90c1e7de4ed9563` uses the retained single-unit V `-prod` build. One nonblocking shared publication lease pins the canonical bundle/native libraries throughout. The original one-time SOCKS fixture, author scripts, private profiles/caches, five-second unfocused settle and 1024×768 scale-two document capture remain unchanged. OS filesystem/shader caches are retained; GPU work/outside-coalition services are excluded. Native option dumps occur only in the separate diagnostic. All counters, host loads, scripts, guards, identity proofs, audits and PNGs are preserved by the [verification receipt](performance/chatgpt-jit-retune-verification-20261106.json).

## Native UTF-16 module-source copy toward 20B (2026-11-06)

`c8ae81d78` replaces the Wasm lexer embedding's per-character JavaScript copy with a private JavaScriptCore UTF-16 array and a captured native typed-array setter. The temporary array owns its bytes and does not escape to author code. NULs and lone surrogates remain exact; the setter is captured before author replacement and fresh views follow Wasm memory growth. The original JavaScript loop remains the fallback and the `VOX_RETAIN_JS_MODULE_LEXER_COPY=1` control. The pinned vendor distributions and author scripts are unchanged.

The first direct-pointer prototype failed: JSC withholds the movable backing store of Wasm memory. Both failed runs, their source witnesses and the diagnostic refinement are retained. The final implementation never borrows that pointer. Thread-local diagnostic state uses `VOX_NATIVE_STATE` for native-header splitting.

All **293 archived JavaScript bodies (3,610,641 bytes)** rewrite identically against the retained JavaScript-copy oracle in the actual native Runtime. Four alternating observations per variant use the browser's warm-up 10,000, production preallocation, V `-prod` and C O2. Runtime creation and corpus reads are outside the measured factory/cold/warm intervals; conversion, lexical prefiltering, rewriting and concurrent process-thread work remain inside. The corpus includes resources outside a given page execution path and uses a mock resolver; its totals are not a page attribution.

| Rewrite component | JavaScript-copy median instructions | Native-copy median instructions | Reduction |
| --- | ---: | ---: | ---: |
| Factory construction | 7,789,049 | 7,785,712 | 0.0428% |
| First corpus rewrite, including lazy initialization | 5,843,913,989 | 3,514,091,132 | 39.8675% |
| Five warm corpus rewrites | 28,886,858,176 | 17,218,819,290 | 40.3922% |

Final focused validation passes **40 guarded jobs / 432 test-function executions** across normal GC, no GC, poisoned preallocation and address/undefined-behavior sanitizers. Each mode exercises native copy, retained JavaScript copy, retained asm lexer and disabled Wasm. Checks include code-unit preservation, independent arrays, author-hook rejection, memory growth, replaced intrinsics, full module linking/import maps/live bindings/top-level await, concurrent transport and actual module/classic worker lifetimes.

| Untraced frozen-page variant | All four retained launch-through-PNG instruction counts | Median |
| --- | --- | ---: |
| JavaScript-copy control | 27,583,250,124, 27,501,381,217, 27,223,317,847, 26,782,297,176 | 27,362,349,532 |
| Native-copy candidate | 27,537,747,469, 27,130,764,990, 27,521,736,122, 27,104,388,411 | 27,326,250,556 |

The observed median falls **0.1319%**, but conservative separation is **-755,450,293 instructions**: the ranges overlap. Page credit and broad carry remain zero, with no new 5M broad checkpoint. Every one of the **20** diagnostic/matched captures passes JavaScriptCore bootstrap, complete content/button identity, exact unchanged per-engine pixel references and normal browser exits. Separate diagnostics prove both variants consume Wasm and only the candidate executes native copies. Four candidate/control pairs remain below seven-pair acceptance.

Executable `46a1582b0e9154230c9da4467b441322cb5d2aeae8185676441e8922a296256a` and native libraries stay pinned under one nonblocking shared publication lease, using the completed single-unit V `-prod` receipt. One shared build fails source sealing because repository inputs changed and is not used; the completed successor contains the final native helper. The original one-time SOCKS capture and author scripts, fresh private profiles/caches, 1024×768 scale-two viewport and five-second unfocused settle remain unchanged. Counts run from exclusive coalition creation through encoded document PNG; OS filesystem/shader caches remain retained, and GPU work/outside-coalition services remain excluded. Host load, raw counters and all actual exits are retained. Capture/controller guards exit zero; the underlying comparison drivers return 1 for the unmet Brave threshold.

The candidate median remains **7,326,250,556 instructions above 20B**. This cohort does not revise earlier instrumented stage tables or credit the component saving to the page. The [verification receipt](performance/chatgpt-lexer-copy-verification-20261106.json) links all source, command, counter, PNG, guard, failure and authenticated archive evidence. **The 20B target and original 5%-below-Brave target remain unmet.**

## Sampled native JavaScript callbacks toward 20B (2026-11-06)

Commits `56f5eb9d0` and `4e6d0b77f` add opt-in per-binding callback diagnostics and a non-destructive report at the capture-audit boundary. Ordinary runs create no diagnostic records. Registration stacks identify anonymous bindings without reading author values; native symbol offsets are validated against the executable image. The final code passes **24 guarded jobs / 148 test-function executions** across ordinary GC, no GC, poisoned preallocation and address/undefined-behavior sanitizers, with diagnostics both disabled and enabled. Earlier 88 passing executions remain retained.

One production diagnostic passes bootstrap, complete content/button identity, normal exit and exact unchanged pixels against the original one-time SOCKS capture. It records **185,737 callbacks and 2,950 inclusive instruction samples**. Samples cover the first call and each 64th call, and reporting follows encoded PNG and the content audit.

| Binding | Exact calls at diagnostic capture | Sampled calls | Inclusive instructions in those samples |
| --- | ---: | ---: | ---: |
| __ladybirdSerializeURLText | 46,629 | 729 | 36,929,659 |
| __ladybirdElementQuery | 25,058 | 392 | 31,277,900 |
| __ladybirdRootDocumentOwner | 51,133 | 799 | 27,942,649 |
| __ladybirdDOMTreeVersion | 49,860 | 780 | 23,348,269 |
| querySelectorAll | 799 | 13 | 3,194,580 |
| querySelector | 205 | 4 | 1,788,713 |

**These instruction samples are not an additive breakdown of the page.** Nested callbacks overlap, process threads run concurrently, systematic sampling can alias phases, and counter reads have an observed floor around 15,000 instructions. Multiplying sample means by call counts would therefore overstate costs. Exact call frequencies identify leads; no sample receives optimization credit or changes the retained stage table.

The rejected generic JSON encoder prototype, poisoned-memory failure and corrected manual report encoding remain archived. The first production preflight used the wrong Mach-O header symbol and launched no browser; the corrected diagnostic uses `__mh_execute_header`. All archives are rehashed and decompressed entry by entry. The [verification receipt](performance/chatgpt-host-callbacks-verification-20261106.json) links focused checks, source witnesses, failures and the pinned production report. The **20B target remains unmet**.

## Bounded href serialization cache toward 20B (2026-11-06)

Commit `74e3ff826` keeps successful native href serialization in a realm-private JavaScript Map keyed by the exact primitive input string and raw base. Each hit still performs String conversion, live document ownership, current URL-constructor identity and original href-getter authentication. Foreign ownership, invalid results, author overrides and oversized values retain the ordinary path. Captured Map intrinsics resist author replacement.

The cache admits at most 256 entries and 262,144 logical UTF-16 code units across keys, bases and results. Input/base limits are 2,048 units and result limit 4,096. These limits bound retained logical text, not the physical JavaScript heap. When full, the cache preserves admitted entries; changing a key's base only replaces its entry if the same budget still fits. Runtime close releases the realm. `VOX_RETAIN_UNCACHED_HREF_TEXT=1` retains the uncached control.

The initial FIFO prototype improves captured-link repetition but regresses the 320-link overflow component by about 39%. It is retained and receives no credit. The admission policy removes that cyclic eviction behavior. Four alternating component observations per variant use an actual native Runtime and the 108 hrefs extracted from the original archived HTML; setup is outside the cold/warm retired-instruction intervals.

| Component | Uncached median instructions | Cached median instructions | Reduction |
| --- | ---: | ---: | ---: |
| 108 captured hrefs, first read | 6,276,320 | 6,383,137 | -1.7019% |
| 108 captured hrefs, repeated reads | 1,179,693,856 | 672,084,173 | 43.0289% |
| 320 distinct hrefs, first read | 15,368,597 | 17,113,100 | -11.3511% |
| 320 distinct hrefs, repeated reads | 667,698,810 | 402,928,198 | 39.6542% |
| One bypassed 2,049-unit href, first read | 2,182,715 | 2,069,990 | 5.1644% |
| One bypassed 2,049-unit href, repeated reads | 3,158,712,344 | 3,163,301,878 | -0.1453% |

All **24 focused guarded jobs / 232 test-function executions** pass across normal GC, no GC, poisoned preallocation and address/undefined-behavior sanitizers, with cache and diagnostics controls exercised. Coverage includes live adoption/reentrant ownership, pending edits, raw-base changes, constructor/getter replacement, String conversion hooks, native URL semantics, saturation, logical bounds, oversized bypasses, independent runtimes and close. The bootstrap-order dependency `9fd90822a` initializes shared intrinsics before this bootstrap; its regression test is included. The initial mock-coercion error, old-order bootstrap failures, debug-only logger, component pointer typo and native-test filename typo are preserved. The temporary logger was removed after identifying the bootstrap dependency.

Separate production diagnostics reduce native URL serializations from **46,629** to **1,852** and show a cache-hit marker only in the enabled variant. The first preflight misses the generated string declaration prefix and launches no browsers; the corrected preflight verifies the exact final JavaScript bytes against the sealed compiled string table. No reference or tolerance changes occur.

| Unprofiled frozen-page variant | All four retained launch-through-PNG instructions | Median |
| --- | --- | ---: |
| Uncached control | 27,097,178,160, 27,805,314,565, 27,810,399,045, 27,662,399,690 | 27,733,857,128 |
| Bounded-cache candidate | 26,347,498,738, 26,671,218,189, 26,177,107,040, 26,571,222,056 | 26,459,360,397 |

The observed median falls **4.5955%**; conservative observed separation is **425,959,971 instructions**. The observed four-pair reduction is separated across the retained ranges. This crosses the 5M checkpoint: all **47 broad jobs pass**, including screenshot/selection/live image and SVG mutations, native paint checks and exact 100-fixture AST comparisons in both GC modes. Broad carry resets to zero.

All **20** diagnostic/matched captures pass JavaScriptCore bootstrap, complete content/button identity, unchanged exact per-engine reference pixels and normal browser/kernel exits. Executable `f65412afd9dddae25023cc25814192b75379842d59c9f7727c26dd3e32ef6cbe` and libraries stay pinned under a shared publication lease using the latest completed single-C-unit V `-prod` bundle; no separate build is queued. The original one-time SOCKS fixture/scripts, fresh private profiles/caches, 1024×768 scale two and five-second unfocused settle remain unchanged. The scope runs from exclusive coalition creation through encoded document PNG, including startup and window setup. OS filesystem/shader caches remain retained; GPU execution/outside-coalition services remain excluded. Host load, all raw counts and actual exits are retained. The underlying comparison drivers still return 1 for the unmet Brave threshold while browser/capture/controller exits are zero.

The candidate median remains **6,459,360,397 instructions above 20B**. Four control/candidate pairs cannot establish formal seven-pair acceptance or live-site performance. Component results and sampled callback costs are not scaled into the page budget. The [verification receipt](performance/chatgpt-href-cache-verification-20261106.json) links all focused, component, source, counter, PNG, memory-guard, rejected-attempt and archive evidence. **The 20B target and original 5%-below-Brave target remain unmet.**

Frame-complete checkpoints are 433, 333, 333, 394 for controls and 323, 377, 372, 399 for candidates. Vox launch load averages span 12.58–14.69 on 18 CPUs. The fixed settle window permits frame-count variation; the retained observed reduction is not an isolated per-frame or scrolling measurement.

## Optimizing-tier experiments and current native sample (2026-11-06)

A fresh statistical stack sample of completed production executable `e81e1c454f7c699026166b48f917397dbec4a456e40cd96dd0d41d861ba5932d` passes original author bootstrap, complete content/button identity, exact unchanged reference pixels and normal exit. It observes active grid/flex/absolute-positioned layout, style, native opacity scans and actual JavaScriptCore DFG compilation. Its 1ms requested samples include waits, recursion, concurrent threads and startup/attachment gaps; the process exits before the requested 12-second ceiling with `-mayDie`. Frequencies are investigation leads and do not update the additive instruction table. No browser app, repository checkout or tool is copied, and no build is requested.

Two four-pair parameter experiments retain baseline JIT, baseline warm-up 10,000 and the Wasm lexer. Separate native option dumps verify the selected options. The first disables DFG and FTL; the second keeps all tiers enabled and raises `thresholdForOptimizeAfterWarmUp`, `thresholdForOptimizeAfterLongWarmUp` and `thresholdForOptimizeSoon` from 1,000 to 10,000. Original author scripts, SOCKS fixture, private profiles/caches, five-second unfocused settle, 1024×768 scale two and launch-through-encoded-PNG scope stay fixed. Each experiment pins one completed canonical single-unit V `-prod` executable under its own shared publication lease.

| Experiment | Control median instructions | Candidate median instructions | Median reduction | Conservative observed separation |
| --- | ---: | ---: | ---: | ---: |
| DFG/FTL disabled | 26,630,637,794.5 | 26,089,475,464.5 | 2.0321% | 346,319,842 |
| Longer DFG warm-up, all tiers enabled | 26,406,853,665.5 | 26,461,970,498.5 | -0.2087% | -1,555,989,186 |

| Experiment / variant | Every retained Vox instruction count |
| --- | --- |
| DFG/FTL disabled / control | 26,697,555,414; 26,592,928,364; 26,513,160,369; 26,668,347,225 |
| DFG/FTL disabled / candidate | 25,971,342,138; 26,166,840,527; 26,162,221,260; 26,016,729,669 |
| Longer DFG warm-up / control | 25,226,868,438; 26,455,776,408; 26,357,930,923; 26,457,276,187 |
| Longer DFG warm-up / candidate | 26,782,857,624; 26,473,521,892; 26,450,419,105; 25,637,293,959 |

The tier-disabled policy crosses the 5M checkpoint and passes all **47 broad checks**, including exact screenshots, selection, live image/SVG mutations, native paint tests and 200 exact AST comparisons. Correctness alone does not justify adopting it: the sustained probes below expose a large execution regression. Broad carry resets to zero. The longer-warm-up experiment regresses its page median and/or overlaps the control range, so it earns no instruction credit and triggers no additional broad checkpoint.

The first standalone probe is rejected despite zero runtime exits and matching checksums: it lacks the production `allow-jit` entitlement and reports no DFG compilation. Its source, commands, counters and rejection remain archived. A separately identified signed copy of that generated component binary uses the canonical entitlement; no browser bundle or repository tool is copied. Four observations per policy and three workloads retain **36 measured component rows**, plus six separate diagnostic rows. An independent periodic-integer oracle verifies all **42 checksums**, and compile-time reports prove DFG compilation of every workload in both enabled-tier policies. Runtime creation and setup are outside the synchronous API instruction intervals; concurrent process-thread work inside those intervals is included, while pending work after the final sample is outside. These components do not supply page savings.

| Sustained five-million-iteration component | Current policy median instructions | DFG/FTL disabled median | Disabled change | Longer warm-up median | Warm-up change |
| --- | ---: | ---: | ---: | ---: | ---: |
| Numeric | 149,000,106.5 | 616,877,614.0 | +314.0115% | 113,927,879.0 | -23.5384% |
| Array | 83,916,154.5 | 540,417,667.0 | +543.9972% | 85,464,959.0 | +1.8457% |
| Objects | 135,983,161.0 | 620,396,834.0 | +356.2306% | 138,294,431.0 | +1.6997% |

The longer-warm-up cold 100,000-iteration components also regress **9.23% numeric, 2.86% array and 6.25% object**. Disabling optimizing tiers makes sustained work use about **4.1–6.4×** the instructions. Both parameter proposals are rejected; **the browser keeps all JIT tiers and its existing warm-up defaults**. Standalone component claims without a JIT entitlement/path receipt cannot establish production-tier costs, even when their checksums and exit codes pass. Independently verified same-executable browser comparisons remain separate.

All **40** diagnostic/matched browser captures pass full content, JavaScriptCore bootstrap, unchanged per-engine pixels and normal browser/kernel exits. Capture/controller guards exit zero; comparison drivers return one for the unmet Brave threshold. Host contention and frame checkpoints remain in the raw evidence. The two experiments use different completed executable identities (`065088847096502fc917a23c0d8231e9344e1edb7baa2bfbb2a38185fa99d97d` and `af59afe1347543bc6ba3db97a9c19e17fda817c629f7fa416597c3d4b6762a9a`); their absolute counts are never pooled or attributed across builds. OS filesystem/shader caches remain retained, and GPU work/outside-coalition services remain excluded.

The [verification receipt](performance/chatgpt-jit-policy-verification-20261106.json) links the sample, option probes, all raw counts, complete reports, source/identity proofs, guard exits, rejected probe and authenticated evidence archives. Neither experiment changes engine defaults or earns page instruction credit. The last adopted href-cache comparison remains 26.46B on its own pinned build. **The 20B target and original 5%-below-Brave target remain unmet.**

## Rooted native module source strings toward 20B (2026-11-06)

Commit `c0d43ac78` supplies transformed JavaScript strings directly to native module construction. The old path copies a JSC UTF-16 result into V UTF-8, then Foundation decodes those bytes back into a native string. The new path roots the primitive result, copies its UTF-16 code units into owned NSString storage, and retains that ownership through script construction and a possibly reentrant resolve call. No borrowed pointer survives `JSStringRelease`. Empty strings, NULs, BMP/supplementary characters and separated lone surrogates remain exact. Non-strings fail without author conversion hooks.

The existing HTML import-map resolution, fetch metadata, module lexer/rewrite, import.meta handling, native grammar, cycles/live bindings and top-level await remain in place. The native delegate receives already-resolved identifiers ([WebKit's delegate contract](https://github.com/WebKit/WebKit/blob/main/Source/JavaScriptCore/API/JSContextPrivate.h)); HTML resolution remains owned by ModuleHost. Classic-source and diagnostic callers still receive their copied V string. `VOX_RETAIN_UTF8_MODULE_SOURCE=1` retains the old transport for comparisons. No author-script bytes or pinned lexer distribution change.

Final validation passes **24 guarded jobs / 232 test-function executions** in ordinary GC, no GC, poisoned preallocation and address/undefined-behavior sanitizers, with direct and UTF-8 transports. Coverage includes explicit source roots after caller-arena retirement/GC, diagnostic exceptions, native execution of actual NUL/Unicode/lone UTF-16 units, non-string hook rejection, large concurrent transport, module/classic workers, independent realms, imports/maps/cycles/TLA and shutdown. The first fixture accidentally paired its two intended lone surrogates; it is retained and corrected with an intervening character. The first component driver has a V assertion-spacing error and launches no component runtime; that attempt is retained too.

The signed component creates native module scripts and invokes a fake resolver 100 times per case, with source/runtime setup outside the process-instruction interval. It does not execute author module bodies or perform networking. Four observations per variant preserve all results. The native option diagnostic confirms JIT/baseline/DFG/FTL availability under the canonical `allow-jit` entitlement. All tiers stay enabled; warm-up remains 10,000.

| Native transfer / construction component | UTF-8 control median instructions | Rooted UTF-16 median | Reduction |
| --- | ---: | ---: | ---: |
| 1 KiB ASCII payload × 100 | 6,869,191.5 | 6,655,788.5 | 3.1067% |
| 256 KiB ASCII payload × 100 | 438,664,045.0 | 350,182,622.5 | 20.1707% |
| 65,536 repetitions of éĀ😀 × 100 | 2,178,825,423.0 | 67,487,637.0 | 96.9026% |

These component totals are not a page attribution. Separate production diagnostics prove Wasm lexer consumption in both variants and native UTF-16 transfer only in the candidate. Source preflight authenticates both the sealed V caller/root handling and the separate preprocessed Objective-C helper; passing source checks alone receives no performance credit.

| Unprofiled frozen-page variant | Every retained launch-through-PNG instruction count | Median |
| --- | --- | ---: |
| UTF-8 transport control | 26,604,548,336; 26,699,430,434; 26,393,835,089; 26,565,586,312 | 26,585,067,324.0 |
| Rooted UTF-16 candidate | 26,421,156,099; 26,158,905,929; 26,404,280,264; 26,892,286,933 | 26,412,718,181.5 |

The observed median falls **0.6483%**; conservative observed separation is **-498,451,844 instructions**. Observed ranges overlap; no new page instruction credit is assigned. No new 5M broad checkpoint is due. Whole-page credit and carry remain zero.

All **20** diagnostic/matched captures pass full content/button identity, JavaScriptCore bootstrap, unchanged exact per-engine references and normal browser/kernel exits. Executable `a98fec324fbb4ab4da6bebe090dcef8dc517d5a552b606ed6cf5a472c0c12941` and libraries remain pinned under one nonblocking shared publication lease using the latest completed single-C-unit V `-prod` bundle. The bundle already contains the final implementation; no app is copied and no separate build is queued. The original one-time SOCKS capture/scripts, fresh private profiles/caches, 1024×768 scale two and five-second unfocused settle remain unchanged. Exclusive-coalition counts include startup, window setup and completed PNG encoding; OS filesystem/shader caches remain retained. GPU execution/outside-coalition services remain excluded. Capture/controller guards exit zero; comparison drivers return one for the unmet Brave threshold.

Frame-complete checkpoints are 439, 422, 391, 391 for controls and 430, 430, 401, 272 for candidates. Raw counters, identities, host contention and endpoints remain preserved; no result is normalized to a fixed frame count or another build.

The candidate median remains **6,412,718,181.5 instructions above 20B**. Four pairs do not establish formal seven-pair acceptance or live-site performance. The [verification receipt](performance/chatgpt-module-source-value-verification-20261106.json) links source witnesses, focused/component checks, commands, memory guards, counters, PNGs, failures and every authenticated archive. **The 20B target and original 5%-below-Brave target remain unmet.**

## Reuse module input normalization toward 20B (2026-11-06)

Commit `6037d9a2d` returns input normalization metadata from HTML module-specifier resolution. The native module host previously resolved the target, then repeated URL parsing and serialization to publish its resolved-module record. It now uses the first result. The mapped target stays separate from the original normalized input and URL-like classification: an HTTPS input mapped to a data URL must still be recorded as the HTTPS input. A bare input, data input or relative input likewise retains its original classification.

No persistent resolution cache is introduced. Exact/scoped/prefix maps, late import-map mutation and filtering, blocked/missing/backtracking errors, parent fetch options, target integrity and referrer handling remain tested. Bare normalized text is copied into the output owner; URL records retain their existing immutable snapshot ownership. `resolve_module_specifier()` remains the URL-only compatibility wrapper. `VOX_RETAIN_DUPLICATE_MODULE_NORMALIZATION=1` uses that wrapper and repeats normalization for the control; both variants share the metadata implementation. The original author scripts and lexer bytes are unchanged.

Final focused validation passes **20 guarded jobs / 256 test-function executions** across ordinary GC, no GC, poisoned preallocation and AddressSanitizer/UndefinedBehaviorSanitizer. Checks include temporary caller-input retirement, original-input metadata after remapping, late-map updates, failures without publishing state, descendant fetch metadata, real native linking/cycles/live exports/import.meta/top-level await, concurrent transport and independent workers. An initial test merged into a pre-install map whose scope array was copied on installation; the corrected test updates the installed map. That failed attempt and its authenticated source are retained.

The component calls the real V module host directly. Document/import-map/host setup is outside each instruction interval; URL resolution, record publication, source lookup, assertions and rotating-map updates are inside. Four alternating observations per variant are retained. URL cases use eight exact asset URLs from the frozen archive, plus their derived relative spellings. These components execute no author JavaScript and perform no networking.

| Resolver component | Calls | Duplicate normalization median | Reused metadata median | Reduction |
| --- | ---: | ---: | ---: | ---: |
| Archived absolute asset URLs | 2,400 | 180,421,711.5 | 92,120,244.0 | 48.9417% |
| Relative spellings of archived assets | 2,400 | 111,471,472.5 | 58,234,506.0 | 47.7584% |
| Mapped bare name | 300 | 2,447,747.5 | 1,436,997.5 | 41.2931% |
| Scoped and top-level prefixes | 600 | 12,392,153.5 | 10,318,808.5 | 16.7311% |
| Changing the installed map each round | 300 | 2,569,528.5 | 1,617,042.0 | 37.0685% |
| Unmapped bare-name failure | 300 | 1,625,619.5 | 1,668,595.5 | -2.6437% |

The failure-case regression is retained; component savings are not extrapolated to the page. Initial preparation assumed a CDN origin absent from this archive and stopped before compilation; the corrected driver takes the same-origin asset URLs from its manifest.

| Unprofiled frozen-page variant | Every retained launch-through-PNG instruction count | Median |
| --- | --- | ---: |
| Duplicate-normalization control | 26,568,544,158; 26,760,958,133; 26,626,675,239; 26,556,225,279 | 26,597,609,698.5 |
| Reused-metadata candidate | 26,518,770,071; 25,686,414,173; 26,652,455,808; 26,702,963,468 | 26,585,612,939.5 |

The observed median changes by **0.0451% fewer instructions**; conservative observed separation is **-146,738,189 instructions**. Observed ranges overlap; no new page instruction credit is assigned. No new 5M broad checkpoint is due. Whole-page credit and carry remain zero.

A source preflight first rejected the generated clone symbol spelling before launching any browser. A subsequent four-capture diagnostic passed content/pixels/exits but its adapter searched for an outdated marker. Those captures remain separately rejected, with no instruction credit. The corrected independent diagnostic verifies the normalization marker only in the candidate and the Wasm module lexer in both variants. All **20** captures in the final diagnostic/matched run pass bootstrap, full content/button identity, unchanged exact per-engine references and normal browser/kernel exits.

Executable `f981e667dca81d3c4c665d70f1943cda1dee5b946f0f23825e5d3a0049e38869` and native libraries remain pinned under one nonblocking shared publication lease. The latest completed single-C-unit V `-prod` bundle contains the final implementation; no app was copied and no manual build was queued. The original single SOCKS capture/scripts/references, 1024×768 scale two, five-second unfocused settle and fresh private profiles/caches remain fixed. Exclusive-coalition creation through completed document PNG includes startup/window work; Brave also includes CDP delivery. OS filesystem/shader caches remain retained; GPU/outside-coalition work is excluded. Guard adoption succeeds and the controller exits zero; comparison drivers exit one for the unmet Brave gate.

Frame-complete checkpoints are 426, 386, 397, 432 for controls and 441, 429, 431, 393 for candidates. Counts are not rescaled for frames, host load or a different build.

The candidate median remains **6,585,612,939.5 instructions above 20B**. Four pairs do not establish formal seven-pair acceptance or live-site performance. The [verification receipt](performance/chatgpt-module-normalization-verification-20261106.json) links every raw observation, command, memory guard, source witness, PNG and verified evidence archive. **The 20B target and original 5%-below-Brave target remain unmet.**

## Opacity interior rows: focused verification; browser pending (2026-11-06)

Commits `27a879435` and `dcd2d0b53` stop reading opacity-layer interior rows after the painted pixels establish both horizontal crop limits. The remaining unknown is the last painted row, found by a reverse search. Any nonzero channel still counts as ink; clipping, empty output sentinels and row tails stay exact. The ordinary scan remains for unresolved horizontal limits. The final code reads the retained-control policy once per scan. Its initial per-row-policy prototype is preserved separately and earns no page credit.

**20 final guarded check jobs pass.** Six optimized/scalar/ASan+UBSan candidate/control runs each pass 32,252 comparisons against the independent full-pixel oracle. Protected tail pages verify bounded vector loads; protected interior pages prove omitted rows are unread. Existing exhaustive compositing/bounds checks pass in both modes. Optimized and sanitized sparse bitmap integration preserves exact geometry, alpha, image/data/worker lifetime and release behavior. A two-unit C build verifies shared `VOX_NATIVE_STATE`. The initial sparse test omitted CoreFoundation and failed to link; its corrected command and the original failure remain retained.

Four alternating direct-C component observations per variant use a 2048×1024 raster and 100 calls per scene. Input generation and the independent oracle are outside the counter interval; calls, assertions and checksums remain inside.

| Bounds component | Complete-row control median | Reverse last-row search median | Reduction |
| --- | ---: | ---: | ---: |
| Dense full-width ink | 4,423,331.5 | 27,066.5 | 99.3881% |
| Horizontal limits reached on different rows | 147,238,231.0 | 392,949.0 | 99.7331% |
| Dense first half / empty tail | 75,748,504.5 | 72,997,900.5 | 3.6312% |
| Central stripe / unresolved horizontal limits | 161,062,213.5 | 161,101,297.0 | -0.0243% |
| Empty raster | 146,981,863.5 | 147,660,366.5 | -0.4616% |
| Only first row painted | 146,941,823.0 | 145,855,647.5 | 0.7392% |

The stripe and empty-raster regressions are retained. These component counts are not page attribution.

Shared production builds failed to link IOSurface functions used by GPU canvas presentation. Commit `992b82c7a` adds the missing framework. Shell syntax and a real production-flags Skia bridge link pass; `otool -L` confirms IOSurface. The first standalone command used the wrong nested libdeflate include path and failed before linking; both attempts are retained. A subsequent shared build completed with the initial scan prototype. The next build failed its source seal because repository inputs changed before preprocessing; a newer shared build is running.

The latest completed executable `fe2d2e8e8f79669f9f63b519e849069936558d9d10777205211fc77c78c54396` lacks the final once-per-scan policy placement. It cannot validate the final change. Browser content/pixel/path checks and an unprofiled matched comparison remain pending. No separate manual production build is queued, no app is copied and the original SOCKS capture/scripts/references remain fixed. **Page credit and broad carry stay zero; the 20B and original Brave goals remain unmet.**

The [focused verification receipt](performance/chatgpt-opacity-ink-rows-focused-verification-20261106.json) links committed source, both component generations, exact test results, memory guards, commands, link failures and authenticated evidence archives.

The final production compile subsequently finished normally under the memory guard (196.148 seconds, peak sampled RSS 5.69 GiB). Its authenticated sealed C contains the final once-per-scan policy. A nonblocking exclusive publication-lease attempt reports busy, and the completed bundle remains unpublished behind another reader; the canonical app still has the earlier prototype. No staging app is launched or copied. [Publication evidence](performance/chatgpt-opacity-ink-rows-publication-pending-20261106-evidence.zip) preserves the successful compile, exact source witness, lock observation and pending canonical identity. Final browser validation remains pending.

## Opacity interior rows: production eligibility result (2026-11-06)

The publication block above cleared. The final completed canonical bundle was checked in four fresh diagnostic captures under one nonblocking shared publication lease. Sealed C proves the once-per-scan policy, reverse last-row search and complete-row control; both the executable and Skia bridge images contain the new control and diagnostic strings.

| Diagnostic variant | Content / bootstrap | Exact reference pixels | Browser / kernel exits | Skipped-interior marker |
| --- | --- | --- | --- | --- |
| Vox candidate | Pass | Pass | 0 / 0 | Absent |
| Vox complete-row control | Pass | Pass | 0 / 0 | Absent |
| Brave reference, both captures | Pass | Pass | 0 / 0 | Not applicable |

**No useful skipped-interior execution was observed on this ChatGPT capture.** This does not establish that the bounds function never runs. The source path is present, but neither Vox log contains its benefit marker. The controller correctly rejects the path audit with exit one; the outer memory guard records that same exit, successful process adoption and no budget violation. Every browser/kernel exit is zero. No matched optimization cohort is launched, and no instruction difference from this instrumented diagnostic is credited.

Executable `4fa001c1a7e820167c920a5739e3aa7def2267045c199af51ba42cdedff050ab` and native libraries stay unchanged through the captures. Original author scripts, frozen one-time SOCKS capture/references, fresh profiles/caches, 1024×768 scale two and the five-second unfocused settle remain fixed. Both Vox variants confirm the Wasm module lexer and JavaScriptCore bootstrap. GPU/outside-coalition work remains excluded; OS filesystem/shader caches remain retained.

The exact focused/component results above remain useful general rendering evidence. They do not establish a ChatGPT improvement. **Page credit and broad carry stay zero. The latest complete matched result remains 26.586B versus 26.598B for module normalization, with overlapping ranges; the 20B and original Brave targets remain unmet.** The [production verification](performance/chatgpt-opacity-ink-rows-browser-verification-20261106.json) links all four captures, source witnesses, guards, counters, PNGs, the rejected path audit and earlier focused/build/publication evidence.

## Current production stage budget after module and opacity work (2026-11-06)

The new diagnostic uses completed executable `204abd9c10a1f5bc74f6a52a0dae65b0e5967575079a37593825e74debda38ff`. A fresh native stack sample and a separate traced/untraced capture pair all pass full content/bootstrap audits, exact unchanged per-engine pixels and normal exits. The same one-time SOCKS capture/scripts, 1024×768 scale two, five-second unfocused settle and private profiles/caches remain fixed. The app and native libraries stay pinned under a shared publication lease for each diagnostic; no bundle is copied and no build is requested.

The traced total is **28,048,917,731 instructions**. Its **63** exclusive stage rows below sum exactly to that total. The separate untraced observation is **26,195,148,792 instructions**; one observation per mode is not a performance cohort, and their difference is not an instrumentation-overhead estimate. No table row is scaled to the earlier 26.59B/29B totals or the 20B target.

The module-completion and JS/bindings scopes together account for **6,847,976,634** instructions (24.41% of this trace). Module completion includes native host/source/loading/engine callback work, so this sum is not an isolated JavaScript engine total. Style updates alone account for **4,099,468,162**. Main-thread scope boundaries read process-wide counters: concurrent native/JSC work is charged to the active interval. The explicit coalition/process endpoint remainder remains unattributed. Inclusive scopes overlap and must not be added.

| Exclusive stage | Calls | Instructions | Share of traced total |
| --- | ---: | ---: | ---: |
| style_update | 754 | 4,099,468,162 | 14.6154% |
| javascript_module_completion | 281 | 4,014,987,308 | 14.3142% |
| paint_layer_transition | 147 | 2,936,182,435 | 10.4681% |
| javascript_execution_and_bindings | 1,757 | 2,832,989,326 | 10.1002% |
| browser_main | 1 | 2,798,863,766 | 9.9785% |
| absolute_positioned_layout | 12 | 2,070,653,437 | 7.3823% |
| coalition_endpoint_remainder | 0 | 808,538,959 | 2.8826% |
| gpu_frame_finalization | 15 | 720,976,913 | 2.5704% |
| paint_leaf_text | 292 | 623,459,106 | 2.2228% |
| platform_timer_delivery | 2,272 | 619,081,344 | 2.2071% |
| paint_leaf_shadow | 35 | 604,438,564 | 2.1549% |
| css_parsing | 11 | 587,735,064 | 2.0954% |
| paint_leaf_fill | 206 | 524,779,894 | 1.8709% |
| paint_leaf_border | 99 | 497,219,050 | 1.7727% |
| paint_leaf_svg | 198 | 402,434,253 | 1.4348% |
| background_resource_completion | 383 | 311,931,374 | 1.1121% |
| html_networking_task | 567 | 276,359,549 | 0.9853% |
| document_layout | 741 | 213,566,812 | 0.7614% |
| frame | 383 | 186,168,718 | 0.6637% |
| navigation_html_parsing | 1 | 183,149,504 | 0.6530% |
| paint_leaf_effect_end | 44 | 167,359,446 | 0.5967% |
| viewport_relayout | 9 | 162,468,157 | 0.5792% |
| unscoped_process | 0 | 159,873,678 | 0.5700% |
| paint_command_dispatch | 15 | 158,860,870 | 0.5664% |
| frame_preparation | 383 | 156,050,027 | 0.5563% |
| flow_layout | 12 | 155,669,974 | 0.5550% |
| html_event_loop | 1,149 | 146,946,745 | 0.5239% |
| layout_tree_construction | 10 | 143,833,604 | 0.5128% |
| html_rendering_task | 359 | 141,466,578 | 0.5044% |
| stationary_raster_finish | 383 | 123,499,511 | 0.4403% |
| paint_command_recording | 17 | 114,986,033 | 0.4099% |
| native_raster_replay | 383 | 108,318,278 | 0.3862% |
| native_document_replay | 383 | 96,299,585 | 0.3433% |
| native_window_initialization | 2 | 72,836,686 | 0.2597% |
| script_state_replay | 761 | 71,741,538 | 0.2558% |
| initial_resource_preload | 1 | 68,388,375 | 0.2438% |
| script_runtime_setup | 1 | 62,842,389 | 0.2240% |
| native_frame_bitmap | 383 | 62,124,629 | 0.2215% |
| document_install | 1 | 59,422,229 | 0.2119% |
| browser_chrome | 391 | 55,606,658 | 0.1982% |
| native_frame_presentation | 383 | 50,224,392 | 0.1791% |
| scroll_raster_probe | 15 | 48,644,775 | 0.1734% |
| stationary_raster_probe | 375 | 47,625,209 | 0.1698% |
| browser_tab_frame | 383 | 43,481,816 | 0.1550% |
| html_rendering_opportunity | 383 | 32,585,358 | 0.1162% |
| layout_geometry | 12 | 31,385,913 | 0.1119% |
| raster_frame_commit | 15 | 30,944,884 | 0.1103% |
| animation_driver | 383 | 26,995,585 | 0.0962% |
| html_other_task | 202 | 23,053,466 | 0.0822% |
| raster_frame_setup | 15 | 22,583,558 | 0.0805% |
| stationary_raster_eligibility | 375 | 22,032,443 | 0.0786% |
| native_frame_context | 383 | 21,347,807 | 0.0761% |
| png_encoding | 1 | 18,055,441 | 0.0644% |
| style_computation | 29 | 7,750,046 | 0.0276% |
| capture_snapshot | 1 | 5,854,697 | 0.0209% |
| html_posted_message_task | 17 | 4,227,431 | 0.0151% |
| raster_tile_setup | 15 | 3,478,376 | 0.0124% |
| paint_leaf_effect_begin | 44 | 3,294,043 | 0.0117% |
| relative_positioned_layout | 12 | 1,781,721 | 0.0064% |
| viewport_raster_plan | 15 | 866,116 | 0.0031% |
| html_timer_task | 5 | 622,781 | 0.0022% |
| stationary_blank_probe | 8 | 444,440 | 0.0016% |
| capture_conversion | 1 | 58,905 | 0.0002% |

| Total | | 28,048,917,731 | 100% |

The native stack sample again observes active grid/flex/absolute layout, style, DOM query traversal and opacity scans. Recursive counts and unknown JIT symbols cannot be ranked as additive instruction costs; the requested 1ms statistical samples include waits, concurrent threads and attachment gaps. These are leads only. The previous opacity fast path still has no observed useful execution on this fixture.

The [verification receipt](performance/chatgpt-current-budget-verification-20261106.json), [traced JSON](performance/chatgpt-load-stages-current-r1-traced-20261106.json), [CSV](performance/chatgpt-load-stages-current-r1-traced-20261106.csv) and [fresh native sample](performance/chatgpt-current-native-sample-20261106-r2.json) retain exact totals, every stage, raw logs, PNGs, counters, source witnesses, guards and authenticated archives. **No optimization credit is assigned; the 20B and original Brave targets remain unmet.**

## One parent lookup per inherited-style refresh (2026-11-06)

Commit `3d3682afb` resolves the inheritance parent once for a synchronous inherited-style refresh. Previously the base-value and animation helpers each resolved the same DOM inheritance source for every property. The new loop borrows that parent, then reads its live stores per property. The parent is resolved again on the next call. No pointer or match result is retained after returning.

The ordinary setters, important/inherited/transition flags, animation removal, specified-value restoration, font-relative computation, invalidation and published property pages remain in place. Existing public helpers retain their behavior and supply the repeated-parent control through `VOX_RETAIN_REPEATED_INHERITED_PARENT=1`. The new path does not skip a cascade, suppress a mutation or change author scripts.

**12 guarded jobs / 752 test-function executions pass**, in ordinary GC, no GC, poisoned preallocation and ASan/UBSan, with both variants. The 94-test selection covers live base/animation stores, transition flags, own animations, parent replacement, explicit inheritance overrides, orphan fallback, font-relative values, CSSOM/adoption, slots/shadow inheritance and rule deletion. Commit `a39e25cce` independently fixes two optional display assertions required for this test selection to compile. Initial optional-unwrapping errors, an initial fixture combining an override with a font-relative expectation that fails both controls, and the first component property-ID unwrap error remain retained. The final fixture tests font-relative reparenting and explicit overrides separately.

The direct V component repeats each refresh 300 times. Setup and full-property checksums are outside each process-counter interval; refresh calls and changing-parent writes remain inside. Four alternating observations per variant retain every sample. All full-property output checksums match across both variants.

| Inherited refresh component | Repeated-parent control median | Borrowed-parent median | Reduction |
| --- | ---: | ---: | ---: |
| Ordinary unchanged inheritance | 24,190,531.5 | 22,824,772.0 | 5.6458% |
| Unchanged font-relative values | 205,955,576.0 | 204,722,646.5 | 0.5986% |
| Inherited transition | 28,713,816.5 | 27,379,785.0 | 4.6460% |
| Own animation preserved | 28,585,744.0 | 27,172,440.5 | 4.9441% |
| Explicit inheritance override | 23,642,997.0 | 22,871,479.5 | 3.2632% |
| Parentless fallback | 206,382,537.5 | 205,450,464.5 | 0.4516% |
| Changing parent value | 201,846,204.0 | 200,497,717.5 | 0.6681% |
| No inherited properties | 5,882,706.0 | 5,877,558.0 | 0.0875% |

Component results are not extrapolated to the page. The small changes in the final cases remain subject to the raw ranges in the verification receipt.

| Unprofiled frozen-page variant | Every retained launch-through-PNG instruction count | Median |
| --- | --- | ---: |
| Repeated-parent control | 24,760,307,522; 24,459,639,122; 24,545,935,262; 24,392,269,326 | 24,502,787,192.0 |
| Borrowed-parent candidate | 24,107,759,625; 24,467,205,854; 24,370,337,505; 24,542,773,282 | 24,418,771,679.5 |

The observed median falls **0.3429%**. Conservative observed separation is **-150,503,956 instructions**. Observed ranges overlap; no whole-page savings credit is assigned. No new 5M broad checkpoint is due. Page credit and broad carry remain zero.

All **20** final diagnostic/matched captures pass bootstrap, full content/button identity, unchanged exact per-engine references and normal browser/kernel exits. Sealed production source proves the one-parent loop and its repeated-parent control; the candidate marker appears after the first native layer submission, and is absent in the control. The Wasm module lexer executes in both. Executable `f6b60a240c069e4b72543e5241375e88d7d242c7326e0c779ed76ca7f618a740` and native libraries stay pinned under one nonblocking shared publication lease. The latest completed single-C-unit V `-prod` bundle already contains the change; no app is copied and no separate manual build is queued.

Both variants use one pinned current build. This build contains concurrent repository work, so only its candidate/control difference measures this slice. Earlier 26.59B or other-build totals receive no credit here. Original author scripts, single SOCKS fixture/references, 1024×768 scale two, five-second unfocused settle and fresh private profiles/caches remain fixed. Coalition creation through encoded document PNG includes startup/window work; Brave also includes CDP delivery. OS filesystem/shader caches remain retained; GPU/outside-coalition work remains excluded. Controller and guard exit zero with successful PID adoption; comparison drivers exit one for the unmet Brave gate.

Frame-complete checkpoints are 455, 449, 477, 502 for controls and 463, 492, 446, 469 for candidates. No count is normalized to a fixed frame count, another build or host load.

The candidate median remains **4,418,771,679.5 instructions above 20B**. Four pairs do not establish formal seven-pair acceptance or live-site performance. The [verification receipt](performance/chatgpt-inherited-parent-verification-20261106.json) links all raw observations, components, focused checks, commands, source witnesses, counters, guards, PNGs and authenticated evidence archives. **The 20B target and original 5%-below-Brave target remain unmet.**

## Opacity margins and backed row bands toward 20B (2026-11-06)

Commit `9366f00e1` first finds the top and bottom nonempty rows of an opacity layer. It then examines only the unresolved left/right margins of interior rows, widening the bounds when necessary. A fully bounded interior cannot change the answer and is not read. The original row scan remains byte-identical in its own helper. Queries narrower than 64 pixels or shorter than four rows retain that helper. No pixel data changes and no result survives the call.

Commit `c8549a965` exposes that useful path on mapped canvases: consecutive rows whose entire requested interval has backing are passed as one band. Previously VM-page subdivision reduced these calls to single rows. Untouched rows still avoid pixel reads; mixed rows retain the per-page walk. Compressed/unknown nonzero dispositions remain readable, and failed or short metadata queries fall back to the ordinary scan. Only requested pixels qualify; padding outside the crop does not. The existing whole-canvas VM metadata query is unchanged.

`VOX_RETAIN_OPACITY_ROW_SCANS=1` supplies the original row/page control for both changes. `VOX_RETAIN_FULL_OPACITY_INK_ROWS=1` also disables the new path and preserves the earlier full-row control. Diagnostic messages are absent from unprofiled runs. All mutable native-header state uses the split-build state boundary.

**45 final guarded jobs pass:** 24 ordinary-bounds/context/state jobs and 21 backed-band/context/state jobs. Optimized NEON, scalar, ASan/UBSan and both controls run. Each ordinary bounds test performs 33,116 exact independent pixel-oracle comparisons, including irregular/cropped/hollow bands, protected row tails and protected interior pages. Protected memory proves the bounded interior is not accessed. Each backed test performs 888,960 crop/backing classifications and 1,636 clipped scans; the 136 new scans use an independent pixel oracle, while the existing 1,500 retain their earlier helper comparison. Failed/short queries, compressed/unknown pages, small malloc fallback, reuse and split-unit state are covered. The existing under-4-MiB viewport footprint guard and new under-1-MiB cropped-padding guard pass.

The initial policy-first size gate and all its checks/results remain retained. The final gate checks query dimensions first, avoiding the new policy lookup on short queries. A separate policy-state diagnostic observes the candidate initializing the retained row policy once in the short-wide case; the control had initialized it earlier. Both are initialized before the tiny case. This explains a component cold-path difference without adjusting or discarding any sample.

Both component tables use four alternating observations per variant and 100 calls per scene. Ordinary inputs are 2048×1024 except short-wide (2048×3) and tiny (32×3). Allocation/input construction and independent oracle setup are outside the process-instruction interval; bounds calls, assertions and checksum accumulation are inside. The mapped component also includes real VM queries, metadata allocation/free and context metadata calls. Its independent pixel oracle runs **after** the interval so it cannot materialize untouched pages before measurement. All output checksums match.

Initial component attempts did not pin the compiled executable throughout sampling; those diagnostic results remain retained. The first attempt to add that gate fails before sampling because the external compiler path is outside the repository. Fresh final attempts correct that path handling and pin executable, compiler, source, controller and memory-guard hashes across every observation. Tables below use those final attempts, not a selection of the fastest samples.

| Ordinary bitmap scene | Row control median instructions | Margin candidate median | Reduction |
| --- | ---: | ---: | ---: |
| dense | 34,006.5 | 35,565.5 | -4.5844% |
| separated-extremes | 384,992.0 | 323,793.0 | 15.8962% |
| trailing-empty | 73,819,929.0 | 74,073,236.0 | -0.3431% |
| central-stripe | 155,464,196.0 | 153,797,712.0 | 1.0719% |
| empty | 147,681,764.0 | 148,092,494.5 | -0.2781% |
| first-row-only | 147,463,516.5 | 147,968,935.5 | -0.3427% |
| hollow-half-width | 145,627,885.0 | 80,219,222.0 | 44.9149% |
| hollow-near-full-width | 147,412,146.0 | 4,321,125.5 | 97.0687% |
| dense-padded | 5,953,713.0 | 4,321,125.5 | 27.4213% |
| interior-extremes | 147,573,606.5 | 43,682,838.0 | 70.3993% |
| short-wide | 31,462.0 | 32,547.5 | -3.4502% |
| tiny | 31,213.0 | 31,225.5 | -0.0400% |

| VM-backed canvas scene | Page/row control median instructions | Backed-band margin median | Reduction |
| --- | ---: | ---: | ---: |
| backed-dense | 103,434,909.5 | 84,314,168.5 | 18.4858% |
| backed-hollow-wide | 243,066,765.5 | 89,189,713.0 | 63.3065% |
| backed-hollow-half | 243,369,710.5 | 165,078,549.5 | 32.1696% |
| backed-central-stripe | 253,473,376.0 | 238,250,341.5 | 6.0058% |
| untouched-empty | 4,918,238.5 | 4,305,399.5 | 12.4605% |
| sparse-two-points | 81,529,273.5 | 81,505,912.0 | 0.0287% |
| sparse-text-bands | 95,309,620.5 | 92,078,307.5 | 3.3903% |
| mixed-page-rows | 196,179,985.5 | 196,551,898.5 | -0.1896% |
| clipped-backed-column | 196,909,818.0 | 125,344,262.5 | 36.3443% |
| first-row-only | 243,771,736.5 | 232,642,787.0 | 4.5653% |

Negative values are regressions. Tiny differences remain subject to the raw ranges and host contention; none is extrapolated to the page.

The first production preflight rejects a completed bundle containing the prototype gate order before launching browsers. The next available completed single-C-unit V `-prod` bundle contains both final changes. Sealed source witnesses cover eight functions, the exact size-first gate, margin intervals, backing classifier, grouping and accounting. The executable and native bridge contain both diagnostic markers and the control flag. Separate candidate diagnostics observe **both** skipped-interior columns and coalesced backed rows; both markers are absent in the control. Both variants execute the Wasm module lexer and JavaScriptCore bootstrap.

| Unprofiled frozen-page variant | Every retained launch-through-PNG instruction count | Median |
| --- | --- | ---: |
| Row/page control | 24,734,221,337; 25,047,589,713; 24,396,124,432; 24,726,432,620 | 24,730,326,978.5 |
| Margin/backed-band candidate | 24,692,555,692; 24,691,410,726; 24,664,484,466; 24,717,131,905 | 24,691,983,209.0 |

The observed median falls **0.1550%**, but conservative observed separation is **-321,007,473 instructions**. Ranges overlap; no whole-page savings credit is assigned. No 5M broad checkpoint is due, and carry remains zero.

All **20** diagnostic/matched captures pass full content/button identity, bootstrap, unchanged exact per-engine references and normal browser/kernel exits. Executable `dece7e71f67587cc0fb0c5ab73af36283b28b78e84cadc50bf27f4df668d605a` and native libraries stay pinned under one nonblocking shared publication lease. The bundle contains concurrent work; differences from earlier builds receive no credit. No app is copied and no separate manual build is requested. Original author scripts, the single SOCKS fixture/references, private profiles/caches, 1024×768 scale two and the five-second unfocused settle stay fixed. Coalition creation through encoded document PNG includes startup/window work; Brave also includes CDP delivery. OS filesystem/shader caches remain retained; GPU/outside-coalition work remains excluded. Controller/guard exit zero with successful PID adoption; comparison drivers exit one for the unmet Brave threshold.

Frame-complete checkpoints are 497, 508, 505, 510 for controls and 501, 508, 500, 508 for candidates. Counts are not normalized to a fixed frame count or host load.

A separate later-build geometry diagnostic passes content/pixels and records 76 VM queries; 42 request partial canvas rectangles. Whole-canvas VM address spans sum to 1,060,896,768 bytes, while requested rectangle coverage sums to 695,691,248 bytes. These are neither actual pixel reads nor instruction costs. Crop coordinates are not logged; a narrow horizontal crop can still span most contiguous VM pages. This remains a lead, with no performance credit.

The candidate median remains **4,691,983,209.0 instructions above 20B**. Four pairs do not establish formal seven-pair acceptance or live-site performance. The [verification receipt](performance/chatgpt-opacity-margins-verification-20261106.json) links every focused/component attempt, regression, rejected preflight, source witness, command, counter, memory guard, PNG and authenticated evidence archive. **The 20B target and original 5%-below-Brave target remain unmet.**

## Crop-bounded opacity VM metadata queries (2026-11-06)

Commit `e332a5dfa` restricts each mapped opacity canvas metadata query to the contiguous VM pages spanning its requested rectangle. Previously even a one-row crop queried every page in the viewport-sized mapping. The first page is aligned down, the final page is capped at the owned allocation, and all disposition accesses subtract the explicit first-page index. No pointer precedes the allocated metadata array. Full-width/full-height queries keep their complete span. The scan, any-channel ink definition, read eligibility, fallback and output bounds remain the same; no pixel or page cache is added.

`VOX_RETAIN_FULL_OPACITY_PAGE_QUERY=1` supplies the whole-canvas query control while keeping the preceding margin scans and backed-row bands enabled. Separate diagnostics log crop coordinates and actual queried address spans. These byte spans describe metadata requests, not pixel loads or instruction savings.

**24 guarded jobs pass**, including optimized NEON/scalar, ASan/UBSan, both query policies, retained row/full-row controls, bitmap-context ownership and split-unit state. Each bounds runtime covers 888,960 backing-classification cases with both zero and nonzero metadata origins, plus 1,876 clipped scans. Of those scans, 376 use an independent scalar pixel oracle and the original 1,500 retain their earlier helper comparison. New cases exercise nonzero vertical origins, single rows, sparse/empty data, partial final allocation pages, real/failed/short queries and compressed/unknown dispositions. Tests verify the exact VM query address, byte count and metadata capacity independently. Existing footprint guards pass. The first compile fails because the test wrapper macro `query_pages` collides with a new local count; the corrected `queried_pages` name and original failure/patch are retained.

The real-VM component takes four alternating observations per variant and 100 calls per scene. Construction and expected-bounds setup are outside each process-counter interval; metadata queries/allocation, context calls, scans, assertions and checksum accumulation are inside. The independent pixel oracle runs after timing, preserving untouched pages during measurement. Executable, compiler, sources, controller and guard identities remain pinned. All output checksums match. Every full-canvas and cropped scene is retained, including regressions.

| VM-backed component | Whole-canvas query median instructions | Cropped query median | Reduction |
| --- | ---: | ---: | ---: |
| backed-dense | 84,395,759.5 | 84,414,629.5 | -0.0224% |
| backed-hollow-wide | 89,407,797.5 | 89,360,258.5 | 0.0532% |
| backed-hollow-half | 165,637,233.5 | 165,333,588.5 | 0.1833% |
| backed-central-stripe | 238,619,970.5 | 238,797,997.5 | -0.0746% |
| untouched-empty | 4,422,045.0 | 4,424,707.5 | -0.0602% |
| sparse-two-points | 80,906,625.5 | 81,185,264.5 | -0.3444% |
| sparse-text-bands | 91,802,635.0 | 91,838,467.0 | -0.0390% |
| mixed-page-rows | 196,582,999.0 | 197,040,117.5 | -0.2325% |
| clipped-backed-column | 125,898,795.0 | 125,072,659.0 | 0.6562% |
| first-row-only | 232,895,897.0 | 233,161,115.5 | -0.1139% |
| cropped-backed-rows | 83,351,821.5 | 7,014,051.5 | 91.5850% |
| cropped-sparse-rows | 80,839,617.0 | 3,417,037.5 | 95.7731% |
| cropped-empty-rows | 2,023,634.0 | 1,358,720.0 | 32.8574% |
| cropped-tiny-rect | 80,353,838.0 | 1,571,250.0 | 98.0446% |
| cropped-tail-partial | 13,857,051.0 | 2,021,248.5 | 85.4136% |
| cropped-single-row | 79,087,813.5 | 1,350,655.0 | 98.2922% |
| cropped-near-full | 89,504,422.0 | 89,179,305.0 | 0.3632% |
| cropped-middle-page | 118,168,071.5 | 5,436,200.0 | 95.3996% |

These component gains are not extrapolated to the page. Separate production diagnostics verify the cropped-query marker only in the candidate, Wasm module lexer execution in both variants, full bootstrap/content identity and exact unchanged pixels. The sealed production source proves the cropped range, final partial page, local indices, query count validation and full-query control; executable and native bridge contain the marker/flag.

The candidate geometry diagnostic logs 76 queries, 42 with a reduced page span: 769,032,192 queried address bytes out of 1,060,896,768 whole-canvas address bytes. This is instrumented metadata evidence only; captures may perform different amounts of work.
The control geometry diagnostic logs 76 queries, 0 with a reduced page span: 1,060,896,768 queried address bytes out of 1,060,896,768 whole-canvas address bytes. This is instrumented metadata evidence only; captures may perform different amounts of work.

| Unprofiled frozen-page variant | Every retained launch-through-PNG instruction count | Median |
| --- | --- | ---: |
| Whole-canvas metadata control | 24,549,735,140; 24,116,668,639; 24,452,033,578; 24,272,000,529 | 24,362,017,053.5 |
| Cropped metadata candidate | 24,204,225,256; 24,493,357,212; 24,329,229,392; 24,364,787,606 | 24,347,008,499.0 |

The observed median change is **0.0616% fewer instructions**; conservative observed separation is **-376,688,573 instructions**. Observed ranges overlap; no whole-page savings credit is assigned. No new 5M broad checkpoint is due; whole-page credit and carry remain zero.

All **20** diagnostic/matched captures pass full content/button identity, bootstrap, exact unchanged per-engine references and normal browser/kernel exits. Executable `b9e783c0673acd78e7c623047e7aa7b6add10e9acec5e03a9f54563850dd235e` and native libraries stay pinned under a nonblocking shared publication lease. The latest completed single-C-unit V `-prod` bundle supplies the code; no app is copied or separate manual build requested. Concurrent work in that build receives no credit for this slice. Original author scripts, single SOCKS fixture/references, private profiles/caches, 1024×768 scale two and five-second unfocused settle stay fixed. Coalition creation through encoded document PNG includes startup/window work; Brave also includes CDP delivery. OS filesystem/shader caches remain retained; GPU/outside-coalition work remains excluded. Controller/guard exit zero with successful PID adoption; comparison drivers exit one for the unmet Brave gate.

Frame-complete checkpoints are 502, 505, 513, 509 for controls and 506, 501, 515, 516 for candidates. Raw counters and host load remain preserved without normalization.

The candidate median remains **4,347,008,499.0 instructions above 20B**. Four pairs do not establish formal seven-pair acceptance or live-site performance. The [verification receipt](performance/chatgpt-opacity-crop-pages-verification-20261106.json) links source witnesses, focused/component checks, every regression, commands, counters, memory guards, PNGs and authenticated archives. **The 20B target and original 5%-below-Brave target remain unmet.**

## Empty descendant-call elision in independent queries (2026-11-06)

Commit `d5e07fd87` avoids descending into children with no descendants in the independent `querySelector` and `querySelectorAll` walkers. Each child still passes through the existing element matcher first. Nonempty branches retain the same recursive walk and early first-match return; grouped results retain tree order and deduplication. The query parse cache, matcher, namespace/quirks rules, scope boundary and result ownership stay in place. No persistent result/index cache is introduced. `VOX_RETAIN_LEAF_QUERY_RECURSION=1` retains the empty calls for the comparison.

A fresh completed-bundle native sample passes bootstrap, full content, unchanged pixels and normal exits. It still observes selector traversal alongside style, grid/flex/absolute layout and native opacity work. Recursive counts, unknown JIT symbols, waits and concurrent threads cannot become instruction shares or performance credit. The document ID index was also inspected: form callbacks precede ID-map updates, so it cannot safely reject reentrant selector queries as it stands. This change uses only the live child vector.

**12 guarded jobs / 264 focused test executions pass**: 33 cases in ordinary GC, no GC, poisoned preallocation and ASan/UBSan, with both recursion policies. Coverage includes element-first matching, HTML/XML/quirks case rules and namespaces, duplicate IDs, comma order, text/element leaves, mixed-depth branches, fragments, shadow/detached roots, root exclusion, live append/remove/reparenting, parsed-selector reuse and results surviving scratch retirement. The initial shadow-root fixture omitted HTML document mode and fails with NotSupportedError; the corrected fixture and original failed selection remain retained.

The component uses the original captured HTML parsed into a server DOM, plus synthetic flat, deep and empty trees. It does not run the page bootstrap. Four alternating observations per variant and 400 public API calls per row retain all samples. Construction, parsing and independent full-walk reference setup are outside the process-instruction interval; API calls, assertions and checksum accumulation are inside. Full output order is checked after timing. Executable, source, controller and guard identities stay fixed, and all checksums match.

| Query component | API | Selector | Retained-recursion median instructions | Leaf-skip median | Reduction |
| --- | --- | --- | ---: | ---: | ---: |
| captured-buttons | first | `button` | 19,642,239.5 | 15,994,642.5 | 18.5702% |
| captured-buttons | all | `button` | 95,314,253.5 | 75,471,550.5 | 20.8182% |
| captured-attributes | first | `[aria-label]` | 43,126,331.0 | 39,535,413.5 | 8.3265% |
| captured-attributes | all | `[aria-label]` | 190,243,129.0 | 170,054,549.5 | 10.6120% |
| captured-missing-attribute | first | `[data-leaf-probe-absent]` | 208,421,168.5 | 184,366,086.0 | 11.5416% |
| captured-missing-attribute | all | `[data-leaf-probe-absent]` | 205,223,555.0 | 185,034,327.0 | 9.8377% |
| captured-last-editor | first | `#mobile-composer-prompt` | 51,120,726.5 | 36,946,539.5 | 27.7269% |
| captured-last-editor | all | `#mobile-composer-prompt` | 84,195,116.5 | 64,024,536.0 | 23.9569% |
| captured-group | first | `span, button` | 29,142,264.5 | 25,580,176.0 | 12.2231% |
| captured-group | all | `span, button` | 129,352,480.0 | 109,279,365.0 | 15.5182% |
| captured-absent-class | first | `.vox-leaf-probe-absent` | 121,042,252.0 | 97,192,601.5 | 19.7036% |
| captured-absent-class | all | `.vox-leaf-probe-absent` | 117,965,872.0 | 97,787,324.0 | 17.1054% |
| flat | first | `span` | 975,776.0 | 966,576.0 | 0.9428% |
| flat | all | `span` | 64,513,979.0 | 55,484,050.5 | 13.9969% |
| flat | first | `[data-leaf-probe-absent]` | 123,794,154.0 | 113,139,027.0 | 8.6071% |
| flat | all | `[data-leaf-probe-absent]` | 122,796,859.5 | 113,770,970.5 | 7.3503% |
| deep | first | `span` | 975,776.0 | 966,576.0 | 0.9428% |
| deep | all | `span` | 18,127,981.0 | 17,165,217.5 | 5.3109% |
| deep | first | `[data-leaf-probe-absent]` | 32,686,351.0 | 31,498,807.0 | 3.6331% |
| deep | all | `[data-leaf-probe-absent]` | 32,458,619.5 | 31,473,788.5 | 3.0341% |
| empty | first | `span` | 758,588.5 | 758,576.0 | 0.0016% |
| empty | all | `span` | 759,739.5 | 759,727.0 | 0.0016% |
| empty | first | `[data-leaf-probe-absent]` | 889,339.5 | 878,939.5 | 1.1694% |
| empty | all | `[data-leaf-probe-absent]` | 916,188.5 | 907,376.0 | 0.9619% |

Component reductions are not extrapolated to the page. Tiny differences remain subject to raw ranges and host contention. Separate production diagnostics confirm both first/all leaf-skip markers only in the candidate, Wasm module lexer execution in both variants, full bootstrap/content identity and exact unchanged pixels. Sealed source proves both walker guards, recursive branches and element matching. The V executable contains the control and marker; libraries are pinned for identity. The phase reports retain an inherited phrase saying “both native images”; the function/control/marker proof applies to the V executable only.

| Unprofiled frozen-page variant | Every retained launch-through-PNG instruction count | Median |
| --- | --- | ---: |
| Retained-recursion control | 24,620,990,558; 24,013,145,054; 24,070,546,522; 24,217,680,532 | 24,144,113,527.0 |
| Leaf-skip candidate | 24,335,019,182; 24,714,061,567; 24,117,183,992; 24,097,806,606 | 24,226,101,587.0 |

The observed candidate median is **0.3396% higher**; conservative observed separation is **-700,916,513 instructions**. Observed ranges overlap; no whole-page savings credit is assigned. No new 5M broad checkpoint is due; whole-page credit and carry remain zero.

All **20** diagnostic/matched captures pass full content/button identity, bootstrap, exact unchanged per-engine references and normal browser/kernel exits. Executable `c51e685ab95e31e2505dcf18a267c81b37774f5c29002bb4b89ed9814ddd40c3` and native libraries stay pinned under a nonblocking shared publication lease. The latest completed single-C-unit V `-prod` bundle already supplies the final path; no app is copied or separate manual build requested. Concurrent work in that build receives no credit for this slice. Original author scripts, single SOCKS fixture/references, private profiles/caches, 1024×768 scale two and five-second unfocused settle stay fixed. Coalition creation through encoded document PNG includes startup/window work; Brave also includes CDP delivery. OS filesystem/shader caches remain retained; GPU/outside-coalition work remains excluded. Controller/guard exit zero with successful PID adoption; comparison drivers exit one for the unmet Brave gate.

Frame-complete checkpoints are 426, 466, 470, 460 for controls and 437, 465, 481, 464 for candidates. Raw counters and host load remain preserved without normalization.

The candidate median remains **4,226,101,587.0 instructions above 20B**. Four pairs do not establish formal seven-pair acceptance or live-site performance. The [verification receipt](performance/chatgpt-leaf-query-verification-20261106.json) links the fresh profile, source witnesses, focused/component checks, every failure, commands, counters, memory guards, PNGs and authenticated archives. **The 20B target and original 5%-below-Brave target remain unmet.**

## Opacity-only animation measurements within one pass (2026-11-06)

Commit `fc2be3446` permits pass-local grid/flex measurement reuse when a subtree has only an opacity animation and no animated custom properties. Opacity does not change the numeric geometry being restored. The full property-graph revision still invalidates a snapshot after any animation or raw-value write, alongside membership, text, font, dimensions and containing-block keys. A borrowed single-property query inspects the live animation map without cloning it or retaining a sample value. Persistent layout/paint caches keep their previous animation rejection. Other animations, SVG/UA-shadow/generated-content exclusions and other existing eligibility rules remain in place.

The first implementation rebuilt snapshots after every sample mutation, regressing the mutation components by 88–103% and single-use pools by 19%. All those results remain retained. The final policy waits until a second animated measurement before retaining its geometry. When a matching cached opacity entry fails input validation, it marks the context rejected for the rest of that pass. Both admission and rejection metadata live in the shared pool owner; rejection writes enter retained allocation scope, and pool release clears the admission map.

**24 final guarded jobs / 464 test-function executions pass**: 10 CSS and 48 layout cases in ordinary GC, no GC, poisoned preallocation and ASan/UBSan, with both policies. Coverage includes borrowed-map allocation checks, alias writes, custom-property separation, producer scratch retirement, numeric/glyph geometry versus unpooled algorithms, copy-on-write line storage, repeated opacity replacement, raw width changes, persistent-cache rejection and complete pool retirement. The initial focused prototype also passes its own 24 jobs. The first component compile includes existing test assertions that require explicit pointer-map unwraps under `-prod`; that failed attempt is retained. The replacement component driver supplies an independent unpooled geometry oracle without changing those tests.

Each component has four alternating observations per variant and 100 calls. Construction, initial document layout, style setup and one warm measurement are outside the process-instruction interval. Measurement-state creation/release, layout, requested mutations/pool replacements and scalar checksums are inside. Because admission is delayed, the final policy can still populate its first retained entry during the measured interval. The complete numeric/glyph oracle runs after timing. Executable, source, controller and guard identities stay fixed. All output checksums match.

| Measurement component | Full-layout control median | Final candidate median | Reduction |
| --- | ---: | ---: | ---: |
| plain-grid | 1,717,380.0 | 1,717,397.0 | -0.0010% |
| opacity-grid | 12,523,525.5 | 1,935,477.5 | 84.5453% |
| plain-flex | 1,551,346.0 | 1,551,284.0 | 0.0040% |
| opacity-flex | 15,676,681.0 | 1,770,110.0 | 88.7086% |
| opacity-plus-width | 12,574,908.5 | 12,575,308.5 | -0.0032% |
| opacity-custom | 12,524,215.0 | 12,524,908.5 | -0.0055% |
| changing-opacity | 12,543,508.5 | 13,432,681.0 | -7.0887% |
| changing-width | 12,533,000.5 | 13,422,233.0 | -7.0951% |
| opacity-root | 7,979,583.5 | 1,858,648.0 | 76.7075% |
| fresh-pool | 62,546,928.5 | 66,097,591.5 | -5.6768% |

Negative values are regressions. Stable reuse saves 76.7–88.7% in these components; repeated mutations still regress about 7.1%, and fresh single-use pools regress 5.7%. Static and unsupported-animation controls are nearly unchanged. No component total is extrapolated to ChatGPT.

The latest completed production bundle, executable `8fe7188244335c797d346b295b77fb6781eb5368b7f9e00118d2331d393abca9`, contains the final admission and retained-scope rejection policy. Sealed C witnesses cover the borrowed property query, opacity predicate, unchanged persistent collector, shared collector/validator, grid/flex cache paths, admission and pool release. The executable contains the control flag and diagnostic marker. Libraries stay pinned for identity. No copied app or separate manual build is requested.

| Production diagnostic | Content / bootstrap | Exact reference pixels | Browser / kernel exit | Useful opacity-measurement reuse |
| --- | --- | --- | --- | --- |
| Vox candidate | Pass | Pass | 0 / 0 | Not observed |
| Vox retained full-layout control | Pass | Pass | 0 / 0 | Not observed |
| Brave, both reference captures | Pass | Pass | 0 / 0 | Not applicable |

**No useful opacity-measurement reuse is observed on this frozen ChatGPT capture.** Presence of the code is not evidence of execution. The path audit correctly rejects the diagnostic with controller/guard exit one; every browser/kernel exit is zero, identities stay fixed and PID adoption succeeds. No unprofiled matched cohort is launched, no instruction difference is credited and no 5M broad checkpoint is due. Carry remains zero.

Original author scripts, single SOCKS fixture/references, fresh private profiles/caches, 1024×768 scale two and five-second unfocused settle remain fixed. Both Vox variants confirm Wasm module lexer execution and JavaScriptCore bootstrap. Counts cover coalition creation through encoded document PNG, including startup/window work; Brave also includes CDP delivery. OS filesystem/shader caches remain retained; GPU/outside-coalition work remains excluded. These instrumented counts supply no performance credit.

The latest complete matched result remains **24.226B versus 24.144B control** for leaf-query elision, with overlapping ranges. The [verification receipt](performance/chatgpt-opacity-measurements-verification-20261106.json) retains every focused/component attempt, prototype regression, source witness, command, counter, memory guard, PNG and rejected path audit. **The 20B target and original 5%-below-Brave target remain unmet.**

## Measurement-cache rejection diagnostics (2026-11-06)

Commits `af4e779c7` and `a1f81a253` add default-off, bounded scalar logging at actual measurement-collector failures. This diagnostic changes no eligibility rule. It prints at most 256 events and never formats layout/style owner graphs. Final checks pass **30 guarded jobs / 960 test-function executions** across ordinary GC, no GC, poisoned preallocation and address/undefined-behavior sanitizers; each selected test runs with both opacity policies. The position-kind refinement additionally passes poisoned preallocation and both sanitizers.

Two fresh original-origin replay captures pass full content/button identity, JavaScriptCore bootstrap and exact unchanged reference pixels. Every executable/library/tool/fixture hash stays fixed during each capture, both browsers exit zero and the memory guards record successful PID adoption. The final capture authenticates executable `ef8e74bbedd96aa8828432a72ace6380c310aa669f7476d27f7d36252304888a`. The first position preflight expected the wrong generated getter name and exits before any browser launch; its corrected attempt is retained alongside the failure.

| Bounded diagnostic | First capture events | Position-kind capture events |
| --- | ---: | ---: |
| All collector rejections | 139 | 154 |
| Unshifted-position guard false | 116 | 128 |
| Pseudo-element flag true | 40 | 44 |
| Animated styles among reported inputs | 0 | 0 |

| Position kind in final capture | Rejection events |
| --- | ---: |
| Absolute | 99 |
| Relative | 26 |
| Static | 26 |
| Sticky | 3 |

These are rejection **events**, not distinct DOM elements, elapsed-time shares or instruction counts. Multiple flags coexist, the combined guard does not isolate a single cause, and layout node addresses can be reused after a rebuild. Earlier subtree rejection can hide animated descendants; zero reported animations does not mean the page has no animations. The records motivate checking ordinary absolute descendants whose containing/static-position dependencies stay within a measured subtree. Persistent reuse, generated content, controls, shifted relative/sticky positioning and external dependencies still need their full algorithms.

No unprofiled optimization cohort or broad checkpoint follows from logging. The [verification receipt](performance/chatgpt-measurement-rejections-verification-20261106.json) retains the test controllers, source witnesses, generated C, rejected preflight, both captures, PNGs and memory guards. **The 20B target remains unmet.**

## Ordinary absolute descendants in within-pass measurements (2026-11-06)

Commits `7bab2ab7c` and `55b347634` extend the shared within-pass grid/flex measurement cache to ordinary absolute HTML descendants. The snapshot owns their static-position/grid-area records, line/glyph payloads and rare data after producer scratch retirement. Final absolute sizing/positioning still executes. The root stays caller-owned; persistent layout caches retain their original guard. Only a bounded set of ordinary HTML tags is admitted, and containing/static-position dependencies must stay inside the captured subtree. Absolute roots, controls/specialized elements, generated content, fixed/sticky/shifted relative positions, anchors/calculated insets and external dependencies remain excluded.

The final policy waits for a second question before retaining a context. A matching cached entry that fails validation, or an absolute entry that fails post-layout validation, retires this context for the rest of the pass. Exact geometry keys and complete style revision, text, membership, font and image checks remain. Absolute subtrees explicitly fail the proof that external heights are unused, so height-relaxed reuse cannot apply. Admission state is released with the pass pool.

Final validation passes **12 guarded jobs / 416 test-function executions**: 52 selected functions, both policies, ordinary GC, no GC, poisoned preallocation and address/undefined-behavior sanitizers. Tests compare complete numeric/glyph/static/grid-area geometry with a separate unpooled algorithm before and after final absolute layout, including inline static positions, percentages, RTL/alignment, nested positioning, committed consumption, producer retirement, rare-data copy-on-write, mutations/raw aliases, containing-block changes and pool release. Two initial test attempts incorrectly required readmission after a style mutation despite stale absolute-text font projections; the corrected test demands invalidation and exact outputs while allowing safe fallback. Both rejected attempts and the passing earlier prototype selection are preserved.

| Component: 100 calls | Final control median | Final candidate median | Reduction |
| --- | ---: | ---: | ---: |
| Ordinary absolute child, grid | 8,425,672.5 | 2,223,441.5 | 73.6111% |
| Ordinary absolute child, flex | 5,476,414.0 | 2,027,056.5 | 62.9857% |
| Nested absolute child | 13,408,588.0 | 2,582,639.0 | 80.7389% |
| Plain grid control | 2,085,897.5 | 2,085,939.5 | -0.0020% |
| Plain flex control | 1,865,364.0 | 1,865,376.5 | -0.0007% |
| External containing block | 8,315,164.0 | 8,305,976.5 | 0.1105% |
| Fixed descendant | 8,315,595.0 | 8,315,176.5 | 0.0050% |
| Inset changes each call | 8,434,756.0 | 8,458,193.0 | -0.2779% |
| Fresh pool each call | 69,064,505.5 | 70,992,755.0 | -2.7920% |

Setup, first document layout/styles and one warm question are outside the component counter interval. The interval includes 100 probe creation/layout/release operations and any mutations, pool turnover and checksums. A separate final-absolute numeric/glyph oracle runs outside timing. Four observations per variant are retained. The immediate-admission prototype saves 64.8–82.2% on repeated eligible scenes but regresses 25.1266% with changing insets and 12.5800% with fresh pools; the final policy reduces those regressions to 0.2779% and 2.7920%. These are component totals, not a page attribution.

The production source preflight authenticates the final collector, dependency closure, input validation, delayed admission, retained-scope rejection, owned geometry and conservative height guard. The first preflight expected a symbolic absolute enum after preprocessing; V -prod emits numeric `((css__Positioning)(2))`. That attempt launched no browsers. The corrected preflight passes, and separate diagnostics observe the useful reuse marker only with the candidate; both Vox modes confirm Wasm lexer execution and bootstrap.

| Unprofiled frozen-page variant | Every retained launch-through-PNG count | Median |
| --- | --- | ---: |
| Retained full-layout control | 24,213,674,700; 24,231,495,382; 24,210,542,578; 24,233,397,083 | 24,222,585,041.0 |
| Absolute-descendant candidate | 24,240,110,557; 24,250,780,084; 24,214,104,062; 24,232,933,993 | 24,236,522,275.0 |

The candidate median is **0.0575% higher**. Conservative observed separation is **-40,237,506 instructions**. Ranges overlap; page credit and broad carry remain zero, so no new 5M broad checkpoint is due. The result does not demonstrate a whole-page gain.

All **20** captures pass complete content/button identity, JavaScriptCore bootstrap, exact unchanged per-engine pixels and normal browser/kernel exits. Executable `4c101683471d3cac7e38dc42222c043a42317c49004c678c686e079848aaff2f` and native libraries/tools/fixture stay fixed under one nonblocking shared publication lease. Capture/controller guards exit zero and verify PID adoption; comparison drivers return one for the unmet Brave threshold. This uses the latest completed single-C-unit V -prod bundle, with no copied app or manual build request.

The same one-time SOCKS capture and original scripts/references, private profiles/caches, 1024×768 scale two and five-second unfocused settle remain fixed. Counts cover coalition creation through completed encoded document PNG, including startup/window setup; Brave also includes CDP delivery. OS filesystem/shader caches remain retained; GPU/outside-coalition work remains excluded. Four control/candidate pairs are diagnostic, below seven-pair acceptance. No live-site or isolated rendering claim follows.

The candidate median remains **4,236,522,275.0 instructions above 20B**. The [verification receipt](performance/chatgpt-absolute-measurements-verification-20261106.json) retains every component/prototype result, failed test/preflight, source witness, guard, PNG, counter, command and identity. **The 20B target and original 5%-below-Brave target remain unmet.**

## Inner measurements of ordinary absolute roots (2026-11-06)

Commit `2cbfbfeef` admits ordinary absolute grid/flex roots to the same bounded within-pass inner measurement cache. The caller still owns and recomputes outer sizing/positioning; the cache restores local descendant geometry and grid tracks only. Complete root dimensions, edges, constraints, immediate containing-block dimensions/definiteness and external size bases remain in the key. Absolute roots fail the unused-height proof, so relaxed external-height matching cannot apply. Non-root absolute dependencies must still remain inside the subtree. Persistent caches and specialized elements/positions retain their guards.

The final **12 guarded jobs / 440 test-function executions** pass: 55 functions, two policies, ordinary GC, no GC, poisoned preallocation and address/undefined-behavior sanitizers. Additional tests compare numeric/glyph/static/grid-area geometry before and after full outer absolute positioning, including changed external dimensions, RTL, auto/percentage insets, nested absolute children, committed consumption, root style mutation and caller-owned static rectangles. The first test/component oracle omitted the external block for static-position adjustment and correctly tripped the subtree scope check; the repaired harness explicitly supplies that context without weakening engine guards. Both failed attempts remain archived.

| Inner-layout component: 100 calls | Control median | Candidate median | Reduction |
| --- | ---: | ---: | ---: |
| Absolute grid root | 9,880,896.5 | 1,983,535.0 | 79.9256% |
| Absolute flex root | 6,587,773.0 | 1,735,460.0 | 73.6563% |
| Nested absolute root | 10,409,233.0 | 2,296,674.0 | 77.9362% |
| Alternating external width | 10,045,291.0 | 2,291,395.5 | 77.1894% |
| Root inset changes each call | 9,892,102.5 | 9,969,258.5 | -0.7800% |
| Fresh pool each call | 77,102,979.0 | 79,239,182.0 | -2.7706% |
| Plain grid control | 1,993,244.0 | 1,993,249.0 | -0.0003% |
| Plain flex control | 1,772,710.5 | 1,772,735.5 | -0.0014% |
| Fixed root, excluded | 9,880,935.5 | 9,880,910.5 | 0.0003% |

Setup, initial document layout/styles and one warm question are excluded. The counter interval includes 100 inner probe create/layout/release operations and mutations/pool turnover/checksums. Full outer absolute positioning and an independent unpooled numeric/glyph oracle run outside timing. Four observations per variant retain the changing-inset and fresh-pool regressions. No component count is extrapolated to the page.

Completed production executable `f8fa18eac7016b66459b67811bcf509141983f0948ac801ae1bc8463d6aa04f2` contains the final code and passes sealed-source proof. Four fresh Vox/Brave diagnostics pass full content/button identity, JavaScriptCore bootstrap, exact unchanged per-engine pixels and normal browser/kernel exits. Both Vox variants confirm Wasm lexer execution. **Neither Vox variant emits the useful absolute-root reuse marker.** The path audit therefore rejects with controller/guard exit one, while PID adoption succeeds and identities remain fixed. No unprofiled matched comparison is launched.

The original one-time SOCKS capture/scripts/references, fresh private profiles/caches, 1024×768 scale two and five-second unfocused settle remain fixed. The latest completed single-C-unit V -prod bundle and libraries stay pinned under a nonblocking shared publication lease; no app is copied or build manually requested. Diagnostic counters supply no optimization credit. OS filesystem/shader caches remain retained; GPU/outside-coalition work remains excluded.

Page credit and broad carry remain zero; no new 5M broad checkpoint is due. The latest complete matched result remains **24.237B candidate versus 24.223B control** for ordinary absolute descendants, with overlapping ranges. The [verification receipt](performance/chatgpt-absolute-root-measurements-verification-20261106.json) retains both failed harnesses, all final tests/components, source witnesses, commands, guards and four audited captures. **The 20B target and original 5%-below-Brave target remain unmet.**

## Main-thread instructions separated from concurrent work (2026-11-06)

Commits `f30e39128` and `74cea9071` add a separate opt-in main-thread counter stream and reconciliation tool. [XNU defines the calling-thread counter ABI](https://github.com/apple-oss-distributions/xnu/blob/main/bsd/sys/resource_private.h). The adapter weak-imports the SPI, checks the 16-byte layout, and fails closed when unavailable or zero. Existing process/coalition readings remain independent. Native capture records matching main-thread PNG checkpoints; no thread count substitutes for a process count in performance acceptance.

Validation passes **21 successful guarded jobs**, **144 V test-function executions**, native O2/ASan/UBSan separation/error tests and **28 parser tests**. Actual native worker probes record roughly 35M worker instructions while the waiting main thread records about 50K–93K. All four V storage/GC modes have matching and balanced process/thread scope IDs; disabled and process-only runs emit no thread scopes. Unavailable/missing/malformed/crossing/regressing traces are rejected. The initial reserved V variable and copied controller allocator-source check are retained, and the controller continuation executes the already-compiled sanitizer binary without repeating completed checks.

The completed executable `9323ac1487ca70d40d7edf5c6f282a19faad57b74cab8d1201a1c5f078ed020d` passes source proof and all four fresh content/button/bootstrap/pixel/browser/kernel audits. The dual trace totals **27,755,338,707** coalition instructions, with **24,064,901,879** cumulative instructions on the main thread and **3,690,436,828** in the signed remainder. The separate untraced observation is **24,227,403,169**. One observation per mode cannot estimate tracing overhead or establish optimization acceptance. No value is scaled to the untraced run, historical 29B totals or the 20B target.

The main-thread style scope records **4,335,621,050** instructions. Module-completion and JS/bindings scopes together record **5,443,528,378** on that thread; those phases also include native host/source/callback work and are not a pure JavaScript-engine total. The 3,690,436,828 remainder includes other threads, helpers and endpoint sampling differences; it cannot be assigned wholesale to JavaScript.

| Exclusive main-thread stage / explicit residual | Calls | Instructions | Share of traced coalition total |
| --- | ---: | ---: | ---: |
| style_update | 1,009 | 4,335,621,050 | 15.6209% |
| other_threads_helpers_and_endpoint_skew | 0 | 3,690,436,828 | 13.2963% |
| javascript_module_completion | 264 | 3,351,384,879 | 12.0747% |
| browser_main | 1 | 2,470,842,828 | 8.9022% |
| javascript_execution_and_bindings | 1,931 | 2,092,143,499 | 7.5378% |
| absolute_positioned_layout | 11 | 1,871,842,080 | 6.7441% |
| paint_layer_transition | 103 | 1,787,885,705 | 6.4416% |
| platform_timer_delivery | 2,454 | 644,056,641 | 2.3205% |
| css_parsing | 11 | 555,771,161 | 2.0024% |
| paint_leaf_text | 222 | 554,267,938 | 1.9970% |
| gpu_frame_finalization | 17 | 399,689,762 | 1.4400% |
| paint_leaf_fill | 160 | 362,083,574 | 1.3046% |
| frame | 504 | 357,209,708 | 1.2870% |
| frame_preparation | 504 | 353,453,794 | 1.2735% |
| background_resource_completion | 504 | 348,340,399 | 1.2550% |
| paint_leaf_shadow | 27 | 344,792,903 | 1.2423% |
| paint_leaf_border | 89 | 324,552,038 | 1.1693% |
| document_layout | 1,000 | 296,205,261 | 1.0672% |
| html_networking_task | 533 | 253,287,930 | 0.9126% |
| html_rendering_task | 489 | 238,196,503 | 0.8582% |
| paint_leaf_svg | 166 | 232,959,498 | 0.8393% |
| html_event_loop | 1,270 | 232,466,406 | 0.8376% |
| native_raster_replay | 504 | 217,388,281 | 0.7832% |
| native_document_replay | 504 | 199,842,597 | 0.7200% |
| navigation_html_parsing | 1 | 182,892,953 | 0.6589% |
| unscoped_main_thread | 0 | 164,761,884 | 0.5936% |
| paint_command_dispatch | 17 | 152,427,005 | 0.5492% |
| layout_tree_construction | 9 | 134,360,729 | 0.4841% |
| viewport_relayout | 7 | 130,234,848 | 0.4692% |
| flow_layout | 11 | 122,466,660 | 0.4412% |
| stationary_raster_finish | 504 | 117,357,040 | 0.4228% |
| paint_command_recording | 19 | 111,918,882 | 0.4032% |
| script_runtime_setup | 1 | 107,364,826 | 0.3868% |
| native_frame_bitmap | 504 | 101,333,461 | 0.3651% |
| native_frame_presentation | 504 | 91,095,203 | 0.3282% |
| stationary_raster_probe | 496 | 90,509,557 | 0.3261% |
| browser_tab_frame | 504 | 87,111,269 | 0.3139% |
| paint_leaf_effect_end | 26 | 86,564,803 | 0.3119% |
| script_state_replay | 1,003 | 71,537,509 | 0.2577% |
| native_window_initialization | 1 | 70,940,628 | 0.2556% |
| document_install | 1 | 57,428,886 | 0.2069% |
| html_other_task | 226 | 55,064,822 | 0.1984% |
| browser_chrome | 511 | 43,793,841 | 0.1578% |
| scroll_raster_probe | 17 | 43,625,406 | 0.1572% |
| html_rendering_opportunity | 504 | 31,193,279 | 0.1124% |
| layout_geometry | 11 | 30,804,685 | 0.1110% |
| raster_frame_commit | 17 | 29,983,802 | 0.1080% |
| animation_driver | 504 | 22,684,679 | 0.0817% |
| png_encoding | 1 | 18,660,878 | 0.0672% |
| stationary_raster_eligibility | 496 | 16,868,704 | 0.0608% |
| native_frame_context | 504 | 15,472,635 | 0.0557% |
| raster_frame_setup | 17 | 14,964,397 | 0.0539% |
| initial_resource_preload | 1 | 8,728,282 | 0.0314% |
| html_posted_message_task | 17 | 8,164,127 | 0.0294% |
| style_computation | 29 | 6,923,862 | 0.0249% |
| capture_snapshot | 1 | 5,875,085 | 0.0212% |
| raster_tile_setup | 17 | 3,556,690 | 0.0128% |
| paint_leaf_effect_begin | 26 | 1,332,976 | 0.0048% |
| html_timer_task | 5 | 907,387 | 0.0033% |
| relative_positioned_layout | 11 | 750,314 | 0.0027% |
| viewport_raster_plan | 17 | 562,200 | 0.0020% |
| stationary_blank_probe | 8 | 310,108 | 0.0011% |
| capture_conversion | 1 | 83,142 | 0.0003% |

| Total | | 27,755,338,707 | 100% |

The [process table](performance/chatgpt-thread-load-stages-production-r1-traced-20261106.json) remains separately available. Each stream subtracts its own nested children and clips open scopes at its own PNG reading. Inclusive rows overlap. Per-stage process-minus-main differences are not additive worker counts: the counter reads are interleaved and instrumentation is charged differently between parent/child self intervals. The residual is explicitly qualified rather than labeled as measured JS or helper work.

The traced and untraced runs complete **504** and **506** frame checkpoints. Neither result is normalized by frame count. The same original SOCKS fixture/scripts/references, 1024×768 scale two, five-second unfocused settle, fresh private profiles/caches and retained OS filesystem/shader caches apply. One current completed single-C-unit V -prod executable/libraries/tools/fixture stays fixed under a nonblocking shared publication lease. No app is copied or build manually requested. GPU/outside-coalition work remains excluded.

The [verification receipt](performance/chatgpt-thread-load-stages-verification-20261106.json), [main-thread JSON](performance/chatgpt-thread-load-stages-production-r1-main-thread-20261106.json) and [CSV](performance/chatgpt-thread-load-stages-production-r1-main-thread-20261106.csv) retain every exact count, old/new table, command, source witness, counter, PNG, memory guard and failed attempt. Both additive 63-row tables sum exactly to the same captured total. No page savings or broad carry are credited. The latest complete unprofiled matched comparison remains 24.237B candidate versus 24.223B control with overlapping ranges. **The 20B target remains unmet.**

## Style recomputation causes on the frozen page (2026-11-06)

The independent main-thread budget identifies style updates as a substantial cost. Two fresh captures enable existing runtime style-cause/element diagnostics; the second also enables bounded invalidation-source examples. Both pass complete content/button/bootstrap identity, exact unchanged reference pixels, normal browser exits and stable input identities under their publication leases. No source change, copied app or manual build is required.

| Recompute cause | First capture events | Second capture events |
| --- | ---: | ---: |
| Full document style update | 2,681 | 2,681 |
| Explicit dirty flag | 1,909 | 1,909 |
| Parent display changed | 1 | 1 |
| Ancestor requested descendant recomputation | 433 | 459 |
| Custom-property dependent | 298 | 370 |
| if() media dependency | 0 | 0 |
| Font-only refresh succeeded | 0 | 0 |
| Font-only fallback | 0 | 0 |

Each capture reports **1,909 explicit dirty events** across **342 label strings**. The same URL/tag/ID/class label can describe multiple elements and repeated updates. Link elements with empty ID/class account for 553 events, paths 239, groups 79 and use elements 61. These are not instruction shares or evidence that any particular update can be skipped. The bounded source trace observes stylesheet replacement/addition, DOM insertion/removal, shadow-root installation and attribute changes, including link `rel` and document data attributes. A full document style pass can legitimately be required after stylesheet changes; source examples are capped at eight events per source/reason key and cannot establish exact causal totals.

The [verification receipt](performance/chatgpt-style-causes-verification-20261106.json) preserves both raw logs, commands, source proofs, PNGs, audits and memory guards. The next style investigation must distinguish required cascade updates from avoidable recomputation while preserving selector, inherited/custom-property, font, shadow and live stylesheet behavior. No optimization cohort or new 5M broad checkpoint follows from these logs. **The 20B target remains unmet.**

## Direct em/rem computed-longhand reuse toward 20B (2026-11-06)

Implementation `4c0b1dff7` extends the synchronous computed-longhand cache to direct typed `em`/`rem` lengths. The current-page eligibility diagnostic recorded these declarations among the rejected inputs, including margins, padding, borders, gaps, widths and font sizes. Its content, bootstrap and exact pixels pass. Its eight main style timing calls round to zero milliseconds, so those timings provide no useful instruction attribution. The earlier additive hardware-counter table remains the stage budget.

Font-relative hits validate the complete inherited/cascaded snapshots plus viewport, cached and live root sizes, optional unrounded sizes and font policy. Glyph-relative units, line-height units, calculations and composite relative values remain on full computation. Restores rebuild a fresh specified-value map from the current declarations and retain the current raw font-size source, preserving later inherited refresh after cache retirement. Admission hints are bounded at 512; a changed root/policy environment sends relative declarations to full computation for the remaining batch.

All **440 final focused test executions** pass: 55 functions under both runtime policies in ordinary GC, no GC, poisoned preallocation and AddressSanitizer/UndefinedBehaviorSanitizer. They compare every longhand and dependency flag with an independent computation and cover raw typed mutations, fractional live root changes, both font policies, original/current ownership, inherited refresh, bounded admission and batch retirement. The initial specified-map rejection and the later test that incorrectly expected immediate admission after reset remain retained as failures.

The component measures 100 computations after setup and one warm call, with four observations per variant on the same optimized executable. Each case independently checks full computed values outside the interval. Every attempt is retained; positive values below mean fewer observed instructions.

| Component | Initial prototype | Delayed admission | Final bounded admission |
|---|---:|---:|---:|
| absolute | -0.218% | -0.362% | -0.816% |
| em | +68.098% | +65.806% | +65.493% |
| rem | +69.002% | +66.875% | +66.589% |
| mixed | +72.039% | +69.767% | +69.489% |
| unsupported | -0.027% | -0.068% | +0.367% |
| changing-own | +67.737% | +64.494% | +64.839% |
| changing-parent | +55.586% | +52.436% | +53.016% |
| changing-root | -67.679% | +0.397% | +0.543% |
| fresh-batch | -57.230% | -15.539% | -1.667% |

The first version regresses substantially for changing roots and fresh batches. The final version retains a 1.667% fresh-batch regression and a 0.816% absolute-case regression. These component gains and regressions are not scaled into page savings.

The latest completed canonical production executable `c05715c149c8a3f7b70644bb425bfdcd740e3cc0f37c59254bae74374b4dd6a5` uses `single` C compilation with production source conditions. A nonblocking shared publication lease pins it across the diagnostic and matched cohort. No bundle or source tree is copied and no separate manual build is requested. The final source proof and candidate-only restore marker pass. Both diagnostic Vox captures and both Brave captures pass all required audits.

An earlier cohort completed four valid diagnostic captures and fifteen matched captures, then rejected the entire partial comparison after the shared `tools/hacker_news_browser_instructions.py` changed (SHA-256 `01f2b2f0bc3536770a3d6426d6a9157eda5190008ff69de0b5cf069f6f522a43` → `83cd6c2ba6a6c86b14c2acff0eb7152ac72277c49dc26c470c1055bc6ab351c3`). Every raw observation remains archived, including the 24.78B candidate outlier. It earns no performance credit. A fresh complete cohort follows with current inputs pinned.

The unprofiled comparison retains the original SOCKS bytes/scripts, original-origin replay, empty private profiles/caches, 1024×768 viewport at scale 2, five-second unfocused settle and existing references. The scope is exclusive coalition creation through encoded document PNG, including startup/window setup and Brave CDP delivery; GPU/outside-coalition work is excluded. OS filesystem/shader caches remain retained. All sixteen matched captures pass content, bootstrap, button, exact per-engine reference pixels and browser/kernel exits. Host timestamps/load, helper identities and memory adoption are retained in the raw reports.

| Pair | Vox control instructions | Vox candidate instructions |
|---|---:|---:|
| 1 | 24,275,859,089 | 24,193,996,190 |
| 2 | 24,204,036,664 | 24,076,447,555 |
| 3 | 24,437,385,647 | 24,411,277,561 |
| 4 | 24,490,842,410 | 23,710,406,024 |

Medians: **24,356,622,368 control → 24,135,221,872.5 candidate**, an observed **+0.909% reduction**. Conservative separation `min(control lower) − max(candidate upper)` is **-207,240,897** instructions. The ranges overlap; no whole-page saving is credited and no new 5M broad checkpoint is due. Carry remains zero.

The candidate median remains **4,135,221,872.5 instructions above 20B**. Four pairs cannot establish seven-pair acceptance or live-site performance. The [verification receipt](performance/chatgpt-font-size-longhands-verification-20261106.json) retains focused checks, every component/prototype result, failed tests, source witnesses, commands, counters, memory guards, PNGs and authenticated archives. **The 20B target and original 5%-below-Brave target remain unmet.**

## Borrow selector buckets with one map lookup (2026-11-06)

Implementation `3e1be7006` removes the presence check followed by a second fetch for matching selector buckets. String buckets (class, ID, tag and attribute) and pseudo-element buckets now use one optional lookup. The ordered collector and iterator borrow the same array header synchronously from the live RuleCache; a present empty vector remains distinct from an absent key. There is no retained result cache, new mutation epoch or array copy. `VOX_RETAIN_RULE_BUCKET_DOUBLE_LOOKUPS=1` selects the former two-lookup behavior inside the same helper envelope.

All **208 focused test executions** pass: 26 functions under both lookup policies in ordinary GC, no GC, poisoned preallocation and AddressSanitizer/UndefinedBehaviorSanitizer. Tests cover borrow pointer identity, zero caller-arena allocation, empty/missing entries, replacement/removal, retained matching results, bucket order, quirks folding, pseudo metadata, shadow-host rules and candidate/workspace lifetimes. Generated C confirms exactly one `map__get_check()` per candidate helper, no array cloning, and use by both collector and iterator.

The component uses the first 128 distinct identifier class tokens from the original frozen HTML (body SHA-256 `446498cdb6bca7b8d06c58bb9245168b5790315ca9ff69f64cf1318491092808`). Setup and parsing stay outside the counters; each lookup case performs 65,536 lookups and the full collector case performs 100 collections after one warm call. Four alternating observations per variant retain all raw counts. Checksums, full result order and borrow ownership are verified. These component results do not establish page savings.

| Component | Control median | Candidate median | Observed reduction |
|---|---:|---:|---:|
| hits | 17,944,024.5 | 9,370,559 | +47.7789% |
| misses | 2,238,932 | 2,238,919.5 | +0.0006% |
| mixed | 12,462,552.5 | 8,146,895.5 | +34.6290% |
| empty | 17,943,990.5 | 9,370,550.5 | +47.7789% |
| candidate-collection | 24,888,387.5 | 23,300,960 | +6.3782% |

The first available production bundle lacked the helper and was not used to validate the change. The shared build already running contained its final sealed source; no duplicate manual build was requested. The completed executable `19df77569135e21e7cea672edef8ed913996776ba381c3d34a8de62865ce8a1d` uses `single` C compilation with production source conditions. A nonblocking shared publication lease pins the canonical bundle across the diagnostic and matched captures. Both helpers and both consumers pass sealed-source proof. Only the candidate emits the executed-hit marker; both Vox captures also prove the Wasm module lexer executes without fallback. All four diagnostic captures pass content, bootstrap, button, exact reference pixels and browser/kernel exits.

The unprofiled cohort retains the original SOCKS bytes/scripts, original-origin replay, empty private profiles/caches, 1024×768 viewport at scale 2, five-second unfocused settle and existing references. The boundary is exclusive coalition creation through encoded document PNG, including startup/window setup and Brave CDP delivery. GPU/outside-coalition work is excluded; OS filesystem/shader caches remain retained. All sixteen matched captures pass content, bootstrap, button, exact per-engine reference pixels and browser/kernel exits. Input hashes, host timestamps/load, owned helpers and memory-guard adoption remain in the raw reports.

| Pair | Vox control instructions | Vox candidate instructions |
|---|---:|---:|
| 1 | 24,105,378,690 | 24,187,900,347 |
| 2 | 24,082,856,210 | 24,076,164,649 |
| 3 | 24,177,150,750 | 24,367,649,373 |
| 4 | 23,925,983,459 | 24,228,506,698 |

Medians: **24,094,117,450 control → 24,208,203,522.5 candidate**, an observed **0.474% increase**. Conservative separation `min(control lower) − max(candidate upper)` is **-441,665,914** instructions. The ranges overlap, so no whole-page saving is credited and no new 5M broad checkpoint is due. Carry remains zero.

The candidate median remains **4,208,203,522.5 instructions above 20B**. Four pairs cannot establish seven-pair acceptance or live-site performance. The [verification receipt](performance/chatgpt-borrowed-rule-buckets-verification-20261106.json) retains source witnesses, all focused/component checks, every raw observation, commands, memory guards, counters, PNGs and authenticated archives. **The 20B target and original 5%-below-Brave target remain unmet.**

## Refreshed stage budget and GPU eligibility diagnostic (2026-11-06)

The completed executable `dd40e76bc0f031a26601a9c435bd8ee229b8ad3f0c4f402cf194cecce695118f` uses a single C unit with V `-prod`. Four fresh captures pass content, bootstrap, button, exact reference pixels and browser/kernel exits. Both Vox captures execute the Wasm lexer without fallback. The main-thread THSC_CPI stream and existing process stream independently reconcile to the same coalition PNG endpoint. The job was prepared when a parallel bundle was current, but publication switched before its lease acquisition. The actual saved receipt identifies a single-unit build, whose frozen C source independently verifies all counter paths; binary/runtime stream proofs also pass. The historical artifact names retain the original job label. The first preflight mistakenly required a snapshot function absent as a standalone binary symbol; it launched no browser and remains retained.

The traced total is **27,749,783,878 coalition instructions**, including **24,127,539,461 main-thread cumulative instructions** and a signed remainder of **3,622,244,417**. The separate untraced observation is **24,402,272,741**. The remainder includes other threads/helpers and endpoint skew, and is not isolated JavaScript. One observation per mode cannot estimate tracing overhead or establish acceptance. No mixed-C-mode delta earns optimization credit.

| Exclusive main-thread stage / residual | Instructions | Share of traced total |
|---|---:|---:|
| style_update | 4,350,255,692 | 15.677% |
| other_threads_helpers_and_endpoint_skew | 3,622,244,417 | 13.053% |
| javascript_module_completion | 3,375,884,885 | 12.165% |
| browser_main | 2,472,647,673 | 8.911% |
| javascript_execution_and_bindings | 2,100,737,978 | 7.570% |
| paint_layer_transition | 1,897,082,567 | 6.836% |
| absolute_positioned_layout | 1,867,167,305 | 6.729% |
| css_parsing | 561,319,011 | 2.023% |
| paint_leaf_text | 559,529,600 | 2.016% |
| platform_timer_delivery | 536,412,634 | 1.933% |
| gpu_frame_finalization | 407,011,808 | 1.467% |
| paint_leaf_fill | 361,109,632 | 1.301% |

All 63 additive rows are retained in the [full table](performance/chatgpt-parallel-load-stages-production-r2-main-thread-20261106.csv) and [JSON](performance/chatgpt-parallel-load-stages-production-r2-main-thread-20261106.json); they sum exactly to the traced total. The original fixture/scripts/references, fresh profiles/caches, original-origin replay, 1024×768 scale two, five-second unfocused settle, retained OS caches and launch-through-encoded-PNG boundary stay fixed. GPU/outside-coalition work remains excluded.

The separate optional nested-GPU/text-compositing probe also completes all four content/pixel/normal-exit audits, but emits no actual nested-layer marker in either variant. Its eligibility gate is therefore rejected and receives no performance credit. The selected single-unit executable’s frozen source explicitly disables non-reused full-frame GPU canvas while automatic screenshot delay is present. Its bounded batches report zero draws. Enabling those existing switches alone cannot validate nested GPU compositing on this capture workload; no production default or measurement boundary was changed.

The [verification receipt](performance/chatgpt-parallel-load-stages-verification-20261106.json) retains the failed preflight, both diagnostics, raw counters/logs, source/binary proofs, PNGs, guards and authenticated archives. These are optimization leads only. Page credit and broad carry remain zero; the 20B target remains unmet.

## Root-relative border-radius longhand reuse toward 20B (2026-11-06)

Implementation `5cb1c8303` extends the synchronous longhand reuse path to direct border-radius pairs containing `rem` and existing supported scalar components. It reuses the exact horizontal/vertical/elliptical snapshot and hash, plus guarded cached/live root sizes, optional fractional size, viewport and font policy. Calculations, `em`, glyph/line-height/container units and list-wrapped relative radii retain ordinary computation. The original page eligibility log includes these `rem` radii.

The initial prototype also admitted `em`, but the ownership fixture found that the existing radius computation has no radius inheritance-source record. That fixture dereferenced the absent map and exited 139; an earlier compile also caught a missing fixture argument. Both failed attempts remain retained. The final implementation admits root-relative `rem` only and preserves the ordinary no-map state. Published output remains independent after cache retirement, replacement of an old input radius, and verified in-place mutation of an old percentage leaf.

All **480 final focused test executions** pass: 60 functions under both radius policies in ordinary GC, no GC, poisoned preallocation and AddressSanitizer/UndefinedBehaviorSanitizer. They compare every longhand and dependency flag against independent full computation and cover both font policies, fractional root changes, parent changes, horizontal/vertical/elliptical mutation, output lifetime, mixed percentages and excluded units.

The component measures 100 computations after setup and one warm call, retaining four alternating observations per variant. Every case validates full computed values outside the counters. Both prototype attempts and all raw counts remain archived; component gains are not scaled into page savings.

| Component | Control median | Final candidate median | Observed reduction |
|---|---:|---:|---:|
| absolute | 2,404,503 | 2,422,613 | -0.753% |
| em | 7,988,642.5 | 8,008,580.5 | -0.250% |
| rem | 8,069,525.5 | 2,588,866 | +67.918% |
| mixed | 8,104,696.5 | 2,583,573 | +68.123% |
| unsupported | 9,075,427.5 | 8,961,808.5 | +1.252% |
| changing-own | 8,137,230 | 2,724,914.5 | +66.513% |
| changing-parent | 8,088,215 | 3,676,067.5 | +54.550% |
| changing-root | 8,059,661 | 8,009,058 | +0.628% |
| fresh-batch | 8,066,310.5 | 8,174,546.5 | -1.342% |

The excluded `em` case stays on full computation. The final component retains a **1.342% fresh-batch regression** and a **0.753% absolute-radius regression**; they receive no optimization credit.

The first available bundle lacked the final rem-only marker. A subsequent completed canonical executable `0e59c6e2b34951b099bab844a519e52074dbb6607fc2aa1c50e90bcfbe71c9b9` contains the final code and uses `single` C compilation with production source conditions. Its frozen C proves rem-only eligibility, exact shape snapshot/match/hash integration, root-environment guards and restore diagnostics. The candidate-only actual restore marker and Wasm module lexer path pass separately. A nonblocking shared publication lease pins the same bundle throughout; no app/source tree is copied and no duplicate manual build is queued. All four diagnostic captures pass complete content/bootstrap/button audits, exact reference pixels and browser/kernel exits.

The unprofiled cohort keeps the original SOCKS fixture/scripts/references, original-origin replay, empty private profiles/caches, 1024×768 scale two and five-second unfocused settle. The boundary remains exclusive coalition creation through encoded document PNG, including startup/window setup and Brave CDP delivery. OS filesystem/shader caches are retained; GPU/outside-coalition work is excluded. All sixteen matched captures pass complete audits, exact per-engine reference pixels and normal browser/kernel exits. Commands, helper ownership, host load/timestamps and memory adoption remain in the raw reports.

| Pair | Vox control instructions | Vox candidate instructions |
|---|---:|---:|
| 1 | 24,551,509,458 | 24,511,026,638 |
| 2 | 24,487,920,092 | 24,244,194,285 |
| 3 | 24,433,888,209 | 24,438,226,761 |
| 4 | 24,485,550,587 | 24,532,187,965 |

Medians: **24,486,735,339.5 control → 24,474,626,699.5 candidate**, an observed **+0.049% reduction**. Conservative separation `min(control lower) − max(candidate upper)` is **-98,299,756** instructions. The ranges overlap, so no whole-page saving is credited and no new 5M broad checkpoint is due. Carry remains zero.

The candidate median remains **4,474,626,699.5 instructions above 20B**. Four pairs cannot establish seven-pair acceptance or live-site performance. The [verification receipt](performance/chatgpt-font-radius-longhands-verification-20261106.json) retains all focused/component attempts, failures, source witnesses, commands, counters, memory guards, PNGs and authenticated archives. **The 20B target and original 5%-below-Brave target remain unmet.**

## Opt-in GPU capture experiment toward 20B (2026-11-06)

Implementation `1a9dc0764` adds `VOX_ENABLE_GPU_CANVAS_CAPTURE` so an explicit diagnostic can exercise the existing full-frame GPU canvas during automatic PNG capture. Production defaults stay unchanged. The opt-in bypasses only the automatic-capture exclusion; explicit full-frame disable, the user GPU setting, active-frame checks, reuse and the 64 MiB size limit retain precedence. Native switches test environment-variable presence, so controls remove them entirely.

All **16 final guarded native checks** pass, including optimized and AddressSanitizer/UndefinedBehaviorSanitizer builds, two expected wrong-backend rejections, ordinary rendering, offscreen text layers and failed readback/transfer paths. The real host begin/end wrapper produces **28 exact GPU-versus-GPU frames and 34 GPU draws** across both builds. These native comparisons do not establish CPU-reference page equality. Six additional nested-layer/failure checks pass under their existing allowances. The controller syntax error and both initial fixture assertion failures remain archived. Consumed compiler/generation inputs and loaded backend identities are verified; changed unconsumed headers are reported separately.

Separate frozen-page diagnostics retain each attempted policy:

| Candidate switches, in addition to capture opt-in | Full-frame contexts | Nested layers | GPU draws | Fixed page pixels | Result |
|---|---:|---:|---:|---|---|
| None | 4 | 0 | 0 | Exact | Ineligible: no GPU drawing |
| Nested layers + text composites | 4 | 40 | 316 | 455,850 differing pixels (14.4911%) | Rejected |
| Offscreen pixel layers + text composites | 4 | 0 | 13 | Exact | Eligible for measurement |
| Refreshed offscreen/text diagnostic on comparison build | 4 | 0 | 13 | Exact | Eligible for measurement |

The nested variant loses the composer's rounded background, border and shadow. Its maximum channel error is 43, with difference bounds `520,590 1528×852`; references and tolerances were not changed. All content audits and normal browser/kernel exits pass, but this pixel failure invalidates that policy. The offscreen variant preserves CPU layer rasterization and composites their pixels on the GPU. Its separate diagnostic verifies actual GPU draws and the Wasm module lexer without fallback; controls emit no full-frame/draw markers. Instrumented counts receive no performance credit.

The unprofiled comparison uses executable `57b5b24108d1e21d52e04909206ccf3509d32a4906560d31d5ac34d8dc7c8660`, single C compilation with V production source conditions and the recorded GG default/backend linkage. A nonblocking shared publication lease pins this canonical bundle across the refreshed diagnostic and comparison. All sixteen matched captures pass complete content/bootstrap/button audits, exact per-engine reference pixels and normal browser/kernel exits. The comparison driver returns 1 because its Brave advantage gate fails; individual captures, the enclosing validity controller and memory guard return zero. Source proof, binary markers, executable/native-library/tool/fixture hashes, raw counters, owned helpers, memory adoption and host contention are retained.

The original one-time SOCKS capture, author scripts and references remain fixed. The workload keeps original-origin replay, empty private profiles/caches, 1024×768 at scale two, five-second unfocused settle and retained OS filesystem/shader caches. Exclusive coalition creation through encoded document PNG includes startup/window setup and Brave CDP delivery; GPU/outside-coalition work is excluded. The candidate enables capture, offscreen-layer and text-composite switches together; controls omit all three and the nested switch. Performance diagnostics are absent from both variants.

| Pair | Vox default control instructions | Vox offscreen-GPU candidate instructions |
|---|---:|---:|
| 1 | 25,090,155,444 | 26,992,704,661 |
| 2 | 24,849,539,460 | 25,396,307,554 |
| 3 | 24,337,941,655 | 26,192,087,477 |
| 4 | 24,694,299,463 | 25,326,118,838 |

Medians: **24,771,919,461.5 control → 25,794,197,515.5 candidate**, an observed **4.127% increase**. Conservative separation `min(control lower) − max(candidate upper)` is **-2,654,763,006 instructions**. Every candidate exceeds every control in this cohort. The policy earns no saving and remains opt-in. No 5M broad checkpoint is due; carry stays zero. Four pairs do not establish seven-pair acceptance or live-site performance, and differences across earlier probe builds receive no credit.

The [verification receipt](performance/chatgpt-gpu-capture-verification-20261106.json) authenticates the [focused checks](performance/chatgpt-gpu-capture-focused-verification-20261106.json), three retained page probes, refreshed diagnostic, matched cohort and all evidence archives. **The 20B target and original 5%-below-Brave target remain unmet.**

## Font-refresh guard parent reuse toward 20B (2026-11-06)

Implementation `089ebba87` resolves the inheritance parent once during each synchronous font-refresh guard. Every property still reads the live non-animated parent store, including explicit `inherit` on normally non-inherited properties. Root-size rejection remains before the lookup. Reparenting, inheritance overrides and pseudo-elements are resolved again on the next inspection; no parent or result survives the call. `VOX_RETAIN_FONT_REFRESH_PARENT_LOOKUPS` retains the original per-property lookup control.

All **400 final focused test executions** pass: 50 functions under both policies in ordinary GC, no GC, poisoned preallocation and AddressSanitizer/UndefinedBehaviorSanitizer. Twelve guarded compile/runtime jobs cover all-longhand pointer comparisons, missing parents/styles, live parent replacement, reparenting, overrides, pseudo inheritance, explicit non-inherited inputs, in-place payload changes, actual font completions, pending-face visibility, transition rejection and retained geometry. The first mutation fixture incorrectly treated `canvastext` and `black` as identical typed inputs; its failed run remains retained. The corrected fixture clones the exact child value into a distinct parent box before mutating it.

The component performs 3,000 guards after setup and a warm call, retaining four alternating observations per variant and checking boolean outcomes outside the counters. Source and executable hashes remain pinned. The component harness did not poll native-library identities during its samples, so these remain component diagnostics; they cannot establish production page savings.

| Component | Control median | Candidate median | Observed reduction |
|---|---:|---:|---:|
| normal-noop | 68,226,637 | 62,026,967 | +9.087% |
| font-relative-noop | 68,539,947 | 62,335,941.5 | +9.052% |
| explicit-inherit | 69,249,123.5 | 62,892,926 | +9.179% |
| no-inherited-properties | 3,660,567 | 3,645,554.5 | +0.410% |
| changed-parent-size | 486,567 | 471,554.5 | +3.085% |
| changed-inherited-color | 2,364,579.5 | 2,133,554.5 | +9.770% |
| changed-root-size | 174,567 | 174,554.5 | +0.007% |
| missing-style | 135,567 | 135,542 | +0.018% |

The latest completed canonical executable `54133db57b84c2867269eee27fe3da8e50581c2ffeeca06e009e0957ee912ffd` uses `single` C compilation with V production source conditions. Sealed-source proof confirms one guard parent lookup, the root-size early rejection and both value-read sites. A nonblocking publication lease pins executable/native-library/tool/fixture identities across four fresh Vox/Brave captures. All four pass complete content/bootstrap/button audits, exact unchanged per-engine reference pixels and normal browser/kernel exits; both Vox captures execute the Wasm lexer without fallback.

**Neither Vox capture emits the new parent-reader marker.** The candidate therefore fails eligibility on this workload. The controller and memory guard return 1; each individual browser/kernel audit returns zero. The unprofiled four-pair driver is not launched. Instrumented counts are retained without attributing a page delta, and the prepared matched/broad drivers are explicitly unexecuted. No whole-page saving or broad checkpoint is credited; carry remains zero.

The frozen one-time SOCKS bytes, original scripts/references, original-origin replay, empty private profiles/caches, 1024×768 scale two and five-second unfocused settle remain fixed. The boundary is exclusive coalition creation through encoded document PNG, including startup/window setup and Brave CDP delivery; OS filesystem/shader caches remain retained and GPU/outside-coalition work is excluded. No duplicate manual production build was requested.

The [verification receipt](performance/chatgpt-font-guard-parent-verification-20261106.json) authenticates all focused/component attempts, the ineligible page diagnostic, source proof, guards, commands, counters, PNGs and archives. **The 20B target and original 5%-below-Brave target remain unmet.**

## Detailed CSS instruction substages toward 20B (2026-11-06)

Implementation `cef3b5462` adds nine opt-in nested CSS stages to the existing counter streams. Diagnostics remain disabled by default. The 81 selected CSS functions pass in ordinary GC and no GC with tracing off/on (**324 executions**); both traced streams contain balanced scopes for all nine labels, disabled runs emit none, and all **28 existing parser tests** pass. The first Python parser-test invocation lacked the tools import path and failed before executing tests; its nonzero guard and the corrected successful invocation are retained.

Executable `1b27da92a1cefb0d288458465161727ff1c1d63e86025c4bf52af21e0ba17265` uses `single` C compilation with V production source conditions. Sealed-source proof and runtime records verify the new boundaries. All four fresh Vox/Brave captures pass complete bootstrap/content/button audits, exact unchanged per-engine reference pixels and normal browser/kernel exits. The Wasm lexer executes without fallback in both Vox captures. Executable/native-library/tool/fixture identities stay pinned under one nonblocking shared publication lease; no duplicate manual build is requested.

The traced coalition total is **43,736,684,010 instructions**. The separate stage-disabled observation is **24,842,892,451** and still enables lexer execution diagnostics. One observation per mode cannot estimate tracing overhead or establish an optimization. These rows are **exclusive main-thread instructions from the traced run**; child work is subtracted from its parent and no values are scaled to another sample.

| CSS substage | Main-thread instructions | Calls | Share of traced coalition |
|---|---:|---:|---:|
| style_construction | 10,087,635,716 | 18,538 | 23.064% |
| style_rule_matching | 1,450,960,562 | 18,509 | 3.317% |
| style_logical_mapping | 1,293,664,067 | 14,133 | 2.958% |
| style_cascade | 1,151,504,782 | 19,892 | 2.633% |
| style_computed_properties | 1,033,536,616 | 5,551 | 2.363% |
| style_custom_properties | 510,949,887 | 14,133 | 1.168% |
| style_invalidation | 226,381,474 | 4,191 | 0.518% |
| style_value_conversion | 7,056,712 | 11 | 0.016% |
| style_inherited_refresh | 811,454 | 4 | 0.002% |

The complete [72-row main-thread table](performance/chatgpt-style-substages-production-r1-main-thread-20261106.csv) and [JSON](performance/chatgpt-style-substages-production-r1-main-thread-20261106.json) sum exactly to the traced coalition total. The independent [process table](performance/chatgpt-style-substages-production-r1-traced-20261106.csv) reconciles separately. Inclusive rows overlap and cannot be added. The signed remainder includes other threads, helpers and endpoint sampling skew; it is not a pure JavaScript bucket.

This trace includes expensive process-counter polling at each fine boundary. Its 43.74B total is retained as an intrusive diagnostic, not an attribution of the untraced 20B target. The larger parent self rows include counter/logging work. A subsequent thread-only refinement will avoid those per-substage process reads; neither cohort may be scaled into the other.

The workload retains the original one-time SOCKS capture, author scripts/references, original-origin replay, empty private profiles/caches, 1024×768 at scale two, five-second unfocused settle and retained OS filesystem/shader caches. The scope remains exclusive coalition creation through encoded document PNG, including startup/window setup and Brave CDP delivery; GPU/outside-coalition work is excluded.

The [verification receipt](performance/chatgpt-style-substages-verification-20261106.json) authenticates focused checks, source proofs, commands, counters, memory guards, raw logs, PNGs and all archives. This diagnostic chooses subsequent CPU targets; it earns no page saving or broad checkpoint, and carry stays zero. **The 20B target and original 5%-below-Brave target remain unmet.**
