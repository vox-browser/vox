# github.com/vlang/v: Vox with V8, JavaScriptCore and compiled V.js

![Vox engine comparison on github.com/vlang/v](images/github-vlang-js-engines-20261120.png)

Measured 2026-11-20 with `tools/benchmark_github_page.py` (engines
`libjs-native jsc v8 brave`). Each launch was a fresh process with a fresh
profile and HTTP cache. It loaded the frozen original-origin replay
(`libjs-page-engines-20261117-5204-r52`) and ran to GitHub's hydrated
content, a 1 s settle, a 1024×768 document PNG at 2× density, the audit and
process exit. Engine order alternated each round.

| Engine | Valid launches | Instructions, median (min–max) | PNG available, median (min–max) |
|---|---|---|---|
| Vox + V8 | 6 | 33.24B (32.62–33.84) | 3.51 s (3.37–4.09) |
| Vox + JavaScriptCore | 7 | 28.89B (28.79–29.51) | 3.16 s (2.99–3.49) |
| Vox + V.js (compiled) | 7 | 41.53B (40.55–41.96) | 3.63 s (3.51–4.15) |
| Brave (reference) | 6 | 20.35B (18.94–21.01) | 2.04 s (1.95–2.17) |

Relative to Vox + JavaScriptCore, V8 needs 1.15× the instructions and compiled
V.js 1.44×. Brave's V8 `ScriptDuration` median was 194 ms.

## Builds

- JSC and V.js (LibJS) share the published bundle `fe01881e…` (HEAD `c62b26514`,
  `-b c`, a single C unit, V `-prod`). V.js used the grouped native-code
  cache prepared for that executable by `tools/prepare_github_grouped_cache.py`,
  with its lookup index learned in three untimed visits and then read-only.
- V8 used a private `VOX_V8=1` build of the same HEAD, built about 50 minutes
  later from the shared working tree (other sessions' uncommitted edits can
  differ). It used the same backend, C mode, `-prod` and JIT entitlement, and
  linked V8 14.6.202.34 from Homebrew's libnode. Every V8 launch printed the
  `Vox V8 backend` diagnostic.

## Validity and limits

- Every Vox capture differs from Brave's reference PNG by 2 pixels, so all
  three engines rendered the same page. All Vox launches passed the content
  audit and verified engine execution.
- Brave's first launch differed from the reference in a faint 646×42 strip
  (maximum channel error 9). The other five Brave launches matched the
  reference exactly, but the driver's same-engine check compares them with
  the first one and flagged them. Their loads and counts are complete and
  included above.
- The seventh round's V8 launch completed (34.00B, 3.24 s), but the pixel-diff
  tool it pinned was deleted during the run, so it is excluded. That round's
  Brave launch did not run.
- Instruction counts are polled process-tree sums. They are lower bounds and
  exclude GPU and system-service work. The host was shared (load average
  7–12), so wall times are noisier than instruction counts. This is a
  whole-browser observation, not an acceptance cohort or an isolated
  JavaScript benchmark.

## Native compilation coverage · 2026-11-25

Commit `d12694fd9` emits machine code for argument loads, Number remainder,
exponentiation and bitwise operations, UTF-16 ordering, and selected primitive
checks and conversions. Object coercion and exceptions use the existing runtime.
The native cache records the number of emitted bytecode instructions and the
subset with an inline path. An inline path can still require a runtime guard.

A source-built C-backend LibJS probe compiled the function templates in two
unchanged assets from the frozen `vlang/v` replay above. Each module was parsed
with the browser depth limit and prepared in 128-template batches. The replay
manifest SHA-256 was `37d4b28ac06f0c130e588d5110cf105258c79be4974cef9c2bae2adface379ed`.
The live page still linked the same React DOM asset, and the live response body
matched the replay SHA-256.

| Asset | Cached bodies | Emitted instructions | Inline paths |
|---|---:|---:|---:|
| `repositories-a438beb69a24b971.js` | 156 | 5,754 | 3,057 |
| `react-dom-client-35b308126995de85.js` | 761 | 47,427 | 33,529 |

Inspection of the generated C found 755 instances of newly lowered instructions
and 192 relational instructions with the added UTF-16 path. The probe and its
3 GiB memory guard exited zero. The sampled aggregate peak was 776,798,208 bytes.

A separate probe executed GitHub's unchanged
`scheduler-58b860b049ca307c.js` with a fixed clock and a deterministic timer
queue. Callback priority and cancellation matched Node. A fresh VM with
`/usr/bin/false` as its compiler repeated the result with 27 cache hits, zero
misses, 148 native entries, and 1,609 inline steps. The native-tier suite passed
with default GC, `-gc none`, and `-prealloc -gc none`. The native primitive,
generated-code cache, async and generator suites passed with default GC. The
LibJS AST corpus matched all 100 upstream fixtures.

The installed browser baseline (SHA-256
`dc25eab492d3658b87caab0ba56e9c7021ab1573b18822fc95477c88b4f534af`)
used fresh processes and private profiles. The frozen page rendered 33 rows,
56 commit links and the latest-commit section, with 81 fulfilled modules.
An earlier attempt with the 3 GiB focused-test guard stopped at 3,239,985,152
bytes. The full-page diagnostics used the usual 12 GiB guard.

Production receipt `20261125-065539-e305edb5` published executable SHA-256
`2bf74b5de62aaf33a0b2e1c538bab9bda8afe89fecb8af683dd218d42e2b3849`.
The seed and compiler-disabled reopen both rendered the same content and
byte-identical 1024×768 PNGs as the baseline. Both evaluated all 81 modules
without initializing JavaScriptCore or reporting a script error. The private
native cache contained 72 verified entries in one library after the seed.
The reopen recorded 72 cache hits, 8,464 native entries and 580,347 inline
steps. The remaining 4,191 cache lookups missed and ran through LibJS. The
intentionally disabled compiler returned exit 1 when asked to fill the misses.
Both browser processes and memory guards exited zero.

The direct live page on the rebuilt browser reused three cache entries and
rendered 34 rows. Its modules hit the same missing `reportError` API as the
baseline, before commit links or the latest-commit section appeared. Site-wide
speedup is unmeasured.

## Rendering memory · 2026-11-27

Measured the default macOS JavaScriptCore browser opening the repository in a
fresh process with an empty profile and HTTP cache on every run. The host kept
its OS caches. Each run rendered a 1024×768 document at 2× backing scale. The
PNG was requested after 20 seconds. The capture audit verified JavaScriptCore
initialization, document readiness, the repository listing, commit links, the
latest-commit area and the README.

The settled metric is the median of macOS physical footprint samples from
seconds 15–18 after process launch. It sums the browser and its owned helper
processes at each sample. The observed peak is the highest such sample through
second 18. Sampling ran every 50 ms, so the observed peak can miss short spikes.
Both measurements exclude out-of-tree system services and work done at PNG
capture. The separate 3 GiB test guard samples process-tree RSS.

The initial installed executable crashed twice in paint staging on the live
page. Commit `ffd7722b5` bounded reusable staging cleanup to the current buffer.
The measurement control contained that fix and finished every load. The first
allocation pass (`b5bc80bb6`) removed copies from Fetch, module decoding, DOM
bridge replies, SVG path replay and public-suffix lookup. The policy and HTTP
follow-up (`8e3104917`, `1eddb9460`) reclaimed temporary allocations for
allowed CSP and adblock response checks and removed lowercase copies from HTTP
header matching. The production smoke check rejected the intermediate policy
build. The correction resolves the
document's policy owner in the caller's arena before entering scratch storage.

| Production receipt | Role | Executable SHA-256 |
|---|---|---|
| `20261127-032632-ffb8b67a` | Control with paint fix | `a46eff37f9b9d9173fe05485117619f56d9a53268585bfdaa269d89946d547b9` |
| `20261127-033224-cae00696` | First allocation pass | `2dbf88c15ead1d9d6b28dec7dd9efab30490e0f22b162c75da5e66eca25d5641` |
| `20261127-040100-adb89feb` | Policy and HTTP follow-up | `feed0b5652ee1ea1d5e330a51a8a182e1430368eb2218520f0b3d448c716797d` |

These builds used V `-prod` and one C unit. The shared working tree also
contained concurrent changes, including stylesheet media-query reuse
(`99a3762a7`) in the final build. The results compare complete builds. The
executable, native libraries and replay inputs were hashed throughout each
cohort. Cohorts ran sequentially on a shared 18-core Mac running macOS 27.2,
with 1-minute load averages from 9.8 to 26.7. Live responses changed during
testing. The replay used the original HTTPS
origin and a sealed 164-resource archive with manifest SHA-256
`6967318760385b54c6abc8159419233f70ba64657e90780baaa7d0172e96b357`.

| Workload | Build | Launches | Median settled footprint (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|---:|
| Live | Control | 3 | 949,586,920 | 1,448,349,248 |
| Live | First pass | 3 | 769,821,480 | 1,263,930,896 |
| Live | Final | 3 | 730,418,008 | 1,131,892,264 |
| Frozen | Control | 2 | 952,617,924 | 1,455,615,672 |
| Frozen | First pass | 2 | 809,306,980 | 1,303,367,232 |
| Frozen | Final | 2 | 728,566,604 | 1,162,956,304 |

The final build reduced the live settled footprint by 23.1% and the observed
peak by 21.8%. The highest final settled footprint (747,424,552 bytes) was
20.1% below the lowest live control (935,103,440 bytes). The median settled RSS
fell by 19.0% (1,063,190,528 to 861,126,656 bytes). The final frozen replay
reduced settled footprint by 23.5% and the observed peak by 20.1%.

The first pass reduced the live settled footprint by 18.9% and the observed
peak by 12.7%. Its frozen reductions were 15.0% and 10.5%. All six frozen
captures produced identical 1024×768 PNGs (SHA-256
`12675a3ea7b014919543ddb7506d28c5a2a0b587c69b3cd966e3c6382ff1ea45`) and identical
audits for the file list, 56 commit links, 39 images and the README. All nine
live runs rendered 34 rows, 53 commit links, 39 images and the README. Live
captures showed changes to the pull-request count and latest-commit details.

The Fetch byte-handover, public-suffix lookup, HTTP header, CSP reporting and
adblock response tests passed in the C backend. The adblock test also passed
with its temporary arena poisoned on release. All three bundles passed seven
pixel-exact SVG mutation checks and a fixture covering BOM-prefixed fetched
modules, child traversal, mutation delivery and SVG path replacement. The last
build also passed the inline CSP allowance, enforcement and report-only
fixtures with temporary storage poisoned on release. The final build, smoke
check, browser trials and measurement guards all exited zero. Large focused
HTML and layout unit compilations hit the 12 GiB build guard. The packaged
fixtures exercised those rendering paths.

### Additional memory reductions

The RAM badge reads the macOS physical footprint of the Vox process plus its
live filter helper. It includes document and process-wide work such as
LibJS background compilation. The earlier GitHub result used a fresh
JavaScriptCore process and private profile. The running profile selected
LibJS. A separate sample of that running process during native compilation
read 2,213,663,904 bytes for Vox itself. That observation captured
process memory and compiler activity only.

The GitHub target keeps the previous report's unchanged 15–18 s settled
window. Another 10% from that report requires a live median at or below
657,376,207 bytes and a frozen median at or below 655,709,943 bytes. The
current production control and each candidate also ran fresh empty profiles,
the default JavaScriptCore path, the same 1024×768 viewport at 2× backing
scale, three live runs and two frozen runs with the sealed archive above.

| Build | Receipt | Executable SHA-256 |
|---|---|---|
| Current production control | `20261127-051811-2f741e7c` | `7223095eb0de76f894ccf331aff1454cb9df87f53cc659e4198f7ed265419ba3` |
| First follow-up | `20261127-054146-24ee0b6e` | `e3e1552a81e03e23d4ed6cb2b22eb87fb7534e4b5466c2caa430752d94af0bc2` |
| Second follow-up | `20261127-055241-a4c191ff` | `e078565e910137d314525223e1d317521a98167d4cd05980eff353c963ac649d` |
| Font and URL follow-up | `20261127-061224-6d7fe3a7` | `2592bc83c90906750af3e447044b4fe175774835077908f88db8fef17db7acfa` |
| Cache staging follow-up | `20261127-062913-f606e236` | `4fa5ec4f9a3ca161193feea4d2525911a12500cc3e56639a5877636bed3a19df` |

| Workload | Build | Median settled footprint (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Live | Current control | 706,317,000 | 1,099,746,712 |
| Live | First follow-up | 680,889,056 | 1,076,956,544 |
| Live | Second follow-up | 676,104,928 | 1,105,366,472 |
| Live | Font and URL follow-up | 660,802,320 | 1,060,228,552 |
| Live | Cache staging follow-up | 660,589,328 | 1,070,763,560 |
| Frozen | Current control | 685,255,452 | 1,147,284,984 |
| Frozen | First follow-up | 681,167,644 | 1,144,761,812 |
| Frozen | Second follow-up | 675,482,396 | 1,131,621,892 |
| Frozen | Font and URL follow-up | 667,241,220 | 1,125,649,864 |
| Frozen | Cache staging follow-up | 661,564,176 | 1,124,158,944 |

`e0ad777d8` eliminated repeated network URL reconstruction. `347cef479`
reused the request's policy snapshot for CSP reporting and retired temporary
projections after allowed checks. The first follow-up landed 6.8% below
the previous live result and 6.5% below its frozen result. The new frozen
audits and PNGs match the controls exactly. These are whole-build
comparisons from the canonical single-unit V `-prod` production worker.
Intervening changes included Turbo frame support and a shorter-lived flex
height memo.

`c1aeefae6` retired adblock and integrity scratch allocations after each
check and borrowed raw libcurl header lines until their fields were copied.
The second build landed 7.4% below the earlier live result and 7.3% below
the earlier frozen result. Compared with the current control, the observed
live peak rose 0.5% and the frozen peak fell 1.4%. The frozen PNG and audit
groups matched exactly. Focused Fetch tests passed with poisoned adblock
and integrity storage, and the packaged browser passed CSP enforce and
report-only fixtures.

`a557f2ce0` retains the source cascade's native font handle and avoids
creating a second handle for the projected optical instance. Normal C and
preallocated optical sizing and tracking checks passed. The C synthesis
check also passed. `476dd0835` borrows immutable base URL records during
parsing, compares canonical snapshots directly, and serializes Fetch cache
keys without constructing a replacement record. Focused DOM API, snapshot,
and Fetch Response tests passed. The broader Fetch entry-point suite
stopped in its out-of-order cache completion test. The isolated HTML Blob
ownership test build hit the 12 GiB guard. The same build contains
`cdd4440c3` for DOM box-model reuse across layout attachments. The whole
build improved on the previous report by 9.5% live and 8.4% frozen. All
three live runs passed the content audit. Both frozen PNGs and audits
matched the pinned control exactly.

`f288882e1` retires large HTTP cache staging buffers after publication or
cancellation. Normal C and preallocated tests passed for both paths, including
with released staging storage poisoned. The published build also contains
`61b940f66`, which restored the original DOM box-model allocation behavior.
The exact `f288882e1` build passed its smoke check and was superseded before
publication.

The final build's settled medians fell 9.56% live and 9.20% frozen from the
previous report. The strict 10% target remains 3,213,121 bytes away live and
5,854,233 bytes away frozen. Observed peaks fell 5.40% live and 3.34% frozen
from the previous report. The three live settled samples were 666,569,488,
626,764,512 and 660,589,328 bytes. The two frozen samples were 661,801,768
and 661,326,584 bytes. The live page changed during the measurements.
All five launches passed the document and selection audits. The frozen
replay matched the earlier PNG and audit groups exactly. All five runs,
the process-adoption guard, and the production smoke check exited zero.
One-minute load averages ranged from 4.6 to 8.5 in the final cohort. The
browser and filter-helper builds changed across cohorts and their hashes
were pinned within each cohort.

The cold LibJS preference uses JavaScriptCore for the visit. In two live
and one frozen 90-second GitHub controls, it published zero native cache
records, so those runs cannot measure the background compilation savings.
A separate local HTML workload with 48 classic scripts and 4,608 function
declarations exercised that path. It uses an ordinary HTTP navigation and
the cold LibJS preference. The measurement window was seconds 57–60
and the peak includes samples from launch through second 60. Both builds
were compiled in the same production mode and used private profiles with
empty native-code caches.

`a1e564b7b` publishes compiler output in groups of at most 16 sources
and a 256 KiB source budget, with oversized individual sources in their
own groups. It releases the realm and output storage between groups. The
focused site-cache tests passed with the C backend and with preallocation
and poisoned group storage. Earlier poison tests exposed lifetime problems
with the arena's first-use settings and the generic JSON field cache.
The final commit fixes both.

| Compiler workload | Launches | Median settled footprint (bytes) | Median observed peak (bytes) |
|---|---:|---:|---:|
| Control | 2 | 238,929,708 | 277,358,824 |
| First follow-up | 2 | 111,174,940 | 175,606,568 |

The compiler workload reduced settled footprint by 53.5% and observed peak
by 36.7%. The fixture SHA-256 was
`57c94c28e333b0f05dc9c1b3c4a371ca98dbaf1a7961181b983f62d70972979e`.
All four launches wrote 4,656 native records and one readiness marker,
rendered identical PNGs, and exited zero. Native libraries and replay
inputs were pinned throughout each cohort. The first follow-up also passed
packaged Fetch enforce and report-only checks with the temporary CSP
storage poisoned on release, and focused referrer and adblock tests.
Host contention varied across cohorts. The benchmark measures the browser
and its observed descendants, including compiler children on this fixture;
the status badge has a narrower helper count.

### CSS and Fetch storage follow-up

The previous report measured 660,589,328 bytes settled for live GitHub
and 661,564,176 bytes for the frozen replay. An additional 10% requires
at most 594,530,395 and 595,407,758 bytes, respectively. This follow-up
uses the same 15–18 s pre-capture endpoint, 50 ms process-tree physical
footprint sampling, 1024×768 document viewport, 2× backing scale, empty
profiles and HTTP caches, and default JavaScriptCore runtime. Browser,
filter helper, linked libraries and replay inputs were hashed within
each cohort. The host kept its OS caches.

| Build | Production receipt | Executable SHA-256 |
|---|---|---|
| Current control | `20261127-065807-25ee3712` | `9cec6cd261b153b13a3562c76330d3b0e2e4febcb5411f7beda49cd5bb82f8a9` |
| CSS and Fetch candidate | `20261127-073305-ffe55efe` | `5c07bbc5d640119e9f45e852d6fd5fe41b986a772acac2f97bda661dc13e94be` |
| Concurrent leaf-raster follow-up | `20261127-074224-a655e15c` | `998837f39507efdb8c06cfb4397210b8f6462891e5eb945d3375f706632a562c` |
| Buffered Fetch follow-up | `20261127-075429-cc43310c` | `bae3ff6e951c3c8667c3c0e90652fe2246dbd3d161edaddd0dd099eb5c4377f3` |

| Workload | Build | Settled footprint samples (bytes) | Median settled footprint (bytes) | Median observed peak (bytes) |
|---|---|---|---:|---:|
| Live | Current control | 648,415,968 / 648,448,712 / 645,270,216 | 648,415,968 | 1,054,690,736 |
| Live | CSS and Fetch candidate | 640,010,976 / 617,269,960 / 612,780,720 | 617,269,960 | 1,065,455,000 |
| Live | Leaf-raster follow-up | 629,918,456 / 609,258,232 / 623,938,176 | 623,938,176 | 1,067,732,400 |
| Live | Buffered Fetch follow-up | 644,188,944 / 613,731,016 / 609,389,280 | 613,731,016 | 1,048,792,496 |
| Frozen | Current control | 657,591,056 / 663,849,744 | 660,720,400 | 1,107,537,412 |
| Frozen | CSS and Fetch candidate | 641,649,400 / 643,533,584 | 642,591,492 | 1,113,132,464 |
| Frozen | Leaf-raster follow-up | 648,137,512 / 645,172,032 | 646,654,772 | 1,117,957,624 |
| Frozen | Buffered Fetch follow-up | 642,796,256 / 644,713,256 | 643,754,756 | 1,120,939,476 |

The candidate reduced settled memory by 6.56% live and 2.87% frozen
from the previous report, leaving 22,739,565 and 47,183,734 bytes to
the strict targets. Against the current control, settled memory fell
4.80% live and 2.74% frozen, while observed median peaks rose 1.02%
and 0.51%. The complete-build comparison includes intervening responsive
image and LibJS changes. All browser runs and guards exited zero.
The frozen PNG and all audited selections matched exactly. Live
responses changed across the measured launches. The leaf-raster follow-up
includes concurrent commits `026a325e0` and `5e2cebe81`. Its live and
frozen medians both rose relative to the CSS and Fetch candidate. Its
frozen pixels and audits remained exact.

`e043de8d8` retires the CSS value lookup maps at the end of a style pass
and preserves parsed values. `aed1b3c06` drops cached raw stylesheet
syntax at the existing native idle boundary. A separate diagnostic
observed 9,961,472 bytes of rule-cache arena capacity retired across
two entries. `dd0eec0bb` gives large ReadableStream accumulations
releasable storage. `65e219cc1` retires the verified disk-cache inputs
after a response has published its own headers and bytes. `7ba7a03da`
lets Fetch copy from the stream buffer during the success callback and
retire its UTF-8 decoding storage once the engine owns the string.

The CSS lookup, stylesheet ownership, stream settlement, disk-cache
and UTF-8 checks passed. Tests protected retired arenas where applicable.
The full standalone Fetch binding test hit the 12 GiB build guard.
A packaged loopback test consumed streamed UTF-8, JSON, Blob,
ArrayBuffer and Uint8Array bodies with the temporary storage poisoned
and verified the results with a success request from the browser.
Sequential reads and concurrent reads from both distinct and identical
URLs passed. The initial DOM marker check stalled. The working fixtures
used active document capture and an HTTP completion marker.
The production smoke check passed.

A separate frozen run traced the 303,446-byte repeated Primer React
stylesheet and recorded 474.7 MiB of dirty untagged memory and 113.5 MiB
of dirty WebKit allocations. Changing the repeated-input cache policy
failed to improve the diagnostic frozen runs. A JavaScriptCore collection
hint and a native allocator pressure-relief call showed no repeatable
reduction. A timed shaping-cache release diagnostic produced 637,029,112
and 639,355,640 bytes settled with unchanged pixels on the candidate.
The diagnostic cohorts use injected code or altered cache settings.

A separate allocator trace on the CSS and Fetch build verified the block
allocation symbol range and 80-byte record. It recorded 198,973 opens and
198,470 releases with no dropped entries or failed residency queries.
The 503 live main-thread blocks held 469,811,200 bytes resident.
The largest scope held 331,251,712 bytes. These are
allocator regions. A stack identifies the allocation that opened a
block and other allocations can share its space.

`e3f84b6d8` borrows the original buffered response bytes during cache
publication. The cache owns its copy, and unenrolled responses skip
finalization. The focused preallocation tests verified cancellation,
out-of-order producers that lost their cache entry, and independent
cache bytes after mutating the original response. The first bundle
containing this commit passed smoke and was superseded under the
shared bundle lease. The published follow-up sealed source revision
`38a9b4b5e` and passed smoke.

The published follow-up reduced the prior live settled footprint by
7.09% and the frozen footprint by 2.69%. It remained 19,200,621 bytes
above the live target and 48,346,998 bytes above the frozen target.
Relative to the fresh control, settled memory fell 5.35% live and
2.57% frozen. Live peak fell 0.56% from the fresh control and frozen
peak rose 1.21%. All five fresh launches passed the document audit,
the frozen replay matched the pinned PNG and selections exactly, and
the browser exits, memory guard and PID adoption all passed.

### 500 MB settled memory target

The target is 500,000,000 bytes for a fresh GitHub visit. The measurements
use the same 15–18 s process-tree physical-footprint window with 50 ms
samples, a 1024×768 document viewport, 2× render scale, private empty HTTP
caches and profiles, and JavaScriptCore. Every frozen PNG matched SHA-256
`12675a3ea7b014919543ddb7506d28c5a2a0b587c69b3cd966e3c6382ff1ea45`.
The frozen page audits matched, including the directory rows, commits,
latest commit, and README. The host retained its OS caches and had
substantially more concurrent compiler activity during the follow-up.

| Build and workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Control, live | 647,908,088 / 629,033,744 / 632,818,472 | 632,818,472 | 1,072,991,712 |
| Control, frozen | 647,711,432 / 648,203,048 | 647,957,240 | 1,118,907,848 |
| Data URL and module candidate, live | 646,679,216 / 617,302,704 / 613,354,184 | 617,302,704 | 1,045,826,992 |
| Data URL and module candidate, frozen | 630,016,760 / 652,626,728 | 641,321,744 | 1,095,167,420 |

The control used receipt `20261127-080910-dfc798b5`, executable SHA-256
`a6584ff31945a20a51329933672b39ca513390ae38dbbfa30a4062e42ab23641`.
The candidate used `20261127-082114-34d950a7`, executable
`e0364c604cfd020550edd7d8f76246d3618fe54fd845c103b6680705eae2f1ba`.
Both were single-unit C production builds. The candidate includes the
data URL change `321f7e540`, the source change later committed as
`7f4377612`, concurrent ASCII custom-element validation `db59e0ca2`, and
reverse element key index retirement `91686d9bf`. Its live and frozen
settled medians dropped 2.45% and 1.02%, respectively. The complete-build
comparison cannot isolate each change. All accepted browser and guard
exits were zero.

With assertions enabled, the initial data URL change still allocated
612,372 bytes to decode a 256 KiB body. Its URL normalization produced a
full-size copy in the caller. `d00c067a4` moves that input into a temporary
scope and passes the 270,336-byte retained-allocation bound, including
percent escapes, whitespace, canonical URL parsing and protected source
and decoding workspaces. A separate
512 KiB minified module loaded its static dependency, executed, and changed
the captured DOM on both sealed builds. The isolated HTML module
allocation test exceeded the 12 GiB compiler guard. The font-cascade checks for `0ef2f6ec3` passed normally and with arena
poisoning. The `9050d1c3a` CSS cascade test constrains 512 overridden
declarations to less than 8 KiB of retained storage and passes with the
cascade workspace protected. The existing workspace test could not be
compiled in isolation because it references helpers from sibling tests.
The initial focused builds had assertions disabled by the production
flag. These results use assertion-enabled builds.

In a separate Boehm diagnostic, the same frozen page settled at
688,588,840 bytes and the live page at 676,530,192 bytes. The private
wrapper omitted its initial receipt, so the generated C was linked
directly with pinned inputs and the resulting bundle was ad-hoc signed.
Its executable SHA-256 was
`949e4a46405a2624603f72b19db5ad97cf3f9eecd4df8baad99a3ca83688a5c9`.
With `GC_FREE_SPACE_DIVISOR=64 GC_UNMAP_THRESHOLD=1`, the same binary
settled at 620,759,656 bytes and peaked at 1,000,524,392 bytes in one
frozen diagnostic. The frozen pixels and content remained exact. The production cohort uses prealloc.

On the measured prealloc candidate, a one-run PNG diagnostic with deferred
decoding disabled settled at 689,515,352 bytes with exact frozen pixels.
A separate 60-second visit with default settings settled at 654,134,056
bytes over 15–18 s and 653,577,000 bytes over 57–60 s, with the same pixels
and page audit.

Production receipts `20261127-084205-fc49e239`,
`20261127-085322-d0b9c4b8`, and `20261127-085906-382c2ebe` failed during
input sealing or with disk space exhausted. The first published bundle
containing the font, URL serialization and winning CSS declaration changes
was measured in the next cohort.

### IndexedDB and inline layout ownership

These runs use the 500 MB protocol above. The control includes the previous
font, URL serialization and CSS declaration changes. Its receipt is
`20261127-094600-2b4f9204` with source revision `2d8da6a14` and executable
SHA-256 `3c2c228509b4b04d1ee55766ed434b4c41c2faa372b9858b4d5ca463532ed71f`.
The candidate receipt is `20261127-101536-fef78e18` with executable SHA-256
`384750030fdcd11ed4204c9cf7e694d712053ef45fd31b1846f055ae55b040fe`.
It sealed revision `4de20bf5f` with the inline input change later committed
as `c73593f42`. Both builds used single-unit C with literal `-prod`.

| Build and workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Control, live | 658,180,856 / 606,849,760 / 624,659,192 | 624,659,192 | 1,067,077,016 |
| Control, frozen | 650,545,960 / 637,029,088 | 643,787,524 | 1,101,123,028 |
| Candidate, live | 632,785,632 / 618,646,264 / 608,635,568 | 618,646,264 | 1,054,641,488 |
| Candidate, frozen | 624,560,888 / 629,099,280 | 626,830,084 | 1,097,231,840 |

The candidate reduced the fresh control's settled medians by 0.96% live
and 2.63% frozen. Its live median was 1,343,560 bytes above the earlier
617,302,704-byte result. Both cohorts passed all document identity and
content audits. The frozen captures matched the pinned PNG exactly, with
zero browser and guard exits and successful PID adoption. The build includes
`005f4d024`, `c73593f42`, and concurrent changes to capture audit and
cached stylesheet response storage. The cohort measures their combined
effect. Settled live memory remains 118,646,264 bytes above the target.

The allocator diagnostic on the new control recorded 201,275 block opens,
200,777 retires and zero dropped entries. Its largest scope held 328,892,416
resident bytes. Blocks opened in CSS paths held 177,362,339 bytes of used
storage, and those opened in layout held 120,045,114 bytes. These are
block-opening call stacks. Allocations within a block may come from other
callers. With direct retained selector construction disabled, two diagnostic
frozen runs settled at 633,834,232 and 633,850,616 bytes. Both results were
within the spread of default runs on this build.

`005f4d024` transfers the browser's private IndexedDB value tree into queued
writes. Its assertion-enabled native tests cover caller mutation and buffer
ownership. A fresh production process also passed a loopback JavaScript
fixture that mutates the original nested object and typed array, reads the
value with `getAll()`, then mutates the result and reads the stored value
again. The standalone JavaScriptCore binding compile reached the 12 GiB
guard. Standalone inline-input compiles reached the 12 GiB job guard and
the compiler's 10 GiB limit. The candidate's frozen replay passed with
document geometry scratch memory protected after retirement.

### Later checks

`6b344f1f1` validates generated IndexedDB key paths before storing the value,
then inserts the key in the private record. The assertion-enabled asynchronous
transaction tests passed and checked that nested payload bytes keep their buffer
and that public key-path value reads return independent data. `48ed01c79` keeps
the exact source of one previously reused stylesheet after syntax eviction,
with a 512 KiB bound. On the prior production build the duplicate-sheet
diagnostic skipped three of the five Primer links, leaving two indexed copies.
The focused syntax identity and duplicate-sheet tests passed with protected
arena memory.

The automatic production attempts recorded source changes before sealing in
`20261127-102206-bca53c9d` and exhausted disk space in
`20261127-102450-9975dfb1`, `20261127-102726-a0ed9fa2`,
`20261127-103002-ecf757ce`, and `20261127-103256-c4232777`.
The next cohort measured both changes in a successfully published build.

JavaScriptCore tuning diagnostics used the published `38475003…` binary.
Every frozen PNG and selection audit matched. Each row is one fresh process.
The installed framework reported the corresponding option values. The heap
diagnostic also supplied an unsupported warm-block option, which the framework
ignored. The production cohort uses the JavaScriptCore settings Vox applies at startup.
[WebKit JavaScriptCore options](https://github.com/WebKit/WebKit/blob/main/Source/JavaScriptCore/runtime/OptionsList.h)

| Diagnostic and workload | Settled footprint (bytes) | Observed peak (bytes) |
|---|---:|---:|
| JIT disabled, frozen | 570,854,040 | 986,172,752 |
| JIT disabled and reduced heap growth, frozen | 566,839,984 | 984,010,064 |
| JIT disabled and reduced heap growth, live | 580,061,800 | 974,179,592 |
| Optimizing JIT tiers disabled, frozen | 618,531,552 | 1,068,092,872 |
| Baseline and optimizing JIT tiers disabled, frozen | 615,861,008 | 1,080,299,000 |
| Warmup and soon thresholds set to 5000, optimizing tiers disabled, frozen | 620,170,000 | 1,082,854,880 |
| Eager code retirement and bytecode cache disabled, frozen | 626,150,184 | 1,093,078,520 |
| 32 MiB executable reservation, frozen | 625,249,016 | 1,092,308,400 |

### Stylesheet identity, deferred declarations and retained layout

These launches use the same 500 MB protocol. Each cohort alternated live and
frozen launches in fresh processes. Browser and guard exits were zero, the
guard adopted every browser PID, and the frozen document captures and content
audits matched exactly. Live responses and load varied across runs. The
18-CPU host retained OS caches and its one-minute load ranged from 5.65 to
8.99 across the three default cohorts.

| Build | Production receipt | Executable SHA-256 |
|---|---|---|
| Fresh control | `20261127-101536-fef78e18` | `384750030fdcd11ed4204c9cf7e694d712053ef45fd31b1846f055ae55b040fe` |
| IndexedDB, stylesheet identity and font projection | `20261127-104124-e7e88687` | `363d4d8196a28ad5d48a05864d869493db2c5c743521840e7365b03b0380fc01` |
| Deferred declaration and layout snapshot sizing | `20261127-104819-c03a9668` | `422698dea71a043a75ed155f5fffe3ecad0f9434a26747da7dc8fcb6a8886f5f` |

All three used single-unit C with literal `-prod`. The first candidate sealed
`227753cab`, including `6b344f1f1`, `48ed01c79` and the concurrent font
projection change `210bdd0cd`. The later candidate sealed `1c6be7cf6` with
the layout change subsequently committed as `abc2c8376`. The comparisons
measure the complete builds.

| Build and workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Control, live | 646,515,424 / 610,716,384 / 607,619,808 | 610,716,384 | 1,047,399,856 |
| Control, frozen | 624,413,432 / 627,133,176 | 625,773,304 | 1,095,544,264 |
| IndexedDB, stylesheet and font, live | 605,866,696 / 607,308,488 / 595,675,848 | 605,866,696 | 1,037,749,656 |
| IndexedDB, stylesheet and font, frozen | 609,438,384 / 611,552,016 | 610,495,200 | 1,075,998,164 |
| Deferred declarations and layout, live | 607,783,648 / 608,996,064 / 600,804,040 | 607,783,648 | 1,027,083,696 |
| Deferred declarations and layout, frozen | 603,376,352 / 608,733,944 | 606,055,148 | 1,069,411,772 |

The first candidate reduced the fresh control's settled median by 0.79% live
and 2.44% frozen. A separate run confirmed that the first candidate skipped
indexing four of the five identical Primer sheets, including a load after
syntax cache eviction. The later candidate's live median rose by 0.32% and
its frozen median fell by 0.73% from the first candidate. The live median
remains 107,783,648 bytes above the target on that build.

`1c6be7cf6` materializes lazy CSS values directly in the rule's existing
declaration. The focused deferred-declaration tests passed with retired input
storage protected. `abc2c8376` allocates retained geometry snapshots only for
styled descendants and publishes an exact-size block input vector. The
standalone layout test compile exceeded the 12 GiB guard. The sealed browser
passed a frozen replay with protected document geometry and declaration input,
showed that incremental layout ran, and matched the reference pixels exactly.

The first candidate with JIT disabled and reduced JavaScriptCore heap growth
settled at 570,018,360 bytes live and 547,555,968 frozen. A separate heap
diagnostic on the later candidate kept JIT enabled, reduced heap growth,
disabled concurrent GC, increased timer collection time and enabled synchronous
sweeping. It settled at 588,548,784 bytes live and 606,571,208 frozen. The local
framework ignored the supplied weak-block pool option. Each value represents
one diagnostic run. The default cohorts use the production engine settings.
[WebKit JavaScriptCore options](https://github.com/WebKit/WebKit/blob/main/Source/JavaScriptCore/runtime/OptionsList.h)

### Typed declaration metadata and Fetch response buffers

Production receipt `20261127-110155-cae00696` sealed `5c3dc8646` in
single-unit C with literal `-prod`. Its executable SHA-256 was
`7fcab0b759da91658230cb56fe71ca21ec6af9929e7e32eaaa682e318951840d`.
The attempted intervening build `20261127-105817-ffb8b67a` stopped when
repository inputs changed before sealing.

| Workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Live | 619,809,432 / 594,234,104 / 598,280,880 | 598,280,880 | 1,032,342,984 |
| Frozen | 599,296,760 / 596,364,048 | 597,830,404 | 1,066,102,228 |

The three live and two frozen launches passed their document checks, with
exact replay pixels, successful PID adoption and zero browser and guard exits.
One-minute host load ranged from 6.69 to 7.82. Compared with the preceding
build, settled medians fell by 1.56% live and 1.36% frozen. The live cohort
remains 98,280,880 bytes above the absolute target. The live range overlaps
earlier builds. The build also includes concurrent font descriptor work
`ddda32200`, so the comparison covers the complete set of changes.

`79ab9ee32` creates typed declaration metadata on the first typed read and
shares immutable metadata for empty declarations. The logical-context,
style-computer and pseudo-content tests passed with protected parser and
cascade workspaces. `5c3dc8646` gives large Fetch reads a releasable growth
buffer. The focused tests checked exact payload capacity and retirement on
completion, stream error and a transport stop without a terminal stream event.
The published browser also passed the frozen replay with protected Fetch,
CSS parsing and geometry workspaces. Its diagnostic reported reusing the
cached declaration grammar.

In a separate sampled frozen launch, `vmmap` at 18.03 seconds reported
416.2 MiB of dirty untagged regions, 115.9 MiB of dirty WebKit Malloc and
2.8 MiB of dirty generated JIT code. The browser, mapping command and guard
exited zero. These region totals have different accounting from the
process-tree physical-footprint samples.

### Deferred value lookup workspace

`4f6cbd3b6` keeps the temporary typed-value slots in the declaration parsing
workspace. CSSOM still owns the published wrappers. The assertion-enabled
deferred-declaration and literal-reuse suites passed with protected parsing
and lookup workspaces. The literal-reuse case verifies a cache insertion,
retires the lookup storage and then accesses and mutates the published CSSOM.

The published receipt `20261127-110821-45ba5065` used single-unit C with
literal `-prod`. Its sealed revision is `5c3dc8646`, and the generated C
contains the lookup change later committed as `4f6cbd3b6`. The executable
SHA-256 was `210fa22c8748203c143be3fe8da4c489d1d7ed7ca471abad8aa396c3bdd9e136`.

| Workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Live | 630,672,072 / 595,495,624 / 578,882,272 | 595,495,624 | 1,025,412,456 |
| Frozen | 601,295,632 / 596,167,416 | 598,731,524 | 1,072,156,104 |

All document, replay pixel, PID adoption and exit checks passed. One-minute
host load ranged from 4.72 to 6.19. The live median fell by 0.47% and the
frozen median increased by 0.15% from the preceding build. Both shifts are
within their run-to-run ranges. The live median is 95,495,624 bytes above the
500 MB target and 37.29% below the original 949,586,920-byte live benchmark.

### Network delivery workspace and layout lookup copies

The fresh control reused receipt `20261127-110821-45ba5065`. The network
candidate used `20261127-112802-7642af50`, sealed `0a93ca48c` with the
concurrent font descriptor change `c21e50d2d`, and had executable SHA-256
`edc7d5099bbcd13bf33d2f9272c56668801ae1066e41f02642b2c2f3930cf960`.
Both used single-unit C with literal `-prod` and the same 500 MB protocol.

| Build and workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Control, live | 637,307,592 / 595,823,304 / 593,611,464 | 595,823,304 | 1,032,719,744 |
| Control, frozen | 601,230,048 / 600,099,576 | 600,664,812 | 1,072,770,492 |
| Candidate, live | 636,390,112 / 629,197,512 / 594,643,680 | 629,197,512 | 1,049,808,304 |
| Candidate, frozen | 601,361,168 / 599,722,744 | 600,541,956 | 1,075,162,592 |

The complete candidate build's live median rose by 33,374,208 bytes. The
frozen median was within 123 KiB of the control. All ten launches passed
their audits, the frozen PNGs matched exactly, and browser and guard exits
were zero. One-minute host load across the control, candidate and diagnostic
runs ranged from 5.64 to 8.53. The live runs allow changes to the server's
responses across launches.

On the candidate executable, two additional frozen pairs used
`VOX_RETAIN_NETWORK_DELIVERY_BATCHES=1` for the control. The four settled
values in order were 600,541,968 with the control, 598,526,712 and
600,673,040 with the change, and 603,163,360 with the control. The medians
were 601,852,664 and 599,599,876 bytes respectively. A separate live pair
attempt stopped after a launch produced an empty title and missing repository
rows. Its browser exited zero and the audit and guard exited one.

The protected frozen diagnostic logged 155 scoped deliveries totaling
2,539,520 bytes. All took the owned-copy path. Tests separately exercised
a waiting synchronous reader, pending data after transport stop, an errored
stream, ordinary default-reader promises and a queued BYOB remainder. The
focused handover and byte stream suites passed. The broader Fetch suite
stopped at the same out-of-order cache assertion on the unchanged source and
on the candidate.

`0ec54a5a5` compares retained layout inputs directly in their memo and reads
the raw pages of resolved styles without copying the style itself. Sealed
control C had separate heap copies of the query, each candidate and the
resolved style. Generated focused C for the change omitted those copies.
The assertion-enabled preallocation suite passed with protected workspaces.
Its 128 successful reads consumed 26,624 arena bytes for the proof and
lookup, and 128 ineligible publication calls consumed zero. The existing
snapshot suite and byte streams also passed with Boehm.

### Layout lookup production check

Production receipt `20261127-113749-1e1ee0f0` sealed `22558ebdf` and included
the layout lookup change and idle selector-memo retirement. Its single-unit C
`-prod` executable SHA-256 was
`fb8bcdeec4ae155d045bda888d471d4773b2d300533899ed55a36c121adc4225`.
The previous build attempt `20261127-113446-f5bf7164` stopped because source
inputs changed before preprocessing.

| Workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Live | 623,004,384 / 592,349,848 / 589,761,224 | 592,349,848 | 1,040,043,440 |
| Frozen | 595,561,160 / 597,035,792 | 596,298,476 | 1,068,756,424 |

The live median fell by 3,473,456 bytes from this round's fresh control and
the frozen median fell by 4,366,336 bytes. All five audits, replay pixels,
PID adoptions and exit checks passed. This comparison measures the complete
build. Its live median remains 92,349,848 bytes above the target.

`c834cd2aa` narrows network scratch admission to batches that would grow an
existing buffer and batches with a waiting synchronous reader. The enqueue
path checks the reader again before lending bytes. The focused handover and
byte-stream tests passed with protected scratch storage. They verify that a
single large batch can still transfer its original buffer to a queue, and
exercise owned copies, synchronous borrowing and stop cleanup.

A separate loopback fixture served a 512 KiB ES module in 16 KiB HTTP writes
with retired network, response, and stream storage protected. On the
`22558ebdf` production executable JavaScriptCore borrowed 31 batches
(507,904 bytes), updated the page to `loaded 524288`, and contacted the
fixture server from the resolved import. The fixture's module SHA-256 was
`320357dd5900e358606cf2172623ad1df697fa6f9f77de28f39eddd0eafc25e5`.
The browser and memory guard exited zero. The production worker completed
the `c834cd2aa` build in `20261127-114502-01807c1c` and superseded it before
publication, while the prior bundle was leased to a reader and the selector
ownership follow-up was queued.

Production receipt `20261127-115230-ec6e8de6` sealed `d4a2f33db`, which
includes `c834cd2aa` and restores document ownership for the selector
memo. The single-unit C `-prod` executable SHA-256 was
`b5e984aa962a83dc8d06899e20ffe7fa92ab140dc37375a6276f5d5e9f0697dc`.

| Workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Live | 594,545,280 / 589,220,552 / 593,398,472 | 593,398,472 | 1,026,477,440 |
| Frozen | 597,297,840 / 593,890,040 | 595,593,940 | 1,055,706,532 |

All five audits, replay pixels, PID adoptions and exit checks passed. On
the 18-CPU host, one-minute load ranged from 7.09 to 10.15. Compared with
the preceding layout build, the live median rose by 1,048,624 bytes and
the frozen median fell by 704,536 bytes. The live median remains
93,398,472 bytes above the target.

With protected storage and network delivery logging, the published build
passed the frozen audit and pixel comparison and logged zero scratch
deliveries, compared with the earlier diagnostic's 155 owned copies. The
same published executable still borrowed 31 batches (507,904 bytes) on the
loopback ES module fixture and executed the import successfully. Both
browser and guard exits were zero in both diagnostics.

### Arena allocation trace

A private single-unit C `-prod` build of `c834cd2aa` enabled the existing
memory-phase diagnostics. Its executable SHA-256 was
`2c3c8beb4377b006d3a490420f681c26700b81985b2e60d71e18510eb77d5548`.
Two guarded frozen launches kept the existing content and pixel references
and exited zero. With phase logging alone, the settled physical footprint
was 591,055,584 bytes and the observed peak was 1,058,295,264 bytes. With
stylesheet identity logging as well, the corresponding values were
593,005,256 and 1,054,412,208 bytes. These are diagnostic samples.

The first style and layout phases allocated 57,191 and 57,519 KiB
respectively in the first launch. Across 29 timed stylesheet conversions,
65,799 KiB was allocated. The largest single conversion was the 821,460-byte
Primer brand stylesheet at 13,490 KiB. The 303,446-byte Primer React
stylesheet first consumed 7,780 KiB and four later copies each consumed
3,645 KiB in the attribution launch. The cascade index skipped the four
duplicates, while each copy still converted its own CSSOM rules. The
allocation trace measures activity in arena owners that may overlap.
Physical footprint was sampled separately.

A separate frozen launch on `d4a2f33db` requested macOS malloc pressure
relief on the main queue 12 seconds after startup. The allocator reported
zero bytes released. The page settled at 599,821,096 bytes and peaked at
1,073,974,776 bytes. The browser, audit and guard completed successfully
with the exact reference PNG.

### Temporary stylesheet selector text

`647f5dda4` keeps short serialized selector input in a fixed stack buffer
and uses a releasable arena for longer or escaped text. The validated graph
and memo own the strings they retain. Generated C confirms the fixed array
is on the stack. With assertions enabled, 128 warmed lookups retained less
than 4 KiB in their caller's arena and returned the original memo entry.
Selector conversion, list validation and document selector memo tests passed
with retired selector and conversion arenas protected. Separate tests used
the copied component path and the Boehm allocator.

Production receipt `20261127-120356-6824cc1d` sealed `102c2f963`, which
contains `647f5dda4`. Its single-unit C `-prod` executable SHA-256 was
`83e6a99c6f3a8b92c72b34c2e95d916ae4b7d9eca1f6ab416b8c68d696ce46c1`.

| Workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Live | 571,099,824 / 589,204,168 / 599,165,616 | 589,204,168 | 1,022,512,512 |
| Frozen | 599,984,912 / 595,020,488 | 597,502,700 | 1,060,646,344 |

All launches passed the content audits, exact frozen pixel comparison and
PID adoption. The browser and guard exits were zero. The 18-CPU host's
one-minute load ranged from 9.33 to 11.11. Compared with the preceding
published build, the live median fell by 4,194,304 bytes and the frozen
median rose by 1,908,760 bytes. Both changes are within the run-to-run
ranges. The fresh baseline for this round was 595,823,304 bytes live.
Compared with the original 949,586,920-byte live benchmark, the newest live
median is 37.95% lower and remains 89,204,168 bytes above the target.

A separate frozen check with protected selector input, selector graph,
stylesheet conversion input and geometry storage matched the same content
and PNG. It settled at 602,411,784 bytes and peaked at 1,060,050,392 bytes.
The diagnostic, browser and guard exited zero.

### Repeated stylesheet declarations and scalar values

The fresh control reused executable `83e6a99c…` from receipt
`20261127-120356-6824cc1d` and followed the same settled-memory protocol.

| Workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Control, live | 654,543,608 / 575,457,968 / 571,345,536 | 575,457,968 | 1,000,099,200 |
| Control, frozen | 591,334,112 / 589,744,840 | 590,539,476 | 1,046,760,892 |

All five launches passed the audits and PID adoption, both frozen PNGs
matched exactly, and browser and guard exits were zero. One-minute load on
the 18-CPU host ranged from 27.91 to 43.30 during this control. The same
binary had a 589,204,168-byte live median in the previous cohort.

`d998a8f2b` transfers freshly converted rule vectors to their CSSOM lists
and removes the generated heap copy of each raw rule. The ordinary list
constructor still copies its caller's vector. The focused stylesheet
workspace, CSSOM parentage and stylesheet rule cache suites passed with
retired storage protected. Receipt `20261127-122351-d6c3dd7c` stopped
before preprocessing when source inputs changed.

`1b9b187a9` reuses immutable deferred declaration vectors from a warm
exact-source syntax cache entry. Each declaration object retains its own
CSSOM state, base URL and document context. The raw cache index can retire
while the source vectors remain leased by their readers' allocation owners.
The focused test verified pointer reuse, distinct rules in the same sheet,
independent edits and relative URLs, and both cache and document retirement.
The rule-cache suite also passed in the preallocated and Boehm modes.

`b8d28fc3e` removes the temporary boxed scalar passed to the DOM style
value cache and keeps integer-length serialization buffers on the stack.
Generated C confirms both changes. The warmed scalar test bounds 256
lookups to the cost of their separate DOM wrappers and checks payload
identity. The scalar payload and length serialization suites passed.

The combined build used receipt `20261127-123014-ea123906`, which sealed
`b8d28fc3e` in single-unit C with literal V `-prod`. The executable SHA-256
was `3285002afde543e43608599a1f4bbb58a9c16c836d0f1d18e2ec4d8549c372fe`.
It includes concurrent disk-cache body ownership work `985ccc590`.

| Workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Live | 560,695,984 / 573,557,400 / 556,714,672 | 560,695,984 | 1,000,197,528 |
| Frozen | 567,528,088 / 579,947,232 | 573,737,660 | 1,007,627,672 |

The live and frozen settled medians fell by 14,761,984 and 16,801,816 bytes
from the fresh control. All five launches passed the audits and PID adoption,
both frozen PNGs matched exactly, and browser and guard exits were zero.
One-minute host load ranged from 23.73 to 31.92, lower than the control.
The comparison measures the complete builds under the observed load.

Three additional frozen pairs used the same executable, with declaration
sharing disabled on launches 1, 4 and 5. In launch order the settled
footprints were 578,308,712 / 598,133,472 / 573,295,304 / 580,258,504 /
578,570,952 / 580,963,016 bytes. The median was 578,570,952 bytes with
sharing disabled and 580,963,016 bytes with sharing enabled. The enabled
median was 2,392,064 bytes higher. The samples overlap and one-minute host
load ranged from 26.71 to 42.55. All six audits, rendered pixels and exit
checks passed. These pairs establish no isolated footprint reduction.

In a separate replay with retired source and syntax storage protected,
two cached Primer React sheets each reused 1,778 deferred declaration
lists. That launch matched the frozen reference and settled at 575,360,024
bytes. The browser and guard exited zero.

### Retired linked stylesheet scans

`35f25a05c` collects linked stylesheet candidates and compares their full
source keys in temporary storage. Only a changed set publishes new keys
and URLs. The focused test scanned an unchanged 112 KiB stylesheet eight
times and retained fewer than 64 KiB in the document arena. It verified
CSSOM identity for unchanged content, new rules after a source change and
the old sheet's accessible values and relative URL after replacement.
Local media updates, remote redirects and content-type checks passed.
The link tests passed in preallocated and Boehm modes.

A later control used the `b8d28fc3e` bundle again at a one-minute host load
of 8.33 to 8.66. It settled at 565,430,984 bytes on one live visit and at
580,782,816 and 580,766,384 bytes on two frozen visits. Median peaks were
1,007,701,424 bytes live and 1,047,129,508 bytes frozen. All audits,
reference pixels, PID adoptions and exits passed.

Receipt `20261127-124324-ec69bbbf` sealed `35f25a05c`. Its single-unit C
`-prod` executable SHA-256 was
`3a9793f9d0c696e10185f60e34595a9f8006724ff0a23ec35a39e3ac12407aeb`.

| Workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Live | 624,609,968 / 587,385,520 / 575,326,872 | 587,385,520 | 1,033,588,120 |
| Frozen | 587,877,088 / 581,487,280 | 584,682,184 | 1,047,637,400 |

All five audits and PID adoptions passed, both frozen captures matched the
reference exactly, and browser and guard exits were zero. Host load ranged
from 6.83 to 7.88. The frozen median was 3,907,584 bytes higher than the
later control, and the live median was 21,954,536 bytes higher than its
single live sample.

The protected replay counted 45 fallback scans. Four had 121 link
elements and none had a fallback stylesheet candidate. That run matched
the reference PNG and settled at 580,160,536 bytes. In a separate replay,
`vmmap -summary` at 17.03 seconds reported 402.8 MiB of dirty untagged pages,
119.9 MiB of dirty WebKit Malloc pages and 2,752 KiB of dirty JIT code.
The mapping run and both guards exited zero. These per-process VM classes
use separate accounting from the settled process-tree footprint.

`3c7e656e8` reverted the link scan experiment after the higher footprint
and zero fallback candidates. The tracked source matches the earlier
`b8d28fc3e` implementation. Its verified live median remains 560,695,984
bytes, 60,695,984 bytes above the 500 MB target. The managed build requested
by the rollback is pending.

### Layout line buffers and CSS declaration allocation

The rollback published as receipt `20261127-130316-0870fce1` after two
attempts stopped on input changes before preprocessing. The single-unit C
`-prod` executable SHA-256 was
`5d1371c8402a5e1e040fd330bc3c92c11298747c03dcdd0cc9e74ff91d841426`.
It ran the same fresh-profile 1024×768 workload and used the 15–18 s
whole-process-tree physical-footprint window.

| Workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Rollback, live | 572,967,624 / 574,507,720 / 559,991,448 | 572,967,624 | 1,005,800,856 |
| Rollback, frozen | 582,535,904 / 578,505,368 | 580,520,636 | 1,034,227,096 |

All five page audits and PID adoptions passed. The browser and guard exits
were zero, both frozen PNGs matched exactly, and the one-minute host load
ranged from 10.90 to 13.11 on the 18-CPU host.

A separate allocation probe on receipt `20261127-124324-ec69bbbf` sampled
main-thread bump allocations at 4,096-byte intervals through the frozen
capture. It counted 294,393,902 bytes in the native document arena and
79,093,883 bytes in the base arena with zero dropped samples. It excluded
in-place reallocations that bypassed the bump allocator and activity on
other threads. The allocation paths account for cumulative bytes and can
overlap by call stack. The instrumented executable used `-O1` without LTO
and matched the frozen reference before exiting zero under the guard.

Approximately 2.85 MiB was attributed to detaching cached line buffers
during the line-clamp commit. `a72e6d755` computes each clip before taking
write access and changes it through the scalar box record. A focused
harness using the sealed browser C verified that clearing a stale clip
preserved the shared line-buffer address. Both standalone V layout test
compiles exceeded the 12 GiB guard. The production line-clamp reftest
matched its reference, and the horizontal and vertical float fixture
matched the rollback capture with retired document geometry protected.

`14d49e894` passes computed longhand lookup keys by value. Generated C
keeps those temporary keys on the stack. The assertion-enabled longhand
reuse and font-relative suites passed with retired arena storage protected.
`6e33fb875` reuses the existing custom-property map while populating a CSS
declaration. The stylesheet workspace and declaration-builder checks
passed with arena protection, including duplicate custom properties and
`!important` precedence. The generated writer creates no temporary map on
the empty-target path.

Receipt `20261127-131346-94fa9f85` sealed `14d49e894` and the line-clamp
change later committed as `a72e6d755`. It also includes Metal shadow work
from `05f75788d`. The single-unit C `-prod` executable SHA-256 was
`1022468e91696b4ee415402675306bc1d7c0973074f288aface4ff005048f94f`.

| Workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Stack keys and line buffers, live | 572,361,416 / 553,454,256 / 560,499,304 | 560,499,304 | 988,974,464 |
| Stack keys and line buffers, frozen | 575,310,512 / 574,900,912 | 575,105,712 | 1,022,119,284 |

The live median fell 12,468,320 bytes and the frozen median fell
5,414,924 bytes from the fresh rollback. One-minute host load ranged from
9.31 to 10.69. All five audits and PID adoptions passed, both frozen PNGs
matched exactly, and browser and guard exits were zero. The comparison
measures the complete builds. The live median remains 60,499,304 bytes
above the target.

The first managed build containing `6e33fb875`, receipt
`20261127-132557-1a730be2`, stopped on source input changes during sealing.
The measured production build above precedes that change.

One diagnostic with the published executable disabled the JIT and set the
small, medium and large JavaScriptCore heap growth factors to 1.2, 1.2 and
1.12. The runtime reported all four settings. Settled footprint was
510,429,776 bytes live and 603,818,768 bytes frozen. Observed peaks were
902,712,584 and 1,017,122,272 bytes. Both audits and guards passed, and the
frozen PNG matched exactly. Each value represents one launch. The frozen
footprint was higher than the default cohort's 575,105,712-byte median.
[JavaScriptCore heap options](https://github.com/WebKit/WebKit/blob/main/Source/JavaScriptCore/runtime/OptionsList.h)

Three single-run frozen diagnostics used an instrumented copy of the same
sealed C (`-O1` without LTO, executable SHA-256
`eadcd7d0dd7c554b5319b95e46f3803189a0d1f923b3f7712ba18476fbc722e7`).
At the existing idle cleanup boundary, one launch requested an asynchronous
collection and one forced a full synchronous collection through the private
debugging API. The hooks ran once and took 0.01 ms and 16.18 ms respectively.

| Diagnostic | Settled footprint (bytes) | Observed peak (bytes) |
|---|---:|---:|
| Control | 579,832,520 | 1,029,557,680 |
| Synchronous collection | 573,295,304 | 1,021,529,520 |
| Asynchronous collection request | 576,998,088 | 1,038,224,816 |

All three matched the frozen audit and PNG. PID adoption succeeded and
browser and guard exits were zero. The single-run differences establish no
repeatable gain from collection. [JavaScriptCore collection entry points](https://github.com/WebKit/WebKit/blob/main/Source/JavaScriptCore/API/JSBase.cpp)

Follow-up JavaScriptCore runs used the same published executable
`1022468e…`. Each group had three live launches and two frozen launches.
The browser reported the requested options, all audits and guard exits
passed, and both frozen captures in each group matched exactly.

| Diagnostic | Live settled samples (bytes) | Live median (bytes) | Frozen settled samples (bytes) | Frozen median (bytes) |
|---|---|---:|---|---:|
| Heap growth factors only | 575,097,520 / 581,094,040 / 555,535,000 | 575,097,520 | 575,900,408 / 573,229,768 | 574,565,088 |
| JIT disabled only | 513,165,904 / 498,649,704 / 506,219,088 | 506,219,088 | 505,924,200 / 510,036,560 | 507,980,380 |
| JIT thresholds 500,000 for warm-up and 100,000 for soon | 548,375,216 / 539,921,048 / 545,737,368 | 545,737,368 | 560,286,408 / 560,302,792 | 560,294,600 |

The JIT-disabled cohort had median peaks of 902,991,112 bytes live and
930,827,540 bytes frozen. Its live median remained 6,219,088 bytes above
the target. These runs used diagnostic overrides and establish footprint
on GitHub under those options. The browser-wide JavaScript performance of
those settings was outside the measurement. [JavaScriptCore JIT and heap options](https://github.com/WebKit/WebKit/blob/main/Source/JavaScriptCore/runtime/OptionsList.h)

The retry published as receipt `20261127-133215-970c232e`, executable
SHA-256 `514aa949025639b9acc3925eedfca1a4d9053f37692fad0608317154e25f8f05`.
In addition to the existing layout and style-key changes, it includes
`6e33fb875` and the source packing later committed as `e97562792`.
The computed longhand and declaration-builder suites also passed with Boehm.

| Workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Production retry, live | 558,107,264 / 557,288,088 / 549,571,248 | 557,288,088 | 990,268,776 |
| Production retry, frozen | 572,934,832 / 573,344,456 | 573,139,644 | 1,011,928,448 |

The browser and guard exited zero, all PIDs were adopted, and the frozen
audits and images matched exactly. One-minute host load ranged from 9.09
to 12.90. The live median fell 15,679,536 bytes and the frozen median
fell 7,380,992 bytes from the fresh rollback. This full-build comparison
leaves the default live median 57,288,088 bytes above the target.

The same executable with `JSC_useJIT=false` settled at 510,773,840,
504,138,320 and 502,237,728 bytes live. Frozen runs stayed at 503,302,712
and 503,073,312 bytes. The medians were 504,138,320 bytes live and
503,188,012 bytes frozen, with median observed peaks of 899,829,000 and
914,730,224 bytes. One-minute host load ranged from 8.93 to 12.99. All
five launches passed their audits and PID adoption, both frozen images
matched exactly, and browser and guard exits were zero. The default
production cohort above used the standard engine configuration.

### Retained block snapshots and script response decoding

Two managed production attempts, `20261127-134523-070a263f` and
`20261127-135042-ec768564`, stopped on source input changes before C
preprocessing. The latest completed bundle remained available for control
and diagnostic runs.

An additional control used the same `514aa949…` executable. The live
settled samples were 558,664,344 / 584,141,536 / 565,545,648 bytes and
the frozen samples were 580,307,656 / 573,622,960 bytes. The settled
medians were 565,545,648 bytes live and 576,965,308 bytes frozen. Median
observed peaks were 1,013,239,168 and 1,039,576,448 bytes. All five page
audits, frozen captures, PID adoptions and browser and guard exits passed.

Two separate frozen VM-map runs on the same executable sampled the root
process near 17 seconds. Dirty WebKit Malloc fell from 116.1 MiB to
85.8 MiB with the JIT disabled. The default run also had 2,736 KiB of
dirty generated code. The settled process-tree footprints were 570,706,632
and 510,298,704 bytes. Both maps, browsers and guards exited zero and both
frozen PNGs matched. The VM-map classes account for mappings in the root
process, while the settled result uses process-tree physical footprint.

Disabling only the RegExp JIT settled at 576,555,648 bytes live and
570,624,712 bytes frozen. Capping the JIT worklist and each compiler tier
at one thread settled at 564,660,888 bytes live and 571,722,440 bytes
frozen. Each measurement was one fresh process. The installed framework
reported the setting overrides, all four browser and guard exits passed,
and both frozen captures matched. [JavaScriptCore tier and worklist options](https://github.com/WebKit/WebKit/blob/main/Source/JavaScriptCore/runtime/OptionsList.h)

`953fb6855` shares an already immutable line buffer or a scalar geometry
record when the native document owns the allocation. Mutation detaches
the scalar record. Temporary line storage and mutable grid geometry keep
the existing copy boundary. The V layout test compile reached the 12 GiB
guard. A focused harness using the sealed production C passed the sharing,
detachment and temporary-arena retirement checks.

`3cd68fc1b` decodes classic, worker and module response snapshots from
their private bytes. The preallocated and Boehm Fetch tests passed with
assertions enabled. They verified BOM and malformed UTF-8 handling, a
non-UTF-8 charset and an undisturbed stream. The 256 KiB UTF-8 case
allocated less than 4 KiB in addition to the returned text. The complete
standalone HTML scripting test compile reached the 12 GiB guard.

Receipt `20261127-135546-934169cb` sealed the layout change with
`51affa655` and `a163727d1`. Its single-unit C `-prod` executable SHA-256
was `6bd253b0e85f5917bb7c5f4f4d09b63bcea0914ad5ea0378ce33252d2c67d1bb`.

| Workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Retained geometry, live | 546,556,592 / 576,621,232 / 563,153,584 | 563,153,584 | 1,000,541,568 |
| Retained geometry, frozen | 580,487,880 / 572,246,680 | 576,367,280 | 1,037,733,260 |

The fresh control ranged from 8.20 to 9.54 one-minute host load. During
the candidate cohort it ranged from 6.92 to 9.06. The settled medians
fell by 2,392,064 bytes live and 598,028 bytes frozen relative to the fresh
control. Samples overlap and the earlier 557,288,088-byte live median
remains lower. This comparison measures the complete builds. All five
audits, PID adoptions, browser exits and guard exits passed. Both frozen
captures and the intrinsic-button and reverse-flex reference captures
were pixel-exact. The focused captures protected retired document
geometry arenas.

A frozen allocation diagnostic used the same sealed C input with counters
at snapshot publication (`-O1` without LTO, executable SHA-256
`09bc03710ec9f99b18e5ace86c8f438f6302e9422b5defbb823aec512488d374`).
It shared 1,648 line buffers and 1,351 scalar records, avoiding 1,673,296
bytes of nominal copy payload. That count measures data copied by this path.
The instrumented launch passed the audit, exact PNG comparison, PID adoption
and both exit checks.

The published `6bd253b0…` build also ran with `JSC_useJIT=false`.
All five processes reported the override and passed page, pixel, PID and
exit checks. One frozen run settled substantially higher than the other.
The browser root accounted for both frozen footprints in the settled window
after the adblock worker exited.

| Diagnostic workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Retained geometry, JIT disabled, live | 509,381,176 / 503,466,576 / 510,970,424 | 509,381,176 | 930,270,472 |
| Retained geometry, JIT disabled, frozen | 509,938,280 / 596,347,640 | 553,142,960 | 979,733,852 |

A frozen stylesheet trace on the same published build saw five conversions of
the 303,446-byte Primer React stylesheet. Three hit the rule syntax cache and
two reused 1,778 declaration source lists each. No stylesheet used the
separate repeated tokenizer-input cache. Idle cleanup released rule cache
leases covering 9,961,472 bytes across two entries. The trace settled at
572,902,112 bytes, passed the page audit and matched the frozen PNG exactly.
The browser and guard exited zero.

Production receipt `20261127-140612-d0fa5007` included `3cd68fc1b`.
Its single-unit C `-prod` executable SHA-256 was
`298d12d9a696b771b03b7b025a17ba82f575369e16d987aef0ad94630cb6c826`.
The generated C uses direct body decoding in both worker entry points and
in the module fallback. The module path with transported bytes still decodes
those bytes. The guarded headless smoke check passed.

| Workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Script decoding, live | 570,313,392 / 567,151,280 / 560,269,976 | 567,151,280 | 1,007,717,784 |
| Script decoding, frozen | 573,688,496 / 571,165,312 | 572,426,904 | 1,034,702,220 |

The live median rose 3,997,696 bytes and the frozen median fell 3,940,376
bytes from the preceding complete build. One-minute host load ranged from
6.23 to 8.65. Both cohorts' settled samples overlap. All five launches
passed the page audit and PID adoption and exited zero under the guard.
Both frozen PNGs matched exactly. The classic-worker, compact shadow and
module, intrinsic-button, and reverse-flex captures matched their existing
references pixel for pixel with retired document geometry protected.
The best default live median remains 557,288,088 bytes, 57,288,088 bytes
above the target.

An allocation diagnostic built from that receipt's sealed C used `-O1`
without LTO and executable SHA-256
`334866757aa6378ab465ba9fc68f5bf58b1ad19c09844e102cf4e11888bd87a8`.
It recorded 36,419 backtraces at 8 KiB intervals with zero dropped samples.
Main-thread bump allocations totaled 282,452,123 bytes in the native
document and 77,035,996 bytes in the base arena. The totals exclude other
threads, temporary scopes and reallocations that grew in place. The
instrumented replay settled at 579,652,344 bytes, matched the frozen audit
and PNG, and passed PID adoption and both exit checks.

Stylesheet rule conversion accounted for 55,934,976 cumulative document
bytes, including 11,091,968 directly in deferred declaration construction.
Retained formatting context calls accounted for 49,537,024 document bytes,
including 3,956,736 under input vector cloning. Decoding UTF-8 source into
strings accounted for 5,218,304 cumulative base bytes, and publishing
completed Fetch accumulator bytes accounted for 3,473,408. These counts
attribute allocations by sampled stack and may overlap. The settled
footprint uses separate process-tree accounting.

### Deferred CSSOM declaration objects

`05e1aa495` keeps the deferred input on the rule and creates the mutable
declaration object and its custom-property map on first access. Resource
discovery and generated-content preflight can read the deferred input.
First access publishes the object and its parsed values in the rule's
native arena. Each sheet retains independent CSSOM objects and mutations.

The C backend passed the deferred declaration tests with preallocation
and Boehm. The preallocated resource URL, generated pseudo-content, shared
declaration source and stylesheet conversion tests passed with retired
arenas protected. The new ownership test materialized a rule while a
second document and a temporary scratch scope were entered, retired both,
and then verified stable CSSOM identity, property access and independent
mutation. The standalone conditional-rule deletion test needs helper
definitions from the neighboring deletion suite.

Five fresh control launches on the published `298d12d9…` build used the
same 1024×768 capture and 15–18 second settled window. The one-minute
host load ranged from 6.48 to 9.64. All five page, PID and exit checks
passed and both frozen PNGs were exact.

| Control workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Live | 559,450,800 / 558,844,568 / 551,373,464 | 558,844,568 | 994,233,728 |
| Frozen | 569,477,832 / 571,869,872 | 570,673,852 | 1,032,023,436 |

The control also passed a CSSOM mutation and identity fixture with two
large sheets and the generated-pseudo, selector-list and classic-worker
reference captures. All four pixel comparisons and browser and guard
exits passed with retired stylesheet and geometry arenas protected.

Managed attempts `20261127-142735-e917cb0f` and
`20261127-143322-9893ebe7` stopped when repository inputs changed before
preprocessing. Receipt `20261127-143856-d2ea1783` sealed the declaration
change and the concurrent idle arena cleanup, writable stream ownership,
and DOM insertion updates.

An instrumented replay from that sealed C (`-O0` without LTO, executable
SHA-256 `33f31a86d67ed0d9dd0c11439f8ed5b85c960090a4fc3b67570bb27ef56278a9`)
recorded 23,074 deferred declaration instances and 758 first accesses.
The 22,316 instances without a wrapper avoided 7,319,648 bytes of CSSOM
objects and map headers over the capture. This counts allocated payload
before the additional per-rule pointer and allocator overhead. The
instrumented replay settled at 554,879,640 bytes and peaked at 988,630,424
bytes. It passed the complete frozen audit, exact PNG comparison, PID
adoption and both exit checks.

The published single-unit C `-prod` build had executable SHA-256
`a372414b59734156296eed3f15df836d44b805e73d8822ea94efae5c614fc759`.
Its headless smoke, page audits, frozen PNGs, PID adoptions and all browser
and guard exits passed. Host one-minute load ranged from 6.84 to 9.53.

| Production workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Live | 544,557,720 / 567,675,640 / 562,236,032 | 562,236,032 | 989,056,504 |
| Frozen | 558,123,672 / 556,960,432 | 557,542,052 | 1,006,062,964 |

Against the fresh control, the frozen median fell 13,131,800 bytes and
the live median rose 3,391,464 bytes. The live samples overlap. These
figures compare complete builds. The CSSOM fixture and all three focused
reference captures were pixel-exact with retired arenas protected. The
best default live median remains 557,288,088 bytes.

The same executable ran a separate cohort with `JSC_useJIT=false`. The
runtime reported the override in all five processes. One-minute load
ranged from 6.63 to 9.28. All page audits, both frozen PNGs, PID adoptions
and browser and guard exits passed.

| Diagnostic workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| JIT disabled, live | 508,873,296 / 485,960,248 / 487,819,856 | 487,819,856 | 924,978,440 |
| JIT disabled, frozen | 597,003,048 / 589,073,168 | 593,038,108 | 1,013,280,212 |

Two live launches and the live median fell below 500,000,000 bytes under
the diagnostic setting. Both frozen launches exceeded the default frozen
footprint. The published build's default live median remains 62,236,032
bytes above the target.

### Reclaimable block layout snapshot storage

`1d15f3192` gives each native layout pass a releasable arena for the input
and geometry-index vectors of its retained block snapshots. The next
published pass keeps an arena alive while any of its snapshots are reused.
When the last pass drops the snapshots, the arena returns its storage to
the allocator. Line and rare geometry remain document-owned so copied DOM
visual-line providers can outlive an eviction.

Three standalone V layout test compilations reached the 12 GiB process-tree
guard. The equivalent ownership check compiled from the generated C and
from the sealed C of receipt `20261127-150939-af5e55ee`. Both executables
verified the snapshot inputs and values were in the new arena, checked reuse
after retiring the first layout pass, observed release after eviction, and
compared both lazy copies' visual lines with the original geometry. The same
checks passed again with retired geometry, layout passes and snapshot arenas
protected. The sealed check executable SHA-256 was
`4216e06b375c85966e2552bd5f68da1eae2d3e24041aa99aaad996a350beaead`.

An instrumented `-O0` replay without LTO used generated C from
`20261127-150515-70042a91`. Its executable SHA-256 was
`6e2eff165f2fcb38a69a47768a7e17ee7500f3212faf82b06f0354e29ffd045f`.
With retired arenas protected, the page matched the full frozen audit and
reference PNG. One arena released 21,799 used bytes before the capture marker.
Another five released after that marker. Together these releases accounted for 7,521,841
used bytes and 9,437,184 bytes of arena capacity. The replay settled at
557,682,792 bytes and peaked at 993,317,736 bytes. PID adoption and browser
and guard exits passed.

The managed single-unit C `-prod` build `20261127-150939-af5e55ee`
sealed the change and passed headless smoke. The module-cache diagnostic
held a read lease through the publication window. The worker discarded
that artifact once it saw a newer request and started another build.

| Fresh control workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Live | 547,179,208 / 540,347,080 / 560,712,440 | 547,179,208 | 988,941,744 |
| Frozen | 573,950,688 / 564,972,280 | 569,461,484 | 1,028,345,276 |

The control used `a372414b59734156296eed3f15df836d44b805e73d8822ea94efae5c614fc759`,
the 1024×768 document capture with 2× rendering, default JavaScriptCore,
fresh private profiles and caches, and a 15–18 s process-tree footprint
window. All five browser and guard exits, PID adoptions and content checks
passed. Both frozen PNGs were exact. The 18-CPU host retained OS caches
and its one-minute load ranged from 9.92 to 12.17.

A separate instrumented executable tested JavaScriptCore collection on
the first eligible idle cleanup. The executable SHA-256 was
`26feea6c620b01f2e0fb1316e64d5aed5f7bad5a516013a09176f780066bafff`.
The public collection call hints that
the VM can bring forward a full collection. The synchronous full
collection used the diagnostic API. [WebKit API implementation](https://github.com/WebKit/WebKit/blob/main/Source/JavaScriptCore/API/JSBase.cpp)
[WebKit heap scheduling](https://github.com/WebKit/WebKit/blob/main/Source/JavaScriptCore/heap/Heap.cpp)

| Collection diagnostic | Settled footprint samples (bytes) | Median settled (bytes) |
|---|---|---:|
| Frozen control | 559,680,176 / 565,938,888 | 562,809,532 |
| Frozen public hint | 552,667,776 / 550,472,368 | 551,570,072 |
| Frozen synchronous full collection | 562,563,784 / 559,794,864 | 561,179,324 |
| Live control | 538,675,864 / 543,804,056 | 541,239,960 |
| Live public hint | 537,004,648 / 544,959,104 | 540,981,876 |

All ten audits, PID adoptions and browser and guard exits passed. All
six frozen PNGs were exact. The one-minute host load ranged from 7.27 to 8.75
for frozen trials and from 9.30 to 10.64 for live trials. The live median
moved by 258,084 bytes and one paired visit used more memory with the hint.

The native module script cache was also toggled in the earlier `-O0`
diagnostic executable. All eight audits, PID adoptions and exit checks
passed, and all four frozen PNGs were exact.

| Module cache diagnostic | Settled footprint samples (bytes) | Median settled (bytes) |
|---|---|---:|
| Frozen cache enabled | 560,564,888 / 557,763,200 | 559,164,044 |
| Frozen cache disabled | 553,437,872 / 544,230,040 | 548,833,956 |
| Live cache enabled | 538,266,240 / 543,599,184 | 540,932,712 |
| Live cache disabled | 539,216,536 / 538,397,288 | 538,806,912 |

A further diagnostic requested `JSC_useDFGJIT=false` and
`JSC_useFTLJIT=false` in the same executable. The live default samples
were 547,089,024 and 543,689,344 bytes. The live requested-option samples
were 540,936,880 and 531,909,272 bytes. The frozen default samples were
551,340,744 and 562,350,792 bytes. The frozen requested-option samples
were 540,543,664 and 553,650,864 bytes. All eight browsers exited zero and
the content checks and four frozen PNGs passed. The installed
JavaScriptCore shell printed both options as overridden. The browser
logs lacked effective-option output, so the driver's flag checks failed
and the guard recorded its exit code 1. These samples are exploratory.


The replacement published as receipt `20261127-151947-be855e39` with executable
SHA-256 `1dbe8e6ee6cce4078e034b9a9726d604b29153d8a1d1835f95d603c62dc7fe79`. The sealed single-unit C
`-prod` source includes `1d15f3192`, the concurrent tag-history change
`6542e8540` and the script-discovery change `3a1641fb2`.

| Production workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Live | 552,766,152 / 542,755,528 / 546,687,712 | 546,687,712 | 984,419,808 |
| Frozen | 554,617,568 / 561,040,024 | 557,828,796 | 1,012,395,428 |

The live median fell 491,496 bytes, with overlapping samples.
The frozen median fell 11,632,688 bytes. These are complete-build
comparisons. The 500 MB settled target remains open. The five fresh
launches passed the hydrated-page audits and both frozen PNGs matched.
The browser and guard exits were zero and the guard adopted all five PIDs.
The host's one-minute load ranged from 7.51 to 8.93.

The guarded headless smoke check passed. The overflow-clip inline-block
baseline, inline-block float painting order, and selection focus between
text controls matched their references and their control captures pixel
for pixel with retired arenas protected. A separate protected GitHub
replay passed the frozen audit and reference PNG, settled at
566,513,912 bytes and peaked at 1,021,072,352 bytes.
Its browser and guard exited zero and PID adoption passed.

### Retired selector-index compaction

`f38b5d239` stores the document's selector lookup map in a releasable
arena. Idle cleanup rebuilds the map after substantial growth, then
returns its obsolete backing arrays to the allocator. The parsed
selector graphs still belong to the document. The index keeps its entries
across stylesheet loads and preserves standalone and relative modes.

The focused C-backend V tests passed normally, with retired selector
arenas protected, and with Boehm on the ordinary parser path. The
8,193-entry preallocated index went from 2,187,292 to 1,137,872 used
bytes. The test checked key lookup, both selector identities,
independent CSSOM mutation in the surrounding suite, and release of the
old arena and the document's final index. A second idle pass preserved
the compacted index.

The allocation sampler derived from `20261127-151947-be855e39` used
`-O0` without LTO and executable SHA-256
`ac0e28e8787bb57dbbfdf531da91325559e7c7516cd389ec0cfce9342efeca65`.
Two frozen runs sampled main-thread bump allocations at 8 KiB intervals.
Arena scopes that matched the active retained owner accounted for
324,395,008 cumulative bytes, including 3.49 MiB of dense-array growth
in the rule selector memo. Base allocation accounted for 77,815,808
cumulative bytes. Both audits, frozen PNGs, browser and guard exits,
and PID adoptions passed.

Four more runs on that diagnostic executable toggled the raw stylesheet
rule cache. The cache-enabled and disabled settled samples were
554,928,840 and 574,237,432 bytes frozen and 538,151,552 and 549,251,712
bytes live. The enabled runs reported dropping 9,961,472 bytes of raw
cache capacity on the frozen page and 14,453,254 bytes on the live page.
Each configuration has one launch per workload. The four audits, both
frozen PNGs, browser and guard exits, and PID adoptions passed.

A second probe used the sealed source of `20261127-153038-7c46ee7a`
and executable SHA-256
`cb9c516f33dc0e76857ec7a6ada82d7cc5b7a10216cadd46aed6f571b5413f40`.
Its capture-time inventory observed 244,875,382 bytes in the live
document arena and 79,821,098 bytes in the main thread's base arena.
The live paint tree projections and retained block snapshots used
10,371,575 and 7,365,564 bytes, respectively. On the frozen page these
values were 264,044,433, 78,989,720, 9,838,357 and 7,500,042 bytes.
The inventory counts arena usage at the capture audit. Its two
process-tree footprint samples, taken before capture, were 542,722,688
bytes live and 552,815,280 bytes frozen. Browser and guard exits, PID
adoptions, page audits and the frozen PNG passed.

A live allocation sample from the same sealed source
(`8bfd59b56dc9e1a308743e03bc0e2f61a6840ce7222779d16d780b596013f1d8`)
filtered the main-thread bump allocator to native document arenas.
It recorded 245,530,624 cumulative bytes, including 16.12 MiB of
dense-array growth, 6.52 MiB in CSS rule construction and 6.35 MiB
in glyph-run cloning. The audit and PID adoption passed and the
browser and guard exited zero.

One live pair and one frozen pair tested early release of the retained
block snapshot arenas at idle. Both used the same diagnostic executable
SHA-256 `ed728df7daec692d4632d31d65fa9a13d973e84f0450ee09f733f5620ff5ec04`
from the second probe's sealed source. Before capture the release path
discarded 7,500,042 bytes of snapshot payload frozen and 7,365,564 bytes
live. The live footprint moved from 539,732,608 to 541,690,544 bytes.
The frozen footprint moved from 556,632,752 to 547,850,928 bytes.
The four audits, both frozen PNGs, all PID adoptions, browser exits and
guard exit passed. Production retained the existing idle policy.

The production control was receipt `20261127-153038-7c46ee7a`,
executable SHA-256
`40e6e13bd710e1b82a6e0dfd0ff355789d44f83ee269bd6211854245ffbfbe9f`.
Receipt `20261127-154309-62aeef8c` published the compaction change with
executable SHA-256 `8273ab499e9f4437ae7c619a29e047b4d892323189fb7d03991068509833bbe4`.
Both used single-unit C with literal `-prod`. The alternating cohorts
used default JavaScriptCore, fresh private profiles and caches, a
1024×768 capture at 2× rendering scale, and the established 15–18 s
settled process-tree physical-footprint window. The 18-CPU host retained
its OS caches. One-minute host loads were 10.24–13.65 for the
control and 9.03–9.80 for the candidate.

| Build and workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Control, live | 546,884,224 / 544,328,344 / 542,304,920 | 544,328,344 | 980,929,896 |
| Control, frozen | 559,680,176 / 557,353,672 | 558,516,924 | 1,020,997,028 |
| Candidate, live | 548,850,328 / 556,010,160 / 551,652,040 | 551,652,040 | 997,789,056 |
| Candidate, frozen | 559,909,552 / 552,700,616 | 556,305,084 | 1,014,885,796 |

The complete-build live median rose 7,323,696 bytes. The frozen
median fell 2,211,840 bytes. All ten browsed page audits, both
frozen captures per build, all PID adoptions, browser exits and guard
exits passed. The production smoke check passed. The live settled
500 MB target remains open.

With retired document selector and parser arenas protected, a separate
production replay compacted the index from 5,034,847 to
2,936,695 used bytes before capture. It matched the frozen PNG and
audit, settled at 554,257,216 bytes,
and passed the PID adoption and both exit checks. An 8,193-selector
local fixture also compacted on idle. A timer then inserted a sheet
and edited its selector through CSSOM, verifying the background color
after each mutation. The final capture matched its reference pixel for
pixel with retired index storage protected.

A same-executable live diagnostic isolated the index storage and compaction
from the other production inputs. The sealed candidate used `-O0` without
LTO, executable SHA-256
`8c5d576fd85e85e4e035a2481a577341f91fa48c59ccd7597496db460ae19a1e`.
A diagnostic switch selected the prior document-owned map for the first
and fourth fresh launches. In order, the settled results were 535,497,344
(prior), 545,737,392 (compaction), 543,296,152 (compaction) and 534,088,272
(prior) bytes. Compaction reduced the local index by 2,098,181 bytes in
each enabled run. The process-tree median rose from 534,792,808 to
544,516,772 bytes. All four live content audits and captures, PID
adoptions, browser exits and the guard exit passed. The one-minute load
ranged from 8.43 to 10.04. Live screenshots were recorded with each
visit and varied with live content.

`a454cd248` restored the document-owned map after both the production
and same-executable comparisons found higher live footprint. The
restored parser and document selector tests passed with and without
protection on temporary selector arenas.


### Borrow parsed selectors during rule-cache indexing

`ea29767e6` passes references to the parsed simple selectors during
bucket selection. The previous C output heap-allocated a copy while
checking whether each selector simplified to an id, class, attribute
or tag bucket. The live allocation sample attributed 3.38 MiB to
the main simplification function alone. The rule cache still takes the
same class, id, tag and attribute paths in the same order.

The focused common-subject, attribute/tag, pseudo-class subject and
disjunctive-mask suites passed normally and with protected temporary
selector arenas. The common-subject suite also passed using Boehm.
The allocation check ran 2,048 rounds through the parsed components
and the attribute/tag path, using zero bytes in its test arena.


The same-executable diagnostic used the sealed compaction build
`20261127-154309-62aeef8c` and executable SHA-256
`a07576993046fc447d844311ffec98221a9edf4e148acdeaa483b3ea86bfaf18`.
Its `-O0` build without LTO could place five read-only selector copies
on the stack for the comparison. The committed V code borrows each
selector directly from its parsed compound. The sealed production C
for `20261127-160629-d47f2ac3` passes pointers through the same helpers.

| Diagnostic workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Heap copies, live | 551,865,008 / 541,493,864 | 546,679,436 | 966,118,820 |
| Stack copies, live | 546,884,248 / 540,002,896 | 543,443,572 | 974,523,740 |
| Heap copies, frozen | 557,714,120 | 557,714,120 | 1,005,735,392 |
| Stack copies, frozen | 547,785,392 | 547,785,392 | 991,464,880 |

The live settled diagnostic median fell by 3,235,864 bytes and the
live observed peak median rose by 8,404,920 bytes. The one frozen pair
settled 9,928,728 bytes lower with stack copies. Both frozen PNGs
matched exactly. All six page audits, captures, PID adoptions and
browser exits passed. The guard exited zero. The 18-CPU host's
one-minute load ranged from 8.30 to 10.51.


Two additional runs of that executable traced rule-cache rebuilds.
Each built the document cache once, from 21 author sheets on the live
page and 26 on the frozen page. Each also built two shadow-scope caches.
The live and frozen diagnostics settled at 536,521,320 and 554,142,384
bytes. Both page audits, the frozen PNG, PID adoptions and exit checks
passed. Reclaiming older full document rule-cache generations would
have had no effect in these two launches.


The managed build published `20261127-160629-d47f2ac3` with executable
SHA-256 `9a044c1be29c746e1ae31ced00688d0880ed33646794f8f16fe1ba45b2950c3a`.
Its sealed inputs include the index rollback and the selector borrowing
change. It used single-unit C with literal `-prod`. The cohort used the
same live/replay order, viewport, fresh profiles, caches and 15–18 s
settled window as the earlier production build. The one-minute load
ranged from 8.08 to 10.49. The guarded production smoke check passed.

| Production workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Live | 548,326,088 / 548,883,096 / 561,646,256 | 548,883,096 | 985,615,744 |
| Frozen | 562,105,056 / 564,611,808 | 563,358,432 | 1,015,827,900 |

All five page audits, both frozen PNG comparisons, all PID adoptions
and browser and guard exits passed. The complete build's live median
fell 2,768,944 bytes from the selector-index compaction build and
exceeded the earlier production control by 4,554,752 bytes. The
frozen median exceeded that control by 4,841,508 bytes. The lowest
measured default production live median remains 544,328,344 bytes.
The measured production build is 48,883,096 bytes above the 500 MB
settled target.

The published build also passed the 8,193-selector CSSOM fixture with
protected selector and stylesheet arenas. It reused the document-owned
selector graph, updated the rendered background after stylesheet insertion
and selector edits, and matched the reference pixel for pixel.

### DOM query parse ownership and JavaScriptCore heap policy

On the previous production executable
`9a044c1be29c746e1ae31ced00688d0880ed33646794f8f16fe1ba45b2950c3a`, a
separate instrumented live visit recorded 7,664 `matches` calls, 122
first-selector calls and 7,637 DOM tree version reads at the capture audit.
The browser was the only sampled task left at the end of the settled
window. `vmmap` at about 17 seconds reported 369.3 MiB of dirty untagged
pages and 117.8 MiB of dirty WebKit Malloc pages. The audit, mapping,
browser, PID adoption and memory guard checks passed.

The DOM query change puts the cache, parsed selectors and lazy subject
buckets in the native document's allocation owner. Retirement clears the
callback hook before its backing data can be released. The parser
publishes only the owned selector graph and retires parser temporaries
before returning. The
synchronous script bridge borrows its inputs, and cache insertion owns
the selector graph and lookup key. A 32-selector regression case reduced
retained parser allocation from 711,865 to 5,288 bytes. Other focused
checks verified query identity, invalid-selector caching, live DOM changes
and retirement with protected arenas.

The fresh control on `9a044c1b…` used the usual empty profiles and caches,
default JavaScriptCore, 1024×768 viewport at 2× and 15–18 s process-tree
physical footprint. It measured 547,760,864 / 537,922,248 / 557,746,888
bytes live, median 547,760,864, and 559,942,296 / 557,812,400 bytes frozen,
median 558,877,348. Median observed peaks were 990,219,744 and
1,023,667,560 bytes. All five audits and PID adoptions passed, both
frozen pixels were exact, and browsers and the guard exited zero.

Mini VM mode uses a smaller proportional heap growth factor, allows
unused unlinked bytecode to be discarded and defers eager time-zone preparation. The
default JIT tier options remain enabled in this mode.
[WebKit VM policy](https://github.com/WebKit/WebKit/blob/main/Source/JavaScriptCore/runtime/VM.h)
[WebKit heap growth](https://github.com/WebKit/WebKit/blob/main/Source/JavaScriptCore/heap/Heap.cpp)
[WebKit VM initialization](https://github.com/WebKit/WebKit/blob/main/Source/JavaScriptCore/runtime/VM.cpp)

A diagnostic used already-published receipt `20261127-161907-9ba2c762`,
executable SHA-256
`738f6a0eed8791bb64c0af8482b710e955d97ffbafb5b0c04a93422a79486b51`.
It alternated the Mini VM setting in fresh launches. The option dump
confirmed the requested mode with the JIT, DFG and FTL enabled. All six
audits and PID adoptions passed, the frozen PNGs matched and all browser
and guard exits were zero. One-minute host load ranged from 7.88 to 10.54.

| Diagnostic workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Ordinary VM, live | 547,850,952 / 542,296,752 | 545,073,852 | 987,573,680 |
| Mini VM, live | 492,456,576 / 493,898,416 | 493,177,496 | 902,270,288 |
| Ordinary VM, frozen | 552,585,928 | 552,585,928 | 1,020,317,104 |
| Mini VM, frozen | 511,740,544 | 511,740,544 | 928,222,592 |

A separate pair on that executable reduced the ordinary VM's
`heapGrowthMaxIncrease` to 0.20. It settled at 534,514,400 bytes live and
534,858,440 bytes frozen. Both page audits and PID adoptions, the frozen
PNG and browser and guard exits passed.

Three further alternating frozen pairs used the same executable
with option dumping disabled. All three Mini VM footprints were below
all three controls. The CPU endpoint was the last completed process-tree
`proc_pid_rusage` sample before 18 seconds, including startup and idle
activity through that endpoint and excluding PNG capture, the GPU and
external services. The sums are lower bounds for observed tasks and
retain missing worker exits. This scope measures work done through a
fixed time and does not establish a load-time ratio.

| Frozen condition | Settled footprint (bytes) | Observed instructions through second 18 |
|---|---:|---:|
| Ordinary VM | 555,739,848 / 543,066,824 / 553,749,192 | 18,112,570,181 / 17,993,228,162 / 17,977,748,480 |
| Mini VM | 496,339,632 / 497,445,504 / 497,109,656 | 20,923,488,170 / 20,516,036,650 / 20,731,730,256 |

The median settled footprint fell from 553,749,192 to 497,109,656 bytes.
Median observed instructions rose from 17,993,228,162 to 20,731,730,256
(15.2%). Every audit, frozen PNG, PID adoption, browser exit and guard
exit passed.

The same frozen CPU pairs ran at one-minute host loads from 11.52 to
15.73. One ordinary launch retained the helper's final sample. The
other five launches each missed one helper's final sample.

Two alternate Mini VM growth factors used the same executable,
instruction boundary and option-dump-free configuration. At 1.3,
the live samples were 492,227,248 and 494,455,472 bytes and the frozen
sample was 496,421,528 bytes. At 1.4, the live samples were 490,244,760
and 504,875,648 bytes and the frozen sample was 500,124,312 bytes.
The frozen observed instruction counts were 20,619,292,020 and
20,400,292,860, respectively. All six audits, both frozen PNGs, PID
adoptions and exits passed. The alternate factors each had one frozen
trial and the 1.4 pair crossed 500 MB live. The first production
change used the engine's default Mini VM factor of 1.20.

`7abae9a6b` sets the macOS browser's compact heap default after
dispatching self-helper process roles. `7242f790d` later restored the
ordinary policy by default, because each Mini VM collection is a full one
and YouTube loads used about 40% more CPU. `VOX_JSC_MINI_VM_GROWTH=1.10`
selects the compact heap again; see
[YouTube against Brave](YOUTUBE_BRAVE_PARITY.md#javascriptcore-heap-policy). Existing explicit heap-policy
settings take precedence. JavaScriptCore defines the remaining JIT and
heap options, and child processes may inherit the environment.
The startup test verified overrides and exercised script execution,
Intl time zones and WebAssembly in an actual JavaScriptCore context.

`c7997a810` implements the selector ownership change. The CSS query
plan, query engine, general selector walk and compact querySelector
and matches suites passed normally and with the relevant scratch
arenas protected. The plan suite also passed with Boehm.

A long visit per workload kept that same executable and Mini VM enabled
through a 64-second capture delay. The 15–18 s and 57–60 s settled
footprints were 499,239,576 and 492,554,904 bytes live and 496,077,464
and 495,045,272 bytes frozen. Observed peaks through second 60 were
923,585,920 and 912,870,760 bytes. Both audits, the frozen PNG, PID
adoptions and browser and guard exits passed.

The first published compact-heap build used single-unit C with literal
`-prod`, receipt `20261127-164107-e5139ab4` and executable SHA-256
`349d966f111c758176343b65b8ac1582f689ffe7db515e8c531e28687c947db0`.
Its sealed inputs include both commits. Two preceding attempts stopped
when repository inputs changed before preprocessing. The fresh
production cohort left the JavaScriptCore options at their defaults,
used the same fixture and capture settings as the control and ran
at one-minute host loads from 6.34 to 9.66.

| Workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Live | 503,679,616 / 513,673,904 / 498,961,000 | 503,679,616 | 915,230,056 |
| Frozen | 499,616,384 / 493,980,288 | 496,798,336 | 918,048,116 |

All page content audits, both frozen PNGs, PID adoptions and browser
and guard exits passed. A separate headless run confirmed that Vox
selected Mini VM with JIT, DFG and FTL enabled. Eleven SVG image
source-switch and paint-server mutation reftests matched exactly on
both the control and the new build with query scratch storage protected.
One earlier check could not load the pixel helper's allocator library.
The replacement comparison used ImageMagick's exact pixel count.

The production live median fell 44,081,248 bytes from the fresh control
and remained 3,679,616 bytes above 500 MB. The frozen median fell
62,079,012 bytes. These compare complete builds.

The published `349d966f…` executable then ran a live
default/1.10/1.15/1.15/1.10/default comparison. Each launch used a
private profile and cache. One-minute load ranged from 5.45 to 6.01.
The two smaller settings explicitly enabled Mini VM and supplied the
growth factor. The engine ran with option dumping disabled.

| Live setting | Settled footprint (bytes) | Observed instructions through second 18 |
|---|---:|---:|
| Engine default 1.20 | 494,111,312 / 574,327,592 | 21,701,904,105 / 24,975,490,555 |
| 1.10 | 485,264,024 / 484,297,344 | 21,396,736,428 / 21,271,985,029 |
| 1.15 | 498,240,152 / 491,784,808 | 21,349,223,953 / 21,181,725,958 |

The 1.10 visits both had at least 14.7 MB of headroom below the
500 MB goal. All six audits, PID adoptions and exits passed.
CPU accounting missed one helper's final sample in each visit.
The default cohort varied substantially, including the final
574,327,592-byte visit, which remains in the comparison.

An additional live/frozen pair kept the 1.10 factor through 64 seconds
on the same executable. Its 15–18 s and 57–60 s settled values were
486,230,632 and 476,433,000 bytes live and 488,098,432 and
486,886,016 bytes frozen. Both audits, the frozen PNG, PID adoptions
and exits passed.

`72c486f9c` uses 1.10 for the browser's default Mini VM growth factor.
The startup tests passed after the change, including the assertions for
each explicit policy override and the real-context script, Intl and
WebAssembly tests.

Three frozen pairs on `349d966f…` measured the chosen 1.10 setting
against the ordinary VM through the same 18-second instruction endpoint.

| Frozen condition | Settled footprint (bytes) | Observed instructions through second 18 |
|---|---:|---:|
| Ordinary VM | 562,203,408 / 553,454,256 / 552,651,464 | 18,223,068,374 / 17,977,503,780 / 18,079,100,202 |
| Mini VM at 1.10 | 490,236,544 / 497,765,016 / 497,060,456 | 20,565,924,500 / 20,495,829,449 / 20,498,506,154 |

The settled medians were 553,454,256 and 497,060,456 bytes. The median
observed CPU count rose 13.4%, from 18,079,100,202 to 20,498,506,154.
One ordinary run retained its helper's final sample. The other five
missed one final helper sample each. One-minute host loads ranged from
7.29 to 10.09. All six audits, frozen PNGs, PID adoptions and browser
and guard exits passed.
The tuned production build published as `20261127-165922-641b598f` with executable
SHA-256 `d1e8a3336ac36db6cb306fa5de95a0d417098b54c68600e496ddd6c617594cf5`.
It used single-unit C with literal `-prod`. These fresh launches used the same document viewport, scale, profile,
cache and 15–18 s footprint protocol as the fresh control. The
one-minute host load ranged from 7.60 to 9.18.

| Workload | Settled footprint samples (bytes) | Median settled (bytes) | Median observed peak (bytes) |
|---|---|---:|---:|
| Live | 496,183,936 / 502,237,824 / 526,568,064 | 502,237,824 | 912,657,792 |
| Frozen | 499,927,680 / 497,502,824 | 498,715,252 | 921,365,816 |

The live median fell 45,523,040 bytes (8.3%)
from the fresh ordinary-VM production control. 1 of 3 live
launches and 2 of 2 frozen launches met the 500,000,000-byte
settled target. All page audits, frozen PNGs, PID adoptions and
browser and guard exits passed. The guarded headless launch
confirmed the 1.10 growth factor, Mini VM, JIT, DFG and FTL settings.
All 11 SVG source-switch and paint-server reftests matched exactly
with query construction and matching scratch arenas protected.

Three further live launches used the same tuned production executable
with default JavaScriptCore and a 64-second capture delay. The driver
preserved the 15–18 s samples and separately measured the 57–60 s
window. The observation period changed for these launches. The
preceding 20-second cohort remains in the report. One-minute host
loads ranged from 8.56 to 10.00.

| Live window | Settled footprint samples (bytes) | Median settled (bytes) |
|---|---|---:|
| 15–18 s | 497,371,824 / 492,030,592 / 495,897,240 | 495,897,240 |
| 57–60 s | 494,340,784 / 488,819,328 / 492,374,680 | 492,374,680 |

All three live visits settled under 500 MB by the one-minute window
and passed the repository content audit. The median observed peak
through second 60 was 913,214,800 bytes. Browser and guard
exits were zero and PID adoption succeeded for every launch.

## LibJS memory on GitHub

These runs explicitly select LibJS. The archived fixture keeps its three
recorded compatibility substitutions. Every accepted frozen visit fulfilled
all 81 modules, initialized no JavaScriptCore context, passed the repository
and README audit, and matched the existing document PNG
`12675a3ea7b014919543ddb7506d28c5a2a0b587c69b3cd966e3c6382ff1ea45`.
The archive manifest SHA-256 is
`6967318760385b54c6abc8159419233f70ba64657e90780baaa7d0172e96b357`.

The first live LibJS visit reached the signed-out repository with 34 rows
and its README. Five modules rejected because `reportError` was undefined.
Commit links and the latest-commit section were missing. The incomplete
visit measured 919,817,504 B settled and 1,190,449,088 B at its observed
peak. The browser exited zero and the audited visit failed. A frozen
pilot on the same build completed at 1,843,400,880 B settled and
2,117,718,840 B peak with the profile's native cache enabled.

### Startup graphics memory

`6d481e870` skips rendering a Gaussian blur when the existing snapshot is
transparent throughout the filter's required input region, including its
halo. Quartz composites a transparent image with the original clip, opacity
and blend operation. A separate trace located the corresponding Core Image
compute allocation. All 20 optimized and ASan/UBSan native canvas runs
passed, including 16 new exact comparisons covering nonempty halo pixels,
transformed clips, copy mode after a snapshot, RGBA and BGRA. The filter
source and ownership test passed. The optional idle-memory fixture hit two
existing undeclared cleanup functions in its extracted dispatcher, which
was byte-identical to the baseline.
[Core Image region of interest](https://developer.apple.com/documentation/CoreImage/CIImage?language=objc)

On single-unit C `-prod` build `20261127-173503-65396d57`, executable
SHA-256 `d2f5b251aecea5307816d78765e5940b8f2a096bd92a75f04ad4d97693243e1f`,
two alternating pairs used the LibJS interpreter and frontend cache, fresh
private profiles and HTTP caches, and a 1024×768 viewport rendered at 2×.
Both arms used `VOX_LIBJS_NATIVE_CACHE=0` and
`VOX_LIBJS_FRONTEND_CACHE=on`. The control set
`VOX_DISABLE_EMPTY_BACKDROP_BLUR=1`. An earlier default-cache cohort
preserved page content and pixels but returned guard exit 125 when
compiler descendants were still active at teardown. Its control peaks
were 2,216,792,912 and 2,266,960,696 B. Its candidate peaks were
2,118,538,016 and 2,126,648,120 B. A separate mapping probe failed to
initialize the bundled Intl data with the interposer present.

The observer sampled simultaneous process-tree physical footprint at
roughly 50 ms intervals. Peak covers launch through second 18, and settled
is the median from seconds 15–18 before the 20-second capture. This can
miss brief peaks and excludes system services outside the tree. The
separate safety guard measures RSS.

| Trial | Backdrop blur path | Observed peak (B) | Settled (B) |
|---:|---|---:|---:|
| 1 | Disabled | 2,133,954,616 | 1,727,941,944 |
| 2 | Default | 1,971,310,480 | 1,693,306,072 |
| 3 | Default | 1,981,140,880 | 1,704,348,864 |
| 4 | Disabled | 2,134,183,920 | 1,713,655,048 |

The median observed peak fell **7.4%**, from 2,134,069,268 to
1,976,225,680 B. Median settled footprint fell from 1,720,798,496 to
1,698,827,468 B. All browser exits, audits, pixel checks and PID adoptions
passed. The controller and 12 GiB guard exited zero, with 1,926,610,944 B
peak guard RSS. The 500 MB settled target remains open.

### Formal parameter parser memory

`304bdcc55` checks short lists in their existing parameter array and
reuses a bounded lookup table for longer signatures. A standalone
preallocated C build parsed all 86 archived JavaScript responses
(5,167,791 bytes) in fresh processes, in control/default/default/control
order. The control allocated a fresh duplicate-check map each time.
The caller's parse arena used 347,350,403 B in both controls and
326,462,358 B in both candidates, saving **20,888,045 B** (6.0%).
Process peaks were 356,221,624 / 334,496,416 / 335,970,976 /
357,745,336 B in launch order. All parses and the 3 GiB guard exited
zero. One-minute host load ranged from 31.48 to 38.91 on 18 CPUs.

All 100 upstream LibJS AST fixtures matched exactly. The duplicate checks
passed with the default allocator and under preallocation with `-gc none`.
The standalone results cover the parser and its supplied source corpus.

The published single-unit C `-prod` build `20261127-180102-f9213e2c`,
executable SHA-256
`c272d824480e91cec102eb497803194c1b37b35e8064470940cfa4a01cd465ae`,
ran another same-executable replay. The control used
`VOX_LIBJS_FRESH_FORMAL_PARAMETER_MAPS=1`. Both arms kept the graphics
optimization enabled and used the same LibJS cache settings and capture
protocol as the first interpreter cohort.

| Trial | Parameter checks | Observed peak (B) | Settled (B) |
|---:|---|---:|---:|
| 1 | Fresh maps | 1,976,848,368 | 1,717,030,152 |
| 2 | Default | 1,956,040,592 | 1,687,407,832 |
| 3 | Default | 1,961,480,104 | 1,683,344,576 |
| 4 | Fresh maps | 1,992,085,416 | 1,714,359,512 |

Settled median fell 30,318,628 B (1.8%) to 1,685,376,204 B.
Median observed peak fell 25,706,544 B (1.3%) to 1,958,760,348 B.
All four browser exits, script and document audits, pixel checks and
PID adoptions passed. The controller and guard exited zero. Peak guard
RSS was 1,918,304,256 B. A separate 64-second diagnostic found six
transparent backdrop blur substitutions, exact capture pixels and a
57–60 s settled footprint of 1,690,504,360 B.

Two fresh 64-second visits on the same executable with both optimizations
enabled and diagnostics off measured 1,699,597,480 and 1,690,946,776 B
settled over seconds 57–60. Their observed peaks through second 60 were
1,960,382,328 and 1,958,334,400 B. Both captured exact pixels and fulfilled
all 81 modules in the LibJS interpreter. The browsers, controller and
guard exited zero with both PIDs adopted. Peak guard RSS was
1,899,184,128 B. One-minute host load ranged from 6.77 to 8.73 on 18 CPUs.

### Live LibJS hydration

The `reportError` binding allowed the next live visit to fulfill its modules,
show 34 repository rows and 52 commit links, and fill the latest-commit and
README areas. LibJS reported a missing `CSSStyleSheet` constructor and the
site's error listener raised a separate `indexOf` exception. The browser
exited zero and the script audit failed. The incomplete audit excludes this
visit from the accepted memory comparisons. Its observed one-minute
footprint was 1,893,944,752 B settled with a 2,162,495,520 B peak.

The standalone LibJS DOM test builds hit the 12 GiB job limit on three
attempts. A separate check-only run hit V's 10 GiB compiler limit.
The managed browser build passed its guarded startup smoke.

`ccd13bac4` exposes `reportError` and `ErrorEvent` and dispatches the
reported value to the native Window. An initial browser fixture exposed
the legacy Document target. The corrected dispatch passed the same
fixture with a fresh LibJS process using a private link of the sealed
browser C inputs with the corrected call. The executable SHA-256 was
`0e952085a4270bfe7f0fc85987a903599b4c4bbe177bab3b19dabd6bfe19f010`.
The fixture checked Window identity and receiver, cancellation, constructor
defaults, subclassing, error metadata and uncanceled error reporting.
The browser, controller and 3 GiB guard exited zero. A separate live
diagnostic on that executable fulfilled all 73 modules, rendered 34 rows
and 52 commit links, and recorded the same CSSStyleSheet and error-listener
failures. Its browser exited zero and the controller and guard exited 1
because of the script audit.

The installed single-unit C `-prod` build `20261127-182222-e1e98b7e`
then passed the same `reportError` fixture in a fresh LibJS process.
It sealed `ccd13bac4` and published SHA-256
`ba62480b12cfce36af4de4f53153dd19308edc4778146e49ea1ab18dab9ae408`.
Browser, controller and 3 GiB guard exits were zero, and the guard
adopted the browser PID.

### Worker scope analysis

Two alternating pairs on `c272d824…` disabled opportunistic document
script pre-parsing with `VOX_LIBJS_SCRIPT_PREPARSE=0`. The 20-second
replay protocol and pixel and content checks were unchanged. The
default path queued 86 background parses. Disabling document
pre-parsing reduced that count to 80 and saved 20,086,808 B of settled
physical footprint at the median. Settled samples in launch order were
1,703,693,552 / 1,684,851,904 / 1,684,671,704 / 1,706,003,672 B.
Observed peak samples were 1,962,381,224 / 1,959,448,488 /
1,959,366,544 / 1,972,604,816 B. Browser, controller and guard exits
were zero, with every browser PID adopted.

Another two alternating pairs on `ba62480b…` used
`VOX_LIBJS_BACKGROUND_PARSE=0` to move every parse onto the main thread.
The worker path queued 86 parses on both default launches. The
main-thread path queued zero. Both fulfilled all 81 modules with the
exact document PNG. Browser, controller and guard exits were zero,
with every browser PID adopted. One-minute host load ranged from 5.92
to 11.11 on 18 CPUs. Earlier worker and mapping diagnostics rejected
the pinned executable after a bundle publication, before launching a
browser. The completed diagnostics pinned the new executable.

| Trial | LibJS parser | Observed peak (B) | Settled (B) |
|---:|---|---:|---:|
| 1 | Workers | 1,954,385,928 | 1,696,959,752 |
| 2 | Main thread | 1,797,476,144 | 1,536,445,512 |
| 3 | Main thread | 1,793,478,400 | 1,535,790,176 |
| 4 | Workers | 1,960,742,824 | 1,699,826,928 |

Main-thread parsing reduced the settled median by 162,275,496 B.
On the same production executable a separate `vmmap -summary` run
recorded 1.6 GiB of dirty untagged mappings at about 15 seconds. Its
exact-pixel capture, module audit and PID adoption passed. The mapping
tool, browser, controller and guard exited zero.

`d7b36eab7` keeps the existing parallel parser and allocates
scope records and lookup maps in a suspendable thread-local scratch
scope. The worker retires that scope after publishing the AST and
copying any retained diagnostics. A guarded preallocated C probe used
one fresh worker per run to parse the same 86 archived scripts above.
In control/default/default/control order the worker's base arena grew
by 483,927,463 / 321,292,621 / 321,292,621 / 483,927,463 B. This saves
162,634,842 B of retained parser allocation (33.6%). The control used
`VOX_LIBJS_RETAIN_WORKER_SCOPE_ANALYSIS=1`. All parses and the 3 GiB
guard exited zero, with 488,472,576 B peak guard RSS.

The worker matched all 100 upstream LibJS AST fixtures with the
retired scope mappings protected. The canonical driver matched
the same corpus. Focused checks passed with the default allocator,
with `-gc none` and under preallocation. They verify closure and
local bindings, retained error diagnostics, and suspension across a
growing parent scope.

The managed single-unit C `-prod` build `20261127-183614-4d63b503`
sealed `d7b36eab7`, passed startup smoke and published executable
SHA-256 `d1a0958b02501b0c60c6b9afcc85fc5d650f88689b5948bac31c68b27141bd9d`.
Two alternating pairs on that executable used the same 20-second
replay protocol. Controls retained worker scope data with
`VOX_LIBJS_RETAIN_WORKER_SCOPE_ANALYSIS=1`. Each of the four runs
queued 86 background parses, had 14 frontend hits and 83 misses,
fulfilled 81 modules, and matched the existing PNG exactly.

| Trial | Worker scope data | Observed peak (B) | Settled (B) |
|---:|---|---:|---:|
| 1 | Retained | 1,966,854,056 | 1,704,578,240 |
| 2 | Released | 1,799,212,800 | 1,532,611,680 |
| 3 | Released | 1,813,106,504 | 1,538,804,832 |
| 4 | Retained | 1,964,003,264 | 1,704,250,584 |

The settled median fell **168,706,156 B (9.9%)**, from 1,704,414,412
to 1,535,708,256 B. Median observed peak fell 159,269,008 B (8.1%),
from 1,965,428,660 to 1,806,159,652 B. Host one-minute load ranged
from 7.41 to 8.03 on 18 CPUs. The four browser processes, controller
and 12 GiB guard exited zero, with all four PIDs adopted and
1,899,249,664 B peak guard RSS.

A separate protected-scope replay on the same executable passed exact
pixels and all 81 modules, with 86 background parses. The browser,
controller and guard exited zero with PID adoption. This also exercises
the published parse results during module linking and execution.

A fresh uninstrumented 64-second replay on the installed build settled
at 1,542,376,568 B over seconds 57–60 and peaked at 1,803,734,784 B
through second 60. It matched the reference PNG and fulfilled all 81
modules. The browser, controller and 12 GiB guard exited zero with PID
adoption and 1,730,379,776 B peak guard RSS. The settled footprint is
1,042,376,568 B above the 500 MB target.

A fresh live diagnostic on this build fulfilled 73 LibJS modules and
rendered 34 rows, 52 commit links, the latest-commit section and the
README. It observed 1,754,008,888 B settled over 15–18 s and
2,023,247,856 B peak through second 18. LibJS recorded the missing
`CSSStyleSheet` constructor and the site's `indexOf` exception.
The browser exited zero and the guard adopted its PID. The controller
and guard exited 1 because the script audit failed. This visit supplies
live diagnostic evidence only.

A separate allocation diagnostic linked the sealed `ba62480b…` C
inputs at `-O0` with the base-arena sampler and in-place realloc growth
hooks. Its executable SHA-256 was
`ef7524ab19fc5a1380d67c9da4d0446910f15c2121480ee0753dc180a433f4a4`.
It attributed 1,287.1 MiB of cumulative base-arena allocation through
exit in 32 KiB samples. LibJS object creation accounted for 152.25 MiB,
including 50.50 MiB with the ECMAScript function factory on the stack.
Execution context creation accounted for 63.00 MiB, function environments
53.50 MiB, and instruction-array growth 54.66 MiB. The frozen audit,
exact pixels, PID adoption, browser exit and guard exit passed.

Two alternating frozen pairs on the installed `ba62480b…` executable
also checked `VOX_LIBJS_POOLED_FRAMES_ONLY=1`. The shared-pool-only
path settled at 1,706,609,856 and 1,704,824,048 B. The ordinary parked
frame path settled at 1,702,087,872 and 1,694,403,800 B. All four
visits fulfilled 81 modules and matched the reference PNG, and the
browser, controller and guard exits were zero with PID adoption.

### Private call environment reuse

`d19b27776` reuses small binding vectors attached to private synchronous
call frames. Recycling clears the previous binding values and metadata,
and the frame pool counts the vector capacity against its byte limit.
Closures, mapped arguments and public environment access preserve the
original environment. Bytecode that consumes a reference within one
operation borrows it until that operation returns.

In a guarded preallocated C probe, a function with a default parameter
and local bindings returned the same sum over 8,192 calls. Two controls
allocated 8,192 function environments each and used 8,692,440 B of
additional arena storage. The two candidates each allocated one
environment, reused it 8,191 times, and used 5,153,928 B. The controller
and 3 GiB guard exited zero. The same executable used
`VOX_LIBJS_RETAIN_BOUND_CALL_ENVIRONMENTS=1` for the control.

The latest installed preallocation baseline at the time of the probe
was single-unit C `-prod` build `20261127-184446-d4193800`, executable
SHA-256 `7c118122894b92830dd6e0bb891e9269b159541146cb5cdd6fc5df151e9f8fc5`.
Two fresh 20-second frozen replays settled at 1,541,753,976 and
1,533,185,144 B, with observed peaks of 1,804,816,200 and 1,795,870,512 B.
Both ran 81 modules in the LibJS interpreter with native compilation
disabled and matched the pinned PNG. PID adoptions and all exit checks
passed.

Managed build `20261127-185730-da0b8a03` sealed `d19b27776`, passed
startup smoke and published single-unit C `-prod` executable SHA-256
`df5da182c89ad0d362e12c42dd2aec3a8792cb5ed6a5c1190c60b934703e40f8`.
The same-executable replay used two alternating control/candidate
pairs under the 20-second protocol. Every run evaluated 81 modules
in LibJS, queued 86 background parses, and matched the existing PNG.
The one-minute host load ranged from 6.33 to 6.82 on 18 CPUs.

| Trial | Call environments | Observed peak (B) | Settled (B) |
|---:|---|---:|---:|
| 1 | Control | 1,802,587,976 | 1,541,016,720 |
| 2 | Reuse | 1,779,437,360 | 1,516,358,752 |
| 3 | Reuse | 1,785,564,904 | 1,516,489,848 |
| 4 | Control | 1,798,410,032 | 1,534,954,616 |

The settled median fell **21,561,368 B (1.4%)** from 1,537,985,668
to 1,516,424,300 B. Observed peak median fell 17,997,872 B (1.0%)
from 1,800,499,004 to 1,782,501,132 B. All browser, controller and
12 GiB guard exits were zero. PID adoption passed for every launch,
and peak guard RSS was 1,736,966,144 B.

A fresh 64-second replay settled at **1,514,343,520 B** over
seconds 57–60, with a peak of 1,781,174,064 B through second 60.
It fulfilled all 81 modules and reproduced the exact PNG. The guard
adopted the browser PID and recorded 1,715,027,968 B peak RSS. The
browser, controller and guard exited zero. The installed configuration
still exceeds the 500 MB target.

Focused context, argument, binding and generator checks passed under
preallocation. Separate default-allocator checks passed for the call
pool, arguments, VM and native dispatch. The additional script evaluation
test first reached the 3 GiB limit during compilation. Building it under
the normal compiler guard exposed an older assertion that expected
sloppy-mode `with` to fail. `cf77e4fb4` checks sloppy-mode assignment
and strict-mode rejection before any declarations take effect. The
corrected binary passed under the 3 GiB runtime guard.

### LibJS with Boehm collection

A private macOS build used the existing `LADYBIRD_V_GC=boehm` mode
with single-unit C and literal V `-prod`. Its source-input snapshot
matched the managed `d19b27776` build. The build used bundled libgc
with 16 KiB blocks on this Apple Silicon host. The first private
attempt stopped during C input sealing because the wrapper lacked
the input snapshot. A fresh build supplied the managed snapshot,
passed its build guard, and passed startup smoke. Executable SHA-256
was `c98938e0d45ce98926dc6b4f6f2bc34e999e40c9b71975ade221e0521f67437b`.

Each launch used the unchanged LibJS replay, fresh profile and cache,
and PNG capture at 64 seconds. Settled measurements cover seconds
57–60. Controls used the collector's Vox startup policy. The tuned
launches supplied `GC_FREE_SPACE_DIVISOR=64 GC_UNMAP_THRESHOLD=1`.

| Trial | Collector settings | Observed peak (B) | Settled (B) |
|---:|---|---:|---:|
| 1 | Default | 1,424,067,224 | 1,065,043,960 |
| 2 | Tuned | 1,164,905,040 | 921,552,672 |
| 3 | Tuned | 1,159,055,904 | 921,929,504 |
| 4 | Default | 1,453,722,384 | 1,088,342,008 |

Median settled footprint fell 14.4% from 1,076,692,984 to
**921,741,088 B**. Observed peak median fell from 1,438,894,804 to
1,161,980,472 B. All four launches ran 81 LibJS modules, queued 86
worker parses, and matched the exact PNG. Frontend cache hits were
14 / 28 / 26 / 14, with 83 misses every time. Host one-minute load
ranged from 6.14 to 7.26 on 18 CPUs. Browser, controller and guard
exits were zero with all PIDs adopted and 1,413,218,304 B peak guard
RSS. The tuned collector result is from the private build.

Two later 64-second visits with `GC_FREE_SPACE_DIVISOR=128` and
`GC_UNMAP_THRESHOLD=1` settled at 893,552,464 and 915,064,608 B,
with observed peaks of 1,127,877,224 and 1,147,292,168 B.
Both evaluated 81 LibJS modules and matched the reference PNG.
Browser, controller and guard exits were zero and both PID
adoptions passed. The 904,308,536 B median is 404,308,536 B
above the settled target.

In a separate live diagnostic, enabling `GC_PRINT_STATS` without a
log destination broke the adblock worker handshake before the LibJS
runtime initialized. The browser exited zero and the audit and
guard exited 1. A fresh launch with collector logging disabled
fulfilled 73 LibJS modules. It rendered 34 rows, 52 commit links,
the latest-commit section and the README. Its observed footprint was
1,089,882,152 B settled over 15–18 seconds and 1,418,939,128 B peak.
The missing `CSSStyleSheet` constructor and the site's `indexOf`
exception remained in the audit. The browser exited zero and the
guard adopted its PID. The controller and guard exited 1 on the
script audit.

A separate 20-second frozen diagnostic redirected collector statistics
with `GC_LOG_FILE` and used `GC_FREE_SPACE_DIVISOR=128` and
`GC_UNMAP_THRESHOLD=1`. It ran all 81 modules and reproduced the
exact PNG. The last large-heap collection reported 854,672 KiB
of heap and 784,571 KiB in use (803,400,704 B). The browser,
controller and guard exited zero with PID adoption. Collector
logging adds diagnostic overhead, and this allocation snapshot
covers the earlier 20-second visit.

### Compact bytecode operand storage

`06dcf5abc` stores additional operands as a pointer and a length.
The compiler retains the existing operand buffer, and the interpreter,
validator and native cache borrow a view of it. On this Apple Silicon
build, an instruction needs **48 B**, down from **80 B**. The operand
record itself shrank from 48 B to 16 B. The focused tests cover the
layout, buffer lifetime across a collection, and interpreter behavior.
Fifteen focused test runs passed across preallocation, default GC and
`-gc none`, including native code cache reuse and lookup indexing.
All 100 upstream AST fixtures matched exactly. The installed compiler lacked
`-old-compiler`, and the available compatibility binary rejected the
required compiler memory limit, so it was excluded from these checks.

Before the change reached the managed bundle, four fresh 20-second
frozen LibJS replays established the installed baseline. They used the
same viewport, private profiles and caches, and interpreter settings as
the earlier trials. The two single-unit C `-prod` builds shared source
input SHA-256 `a28b235d3eb505b4d661897ae7def82572c89cf34007361a6f1adcdb55bdff5d`.

| Managed build | Observed peak (B) | Settled (B) |
|---|---:|---:|
| `20261127-190808-81e2260f` | 1,775,701,856 | 1,513,507,984 |
| `20261127-190808-81e2260f` | 1,770,049,328 | 1,506,937,952 |
| `20261127-191656-c2771cf2` | 1,778,847,464 | 1,507,314,736 |
| `20261127-191656-c2771cf2` | 1,769,574,240 | 1,507,462,264 |

Their executable SHA-256 values were
`841e76e9a61da54866baa8b02333cd42b28ec891c38c1e11c5bc53ae75f71f52`
and `0540524f10cba2df062b0d85df12ad6956ead45728f710699731a22415344fc6`,
respectively. Each completed 81 LibJS modules, passed the document audit,
and matched the reference PNG. Browser, controller and guard exits were
zero, with every browser PID adopted.

Managed build `20261127-192649-759b6f71` sealed the compact operand
representation from the canonical checkout before the feature commit.
Its source-input SHA-256 was
`15248f797bb0ea143a28c1f9757639dcf85f99062f9ba56fdd60da8c08bc455c`,
and the executable SHA-256 was
`1a3e3e916d7ced84912298eec1f0ffad9571401019640df29c0cf5796f2ae4c2`.
The generated C confirms that the instruction record contains the
pointer and length. The single-unit C `-prod` bundle passed startup smoke.

| Trial | Observed peak (B) | Settled (B) |
|---|---:|---:|
| 20-second archive 1 | 1,756,958,464 | 1,493,208,136 |
| 20-second archive 2 | 1,762,316,104 | 1,493,404,768 |

The 20-second settled median was **1,493,306,452 B**, down
**14,082,048 B (0.9%)** from the latest 20-second control median
of 1,507,388,500 B. The control and candidate builds were separate
source snapshots, so this comparison measures the bundle change.
The measurement windows were seconds 15–18 for settled footprint
and launch through second 18 for peak. One-minute host loads ranged
from 5.13 to 5.69 on 18 CPUs across the latest controls and candidates.
Both candidate visits fulfilled the 81 modules and matched the exact
PNG. Browser, controller and guard exits were zero. The guard adopted
both browser PIDs and measured 1,686,880,256 B peak RSS.

A separate 64-second archive run on the same bundle fulfilled 81
modules and matched the PNG. It settled at **1,500,122,160 B** over
seconds 57–60 and peaked at 1,765,527,272 B through second 60.
Browser, controller and guard exits were zero. The guard adopted
the PID and measured 1,691,779,072 B peak RSS.

A separate live visit fulfilled 73 modules and rendered 34 rows,
52 commit links, the latest-commit section and the README. The
missing `CSSStyleSheet` constructor and the site's `indexOf` exception
still failed the script audit. The observed footprint settled at
1,677,937,952 B over seconds 15–18, with a 1,941,606,360 B peak.
The browser exited zero, PID adoption passed, and the controller
and guard exited 1 with 1,875,820,544 B peak guard RSS. One-minute
host loads were 11.07 for the long archive run and 13.33 for the live
run. The live sample is diagnostic.

A managed build from `06dcf5abc` and the first private Boehm build
both rejected a concurrent `native_capture_darwin.m` change during
source sealing. Both build guards exited 1 and the verified managed
bundle above remained available.

The managed retry `20261127-193523-cf4985cb` sealed `06dcf5abc` and
passed startup smoke. Its source-input SHA-256 was
`a9c9cc19c2a6a41d52d16f6b9d327a6e0eba4e7ffd7cafdb45316eebb872375b`,
and its single-unit C `-prod` executable SHA-256 was
`441ceeffb67db4bf1033e7f9ce898a50f227e1658613c9541eb2dae9bcdb7377`.
This snapshot also includes the native frame-surface work committed
in `1325f58ef`. Two fresh 64-second replays settled at 1,518,996,600
and 1,496,075,384 B, with observed peaks of 1,787,613,000 and
1,756,417,816 B. They fulfilled all 81 modules and matched the exact
PNG. Browser, controller and guard exits were zero, both browser PIDs
were adopted, and peak guard RSS was 1,709,277,184 B. One-minute host
loads were 7.43 and 8.52. The settled median was **1,507,535,992 B**.

A 64-second live visit on the managed retry again fulfilled 73 modules
and rendered 34 rows, 52 commit links, the latest-commit section and
README. It measured 1,687,620,872 B settled and 1,945,882,608 B peak.
The same script errors failed the audit. The browser exited zero, its
PID was adopted, and the controller and guard exited 1 with
1,882,472,448 B peak guard RSS. Host one-minute load was 8.92.

The broad default-GC suite queued 484 tests. Three compiles ran out of
space in `/private/tmp` before the run was stopped, with guard exit 137.
The focused tests and browser checks above have independent guards.

One diagnostic pair on the installed compact-bytecode executable moved
parsing onto the main thread with `VOX_LIBJS_BACKGROUND_PARSE=0`.
It queued zero background parses and settled at 1,487,080,448 B,
with a 1,743,818,472 B peak. The worker run queued 86 parses and
settled at 1,505,266,736 B, with a 1,768,836,792 B peak. Both fulfilled
81 modules, matched the PNG, and passed PID adoption and all exit
checks. One-minute host loads were 13.69 and 16.78. This single pair
provides a diagnostic of the current parser paths.

The private Boehm comparison used the same `a9c9cc19…` source inputs
as the managed retry, with `LADYBIRD_V_GC=boehm`, single-unit C and
literal V `-prod`. A second attempt used a repository digest from an
older helper and stopped at the C sealing check. The successful build
used the managed retry's source receipt and passed the build and
startup guards. Its executable SHA-256 was
`12afba8dfa4c1775c0ec42dc6503bce1d5eff2ad4a075bb902490fb02629d040`.

With `GC_FREE_SPACE_DIVISOR=128 GC_UNMAP_THRESHOLD=1`, the two frozen
64-second visits settled at **899,467,112 and 898,615,120 B**, with
observed peaks of 1,135,004,216 and 1,128,499,744 B. The interpreter
fulfilled all 81 LibJS modules both times and both runs matched the PNG.
One-minute host loads were 7.10 and 5.24 on 18 CPUs. The browser,
controller and guard exited zero for both visits. The guard adopted
both browser PIDs and measured 1,093,779,456 B peak RSS. The settled
median of **899,041,116 B** exceeds the 500 MB target by 399,041,116 B.

A separate 20-second replay redirected `GC_PRINT_STATS` to
`GC_LOG_FILE`. The final full collection reported 845,472 KiB of heap
and 781,900 KiB in use (800,665,600 B). This instrumented run fulfilled
all 81 modules, matched the PNG and passed the browser, controller and
guard exit checks with PID adoption. Its 862,128,624 B settled and
1,054,411,248 B peak footprint are diagnostic. Peak guard RSS was
1,087,750,144 B.

The 64-second live Boehm visit fulfilled 73 LibJS modules and rendered
34 rows, 52 commit links, the latest-commit section and the README.
It settled at 892,815,160 B and peaked at 1,125,878,280 B. The browser
exited zero and its PID was adopted. The `CSSStyleSheet` and `indexOf`
errors again failed the script audit, so the controller and guard
exited 1. Peak guard RSS was 1,087,602,688 B, and one-minute host load
was 4.22.

### Store callable metadata with function objects

`60e16db00` moves the call and construct hooks, home object, and
function source and name metadata out of ordinary objects. A common
function gets its metadata in the same allocation. Ordinary objects
share the empty slots until a host installs a call hook.

In a guarded preallocation probe, `sizeof(Object)` fell from
**464 B to 368 B (20.7%)**. Holding 65,536 ordinary objects used
24,117,249 B of arena storage, down 6,291,456 B from 30,408,705 B.
A second workload created and held 8,192 ECMAScript functions and
their prototypes. It returned the same value and used 12,472,775 B
of arena storage, down from 13,128,231 B. The 3 GiB guards and both
probe programs exited zero, with peak RSS of 829,325,312 and
829,571,072 B.

The focused tests cover object defaults, metadata ownership across
a full collection and temporary arena reuse, constructors, native
function names, proxies, class private members and static blocks.
Checks ran with default GC, preallocation and `-gc none`. All 100
upstream AST fixtures matched exactly. Some earlier focused compiler
jobs hit the 3 GiB guard through recursive comparisons of test
fixtures. The corrected tests use identity for objects, realms, and
execution contexts. The class suite now checks the implemented
static-block behavior.

The Collator and NumberFormat suites passed. The DateTimeFormat suite
passed its bound-function checks and failed the combined default-date
assertion. The installed control independently rendered the same
`en-GB` default UTC format, `1 1 1970`, that differs from the test's
`01/01/1970`. The standalone History compiler reached the 12 GiB job
limit, and the standalone stream file needs test fixtures defined in
other files. A separate browser fixture covers both host paths.

The installed `441ceeff…` single-unit C `-prod` executable supplied
two fresh 20-second baselines using the same pinned archived resources
and viewport. Their settled footprints were 1,511,443,528 and
1,506,528,328 B, with observed peaks of 1,773,342,488 and
1,763,921,688 B. Both evaluated all 81 LibJS modules and matched the
archived PNG. Browser, controller and guard exits were zero, both PIDs
were adopted, and peak guard RSS was 1,698,742,272 B. Host one-minute
loads were 5.71 and 5.91 on 18 CPUs.

Managed build `20261127-195752-6404c90f` sealed the compact object
layout from the checkout and passed startup smoke. The commit's newer
request superseded it before publication. Both build requests recorded
source-input SHA-256
`4a75f75b1d14cbc7b0823f7758c1b247e0d6c620d23a777ac74af0e05f512dbe`.

Build `20261127-200423-e2eecd44` published the single-unit C `-prod`
executable with SHA-256
`eccda4af92b68490c3e1277a9e0f5bda5ebbe9e106c7c7956b531735ba31b71e`.
It passed startup smoke. The loopback fixture passed History cloning
and callable rejection, stream promise adoption, and the control's
Intl date outputs with LibJS active. Its browser, controller and
3 GiB guard exited zero with PID adoption.

Two fresh 20-second archive visits on that build settled at
1,474,808,904 and 1,475,251,224 B. Observed peaks through second 18
were 1,736,789,808 and 1,744,801,536 B. The settled median fell
**33,955,864 B (2.25%)** from 1,508,985,928 B to **1,475,030,064 B**.
The independent build snapshots measure the bundle change. Both
visits fulfilled 81 LibJS modules and matched the exact PNG. Their
browser, controller and guard exits were zero, with PID adoption
and 1,670,774,784 B peak guard RSS. Host one-minute loads were
6.13 and 6.06 on 18 CPUs.

The 64-second archive replay settled at **1,473,350,752 B** and peaked
at 1,733,332,784 B. It fulfilled 81 modules, matched the exact PNG,
and passed browser, controller and guard exits with PID adoption.
Peak guard RSS was 1,659,256,832 B and the one-minute host load was
5.57.

The 64-second live visit measured 1,718,619,472 B settled and
1,985,466,304 B peak. It fulfilled 73 LibJS modules and rendered 34
rows, 52 commit links, the latest-commit section and the README. The
same `CSSStyleSheet` and `indexOf` errors failed the script audit.
The browser exited zero with PID adoption. The controller and guard
exited 1, with 1,927,397,376 B peak guard RSS. One-minute host load
was 4.78. A second fresh live visit settled at 1,663,110,360 B and
peaked at 1,926,844,328 B, with the same content, module count and
script failures. Its browser exited zero and the controller and
guard exited 1 with PID adoption and 1,842,151,424 B peak RSS.
Its one-minute host load was 6.24. The earlier 1,687,620,872 B live
observation lies between these samples.

The first private Boehm build stopped during source sealing after
concurrent layout changes. Its build guard exited 1 at 7,955,447,808 B
peak RSS. The retry took a new fingerprint from the V build tool's
production source inventory.

The second private build passed startup smoke. It used single-unit C
and literal V `-prod`, with executable SHA-256
`7780293dcaa275a2eec498bddc14ca6b6b0277b1b4080a9d5519eb363f15e9ec`.
The source-input SHA-256
`54427e9a584ade0d4daad152addd20ed1458d8194edda4d990bbe0f91545b2be`
also includes the viewport arena work committed in `6bffe610e`.
The guarded build peaked at 7,895,826,432 B RSS and exited zero.

Two frozen 64-second visits with `GC_FREE_SPACE_DIVISOR=128` and
`GC_UNMAP_THRESHOLD=1` settled at 866,928,416 and 889,112,328 B, with
observed peaks of 1,103,825,464 and 1,120,176,624 B. Both ran all 81
LibJS modules and matched the PNG. Browser, controller and guard
exits were zero, both PIDs were adopted, and peak guard RSS was
1,080,049,664 B. One-minute loads were 6.54 and 9.84 on 18 CPUs.
The **878,020,372 B** median was 21,020,744 B below the previous
private Boehm build. The different source snapshots include the
viewport work. The private result remains above 500 MB.

The private live visit settled at 883,607,352 B and peaked at
1,111,378,464 B. It rendered the repository and README with 73 LibJS
modules fulfilled. The same script errors failed the audit. Browser
exit and PID adoption passed. The controller and guard exited 1,
with 1,073,037,312 B peak guard RSS and a 7.08 one-minute host load.

A separate 20-second replay with collector logging reported 830,336
KiB of heap and 765,056 KiB in use (783,417,344 B) after its final
full collection. It ran all 81 modules, matched the PNG, and passed
browser, controller and guard exits with PID adoption. The instrumented
visit's settled and peak footprints were 854,641,088 and 1,058,048,448 B.
Peak guard RSS was 1,076,903,936 B.

### Compact UTF-16 strings

`a68f9123e` stores a typed pointer and length for the UTF-16 units, plus
optional metadata for unchecked byte and IPC constructors. LibJS builds
strings in temporary arrays and publishes their final spans. Public callers
still receive copies of the units. The native code cache identity includes
the new field offsets and integer width.

A preallocation probe held the syntax trees for all 86 archived scripts
with a parser depth limit of 256. The archive manifest and all JS response
bodies matched their recorded SHA-256 values. Both runs had zero parse
diagnostics. `sizeof(Utf16String)` and `sizeof(PrimitiveString)` fell from
56 to 24 B. The parser's retained arena allocation fell from 321,298,841 B
to 308,493,731 B, a saving of 12,805,110 B. Holding 65,536 independently
backed property names used 7,340,025 B, down from 9,437,169 B. The probe,
compiler and 3 GiB guard exited zero in both runs.

Focused runtime checks covered overlapping UTF-16 views, full-collection
ownership, public copies, unchecked ASCII, surrogate handling, string
iteration, property hints and native string operations and cache reuse.
They passed in default GC, preallocation and `-gc none` runs. Earlier
combined jobs hit the 3 GiB guard during compiler expansion of deep test
comparisons. The focused RegExp and string iterator checks passed after
comparing the execution-context addresses. Of 88 test files checked for
types, two had existing compile errors in the DataView and native compile
workspace tests. All 100 upstream AST fixtures matched exactly.

Production build `20261127-203601-5be9995a` passed startup smoke and
published single-unit C with literal V `-prod`. The control was installed
build `20261127-201311-37dea1ce`, with executable SHA-256
`1e54a4c1a33c6f91d411cec0e78579a1911fd4ea311ef6552bc1e6fcfb7d07c1`.
The candidate executable SHA-256 was
`2ea4c48ae34c16eb7f65894f4f6dbdf15db4fcfbdf3e4d9ee530417922998bd0`.
The candidate's source snapshot
`afb9d92cee3b7ae7f73e0b10cfb6ae2c26321ee35fe9e736db3bda76d81ee2a8`
also included in-progress UTF-16 source sharing and native drop-shadow
publication work. The complete-build measurement includes those changes.
Earlier builds rejected changed repository inputs during source sealing.

Each archived launch used a fresh profile and cache, a 1024×768 document
viewport at 2×, and LibJS with the frontend cache on and native
compilation off. OS caches were retained. Settled memory is the median
process-tree physical footprint sampled over seconds 15–18 or 57–60.
The observed peak covers launch through the end of that window.

| Build and settle window | Settled footprint (B) | Observed peak (B) |
| --- | ---: | ---: |
| Control, 15–18 s | 1,467,436,056 | 1,734,348,544 |
| Control, 15–18 s | 1,474,808,880 | 1,736,068,864 |
| Candidate, 15–18 s | 1,398,623,256 | 1,659,916,032 |
| Candidate, 15–18 s | 1,406,176,256 | 1,668,091,624 |
| Control, 57–60 s | 1,461,505,072 | 1,729,728,280 |
| Candidate, 57–60 s | 1,414,728,776 | 1,670,795,056 |

The short-run median fell by **68,722,712 B (4.7%)** from 1,471,122,468 B
to **1,402,399,756 B**. Every replay evaluated 81 LibJS modules, passed the
repository content audit, and matched the exact PNG. Browser, controller
and guard exits were zero with PID adoption. The 12 GiB guard measured
1,666,940,928 and 1,596,506,112 B peak RSS for the short control and
candidate cohorts. Its long-run peaks were 1,659,191,296 and 1,599,848,448 B.
One-minute host load ranged from 6.77 to 8.90 on 18 CPUs.

The fresh live control observed 1,662,618,840 B settled and
1,925,042,064 B peak. The candidate observed 1,582,386,368 B settled
and 1,839,648,632 B peak. Each evaluated 73 modules and rendered 34
rows, 52 commit links, the latest-commit section and the README.
Both reported the missing `CSSStyleSheet` constructor and the site's
`indexOf` exception. The browser exits and PID adoption passed. The
controller and guard exited 1 on the script audit. Peak guard RSS was
1,860,632,576 B for the control and 1,773,355,008 B for the candidate.
These live measurements are diagnostics.

The first private Boehm build rejected a concurrently edited native
source before compilation completed. Its retry sealed the same
`afb9d92c…` source snapshot as the managed candidate with
`LADYBIRD_V_GC=boehm`, single-unit C, and literal V `-prod`.
The guarded build exited zero at 7,961,952,256 B peak RSS and passed
startup smoke. Executable SHA-256 was
`586902113e1f7c696abb3185e6088b0124391abd3f0c0212f38215e3916bcebf`.

Two fresh archived visits with `GC_FREE_SPACE_DIVISOR=128` and
`GC_UNMAP_THRESHOLD=1` settled at 870,631,200 and 870,680,376 B
over seconds 57–60. Observed peaks were 1,107,659,272 and
1,105,316,360 B. Both fulfilled all 81 modules, matched the PNG and
passed browser, controller and guard exits with PID adoption. The
guard observed 1,067,302,912 B peak RSS. The one-minute host loads
were 6.47 and 5.85 on 18 CPUs. The **870,655,788 B** median is
7,364,584 B below the previous private Boehm median and 370,655,788 B
above the 500 MB target.

The private live visit observed 862,029,576 B settled and
1,091,652,080 B peak, with 73 modules, 34 rows, 52 commit links, the
latest-commit section and the README. Its browser exited zero and the
guard adopted its PID. Its script audit, controller and guard exited 1
with the same errors. Peak guard RSS was 1,049,755,648 B.

### Allocate function metadata for function scopes

`9c870104f` gives function scopes their own metadata record. Ordinary
block scopes carry only a pointer option. The retained variable entries
already store each name, so the frontend no longer allocates a duplicate
name vector. The last-declaration lookup lives in the parser workspace
and the published initializer vector keeps source order.

The 86-script probe measured 299,912,649 B of arena allocation, down
8,581,082 B from 308,493,731 B. Both probes parsed every script with zero
diagnostics and passed their 3 GiB guards. The focused arguments,
register binding, labelled function and Unicode checks passed. Three
preallocation tests and all 100 upstream AST fixtures passed with
the retired scope workspace protected. An initial AST driver build
could not write generated C to the checkout. The successful retry used
the mounted scratch volume for the test executable and compiler output.

Build `20261127-204302-30989c86` sealed input SHA-256
`38c6dfe48eacffaf343e961d481fdc6d92759573f3248ef7b7b304cbbb926162`
with the scope change and passed smoke. The managed worker ran out of
disk space while writing the staging receipt. The completed staged
single-unit C `-prod` executable, SHA-256
`6deadb2b7f1240a502146f53f32f15db60aacabe520abae8ff4cd1e4e0ffe974`,
was available for guarded replays. The first replay attempt could
not open its guard files on the checkout volume. The successful
runs used guard files on the mounted scratch volume.

| Staged build settle window | Settled footprint (B) | Observed peak (B) |
| --- | ---: | ---: |
| 15–18 s | 1,413,499,928 | 1,673,809,640 |
| 15–18 s | 1,402,342,448 | 1,663,733,504 |
| 57–60 s | 1,450,445,872 | 1,712,164,608 |

All three launches fulfilled 81 modules and matched the exact PNG
and repository audit. The browser, controller and guard exited zero
with PID adoption. Guard peaks were 1,600,356,352 B for the short cohort
and 1,638,858,752 B for the long run. One-minute host load ranged from
5.06 to 7.46. The staged build's short median was 1,407,921,188 B,
5,521,432 B higher than the previous candidate. The separate snapshots
include concurrent native source work. The measured scope saving
applies to the parser probe. The 500 MB browser target remains open.

### Compact AST ranges and retire parser lookup storage

`2cbfdc6b8` stores the exclusive end of a syntax range as a UTF-16
offset. The start keeps its line, column and offset for bytecode
and diagnostics. Authored source queries translate native coordinates
back to offsets without allocating normalized source lines.

`15a3acde7` grows temporary parser lists and identifier lookup tables
in the existing scope workspace. The AST retains its completed child
lists and UTF-16 identifier text. The workspace also owns the UTF-8
keys used during scope analysis.

A guarded preallocation probe verified the archived manifest and the
contents of all 87 distinct successful JavaScript response bodies.
It held every parsed source at depth limit 256 with zero diagnostics.

| Version | Retained arena allocation (B) | Saving from preceding version (B) |
| --- | ---: | ---: |
| Scope metadata control | 302,505,017 | |
| Compact range ends | 281,465,255 | 21,039,762 |
| Parser list and identifier workspace | 274,554,919 | 6,910,336 |

The combined experimental snapshot saved 27,950,098 B (9.2%) in the probe.
The range tests covered exclusive ends, CR, LF, CRLF, Unicode line
separators, surrogate pairs, class bodies and function source spans.
Focused runtime tests passed in default GC and `-gc none` modes.
The workspace ownership tests and all 100 upstream AST fixtures
passed under preallocation with released scope pages protected.
The lifetime and worker tests also passed with default GC.

The staged scope control, executable SHA-256
`6deadb2b7f1240a502146f53f32f15db60aacabe520abae8ff4cd1e4e0ffe974`,
was measured in three fresh processes with the earlier LibJS replay
protocol. The 15–18 s settled samples were 1,403,440,176 and
1,397,083,112 B, with observed peaks of 1,663,848,192 and
1,661,275,808 B. The 57–60 s visit settled at 1,405,275,184 B
and peaked at 1,663,913,728 B. All three matched the exact reference
PNG and fulfilled 81 modules with successful browser, controller and
guard exits and PID adoption. Guard peaks were 1,589,805,056 and
1,593,098,240 B for the short and long cohorts. One-minute host loads
ranged from 4.61 to 5.26 on 18 CPUs.

The range-only build used source-input SHA-256
`8756fad9f76886b20839bd969541edf05137f33aadf3b3dff52122597f340d8e`.
Substituting the four changed production files in the input digest
reproduced both the staged scope control and the range-only snapshot.
Managed build `20261127-210010-933c444e` passed startup smoke, then
a held reader lease and newer request superseded it before publication.
The retry `20261127-210551-cc5fb4cc` rejected changed source inputs.

The private single-unit C `-prod` Boehm build sealed the range-only
snapshot and passed startup smoke. The compiler guard exited zero
at 7,947,108,352 B peak RSS. Executable SHA-256 was
`b8c6e44e4dfa2386247f2e77ad8704fda6985a3316bb5bd9e299c6f3e750c709`.
With `GC_FREE_SPACE_DIVISOR=128` and `GC_UNMAP_THRESHOLD=1`, the
two archived 64-second visits settled at 846,694,152 and
829,605,640 B over seconds 57–60. Observed peaks were 1,081,559,560
and 1,069,517,296 B. Both matched the exact PNG, fulfilled 81 modules
and passed browser, controller and guard exits with PID adoption.
The guard observed 1,037,565,952 B peak RSS. One-minute host loads
were 5.26 and 6.39. The **838,149,896 B** median was 32,505,892 B
(3.7%) below the previous private median. That older build also
predates the separate function scope metadata change.

The live private build observed 841,500,448 B settled and
1,074,186,760 B peak. It fulfilled 73 modules and rendered 34 rows,
52 commit links, the latest-commit section and the README. The same
`CSSStyleSheet` and `indexOf` errors failed its script audit. Browser
exit and PID adoption passed. Controller and guard exited 1, with
1,039,007,744 B peak guard RSS and a 7.51 one-minute host load.

A separate 20-second replay enabled collector logging to a file.
The final full collection reported 787,424 KiB of heap and 727,694 KiB
in use (745,158,656 B). It fulfilled 81 modules, matched the archived
PNG and passed browser, controller and guard exits with PID adoption.
Its measured footprint is diagnostic because collector logging
changes the workload.

A separate small Boehm process holding the 87 parsed sources reported
213,754 KiB in use (218,884,096 B) after an explicit full collection.
It performed parsing with both changes present and did not create
a browser window or JavaScript VM. Both the program and its 3 GiB
guard exited zero.

The managed workspace build `20261127-210900-76b327e3` rejected
concurrent source changes during sealing. Its retry
`20261127-211212-7a7370aa` reached preprocessing and ran out of disk
space while writing sealed inputs to the checkout volume.

On the same private Boehm executable, a pilot with
`GC_FREE_SPACE_DIVISOR=512` and `GC_UNMAP_THRESHOLD=1` settled at
754,715,084 B and fulfilled all 81 modules with exact pixels.
Its guard watched the wrong registry path, so the guard recorded no
PID adoption. The following 64-second cohort used the corrected
registry, two successive controls at divisor 128, and divisor 512
on either side.

| Divisor | Settled footprint (B) | Observed peak (B) | One-minute load | Result |
| ---: | ---: | ---: | ---: | --- |
| 512 | 756,221,632 | 956,434,784 | 6.06 | Exact PNG and 81 modules |
| 128 | 845,039,392 | 1,078,708,720 | 6.84 | Exact PNG and 81 modules |
| 128 | 831,391,496 | 1,071,286,792 | 8.09 | Exact PNG and 81 modules |
| 512 | | | 10.42 | Capture deadline exceeded |

The three completed visits passed browser, controller and guard
exit checks. All four PIDs were adopted. Guard peak RSS in order
was 1,049,985,024, 1,040,793,600, 1,027,424,256 and 1,047,134,208 B.
The last browser was terminated with signal 9 and its controller
and guard exited 1. The 512 setting has a lower successful sample
and an incomplete cohort. The verified two-run comparison remains
the 838,149,896 B result at divisor 128.

The scratch-volume preallocation build used single-unit C with literal
V `-prod` and sealed source-input SHA-256
`9e8d4ddd1e6b3690129134649d14ff1d86b03c29c184dd52ffc158dc5d4fa2a8`.
This snapshot included both parser changes and concurrent stylesheet
work. Its executable SHA-256 was
`c596649901fb35207af1d13cd52396f42736ef2446c1a51de19806cd9e35f619`.
It passed the build guard at 8,165,031,936 B peak RSS and passed
startup smoke.

| Combined preallocation replay | Settled footprint (B) | Observed peak (B) | Peak guard RSS (B) |
| --- | ---: | ---: | ---: |
| First 20-second visit | 648,824,992 | 925,043,568 | 850,739,200 |
| Second 20-second visit | 586,598,512 | 873,319,208 | 850,739,200 |
| 64-second visit | 587,352,176 | 880,102,208 | 789,938,176 |
| Scope workspace disabled | 850,741,552 | 1,128,254,440 | 1,039,892,480 |
| Background parsing disabled | 543,852,560 | 818,694,880 | 736,362,496 |

Each incomplete visit observed 51 modules, with rejections after LibJS
bytecode generation reported unrecognized numeric tags from
`pb-25305857c53068ff.js`. All browser exits were zero and PID adoption
passed. Controllers and guards exited 1. The full content and pixel
checks failed. The short visits share an aggregate guard peak.
The cause remains open after the two diagnostic changes in the table.

`d8608f61b` withdrew the parser workspace experiment after the failed
full-page checks. The three protected lifetime, worker and source
location tests passed on the restored code. The accepted archived
LibJS results in this round are the private Boehm range build.
The 500 MB browser target remains open.

### Pack expression and statement nodes

`84e7630f8` shares the expression value slot with mutually exclusive
operator data and moves the statement tag into its trailing scalar fields.
An assignment still holds its operator, binding pattern and right-hand side.
The expression and statement records each lose eight bytes on arm64.

The guarded preallocation probe held the same 87 archived parsed scripts
at recursion depth limit 256. Both runs verified the original response
hashes and had zero diagnostics. Retained arena allocation fell from
281,465,267 to 262,136,569 B, a saving of **19,328,698 B (6.9%)**. The
probe and guard exited zero in both runs.

Six focused test files passed with default GC and `-gc none`, covering
AST lifetimes, operator parsing, assignments, statement positions and
worker scope ownership. The lifetime and worker checks also passed with
preallocation and protected scope pages. All 100 upstream AST fixtures
matched exactly under the same preallocation protection. The driver
wrote its outputs to the scratch volume after the checkout volume
rejected writes. Fixture selection and comparison were unchanged.

The private rollback control and compact-node candidate sealed
single-unit C with literal V `-prod` and preallocation. Control source
inputs were `e3e6817977fd336ec3e160cd8895bb92c260add984b1d14717c9ea6771f85bdb`.
Candidate source inputs were
`90760cf54dbc16a9c8407c2099376f27b8e1218dce241530a6fdf9a3d4244c23`.
Substituting the control copy of `libjs/ast.v` reproduced its input digest
exactly. Both startup smokes passed. Compiler guards exited zero and
observed peaks of 8,179,777,536 and 8,168,112,128 B.

The control executable SHA-256 was
`aafe3d93b0375271bf90f26c1ff415722f30021985ffd3b2218efd56fb52324d`.
The candidate executable SHA-256 was
`a27354e5b6bde211561ef259185524784c9e42ee2a1c1512f5e780a908f6c409`.
Both initial rollback control visits fulfilled 81 modules, matched the
reference PNG and passed the content audits. They settled at
1,394,707,456 and 1,378,765,800 B and peaked at 1,655,787,216 and
1,640,255,136 B. The browser, controller and guard exits were zero with
both PIDs adopted and 1,580,613,632 B peak guard RSS. The invalid AST tags
from the withdrawn workspace snapshot did not recur.

The paired 20-second replay kept the existing LibJS-only settings,
1024×768 viewport at 2×, empty private profiles and HTTP caches, and
retained OS caches. Settled footprint is sampled over seconds 15–18.

| Trial | Build | Settled footprint (B) | Observed peak (B) | Peak guard RSS (B) | Audit |
|---:|---|---:|---:|---:|---|
| 1 | Candidate | 1,367,690,192 | 1,630,097,080 | 1,553,612,800 | Pass |
| 2 | Control | 1,383,418,856 | 1,646,218,912 | 1,577,943,040 | Pass |
| 3 | Candidate | 1,390,660,680 | 1,650,855,704 | 1,576,435,712 | Pass |
| 4 | Control | 1,388,710,984 | 1,650,462,464 | 1,577,091,072 | Pass |
| 5 | Control | 1,380,879,408 | 1,638,190,872 | 1,565,573,120 | Pass |
| 6 | Candidate | 1,373,178,928 | 1,634,094,824 | 1,559,986,176 | Pass |
| 7 | Control | 1,386,613,856 | 1,644,187,440 | 1,572,372,480 | Missing row date |
| 8 | Candidate | 1,354,992,688 | 1,616,400,080 | 1,543,487,488 | Pass |

All eight visits matched the exact PNG, fulfilled 81 modules, exited
zero and passed PID adoption. The seventh visit omitted the
`.gitly-ci.yml` row's date from the content audit. Its controller and
guard exited 1. All other controller and guard exits were zero.
One-minute host loads ranged from 4.47 to 5.41 on 18 CPUs. The first
two pairs passed every check. Their median moved from 1,386,064,920 to
1,379,175,436 B, a 6,889,484 B difference within the observed trial
variation. The second cohort contains the failed control and remains
incomplete.

In the separate 64-second pair, the candidate settled at 1,347,898,344 B
over seconds 57–60 and peaked at 1,616,481,976 B. The control settled at
1,366,789,120 B and peaked at 1,631,751,864 B. Both matched the archived
PNG and complete content audit, fulfilled 81 modules and passed
browser, controller and guard exits with PID adoption. Guard peaks were
1,535,737,856 and 1,555,333,120 B. The one-minute host loads at launch
were 5.03 and 7.50. This pair adds a longer observation under differing
host load.

A private Boehm build sealed the same candidate inputs with single-unit C
and literal V `-prod`. Its executable SHA-256 was
`5b6096709747e43ee69a9e6192efb2505eb0d9e42455b8ec703d435c74534897`.
The build guard exited zero at 7,964,508,160 B peak RSS, and the
startup smoke passed.

Four frozen visits used `GC_UNMAP_THRESHOLD=1` with the divisors below and
requested a 64-second capture delay. The table retains both the fixed
57–60 s sampling window and the median from four to one seconds before
PNG delivery, timed from the output file's modification time. Observed
peaks cover launch through second 60.

| Divisor | 57–60 s footprint (B) | Observed peak (B) | Near-capture footprint (B) | PNG delivery from launch (s) | Peak guard RSS (B) |
|---:|---:|---:|---:|---:|---:|
| 512 | 780,634,512 | 955,255,160 | 857,949,960 | 111.65 | 1,039,155,200 |
| 256 | 816,514,752 | 1,048,037,800 | 816,514,752 | 88.84 | 1,004,896,256 |
| 256 | 816,400,160 | 1,051,675,144 | 816,400,160 | 90.20 | 1,004,896,256 |
| 512 | 812,419,496 | 955,156,880 | 861,390,600 | 105.30 | 1,051,901,952 |

All four visits fulfilled 81 LibJS modules and matched the exact pixels
and complete content audit. Browser, controller and guard exits were
zero with all PIDs adopted. The two divisor-256 runs share a guard peak.
One-minute host loads ranged from 3.33 to 5.50 on 18 CPUs. Divisor 256
held a median **816,457,456 B** at both sampling windows, 316,457,456 B
above the target. Divisor 512 had a lower early footprint, longer
capture latency and higher late footprint in both runs.

The live divisor-256 visit captured after 46.71 s. The early 15–18 s
window sampled 453,462,104 B during loading, and the peak through
second 18 was 501,565,552 B. Near capture it held 835,439,040 B.
It fulfilled all 73 observed modules and rendered 34 directory rows,
52 commit links, the latest commit and the README. The missing
`CSSStyleSheet` constructor and the error listener's `indexOf` exception
failed the script audit. The browser exited zero and PID adoption
passed. The controller and guard exited 1 with 1,003,208,704 B peak RSS.

Managed build `20261127-214759-917209f4` exhausted the checkout volume
while writing the final sealed compiler receipt. The shared bundle
still identified `a68f9123e` when the checks ended. Fresh archived
controls on that installed build settled at 1,427,115,056 and
1,397,967,944 B and peaked at 1,684,360,984 and 1,655,017,264 B.
Both passed exact pixels, 81 fulfilled modules, content and PID adoption,
with zero browser, controller and guard exits.

### Share the compiled bytecode source reference

`f78c91273` stores compiler-generated locations as a 16 B record with
the instruction index and original position. Compiler-generated entries
share the executable's source reference. Explicit host maps can still
associate each entry with its own source.

A guarded preallocation probe compiled 32,768 property assignments.
Both arms emitted 131,076 instructions and reported 98,308 source
position changes. Compilation retained 47,713,484 B in the control
arena and 41,422,126 B with compact entries, a **6,291,358 B (13.2%)**
saving in the probe. Both programs and their guards exited zero.

Script evaluation, execution contexts and function source ownership
passed with default GC and `-gc none`. Two earlier script test compiles
hit the 3 GiB guard. The tests now compare executable and frame identity
by address. The successful focused job peaked at 784,334,848 B RSS.
All 100 upstream AST fixtures matched exactly under preallocation
with retired scope pages protected. Corpus outputs went to the scratch
volume.

Both private browser builds used Boehm, single-unit C and literal V
`-prod` and passed startup smoke. The control source-input SHA-256
was `90760cf54dbc16a9c8407c2099376f27b8e1218dce241530a6fdf9a3d4244c23`.
The candidate's was
`69604697bf77c008a1066d09212fd79b1e51a4b8bb2bde66f648255723723995`.
Substituting the two original production files in the candidate input
digest reproduced the control exactly. Compiler guard peaks were
7,974,469,632 and 7,955,939,328 B, with zero exits.

The control and candidate executable SHA-256 values were respectively
`429040aeac732e34c3accbed7bd1777685b812f607c37ce2aa36168dd10a790d` and
`f4f2513a8062ae617869727478c4d06d5034b3f0336331dd63d9d4eea0b7ab68`.
The archived replays used the 1024×768 document at 2× with fresh
profiles and HTTP caches, retained OS caches, the LibJS frontend cache
enabled, native compilation disabled and a 64-second requested
capture delay. All arms used `GC_FREE_SPACE_DIVISOR=256` and
`GC_UNMAP_THRESHOLD=1`.

| Trial | 57–60 s footprint (B) | Peak through 60 s (B) | Near-capture footprint (B) | PNG delivery from launch (s) | Peak guard RSS (B) |
|---|---:|---:|---:|---:|---:|
| Control 1 | 884,410,840 | 1,081,493,976 | 859,326,192 | 92.63 | 1,042,055,168 |
| Candidate 1 | 857,311,008 | 1,088,883,256 | 857,311,008 | 84.93 | 1,043,988,480 |
| Control 2 | 818,415,296 | 1,051,249,088 | 818,415,296 | 88.70 | 1,001,717,760 |
| Candidate 2 | 814,303,008 | 1,037,257,200 | 814,303,008 | 85.46 | 1,000,144,896 |

The near-capture window starts four seconds before PNG delivery and
ends one second before it. All visits fulfilled 81 LibJS modules,
passed the repository content audit, and matched the reference PNG
exactly. Browser, controller and guard exits were zero. All PIDs were
adopted. The one-minute host load ranged from 3.27 to 5.19 on 18 CPUs.
Median near-capture footprint moved from 838,870,744 to 835,807,008 B.
The 3,063,736 B difference is within the roughly 41–43 MB range observed
within each arm. The compiler allocation savings are verified in the
probe. The page measurements leave the 500 MB target open.

A separate control with Boehm logging requested a 20-second capture
delay. It fulfilled 81 modules, but its PNG differed from the reference.
The browser exited zero and PID adoption passed. The controller and
guard exited 1, with 1,033,437,184 B peak guard RSS. The last reported
in-use Boehm heap was 615,811 KiB of pointer-containing allocations and
106,378 KiB of other allocations, totaling 739,521,536 B. This sample
describes the collector's heap in that diagnostic run.

The live candidate reached the repository, fulfilled 73 modules and
rendered 34 rows, 52 commit links, the latest commit and the README.
The existing missing `CSSStyleSheet` and `indexOf` exceptions failed
the script audit. The browser exited zero and its PID was adopted. The
controller and guard exited 1, with 1,039,613,952 B peak guard RSS.
The 15–18 s window was still loading at 586,746,016 B. Near capture
at 43.85 s it held 860,236,272 B.

Managed build `20261127-220046-1bd5ac17` exhausted disk space while
staging its worker. The later managed build `20261127-221921-34d950a7`
passed startup smoke and published the compact source map snapshot
with preallocation, single-unit C and literal V `-prod`.
Its executable SHA-256 was
`4f82243cb43a1ef4b6d3e91bec7042a13031d7e54d3a1a63a99000da57d7ad4e`.
Two fresh archived visits using the installed bundle and the 20-second
capture delay held 1,355,598,896 and 1,371,802,624 B near capture. Their
peaks through second 18 were 1,618,136,832 and 1,634,307,792 B.
Both matched the exact reference, fulfilled 81 modules and passed
all exit and PID checks. Guard peak RSS was 1,579,892,736 B and host
loads were 7.12 and 5.92. Their 1,363,700,760 B median describes the
installed build, which includes the accumulated parser changes.

### Stylesheet rule cache after idle

Two diagnostic runs on the same private Boehm executable used
`VOX_DISABLE_STYLESHEET_RULE_CACHE=1`. Both fulfilled 81 LibJS modules
and passed exact pixels, repository content, all exits and PID adoption.

| Trial | 57–60 s footprint (B) | Peak through 60 s (B) | Near-capture footprint (B) | PNG delivery from launch (s) | Peak guard RSS (B) |
|---|---:|---:|---:|---:|---:|
| Cache bypass 1 | 766,084,824 | 989,743,552 | 766,084,824 | 87.82 | 950,779,904 |
| Cache bypass 2 | 811,747,032 | 1,037,830,568 | 808,601,304 | 88.59 | 991,199,232 |

The bypass runs held a median 787,343,064 B near capture. Their
one-minute host loads were 3.86 and 4.30. These runs skip cache
construction from startup and serve to identify memory associated
with the cache path.

`945d27679` calls the existing rule-syntax cache release
from the Boehm browser's idle maintenance for LibJS documents. The
private C `-prod` candidate sealed input SHA-256
`f3b86bddcae1f085248027cdcd76bf78e11977074bea544b6554d8a1d533d50d`.
Substituting the prior copies of the two edited production files
reproduced the compact-map control's input hash. Its executable
SHA-256 was `003fc662b268e4a9df9bcf7788320b2b9a3dd681731fbc5de659ae501e89f0f5`.
The build guard and startup smoke exited zero. The build guard peaked
at 7,947,665,408 B RSS.

The Boehm stylesheet rule and deferred declaration ownership tests
passed, including forced collection after releasing the cache.
Their focused guard peaked at 2,301,427,712 B RSS. A separate
loopback fixture applied a previously unused stylesheet declaration
from a LibJS timer. The candidate logged retirement 1.89 s before
the script's HTTP marker. Both fixture visits passed the style and
content checks and matched document PNG SHA-256
`161f103fd627d8c3d25f157eaca8765eb5ae1f94ac521ddbcaf626d3434fb4ed`.
Both browser and guard exits were zero, with both PIDs adopted.

The uninstrumented comparison ran the idle-release candidate, a fresh
compact-map control, and the idle-release candidate again. It kept the
same Boehm settings and archived replay protocol. The stylesheet rule
cache remained active during loading.

| Trial | 57–60 s footprint (B) | Peak through 60 s (B) | Near-capture footprint (B) | PNG delivery from launch (s) | Peak guard RSS (B) |
|---|---:|---:|---:|---:|---:|
| Idle release 1 | 761,759,472 | 992,102,848 | 761,759,472 | 89.65 | 943,013,888 |
| Fresh control | 812,566,232 | 1,047,841,240 | 812,517,080 | 86.23 | 999,784,448 |
| Idle release 2 | 763,938,592 | 995,396,104 | 763,938,592 | 88.62 | 946,667,520 |

All three visits matched the reference pixels, fulfilled 81 LibJS
modules and passed content, browser, controller, guard and PID checks.
The one-minute host loads were 3.89, 3.64 and 3.20. Combining
the fresh and earlier two compact-map controls gives a median
near-capture footprint of 814,303,008 B. The idle-release median of
**762,849,032 B** is 51,453,976 B (6.3%) lower. Both measurements
of idle release were below every compact-map control. The 500 MB
target remains 262,849,032 B below the idle-release median.

A separate replay enabled stylesheet diagnostics and requested a
20-second capture delay. It recorded cache reuse during startup and
retirement of nine entries at idle. It fulfilled 81 modules, matched
the exact PNG and passed content, browser, controller, guard and PID
checks. The near-capture sample was 792,685,016 B at 43.19 s, with
947,011,584 B peak guard RSS. Cache logging establishes that the
release path ran on this page.

The live idle-release candidate rendered 34 rows, 52 commit links,
the latest commit and the README, and fulfilled all 73 observed
modules. Its recorded footprint near the 44.56-second capture was
803,326,448 B. The earlier 15–18 s loading sample was 554,879,160 B.
The same `CSSStyleSheet` and `indexOf` errors failed the script
audit. Browser exit and PID adoption passed. The controller and
guard exited 1, with 964,804,608 B peak guard RSS. This remains a
live diagnostic.

### Retire rendering caches after idle LibJS paint

`10dbbb1bf` extends Boehm's idle maintenance to release reusable
layout and text-shaping storage after completed LibJS document work.
LibJS idle maintenance also drops the stylesheet token cache. The
published display list and the live document still own their inputs.
An idle check driven only by subsequent allocations skips the render
cache scan.

The stylesheet token ownership, HarfBuzz retirement and computed
layout snapshot tests passed under Boehm. The standalone layout test
compile stopped at the 12 GiB tree guard. A smaller native build
tested the same hit target before release, after collection, and
after resizing. Its compile and focused runtime guards exited zero.

The first browser fixture used `document.elementFromPoint()`, which the
control's LibJS DOM does not provide. The corrected fixture checks
script-visible geometry and styling, and the native probe checks hit
testing. Both browser arms passed the delayed LibJS mutation. The
element changed from 160 to 246 CSS px and displayed the same mixed
Greek and Arabic text. The document PNG matched exactly at SHA-256
`cf852df196266a6e7f6dbd0cb88de180e5a92e37e84e9be8d69d388ee36f69ed`.
Browser and guard exits were zero with both PIDs adopted.

Both private Boehm builds used single-unit C and literal V `-prod`.
Control source inputs were
`f3b86bddcae1f085248027cdcd76bf78e11977074bea544b6554d8a1d533d50d`.
Candidate source inputs were
`2429e5c679249f1b9d797faa1626299924949b5646f49b0325d3111b5bb6d8ac`.
Replacing the candidate's memory-maintenance file in the input digest
reproduced the control exactly. Executable SHA-256 values were
`c6074d403ea68cdac046941beb16bf3532563abef55c943df6db9bf3a5c2ec74`
and `b5b55f5e61e28ff5fd3318f6d614374f9fdb0abcc5334fcc21ba1569c042b846`.
Both passed startup smoke and build guards with zero exits. The build
guard peaks were 7,877,050,368 and 7,865,516,032 B.

Two alternating pairs used the same LibJS archive, fresh private
profile and HTTP cache, 1024×768 document at 2×, retained OS caches,
frontend cache enabled, native compilation disabled and Boehm with
`GC_FREE_SPACE_DIVISOR=256 GC_UNMAP_THRESHOLD=1`. Capture requested a
64-second delay. The late window spans four to one seconds before PNG
delivery.

| Trial | 57–60 s footprint (B) | Peak through 60 s (B) | Near-capture footprint (B) | PNG delivery from launch (s) | Peak guard RSS (B) |
|---|---:|---:|---:|---:|---:|
| Control 1 | 760,022,696 | 986,909,072 | 760,022,696 | 96.59 | 943,144,960 |
| Candidate 1 | 742,262,392 | 988,531,064 | 742,262,392 | 90.41 | 931,561,472 |
| Control 2 | 760,841,872 | 984,680,848 | 760,841,872 | 90.48 | 944,340,992 |
| Candidate 2 | 738,395,912 | 978,504,128 | 738,395,912 | 91.12 | 927,154,176 |

All visits fulfilled 81 LibJS modules, passed the full repository
content audit, matched the exact PNG and passed browser, controller,
guard and PID checks. One-minute host loads ranged from 4.07 to 6.55
on 18 CPUs. Median near-capture footprint fell **20,103,132 B (2.6%)**
from 760,432,284 B to **740,329,152 B**.

Two separate runs on the same candidate used
`GC_FREE_SPACE_DIVISOR=384` with the same capture protocol.
Near-capture footprints were 744,703,752 and 742,852,312 B at
103.77 and 104.36 s. Peaks through 60 s were 954,829,272 and
982,141,376 B. Guard RSS peaks were 929,759,232 and 930,152,448 B.
Both runs passed exact pixels, all 81 modules, content, exits and
PID adoption. One-minute host loads were 5.08 and 5.46. Both held
more RAM near capture than either divisor-256 candidate run.

The live candidate held 791,447,280 B near the 47.50-second capture.
It rendered 34 rows, 54 commit links, the latest commit and the README,
and fulfilled 73 observed modules. The missing `CSSStyleSheet` and the
error listener's `indexOf` exception failed the script audit. Browser
exit and PID adoption passed, and the controller and guard exited 1.
Peak guard RSS was 981,893,120 B.

During this round, the prior managed build
`20261127-223717-a22c0ea8` passed the build and startup smoke but hit
the checkout volume's disk limit while writing its readiness receipt.
The shared production bundle still identified `f78c91273` at that
point.

### Function compilation cache trial

A separate candidate dropped the realm's function compilation lookup
map when a LibJS document went idle after new document work. Live
closures retained their compiled bodies and register bindings.
The focused tests passed with Boehm and `-gc none`. They verified that a
retained closure kept running after collection and that a new pair
of sibling closures refilled and shared the cache.

The first private build ran out of checkout disk space during the HTTP
compatibility probe. A retry sealed source inputs
`44331b79ad8d689b51c01572426c09c934124e750091353a55d306723179dde9`
with the same Boehm, single C and literal V `-prod` settings. Replacing
the two edited production files reproduced the rendering-cache
control's input digest. The retry passed startup smoke and its build
guard exited zero at 7,939,702,784 B peak RSS. Executable SHA-256 was
`19049ae6ca0d984a4bf13fc9352dfa732a5fda5b1c0b970db8e799d9cf690a4f`.

Both loopback visits verified retained and newly created closures
after the timer, the delayed layout mutation and the same exact
document PNG. Browser and guard exits were zero with PID adoption.
The control ended with three resident compilation entries, three
compiled bodies and two reuses. The candidate ended with zero
resident entries, four compiled bodies and one reuse.

The archived visits used the same divisor-256 protocol, passed the full
content and pixel audits, and fulfilled all 81 modules. Browser,
controller and guard exits were zero, and the guard adopted every PID.
One-minute host loads were 3.95–4.88 on 18 CPUs.

| Trial | 57–60 s footprint (B) | Peak through 60 s (B) | Near-capture footprint (B) | PNG delivery (s) | Peak guard RSS (B) | Cache entries | Bodies compiled |
|---|---:|---:|---:|---:|---:|---:|---:|
| Cache trial 1 | 738,608,856 | 978,782,680 | 738,576,088 | 91.39 | 924,532,736 | 16 | 4,568 |
| Fresh rendering control | 737,494,696 | 975,751,544 | 737,494,696 | 90.09 | 930,938,880 | 4,041 | 4,163 |
| Cache trial 2 | 733,562,584 | 971,508,160 | 733,562,584 | 89.55 | 919,420,928 | 16 | 4,595 |

The initial launch command for trial 2 exited 1 because its output
directory already existed. It created no browser process. The trial
above used a unique output directory and the same sealed executable.

The live cache trial held 738,428,608 B near the 45.92-second capture.
It fulfilled 73 modules and rendered 34 repository rows and the README.
The content audit failed because the latest commit section and commit
links were missing. The script audit also recorded the existing
`CSSStyleSheet` and `indexOf` exceptions. Browser exit and PID adoption
passed. The controller and guard exited 1, and peak guard RSS was
921,190,400 B.

The archived cache trials straddled the fresh control and compiled
405–432 extra bodies. The incomplete live visit could not establish a
live saving. The compilation-cache experiment was reverted. The verified
archived rendering improvement leaves 240,329,152 B to reach the
500 MB target.

### Retained heap diagnostic

A separate 64-second archived visit on the rendering-cache build
enabled Boehm statistics in a dedicated log and sampled the verified
browser PID with `vmmap -summary`. At 26.68 s, while loading, the
process had 648.3 MiB of physical footprint and 635.9 MiB of dirty
untagged memory. The first idle collection pair ended at 684,768 KiB
of mapped Boehm heap and 608,484 KiB in use. Its second collection
freed zero bytes. The final recorded collection followed additional
capture allocations and left 613,360 KiB in use, of which the
collector classified 514,342 KiB as pointer-containing.

This diagnostic replay fulfilled all 81 LibJS modules, passed the
content audit, and matched the exact document PNG. Its near-capture
footprint was 740,460,224 B at 92.61 s and its peak through second 60
was 971,704,792 B. The browser, controller and guard exited zero,
PID adoption passed, and guard RSS peaked at 923,189,248 B.
One-minute host load was 4.87 on 18 CPUs. The in-use heap alone
exceeded 500 MB after the idle collection pair.

### Retire evaluated module bytecode

`a2d38fda4` releases the bytecode and execution tables of settled
LibJS modules. The executable keeps the authored source, declared
bindings and field initializer syntax. A queued disk-cache compilation
keeps the instructions until its native batch is installed. The manual
native profiler keeps its observed bodies.

Seven focused test files passed with Boehm and again with `-gc none`.
They covered a later re-export after collection, retained function
source text, lazy class fields, cached module rejection and the first
native compilation followed by a cache hit. The module graph and
native template tests also passed with the shipped preallocation
compiler. All three focused guards exited zero.

Both private builds used single-unit C, literal V `-prod` and Boehm.
The first control attempt reached preprocessing with a repository
digest from the legacy Python input filter. The V build rejected
the mismatch. The retry reproduced the managed source-input digest
and sealed the C inputs.

Control source inputs were
`2429e5c679249f1b9d797faa1626299924949b5646f49b0325d3111b5bb6d8ac`.
Candidate source inputs were
`c07eeef27635be0270bb5e428ceeb497719c758897dfb760de2ba6d2bc611f01`.
Substituting prior copies of the two edited production files reproduced
the control digest exactly.

The preallocation bundle published at `10dbbb1bf` was also checked
in a fresh LibJS process. Executable SHA-256 was
`998b4ee36697b71b47ad0a9f53210ef615956dba61ba16d085426b0bff31975c`.
It held 1,340,689,384 B near the 65.94-second capture. All 81 modules
fulfilled. The 33 directory rows, latest commit, README and 56 commit
links matched the archive. The capture fingerprint differed, and React
logged Link accessibility and Tooltip trigger warnings. Browser exit
and guard PID adoption passed. The controller and guard exited 1.
The peak through second 60 was 1,598,492,368 B, and guard RSS peaked
at 1,536,229,376 B. This visit supplies diagnostic evidence.

The control executable was
`e79c2ae862e2ca90961b3abf205ad8440003f3faffae687945cdc7abc9d537ad`.
The candidate executable was
`6b48520e0fda7526662fffaec6c7c7a8c77b82ddd1b8be3638667f1e5baccc29`.
Both passed LibJS startup smoke. The two build guards exited zero
at 7,480,016,896 B and 7,376,846,848 B peak RSS.

The archived visits used the same original-origin response archive,
a fresh private profile and HTTP cache, a 1024×768 document at 2×,
the LibJS frontend cache enabled and native compilation disabled.
OS caches were retained. Boehm used `GC_FREE_SPACE_DIVISOR=256` and
`GC_UNMAP_THRESHOLD=1`. The late sample window runs from four to
one seconds before the PNG is written.

| Trial | 57–60 s footprint (B) | Peak through 60 s (B) | Near-capture footprint (B) | PNG delivery (s) | Guard peak RSS (B) | One-minute load |
|---|---:|---:|---:|---:|---:|---:|
| Control 1 | 742,803,160 | 978,061,832 | 741,754,584 | 97.90 | 930,349,056 | 7.14 |
| Candidate 1 | 740,935,312 | 977,635,704 | 740,935,312 | 89.16 | 924,237,824 | 5.16 |
| Control 2 | 782,010,120 | 1,003,620,824 | 782,010,120 | 89.58 | 966,852,608 | 4.63 |
| Candidate 2 | 741,410,520 | 987,417,024 | 741,410,520 | 89.56 | 935,723,008 | 4.39 |
| Additional control | 772,769,496 | 1,010,764,224 | 772,769,496 | 86.26 | 964,804,608 | 3.59 |

All five visits used 18 host CPUs, fulfilled 81 LibJS modules, matched
the exact document PNG and passed the complete repository content
audit. Browser, controller and guard exits were zero with all PIDs
adopted. In the first two pairs, the median was 761,882,352 B for the
control and 741,172,916 B for the candidate, an observed 20,709,436 B
difference. The additional control brought the control median to
772,769,496 B. Every candidate used less footprint than every control.
The lowest control was only 344,064 B above the highest candidate,
and the prior accepted rendering-cache cohort had measured
740,329,152 B with the same control source inputs. Variation between
these controls limits attribution of the median difference.

A decoded pixel comparison between the installed preallocation replay
and the first private control found 3,043 differing pixels out of
786,432. The managed visit's matching repository text establishes
content identity for that diagnostic.

The live candidate used 816,220,584 B near its 44.00-second capture and
fulfilled 73 observed modules. It displayed 34 rows, the latest
commit, 54 commit links and the README. The missing `CSSStyleSheet`
and the site's `indexOf` exception failed the script audit. Browser
exit and PID adoption passed. Controller and guard exits were 1,
with 989,560,832 B peak guard RSS. The live run supplies no verified
memory reduction.

### Compact LibJS identifier nodes

`d80edb5e2` keeps each identifier's start position and narrows
its scope classification and declaration kind to bytes. The unchanged
32-bit local index still addresses all registers the compiler supports.
The identifier record shrank from 48 B to 32 B on arm64.

A matched preallocation parser probe retained all 87 distinct JavaScript
response bodies from the pinned archive. Both probes used the same
compiler, the same input order and parser depth limit 256. Every
script parsed without diagnostics. Allocated arena storage fell from
262,135,265 B to 251,830,512 B, a saving of **10,304,753 B (3.9%)**.
Both compiler and runtime guards exited zero.

The six focused tests passed with Boehm, `-gc none` and
preallocation. They covered the record size, AST ownership, Unicode
source positions, scope order, and lexical and parameter registers.
All 100 upstream AST fixtures matched in both the default GC and
preallocation runs. Both parser probes and all test guards exited zero.

The compact browser build sealed source inputs
`7de33394345acba82a6e512785c502e9def681caa68d7bb9a5a466016dc5579b`.
Substituting the prior copies of the three production files reproduced
the bytecode-release candidate's source-input digest exactly. The
same single C `-prod` Boehm build exited zero under its build guard,
which peaked at 7,381,680,128 B RSS. LibJS startup smoke passed, and the
executable SHA-256 was
`828b246b70946b6bc3f3d46b8f157f6388bf66b5de4705ab3127e3f9402c8e08`.

The archived replays used the same capture protocol and collector
settings as the bytecode-release cohort.

| Trial | 57–60 s footprint (B) | Peak through 60 s (B) | Near-capture footprint (B) | PNG delivery (s) | Guard peak RSS (B) | One-minute load |
|---|---:|---:|---:|---:|---:|---:|
| Compact 1 | 736,380,632 | 982,976,984 | 736,380,632 | 92.75 | 933,773,312 | 5.20 |
| Fresh bytecode-release control | 784,746,200 | 1,023,150,576 | 784,746,200 | 89.58 | 972,554,240 | 5.84 |
| Compact 2 | 730,662,592 | 957,303,208 | 729,614,016 | 97.29 | 909,246,464 | 5.92 |

All visits fulfilled the 81 LibJS modules, matched the exact pixels
and repository content, and passed all exit and PID adoption checks.
The two earlier bytecode-release candidates and the fresh control
above ran the same pinned executable and had a 741,410,520 B median.
The compact median was **732,997,324 B**, 8,413,196 B (1.13%) lower.
Both compact samples were below every control. The fresh control
also showed substantially higher footprint than the two earlier
controls. The compact median is 232,997,324 B above the 500 MB target.

The live compact build used 801,524,208 B near its 49.54-second
capture. It fulfilled 73 modules and rendered 34 rows, 51 commit
links, the latest commit and the README. The existing
`CSSStyleSheet` and `indexOf` exceptions failed the script audit.
The browser exited zero and PID adoption passed. The controller
and guard exited 1, recording 970,473,472 B peak guard RSS.

Managed build `20261127-234236-f18be7bc` sealed the same compact
input digest and published `d80edb5e2` with single-unit C, literal
V `-prod` and preallocation. Its build and smoke exits were zero.
Its executable SHA-256 was
`9c12a3bb7eb08f0ebaedb3bf442af94731d45dbf879b3d00ce6228c5f11e888f`.
A fresh archived LibJS process held **1,339,526,096 B** near its
65.03-second capture and peaked at 1,601,965,704 B through second 60.
All 81 modules fulfilled and the repository text matched. The
script audit reported a thrown object, and 635 decoded pixels
differed from the archived reference. Browser exit and PID adoption
passed. Controller and guard exits were 1, and peak guard RSS was
1,528,561,664 B. Both installed-bundle visits are diagnostics.

### Compact interpreter operand slots

`04cf00176` reduces each cached operand entry from 16 B to 8 B.
The inline interpreter prepares the table on first use, after checking
the frame layout. Frames with more than 65,536 slots use full-width
operand resolution. Native execution and forced checked execution can
skip the inline table.

A preallocation probe built one million moves and one return, then
measured arena allocation during execution. It prepared the bytecode
and frame before the measurement. The control allocated 16,000,047 B
and the compact build allocated 8,000,039 B, a saving of 8,000,008 B.
Both returned 42. A forced-slow run on the compact code also returned
42 and allocated zero bytes over the measured interval. The same
preallocation compiler and source fixture were used throughout, and
all three guards exited zero.

The operand tests cover the last 16-bit slot, the first wider slot,
and layout changes after validation. The full interpreter test compile
reached the 3 GiB focused guard. A separate compile completed at
8,035,975,168 B under the normal build guard, and its executable
passed under the 3 GiB runtime guard.

Both browser builds used single-unit C, literal V `-prod` and Boehm.
The control sealed source inputs
`7de33394345acba82a6e512785c502e9def681caa68d7bb9a5a466016dc5579b`
with executable SHA-256
`01f6bcd1d1a1d105eae730b5298d41ca23a34dec0fee54317e59844a880adf6b`.
The compact source digest was
`bf28761322f0fb6d3fd53295a5ce17cd7b6b0a71ae97acf5012fdae4476f1ebe`.
Substituting prior copies of the three edited production files reproduced
the control digest exactly.

Both builds passed LibJS startup smoke and their build guards, peaking
at 7,574,290,432 B and 7,565,148,160 B RSS. The compact executable
SHA-256 was
`e7c128540e5dba75276f87afe5afe05b15dd75ec6bd406b5271468a2ffe3319d`.

The five focused test files passed under Boehm, `-gc none`, and
preallocation. They cover operand validation and width, compiler
ownership, module lifetime, and generated native code cache reuse.

The archived runs followed the prior archive and cache protocol with
a 1024×768 document at 2×, Boehm divisor 256, unmap threshold 1,
LibJS frontend caching enabled, and native compilation disabled.
Fresh private profiles and HTTP caches were used with retained OS
caches. The near-capture window spans four to one seconds before
PNG delivery.

| Trial | 57–60 s footprint (B) | Peak through 60 s (B) | Near-capture footprint (B) | PNG delivery (s) | Guard peak RSS (B) | One-minute load |
|---|---:|---:|---:|---:|---:|---:|
| Control 1 | 747,588,008 | 955,828,648 | 725,010,112 | 97.48 | 908,263,424 | 7.04 |
| Compact 1 | 737,314,520 | 971,049,408 | 737,314,520 | 90.22 | 930,512,896 | 5.37 |
| Control 2 | 744,146,672 | 967,870,960 | 744,146,672 | 95.74 | 933,117,952 | 7.51 |
| Compact 2 | 758,204,840 | 955,238,824 | 725,649,064 | 99.36 | 909,623,296 | 7.33 |

All four fulfilled the 81 LibJS modules, matched the exact document
PNG and repository content, and passed browser, controller, guard
and PID adoption checks on 18 host CPUs. Control and compact
near-capture medians were 734,578,392 B and 731,481,792 B. The
ranges overlap and two runs shed memory after second 60. These
measurements leave the page-level savings uncertain.

The intermediate managed build `20261128-000353-6c1e876a` stopped
when the property-key edits changed the inputs before preprocessing.
The previous installed bundle remained available.

The live operand-slot build fulfilled 73 modules and held
787,286,440 B near the 59.48-second capture. It failed the script
audit with browser exit zero and adopted PID. Controller and guard
exits were 1, and guard RSS peaked at 968,196,096 B.

### Borrow constant property keys

`aa5b804c3` derives a string property key directly from the operand's
immutable UTF-16 header. The same conversion preserves array-index
keys and ordinary strings such as `"01"`. It also reads the current
operand when an embedding replaces a constant in place. The executable
no longer retains a property-key array sized for all constants.

A preallocation probe executed one property read against a body with
50,000 constants. It created the body and frame before measuring arena
allocation. The control used 800,495 B during execution and the direct
key build used 463 B, a reduction of **800,032 B**. Both returned 42,
ran with the same compiler and probe, and passed their guards.

The private C `-prod` Boehm candidate sealed source inputs
`9444c5da0ec39a4a2c75b20bdb3fec38f7d7158a1f617d581998f38b542fc0ea`.
Substituting the prior copies of its four edited production files
reproduced the compact operand control's input digest.
The build guard exited zero at 7,394,082,816 B peak RSS. LibJS
startup smoke passed. The executable SHA-256 was
`0bcf684880eed5a2dccf5cb7e72e729fd38059abc05c0a866a4660b9373dc157`.

Four focused test files passed under Boehm, `-gc none`, and
preallocation. They cover numeric and ordinary property keys,
replacing a constant without changing the table length, property
reads, and native cache reuse. The property mutation test compile
reached the focused guard. Its separate build completed at
7,896,547,328 B peak RSS under the build guard, and its executable
passed under the 3 GiB guard.

The archived runs used the same capture and collector protocol as the
operand-slot runs.

| Trial | 57–60 s footprint (B) | Peak through 60 s (B) | Near-capture footprint (B) | PNG delivery (s) | Guard peak RSS (B) | One-minute load |
|---|---:|---:|---:|---:|---:|---:|
| Direct keys 1 | 728,581,824 | 966,773,160 | 728,598,208 | 94.99 | 916,209,664 | 4.98 |
| Fresh operand-slot control | 729,794,264 | 965,822,912 | 729,794,264 | 89.34 | 918,306,816 | 4.99 |
| Direct keys 2 | 721,127,128 | 955,419,096 | 721,127,128 | 89.67 | 903,790,592 | 4.96 |

All three fulfilled 81 LibJS modules and matched the exact pixels and
repository content. Browser, controller and guard exits were zero with
all PIDs adopted. Across the three runs of the same compact operand
control binary, near-capture footprint ranged from 725,649,064 to
737,314,520 B with a 729,794,264 B median. The direct-key median was
**724,862,668 B**, 4,931,596 B (0.68%) lower. The ranges overlap. The
500 MB target remains 224,862,668 B below the direct-key median.

The live direct-key build held 761,596,352 B near its 48.16-second
capture. It fulfilled 73 modules and rendered 34 rows, the latest
commit, 51 commit links and the README. The existing `CSSStyleSheet`
and `indexOf` errors failed the script audit. Browser exit and PID
adoption passed. The controller and guard exited 1, and peak guard
RSS was 927,006,720 B.

### Installed preallocation comparison

The two installed control runs preceded publication, and the two
candidate runs used the new bundle. Both builds used single-unit C
with literal V `-prod` and preallocation. Their sealed inputs matched
the control and combined private source snapshots. Each visit started
a fresh LibJS process and used the same original-origin archive,
private profile and HTTP cache, viewport and PNG checks. Native
compilation was disabled and OS caches were retained.

The installed control was published at `da0dd6512` with executable
SHA-256
`654d93cd62fbccae25a8e2e766fafc03197e194388095a68d62824e2d8359546`.
The managed build at `aa5b804c3` published both changes with executable
SHA-256
`24f78212a44a2924c2fb73926bfee38cdf57c566d1c0e10e27638ca5f7fe654c`.

| Trial | 57–60 s footprint (B) | Peak through 60 s (B) | Near-capture footprint (B) | PNG delivery (s) | Guard peak RSS (B) | One-minute load | Audit |
|---|---:|---:|---:|---:|---:|---:|---|
| Installed control 1 | 1,324,108,776 | 1,588,530,920 | 1,324,108,776 | 65.60 | 1,515,225,088 | 9.20 | Pass |
| Installed control 2 | 1,335,692,216 | 1,607,421,576 | 1,335,692,216 | 65.98 | 1,526,923,264 | 6.41 | Pass |
| Installed candidate 1 | 1,334,316,056 | 1,596,526,312 | 1,334,316,056 | 65.05 | 1,523,433,472 | 5.11 | Pass |
| Installed candidate 2 | 1,328,598,016 | 1,586,630,352 | 1,328,598,016 | 65.50 | 1,518,419,968 | 4.29 | Pass |

All four installed runs fulfilled 81 LibJS modules, matched the exact
pixels and repository content, and passed browser, controller, guard
and PID adoption checks. The control median was 1,329,900,496 B and
the candidate median was 1,331,457,036 B. The sample ranges overlap.
The installed page remains near 1.33 GB, with no verified reduction
in this comparison.

### Resume LibJS from saved execution frames

`6615c9431` attaches the private suspension snapshot to the interpreter
stack. The stack charges its normal frame budget and assigns a fresh
frame ID. Suspensions still copy their live values and scopes. Resuming
reuses the saved record and value array.

| Workload | Control arena bytes | Candidate arena bytes | Saving (B) |
| --- | ---: | ---: | ---: |
| 4,096 generator yields | 9,746,263 | 6,140,904 | 3,605,359 |
| 4,096 awaits | 19,838,327 | 16,627,063 | 3,211,264 |

Each workload returned 4,096 and finished with no active interpreter
frames or pending promise jobs. The five focused files passed under
Boehm, `-gc none` and preallocation. They cover the exact stack
limit, value and scope retention, async jobs, generator resume and
delegation, and native cache replay.

### Reuse complete property index storage

`09e94438b` sizes the hash and position columns for the known property
count when building a complete index. Rebuilding clears and reuses
columns at nearby capacities. A much smaller replacement property
vector can shrink the index.

A separate guarded preallocation probe enabled the index on a
512-property object, deleted and reinserted one key 1,024 times,
and checked the deleted, retained and reinserted keys on each
iteration. First construction used 24,960 B before the change and
12,480 B after it. The mutation loop used 25,427,967 B before the
change and 0 B after it. Both probes used the same compiler (SHA-256
`617ee440dd24d4d25bebf6139ad194f0ae85a3bfbe55f4223cb7293a5c383da0`),
with identical workload inputs within each pair. The six focused test
files passed under all three allocation modes. They cover collisions,
deletion and reinsertion, backing storage reuse, whole-vector
replacement, property and binding hints, and native prototype lookup.

### Installed LibJS continuation and property index comparison

All visits launched the managed single-unit C `-prod` preallocated
bundle with `--enable-javascript --js-engine=libjs`. Frozen visits used
the original-origin archive, a fresh profile and HTTP cache, retained
OS caches, frontend caching enabled and native compilation disabled.
The 1024×768 document was rendered at 2×. The process-tree physical
footprint was sampled every 50 ms. The near-capture window spans four
to one seconds before PNG delivery. The separate 3 GiB guard measures
process-tree RSS.

| Published commit | Build input SHA-256 | Executable SHA-256 |
| --- | --- | --- |
| `1b314aff0` | `9444c5da0ec39a4a2c75b20bdb3fec38f7d7158a1f617d581998f38b542fc0ea` | `19e57459641e1a9704d1f10cf8fbf7bfe5e22dff2bdd54fb73a9653a37f87d93` |
| `6615c9431` | `f3d0788d6607e4fff8f24554dc450eafe69ce2d13bb02209ab09a12c1aa30d12` | `b39e4baad4e6c224dfb0bfcfa5e306d9432a7393b705272e23ca02d0a782cfd6` |
| `09e94438b` | `5034123c1fcc037ed80287a44c592cc3069c9a09fde82df009e61a567a64b96c` | `0d8249aadcd79a141276bae94f00346839eec21fcd5b2c24bd1c97f62ba1a1a7` |

| Trial | 57–60 s footprint (B) | Peak through 60 s (B) | Near-capture footprint (B) | PNG delivery (s) | Guard peak RSS (B) | One-minute load | Audit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Control 1 | 1,332,907,032 | 1,594,494,672 | 1,332,907,032 | 65.26 | 1,523,679,232 | 4.25 | Pass |
| Control 2 | 1,335,135,232 | 1,597,640,400 | 1,335,135,232 | 64.94 | 1,520,566,272 | 4.72 | Pass |
| Frames 1 | 1,314,556,880 | 1,580,224,184 | 1,314,556,880 | 65.89 | 1,513,750,528 | 42.84 | Pass |
| Frames 2 | 1,359,039,488 | 1,622,314,728 | 1,359,039,488 | 65.76 | 1,544,896,512 | 22.63 | Pass |
| Index 1 | 1,312,164,816 | 1,574,915,744 | 1,312,164,816 | 65.82 | 1,507,688,448 | 11.13 | Pass |
| Index 2 | 1,350,585,320 | 1,583,042,184 | 1,350,585,320 | 65.07 | 1,511,784,448 | 6.45 | Pass |

All six archived visits evaluated and fulfilled 81 modules in LibJS.
They reproduced the exact PNG and passed the repository content audit.
The browser, controller and guard exited zero in all six visits, with
all PIDs adopted on the 18-CPU host. Two initial controller attempts
rejected a stale executable identity before launching a browser. Both
managed candidate builds passed startup smoke and their build guards.
The frame build peaked at 7,677,214,720 B RSS and the index build at
6,305,775,616 B RSS during compilation and packaging.

The near-capture medians were 1,334,021,132 B for the control,
1,336,798,184 B for the frame build and **1,331,375,068 B** for the
bundle with both changes. The latter is 2,646,064 B (0.20%) below the
control median, with overlapping ranges. The published source snapshots
include concurrent work, and host loads differed across the cohorts.
The page-level measurements leave the savings from either commit
uncertain and the archived median 831,375,068 B above the 500 MB target.

In a separate archived control diagnostic, macOS `footprint` reported
1,326,926,848 B total, including 1,296,760,832 B of dirty memory in the
untagged category. The diagnostic visit passed the exact PNG, LibJS
module and content checks, and all exits and PID adoption.

Both signed-out live visits rendered 34 rows, 51 commit links, the
latest-commit section and the README, and evaluated 73 LibJS modules.
The frame build held 1,430,309,984 B near its 67.48-second capture.
The combined build held 1,476,152,416 B near its 68.80-second capture.
Both live audits encountered the existing `CSSStyleSheet` and
`indexOf` script errors. Browser exits were zero with PID adoption.
Controller and guard exits were 1, and guard peaks were 1,607,254,016 B
and 1,659,338,752 B respectively.

### Return replaced bytecode buffer pages

`3c912cead` returns the complete pages of replaced LibJS instruction,
constant and source-position buffers. The compiler owns each buffer
until it publishes the executable. Growth copies the entries into new
storage before the preallocation runtime returns any old pages.

A guarded standalone probe prepared and parsed the source before
sampling process physical footprint. It sampled again after compilation
and before execution. The large source emitted 800,005 instructions in
each fresh process and returned 200,000 when executed.

| Compiler probe | Control footprint increase (B) | Candidate footprint increase (B) |
| --- | ---: | ---: |
| 32 statements | 32,768 | 32,768 |
| 200,000 statements, trial 1 | 152,731,816 | 90,423,440 |
| 200,000 statements, trial 2 | 152,764,584 | 90,423,464 |

The large probe saved **62,324,748 B** at the median (40.8% of the
footprint increase). The arena allocation counter stayed at
167,432,684 B in both arms because it counts allocated bytes even
after their physical pages are returned. The builds and all six
probe visits passed their guards and used the same verified V
compiler and input. A first attempt to set array flags used methods
the current compiler does not expose in this generic context. The
verified change calls the preallocation page-retirement primitive.

Five focused test files passed with preallocation, Boehm and
`-gc none`. They cover large bytecode buffers, constant values, call
operands, source locations, lexical register recompilation, module
execution and native templates.

### Return parser scratch pages after publishing syntax

`5ef069570` releases scratch container pages at parse completion.

The parser returns complete pages from its private list buffers
and its identifier lookup table after it has copied the syntax lists
and constructed the parsed source. Interned names and their strings
remain in the parsed source's owning storage.

The standalone preallocation probe verified the sealed archive and
every body hash for its 87 distinct JavaScript sources (5,250,749 B).
It held every parsed source with zero diagnostics at depth limit 256.
The control footprint increases were 253,853,888 and 253,886,656 B.
The candidate increases were 252,543,168 and 252,559,576 B. The
median saving was **1,318,900 B**. Both arms allocated 251,830,558 B
in the caller arena and produced matching AST hashes for the 36 inputs
at most 16 KiB. A preliminary full AST dump exceeded the 3 GiB guard
after taking its memory sample. The corrected probe bounded the
individual dump size and passed all four guards.

All 100 upstream AST fixtures matched in preallocation with protected
scope pages. The four focused test files passed under preallocation,
Boehm and `-gc none`. The large lifetime check executes syntax with
2,500-entry statement, argument, property, array and comma lists
after returning the scratch pages.

### Installed LibJS bytecode and parser page-return comparison

The frozen visits used the original-origin archive, 1024×768 document
at 2×, fresh private profiles and HTTP caches, retained OS caches and
the LibJS interpreter with frontend caching. Native compilation was
disabled. All bundles used the managed preallocation build with C
in a single unit and literal V `-prod`. A 3 GiB guard sampled
process-tree RSS separately from the physical-footprint observer.
Near-capture samples span four to one seconds before PNG delivery.

| Published commit | Build input SHA-256 | Executable SHA-256 |
| --- | --- | --- |
| `09e94438b` | `5034123c1fcc037ed80287a44c592cc3069c9a09fde82df009e61a567a64b96c` | `0d8249aadcd79a141276bae94f00346839eec21fcd5b2c24bd1c97f62ba1a1a7` |
| `3c912cead` | `a064a5c36c0fda3e46136c0a3fefa469a174e5a79ce42992f9b732c0022f4de6` | `f831fd5046d9ae8a62747d3a7f36621e212b3b14dbc67bbbfbc4c585f770e16a` |
| `5ef069570` | `ffa81712f35d21a6e3561035bcdc2b06036b3b616c195a0d9b445d02ee84e6f9` | `928fec7b8957f622e63a7aa6d28ccafaccba3ec94a5f6fbbce8cf7c21d3984ac` |

| Trial | 57–60 s footprint (B) | Peak through 60 s (B) | Near-capture footprint (B) | PNG delivery (s) | Guard peak RSS (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,327,532,984 | 1,590,546,104 | 1,327,532,984 | 65.86 | 1,522,581,504 | 7.23 |
| Control 2 | 1,312,410,576 | 1,582,894,776 | 1,312,410,576 | 66.32 | 1,503,559,680 | 7.50 |
| Bytecode 1 | 1,342,655,464 | 1,601,867,424 | 1,342,655,464 | 64.85 | 1,525,334,016 | 7.70 |
| Bytecode 2 | 1,326,287,848 | 1,590,595,280 | 1,326,287,848 | 65.07 | 1,521,057,792 | 6.33 |
| Bytecode and parser 1 | 1,311,722,496 | 1,573,408,488 | 1,311,722,496 | 66.16 | 1,503,100,928 | 6.63 |
| Bytecode and parser 2 | 1,325,747,200 | 1,589,137,080 | 1,325,747,200 | 65.08 | 1,518,518,272 | 5.76 |

All six archived visits evaluated and fulfilled 81 modules in LibJS,
and matched the repository content and reference PNG exactly. The
browser, controller and guard exited zero with all PIDs adopted on
the 18-CPU host. Substituting the preceding production files for each
change reproduced the preceding build input digest exactly. Both new
managed builds passed startup smoke and the build guard, with peak
RSS of 7,663,222,784 B and 7,699,038,208 B respectively.

The control, bytecode and combined medians were 1,319,971,780 B,
1,334,471,656 B and **1,318,734,848 B**. The combined median is
1,236,932 B (0.09%) below the control, with overlapping ranges.
The full-page measurements leave the savings uncertain and the
combined archived median 818,734,848 B above the 500 MB target.

A separate foreground-parsing diagnostic on the bytecode build used
`VOX_LIBJS_BACKGROUND_PARSE=0`. It fulfilled 81 modules and matched
the archived content and PNG at 66.33 seconds. It held 1,324,141,448 B
near capture and peaked at 1,577,619,056 B through second 60. Browser,
controller and guard exits were zero with PID adoption. The guard
peaked at 1,503,952,896 B RSS and the host one-minute load was 7.84.

The bytecode and combined builds held 1,450,937,464 B and
1,457,294,432 B near their live captures at 67.96 and 68.88 seconds.
Both signed-out visits fulfilled 73 LibJS modules and rendered
34 rows, 51 commit links, the latest-commit section and the README.
The existing `CSSStyleSheet` and `indexOf` script errors failed both
live audits. The browsers exited zero with both PIDs adopted.
Controller and guard exits were 1. Guard peaks were 1,636,515,840 B
and 1,637,613,568 B respectively.

### Reuse the intrinsic Promise capability executor

`dfb7d7a67` keeps one executor in each realm that uses its own builtin
Promise constructor with an ordinary own data prototype. The builtin
still invokes it through the existing native constructor and call
frames. Each capability gets an independent promise and resolving
pair. Subclasses, custom species, foreign realms and prototype hooks
take the generic path, which creates a callback the constructor can
retain. The resolver functions also reuse the empty name key.

In a guarded preallocation probe, each fresh process constructed and
fulfilled 50,000 capabilities and checked every result. Median
physical-footprint growth was 167,911,568 B before the change and
121,544,800 B after it, a saving of **46,366,768 B (27.6%)**.
Arena usage fell from 154,401,783 to 112,802,550 B. Control
footprint increases were 167,919,760 and 167,903,376 B. Candidate
increases were 121,552,992 and 121,536,608 B. All four runs passed
their guards and used matching source fixtures and the same compiler.

Six focused files passed under preallocation, Boehm and `-gc none`,
including native cache replay, async continuations, custom species,
`withResolvers`, combinators and the host job checkpoint. The
standalone Fetch and browser Promise integration compiles exceeded
the focused and standard build guards. A separate production loopback
fixture exercises their Fetch, FIFO job and resolver behavior.

### Release completed Promise microtask wrappers

`e53ea320f` transfers the browser's one-shot wrapper closure to the
HTML task. The task releases the wrapper after it runs or is
discarded. The underlying caller-supplied job retains its original
ownership.

A guarded standalone preallocation diagnostic ran 100,000 captured
one-shot callbacks and checked each arm's accumulated result. Physical
footprint grew by 12,714,008 B while retaining the wrappers and by
4,014,080 B when releasing them after execution. The diagnostic
corresponds to wrapper lifecycle alone. The standalone HTML
owned-task test exceeded its compile guard, including a split C retry.
A smaller harness compiled against the public HTML task API and passed
under the runtime guard. It verified that discarded steps stay idle,
that a later task stays runnable and that its steps execute once.
The installed browser checks exercise the production microtask path.

### Installed Promise memory comparison

Frozen visits used a fresh profile and HTTP cache, retained OS caches,
LibJS with frontend caching enabled and native compilation disabled,
and the original-origin archive at 1024×768 and 2×. All bundles used managed preallocation
with single-unit C and literal V `-prod`. The physical-footprint
observer sampled the process tree. Near-capture spans four to one
seconds before PNG delivery. The separate guard samples RSS.

| Published commit | Source inputs SHA-256 | Executable SHA-256 |
| --- | --- | --- |
| `5ef069570` | `ffa81712f35d21a6e3561035bcdc2b06036b3b616c195a0d9b445d02ee84e6f9` | `928fec7b8957f622e63a7aa6d28ccafaccba3ec94a5f6fbbce8cf7c21d3984ac` |
| `dfb7d7a67` | `51ec247170030d4e087e58bae8b0d2c7ccd8c0a672401c59463d1fc6d232b921` | `c5de6f103f2e46064f3fe0fc647c316f148e41813d4f2f05a18bd655e7cae0c1` |
| `e53ea320f` | `5cf9f8843a74b8946406fd9c80c21c259fd51516b903c2fdaf5d72e17df0f42d` | `830be30a613d94a704a4a32752b3cf3a2ae3ff17ac9c771e8cb5a30b95fe90c3` |

| Archived trial | 57–60 s footprint (B) | Peak through 60 s (B) | Near capture (B) | PNG delivery (s) | Guard peak RSS (B) | Host load | Audit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Control 1 | 1,318,325,248 | 1,583,075,072 | 1,318,325,248 | 65.56 | 1,512,669,184 | 9.41 | Pass |
| Control 2 | 1,319,160,808 | 1,580,306,128 | 1,319,160,808 | 66.21 | 1,511,686,144 | 8.55 | Pass |
| Executor 1 | 1,310,018,488 | 1,572,785,824 | 1,310,018,488 | 66.35 | 1,505,230,848 | 10.69 | Pass |
| Executor 2 | 1,311,984,592 | 1,579,994,760 | 1,311,984,592 | 66.38 | 1,501,560,832 | 9.70 | Fail |
| Executor diagnostic | 1,322,175,464 | 1,584,565,920 | 1,322,175,464 | 66.15 | 1,509,785,600 | 10.38 | Pass |
| Combined 1 | 1,328,778,216 | 1,587,908,304 | 1,328,778,216 | 65.51 | 1,516,486,656 | 9.41 | Pass |
| Combined 2 | 1,329,712,128 | 1,587,318,480 | 1,329,712,128 | 65.82 | 1,515,028,480 | 8.87 | Pass |

Both candidate bundles passed startup smoke. Build guard peaks were
7,689,830,400 B and 7,687,143,424 B. Substituting each commit's preceding
files reproduced the preceding sealed input digest. The replays pinned
the executable, native libraries and archive manifest
(`6967318760385b54c6abc8159419233f70ba64657e90780baaa7d0172e96b357`).

All seven archived visits fulfilled 81 LibJS modules without opening
an alternate JavaScript engine context. The exact repository content
and PNG checks passed in six visits. Executor trial 2 rendered extra
`editors/` and `vim` path fragments in `folder-row-4` and `folder-row-7`
and differed from the reference in 22,875 of 786,432 pixels. Its
response-body hash multiset matched the passing Executor trial 1. The
separate diagnostic repeat passed. The cause of the difference remains
unresolved. Browser exits were zero and the guard adopted every PID.
Controller and guard exits were 1 for the mismatch and zero otherwise.

Median near-capture footprint rose from 1,318,743,028 B in the two
controls to **1,329,245,172 B** in the two combined trials. That is
10,502,144 B higher (0.80%) and 829,245,172 B above the 500 MB goal.
The executor's original pair has an invalid rendering result, so it
provides no accepted page-level footprint comparison.

The signed-out live visits on the executor and combined builds held
1,492,274,272 B and 1,458,973,792 B at their respective 67.65- and
67.15-second captures. Both fulfilled 73 LibJS modules and rendered
34 rows, 51 commit links, the latest commit and the README. Both
failed the script audit with the existing `CSSStyleSheet` and
`indexOf` errors. Browser exits were zero with PID adoption.
Controller and guard exits were 1, with peaks of 1,666,629,632 B and
1,648,410,624 B RSS.

### Installed loopback Promise checks

Both fixtures ran in fresh browser processes with private profiles,
800×528 document captures and LibJS without native compilation. Both
exercised Fetch, a custom Promise constructor and FIFO microtask order.
Near-capture footprint covers three to one seconds before PNG delivery.
The loopback control was `94ce74b27` with the same sealed source as the
archived control and executable SHA-256
`10a1ba0e108a7861c295c70431a152e0c497d03367d83ae6c3c46b5ab7b47e7c`.

| Loopback fixture | Near capture (B) | PNG delivery (s) | Guard peak RSS (B) | Host load |
| --- | ---: | ---: | ---: | ---: |
| 50,000 constructions, control 1 | 215,517,056 | 5.94 | 331,431,936 | 6.22 |
| 50,000 constructions, control 2 | 215,893,984 | 5.74 | 331,776,000 | 6.19 |
| 50,000 constructions, executor 1 | 169,625,520 | 5.58 | 285,409,280 | 7.67 |
| 50,000 constructions, executor 2 | 169,592,728 | 6.14 | 285,327,360 | 7.54 |
| 50,000 microtasks, executor 1 | 172,360,904 | 12.57 | 309,116,928 | 7.58 |
| 50,000 microtasks, executor 2 | 172,262,600 | 12.11 | 309,231,616 | 10.50 |
| 50,000 microtasks, combined 1 | 170,869,960 | 12.49 | 307,331,072 | 6.09 |
| 50,000 microtasks, combined 2 | 170,820,808 | 12.18 | 307,068,928 | 5.60 |
| 50,000 microtasks, pre-executor diagnostic | 219,186,400 | 12.16 | 356,204,544 | 6.89 |

The construction fixture's median fell from 215,705,520 B to
169,609,124 B, a saving of **46,096,396 B (21.4%)**. All four visits
produced `40:2:3:42:49999:true:ab` and the same PNG
(`1993f2691e4ae708d19a35e594071954929095463cd76f07278ee6483d848770`).
Two earlier controller attempts rejected an incorrect revision pin
before browser launch. The measured visits used the corrected pin.

The serial microtask fixture's median fell from 172,311,752 B to
170,845,384 B after the wrapper ownership change, a saving of
**1,466,368 B (0.85%)** across the two pairs. All five visits including
the pre-executor diagnostic produced `40:2:3:42:true:ab:50000` and the
same PNG (`94199b0243c6badd81fe85d18bac4aba2e7e35fb88e83d260b593c97e5aecaf4`).
Host load was lower in the combined trials. The standalone wrapper
probe isolates the storage change from this variation.

The construction and microtask response-body hashes were respectively
`a21d535b286c637ab932927548ef65547f72e79b64ca9fdabd6d4a47a0748eaa`
and `56cc37d6cf9bb252faf4259b15505a03266d81a8ab8401840144cdbf0db894f3`.
Every visit loaded the same `/value.json` exactly once and produced
zero script diagnostics. The smaller Fetch fixture also passed on all
three builds. Browser, controller and guard exits were zero with PID
adoption in all twelve completed loopback visits.

### Store private LibJS operands without object wrappers

`b678be1a8` stores binding references, `super` references and synchronous
iterator records directly in typed interpreter values. Previously, each
record also needed a JavaScript object, and the two reference kinds
allocated another object-slots record. The private values retain their
payloads through frame copies, continuation suspension and root visits.
Ordinary JavaScript object and value tags keep their existing numbers.

A stand-alone preallocation probe ran 20,000 iterations that combined
array destructuring, an identifier assignment and a `super` read. Each
run returned 60,000. Both control runs increased physical footprint by
58,982,448 B and both candidate runs by 19,283,992 B. The saving was
**39,698,456 B (67.3%)**. Base-arena allocation increased by 58,946,547 B
and 19,266,499 B respectively. The compiler and harness input hashes
matched and all four runs completed under the memory guard. An initial
probe could not compile its Mach and arena declarations. The measurements
use the corrected harness.

Ten focused test files passed under preallocation, Boehm and `-gc none`
with the C backend. They checked destructuring, `super` dispatch, iterator
closing and delegation, native cache replay and async execution. A new
generator test checked the three record types in suspended frames and
resumed after changing the receiver's prototype and forcing a Boehm
collection. FastC crashed when running the generator file. The same
file passed with the production C backend. A targeted FastC reproduction
stopped in realm initialization before running the JavaScript workload. The initial C test matrix
hit the 3 GiB guard while compiling the iterator suite. Comparing the
execution context addresses let that suite and the remaining checks
compile and pass inside the same limit.

#### Installed GitHub replay

All builds used the managed preallocation bundle, single-unit C with
literal V `-prod`, and LibJS with frontend caching on and native compilation
disabled. The candidate startup smoke passed and its build guard peaked
at 7,638,335,488 B RSS. Substituting the preceding source bytes for the
changed production files reproduced the controls' sealed input digest.
The two control rebuilds used identical sealed inputs, resources and native libraries.

The original-origin replay pinned its archive manifest, executable and
native libraries. Fresh private profiles and HTTP caches kept the
1024×768, 2× captures comparable. The OS caches were retained. The
physical-footprint observer sampled the browser process tree. Near-capture
covers four to one seconds before PNG delivery. The guard measured
process-tree RSS separately.

| Published revision | Source inputs SHA-256 | Executable SHA-256 |
| --- | --- | --- |
| `e53ea320f` | `5cf9f8843a74b8946406fd9c80c21c259fd51516b903c2fdaf5d72e17df0f42d` | `830be30a613d94a704a4a32752b3cf3a2ae3ff17ac9c771e8cb5a30b95fe90c3` |
| `43971287a` | `5cf9f8843a74b8946406fd9c80c21c259fd51516b903c2fdaf5d72e17df0f42d` | `e7ce2d24496dafdd6e95490510bdf96c5b4943e053d444004d24addb876501af` |
| `b678be1a8` | `b9fe2daa76045dff0d987e13ca6b57e9bddd8f750589e92c5b0a16681ddba104` | `5c45b4cad76334243639661034e1dc02a820327071e7de12861e1db41e87cb68` |

| Archived trial | 57–60 s footprint (B) | Peak through 60 s (B) | Near capture (B) | PNG delivery (s) | Guard peak RSS (B) | Host load | Audit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| control-1 | 1,323,600,872 | 1,585,925,816 | 1,323,600,872 | 65.68 | 1,513,668,608 | 5.62 | Pass |
| control-2 | 1,315,408,896 | 1,577,848,552 | 1,315,408,896 | 65.81 | 1,505,296,384 | 5.01 | Pass |
| candidate-1 | 1,314,081,744 | 1,576,488,584 | 1,314,081,744 | 65.21 | 1,502,707,712 | 4.53 | Pass |
| candidate-2 | 1,314,933,712 | 1,576,554,144 | 1,314,933,712 | 64.82 | 1,503,576,064 | 3.81 | Pass |

All four archived visits fulfilled 81 LibJS modules, performed 86
background parses and matched the 152 replay requests and their response
hashes. They matched the exact repository audit and reference PNG
(`12675a3ea7b014919543ddb7506d28c5a2a0b587c69b3cd966e3c6382ff1ea45`).
All four browser, controller and guard exits were zero with PID adoption.

Near-capture median dropped from 1,319,504,884 B to **1,314,507,728 B**
(4,997,156 B or 0.38%). The candidate's highest sample was 475,184 B
below the lowest control. Control variation was 8,191,976 B and host
load was lower in the candidate trials. The new median remains
814,507,728 B above the 500 MB target.

A separate control diagnostic disabled speculative document pre-parsing
with `VOX_LIBJS_SCRIPT_PREPARSE=0`. It fulfilled 81 modules, queued 80
background parses and matched the exact repository content, PNG and
requests. It held 1,387,875,376 B near the 65.43-second capture and
peaked at 1,647,890,176 B through second 60. One-minute load was 6.22.
PID adoption passed, browser, controller and guard exits were zero,
and the guard peaked at 1,581,678,592 B RSS.

The candidate's signed-out live visit fulfilled 73 modules and rendered
34 rows, 51 commit links, the latest commit and the README. It held
1,479,593,056 B near its 67.54-second capture and peaked at 1,724,894,976 B
through second 60. The existing `CSSStyleSheet` and `indexOf` errors
failed the script audit. Browser exit was zero with PID adoption.
Controller and guard exits were 1, and peak guard RSS was 1,660,338,176 B.

#### Installed loopback check

The loopback fixture ran the same 20,000 iterations in a fresh windowed
LibJS browser process with native compilation disabled. All visits
rendered `60000` in the 800×528 document, with zero script diagnostics,
identical body and PNG hashes, successful PID adoption and zero exits.
The near-capture window spans three to one seconds before PNG delivery.

| Loopback trial | Near capture (B) | PNG delivery (s) | Guard peak RSS (B) | Host load |
| --- | ---: | ---: | ---: | ---: |
| control-1 | 82,379,904 | 7.71 | 219,185,152 | 7.12 |
| control-2 | 82,281,576 | 8.19 | 218,972,160 | 7.18 |
| candidate-1 | 43,369,576 | 7.66 | 180,846,592 | 4.90 |
| candidate-2 | 42,681,424 | 7.56 | 179,224,576 | 4.53 |

Median physical footprint dropped from 82,330,740 B to **43,025,500 B**
(39,305,240 B or 47.7%). The fixture response SHA-256 was
`dbdcaa8ba1a7152c20bd586f9353ac082f77f3c8c76c04625208beb8588b875e` and
all four captures had the PNG SHA-256
`6c88be9874536012b5c589affebe14cc22ece5773083181f86edc4f29d562416`.

### Generated LibJS code and native template memory

The recent 500 MB LibJS comparisons compiled Vox from V to C and ran
site JavaScript through the LibJS bytecode interpreter. This comparison
also ran LibJS with a private generated-code cache. All visits used
LibJS without initializing the alternate JavaScript engine. The archived
page was served at its original origin from the same sealed archive
(`6967318760385b54c6abc8159419233f70ba64657e90780baaa7d0172e96b357`).
Each run used fresh private profiles and HTTP caches, retained OS caches
and requested a 1024×768 document capture at 2× after 64 seconds.
Near-capture memory is the median sampled process-tree physical footprint
from four to one seconds before PNG delivery. The separate 12 GiB guard
observed process-tree RSS for the native-cache visits.

#### Warmup template allocation

`0c9e2e80b` compiles module function templates using their existing
source and syntax records. Warmup constructs a compilation record for
each template. The ordinary runtime path creates the author-visible
function object, properties and prototype when the program needs them. Both paths validate source ranges and share
the same compiler. Synthetic class fields retain their placeholder key
slot so computed field names still come from the actual invocation.

Both standalone control runs prepared and queued 12,000 templates with
98,156,616 B of physical-footprint growth. Both candidate runs did the
same work with 84,492,360 B of growth, a saving of **13,664,256 B (13.9%)**.
Base arena growth fell from 101,931,053 B to 88,299,085 B. The probes
verified the compiler and harness hashes and exited zero under their
guards. The probes stopped after preparation, before running clang.

Five focused C test files passed under preallocation, Boehm and
`-gc none`. The tests cover lazy module functions, static and computed
class fields, realm-local compilation reuse and native site warmup. A
new generated-code cache test reopened with the compiler disabled and
verified that a later closure kept its own arguments, captured default
value and function length while executing the cached native entry.

#### Installed replay with a partial native cache

The two interpreter controls used `b678be1a8`, executable SHA-256
`5c45b4cad76334243639661034e1dc02a820327071e7de12861e1db41e87cb68`.
The native-cache control used `4f287121f` and executable SHA-256
`fa2331fa971dce4c509c0e0b6bc94e977280bf9a10d7743c003dcdafc3d2c7dd`.
Both had source-input SHA-256
`b9fe2daa76045dff0d987e13ca6b57e9bddd8f750589e92c5b0a16681ddba104`.
The candidate `0c9e2e80b` published single-unit C with literal V `-prod`
in receipt `20261128-023345-f57a3859`. Its source-input SHA-256 was
`7d9d7085b63acfff4551cadbb9629cdea2ddad8d6ffd4486a863af4297ddd248`
and its executable SHA-256 was
`b124b56a522242070f8e1f55c48aa607a2d8b92f42d49be748627d3072cf19da`.
Replacing the candidate's two production source inputs with their prior
bytes reproduced the control source digest. The build and startup smoke
both exited zero. The managed build guard peaked at 7,650,738,176 B RSS.

| Trial | Near capture (B) | PNG delivery (s) | Cache hits / misses | Compiled by exit | Guard peak RSS (B) | Host load | Guard exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| control-1 | 1,314,753,560 | 65.67 | — | — | 1,507,983,360 | 5.41 | 0 |
| control-2 | 1,307,266,024 | 65.21 | — | — | 1,493,401,600 | 5.66 | 0 |
| native-seed | 1,537,790,008 | 65.25 | 0 / 4,267 | 512 | 1,943,994,368 | 10.35 | 0 |
| native-seed-2 | 1,474,203,656 | 66.65 | 0 / 4,265 | 384 | 1,829,912,576 | 7.62 | 125 |
| native-reopen-diagnostic | 1,336,609,792 | 65.93 | 504 / 3,655 | 0 | 1,514,274,816 | 5.65 | 0 |
| native-warm-1 | 1,355,238,400 | 65.49 | 504 / 3,657 | 0 | 1,527,808,000 | 4.88 | 0 |
| native-warm-2 | 1,358,892,104 | 64.91 | 504 / 3,657 | 0 | 1,531,412,480 | 5.78 | 0 |
| candidate-reopen-diagnostic | 1,357,188,048 | 65.41 | 504 / 3,657 | 0 | 1,531,510,784 | 5.90 | 0 |
| candidate-warm-1 | 1,356,598,320 | 64.85 | 504 / 3,657 | 0 | 1,528,692,736 | 4.55 | 0 |
| candidate-warm-2 | 1,351,142,376 | 65.47 | 504 / 3,657 | 0 | 1,524,514,816 | 4.08 | 0 |
| candidate-seed | 1,490,325,488 | 64.97 | 0 / 4,267 | 512 | 1,943,945,216 | 4.45 | 125 |
| candidate-live | 1,493,535,888 | 67.35 | 458 / 3,940 | 0 | 1,672,380,416 | 4.91 | 1 |

The native launches used `--js-engine=libjs` with
`VOX_LIBJS_NATIVE_GENERATED_CODE_CACHE=1`. The first cold seed used
clang and wrote 512 entries across four libraries. Every record,
library hash and exported native symbol was checked. The warm launches
pinned those same files and used `/usr/bin/false` as the compiler with
the lookup index read-only. Cache misses used the interpreter and the
attempted cache fill recorded the disabled compiler's exit. Both
builds reopened the same generated-code ABI.

The execution diagnostics counted 71,007 native entries on the control
and 73,095 on the candidate. The candidate ran 1,933,170 fast native
steps and 780,226 slow steps. Each uninstrumented warm visit recorded
504 hits and 3,657 misses at capture. It prepared four additional
function templates for the attempted cache fill.

The interpreter control median was 1,311,009,792 B. With the partial
native cache, the median moved from 1,357,065,252 B to **1,353,870,348 B**
(3,194,904 B or 0.24%). The ranges overlap and the whole-page difference
remains uncertain. The 500 MB target is 853,870,348 B below the new
warm-cache median.

Every archived visit fulfilled 81 modules, matched the repository audit,
served the same 152 recorded responses and matched reference PNG SHA-256
`12675a3ea7b014919543ddb7506d28c5a2a0b587c69b3cd966e3c6382ff1ea45`.
All browser and controller exits were zero with PID adoption. The
second control seed and the candidate seed each left a compiler process
at shutdown. Their guards returned 125 and cleaned it up. The first
control seed prepared 388 templates and the candidate prepared 516.
Those cold runs supply diagnostic evidence with different amounts of
compiler work. All warm guards exited zero.

The signed-out live diagnostic on the candidate fulfilled 73 modules,
rendered 34 rows and 51 commit links, and included the latest commit
and README. It executed 91,726 native entries with 458 cache hits and
3,940 misses. It held 1,493,535,888 B near capture, at 67.35 seconds.
The existing `CSSStyleSheet` and `indexOf` errors failed the script
audit. The browser exited zero with PID adoption. The controller and
guard exited 1 and the guard peaked at 1,672,380,416 B RSS.

#### Parser allocation diagnostics

A separate trial skipped speculative arrow-parameter parsing for short
lists of plain identifiers. It saved 51,158 B of arena storage while
parsing all 87 distinct archived JavaScript bodies (5,250,749 B). It
matched all 100 upstream AST fixtures. The full diagnostic AST dump
hit the 3 GiB guard after the memory sample. The parser change was
reverted after the small measured saving.

A standalone allocation sampler ran the current parser on the same
verified bodies without an AST dump. It sampled 230.0 MiB of cumulative
base-arena allocations. Secondary expressions accounted for 34.04 MiB,
identifier creation for 20.12 MiB and variable declarations for
14.84 MiB. Copying unescaped text into literal storage accounted for
5.09 MiB. These are allocation samples from an instrumented parser
process. The parser and 3 GiB guard exited zero.

### Reuse receiver environments in LibJS

`d8e106007` lets `this`, `new.target` and synchronous `super` operations
borrow an active function environment. The public environment-returning
API still protects the record from recycling while a caller can retain it.
The six focused C-backend test files passed with preallocation, Boehm
and `-gc none`, including receiver changes across cached native calls,
derived constructors, reentrant `super` operations and exposed environments.

A standalone V `-prod` preallocation probe ran 60,000 calls reading
`this` and 60,000 reading `new.target`. Both builds reopened the same
three generated-code entries with the compiler disabled. Two runs per
build returned 2,520,000 and recorded 120,001 native entries, 900,009
fast steps and 1,140,021 slow steps. The control allocated 120,000
function environments. The candidate allocated two and reused them
119,998 times. Arena growth fell from 50,959,928 to 22,160,416 B, a
saving of **28,799,512 B (56.5%)**. All probe and test guards exited zero.

#### Installed GitHub replay

The same 64-second original-origin archive protocol used fresh profiles
and HTTP caches, retained OS caches, the 1024×768 viewport at 2× and
the PNG reference above. The warm launches pinned 384 generated-code
records and three verified native libraries with the same ABI. They
resolved 381 native entries from disk, while misses executed in the
LibJS interpreter. Every visit selected LibJS and left JavaScriptCore
uninitialized. A separate diagnostic enabled execution counters.

Both control builds had source-input SHA-256 `7d9d7085b63acfff4551cadbb9629cdea2ddad8d6ffd4486a863af4297ddd248`.
Control 1 used `0c9e2e80b` with executable SHA-256 `b124b56a522242070f8e1f55c48aa607a2d8b92f42d49be748627d3072cf19da`.
Controls 2 and 3 used `d532afe0a` with executable SHA-256 `f7a8008b3491576bf15fc04bafd683e86c814792553972c5c70b699cc5f0bcff`.
Candidate receipt `20261128-025839-ed245e7a` used source-input SHA-256 `3563aac7ff91fc85cc329ddc77f67af254b89793139362064f356b052538b20d`
and executable SHA-256 `66c86843ce1da692ab75a400a9ca0ce6432cbe375f1dd7c4d34cfaf9af66faf2`.
All used single-unit C and literal V `-prod`. The generated C comparison
found the intended lookup changes and a renamed compiler-generated
favicon symbol. The native libraries and other pinned runtime inputs
matched. Candidate startup smoke and the build guard exited zero.
The build guard peaked at 7,671,103,488 B RSS.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard RSS peak (B) | One-minute load | Audit |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| Control 1 | 1,341,574,144 | 1,594,543,800 | 66.47 | 1,525,661,696 | 6.87 | Pass |
| Control 2 | 1,341,901,824 | 1,598,426,808 | 66.99 | 1,529,872,384 | 6.86 | Pass |
| Control 3 | 1,344,572,392 | 1,595,199,136 | 66.70 | 1,530,904,576 | 8.52 | Pass |
| Control diagnostic | 1,337,691,136 | 1,586,548,480 | 66.29 | 1,518,944,256 | 6.36 | Pass |
| Candidate 1 | 1,315,621,840 | 1,566,428,856 | 66.97 | 1,504,722,944 | 5.81 | Pass |
| Candidate 2 | 1,318,357,992 | 1,569,033,888 | 66.30 | 1,502,412,800 | 4.70 | Extra commit link |
| Candidate diagnostic | 1,325,370,392 | 1,572,867,792 | 66.13 | 1,502,445,568 | 4.29 | Pass |
| Candidate 3 | 1,312,115,664 | 1,561,104,056 | 66.09 | 1,492,959,232 | 4.46 | Pass |

These archived visits fulfilled 81 modules and replayed the same
150 archived responses and two unmatched requests. Browser exits and
PID adoption passed. Candidate 2 added a commit link to `folder-row-5`
and differed in 1,387 pixels. Its controller and guard exited 1.
The other listed visits exited zero and matched the exact reference.
The first seed attempt stopped before browser launch on a reference-file
identity error. The second seeded the 384 records and held
1,478,037,488 B near capture. It matched the PNG and the content audit,
then failed the initial request-count assertion, which counted only
archived responses against the total. Its guard exited 125 after
cleaning up a remaining compiler. The seed files were validated
independently before warm reuse.

The two exact uninstrumented candidate captures had a median of
**1,313,868,752 B**, 29,368,356 B (2.19%) below the median of controls
2 and 3 on the same control executable. The warm captures used the
same 381 cache hits and recorded 3,791 to 3,794 misses. Candidate
launches had lower host load. The second candidate's content failure
leaves the full cohort inconclusive. The exact-capture median is still
813,868,752 B above the 500 MB target.

The control diagnostic recorded 58,896 native entries and 168,217
function environment allocations. The candidate diagnostic recorded
60,116 native entries and 61,671 allocations. The two diagnostics
executed different numbers of callbacks. The allocation counts and the
standalone probe identify the path that saved memory.

The signed-out live diagnostic used 1,342,884,912 B near capture at
69.42 seconds, recorded 67,999 native entries, and fulfilled 73 modules.
It included 34 rows, 51 commit links, the latest commit and README.
The existing `CSSStyleSheet` and `indexOf` errors failed the script
audit. The browser exited zero with PID adoption and the controller
and guard exited 1. The guard peaked at 1,520,844,800 B RSS.

### Reuse parked LibJS frames across compatible calls

`3748d3a66` reuses a parked frame for its own executable when the
allocated capacity can hold the current frame. The current logical
value count sets the stack charge. Another executable that maps to
the same slot can reuse the buffer within the existing 25% spare-capacity
bound. Both paths reset the active layout and preserve the existing
constant and environment lifetime checks.

The parked frame, context reuse and context initialization test
files passed with the C backend under preallocation, Boehm and
`-gc none`. Four additional preallocation files passed for stack
limits, generator suspension, native frames and escaping call
environments. The initial experiment searched all parked slots on
a pool miss. It displaced other hot bodies and reduced same-body
hits in the rotating-function test. The committed version borrows
only from the current slot.

A separate allocation profile of the control used verified sealed
C inputs with clang `-O1` and LTO disabled. It ran with the pinned
native cache, executed 60,091 native entries and matched the archived
PNG and content. The allocator sampled 911.2 MiB of cumulative
base-arena allocation at 8 KiB intervals. Execution context creation
accounted for 81.92 MiB. Of that, 78.88 MiB came through ordinary
function frames allocated from the reuse pool. ECMAScript function
creation accounted for a separate 76.80 MiB at its own allocation
site. The first profile attempt lacked the packaged Intl data and
failed the archive audit with controller and guard exits 1. The
corrected profile referenced the canonical resources and passed all
checks, including browser exit, guard exit and PID adoption.

The uninstrumented launches used the same archive, fresh private
profiles and HTTP caches, native replay without a compiler, and a
1024×768 document at 2× after 64 seconds. The cold seed published
384 records in three verified libraries. Its browser and controller
exited zero, while the guard exited 125 after cleaning up a remaining
compiler. Each warm visit hit the same 381 compiled records.

Control source-input SHA-256 was
`3563aac7ff91fc85cc329ddc77f67af254b89793139362064f356b052538b20d`.
Controls 1 and 2 used `d8e106007` with executable SHA-256
`66c86843ce1da692ab75a400a9ca0ce6432cbe375f1dd7c4d34cfaf9af66faf2`.
Control 3 used `8bc8d0bdf` with executable SHA-256
`0c7e561bc8831247b8c49be2dff65c6d7574b3a277a261876bc6ffb0aab907c7`.
The candidate published as `20261128-032920-181ae6e1`, source-input
SHA-256 `4830a25fbc518f567c3a2de0cfe5a7d4659d3e907d922bc940dde4f2c93205f6`
and executable SHA-256
`1a23da0c8441182b338e4ca339980d99a60e71dbf9b86760063fc5cc6a535bda`.
The single-unit C `-prod` build and startup checks exited zero.
Its build guard peaked at 7,686,160,384 B RSS. Generated C differed
in the frame allocation helpers and in a generated favicon symbol.
Other pinned runtime files matched.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard RSS peak (B) | One-minute load | Audit |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| Control 1 | 1,314,147,280 | 1,563,397,816 | 66.62 | 1,501,249,536 | 6.62 | Pass |
| Control 2 | 1,314,311,120 | 1,565,396,640 | 66.65 | 1,492,156,416 | 7.61 | Pass |
| Control 3 | 1,317,161,984 | 1,565,970,152 | 66.48 | 1,499,693,056 | 7.12 | Pass |
| Candidate 1 | 1,355,500,544 | 1,572,932,608 | 65.90 | 1,498,972,160 | 6.65 | Focus pixel difference |
| Candidate 2 | 1,321,176,040 | 1,564,430,008 | 66.07 | 1,497,104,384 | 4.95 | Pass |
| Candidate diagnostic | 1,320,012,776 | 1,565,101,704 | 65.78 | 1,496,694,784 | 3.75 | Pass |

All six completed the same 152 requests and fulfilled 81 modules in
LibJS. The browser exited zero with PID adoption in every trial.
Candidate 1 had an extra focus-visible line, differing in 949 pixels.
Its controller and guard exited 1. All other controllers and guards
exited zero. The candidate diagnostic recorded 60,445 native entries.
The pixel-exact candidate was 6,946,840 B above the two-run median on
the control executable. The experiment provided no verified memory
saving, and `2d4871b16` reverted the frame changes.

### Keep freshly decoded LibJS strings

`d1ef05cd8` gives a new LibJS string the code-unit buffer from its
UTF-8 decode. Singleton and short-string caches still share the same
values. Collecting builds keep the compact copy when multibyte input
would otherwise leave unused capacity in the decoded buffer.

A guarded, same-executable preallocation probe called a host UTF-8
decoder 40,000 times from compiled JavaScript. The control used the
old decode-and-copy path, and the candidate used the production
string decoder. Each reopened two identical verified cache entries
with the compiler disabled, returned 20,480,000, and ran 40,001
native entries, 360,008 fast steps and 560,014 slow steps. Two runs
per arm reduced arena growth from 100,543,853 to **58,303,856 B**,
a saving of **42,239,997 B (42.0%)**. All probe guards exited zero.

The short-string cache, UTF-16 conversion and ASCII storage test
files passed with the C backend in preallocation, Boehm and
`-gc none`. The new test bounds fresh string storage and checks
independence from mutable caller bytes. Three additional
preallocation files passed for malformed UTF-8, byte boundaries
and generated string handling.

The rollback-only build attempt rejected a source change before C
compilation. The worker then published both the rollback and string
change in receipt `20261128-034344-1a262029`, source-input SHA-256
`69f45aceab454614007069985f8c28a7cd7dd75417e812e2f80d73bd1c4e783f`
and executable SHA-256
`fc14e3125c4083886f0f1bb876a46d521911277a5d6d931c81311a0a32e70ec8`.
The single-unit C `-prod` build and smoke checks exited zero, and
the build guard reached 7,658,012,672 B RSS. The emitted C showed
the rollback and string decoder changes, plus a renamed generated
favicon symbol. The controls and candidate used matching pinned
native libraries and runtime inputs.

| String build trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard RSS peak (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Warm 1 | 1,310,723,024 | 1,555,074,696 | 66.27 | 1,484,800,000 | 4.90 |
| Warm 2 | 1,319,439,336 | 1,568,181,968 | 66.22 | 1,501,216,768 | 8.10 |
| Native execution diagnostic | 1,317,882,856 | 1,565,445,840 | 66.32 | 1,497,415,680 | 7.01 |

Both warm trials evaluated and fulfilled 81 LibJS modules, served
the same 152 requests, hit 381 generated-code cache records and
matched the reference pixels and complete repository content.
Browser, controller and guard exits were zero with PID adoption.
The diagnostic passed the same checks and recorded 59,216 native
entries, 1,058,215 fast steps and 591,162 slow steps.
The control median was 1,314,229,200 B and the string build median
was **1,315,081,180 B**. The ranges overlap and the page-level memory
saving remains unverified. The archived median is 815,081,180 B
above the 500 MB goal.

### Share LibJS register metadata across closures

`c9c628e0f` stores the parameter and var register layout on the compiled
body. Sibling closures share the body and its call plan while keeping
their individual environments. Lexical registers remain represented
by the compiler's full slot layout, and the call plan rebuilds when
the compiled body's binding metadata changes.

A guarded layout check compiled the relevant declarations from the two
production C outputs. The ECMAScript function record shrank from 248
to **200 bytes**, and its realm cache entry shrank from 104 to 56 bytes.
Each removed field was a 48-byte array header. The compiled body retains
one header for the shared bindings.

Four focused C-backend test files passed under preallocation, Boehm
and `-gc none`. Three more preallocation files covered async execution,
source ownership and compiled module templates. The first call-plan test
attempt failed to compile because the test tried to mutate an immutable
reference. The corrected test creates a replacement body and verifies
that its new plan leaves the original plan intact.

#### Production bundle and closure fixture

The control used `d1ef05cd8`, source-input SHA-256
`69f45aceab454614007069985f8c28a7cd7dd75417e812e2f80d73bd1c4e783f`
and executable SHA-256
`fc14e3125c4083886f0f1bb876a46d521911277a5d6d931c81311a0a32e70ec8`.
The candidate published as `20261128-040152-3b9bac4a`, source-input
SHA-256 `d38185e48dd266220625b190c56cd9ad388e21318dced56673a94ed02e91c239`
and executable SHA-256
`c3bc1b81c39fffb6dd86b36fd2a6b8b7a7a1fc2fc643c12e38dc22813961a791`.
Both used single-unit C with literal V `-prod` and preallocation.
Candidate build and startup smoke exited zero, with 7,654,260,736 B
peak build-guard RSS.

A loopback document retained 100,000 arrow closures, then checked
captures from the first, middle and last closures. The response body
SHA-256 was `ac4edf88184d036935fb4bdce5089e5d7e22074ef30393afb2a7540d6f6880dd`.
Fresh profiles and HTTP caches, retained OS caches, a 1024×768
viewport at 2× and a 12-second capture delay applied to all visits.
The warm launches pinned the same generated code and disabled the
compiler. Each hit four records with zero misses. All captures
rendered `100000:42:50000:100000` with the same PNG SHA-256
`79556407b60a42c7b6dc059e6f5d280ea066d6bc29ca0a954ad30edcb4ab0ad9`.

| Closure fixture trial | Near capture (B) | Observed peak (B) | PNG delivery (s) | Guard RSS peak (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 188,368,072 | 214,550,400 | 12.94 | 326,959,104 | 8.64 |
| Control 2 | 188,302,560 | 214,566,856 | 12.96 | 326,893,568 | 8.79 |
| Candidate 1 | 184,026,336 | 210,257,864 | 13.07 | 320,372,736 | 8.83 |
| Candidate 2 | 183,829,728 | 210,012,080 | 12.93 | 322,240,512 | 9.33 |

The uninstrumented near-capture median fell from 188,335,316 to
**183,928,032 B**, a saving of **4,407,284 B (2.34%)**. The warm
browser, controller and guard exits were zero with PID adoption.
The separate control and candidate diagnostics each counted
100,006 native entries. The first control diagnostic exited 1
because its controller expected 100,004 entries. Its capture and
content checks passed. The corrected diagnostic passed with the
same 100,006 observed entries as the first.
Both closure diagnostics ran 1,200,034 fast steps and 1,000,034 slow
steps.

#### Archived GitHub replay

The exact original-origin archive and document reference above were
used with fresh profiles and HTTP caches, the 64-second capture delay
and the same 1024×768 viewport at 2×. The seed published 384 native
records in three libraries. The browser and controller exited zero.
The guard exited 125 after cleaning up a remaining compiler. Every
warm launch pinned the seed files, kept the compiler disabled and
hit the same 381 generated-code records. LibJS interpreted the misses.

| Archived trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard RSS peak (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,318,570,984 | 1,566,953,120 | 66.47 | 1,497,546,752 | 7.59 |
| Control 2 | 1,323,977,728 | 1,572,376,296 | 66.28 | 1,504,509,952 | 6.20 |
| Control diagnostic | 1,318,816,744 | 1,573,899,912 | 66.57 | 1,502,494,720 | 10.74 |
| Candidate 1 | 1,305,578,520 | 1,553,911,528 | 66.42 | 1,485,373,440 | 9.94 |
| Candidate 2 | 1,311,411,200 | 1,555,549,880 | 65.98 | 1,486,700,544 | 6.60 |
| Candidate diagnostic | 1,314,261,992 | 1,564,872,400 | 66.32 | 1,496,334,336 | 6.14 |

All six warm visits matched the reference PNG and complete content
audit, fulfilled 81 LibJS modules, and made the same 152 requests.
The browser, controller and guard exited zero with PID adoption.
Pinned runtime dependencies matched. The diagnostics recorded 60,075
native entries on the control and 59,147 on the candidate.

The uninstrumented near-capture median fell from 1,321,274,356 to
**1,308,494,860 B**, a saving of **12,779,496 B (0.97%)**. Both
candidate measurements were lower than both controls. This archived
cohort leaves 808,494,860 B to reach the 500 MB target.

### Compact script and module references

`c4738f67c` stores one defining script or module reference in each
LibJS closure and execution context. The emitted production C layout
shrinks `ScriptOrModule` from 48 to 24 bytes, `ECMAScriptFunction`
from 200 to 176 bytes, and `ExecutionContext` from 480 to 456 bytes.
The typed accessors check the tag before reading the payload.

Five focused C test files passed under preallocation with arena
poisoning, Boehm, and `-gc none`. They cover frame copying and roots,
import metadata, dynamic imports, async and generator suspension,
and compiled module templates. The separate browser source test hit
the 12 GiB C build guard, and the FastC check failed compiling its
generated fixed-array code. The current V rejects `-old-compiler`.
The managed production browser build and its startup smoke passed,
with 7,670,743,040 B peak build-guard RSS.

The control executable SHA-256 was
`c3bc1b81c39fffb6dd86b36fd2a6b8b7a7a1fc2fc643c12e38dc22813961a791`.
Candidate receipt `20261128-042500-34c11615` verified
`c4738f67c` at publication with source-input SHA-256
`8cc6982dfa690374a776f190b3fc9f8b766c2e2fea18f97635b474300133f90e`
and executable SHA-256
`155133078165c383ca94fd5d412127ad3d73d99bf01b4e463636fd95c7553f9f`.
Both used single-unit C with literal V `-prod` and preallocation.
Warm visits used fresh processes, private profiles and HTTP caches,
retained OS caches, identical native dependencies, and the same
read-only native cache with the compiler disabled. The physical
footprint is the median of process-tree samples 4 to 1 seconds
before PNG delivery. The separate guard sampled RSS and verified PID
adoption. All tabulated browser, controller and guard exits were zero.

| Fixture and trial | Near capture (B) | Peak (B) | PNG delivery (s) | Guard RSS peak (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Closures control 1 | 183,813,320 | 209,979,312 | 12.96 | 324,091,904 | 10.19 |
| Closures control 2 | 183,846,112 | 210,061,256 | 12.97 | 324,321,280 | 9.48 |
| Closures candidate 1 | 180,913,352 | 207,259,544 | 13.05 | 321,929,216 | 8.44 |
| Closures candidate 2 | 180,798,688 | 206,948,320 | 12.92 | 320,536,576 | 8.18 |
| GitHub control 2 | 1,313,541,096 | 1,567,559,400 | 66.72 | 1,497,825,280 | 11.38 |
| GitHub control 3 | 1,302,285,264 | 1,554,796,216 | 66.75 | 1,487,929,344 | 17.63 |
| GitHub candidate 1 | 1,311,738,904 | 1,556,909,824 | 66.48 | 1,488,879,616 | 6.82 |
| GitHub candidate 2 | 1,312,836,608 | 1,570,016,976 | 66.64 | 1,500,119,040 | 6.94 |

The closure fixture used the same 100,000 retained closures and
exact output above. Its peak window ended at second 8. The median
fell from 183,829,716 to 180,856,020 B, a saving of **2,973,696 B
(1.62%)**. Every warm visit hit four native records with zero
misses, and the separate diagnostics each executed 100,006 native
entries with the same fast and slow step counts.

GitHub used the same sealed archive and reference PNG, a 1024×768
viewport at 2×, a 64-second capture delay, and a peak window through
second 60. The warm visits matched the full repository audit and
exact PNG, fulfilled all 81 LibJS modules, and replayed the same
152 requests. Each hit 381 compiled cache entries out of 384 seeded
records. LibJS interpreted the 3,791 to 3,793 cache misses, and the
runtime audit showed JavaScriptCore never initialized. Separate
diagnostics recorded 59,314 control and 61,537 candidate native entries.

The cold GitHub seed produced three verified libraries. Its browser
exited zero. A controller request-list comparison failed after
capture, and the guard exited 125 while cleaning up the remaining
compiler. GitHub control 1 passed the pixel, content and replay
checks at 1,323,666,408 B near capture. Its browser exited zero.
The controller and guard exited 1 because the controller used the
wrong cache counter name. The table includes the two subsequent
clean controls. All warm visits replayed the exact seeded files.

The GitHub median moved from 1,307,913,180 to **1,312,287,756 B**,
an increase of 4,374,576 B (0.33%). The ranges overlapped and the
control visits ran at higher host load. The measured footprint
saving applies to the closure fixture. The archived GitHub result
leaves 812,287,756 B to reach the 500 MB target.

### Allocate function prototypes on first use

`9729e200a` defers the default prototype of an ordinary constructor
or generator until code needs its value. The function retains an own
data property in the original key order. A direct assignment can
replace it before allocation. Reading or constructing through the
property creates the same per-function object with its original
attributes and prototype links. On arm64 the state fits in the existing
40-byte `OwnProperty` record. Each unused ordinary prototype avoids
a 352-byte object and its constructor property backing storage.

The focused C suites covered own and inherited reads, property
replacement, reflection, constructor identity, generators, and
compiled module templates. The new suite passed in eager and
deferred modes with arena poisoning and in deferred mode with
Boehm and `-gc none`. Property descriptor, property mutation,
prototype reflection and constructor tests initially hit the 3 GiB
guard during compilation. All four passed after separating
compilation from execution and keeping the 3 GiB runtime guard.
The production build and startup smoke exited zero, with
7,684,702,208 B peak build-guard RSS.

Both modes used the single-unit C `-prod` preallocated executable
from receipt `20261128-044233-faa8d9d3`, verified at
`9729e200a`. Its source-input and executable SHA-256 values were
`1d925420299df6d0ff0e5da21d29186959dd6bf53c00f67f93bbeba8d5683885`
and `6ef5570647f581a57bce2478a878987d943ce2e4041b2547977bcbe3764dbf6b`.
The eager control set `VOX_LIBJS_EAGER_FUNCTION_PROTOTYPES=1`.
Trials used fresh processes, private profiles and HTTP caches,
retained OS caches, and the same read-only compiled cache for
each fixture. The pair order was eager/deferred, then deferred/eager.
The physical footprint sums the sampled process tree, with each
near-capture value taking the median 4 to 1 seconds before PNG delivery.

#### Archived GitHub

The sealed archive and reference PNG were the same as above.
Each visit used a 1024×768 viewport at 2× and a 64-second capture
delay. Every warm visit matched the full repository content and
exact PNG, fulfilled 81 LibJS modules, and replayed the same 152
requests. The one-library seed supplied 128 compiled records. Each
warm visit hit all 128 and used the LibJS interpreter for the
4,057–4,059 misses. The runtime audit showed JavaScriptCore never
initialized. The seed's browser and controller exited zero. Its
guard exited 125 after cleaning up a remaining compiler. All warm
browsers, controllers and guards exited zero with PID adoption.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard RSS peak (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Eager 1 | 1,307,626,496 | 1,560,121,016 | 66.05 | 1,489,076,224 | 6.96 |
| Deferred 1 | 1,282,640,824 | 1,539,395,256 | 66.97 | 1,465,581,568 | 5.73 |
| Deferred 2 | 1,285,491,688 | 1,544,818,336 | 66.63 | 1,467,432,960 | 7.76 |
| Eager 2 | 1,302,940,648 | 1,556,385,464 | 66.16 | 1,485,340,672 | 6.33 |

The median fell from 1,305,283,572 to **1,284,066,256 B**, a
saving of **21,217,316 B (1.63%)**. Both deferred visits were below
both eager visits. Separate diagnostics executed 19,162 native
LibJS entries with eager allocation and 19,032 with deferred
allocation. The archived result leaves 784,066,256 B to reach the
500 MB target.

#### Constructible closure fixture

The loopback document retained 100,000 ordinary function closures.
It checked captures from the first, middle and last closures
without using their `prototype` properties. The response SHA-256 was
`689c2ce958ab74e79e09d234398e1112e4f3ff6225562766bae232b66d289bcd`.
A 12-second capture delay and the same viewport and scale applied
to every visit. All captures showed `100000:42:50000:100000` and
matched the closure reference PNG above. The peak window ran from
launch through PNG delivery.

| Trial | Near capture (B) | Peak (B) | PNG delivery (s) | Guard RSS peak (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Eager 1 | 228,558,048 | 254,805,960 | 12.89 | 367,296,512 | 6.79 |
| Deferred 1 | 186,156,256 | 211,601,304 | 12.88 | 324,059,136 | 6.56 |
| Deferred 2 | 185,550,048 | 211,748,760 | 12.96 | 324,894,720 | 8.15 |
| Eager 2 | 228,607,200 | 254,789,576 | 12.85 | 367,050,752 | 7.52 |

The median fell from 228,582,624 to **185,853,152 B**, a
saving of **42,729,472 B (18.69%)**. Each warm visit hit four
native records with zero misses. Both diagnostics executed
100,006 native entries with identical fast and slow step counts.
The seed, warm visits and diagnostics passed browser, controller
and guard exits with PID adoption.

### Error stack frame reuse experiment

`4bed9446d` took JavaScript error snapshots without exposing live
execution contexts. It copied function names and source locations
directly into the error record. The separate public VM stack API
continued to preserve frames that callers could retain. Both benchmark
modes used the new snapshot construction. The control set
`VOX_LIBJS_EXPOSE_ERROR_STACK_CONTEXTS=1` to preserve the old frame
exposure behavior.

The new regression suite passed under preallocation with arena
poisoning, Boehm, and `-gc none`. It checked the original stack
after 192 additional captures and verified frame reuse. The exposed
control also passed. Context reuse, retained native call frames,
error intrinsics, and execution-budget checks passed. The error
intrinsics build initially hit the 3 GiB guard and passed after
separating compilation from the capped runtime.

Receipt `20261128-050601-fc91da3f` used single-unit C with literal
V `-prod` and preallocation. Its build and startup smoke exited zero.
The build guard peaked at 7,658,520,576 B RSS. The receipt recorded
`4bed9446d` after build with the same source-input SHA-256 as the
sealed compilation,
`2493470e55aacb8a1c729e00c02155b2fbe4eca9befec24679ae9270bdceb74c`.
The executable SHA-256 was
`b2fcec0989f6a914d82b9cc57448f7f8ee8326ef177e27ec3691aa94415800d3`.
Each pair used the same executable, identical native dependencies,
the same read-only generated-code cache, a fresh process, profile
and HTTP cache, and retained OS caches. The near-capture statistic
is the process-tree median from 4 to 1 seconds before PNG delivery.

#### Archived GitHub

All visits matched the 1024×768 reference PNG at 2× after the
64-second capture delay, passed the full repository content audit,
fulfilled all 81 modules in LibJS, and replayed the same 152
requests. The seed compiled 256 records into two libraries. Its
browser and controller exited zero. Its guard exited 125 after
cleaning up a remaining compiler. Warm visits hit all 256 compiled
records and interpreted 3,917–3,919 misses in LibJS. The script
audit showed JavaScriptCore never initialized. All six warm and
diagnostic browsers, controllers and guards exited zero with PID
adoption.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard RSS peak (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Exposed 1 | 1,280,052,200 | 1,529,450,144 | 66.04 | 1,455,915,008 | 4.47 |
| Reused 1 | 1,301,138,384 | 1,555,205,792 | 65.81 | 1,485,209,600 | 4.99 |
| Reused 2 | 1,305,791,464 | 1,553,993,424 | 65.77 | 1,483,784,192 | 4.22 |
| Exposed 2 | 1,280,904,144 | 1,527,566,008 | 66.19 | 1,458,634,752 | 7.60 |
| Exposed diagnostic | 1,289,227,216 | 1,545,850,528 | 66.10 | 1,472,774,144 | 5.96 |
| Reused diagnostic | 1,281,985,488 | 1,536,282,272 | 65.94 | 1,466,957,824 | 5.38 |

The uninstrumented median rose from 1,280,478,172 to
**1,303,464,924 B**, a regression of **22,986,752 B (1.80%)**.
Both reuse runs exceeded both exposed runs. The separate diagnostics
executed 30,414 exposed and 29,935 reused native entries. The
diagnostic footprints moved in the opposite direction. Their
counters recorded 61,507 and 59,420 function environment allocations
respectively.

#### Repeated error capture

The loopback fixture created 50,000 errors and checked the first
stack after the remaining calls returned. Its response SHA-256 was
`eaf118332b1f11a81869a144d0f2aab6c0d61f102536f01000447bc68db973cb`.
All visits captured the expected `50000:saved:true` output at
1024×768 and 2× with a 12-second delay. Every PNG matched the
seed's SHA-256
`dfb521ea4372d17e38596009bbf0296f88a7bb97a513c7132d71ade985d1a801`.
The peak window ran from launch through PNG delivery. The browser,
controller and guard exited zero with PID adoption on every visit.

| Trial | Near capture (B) | Peak (B) | PNG delivery (s) | Guard RSS peak (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Exposed 1 | 219,890,912 | 246,024,088 | 12.84 | 358,891,520 | 4.19 |
| Reused 1 | 149,423,280 | 175,540,096 | 12.81 | 288,555,008 | 4.00 |
| Reused 2 | 149,603,504 | 175,818,672 | 12.84 | 288,571,392 | 6.59 |
| Exposed 2 | 219,874,528 | 246,073,264 | 12.84 | 358,875,136 | 6.03 |

The fixture median fell from 219,882,720 to **149,513,392 B**,
a saving of **70,369,328 B (32.00%)**. All warm visits hit the
three compiled records with zero misses. Each diagnostic executed
50,003 native entries. The control allocated 50,000 function
environments. The reuse path allocated one and reused it for
the following 49,999 calls.

`be6dc15` reverted the experiment after the GitHub regression.
The affected files match `730187183` exactly. The context reuse,
native call frame and execution-budget suites passed on the restored
source. A supplementary rebuild of the error intrinsics suite was
interrupted during compilation. The revert requested a managed
production rebuild.

### Allocate uncommon LibJS object slots on demand

`a0b0ed918` moves proxy, mapped arguments, generator, boxed string and
array iterator payload pointers to a record that their factories allocate
in the object's arena. Ordinary objects and ordinary functions share the
empty record. Clang's ARM64 layouts from the two sealed C inputs put
`Object` at 352 B before and 280 B after. A populated side record uses 80 B.

Focused C-backend checks passed with preallocation and arena poisoning for
object creation, proxies, arguments, generators, boxed strings, typed array
iterators and compiled property, index and length reads. Object creation
and generator checks passed under Boehm, and object creation also passed
under `-gc none`. The initial string and iterator compilations reached the
3 GiB guard. Separate compilations under 12 GiB and runtime checks under
3 GiB passed. The current V compiler also matched all 100 upstream AST
fixtures in the guarded corpus run.

The control was managed C `-prod` with preallocation at receipt
`20261128-052644-d57b99f9`. Its executable SHA-256 was
`f4161e5ebd8bb5cdd7f02b8c330e8884ac6bac13e774d0c59915b9366b038296`,
with source-input digest
`1d925420299df6d0ff0e5da21d29186959dd6bf53c00f67f93bbeba8d5683885`.
The candidate input digest was
`5e24b7e9a05aa4775225afe95db8863f02278bbd56da1370b0dfc03d0979ab36`.
The first candidate build, receipt `20261128-053745-f9d19d58`, compiled
and passed startup smoke. It ran out of disk space while writing the
publication receipt. Its signed staged bundle, executable SHA-256
`e5e685be681e2548ad60313fac947cec5e649c25fdb1eab4fa5b37fc5f51ac7d`,
supplied candidate seed records. The managed worker retried after space
became available.

The object layout changes the cache ABI. The first GitHub seed in each
build produced 128 compiled records, but sorting the ABI-specific keys
selected different function bodies. The candidate's exact-batch check
exited 1 following a successful render and module audit. The guard
exited 125 while cleaning up a remaining compiler. The warm comparisons
below keep both ABI-specific key sets and recompile the five common
generated C bodies in a common order, changing only entry symbol names.
The two rebuilt libraries were each 34,904 B. The original 128-record
batches provide a separate diagnostic.

Every warm run started a fresh process, profile and HTTP cache. OS
caches were retained. The browsers used identical runtime dependencies
apart from the executable. The launch set `--js-engine=libjs` and
`--enable-javascript`, and the runtime audit verified LibJS with
JavaScriptCore uninitialized. Warm runs read precompiled cache files and directed missing-code
compile attempts to `/usr/bin/false`. The cache files stayed unchanged. The process-tree physical footprint is the
median from 4 to 1 seconds before PNG delivery. The separate diagnostic
runs count entries into generated native code.

The retry published the candidate in receipt
`20261128-055003-2ee2e92e` with executable SHA-256
`f1baf4d6833b65b603aaa01593043237b7596e51f1fc5120eaf01ee38522216d`.
The C `-prod` preallocation build and startup smoke exited zero.
The build guard peaked at 7,655,014,400 B RSS. All warm candidate
and diagnostic visits used the published executable.

#### Matched GitHub replay

The original-origin archive served the same 152 requests, including
150 archived responses. All visits passed the full repository content
audit, fulfilled 81 LibJS modules and matched the same 1024×768
document PNG at 2× after the 64-second capture delay. Peak footprint
covers the first 60 seconds. Browser, controller and guard exits
were zero with successful PID adoption.

| Trial | Near capture (B) | Peak (B) | PNG delivery (s) | Guard RSS peak (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,293,323,240 | 1,537,478,352 | 66.35 | 1,466,744,832 | 7.23 |
| Control 2 | 1,297,730,488 | 1,547,570,800 | 66.40 | 1,472,544,768 | 5.85 |
| Control diag | 1,294,044,136 | 1,536,397,008 | 66.18 | 1,464,778,752 | 5.53 |
| Candidate 1 | 1,280,838,608 | 1,521,340,040 | 66.03 | 1,451,261,952 | 5.43 |
| Candidate 2 | 1,276,087,200 | 1,523,355,272 | 66.69 | 1,449,443,328 | 4.46 |
| Candidate diag | 1,287,211,960 | 1,529,220,744 | 65.80 | 1,457,979,392 | 3.64 |

The near-capture median fell from 1,295,526,864 B to
**1,278,462,904 B**, a savings of **17,063,960 B (1.32%)**. The two
warm visits for each build hit all five compiled functions, with 4,261
and 4,260 LibJS interpreter misses. Both diagnostics
observed 107 native entries, 2,832 native fast steps and 2,742 native
slow steps. The control ran first, while the managed build was in progress.
Host load was higher during those visits.
The measured footprint remains 778,462,904 B above 500 MB.

The archive manifest SHA-256 was
`6967318760385b54c6abc8159419233f70ba64657e90780baaa7d0172e96b357`.
The document PNG SHA-256 was
`12675a3ea7b014919543ddb7506d28c5a2a0b587c69b3cd966e3c6382ff1ea45`.
The shared generated C SHA-256 was
`b2676628fe1f60f2b64f45afe0ade110af3c2dc0ee53f0eda43626aa04e7bf5c`.

#### Constructible closure fixture

The loopback fixture creates and retains 100,000 ordinary constructible
closures and calls three of them. Each visit rendered
`100000:42:50000:100000` and the exact reference PNG. All four generated
bodies matched and were relinked in the same order. The peak covers
launch through PNG delivery. All six browser, controller and guard
exits were zero with PID adoption.

| Trial | Near capture (B) | Peak (B) | PNG delivery (s) | Guard RSS peak (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 185,369,824 | 211,683,248 | 13.09 | 325,533,696 | 5.09 |
| Control 2 | 185,337,032 | 211,470,232 | 12.83 | 324,419,584 | 5.06 |
| Control diag | 185,369,800 | 211,470,208 | 12.86 | 324,616,192 | 4.67 |
| Candidate 1 | 177,145,056 | 203,458,480 | 13.03 | 314,343,424 | 4.61 |
| Candidate 2 | 176,948,424 | 203,114,416 | 12.91 | 316,391,424 | 5.02 |
| Candidate diag | 176,932,064 | 203,032,472 | 12.88 | 316,309,504 | 4.96 |

The median fell from 185,353,428 B to **177,046,740 B**, a savings of
**8,306,688 B (4.48%)**. All visits hit four native records with zero
misses. Both diagnostics counted 100,006 native entries, 1,200,034
native fast steps and 1,000,034 native slow steps. The loopback
response SHA-256 was
`689c2ce958ab74e79e09d234398e1112e4f3ff6225562766bae232b66d289bcd`.
The PNG SHA-256 was
`79556407b60a42c7b6dc059e6f5d280ea066d6bc29ca0a954ad30edcb4ab0ad9`.

#### GitHub with the original 128-record caches

Each build used its own 128-function seed, which covers a different
set of compiled bodies. These visits check behavior with a larger
native cache. They used the same page, capture and exit checks as
the matched replay.

| Trial | Near capture (B) | Peak (B) | PNG delivery (s) | Guard RSS peak (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,285,524,456 | 1,538,952,936 | 66.46 | 1,471,725,568 | 7.58 |
| Control 2 | 1,276,414,904 | 1,532,956,296 | 66.44 | 1,459,666,944 | 8.67 |
| Control diag | 1,277,529,088 | 1,531,940,560 | 66.39 | 1,461,649,408 | 7.46 |
| Candidate 1 | 1,272,499,176 | 1,525,157,584 | 65.98 | 1,455,259,648 | 3.70 |
| Candidate 2 | 1,261,259,728 | 1,516,555,960 | 66.11 | 1,445,265,408 | 4.19 |
| Candidate diag | 1,269,582,800 | 1,521,208,992 | 66.10 | 1,450,999,808 | 5.52 |

Both builds hit 128 cached functions on every warm visit. The control
had 4,059 and 4,058 misses. The candidate had 3,911 and 3,912 misses.
The control median was 1,280,969,680 B. Its diagnostic recorded 19,028
native entries, 396,591 native fast steps and 294,383 native slow steps.
The candidate median was 1,266,879,452 B. Its diagnostic recorded 34,279
native entries, 2,251,978 native fast steps and 793,725 native slow steps.

### Compact LibJS property record experiment

`b90d98783` packs the key tag beside the descriptor flags and keeps
the string, symbol or index payload. Clang verified that `OwnProperty`
shrinks from 40 B to 32 B in the sealed ARM64 C. The new regression
test checks all three key kinds and descriptor flags after the
property vector grows and keys are deleted or reinserted.

Focused lookup, array, typed-array, legacy-property, native property
read, descriptor and deferred prototype tests passed with
preallocation and arena poisoning. Object creation passed under
Boehm and `-gc none`. Integrity and typed-array compilations hit the
3 GiB guard on the first try. Separate compilation under 12 GiB and
runtime checks under 3 GiB passed. All 100 upstream AST fixtures matched.

The first 64-second control seed rendered correctly and exited before
its first batch was installed. Its controller exited 1, and the guard
exited 125 while cleaning up a compiler. The 110-second control seed
compiled 256 records across two libraries and rendered the exact
reference. The candidate compiled 1,152 records across nine libraries
at the 110-second delay. It fulfilled 81 modules and reported a LibJS
`[object Object]` diagnostic and changed the rendered image. Its
browser exited zero, controller exited 1, and guard exited 125 after
cleaning up a compiler. These cold visits are outside the memory
comparison.

`487b8b697` reverted the experiment while checking the diagnostic.
The managed rollback reproduced the original control source digest.
The control and candidate separately linked 83 common generated C
bodies with their own ABI-specific keys. The relinked libraries had
identical bytes and SHA-256
`2d086fece8330217d4150dfb4378d6d9e30029ed3dcdd601c225237952952bae`.
The generated C SHA-256 was
`04b941f5371186a768be529b32f4feffcad213235c57fc12be232b66ea0c45cd`.
The compiler captures and library exports passed validation, including
the batches from the failed seed.

#### Matched archived GitHub replay

Both builds used single-unit C, literal V `-prod` and preallocation.
The initial control seed at source digest
`5e24b7e9a05aa4775225afe95db8863f02278bbd56da1370b0dfc03d0979ab36`
precedes the matched pairs. The paired control used restored receipt
`20261128-062732-de995743` with executable SHA-256
`6b41062a37d707d3f6092151464b6f9017a9f6735ce0e9c4b50398051e4e803d`.
The candidate used receipt `20261128-061500-a7d22b5a` with executable SHA-256
`01a2e1521e0258e8bce7d22757cc5ced2971e3846e6ce1ee7ae51041bac5eb73`
and sealed source digest
`634b2971c9546664860de2af0f1bf131bf90efeaf06c06328ac203d528ada086`.
Startup smoke and build guards exited zero. The candidate build
began before the feature commit and sealed the exact feature sources.

Two alternating fresh-process pairs used fresh profiles and HTTP
caches, retained OS caches and matching bundled dependencies. The
replay served the same 152 requests. The document viewport was
1024×768 at 2× with a 64-second capture delay. Near-capture footprint
is the process-tree median from 4 to 1 seconds before PNG delivery.
All rows fulfilled 81 modules in LibJS, left JavaScriptCore
uninitialized, passed the content and exact pixel audits, and passed
the browser, controller, guard and PID checks. Warm cache contents
stayed unchanged. Missing functions used the LibJS interpreter, and
any compile attempts went to `/usr/bin/false`.
The reference PNG SHA-256 was
`12675a3ea7b014919543ddb7506d28c5a2a0b587c69b3cd966e3c6382ff1ea45`.
The archive manifest SHA-256 was
`6967318760385b54c6abc8159419233f70ba64657e90780baaa7d0172e96b357`.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard peak RSS (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,280,510,952 | 1,524,944,568 | 66.52 | 1,455,996,928 | 10.65 |
| Candidate 1 | 1,278,626,768 | 1,528,532,664 | 66.19 | 1,454,751,744 | 7.25 |
| Control 2 | 1,272,171,472 | 1,523,535,472 | 66.42 | 1,444,823,040 | 6.08 |
| Candidate 2 | 1,268,141,008 | 1,528,450,720 | 66.53 | 1,448,361,984 | 8.05 |
| Control diag | 1,282,460,672 | 1,525,665,536 | 66.03 | 1,451,573,248 | 6.26 |
| Candidate diag | 1,275,481,016 | 1,525,878,408 | 65.81 | 1,452,113,920 | 6.75 |

The near-capture median fell from 1,276,341,212 B to **1,273,383,888 B**.
The difference was **2,957,324 B (0.23%)**.
The control diagnostic recorded 19,563 native entries,
289,945 fast steps and 260,779 slow steps.
The control warm visits hit all 83 functions, with 3,967 and 3,966 misses.
The candidate diagnostic recorded 19,419 native entries,
285,186 fast steps and 255,616 slow steps.
The candidate warm visits hit all 83 functions, with 3,968 and 3,967 misses.
Median peak footprint increased by 4,251,672 B.
The settled ranges overlap and the within-build spread is larger
than the median difference. The experiment remains reverted.
The restored control remains 776,341,212 B above 500 MB.

#### Separate cache and cold-run diagnostics

The initial two-batch control seed used executable SHA-256
`f1baf4d6833b65b603aaa01593043237b7596e51f1fc5120eaf01ee38522216d`.
The original control diagnostic used the subsequent publication at the
same source digest, with executable SHA-256
`a87ed10a021044a5b24500d236a32cd43d5c1dfe646441f04bdf55abd2b3a836`.
The failed candidate seed produced PNG SHA-256
`769fdf1a4200499478d6fcbb14a0c410181466680e2dcaf3f8eb873aa9ac9abc`.
Three separate warm diagnostics passed all content, script, pixel and
exit checks with verified native execution.

| Diagnostic | Near capture (B) | Native cache hits | Native entries |
| --- | ---: | ---: | ---: |
| Original control, first batch | 1,264,929,720 | 128 | 34,221 |
| Candidate, matched functions | 1,271,466,960 | 83 | 19,419 |
| Candidate, all nine cached batches | 1,308,576,792 | 987 | 277,186 |

The 110-second cold rechecks below matched the reference PNG and
passed the script audit and PID adoption. The candidate rechecks
reproduced the first two and first eight C batch digests of the
nine-batch failure. The failure's cause remains unresolved.

| Cold recheck | Compiled functions | Compiler batches | Browser exit | Controller exit | Guard exit |
| --- | ---: | ---: | ---: | ---: | ---: |
| Candidate during rollback compilation | 256 | 2 | 0 | 0 | 125 |
| Candidate after the rollback compiler finished | 1,024 | 8 | 0 | 0 | 0 |
| Published rollback | 512 | 4 | 0 | 0 | 0 |

The guard exited 125 after cleaning up a compiler still running when
the browser closed. The managed rollback published the exact tested
restored executable.

### Return finished LibJS module bytecode pages

`a6ec8f911` returns complete pages from module-owned instruction,
constant and source-position buffers at the existing bytecode retirement
point. It releases interpreter operand slots and lookup hints when the
module finishes, even while its instructions are queued for native
compilation. Exports retain their values and defining source.

Preallocation with arena poisoning, Boehm and `-gc none` passed the
new large-module fixture. Under preallocation, `mincore` observed
resident instruction pages before evaluation and zero resident full
pages afterward. The exported closure still returned the live binding
and its retained string. Focused module execution, linking, and native
template compilation and reopen tests passed. All 100 upstream AST
fixtures matched.

A separate mapping probe ran the same fixture with and without
`VOX_LIBJS_KEEP_EVALUATED_MODULE_PAGES=1`. It verified the loaded
executable and symbol ranges. The candidate remapped **4,341,760 B**
at retirement across five operations, including 458,752 B of execution
tables. The control recorded zero retirement remaps. A remap can include
pages that were already nonresident.

#### Matched compiled LibJS replay

The seed ran on the preceding managed source at executable SHA-256
`6b41062a37d707d3f6092151464b6f9017a9f6735ce0e9c4b50398051e4e803d`.
It compiled 256 functions and passed the exact archive audit.
Browser and controller exited zero. The guard exited 125 while cleaning
up a remaining compiler. Each warm trial used the seed's first verified
128-function library and ABI-keyed cache records. Generated C SHA-256
was `0b74e88f6bae1e0a9f834884a1e50e3a5d6a231d868e7aa877688f4b227ba923`.
The library SHA-256 was
`ad721aa294be9aba9df76e21668a21bb371b247fa58cd56dbd319e423ca14b05`.

Both arms used the same published C `-prod` executable with single-unit
C and preallocation, receipt `20261128-065506-83f22dcc`. Startup smoke and
the build guard exited zero. The build guard peaked at
7,662,010,368 B RSS. The source-input SHA-256 was
`0f7da00bbab25d461853febfe0956dc485acca2ea0dc033951fc71d1ce23dd97`.
The executable SHA-256 was
`ab7a9b5bf1e59c89cccf9e34ee6b8c9d871d6422a4619f7dba6b190908a32a3a`.
The control enabled `VOX_LIBJS_KEEP_EVALUATED_MODULE_PAGES` to preserve
page backing. Both arms dropped the same references and used identical
binary, dependencies and cache files.

The alternating pairs used fresh processes, profiles and HTTP caches,
retained OS caches, and compared the same 152 replay requests. The
document viewport was 1024×768 at 2× with a 64-second capture delay.
Near-capture footprint is the process-tree median from four to one
seconds before PNG delivery. Both settings fulfilled all 81 modules
in LibJS, left JavaScriptCore uninitialized, and passed the content,
exact pixel, PID adoption and exit checks. Cached code loaded without
installing new native batches. Misses executed in the LibJS interpreter.
The archive manifest SHA-256 was
`6967318760385b54c6abc8159419233f70ba64657e90780baaa7d0172e96b357`.
The PNG SHA-256 was
`12675a3ea7b014919543ddb7506d28c5a2a0b587c69b3cd966e3c6382ff1ea45`.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard peak RSS (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,259,506,616 | 1,515,048,584 | 66.32 | 1,446,215,680 | 8.10 |
| Candidate 1 | 1,268,075,424 | 1,524,993,648 | 66.43 | 1,455,357,952 | 7.57 |
| Control 2 | 1,264,929,744 | 1,521,487,472 | 67.19 | 1,447,215,104 | 8.75 |
| Candidate 2 | 1,266,748,320 | 1,521,569,416 | 67.00 | 1,461,714,944 | 13.54 |
| Control diag | 1,262,406,536 | 1,518,407,280 | 66.96 | 1,448,378,368 | 8.19 |
| Candidate diag | 1,249,381,304 | 1,503,891,008 | 67.30 | 1,443,381,248 | 9.09 |

The near-capture median moved from 1,262,218,180 B to **1,267,411,872 B**.
The candidate was 5,193,692 B (0.41%) higher.
The candidate remains 767,411,872 B above 500 MB.
The control diagnostic executed 34,218 native entries, with 2,236,757 fast and 789,579 slow steps.
The candidate diagnostic executed 33,875 native entries, with 2,184,113 fast and 775,108 slow steps.

#### Page-remapping diagnostics

The initial preload aborted during thread-local initialization. The next
attempt loaded the probe and failed the script audit because dyld image
zero changed the bundled Intl resource lookup. Both attempts were
excluded from the memory comparison.
The corrected traces each rendered the reference pixels, loaded all
128 cache records and served the same 156 requests. Four additional
README image-related requests differed from the uninstrumented cohort.
Both controllers exited 1 on the request-count check and were excluded
from the memory comparison. The validated stacks recorded zero remaps
in the module-retirement path for either setting.

The uninstrumented runs ended with 2,820–2,821 pending executables
after the browser stopped compiling. The measured variation supplies
no evidence of a GitHub footprint reduction from this change alone.

### Release abandoned LibJS compiler work

`77176569a` releases finished module bytecode when the document's
native compiler fails and the browser stops scheduling compilation.
Later idle script boundaries clear newly abandoned work. The VM
keeps installed native entries and can still load verified entries
from disk. Cleanup waits for active execution and background batches.

The focused test passed with preallocation and arena poisoning,
Boehm and -gc none. It seeds a compiled cache, fails a later compilation,
and verifies that two finished modules release their instruction
buffers while their exports remain callable. A later disk-cache hit
executes native code.

#### Matched compiled LibJS replay after a compiler failure

Both arms used the same single-unit C `-prod` preallocation executable.
Managed receipt 20261128-072138-faf56fb5 verified revision
86d961bb3, which includes both cleanup
commits and the concurrent packed-value and object shape changes.
Build and startup smoke exited zero. Build guard peak RSS was
7,670,857,728 B.
The sealed source SHA-256 was
e2ba166e8efcadde8acea28aafc503e937dce428291d2f256e9984320d31d19f.
The executable SHA-256 was
67d1ab1955634d681b7e20fb42b9f63656370571b3bec76deeb471d9330fb2b8.

The seed on that executable compiled 1,280 functions and passed the
exact page audit. The browser, controller and guard exited zero.
Warm visits used 128 verified cache records from its first
compiled library. Generated C SHA-256 was
c125b4a2206f4a66b067e2a651344f042bba721786093633ee6f898840d84143.
Library SHA-256 was
47872fe95884ab5abf5478a914908e2a3cc1ddac5e719fb3b9072f66a57cfd8e.
The generated-code cache ABI was
9068c5487a04e7fa88979d8029bbc43306902929717af0674d2b1ccf0b7f4199.

The control set `VOX_LIBJS_KEEP_ABANDONED_NATIVE_WORK=1`. Both arms
used the same read-only cache files and directed attempted cache-miss
compilation to `/usr/bin/false` to reproduce the compiler-failure path.
Warm visits used fresh processes, profiles and HTTP caches, retained
OS caches, and used the same original-origin archive and 1024×768
document at 2×. The near-capture footprint is the process-tree median
from four to one seconds before PNG delivery after a 64-second delay.
All measured visits served the same 152 responses, fulfilled all
81 modules in LibJS, left JavaScriptCore uninitialized, and passed
the exact content, PNG, PID adoption and exit checks. Cache misses
used the LibJS interpreter. Archive and PNG digests match the
preceding comparison.

The first warm control hit 127 of the 128 prepared records.
Its browser exited zero at 66.03 s with 1,207,061,432 B near
capture. The all-records gate exited 1, as did the memory guard.
The alternating pairs below kept the same prepared cache and checked
actual coverage separately.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard peak RSS (B) | Native hits | Pending | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,211,419,576 | 1,462,800,032 | 66.53 | 1,396,948,992 | 127 | 2,821 | 5.52 |
| Candidate 1 | 1,214,368,720 | 1,464,602,296 | 66.29 | 1,394,016,256 | 127 | 0 | 7.39 |
| Control 2 | 1,217,104,824 | 1,466,519,176 | 66.36 | 1,397,522,432 | 127 | 2,821 | 6.07 |
| Candidate 2 | 1,221,938,104 | 1,467,436,680 | 65.98 | 1,399,701,504 | 127 | 0 | 5.85 |

The near-capture median moved from 1,214,262,200 B to **1,218,153,412 B**.
The candidate was 3,891,212 B (0.32%) higher.
The replay provides no evidence of a GitHub footprint saving.
The candidate remains 718,153,412 B above 500 MB.
The queue cleanup removed all remaining pending work after the failure.

#### Separate native execution and page-remapping diagnostics

The control diagnostic executed 8,174 native entries with 167,268 fast and 86,849 slow steps.
It opened 127 distinct prepared cache records, recorded 127 cache hits,
and observed no module-retirement page remaps.
It also passed the archive, content and exact pixel comparison.

The candidate diagnostic executed 8,173 native entries with 167,451 fast and 86,885 slow steps.
It opened 127 distinct prepared cache records, recorded 127 cache hits,
and observed no module-retirement page remaps.
It also passed the archive, content and exact pixel comparison.

Both diagnostics opened the same set of prepared cache records.
These instrumented processes are outside the footprint comparison.

At 54 seconds in the candidate diagnostic, macOS `vmmap` reported
1.1G physical footprint and 1.1G of dirty untagged pages, using
its rounded units. This was a process-level observation. It does not
identify which LibJS objects or browser allocations own those pages.
The first observer failed before sampling because macOS `ps` rejected
its elapsed-time field. The corrected observer and guard exited zero.

### Pack contiguous LibJS array elements

`b8c93ca1f` stores the values of contiguous default array elements
in an 8-byte-per-element buffer. The index and the writable, enumerable
and configurable attributes are implicit. The Array record keeps the
logical length, including any trailing holes. Named properties, interior
holes and custom descriptors use the dictionary. Shrink and pop clear
unused values. Native index reads use the same packed slots.

Focused C tests passed with preallocation and arena poisoning, Boehm and
`-gc none`. They covered dictionary conversion, length and descriptors,
reclaiming tail slots, arena ownership and compiled index reads. All 100
upstream AST corpus comparisons matched.

The same guarded preallocation executable created 64 fresh 16,384-element
arrays in each trial. Both dictionary controls added 33,577,984 B of
arena allocations and both packed candidates added 8,412,160 B.
The difference was **25,165,824 B**, exactly 24 B per element.
All four verified that the last element was present and exited zero
under the 3 GiB runtime guard. The fixture executable SHA-256 was
`940a88f917788fee08fb6278d2b28003f2d65ee26c092b17fe2ea159d2bec579`.

#### Matched GitHub replay with compiled LibJS

The control and candidate used the same production single-unit C `-prod`
preallocation executable, receipt `20261128-075252-a351750c`. Build and startup
smoke exited zero. The verified source input SHA-256 was
`6efe361b1d03f8240787f37751ee3c95f2fa1e0c42c766b616764855aa206841`.
The executable SHA-256 was
`1de510478a98af75094512bfc7df9bc57e320c31dcb6964df611a84737d4b935`.

A separate seed compiled 768 functions with the existing clang
capture tool and matched the archive and the document PNG. Browser and
controller exits were zero. The guard exit was 125.
The guard cleaned up the in-flight compiler after the browser exited.

The initial 384-record pair rendered the exact pixels and served 156 and 152
responses for the control and candidate. The control fetched four additional
out-of-viewport README image-related responses. Its controller and guard
exited 1. The candidate controller and guard exited zero.
The footprints were 1,218,268,088 B and 1,212,435,384 B, with 383 and
384 cache hits respectively. The cohort stopped after this pair because
the resource sets differed.

The rerun used the earlier 128-record cache scope. Both settings reopened
the seed's first verified library with 128 read-only records under ABI
`f2c1768636a8b915f8ac24c9361cc297ba06181a7044eb84e30f93f96ace86f0`.
Generated C and library SHA-256 digests were verified against the captured
compiler inputs and exported symbols.

| Records | Generated C SHA-256 | Library SHA-256 |
| ---: | --- | --- |
| 128 | `1f5e40f9cbb088f7b5000658f8da63ec7780d2978679dcb99f19e03a2d274009` | `88b679a7dabbf073a3bb67990264afad292fbd9137d8aa5302164d2a623432a2` |

The control selected `VOX_LIBJS_KEEP_DICTIONARY_ARRAYS=1`. Both settings
launched fresh processes with private profiles and HTTP caches, retained
OS caches and used the same 1024×768 archive document at 2×. Cache misses
used the LibJS interpreter. Both arms directed new compilation attempts to
`/usr/bin/false`, so they measured the same warm-cache policy. The median
near-capture process-tree physical footprint spans four to one seconds
before PNG delivery after a 64-second capture delay. The archive manifest
and PNG SHA-256 were
`6967318760385b54c6abc8159419233f70ba64657e90780baaa7d0172e96b357`
and
`12675a3ea7b014919543ddb7506d28c5a2a0b587c69b3cd966e3c6382ff1ea45`.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard peak RSS (B) | Cache hits | One-minute load | Audit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Control 1 | 1,223,576,480 | 1,462,947,416 | 65.89 | 1,393,639,424 | 128 | 4.16 | Pass |
| Candidate 1 | 1,214,204,832 | 1,454,968,408 | 65.80 | 1,385,742,336 | 128 | 4.17 | Pass |
| Control 2 | 1,225,755,552 | 1,466,814,040 | 65.96 | 1,395,572,736 | 128 | 4.18 | Pass |
| Candidate 2 | 1,220,611,000 | 1,465,241,224 | 65.91 | 1,393,623,040 | 128 | 6.77 | Pass |

All four measured trials served the same 152 requests, fulfilled all
81 modules in LibJS and passed exact content, pixels and PID adoption.
The browser, controller and guard exited zero in each trial.

The near-capture median moved from 1,224,666,016 B to **1,217,407,916 B**,
7,258,100 B (0.59%) lower.
Both packed trials came in below both controls. The first pair began at
nearly identical host load. The second candidate started at higher load
and showed a saving in the same direction.
The candidate remains 717,407,916 B above 500 MB.

#### Separate path and native execution diagnostics

The control diagnostic executed 33,139 native entries with 934,779 fast
and 214,412 slow steps, loaded one verified library and recorded 128 cache hits. It created 0 packed arrays
and initialized 0 elements in the packed list factory.

The candidate diagnostic executed 32,893 native entries with 926,003 fast
and 210,886 slow steps, loaded one verified library and recorded 128 cache hits. It created 55,621 packed arrays
and initialized 30,666 elements in the packed list factory.

Both diagnostics loaded the same compiled library.
Instrumented runs are outside the memory comparison.

#### Signed-out live diagnostic

A direct visit on the same packed build used a fresh private profile and
HTTP cache. At 69.51 seconds it captured the 1024×768 document
at 2×. The visit used **1,382,714,416 B** near capture. It fulfilled
73 modules and showed 34 repository rows, 51 commit links,
the latest commit and the README.

The runtime hit 114 verified cache records and executed
46,090 native entries. It created 65,935
packed arrays and left JavaScriptCore uninitialized. The existing
`CSSStyleSheet` and `indexOf` errors were present. The browser
exited zero with PID adoption. The controller and guard exited 1
because the diagnostic requires zero cache misses and no compiler
error. Guard RSS peaked at 1,594,343,424 B.
This single instrumented live visit supplies a footprint observation.
The matched saving above applies to the archive.

### Compact ECMAScript function records and initialize them in place

`88e3c0824` stores private-environment and executable references as
nullable pointers, keeps the field initializer's presence bit beside its
key, and shares ordinary inferred names with the immutable string used to
initialize the public name property. The closure retains the original
name when script changes or deletes the public property. Unchecked UTF-16
metadata, private environments, and per-instance field names are preserved.

Clang checked the sealed ARM64 C layout at 176 B before and 128 B afterward.
The focused C tests passed with preallocation and arena poisoning, Boehm
and `-gc none`. They checked name replacement and deletion, cached bytecode,
private fields, native module templates and constructor behavior. All 100
upstream AST fixtures matched.

Two padded and two compact runs of one guarded preallocation executable
each created 65,537 functions and called the last saved closure. The
padded runs used 104,892,913 B of additional arena space.
The compact runs used 101,747,144 B, a reduction of
**3,145,769 B**. All four exited zero.
The fixture executable SHA-256 was
`f8676692cd1588d87b36902d26f1fd2e1f90ebbc4f33e296bff5e116c8b5c0d1`.

#### Initial padded comparison

Both arms used the same managed single-unit C `-prod` preallocation
executable. Build and startup smoke exited zero, receipt `20261128-082025-5d1ef1f4`.
The source-input SHA-256 was
`ba9e2669efcfdd3db22f0903ff5bc485169d6f0c77490e0a6f5aaf4f2e4f2882`
and the executable SHA-256 was
`52dff73782c08529024db0a369a6dd79cd76430c0b4d4e2fcebfca64deadadf8`.

The seed compiled 768 functions using clang
and passed the exact content and pixel checks. Its browser exited zero.
The controller exited 1 because its request count check assumed that the
seed's traffic included the same base requests as the preceding experiment.
The measured warm visits had to match each other's entire request sets.
The seed guard exited 125 after cleaning up an
in-flight compiler. Its first 128 verified records and compiled library
were reopened read-only in the warm visits.
The generated C SHA-256 was
`f1fce137f56b33ad0d71b7bb1db48105862a39375747d4d6e1a20f02ee8a0f1a`
and the library SHA-256 was
`0dd16959eb7bebf306d04ff38365309e6af00e410abb68123a90fedadae312fa`.
The generated-code ABI was
`22c1e294e6e2bd9a5a4f02a925975f00e025c47b8e2262aff25206fed854959f`.

The same-build control set `VOX_LIBJS_KEEP_CLOSURE_ALLOCATION_SIZE=1`,
adding 48 B of allocation space per closure. Both settings used the
same field and name semantics, fresh processes, private profiles and
HTTP caches, retained OS caches, and the same 1024×768 page at 2×.
Both sent fresh compiler attempts to `/usr/bin/false`. Cache misses used
the LibJS interpreter. The median near-capture physical footprint spans
four to one seconds before PNG delivery after the 64-second delay.
The archive and exact PNG hashes match the preceding comparison.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard peak RSS (B) | Cache hits | Requests | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,215,794,056 | 1,466,044,016 | 66.67 | 1,399,619,584 | 128 | 152 | 9.44 |
| Candidate 1 | 1,213,860,744 | 1,467,534,936 | 66.49 | 1,395,064,832 | 128 | 152 | 7.61 |
| Control 2 | 1,212,713,888 | 1,462,849,160 | 66.28 | 1,392,508,928 | 128 | 152 | 7.82 |
| Candidate 2 | 1,208,503,176 | 1,454,001,752 | 66.28 | 1,384,480,768 | 128 | 152 | 8.70 |

All four measured trials served the same 152 responses, fulfilled all
81 modules in LibJS, and passed exact content, pixels, PID adoption and exit checks.

The near-capture median moved from 1,214,253,972 B to **1,211,181,960 B**.
The candidate was 3,072,012 B (0.25%) lower.
The trial ranges overlap, leaving the page-level saving uncertain.
The measured difference compares padding within this initial executable.

#### Separate compiled execution diagnostics

The control diagnostic loaded the verified library, hit 128 records,
executed 17,202 native entries and created 72,636 ECMAScript functions.
The candidate diagnostic loaded the verified library, hit 128 records,
executed 17,369 native entries and created 72,930 ECMAScript functions.

The instrumented visits are outside the footprint comparison.

#### Allocations in the initial build

A separate diagnostic built the same sealed sources at clang `-O1`
with LTO disabled and the base-arena allocation sampler. It linked
against the verified original inputs and referenced the canonical
resource directory. The diagnostic executable SHA-256 was
`4f74e805f0753e0f137efdc27dab7bbd2e86eee244c25ddec6319489f31a7355`.
It matched all 152 requests, the exact content and pixels, and all
81 module evaluations. It hit 128 native records and executed
17,391 compiled entries. The build, browser, controller and
guard exited zero, with PID adoption.

The sampler counted 808.4 MiB of cumulative base-arena allocation
at 8 KiB intervals. The largest allocation sites included ordinary
objects (58.33 MiB), execution contexts (44.74 MiB), instruction
emission (40.30 MiB), secondary parser expressions (34.53 MiB), and
callable objects (30.96 MiB). These totals count allocations over the
visit. The sampler does not identify memory still live at capture.

The closure factory accounted for 18.59 MiB. Inspection of the sealed
C found that V allocated a second 128 B closure record for the typed
initializer and copied it into the zeroed allocation. Both settings
in the initial comparison took this path. The original unpadded
factory allocated 256 B across those two records, versus 176 B for
the pre-change record. The initial comparison measures the 48 B
padding difference and cannot establish a gain against the prior
single-record factory.

#### In-place closure initialization

`6b32f31fc` initializes each field directly in the allocation.
The corrected sealed C contains one closure allocation per call to
the factory. The same guarded 65,537-closure fixture used
96,504,181 B with padding and 93,358,406 B with compact allocation.
The compact fixture used **8,388,738 B less** than the initial
compact implementation with the extra copy. Both pairs reproduced the
same values and byte counts. The corrected fixture executable SHA-256 was
`8ff92267536378538c3ac34c3bad61d820891cc1fad1a590729f98cf4020ba40`.

The focused preallocation checks used arena poisoning and passed the
closure, function compilation cache and native module template tests.
The closure test passed with Boehm and `-gc none`. All 100 AST fixtures
matched again.

#### Corrected GitHub replay with compiled LibJS

Both arms used the same managed single-unit C `-prod` preallocation
executable from `20261128-084534-099a3271`. Build and startup smoke passed.
The sealed source-input SHA-256 was
`be77db96cba40e0afd7894bb8ae700085f05413127e942f4d580519b53576ac0`
and the executable SHA-256 was
`6d2c180e8910789743246229165116f7c4fd3179686e6573e0b206c499530c1a`.

The replay retained the protocol and reopened the same verified 128-record
library from the initial seed. Both settings used the same generated-code
ABI, private empty profiles and caches, pins, and capture setup.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard peak RSS (B) | Cache hits | Requests | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,226,542,056 | 1,469,615,848 | 66.04 | 1,401,503,744 | 128 | 152 | 6.32 |
| Candidate 1 | 1,209,305,992 | 1,455,115,864 | 65.91 | 1,388,019,712 | 128 | 152 | 5.01 |
| Control 2 | 1,206,668,216 | 1,458,065,032 | 66.00 | 1,387,134,976 | 128 | 152 | 4.55 |
| Candidate 2 | 1,207,995,320 | 1,452,805,744 | 65.75 | 1,381,957,632 | 128 | 152 | 3.90 |

All four measured trials served the same 152 responses and passed the
exact content, pixel, 81-module, process identity and exit checks.

The median moved from 1,216,605,136 B to **1,208,650,656 B**.
The candidate was 7,954,480 B (0.65%) lower.
The first compact trial was 17,236,064 B lower than its control.
The second was 1,327,104 B higher. The two controls differed by
19,873,840 B and started at one-minute loads of 6.32 and 4.55 on
18 CPUs. The overlap leaves the page-level saving uncertain.
The candidate remains 708,650,656 B above 500 MB.

The separate control diagnostic loaded the verified library, hit 128 records,
executed 17,383 native entries and created 73,946 ECMAScript functions.

The separate candidate diagnostic loaded the verified library, hit 128 records,
executed 17,625 native entries and created 74,366 ECMAScript functions.

### Compact LibJS own-property storage headers

`1d0a8b0fc` stores the own-property buffer pointer, length and capacity
in each object. The shape determines the element type. Growth and
deletion reconstruct the managed V array header locally and publish
the resulting storage. Tests cover empty storage, dictionary growth
and deletion, object references after Boehm collection, and property
storage across arena ownership changes.

Static assertions against the previous and current sealed C verified
that ordinary object records shrank from 296 B to 272 B and callable
records from 400 B to 376 B. Both factories still issue one allocation.
The previous empty arrays allocated no buffer.

The guarded preallocation fixture created 200,000 ordinary objects and
200,000 callable objects twice per setting. The padded control used
60,799,961 B for ordinary objects and 80,000,008 B for callable objects.
The compact setting used 54,400,001 B and 76,799,952 B. Both pairs
reproduced **9,600,016 B less arena allocation**. The fixture
executable SHA-256 was
`dc59a3506d84d461e18278f2fed7af4155cd0af473536c8273ce2cae28e3dba5`.

Eight focused preallocation suites passed with arena poisoning, including
shape transitions, dense arrays, indexed reads and lazy function
prototypes. Object creation, shapes and dense arrays also passed with
Boehm and `-gc none`. All 100 upstream AST fixtures matched.
The broader suite hit the 12 GiB guard at four workers in both modes.
A two-worker Boehm retry exposed a stale DataView test from the earlier
slot move and a separate missing `intl_date_eval` test helper in
`date_locale_string_test.v`. The DataView test was corrected and
passed in both modes. The broad retry stopped after reproducing the
existing Intl compile failure.

#### Archived GitHub with compiled LibJS

Both settings used production receipt `20261128-091128-3a390da2`,
single-unit C, literal V `-prod` and preallocation. Build and startup
smoke passed. The sealed source-input SHA-256 was
`137b98f8c45235cc72535de0f5ee438ce34fb3a1c6bed3154a10638d855aa909`
and executable SHA-256 was
`1315978a28cb2eaefabfee02e70136adbf4135d94ac0d69b32b24f49005a71fe`.

The 98-second seed compiled 640 records and passed the content, pixel
and module checks. The browser exited zero. A cache selection script
error caused controller exit 1, and the guard exited 125 after cleaning
up a remaining compiler. The recovered selection held 128 records,
compiled C SHA-256
`392f43cbd4782216d07b23b691cd90d4a74a0e9e231db27ea604083b959f26df`
and library SHA-256
`b13539de3208b31ad008148552fdf1a2d8e36ef3c9c4dab9edd2808dd1071dea`
under generated-code ABI
`ef33d041a873f653a570c8d883560791c3acf0520f8f318bb706656288d08bb1`.

The control set `VOX_LIBJS_KEEP_OBJECT_PROPERTY_HEADER_SIZE=1` to restore
24 B of allocation space to both records. Fresh Vox processes shared
the same pinned code and response data, used empty private profiles and
HTTP caches, and retained OS caches. Each warm run loaded the read-only
compiled records, with `/usr/bin/false` disabling new compilation and
the LibJS interpreter handling cache misses. The initial control
observed 1,202,834,336 B and passed pixels, content and browser exit.
The controller and guard exited 1 because the validator incorrectly
required zero misses from the partial cache. The corrected check
requires all 128 hits, zero invalid entries and no new compiled code.

The viewport was 1024×768 at 2×. The near-capture process-tree physical
footprint takes the median from four to one seconds before the PNG
after the 64-second screenshot delay. The archive manifest and exact
PNG hashes match the previous comparison.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard peak RSS (B) | Cache hits | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,197,935,496 | 1,448,627,800 | 66.15 | 1,375,076,352 | 128 | 6.33 |
| Compact 1 | 1,190,448,032 | 1,446,907,504 | 66.81 | 1,370,062,848 | 128 | 7.24 |
| Control 2 | 1,201,097,608 | 1,454,018,160 | 66.26 | 1,385,512,960 | 128 | 8.23 |
| Compact 2 | 1,189,235,544 | 1,440,845,376 | 66.66 | 1,377,632,256 | 128 | 8.75 |

All four visits replayed the same 152 requests and matched the exact
repository content and PNG. All 81 LibJS modules evaluated and fulfilled.
The pinned executable, runtime libraries and cache hashes matched throughout.
The browser, controller and guard exited zero with PID adoption in all
four trials. One-minute load ranged from 6.33 to 8.75 on 18 CPUs.

The near-capture median fell from 1,199,516,552 B to **1,189,841,788 B**,
a reduction of **9,674,764 B (0.81%)**. Both compact trials used less memory
than both controls. The compact median was 689,841,788 B above 500 MB.

The separate execution diagnostics loaded the same verified native image
and hit all 128 records. The control executed 112,323 native entries with
1,378,152 fast steps. The compact run executed 112,086 native entries with
1,372,448 fast steps. Both passed the same requests, content, pixels,
module and exit checks with JavaScriptCore uninitialized. The footprint
comparison excludes these instrumented runs.

### Reuse retired LibJS call frame records

`ad4e6bd5b` keeps up to 64 empty records from private frames that
leave the layout pool or exceed its byte budget. A later allocation
miss can refill a record with the required value array. Active frames
keep their existing stack accounting, and the layout pool keeps its
count and byte limits. Publicly exposed, suspended and linked
frames retain their existing lifetimes. Preallocation can discard
eligible full pages from retired value buffers.

The sealed production C resets retired records in place. The
guarded recursive JavaScript fixture ran 1,024 calls at a depth of
128 and verified the result 131,072. Both control visits allocated
54,601,623 B in the arena. Both reuse visits allocated 26,290,072 B,
a reduction of **28,311,551 B (51.85%)**. The fixture executable
SHA-256 was
`4a6076878579ddc88088db96012c5a6cb1a21e4b8e981b3e543465faaa6593b4`.

The frame retirement tests and their controls passed in poisoned
preallocation, Boehm and `-gc none`. Focused checks covered parked
frames, saved and exposed frames, stack limits, value initialization
and clearing, native calls, call environments, generators and native
module templates. All 100 upstream AST comparisons matched.
The full Boehm and `-gc none` runs each passed 113 files before the
existing `date_locale_string_test.v` compile error for `intl_date_eval`
stopped the suite.

#### Archived GitHub with compiled LibJS

Both settings used the single-unit C `-prod` preallocation executable
from production receipt `20261128-094404-8ebc19ea`. Build and startup
smoke passed. The sealed source-input SHA-256 was
`1e6a19257aae7905b4ddd0b3c177cbe10c3266c7a5eb982907806c93084199c2`.
The executable SHA-256 was
`18e00eb15f2836c03c1255bc71366afb30cae75899643b00ff2cbf103aeb49da`.

The guarded 98-second seed compiled 768 records. The browser, controller
and guard exited zero, with PID adoption. Warm trials used the first
verified 128-record library under generated-code ABI
`bff3fd6aa0217c95c3645437ce96fc0a3685ae5f2f984af3c9979cb93fd191be`.
The generated C and native library SHA-256 digests were
`9c78eaef4dfe129ed6be33aa29db3d78f0f49d8d35e88b839382aef28ce0e274` and
`a34257e227e7b0a02249f9c9e47a2104e216f7750f1c86a2c5c735ecc3d1b384`.

The control set `VOX_LIBJS_DROP_EVICTED_FRAME_RECORDS=1`.
Fresh Vox processes used private profiles and HTTP caches, retained OS
caches, and loaded the same read-only compiled records. Invoking
`/usr/bin/false` disabled new compilation and left misses to the
LibJS interpreter. Near capture takes the median physical footprint of
the process tree from four to one seconds before PNG delivery. The
64-second delay, 1024×768 viewport at 2×, archive and exact PNG
reference match the previous comparison.

The first two pairs ran with the broader tests active. Their
overlap prompted two additional pairs after those tests finished.
All eight attempts are included below in launch order.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard peak RSS (B) | Cache hits | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,170,148,184 | 1,435,553,296 | 67.80 | 1,360,592,896 | 128 | 21.90 |
| Candidate 1 | 1,171,737,432 | 1,434,308,112 | 67.86 | 1,360,478,208 | 128 | 18.29 |
| Candidate 2 | 1,185,401,736 | 1,443,384,872 | 66.81 | 1,371,357,184 | 128 | 12.77 |
| Control 2 | 1,188,809,560 | 1,449,905,680 | 67.08 | 1,381,548,032 | 128 | 11.20 |
| Control 3 | 1,184,172,888 | 1,436,732,992 | 66.67 | 1,368,965,120 | 128 | 13.27 |
| Candidate 3 | 1,185,237,896 | 1,438,305,904 | 66.72 | 1,368,571,904 | 128 | 10.09 |
| Candidate 4 | 1,192,479,624 | 1,439,534,704 | 65.98 | 1,369,833,472 | 128 | 7.65 |
| Control 4 | 1,190,038,384 | 1,445,613,120 | 66.82 | 1,373,028,352 | 128 | 6.06 |

All eight measured visits passed the pinned input, 152-response,
exact content and exact PNG checks. All 81 LibJS modules evaluated
and fulfilled. Each browser, controller and guard exited zero with
PID adoption.

The combined median moved from 1,186,491,224 B to **1,185,319,816 B**,
a difference of 1,171,408 B (0.10%). The first two pairs measured
909,288 B lower. The two follow-up pairs measured
1,753,124 B higher. Trial ranges overlap, leaving a
page-level saving unconfirmed. The candidate median remains
685,319,816 B above 500 MB.

Separate instrumented visits loaded the same verified native image with
JavaScriptCore uninitialized. The control executed 10,713 native
entries and reused zero retired frames. The candidate executed 10,778
native entries with 638,676 fast steps and reused 5,071 frame records.
It retired buffers totaling 37,145,368 B of capacity. The counter
measures retired capacity. Actual page release depends on each
buffer's size and page alignment. Both diagnostics passed the same
content, resource, pixel, module and exit checks.

### Reuse retired LibJS frame value buffers

`533fcecc9` retains up to 64 retired value buffers and 512 KiB of
capacity per preallocated interpreter stack. A frame tries this pool
after the existing layout and parked-frame lookups miss. The pool
clears the entire backing array before keeping it and serves the
smallest fit within the existing 25% spare-capacity rule. Active
stack charges depend on the logical layout. Exposed and suspended
frames keep their existing lifetimes.

The guarded recursive-call fixture returned 131,072 in all four
trials. It allocated 26,290,072 B with the pool disabled and
14,755,736 B with reuse, a reduction of **11,534,336 B (43.87%)**.
The fixture executable SHA-256 was
`be955221d197d56ec541f6c23baea5a29eb5a5e3b8dca308ad8f667ed22ed86a`.

The focused checks passed with preallocation and arena poisoning,
Boehm and `-gc none`. They tested changed frame layouts, stored
constants and arguments, the pool's limits, public frame and value
lifetimes, native calls, call environments, generators and native
module templates. The disabled control passed the new preallocation
checks. All 100 upstream AST fixtures matched exactly.
The broader Boehm and `-gc none` checks each passed 113 files before
the existing `date_locale_string_test.v` error for `intl_date_eval`.

#### Archived GitHub with compiled LibJS

Both settings used the single-unit C `-prod` preallocation executable
from production receipt `20261128-102211-740602f1`. The build and
startup smoke passed. The sealed source-input SHA-256 was
`39abdb7dec5f91be1912db9ac2e4d4b452dce92051d168e10c369ad572614462`
and the executable SHA-256 was
`61b0e25dcadf4374774f3b40104b92f6c37f83ac11cf1c8a17b57889ef1f26dc`.

The 98-second seed compiled 896 records. Its browser and controller
exited zero with PID adoption. The guard exited 125 after cleaning up
a remaining compiler. The first verified 128-record library matched
the previous report's library, generated C and ABI
`bff3fd6aa0217c95c3645437ce96fc0a3685ae5f2f984af3c9979cb93fd191be`.
Its SHA-256 was `a34257e227e7b0a02249f9c9e47a2104e216f7750f1c86a2c5c735ecc3d1b384`.

The control set `VOX_LIBJS_DROP_RETIRED_FRAME_BUFFERS=1`. Both settings
launched fresh browsers with private empty profiles and HTTP caches
after the broader test runs ended. They reused OS caches and the
same read-only compiled library. The interpreter handled misses with
new compilation disabled via `/usr/bin/false`. The archive, PNG,
1024×768 document at 2× and 64-second delay matched the prior
comparison. Near capture is the median process-tree physical footprint
from four to one seconds before PNG delivery.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard peak RSS (B) | Cache hits | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,187,974,024 | 1,438,895,656 | 66.22 | 1,368,096,768 | 128 | 11.15 |
| Candidate 1 | 1,191,283,640 | 1,443,843,720 | 66.07 | 1,370,587,136 | 128 | 8.50 |
| Candidate 2 | 1,197,788,064 | 1,444,892,272 | 65.95 | 1,371,684,864 | 128 | 5.76 |
| Control 2 | 1,201,048,504 | 1,448,791,736 | 66.11 | 1,380,335,616 | 128 | 5.40 |

All four measured visits passed the pinned input, exact 152-response,
content and PNG checks. Each evaluated and fulfilled all 81 LibJS
modules. Browsers, controllers and guards exited zero with PID adoption.

The near-capture medians were 1,194,511,264 B for the control
and **1,194,535,852 B** for buffer reuse, a difference of
24,588 B. The paired differences had opposite
signs. The replay supplies no verified page-level saving.

In separate diagnostics the control executed 10,778 native entries and
the candidate executed 10,713. Both loaded the verified native
image and kept JavaScriptCore uninitialized. The candidate reused
952 buffers totaling 620,856 B of capacity. An identity-checked
`vmmap -summary` sample at 58.01 seconds reported approximately 1.1 GiB
of dirty untagged regions in the Vox process. The memory map and native
counters come from the diagnostic runs outside the measured cohort.

#### Private Boehm diagnostic

A private single-unit C `-prod` build used `LADYBIRD_V_GC=boehm`.
The initial attempt exited 1 because the private wrapper omitted its
input snapshot. The retry used the managed snapshot, matched the
repository source inventory and passed sealing, build and startup smoke.
Its executable SHA-256 was
`624df2b8d24d8fd24be3929e4adfe487a461590bfaa57c405754290c7702208f`.

Fresh private profiles and HTTP caches used the same original-origin
archive, viewport, delay and 128-record native library as above.
The collector ran with `GC_FREE_SPACE_DIVISOR=128` and
`GC_UNMAP_THRESHOLD=1`. Every visit completed all 81 modules and hit
128 native records. All four rendered the complete audited repository
content and exited zero with PID adoption. The table retains the
two controller failures.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Requests | Controller and guard | Capture |
| --- | ---: | ---: | ---: | ---: | --- | --- |
| Boehm 1 | 757,630,728 | 990,022,128 | 87.56 | 157 | 1 / 1 | Exact PNG, repeated request gate |
| Boehm 2 | 771,557,152 | 1,015,384,560 | 82.05 | 157 | 1 / 1 | 949 pixels differ on one row |
| Boehm 3 | 750,536,408 | 979,683,800 | 84.43 | 157 | 0 / 0 | Exact PNG |
| Instrumented Boehm | 776,865,544 | 1,012,124,192 | 81.40 | 157 | 0 / 0 | Exact PNG, native trace and memory map |

The private visits fetched the same distinct responses. Repeated
sidebar and README image requests changed the response counts from
the production cohort's 152. The initial strict comparison rejected
the repeated requests after the exact PNG and script checks. The
follow-up observations retain the repeated requests as diagnostic
traffic. The second visit differed by one focus-visible line at row
167. The reference PNG and pixel comparison stayed exact.

The two uninstrumented pixel-exact observations were **750,536,408 B**
and **757,630,728 B**, leaving 250,536,408 to 257,630,728 B above
the 500 MB target in this private configuration. Repeated responses
and later PNG delivery preclude a matched allocator comparison with
the production cohort. No production allocator policy changed.

The last diagnostic loaded the exact selected native image, executed
9,901 native entries and counted 297,183 fast steps,
with JavaScriptCore uninitialized. Its identity-checked memory map
at 58.01 seconds reported 740.9 MiB of main-process physical footprint
and 713.0 MiB of dirty untagged regions. Instrumented footprints
are recorded separately from the uninstrumented observations.

### Compact LibJS secondary expressions

`6fb1bc4da` stores dotted member names on the member node and keeps
computed keys as child expressions. The AST dumper reconstructs the
original name span, and bytecode generation reads the identifier
directly. Calls, conditional tails and optional chains pass their left
operand by value. Only branches that retain a pointer allocate its
storage. Generated C confirmed that the eager copy is gated by the benchmark
control and bytecode generation borrows both parsed inputs in place.

A preallocated C-backend probe parsed all 87 distinct archive scripts
(5,250,749 B) with the module parse goal and a recursion limit of 256.
Each trial had zero syntax or recursion failures. The guard and probe
exited zero in all four fresh processes. The same binary used
`VOX_LIBJS_KEEP_BOXED_SECONDARY_EXPRESSIONS=1` to select the eager
operand and boxed name control. Both control trials used 251,831,090 B
of arena allocation and both candidate trials used 240,109,034 B,
a reduction of **11,722,056 B (4.65%)**. The probe executable SHA-256
was `f25226a55cc2e934594ebe3046eab182d8fe0f93fc87ba9f84cb0a598551d3b6`.

All 100 upstream AST fixtures matched exactly in both settings.
Unicode ownership, private-class execution and local-operand checks
passed with preallocation and arena poisoning, Boehm and `-gc none`.
The private-class checks reopened native code in a fresh VM with
the compiler disabled and verified execution. All three focused
checks passed in the preallocated boxed control as well. The existing
`date_locale_string_test.v` failure for cross-file helper
`intl_date_eval` reproduced in the focused compiler check for both
Boehm and `-gc none`.

A separate Boehm parser probe kept the 87 trees on a worker and
forced collection before and after it exited. The candidate process
held 248,562,336 B and 248,513,184 B with the syntax live and
43,156,104 B in both trials after the worker exited. This diagnoses
the cost of retaining the syntax in an isolated process. The browser
can still need it to compile functions that have never been called.
The probe executable SHA-256 was
`fb984276d1cb7c84a602423594b04fe33bfc09ac32b16524961b82a58cd3bcc2`.

#### Installed GitHub replay with compiled LibJS

The managed single-unit C `-prod` preallocation build and startup
smoke passed in receipt `20261128-111840-3c3b225a`. The sealed
source-input SHA-256 was
`f8ce072bf473e8b03699ce46601059639b68585207d3a21f19d1aebcfebb3081`
and the executable SHA-256 was
`d38bde5553aeb34bbbad03b87ffa98d9e3807ebff1a2dbda40b12a0c3c25d3f3`.

The 98-second seed produced 896 compiled records in seven compiler
invocations. Its browser and controller exited zero with PID adoption.
The guard returned 125 after cleaning up a remaining compiler process.
The warm cache pinned the first verified 128-record library, its
generated C and its metadata. The cache ABI was
`bff3fd6aa0217c95c3645437ce96fc0a3685ae5f2f984af3c9979cb93fd191be`.
The library and generated C SHA-256 digests were
`dc03ba9148c4502cc96d12d3aa29507ed06276d99d16d1d375a2aaf296b3c807`
and `9c78eaef4dfe129ed6be33aa29db3d78f0f49d8d35e88b839382aef28ce0e274`.

Fresh browsers used empty private profiles and HTTP caches, retained
OS caches, and used the same archive and 1024×768 document viewport
at 2× as the preceding replay. The archived response manifest SHA-256 was
`6967318760385b54c6abc8159419233f70ba64657e90780baaa7d0172e96b357`.
The delay was 64 seconds. Warm launches used `/usr/bin/false` as
the compiler, so cache misses ran in the LibJS interpreter.
Near capture is the median process-tree physical footprint from
four to one seconds before PNG delivery. Peak covers the first 60
seconds. The main-process near-capture figures agree with the tree
figures in all four measured launches.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard peak RSS (B) | Cache hits | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,185,876,824 | 1,437,650,496 | 66.75 | 1,370,554,368 | 128 | 9.37 |
| Candidate 1 | 1,155,926,848 | 1,420,447,248 | 67.90 | 1,348,026,368 | 128 | 9.69 |
| Candidate 2 | 1,169,345,368 | 1,422,708,240 | 67.15 | 1,357,201,408 | 128 | 11.30 |
| Control 2 | 1,184,435,056 | 1,437,978,224 | 67.06 | 1,373,487,104 | 128 | 11.04 |

The four measured visits hit the same 128 native records, evaluated
and fulfilled all 81 LibJS modules, and passed the complete content
audit. All served the same 152 requests, including 150 archived
responses, and matched PNG SHA-256
`12675a3ea7b014919543ddb7506d28c5a2a0b587c69b3cd966e3c6382ff1ea45`.
Browser, controller and guard exits were zero with PID adoption.

The near-capture median fell from 1,185,155,940 B to **1,162,636,108 B**,
a saving of **22,519,832 B (1.90%)**. The two paired
savings were 29,949,976 B and 15,089,688 B. This archived replay
remains 662,636,108 B above the 500 MB target.

The separate execution traces both loaded the pinned library with
JavaScriptCore uninitialized. The control executed 10,965
native entries and 641,824 fast steps. The candidate
executed 11,003 native entries and 643,009
fast steps. Both passed the same content, resource, module and pixel
checks, and all exits were zero with PID adoption.

### Compact LibJS parser bindings

`e0cf38a66` stores destructuring patterns through the pattern arm of
each binding. Identifier bindings use one pointer plus the same type
tag. The parser reuses scratch lists for variable declarators, using
declarations and formal parameters. Each published AST list owns an
exact-size copy.

The preallocated C probe parsed the same 87 verified archived scripts
(5,250,749 B) with the module parse goal and a depth limit of 256.
In baseline/candidate/candidate/baseline order, both baseline
processes used 240,109,034 B of arena allocation and both candidate
processes used 229,013,625 B. The saving was **11,095,409 B (4.62%)**.
All four runs had zero parse failures. The probes and guards exited
zero. The executable SHA-256 digests were
`caf5c4fe681661a9fe99c209388958636e8302c74adbde7e9c6c1b071a543b7c`
and `d7a9a7df5420219a73a50337a08e382e07d0876804a2361f3ca71b2f4f55dd1a`.

All 100 upstream AST fixtures matched. The focused lifetime and
array and object binding checks passed with preallocation and arena
poisoning, Boehm and `-gc none`. The preallocated checks also covered
arguments, register bindings and cached native module field templates.
The broader Boehm run was stopped after four files as the startup
volume ran out of space. Targeted compiles in both broad suite modes
reproduced the existing missing `intl_date_eval` helper.

#### Archived GitHub baseline

The preceding installed executable `d38bde55…` produced near-capture
footprints of 1,157,155,648 B and 1,152,977,728 B in fresh replays.
The median was **1,155,066,688 B**. Observed peaks through 60 seconds
were 1,415,155,216 B and 1,429,278,224 B. One-minute host load was
18.08 and 16.87 on 18 logical CPUs. The runs used the same
original-origin archive, viewport, scale, exact PNG and 64-second
delay as the preceding report. Both matched all 152 requests and
fulfilled all 81 modules. Browser, controller and guard exits were
zero with PID adoption.

The seed produced 896 compiled records in seven invocations. The
browser and controller exited zero and the guard exited 125 after
cleaning up a remaining compiler. Both measured trials hit the
same 128 native entries with the compiler disabled. The verified
library SHA-256 was
`ab596726af5079f2053afba33ba41b7321831468f949c878c2e3420d22e68309`.
A separate trace loaded it and counted 10,584 native entries and
771,869 fast steps with JavaScriptCore uninitialized.

The managed candidate build stopped with `ENOSPC` when creating
receipt `20261128-114657-df7d3c24`. Retry
`20261128-114923-bc8d4063` stopped with the same error during UI2
preparation. The startup volume also prevented the retry from writing
its final receipt. The candidate's whole-page footprint remains
unmeasured.

#### Parser lifetime diagnostics

Three single visits on the preceding `0b64923b…` build used the same
compiled library and matched the content, module and PNG checks.
Default parsing used 86 worker jobs and settled at 1,176,030,112 B.
Disabling document pre-parsing used 80 and settled at 1,194,183,584 B.
Disabling all worker parsing used zero and settled at 1,190,267,736 B.
All browser, controller and guard exits were zero with PID adoption.
The alternate modes each made four repeated requests. One-minute
host loads ranged from 27.41 to 56.83. These observations leave
the existing parser scheduling policy in place.

An isolated preallocated parser handoff held all 87 syntax trees in
a detached worker scope. The receiver verified the sources and
traversed an AST before discarding the batch. Two fresh processes
held 250,430,064 B and 251,216,496 B after the handoff, and
14,483,936 B and 14,451,144 B after discard and idle trim. Both
probes and guards exited zero. The executable SHA-256 was
`276b607b7f421273da0a8777be3447d15fbcf82be4b4627760c336ff2aecb435`.
The probe controls every syntax reference's lifetime. A live module
can still need those trees to compile functions on their first call.

### Skip redundant LibJS worker parses

`01daca7d7` keeps completed preloads in HTML's module map. It queues
syntax only while an import is waiting. Matching prepared syntax and
exact frontend cache hits skip the redundant worker job. The ordinary
frontend path still updates the cache's use order and hit statistics.
The worker receives source text owned outside the decoder scratch scope.

The archived page names 67 module preloads. Five of them have no
corresponding evaluated module in the reference audit, covering
157,743 B of source. A standalone preallocated C parser spent
7,458,137 B of arena allocation on those five bodies in each of
two runs with arena poisoning. The probes and guards exited zero.
Its executable SHA-256 was
`a6291c1232d213a5ec30650173fcb37248f2fdac7f0582b18ccc05c1e2db35de`.

Production-mode V-to-C generation passed at
7,033,569,280 B sampled peak RSS.
The standalone `browserjs` checks reached the compiler or
process-tree memory limit. Installed-browser results follow.

#### Archived GitHub with compiled LibJS

The control was single-unit C `-prod` receipt
`20261128-113659-c48ab97f`, executable SHA-256
`0b64923b01cc7e742bd0bc90be54a6fe4977f8120f97d7bf85b6a983443e1ec9`.
The managed candidate passed production compilation and startup
smoke in receipt `20261128-122150-00a7914b`. Its executable SHA-256
was `a0cc34ea828a958e62a13bd15e67520e9958c75ffd04b10370a1dcfd6387d88b`
with source-input SHA-256
`dbdc8f88364be9209cf21171a9b126e330f35b2f3582ed37983f3e1a2311a6dd`.
This complete-build comparison also includes the earlier LibJS
binding compaction and stock V XML and build changes.

The control seed compiled 640
records. The selected 128-record library had SHA-256
`4990d8950519460b29eaca6484875983210d65877f8f91d7e3ddabd99d111888`
and generated C SHA-256
`9c78eaef4dfe129ed6be33aa29db3d78f0f49d8d35e88b839382aef28ce0e274`.
All warm runs used that same library and metadata with new
compilation disabled. Cache misses ran in the LibJS interpreter.

Fresh browsers used private profiles and HTTP caches, retained OS
caches, and reused the original-origin archive and 1024×768 viewport
at 2×. The delay was 64 seconds. Near capture is the median tree
physical footprint from four to one seconds before PNG delivery.
Peak covers the first 60 seconds.

| Build and trial | Worker parses | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard peak RSS (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 86 | 1,167,149,912 | 1,427,164,712 | 67.39 | 1,363,787,776 | 17.56 |
| Control 2 | 86 | 1,168,755,520 | 1,420,791,384 | 66.97 | 1,350,402,048 | 14.45 |
| Candidate 1 | 19 | 1,158,499,136 | 1,412,222,504 | 66.56 | 1,342,521,344 | 10.54 |
| Candidate 2 | 19 | 1,133,857,624 | 1,414,893,144 | 67.49 | 1,340,506,112 | 10.80 |

All four visits evaluated and fulfilled 81 modules, hit all 128
cached native records, and matched the complete content, 152-response
and PNG checks. All browser, controller and guard exits were zero
with PID adoption. Both candidate launches queued 19 worker jobs,
down from 86. Used preloads that completed before an import
could first be parsed in the ordinary import path.

The near-capture median fell from 1,167,952,716 B to **1,146,178,380 B**, a reduction
of **21,774,336 B (1.86%)** for the complete build.
The archived replay remains 646,178,380 B above 500 MB.

The archived response manifest SHA-256 was
`6967318760385b54c6abc8159419233f70ba64657e90780baaa7d0172e96b357`.
The PNG SHA-256 was
`12675a3ea7b014919543ddb7506d28c5a2a0b587c69b3cd966e3c6382ff1ea45`.
The main-process near-capture figures agreed with the tree figures
during all four measured launches.

Separate traces loaded the selected native library with JavaScriptCore
uninitialized. The control executed 10,713 native entries and
638,201 fast steps. The candidate executed 10,778
native entries and 638,676 fast steps. Both traces passed the
same content, response, module, pixel and exit checks.

#### Preload and frontend cache fixture

A loopback page preloaded two modules and later imported one of them.
Two successive imports at different URLs received identical JavaScript
bytes. Both builds displayed `42:42:42`, fetched each module once,
left the unused preload unevaluated, and matched PNG SHA-256
`d0f19990c5ce1d25d478183bbfa933daa67ea8947c97a68069a00350f22b4759`.
Worker jobs fell from four to one. Both warm launches loaded the same
native library, hit six records and executed 16 native entries with
the compiler disabled and JavaScriptCore uninitialized. Its SHA-256
was `d380193a5d0961ae1ab3aa921181f9b38961cfa2f04226ca97fc48f485ca6e6b`. The
browser, controller and guard exits were zero with PID adoption.

### Release LibJS bytecode growth buffers after compilation

`b47de3a26` grows instruction, constant and source-position arrays in a
thread scratch scope. The completed executable keeps exact-size copies in
the caller's arena before validation and native-cache lookup. Compilation
errors and lexical-register retries release their unfinished buffers.
`VOX_LIBJS_KEEP_COMPILER_OUTPUT_BUFFERS=1` restores the prior allocation path
in the same preallocation executable.

A standalone C `-prod` fixture parsed, compiled and ran 1,600 functions.
Every visit returned 387,255. The controls allocated 34,229,295 and
34,229,302 B after parsing. The scratch-buffer runs allocated 24,801,664
and 24,801,656 B, 27.54% less by median. Physical footprint after
idle trimming moved from 53,797,392 to 45,228,536 B. The median
execution interval, including compilation, rose from 16.60 to 18.41 ms.
All fixture and guard exits were zero. The executable SHA-256 was
`d925341f541027f97c6c46bd94df1fa82219560f6b3225ca2e36e17c5115f92e`.

The focused preallocation tests passed with bytecode arena poisoning.
They covered buffer growth and reuse, lexical and ordinary register
bindings, private fields, script and module execution errors, lazy
module templates and abandoned native compiler work. Buffer growth also passed with Boehm and `-gc none`.
All 100 upstream AST fixtures matched. The existing suite compile
error for `intl_date_eval` reproduced in `date_locale_string_test.v`.

#### Archived GitHub with compiled LibJS

Both arms used the same single-unit C `-prod` preallocation browser.
The managed build and startup smoke passed in receipt
`20261128-124131-a4bd836a`. The source-input SHA-256 was
`3252efe7f9440a138fbb746b71b70406764c2e73e27b90088751463b99f48cb1`
and executable SHA-256 was
`26832b8e22f4917bfee194041c6c25632f8d859873f7c1ac35512b6aabefd638`.
Both arms included the checkout's other source-ownership edits.

The 98-second seed produced 1,536 native records and exited zero
with PID adoption. Warm visits used the first 128-record library under
ABI `bff3fd6aa0217c95c3645437ce96fc0a3685ae5f2f984af3c9979cb93fd191be`.
The library SHA-256 was
`d9792d966adc52b568ccffab1aece0ecc6b4ffa5334cb357af98e01e82eead3d`
and generated C SHA-256 was
`9c78eaef4dfe129ed6be33aa29db3d78f0f49d8d35e88b839382aef28ce0e274`.
The read-only cache hit all 128 records at capture and shutdown. The
cache recorded 4,102 misses. LibJS used its interpreter for uncached
execution with new native compilation disabled.

The pinned archive and reference PNG were the same as in the worker
parse comparison above. Each visit launched a new browser with private
empty profiles and HTTP caches, retained OS caches and captured the
1024×768 document at 2× after a 64-second delay. Near capture is the
median physical footprint of the process tree from four to one seconds
before PNG delivery. The main process accounted for the entire near-capture
footprint. Peak covers the first 60 seconds.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard peak RSS (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,160,792,920 | 1,411,993,176 | 65.94 | 1,340,653,568 | 14.37 |
| Candidate 1 | 1,128,434,496 | 1,380,765,248 | 65.97 | 1,310,031,872 | 19.78 |
| Candidate 2 | 1,128,139,584 | 1,380,617,816 | 65.90 | 1,309,720,576 | 23.46 |
| Control 2 | 1,155,566,424 | 1,405,816,384 | 65.95 | 1,335,246,848 | 22.14 |

All four visits matched the 152-response multiset, exact content and
PNG. All 81 LibJS modules evaluated and fulfilled. Browser, controller
and guard exits were zero with PID adoption in every visit.

The near-capture median fell from 1,158,179,672 B to **1,128,287,040 B**,
a saving of **29,892,632 B (2.58%)**. Both candidates came in below both
controls. The 18-CPU host's one-minute load ranged from 14.37 to 23.46.
The candidate median remains 628,287,040 B above 500 MB.

#### Separate execution and memory diagnostics

Both archived traces loaded the pinned library, executed 11,022 native
entries and ran 640,019 fast steps with JavaScriptCore uninitialized in
the page. They passed the same content, pixels, requests and exit checks.
A guarded `vmmap -summary` during the candidate trace reported about
1.0 GiB of dirty untagged memory. That OS category gives the size of the
dominant region without distinguishing live objects from obsolete
arena allocations.

The signed-out direct visit to the live URL captured at 68.20 s and
used **1,248,709,536 B** near capture, with a 1,497,648,800 B peak
through 60 s. It rendered 34 rows, 52 commit links, the latest
commit and the README. Seventy-three modules fulfilled. It hit
114 native records, loaded the verified library and executed
13,615 native entries and 1,001,387 fast steps. The existing
`CSSStyleSheet` and `indexOf` script errors were present.
The browser, controller and guard exited zero with PID adoption.
Guard RSS peaked at 1,417,003,008 B. Two earlier controller attempts
stopped at path-alias checks before browser launch. The direct visit
is instrumented and has no paired live control.

### Keep complex parameter names with the LibJS call plan

`e1592dfd8` records the bound names of default, rest and destructured
parameter lists once in the shared call plan instead of rebuilding them
on every call. `call_body()` reserves the call environment's bindings for
those names, and the body environment reserves its var bindings.
`VOX_LIBJS_KEEP_CALL_BINDING_ALLOCATIONS=1` restores the per-call path in
the same executable.

Focused call-plan, parameter and environment-reuse tests passed. A wider
set of 51 call, argument, destructuring, generator, async and constructor
tests passed except `object_constructor_test`. That test panics in
`ToObject` on a native `Object()` call with a boxed primitive. The call
never reaches `call_body()`, so the failure predates this change.

#### Archived GitHub with compiled LibJS

Both arms used managed receipt `20261128-132453-c36bb0d1`: single-unit
C `-prod` preallocation, source-input SHA-256
`5afcdfc17c19eb084d0978a1b81545da7a02e4cebf9298129da32b3bb73b7b31`,
executable SHA-256
`3e4869fd9654fddfc1d08c3bc1ac79d1f7362951a264d02837aca9293f70769e`.
The build also contained the checkout's uncommitted source-ownership
edits in both arms. The seed produced 1,536 native records. Warm visits
used the first 128-record library, SHA-256
`98062ba108298a0cda72c24f4360525b55ca6569bc5c03301b90d88c5a0d09b8`.
Archive, reference PNG, viewport, delay and near-capture definition
match the bytecode buffer comparison above.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard peak RSS (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,132,563,240 | 1,381,764,624 | 65.91 | 1,309,851,648 | 18.36 |
| Candidate 1 | 1,129,761,576 | 1,379,290,664 | 65.91 | 1,309,065,216 | 21.96 |
| Candidate 2 | 1,122,618,152 | 1,374,440,976 | 65.96 | 1,305,001,984 | 20.90 |
| Control 2 | 1,133,054,784 | 1,383,255,592 | 65.83 | 1,310,785,536 | 22.25 |

All four visits matched the 152-response multiset, exact content and
PNG, evaluated and fulfilled all 81 modules, and hit all 128 native
records with JavaScriptCore uninitialized. Browser, controller and guard
exits were zero with PID adoption. The near-capture median fell from
1,132,809,012 B to **1,126,189,864 B**, a saving of **6,619,148 B
(0.58%)**. Both candidates came in below both controls. The candidate
median remains 626,189,864 B above 500 MB.

### Map LibJS arguments without per-call V maps

`df5960381` replaces the mapped arguments object's `map[u32]int` with a
dense binding list and its repeated-name `map[string]bool` with direct
name comparisons. The `callee` key and `arguments` binding name are shared.
A `-prealloc -gc none` probe ran 20,000 calls of each function after a
warm-up. Allocation per call fell from 3,041 to 1,569 B for a sloppy
three-parameter function, from 1,537 to 1,121 B with no parameters and
from 753 to 609 B in strict mode. Arguments tests passed with Boehm,
`-gc none` and preallocation. No page measurement yet.

### Write LibJS environment bindings without a Reference

`1b2ba4ede` stops building a `Reference` for `set_binding` and
`initialize_binding`. An environment reference heap-copied its
`[[ReferencedName]]`, so each write to a captured, global or
script-level binding allocated 32 B. `put_binding_in_frame()` walks the
same HasBinding chain and calls SetMutableBinding or InitializeBinding
directly. `VOX_LIBJS_REFERENCE_BINDING_WRITES=1` restores the reference
path in the same executable. A `-prealloc` probe of 10,000 writes went
from 32 B to 0 B per write for captured variables, global `var`,
global `let` and undeclared sloppy names. The probe also found that plain
calls, local writes and binding reads allocate nothing.

Sixty of 63 binding, scope, `with`, eval, global and closure test files
passed. `native_binding_read_test:22`, `global_value_bindings_test:10`
and `object_constructor_test` failed identically with the reference
path restored, so they predate the change. The new
`binding_writes_test.v` passed with Boehm, `-gc none`, preallocation
and the control path.

### Iterate LibJS for-in without per-loop maps and wrapper objects

`dbae260bc` makes the for-in iterator an interpreter-private register
cell instead of an `Object` with a full `ObjectSlots` record. Visited
names stay in a linear list up to 32 entries before the hashed maps.
A level ends the loop once it and every later prototype are plain
ordinary storage without enumerable string keys. While that holds for
the rest of the chain, a level marks processed positions in a 64-bit
mask instead of recording names. If a prototype gains properties
mid-loop, it backfills them. React's element factory runs for-in over
every element's props. A `-prealloc` probe of 10,000 loops over a
two-key object allocated 352 B per loop, down from 3,120 B. Focused
for-in, object creation, proxy, own-keys and iterator tests passed with
Boehm, `-gc none` and preallocation. They include mid-loop prototype
mutation, deletion before a key is reached, an 80-key receiver and
class instances. The change has no same-binary control.

#### Archived GitHub with compiled LibJS

Managed receipt `20261128-142645-809d2a93` built `dbae260bc` with
single-unit C `-prod` preallocation. Its source-input SHA-256 was
`ba612897faa1e7702c3abaa48f0e7012b8cdd92fa5ea0bc2d4e8944249a72bc9`
and executable SHA-256
`6753997ebc7425875a121957a320c91baa919f0f793ffd7036db0c48fcfec35f`.
Both arms contain the for-in change; the control restores reference
binding writes. The seed produced 1,536 native records and warm visits
used the 128-record library
`f45642c0e3084ddd420d4a1b2b3b38ce20fc032c631576cfd7b29df66360d64d`.
Its guard reported the expected remaining children with a zero browser
exit. Control 1 rendered the reference PNG but repeated the two vinix
screenshot redirects, so the 152-response gate rejected it. Control 3
replaced it.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard peak RSS (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control 1 | rejected: 154 responses | | | | |
| Candidate 1 | 1,113,115,432 | 1,368,608,272 | 65.99 | 1,298,169,856 | 7.28 |
| Candidate 2 | 1,107,479,312 | 1,357,614,584 | 65.92 | 1,284,636,672 | 5.85 |
| Control 2 | 1,118,374,696 | 1,371,868,712 | 65.98 | 1,297,793,024 | 5.87 |
| Control 3 | 1,115,704,104 | 1,368,067,624 | 65.98 | 1,297,022,976 | 23.41 |
| Candidate 3 | 1,102,416,656 | 1,354,452,472 | 66.13 | 1,284,276,224 | 22.15 |

The accepted visits matched the exact content and PNG, evaluated all 81
modules and hit all 128 native records with JavaScriptCore
uninitialized. Browser, controller and guard exits were zero with PID
adoption. Binding writes lowered the median from 1,117,039,400 B to
**1,107,479,312 B**, saving **9,560,088 B (0.86%)**. Every candidate
was below both accepted controls. The candidate median is 607,479,312 B
above 500 MB, and 18.7 MB below the `e1592dfd8` candidate median from a
separate build and time.

### Allocate LibJS string code units once

`f25dc9dc5` stores string code units without a V array data header.
Each V array allocation reserves a 32 B header, so a five-unit string
used 48 B for 10 B of text. String constructors no longer copy text
built for them: `adopt_string()` keeps fresh storage at 39 call sites
that passed it to `create_string()`. Short ASCII text is widened directly
into the string's storage, integral numbers below 2^53 format their
digits directly, and `PropertyName.to_value()` shares the key's immutable
units. A `-prealloc` probe of 10,000 iterations each measured:
`String(i)` 272 to 47 B, `s+"x"` 48 to 16 B, `"k"+n` 128 to 16 B, a
template with two substitutions 144 to 80 B, `s+t` 96 to 64 B and
`s.slice(1,3)` 48 to 16 B. A fixed V array whose element address is
taken is copied to the heap, so stack buffers would not reduce these
costs.

`45a05a4c3` records `%Function.prototype%[@@hasInstance]` on the realm.
An unmodified default handler runs OrdinaryHasInstance directly instead
of a generic call with a one-element argument list. The `prototype` key
is the shared constant. `instanceof` went from 144 B to 0 B per check
for functions and classes.

Twenty-five focused string, number, JSON, RegExp replacement, UTF-16,
own-key, for-in and instanceof test files passed with preallocation
and Boehm. The existing `instanceof_test.v` keeps its cases and adds
default-handler, override, bound, non-object prototype and non-callable
cases.

#### Archived GitHub with compiled LibJS

Managed receipt `20261128-151711-8921210c` built `45a05a4c3`. Its
source-input SHA-256 was
`079ad99bb323385a13d54ac9b6c4fca5d293d8520d5f6fa790343b02c6e75945`
and executable SHA-256
`6e2d2d37064d61e20f34e02b3a58526f9c9868cd07916b872913c0ba28c9df17`.
The seed produced 1,397 records. Warm visits used the 128-record library
`278f8a07fdf7684796e433adf090f3c09b2fae235fe884da99958be267033101`.
The two changes have no same-binary control. The table compares them
with the `dbae260bc` cohort above, which used a different build at a
different time. Control arms restore reference binding writes in both
builds. Control 2 repeated the two vinix screenshot redirects and failed
the 152-response gate.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard peak RSS (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,090,882,296 | 1,340,444,128 | 65.91 | 1,268,416,512 | 5.82 |
| Candidate 1 | 1,079,266,064 | 1,328,811,536 | 65.87 | 1,258,012,672 | 7.05 |
| Candidate 2 | 1,080,380,200 | 1,332,203,024 | 66.18 | 1,265,139,712 | 9.73 |
| Control 2 | rejected: 154 responses | | | | |
| Candidate 3 | 1,081,068,280 | 1,329,335,800 | 66.04 | 1,259,159,552 | 13.20 |

The accepted visits matched the exact content and PNG, evaluated all 81
modules and hit all 128 native records with JavaScriptCore
uninitialized. Browser, controller and guard exits were zero with PID
adoption. The candidate median was **1,080,380,200 B**, 27,099,112 B
(2.45%) below the `dbae260bc` candidate median. The control arm moved by
a similar 26,157,104 B, from a 1,117,039,400 B median to 1,090,882,296 B.
The candidate median remains 580,380,200 B above 500 MB.

### Defer resolving functions of intrinsic promise capabilities

`9391fb70f` creates the promise directly when NewPromiseCapability
receives the unmodified intrinsic `%Promise%`. It keeps the shared
`[[AlreadyResolved]]` record without creating the two native resolving
functions. Engine and host callers settle the capability with
`settle()` or `settle_value()`, which perform the resolving functions'
steps, including self-resolution in the functions' realm and thenable
jobs. `resolve_function()` and `reject_function()` create the functions
on first use with the same record, as `Promise.race`, `Promise.all` and
`Promise.withResolvers` require. The fields are private, so every libjs
and libjsdom reader uses these methods.
`VOX_LIBJS_EAGER_PROMISE_RESOLVERS=1` restores the executor path in the
same executable.

A `-prealloc` probe per operation measured `Promise.resolve` at 480 B
(2,102 B with the control), `then` at 782 B (2,671 B), an async call at
1,360 B (2,672 B) and an async call with `await` at 4,169 B (7,684 B).
`Promise.withResolvers` grew from 2,368 to 2,780 B because it creates
both functions plus the deferred record. The probe loops do not drain
the job queue. Promise, async, dynamic import and combinator tests
passed with preallocation and Boehm; the new test checks that `settle()`
and materialized functions share `[[AlreadyResolved]]` in both orders.
`promise_job_limits_test:18` failed identically with the control.

#### Archived GitHub with compiled LibJS

Managed receipt `20261128-153801-77c01582` built `9391fb70f`, with
source-input SHA-256
`d64c84728e7cf30bfeed76112a0a1cd61ae567f1fe35716d3b9d09c1dac9d28f`
and executable SHA-256
`3dab922a2ae07304cd64b5ce889037bac8b53c15e45d1b9c980e2f0a78c7cb2c`.
The seed produced 1,408 records with the expected remaining children.
Warm visits used the 128-record library
`90fd287a92a9b4ecd5f697d6a582e208084864f610da0c6e84f93527032697f6`.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard peak RSS (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,084,279,520 | 1,332,579,808 | 65.89 | 1,261,338,624 | 2.07 |
| Candidate 1 | 1,082,526,432 | 1,331,842,480 | 65.85 | 1,260,027,904 | 1.89 |
| Candidate 2 | 1,076,579,016 | 1,325,747,680 | 65.86 | 1,253,933,056 | 1.49 |
| Control 2 | 1,084,787,472 | 1,328,942,584 | 65.87 | 1,255,571,456 | 2.09 |
| Control 3 | 1,078,545,168 | 1,331,777,016 | 65.84 | 1,258,258,432 | 1.96 |
| Candidate 3 | 1,082,657,528 | 1,333,153,272 | 65.83 | 1,261,256,704 | 1.74 |

All six visits matched the content, PNG and 152 responses, evaluated all
81 modules and hit 128 native records with JavaScriptCore uninitialized.
Browser, controller and guard exits were zero with PID adoption. The
median fell from 1,084,279,520 B to 1,082,526,432 B, only 1,753,088 B
(0.16%). Control 3 was below two candidates, so the replay does not
establish a page-level saving: the archived page creates few promises.

### Pack Object flags and move exotic records out of line

`0c6c3f693` places `extensible`, `immutable_prototype` and
`is_arguments_object` in the value tag's first word. Each had occupied
an 8-byte slot between pointer fields, so `Object` shrank from 272 to
248 B.

`683704784` moves `host_properties`, `legacy_platform_object`,
`promise_record`, `array_buffer` and `typed_array` (88 B of options)
from every Object into `ObjectExoticSlots`, beside the proxy, arguments,
generator, string and array-iterator records. Ordinary objects share the
empty record; writes go through `mut_exotic_slots()`. Readers outside
libjs use `exotic_object_slots()`. Object shrank from 248 to 160 B and
`CallableObjectStorage` from 352 to 264 B. A promise, DOM wrapper or
buffer object now pays a 168 B exotic record. `451cd9aea` (measured
separately) moves the lookup accelerators into `ObjectSlots` and the
RegExp payload into the exotic record. Own-property lookup tests a
`has_indexed_properties` flag in the first word, so Object is 120 B.

The whole browser type-checks with the production defines in 30 s at a
5.3 GB peak. It runs `v -check` with the production `-d` flags and module
paths, but without `-prealloc`. Test files and other operating systems'
files are not covered. A bulk rewrite had changed the module constant
`webgl.array_buffer` in two browserjs tests; that change was reverted.

#### Archived GitHub with compiled LibJS

Managed receipt `20261128-161053-37b470bf` built `683704784`, with
source-input SHA-256
`a3c4791ad927e7245118e0747e5b0f2f1b5bd0cd49d183f2b4b36a174bf75900`
and executable SHA-256
`2e38029266ccedf55f46a5cdd2b3392fff539105b39915c5aff2b7ecf158b66f`.
The seed produced 1,536 records. Warm visits used the 128-record library
`4e7c5d1566633ad04b74d1fa47fe00756df1c59e624b1cb6736842537c092ed6`.
Controls restore eager promise resolving functions. The layout changes
have no runtime control; compare both arms with the `9391fb70f` cohort.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard peak RSS (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,048,742,672 | 1,302,105,592 | 65.95 | 1,231,732,736 | 8.05 |
| Candidate 1 | 1,047,857,936 | 1,297,616,352 | 65.95 | 1,227,259,904 | 6.42 |
| Candidate 2 | 1,048,251,152 | 1,289,604,648 | 66.60 | 1,223,081,984 | 16.84 |
| Control 2 | 1,049,119,456 | 1,309,462,008 | 66.75 | 1,227,177,984 | 15.10 |
| Candidate 3 | rejected: content | | | | |
| Control 3 | 1,054,247,720 | 1,303,203,344 | 65.85 | 1,230,782,464 | 3.47 |
| Candidate 4 | 1,053,805,280 | 1,304,382,944 | 65.84 | 1,233,010,688 | 2.46 |
| Candidate 5 | 1,050,430,128 | 1,301,499,288 | 65.89 | 1,231,011,840 | 2.20 |
| Candidate 6 | 1,052,068,528 | 1,300,827,568 | 65.91 | 1,229,750,272 | 2.70 |
| Candidate 7 | 1,050,888,928 | 1,301,745,096 | 65.88 | 1,230,438,400 | 2.50 |
| Candidate 8 | 1,048,496,912 | 1,298,189,840 | 65.90 | 1,227,423,744 | 2.77 |
| Candidate 9 | 1,046,776,592 | 1,297,010,216 | 65.85 | 1,223,786,496 | 3.43 |
| Candidate 10 | 1,052,560,096 | 1,303,399,904 | 65.84 | 1,232,240,640 | 2.73 |

Candidate 3 rendered folder row 3 without its relative commit date
(`Nov 7, 2026`), and the content gate rejected it. All 81 modules still
evaluated, and no native error was reported. Seven more candidate visits
on the same executable matched exactly. Twelve deferred-resolver visits
across two builds produced one such failure; the eager arms produced none
in about 13. The default `host_make_job_callback` captures no execution
context, so direct settlement leaves job callbacks unchanged. The
evidence points to a capture-time race in the element's rendering, not
an ordering change. The other visits matched content, PNG and 152
responses with zero exits and PID adoption.

The control median fell from 1,084,279,520 B (`9391fb70f`) to
1,049,119,456 B, and the candidate median from 1,082,526,432 B to
**1,050,430,128 B**: about **32-35 MB (3.0-3.2%)** for the two
Object layout commits, with controls and candidates moving alike. The
candidate median is 550,430,128 B above 500 MB.

#### Lookup accelerators out of line

`451cd9aea` moved `property_lookup_hints` and `indexed_properties` into
`ObjectSlots` and the RegExp payload into the exotic record (Object 120
B). Its archived cohort on receipt `20261128-163442-206be068` had
medians of 1,056,394,000 B (controls) and 1,054,198,472 B (candidates).
That was 4-7 MB above `683704784`, although Object was 40 B smaller:
every object with eight or more properties receives lookup hints and
therefore allocated a 416 B slots record. `31101f542` keeps the hints
on the Object as a nullable 8 B pointer. Only the complete key index of
indexed prototypes and very large objects stays in `ObjectSlots`. Object
is 128 B and `CallableObjectStorage` 232 B.

The `31101f542` cohort on receipt `20261128-165316-181ae6e1` measured
controls at 1,053,018,848, 1,054,100,192 and 1,060,473,568 B and
candidates at 1,053,084,384, 1,059,408,584 and 1,089,260,256 B. All
six visits passed content, PNG, request and exit gates. The medians,
1,054,100,192 and 1,059,408,584 B, are 3-5 MB above `683704784`. Today's
cross-build variation has been about ±5 MB, so the replay shows no
page-level gain from the 160 to 128 B step. The third candidate was a
35 MB outlier. Indexed prototypes now pay a 400 B slots record. The
saving per ordinary object remains, but these replays do not measure
it.

### Release LibJS syntax trees of idle large sources

`ed5046af8` and `aee631f45` let a large script or module drop its
syntax trees once compiled code stops asking for function bodies.
`parse_source_releasable()` parses each source of 16 KB or more into a
detached thread scratch scope. Module workers parse there too, and the
main thread discards the scope. Function records and per-parse interned
names live outside the scope. On release, each record keeps what calls
of an already compiled body read: identifier parameter skeletons, bound
names of complex lists, and simple-parameter, arguments and
field-initializer flags. A first compile afterwards parses the same text
again and attaches the new bodies by function-table index after checking
every source range. Class field initializers and static blocks are
re-attached by start offset. Script and module compilation and every
module program reader parse again first. Module requests, import
bindings and namespace export names own their strings. The prealloc idle
cleanup releases sources that the VM has not compiled from for 3 s after
the document completes. `VOX_LIBJS_KEEP_SYNTAX=1` parses as before.

All 51 releasable sources among the 87 scripts of the previous GitHub
fixture parsed again with identical function records (24,427 functions)
under the production prealloc runtime with released scopes poisoned.
Their syntax scopes held 202,973,177 B. Unit tests cover compiled code
after release, functions first compiled afterwards, repeated cycles,
classes, object literals, regexps, generators, modules linked against
released dependencies, worker parses and idle timing, with released
scopes poisoned. All 100 upstream AST fixtures matched. The full libjs
suite (494 files, preallocation) passed except tests that also fail at
`d87a3269a` or have stale fixtures: `call_argument_workspace` (threshold
fixed in `6443e67a1`), `date_locale_string`, `fast_push`,
`global_value_bindings`, `intl_date_pattern`, `intl_date_time_format`,
`legacy_named_setters`, `native_binding_read`, `native_compile_workspace`,
`native_entry_cache`, `number_scientific`, `object_constructor`,
`promise_job_limits`, `super_property_execution` and `typed_array_find`.
The first browser build (`ed5046af8`) used single-thread platform arenas
and panicked in the module parse workers; `aee631f45` fixed this before
any measurement.

#### Fresh GitHub fixture

The previous archive's manifest, audit reference and request logs were
removed during disk cleanup, so this comparison uses a new recording. A
live LibJS visit to `github.com/vlang/v` filled a private HTTP cache at
20:33. `tools/page_archive.py` sealed it with every cached URL as an
optional request. The JSON endpoints (`latest-commit`,
`tree-commit-info`, `overview-files/master`, `_sidebar` and others) and
nine lazily imported chunks were then fetched with `curl`, sending the
JSON request headers for the endpoints. The manifest SHA-256 is
`635c73a790f053b949275a443298b5baf8fd5af2ed28e48719fdc9acfdafd70a`
(171 responses). A replay visit requests 140 URLs and evaluates 73
modules; one avatar is absent. Results on this fixture are not
comparable with the earlier one.

Managed receipt `20261128-202307-20574e4b` built `aee631f45`
(single-unit C `-prod` preallocation, source-input SHA-256
`6e038a81153ac1b33be4fcfab1a1ee1c0409c0a35de54efa78653a6d987b9528`,
executable SHA-256
`a72dc8e1c5b31760b8bbe1da4c080b59bc1eb0e17bf1ad03afb9862f0416b759`). The
seed produced 768 native records. Warm visits used the 128-record
library `cb866e24f1381e5eda5b642ae090b03c7f83ded154edbbd46ffa331a712644b0`.
Controls set `VOX_LIBJS_KEEP_SYNTAX=1` in the same executable.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Guard peak RSS (B) | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,118,931,824 | 1,355,370,072 | 66.92 | 1,285,865,472 | 15.81 |
| Candidate 1 | 941,247,272 | 1,378,438,648 | 65.97 | 1,306,394,624 | 10.06 |
| Candidate 2 | 956,861,320 | 1,389,661,856 | 65.97 | 1,320,140,800 | 6.75 |
| Control 2 | 1,120,930,600 | 1,370,754,600 | 65.97 | 1,299,824,640 | 7.34 |
| Candidate 3 | 938,797,840 | 1,374,735,936 | 65.93 | 1,310,212,096 | 5.87 |
| Control 3 | 1,106,512,656 | 1,357,663,760 | 66.01 | 1,288,683,520 | 4.59 |

Every visit matched the seed's 140-request multiset and audited
content, evaluated all 73 modules with JavaScriptCore uninitialized, and
exited zero. Candidates 1 and 3 and Control 3 hit 127 of the 128
native records and failed that strict gate; the miss occurs in both
arms. PNGs differ from Control 1 by 434 to 888 pixels. In every visit,
including controls, those pixels lie in one 11-pixel band at y = 331,
the latest commit's relative time.

The near-capture median fell from 1,118,931,824 B to **941,247,272 B**,
saving **177,684,552 B (15.9%)**. Every candidate was at least 149 MB
below every control. The peak through 60 s is unchanged because sources
are released only after the page settles. The candidate median remains
441,247,272 B above 500 MB.

### Regex engines, frame buffers, object shapes and the idle syntax release

These slices continue on the fresh fixture above. A base-arena
allocation sample (diagnostic build, `-d prealloc_alloc_hook`) of one
visit attributed 12.6 MB to compiling engines for runtime
`new RegExp(source, flags)`, 25.4 MB to frame value buffers and 12.4 MB
to converting objects to dictionary storage.

- `f5857a27e` shares compiled engines between runtime RegExp objects
  through a bounded, direct-mapped VM table keyed by source and flags.
  Literal regular expressions already shared one engine per site. A
  call costs 544 B instead of 4,224 B for a short pattern and 21,808 B
  for a long one. `VOX_LIBJS_COMPILE_EVERY_REGEXP=1` compiles every time.
- `8dd96611e` keeps frame value buffers below 64 KiB that leave the
  64-entry retired list. `prealloc_discard_pages()` releases nothing at
  that size, so such a buffer was lost and the next frame of its layout
  allocated a new one. They now go to a per-capacity intrusive free
  list. `VOX_LIBJS_DROP_SPARE_FRAME_BUFFERS=1` drops them as before.
- `5b8a1e00c` raises the per-realm shape transition limit from 2,048 to
  16,384. Without a collector no transition dies, so after 2,048 every
  new layout used dictionary storage: a 5-property literal grew from
  208 B to 400 B, a 10-property one from 240 B to 592 B. A chain of
  added keys now extends its parent's metadata buffer instead of
  copying the prefix at every step. 1,000 objects with distinct 10-key
  layouts cost 4.47 MB of shapes and storage against 2.65 MB in
  dictionary storage, so map-like objects pay more; repeated layouts
  pay less. `VOX_LIBJS_SMALL_SHAPE_CACHE=1` restores the old limit and
  copying.

#### The idle syntax release had stopped applying

On the `f5857a27e` bundle (managed receipt `20261128-220847-d42e8bf5`)
single visits measured 1,076,038,488 B with every change, 1,141,230,424 B
with `VOX_LIBJS_COMPILE_EVERY_REGEXP=1` and 1,054,690,112 B with
`VOX_LIBJS_KEEP_SYNTAX=1`. Releasing syntax had become 21 MB *worse*
than keeping it, and the footprint stayed flat from 15 s to capture. The
idle cleanup runs once per burst of document work. It skipped every
source compiled from within the previous 3 s, and nothing scheduled
another cleanup on a settled page, so whether syntax was released
depended on when the last function compiled. `b48b3eeeb` reports each
release with `VOX_LIBJS_SYNTAX_DIAGNOSTICS=1`. `11c119d92` schedules a
follow-up release for the time the earliest skipped source becomes
idle. A seed visit with it logged ten releases until all 48 registered
sources were released.

The released scopes then crashed a capture: the audit's list of pending
native executables read an executable name that pointed into a freed
scope. Class names, function names and other identifiers built by
`make_identifier()`, and the scope collector's local variable names, were
copied into the parse arena while other identifiers were interned
outside it. `1470b8d49` interns them too. A unit test compiles each kind
of name, releases the syntax with the scope poisoned and reads every
executable's names; all 100 upstream AST fixtures still match.

#### Measurements

Each cohort used a fresh seed and alternating launches on one
executable. Native-record and content gates are those described above.

Frame buffers and shapes, managed receipt `20261128-223311-e8d4dc5f`
(`eb70d99b5`). Every visit set `VOX_LIBJS_KEEP_SYNTAX=1` to keep the
timing-dependent release out of the comparison. Controls set
`VOX_LIBJS_DROP_SPARE_FRAME_BUFFERS=1` and
`VOX_LIBJS_SMALL_SHAPE_CACHE=1`. All four visits hit 127 of the 128
native records; the miss occurs in both arms.

| Trial | Near capture (B) |
| --- | ---: |
| Control 1 | 1,084,246,776 |
| Candidate 1 | 1,056,131,856 |
| Candidate 2 | 1,055,116,072 |
| Control 2 | 1,095,224,128 |

The candidates saved about 34 MB (3.1%).

Syntax release with the follow-up timer and interned names, managed
receipt `20261128-231634-169bc554` (`1470b8d49`, executable SHA-256
`81d75ac0490baf6d211e65bd92b5538805aa6a67143f5a6db1e9932dbae08b72`).
Controls set `VOX_LIBJS_KEEP_SYNTAX=1`. Every visit, including the seed,
set `VOX_LIBJS_SYNTAX_DIAGNOSTICS=1`, passed every gate (128 native hits,
the seed's request multiset and content) and exited zero. The host's
one-minute load was 22 to 27 because other sessions were building.

| Trial | Near capture (B) | Peak through 60 s (B) | PNG delivery (s) | Main-thread arena used (B) | Document arena used (B) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 1,065,716,520 | 1,313,705,512 | 66.05 | 607,498,525 | 288,519,601 |
| Candidate 1 | 886,016,832 | 1,325,125,184 | 65.94 | 442,958,831 | 281,745,825 |
| Candidate 2 | 886,983,488 | 1,323,224,640 | 65.89 | 443,444,777 | 281,714,429 |
| Control 2 | 1,088,342,824 | 1,334,169,104 | 65.99 | 623,763,704 | 293,613,998 |

The candidates median is **886.5 MB**, 190.5 MB (17.7%) below the
controls and 54.7 MB below the earlier 941,247,272 B candidate median
(cross-build). The arena columns come from the capture audit's new
`arena_census` and `document_arena` fields (`eb70d99b5`, `c5f3293e1`).
macOS reports more than 99% of the footprint as untagged anonymous
memory, so a footprint dump cannot split arenas. With the syntax
released, the main thread's arena chain holds about 443 MB and the
document arena about 282 MB, about 82% of the footprint between them.
The page remains about 387 MB above 500 MB.

### Where the remaining memory is

A diagnostic build (`VOX_PREALLOC_SAMPLER=1`, `-prod`; the non-`-prod`
single-unit `-O3` compile exceeds the 12 GiB guard) of `10fdbee63`
sampled one visit every 16 KiB. `889eb1ab7` lets the sampler also record
scoped allocations by scope (`VOX_PREALLOC_SAMPLE_SCOPED_OUT`), and
`ebf8781b2` names the document arena's scope in the capture audit, so
its samples can be selected.

- The main thread's base arena received 413.5 MB of sampled
  allocations (523 MB before the regex, frame and cache-key fixes).
  The largest sites: `Object.create` 25.8 MB, `call_body` (mostly call
  environments captured by closures) 22.2 MB, callable objects 18.5 MB,
  UTF-16 conversion 18.4 MB (9.6 MB of it each compiled script's or
  module's source copy), bytecode publication 16.1 MB, function objects
  14.1 MB, declarative environments 12.2 MB.
- The document arena received 233.9 MB: CSS 107.7 MB and layout
  82.4 MB. Converting the 2.56 MB of fixture stylesheets into rules took
  44.8 MB and building the rule cache 22.4 MB; style computation 33.3 MB,
  formatting-context layout 50.4 MB and display-list recording 35.3 MB.

Three follow-ups came from the base-arena sample:

- `51243ef14` forms native-cache record paths in a scratch scope
  (4.6 MB of joined paths, one per executable).
- `ac32176c1` keeps Intl date pattern selections and loaded time zones
  per realm. Every `DateTimeFormat`, including the one each Date
  `toLocale*String()` call creates, parsed and scored all candidate
  patterns and loaded the system zone file. A construction fell from
  21.2 KB to 14.0 KB; the sample attributed 14.5 MB to constructions.
- `9050d0cc0` uses module constants for RegExp property keys that
  `replace` and `exec` built from string literals per call or per match,
  and starts the replacement output at the input's length. A short
  global replace fell from 1,792 to 1,376 B, `re.exec` from 1,056 to
  816 B.

Managed receipt `20261129-001428-814cca08` built `9050d0cc0` (executable
SHA-256 `d7149846ea4aafac7a405852a597f624fffb0ebe5b85df9f1630c8f9893ea056`).
Three default visits after a fresh seed passed every gate:

| Trial | Near capture (B) | Main-thread arena used (B) | Document arena used (B) |
| --- | ---: | ---: | ---: |
| Visit 1 | 868,485,928 | 429,963,244 | 278,593,747 |
| Visit 2 | 885,295,912 | 434,782,244 | 288,863,136 |
| Visit 3 | 867,535,656 | 425,532,650 | 281,713,458 |

The median, **868.5 MB**, is 18 MB below the `1470b8d49` candidates
(cross-build, no same-binary control) and 368.5 MB above 500 MB. The
two arenas hold about 80% of it. Because the preallocation runtime never
reclaims the base arena, dead JavaScript objects stay resident; the
remaining single sites are 1% to 3% each.

### Collecting dead JavaScript objects

`8327efc98` adds an opt-in collected heap for JavaScript-time
allocations to preallocation builds (`VOX_BUILD_JS_HEAP=1`, which builds
with `-d vox_js_heap`). While LibJS executes, the staged runtime serves
main-thread base-arena allocations from V's bundled libgc, and it
registers every arena block. A collection scans all arena memory, the
main stack and data segments as conservative roots and runs only at the
browser's idle cleanup. `VOX_JS_HEAP=0` turns the heap off in the same
executable.

The whole libjs suite passed with the heap and a collection every 4 MB
of routed allocation during execution, except the 14 tests that already
fail. In the unit test, 200,000 churned objects (212 MB) shrink to 3 MB
after collection, with the retained objects, arrays and closures intact.

A private `-prod` single-unit build of `e61084b80` plus the uncommitted
change (executable SHA-256
`d48563444602cd151597d3d36f7abd4e1a7926e0ecaa8e083a2b240825e448b1`)
ran on the fixture after a fresh seed. Every visit passed the gates.

| Trial | Near capture (B) | Main-thread arena used (B) | Collected heap after collection, live / mapped (B) |
| --- | ---: | ---: | ---: |
| Control 1 (`VOX_JS_HEAP=0`) | 892,832,600 | 441,250,434 | — |
| Collected 1 | 1,003,768,688 | 87,749,340 | 255,197,184 / 369,426,432 |
| Control 2 | 873,646,912 | 425,444,981 | — |
| Collected 2 | 1,010,895,752 | 86,571,560 | 254,115,840 / 369,950,720 |

JavaScript-time allocations moved out of the main arena, and the one
collection before capture freed about 115 MB of the 370 MB heap
(libgc: 116,651,008 B freed in 109 ms). Only 2.6 MB of it could be
unmapped: the freed objects are spread across partly used blocks, and
libgc keeps 24 MB of its own metadata. The page's footprint therefore
grew by about 120 MB. About two thirds of what JavaScript allocates
while this page loads is still reachable at capture, so the live object,
closure and bytecode sizes remain the lever. Letting libgc also collect
while allocating aborted on this page (`Too many retries in
GC_allocobj`); that mode was removed. The build default stays off.

#### Collecting while the page loads

`6a41ad55a` collects at the end of a top-level JavaScript task once 16 MB
were routed since the last collection, and inside an allocation after
64 MB. Three changes made frequent collections work. libgc is built with
`NO_BLACK_LISTING`: stale words in the arena roots had black-listed most
freed blocks, and allocation aborted with `Too many retries in
GC_allocobj`. Every V thread registers with libgc. WeakRef targets stay
held until the next idle collection: GitHub keeps restored query data
behind WeakRefs, and collecting at every task end made it fetch
`_sidebar` a second time. A retained-allocation sample (`545d2a570`) had
shown that only 183 MB of the 400 MB sampled was still reachable, against
libgc's 254 MB of partly used blocks.

A private `-prod` single-unit build of `545d2a570` with the change
(executable SHA-256
`bbb6415284c7a5b198fafa25bd4e039cff3ebc62d84180add54b51e9893da7ce`)
ran four alternating pairs after a fresh seed; controls set
`VOX_JS_HEAP=0` in the same executable. Every visit passed the gates.

| Trial | Near capture (B) | Peak through 60 s (B) | Collections | Collection time (ms) |
| --- | ---: | ---: | ---: | ---: |
| Control 1 | 870,058,792 | 1,302,728,280 | — | — |
| Candidate 1 | 728,779,464 | 1,176,047,048 | 11 | 1,332 |
| Candidate 2 | 730,335,968 | 1,187,057,144 | 11 | 1,440 |
| Control 2 | 871,943,000 | 1,308,626,520 | — | — |
| Control 3 | 891,407,168 | 1,338,920,488 | — | — |
| Candidate 3 | 728,156,896 | 1,175,293,408 | 12 | 1,268 |
| Candidate 4 | 729,926,272 | 1,180,847,488 | 11 | 1,797 |
| Control 4 | 863,046,488 | 1,312,050,680 | — | — |

The near-capture median fell from 871,000,896 B to **729,352,868 B
(-16.3%)**; the highest candidate is 133 MB below the lowest control.
The main thread spends 1.3 to 1.8 s in collections per load. Earlier
single visits of the same mechanism measured 718 MB with collections
inside execution every 16 MB and about 757 MB with task-end collections
every 16 MB; task-end intervals of 2 to 8 MB triggered the WeakRef
refetch before targets were held. The libjs suite passed with a 4 MB
stress interval except the 14 tests that already fail; ChatGPT's archived
home page with a 1 MB stress interval and 15 script-free site archives
captured pixel-identical documents with the heap on and off.
`0b6af26b2` makes the heap the production default. The candidate median
is 229 MB above 500 MB.

### Arena census, syntax re-release and the collected document arena

A capture-time dump (`VOX_CAPTURE_ARENA_BLOCKS_PATH`, `8fb28ca69`,
`28b47b498`, `bf90f1a17`) lists every arena block with its scope, label
and resident bytes before and after the bump pointer. Joined with a
`vmmap -interleaved` listing, it attributed 526.5 MB of the 726.6 MB dirty
footprint to arena blocks and 159.5 MB of untagged memory to the collected
heap and libgc. Scope labels first came from a main-thread map, and
reused scope addresses carried stale labels ("Fetch cache body", "LibJS
parser scope analysis"); the locked C table that also labels thread
scratch scopes and forgets freed scopes showed:

| Scope | Resident (MB) |
| --- | ---: |
| Document arena | 283.8 |
| Thread base arenas (used / past cursor) | 95.5 / 16.8 |
| LibJS syntax | 70.1 |
| Paint tree projections | 9.9 |
| Retained block snapshots | 9.4 |
| Reset scratch arenas past their cursors | about 23 |

- `818530871`: two sources first compiled from after the last idle release
  (113 KB and 441 KB) were parsed again and never released; the VM now
  asks the embedder to schedule another release
  (`host_wants_syntax_release`).
- `9ef33399f`: reset arenas that keep warm pages are listed and trimmed
  past their cursors at the idle cleanup, together with the main thread's
  base block.
- `b0eccf7d4`: the document arena's allocations come from the collected
  heap, so outgrown layout, style and display-list structures are
  collected. On a private build, visits with collections forced every
  4 MB inside layout (up to 394 per load) captured pixel-identical documents
  on fifteen site archives and the archived ChatGPT home page.

The shared production bundle of `b0eccf7d4` (executable SHA-256
`8ef4a3d5147589d6cecabd6f3a1c41517d1f386cf704c298c8e87822e49c8660`)
ran alternating visits after a fresh seed. Controls set
`VOX_JS_HEAP_DOCUMENT=0`. A newer build of the same commit replaced the
bundle after four visits, so the last pair was rejected.

| Trial | Near capture (B) | Peak through 60 s (B) | Native hits |
| --- | ---: | ---: | ---: |
| Control 1 | 715,836,032 | 1,181,896,064 | 127/128 |
| Candidate 1 | 633,588,304 | 1,130,007,888 | 128/128 |
| Candidate 2 | 647,826,072 | 1,110,543,480 | 127/128 |
| Control 2 | 703,023,792 | 1,182,502,344 | 128/128 |

Three default visits of `9ef33399f` (before the document arena change)
measured 709.6, 699.4 and 685.0 MB. With the document arena collected the
page measures about 640 MB, 140 MB above 500 MB.

### Empty arena blocks in the root scan (`47aca4593`)

Three default visits of `e97eab860` measured 593.6, 566.3 and 585.3 MB.
Its collected heap held about 320 MB after the last collection, with
little free space, so smaller collector blocks could not help: a private
build with `HBLKSIZE` 4096 instead of 16384 measured 604.3, 611.0, 606.1
and 569.8 MB, and was not kept.

`vmmap` at 60 s split the 589 MB footprint into about 320 MB of collected
heap, 212.6 MB of arena blocks and under 40 MB of everything else. The
block dump showed 75 MB resident past the arena cursors: a 16 MB main
thread base block with nothing allocated in it, two reset paint tree
spares (10 and 12 MB) and dozens of reset style, font and cascade
scratch arenas. The capture audit's new `idle_trims`,
`ms_since_idle_trim` and `idle_trim_pending` fields (`36a8f406a`) showed
16 idle trims per visit, the last about 32 s before capture, and nothing
waiting, so the trimmed pages were coming back.

The collector's root scan pushed a whole block whenever its cursor sat at
its start. Every collection read every page of each reset or fresh block,
which faults the discarded pages back in on macOS, and scanned stale
words from before the reset as references. Empty blocks are now skipped.
The idle trim test now collects after trimming and checks that the
pages stay discarded; it fails on `e97eab860`.

Private single-unit `-prod` builds of the same tree without and with the
fix (executable SHA-256 of the fixed build
`e970481d278adf94ee2fef9b2c77759743bc7c9c9cd2ce4cf32289df07874e3d`):

| Build | Near capture (B) |
| --- | ---: |
| Without fix, visit 1 | 592,562,744 |
| Without fix, visit 2 | 594,659,896 |
| With fix, visit 1 | 534,596,152 |
| With fix, visit 2 | 539,363,896 |
| With fix, visit 3 | 547,375,672 |
| With fix, visit 4 | 537,053,800 |

The median fell by 55 MB (9.3%) to about 538 MB. All four screenshots
were pixel-identical to the seed's and every visit made the same 140
requests. Three visits failed only the native cache gate with 127 of 128
hits, the flake the production bundle of `e97eab860` also showed. The
LibJS suite with collections every 4 MB (`VOX_JS_HEAP_STRESS_BYTES`)
failed only its 15 known tests.

The collected document arena's retained samples (`66dc9faa0`) put CSS
at about 80 MB of the roughly 150 MB it retains: selector graphs about
18 MB, computed styles about 18 MB, rule caches and declarations most of
the rest. Layout retains about 40 MB. The base arena's largest retained
sites are bytecode (16.5 MB) and the UTF-16 copies of module sources
(10.4 MB; uncommitted work in `libjs/frontend.v` covers them). The page
is about 38 MB above 500 MB.

### Mark bits, network work and frame buffers (`79035cf29`, `c49ebbf6d`, `784e18796`)

All results are near-capture footprints of private single-unit `-prod`
builds on the GitHub fixture, four visits after a seed. Every listed visit
captured a screenshot pixel-identical to its seed's and made the same 140
requests; visits that failed only the 127/128 native cache hit gate are
included.

| Change | Before (MB) | After (MB) |
| --- | --- | --- |
| `79035cf29` mark bits instead of mark bytes | 536.6, 534.3, 529.0, 542.4 | 520.3, 526.5, 521.1, 519.6 |
| `c49ebbf6d` main-thread network work collected | 520.3, 526.5, 521.1, 519.6 | 520.7, 491.1, 513.2, 515.6 |
| `784e18796` evicted collected frame buffers dropped | 520.7, 491.1, 513.2, 515.6 | 506.2, 512.0, 513.4, 505.2 |

- Parallel marking kept a mark byte per 16-byte granule in each 16 KB
  block header: 21 MB of collector metadata for a 314 MB heap. Mark bits
  set atomically need 4.9 MB; collection time per load did not grow
  (783-925 ms against 887-992 ms).
- The curl socket action and HTML networking tasks allocated response
  batches and records in the main thread's base arena, which is never
  reset. They now use the collected heap; the base arena fell from 88 to
  77 MB.
- The frame value pool's spare list, which keeps buffers a prealloc arena
  cannot reuse, no longer keeps collected buffers alive.

Each change also passed fifteen site archives and the ChatGPT home page
with collections every 4 MB (1 MB for ChatGPT), pixel-identical to
collector-off visits, and the network change a live github.com/vlang/v
visit with forced collections. `curl_transport_test` and
`curl_scratch_lifetime_test` fail identically on the parent commit.

Three experiments did not reduce the footprint and were reverted:

- Running module parsing and linking in the collected heap moved 26 MB out
  of the base arena, but the collected heap grew by as much: parse trees
  and linked modules stay live (520.4, 514.5, 515.6, 510.9 MB).
- Collecting fetch body-read continuations moved 6 MB the same way
  (512.2, 516.0, 510.4, 516.5 MB).
- A single marker thread (`GC_MARKERS=1`) left the metadata unchanged.

The page now measures about 510 MB. The largest live duplicates left are
the module sources' UTF-16 copies (about 10 MB, made at link time from
`ParsedSource.executable_source`, which is uncommitted work in
`libjs/frontend.v` that this report did not change), compiled bytecode
(15.4 MB; 48-byte instructions and 16-byte source positions), CSS rule and
selector storage (about 80 MB) and retained layout caches (about 40 MB).

### ASCII source units and shared source text (`11bd3d54f`, `57cfe71e4`)

- `11bd3d54f`: an executable's `SourceCode` kept each program as UTF-16
  next to the UTF-8 text its parse keeps for reparsing. For sources of
  16 KB or more whose UTF-8 and UTF-16 lengths are equal (all ASCII), the
  UTF-16 copy is dropped after compilation and function and class source
  text is read from the UTF-8 text. Module linking runs in the collected
  heap, so the dropped copies are freed. Private builds: 506.2, 512.0,
  513.4, 505.2 -> 502.7, 495.7, 517.9, 501.5 MB; main-thread base arena
  77 -> 68 MB.
- `57cfe71e4`: the frontend cache parses the collected text HTML's module
  map already keeps instead of a copy. Private builds: 493.1, 501.6,
  502.1, 499.1 MB; base arena 68 -> 65 MB.

Collecting syntax release (499.1, 504.6, 504.2, 502.5 MB) and sharing the
background preparse's text (507.5, 512.2, 502.2, 502.0 MB) did not
measurably change the footprint and were reverted.

The shared production bundle of `57cfe71e4` (executable SHA-256
`2e16a3502d68841ee4a48850cdcfd428db4316034193f903579886ff8af23c53`,
single C unit, `-prod`, collected heap on by default) ran eight default
visits after a seed. All eight passed every gate: pixel-identical to the
seed, the same 140 requests and 128/128 native cache hits.

| Visit | Near capture (B) | Peak through 60 s (B) |
| --- | ---: | ---: |
| 1 | 508,873,248 | 972,852,224 |
| 2 | 500,812,320 | 974,457,856 |
| 3 | 500,107,784 | 972,639,232 |
| 4 | 495,618,616 | 988,384,568 |
| 5 | 502,024,760 | 971,705,344 |
| 6 | 497,879,584 | 977,751,040 |
| 7 | 500,009,504 | 980,012,032 |
| 8 | 498,027,016 | 967,101,416 |

The median near-capture footprint is 500,058,644 bytes: 500.1 MB, or
476.9 MiB. Four visits measured under 500 MB. The load still peaks near
1 GB before collections and idle cleanup bring it down.

### Unpadded collected objects (`0e7f210b1`, `5e70889c3`)

With all interior pointers recognized, libgc padded every object by a byte
for pointers just past its end; with 16-byte granules that added a granule
to every object whose size is a multiple of 16. `0e7f210b1` defines
`DONT_ADD_BYTE_AT_END` (interior pointers still keep objects alive), and
`5e70889c3` drops the document's selector memo at idle in a collected
arena. Private builds together: 493.1, 501.6, 502.1, 499.1 -> 485.5,
487.5, 491.0, 494.7 MB, with the LibJS suite, fifteen site archives and
ChatGPT under forced collections unchanged.

The shared V was updated to an upstream revision whose `gg.canvas` defines
the Metal float alpha-mask draw Vox staged, and production builds failed
with a redefinition; `f99fd2456` stages Vox's copy only when `gg.canvas`
lacks it. The production bundle of `f99fd2456` (executable SHA-256
`d5e76098e5c038fea0a24014ea94cf7644b1d61d7805f1f032b2d83ca5a88eaf`, built
with that newer V) ran eight default visits after a seed; all passed every
gate (pixel-identical, 140 requests, 128/128 native cache hits).

| Visit | Near capture (B) | Peak through 60 s (B) |
| --- | ---: | ---: |
| 1 | 490,769,000 | 948,538,728 |
| 2 | 490,261,024 | 962,399,232 |
| 3 | 494,127,648 | 962,317,600 |
| 4 | 487,328,336 | 957,762,656 |
| 5 | 488,589,904 | 994,348,296 |
| 6 | 493,423,136 | 952,995,176 |
| 7 | 493,537,848 | 953,797,968 |
| 8 | 483,232,264 | 966,315,344 |

Median 490,515,012 bytes (490.5 MB, 467.8 MiB); every visit is under
500 MB, the highest 494.1 MB. The compiler also changed between this and
the previous production cohort, so part of the difference may come from it.

### The load peak (`39d7b5b80`, `0f0a0fbd3`)

The footprint settles under 500 MB about 7.5 s into the GitHub fixture's
load, but peaks near 950 MB around 3-5.5 s. Timed block dumps
(`VOX_ARENA_BLOCKS_AT`, `39d7b5b80`) at 5.5 s, with a 912 MB footprint:

| Owner | Resident (MB) |
| --- | ---: |
| LibJS syntax trees (`libjs-syntax` scopes) | 206 |
| Collected heap, mapped | 310 |
| Main-thread base arena | 69 |
| Paint tree projections, block snapshots, shaping, layout scratch | about 30 |

The syntax trees are about 40 bytes per byte of the page's roughly 5 MB of
JavaScript; the scope collector's bookkeeping lives in a separate workspace
that each parse releases, so this is the published AST. Idle release brings
them to 5.6 MB by 8 s. Releasing syntax while the page still loads (without
waiting for an idle document) did not lower the peak: sources are still in
use, or used within the 3 s idle period, until the peak passes (peaks 924,
877, 928 MB against 915, 947, 941 MB). Lowering the peak substantially needs
a smaller AST or lazily parsed function bodies.

Before `0f0a0fbd3` the collected heap grew to about 245 MB before its first
collection, because document-arena allocations did not advance the
triggers. Counting them (same binary, alternating visits) moved the settled
footprint from 483.0/492.9/481.4 to 482.4/472.8/475.5 MB and the peak from
971/954/963 to 950/960/943 MB. Collecting every 32 MB in allocation and
8 MB at task end lowered the peak by about 20 MB but added about 1.7 s of
collection per load, and was not kept.

#### What the syntax trees are made of

GitHub's 1,004,825-byte code-view module parses into a 50.5 MB syntax scope
(4,706 functions) plus a 35.2 MB scope-analysis workspace that the parse
releases. A probe allocation hook (`-d prealloc_alloc_hook` with a
test-local C hook) attributed the scope's 47.4 MB of allocations:

| Allocation | MB |
| --- | ---: |
| `Identifier` records, one per occurrence (`make_interned_identifier`) | 5.3 |
| Secondary-operator operands (`Expression.retain_secondary_operand`) | 4.7 |
| Final node lists (object properties, comma expressions, call arguments, statements, declarators, parameters) | 10.4 |
| `parse_secondary_expression` and `parse_call_expression` records | 5.1 |
| Binding patterns and variable declarations | 3.4 |
| The lexer's UTF-16 copy of the source | 2.0 |
| Published scope data (`resolve_identifiers`, `build_function_scope_data`, `ScopeData`) | 3.6 |

Node records are already compact (`Expression` 48 B, `Identifier` 32 B,
`Statement` 88 B), and AST strings can be views into the lexer's units, so
the source copy cannot simply move to the released workspace. A
substantially smaller load peak needs fewer nodes per function, that is,
parsing function bodies only when they first run.

#### Releasing syntax while the page loads (`c2c831616`, `de877d5ca`)

With `VOX_LIBJS_SYNTAX_DIAGNOSTICS=1`, each released source now reports how
many of its functions compiled. Of the 28,493 functions in the fixture's 50
large sources, 4,536 (16%) compiled during the load; four modules (the
538 KB `85486` chunk, `59839`, and the lazy global-navigation and
marketing-header chunks, 21 MB of syntax together) compiled none. Sources
that appear twice in the release log (`core`, `app-runtime`) are one parse
released, parsed again for a later call and released again, not two parses.

Syntax used to stay attached until the document was idle and 3 s had passed
since a source's last compile. `de877d5ca` installs the release hook from the
first frame and releases while the document loads, 1 s after a source's last
compile (3 s once idle; `VOX_LIBJS_SYNTAX_RELEASE_AFTER_LOAD=1` restores the
old policy). Same binary, alternating visits:

| Policy | Load peak (MB) | Sources parsed again |
| --- | --- | --- |
| Release after load | 967, 948, 963, 965 | 2-3 |
| Release 1 s after last use while loading | 944, 974, 904, 915 | 2-3 |

An earlier pairing of the same policy measured 994, 968, 943 against 886,
888, 946 MB. A 500 ms period lowered the peak further (847-875 MB) but
parsed 11-22 sources again per load, so 1 s was kept. Settled footprints and
capture times did not change, and screenshots matched the seed's.

The production bundle of `de877d5ca` (executable SHA-256
`a3e01ef8cb52782f58f8e9c5a36329b684c4873e0a89c80c2d602cbc3da2c5df`) ran eight default visits after a seed:
near-capture footprints 477.2, 473.4, 474.8, 470.4, 471.7, 480.1, 479.7 and
509.9 MB (median 476.0 MB), load peaks 926, 965, 922, 854, 863, 940, 938
and 941 MB (median 931 MB). Two visits failed only known flakes (a
repeated replayed request; 127 of 128 native cache hits). Visits 3-8 differ
from the seed by the same 600 pixels of relative-time text as the cohort
crossed a minute boundary.

#### Cached compiled modules (`1c73b2fbe`, `11b6c0894`)

The native cache is keyed by bytecode, so a hit still needed a parse and a
compile. The compiled-code cache stores a module's released function records,
import and export summary, top level and compiled functions in
`compiled-js` beside the native code, keyed by source text, parse depth,
executable and LibJS settings. A later visit maps the file, links from the
summary and decodes functions on first use. `VOX_LIBJS_CODE_CACHE=0` disables
it. Classic scripts still parse.

Private JS-heap build of the changes (executable SHA-256
`4fbfdfae0e06442deddacfa14c190eb73e1bead917c9304596ba6a9f3d84e141`), one seed and four
pairs on the archived page, with syntax diagnostics on in both arms, the
arms taking turns going first, and the seed's files restored before each visit:

| Visit | Peak (MB) | Settled (MB) | Reparses | Modules loaded | Harness |
| --- | --- | --- | --- | --- | --- |
| k1 on | 777 | 488 | 2 | 48 | valid |
| c1 off | 950 | 471 | 3 | 0 | valid |
| c2 off | 944 | 472 | 3 | 0 | 127 native hits |
| k2 on | 748 | 483 | 1 | 48 | valid |
| k3 on | 759 | 484 | 2 | 48 | valid |
| c3 off | 962 | 483 | 3 | 0 | 127 native hits |
| c4 off | 949 | 480 | 3 | 0 | valid |
| k4 on | 793 | 445 | 7 | 48 | 127 native hits |

All eight captures matched the seed's pixels. The three invalid visits missed
the same seeded native entry, twice with the cache off; the `de877d5ca` cohort
above had the same flake. The seed exited 125 (children still running), as in
the two earlier cohorts. Settled memory is similar, and in the valid visits
slightly higher with the cache on (488, 483, 484 against 471, 480 MB).
Other sessions' uncommitted LibJS edits (`executable_source`) were in both
arms.

Two earlier cohorts are not evidence for this build. The first preceded fixes
to rewrites that dropped or skipped entries and to an initializer stored for
one field name that was reused for another. The second had a bug introduced
by those fixes: modules without compiled functions were not stored (33 loads
instead of 48, peaks 831-844 MB), and all four of its cache-on visits were
invalid. A control visit in it differed by one focus-outline row (949 pixels).

Checks: the LibJS suite in prealloc with the JS heap under collection stress
(486 passed, the same 15 failures as before); the cache tests also in the
default GC, `-gc none` and prealloc; smoke captures of ChatGPT (cold and
warm) and eight script-free archives, all pixel-identical to cache-off. The
size limit and the browserjs tests followed (next section).

#### Repeat visits (`6e7842425`, `5323d742b`)

Repeat visits are what the cache is for; the first visit may cost more. A
visit stored only what it compiled, so later visits still parsed one to seven
sources. A page that stored an incomplete file now starts a short-lived copy
of the browser at a low priority, which compiles the remaining functions
without running the source (`libjs/code_cache_completion.v`,
`browserjs/code_cache_process.v`). All 48 files of this page were complete
before its first visit ended; they grew from 16 to about 60 MB, in a
directory bounded to 256 MB. Compiled code is encoded when it compiles, so the
registry holds no executables, and decoded names are views of the mapped file.
Classic scripts of 16 KB or more that start on line 1 are stored too.

Private JS-heap build (executable SHA-256
`4ba5465eddc251220c02b682c50291d21f4100adf3905f6f28663a0a48d37b8a`), same
protocol as above, arms taking turns going first:

| Visit | Peak (MB) | Settled (MB) | Sources parsed again | Native hits | Host load |
| --- | --- | --- | --- | --- | --- |
| k1 on | 780 | 494.7 | 0 | 127 | 4 |
| c1 off | 976 | 488.3 | 3 | 127 | 4 |
| c2 off | 948 | 481.2 | 3 | 128 | 6 |
| k2 on | 721 | 471.0 | 0 | 128 | 7 |
| k3 on | 753 | 480.7 | 0 | 127 | 56 |
| c3 off | 908 | 478.8 | 12 | 127 | 84 |
| c4 off | 847 | 469.4 | 4 | 127 | 78 |
| k4 on | 759 | 476.6 | 0 | 127 | 50 |

Medians: peak 756 against 928 MB, settled 478.7 against 480.0 MB. The
production bundle of this version (`a0db16744`, two pairs on a quieter host)
settled at 494.7 and 495.1 MB against 487.0 and 484.6 MB, so the cache still
cost about 9 MB there; the next section removes it. All captures
match the seed. This is not an acceptance cohort: visits with 127 hits fail
the harness, all six on the same seeded entry in both arms, and other sessions'
builds loaded the host during the last four. Before decoded names became
views, the same protocol settled at 492 MB against 479 MB, one visit at
500.6 MB. Encoding loaded modules only once, tried first, did not change that.

A cohort at a load of 94-135 is not used. One of its cache-on visits ended on
an error page after following a sidebar link 2 s into the load, before
anything came from the cache; the cause is not established.

Checks: LibJS suite under collection stress (486 passed, the same 15
failures); cache tests in the default GC, `-gc none`, prealloc and JS heap;
ChatGPT and eight archives pixel-identical to cache-off; eight browserjs test
files. `module_host`, `native_cache_quiet_load` and `libjs_microtasks` fail
the same way with the cache off. browserjs tests compile within the 12 GiB
guard with `V_CHECK_INSTANCES_IN_BUILD=0`: the extra memory is a forked check
of generic instances, which that leaves to the C compiler.

#### Records created on use

Loading the page's 1 MB `code-view` module allocated 4,822 KB without running
anything: a record for each of its 4,706 functions, and three copies of the
text made by `sha256.hexhash()`. Records are now created when first used, from
offset tables in the mapped file, and the text is hashed once over a view.
Loading the same module allocates 99 KB.

Private JS-heap build (executable SHA-256
`089605e9eefb9d9e2deec4c0166f84b49922206616c72a2258386fa834ada69e`), same
protocol:

| Visit | Peak (MB) | Settled (MB) | Main arena (MB) | Parsed again | Harness | Host load |
| --- | --- | --- | --- | --- | --- | --- |
| k1 on | 747 | 460.2 | 51.7 | 0 | valid | 77 |
| c1 off | 940 | 475.2 | 66.8 | 6 | extra request | 108 |
| c2 off | 932 | 479.4 | 66.5 | 7 | valid | 72 |
| k2 on | 692 | 425.4 | 48.6 | 0 | 127 native hits | 31 |
| k3 on | 732 | 457.6 | 51.8 | 0 | valid | 15 |
| c3 off | 893 | 476.5 | 65.5 | 3 | valid | 10 |
| c4 off | 845 | 469.7 | 66.2 | 5 | valid | 8 |
| k4 on | 745 | 457.6 | 51.7 | 0 | valid | 24 |

Medians: settled 457.6 against 475.9 MB, peak 738 against 913 MB. Host load
varied within the cohort, so peaks are indicative. k1 matches the seed; the
other seven captures are identical to one another and differ from the seed by
1,168 pixels in the latest-commit row, consistent with its relative time.

The records' part of a file is hashed when it loads and every executable has
its own hash. Before, a damaged constant could pass validation and run. A
test flips a byte at 160 positions of a file.

The production bundle of `91698d3f3` (parallel C units, unlike the cohorts
above; executable SHA-256
`f72592827b53e5040701ffb2833cb25cccbfa24d96018d096f5f483b8e387d65`), three
pairs at a host load of 10-78: settled 439.8, 459.1 and 457.5 MB with the cache
against 475.9, 479.2 and 477.7 MB, peaks 691, 766 and 734 MB against 927, 848
and 860 MB, no source parsed again against 6, 25 and 8. All captures match the
seed and all native entries hit. The cache-on visits fail the harness on its
request check: the seed and the controls fetched `/_sidebar` twice, the
cache-on visits once. Over all ten cohorts a second fetch occurred in 6 of 37
cache-off visits and in none of 37 cache-on visits, most in slow loads.

### Bytecode in the mapped file and a settled collection (`d278c97e8`..`aa1d12d3f`)

A retained-allocation sample of a warm visit put decoded executables first
among LibJS's live memory (about 25 MB), then records and closures; small
modules' parse trees and other memory outside the collected heap are never
freed.

- `519d14664`: instructions held a pointer to their operand list. Lists are
  now ranges of one pool per executable, so instructions are 40 B instead of
  48 and the code cache's instructions, operands, operand slots and source
  positions run from the mapped file. Decoding a function of the 1 MB module
  allocates 2.1 KB instead of 6.3 KB.
- `59203349c`: sources from 1 KB (was 16 KB) are released and cached; 66
  sources of the page load from the cache instead of 48.
- `d278c97e8`: the native cache identity's 3 MB of intermediate strings are
  scratch.
- `aa1d12d3f`: one idle collection runs 5 s after the last idle cleanup.
- `a2702997d`: block dumps report the collected heap's size classes. A warm
  visit's 247 MB held 189 MB of marked small objects, 41 MB of holes in
  partly used blocks and 33 MB of large objects with their rounding.
  libgc's count of its own memory suggested 21 MB of metadata, but a memory
  map found 4 MB dirty outside the heap and the arenas.

Production bundle of `aa1d12d3f` (parallel C units, executable SHA-256
`08750d2fc8ce5ad014c94117abdd519be2c5a9132ca97c378ac7dd4533d86db4`), seed and
three pairs, syntax diagnostics on in both arms, host load 15-46. Controls set
`VOX_LIBJS_CODE_CACHE=0`. Every visit passes every gate: 128/128 native hits,
the same 140 requests, pixel-identical captures.

| Visit | Peak (MB) | Settled (MB) | Main arena (MB) | Heap mapped (MB) | Parsed again |
| --- | --- | --- | --- | --- | --- |
| k1 on | 670 | 389.1 | 37.5 | 243 | 0 |
| c1 off | 848 | 456.3 | 56.6 | 291 | 4 |
| c2 off | 850 | 457.6 | 56.3 | 287 | 4 |
| k2 on | 667 | 389.9 | 37.5 | 244 | 0 |
| k3 on | 661 | 388.9 | 37.6 | 242 | 0 |
| c3 off | 942 | 455.3 | 56.2 | 290 | 4 |

The production bundle of `91698d3f3`, also with parallel units, settled
repeat visits at 457.5 MB (median); this one settles at 389.1 MB.

The settled collection alone, both arms with the cache, in a private build:
394.3 and 396.6 MB against 403.6, 406.4 and 407.4 MB; in a second build 396.3
and 396.3 MB against 409.9, 398.5 and 414.6 MB. In both, the visit right after
the seed is excluded from these figures and settled at 444.6 and 441.5 MB
with the collection on. In those visits the collection had not run; the first
build counted from the wrong collection, and the second's cause was not
found. Eight further visits that forced a slow native library load fell into
two groups: seven at 416-421 MB with about 45,000 reused function
compilations, one at 393 MB with 53,000. The difference is live data, so the
page's slow-start path costs about 25 MB. The collection ran or had nothing to
do in all eight.

Checks: LibJS suite under collection stress (486 passed, the same 15
failures); fifteen affected files in the default GC, `-gc none`, prealloc, JS
heap and stress; ChatGPT and eight archives pixel-identical with the cache on
and off (ChatGPT's warm visits still parse one source); four memory
management test files; eight browserjs files, and the three that also fail with
the cache off.

### Stored text, parameters and RegExp literals (`8897d2414`, `1cd24aa2f`)

A second sample of a warm visit (every source loaded from the cache) put
LibJS at about 78 MB of the collected heap: decoded executables 9.0 MB, script
text about 6 MB (partly outside the collected heap), function records 5.0 MB,
RegExp programs 3.4 MB, inline-cache tables 2.2 MB, the per-realm table of
compiled functions 1.2 MB. Closures, objects and environments, about 45 MB,
are live program state.

- `8897d2414`: a RegExp literal of mapped code has one program, compiled on
  its first match. Cached code had none, so each evaluation used the 256-entry
  table of runtime patterns, where colliding patterns were compiled again.
- `1cd24aa2f`: files store the source text, and the UTF-16 units of one that
  is not ASCII. Loading compares the text with the received one and then uses
  the file's copy, also for HTML's module script. A stored record decodes its
  parameters when its function is called.
- Not kept: allocating inline-cache tables only for code that repeats. It
  saved about 1 MB, and short loops missed their caches.

Production bundle of `1cd24aa2f` (parallel C units, executable SHA-256
`08a58f4d4c765e095f200a31086a9f26c26c205b392a56f0ca773ad5a4fc8f60`), seed and
three pairs, host load 5-7, controls `VOX_LIBJS_CODE_CACHE=0`. Every visit
passes every gate.

| Visit | Peak (MB) | Settled (MB) | Main arena (MB) | Heap mapped (MB) | Parsed again |
| --- | --- | --- | --- | --- | --- |
| k1 on | 680 | 380.9 | 36.3 | 229 | 0 |
| c1 off | 837 | 455.4 | 56.7 | 299 | 4 |
| c2 off | 950 | 457.1 | 56.9 | 299 | 3 |
| k2 on | 651 | 384.1 | 36.3 | 238 | 0 |
| k3 on | 652 | 382.9 | 36.2 | 234 | 0 |
| c3 off | 879 | 465.0 | 57.0 | 304 | 4 |

The median is 382.9 MB; the production bundle of `aa1d12d3f` settled at
389.1 MB, so these changes are worth about 6 MB there. Private single-unit
builds suggested 12 MB: 381.3 and 383.7 MB, and 404.2 MB in a visit that took
the slow-start path, against 394-397 MB before.

Checks: LibJS suite under collection stress (486 passed, the same 15
failures); fifteen affected files in five configurations; six html script test
files; ChatGPT and eight archives pixel-identical with the cache on and off;
eight browserjs files, and the three that also fail with the cache off.

### Mapped selectors and declaration texts (`b4f6ab7da`, `4a918aa69`)

The sample of a warm visit has 83 MB of CSS in the document arena. About
50 MB of it depends only on the stylesheets: parsed stylesheets 32 MB, and
rule caches, invalidation data and parsed values about 23 MB, some of which
also depends on the document. Computed styles, about 26 MB, belong to the
page. The page's 19 stylesheets (2.6 MB of text) have 16,318 style rules with
17,376 different selectors and 43,075 declarations.

- `b4f6ab7da`: reading a selector graph never writes to it, and it holds no
  optionals. Records shrank from 312 to at most 176 bytes; alone this made no
  measurable difference.
- `4a918aa69`: the first parse of a large author stylesheet stores its selector
  graphs and declaration texts in a file; a later parse of the same text maps
  the file at a fixed address and uses them in place. Rules, declarations,
  rule caches and computed styles are made as before.

Production bundle of `4a918aa69` (parallel C units, executable SHA-256
`7375d4071d877bd0752d90bb1c31641d5653d880b0464224025979777e0686cd`), two
cohorts of a seed and three pairs, controls `VOX_CSS_CACHE=0`; the script
cache is on in both. The seeds wrote 15 files, 14 MB, and every cached visit
read all 15. Host load was 26-40 in the first cohort and 11-31 in the second,
so peaks are not comparable; settled memory is not affected by load alone.

| Cohort | Visit | Settled (MB) | Live in the heap (MB) | Pixels different from the seed |
| --- | --- | --- | --- | --- |
| 1 | k1 on | 365.0 | 165.6 | 0 |
| 1 | c1 off | 421.0 | 206.8 | 0 |
| 1 | c2 off | 384.1 | 183.9 | 0 |
| 1 | k2 on | 393.5 | 188.5 | 0 |
| 1 | k3 on | 363.9 | 165.8 | 0 |
| 1 | c3 off | 383.5 | 183.7 | 0 |
| 2 | k1 on | 362.1 | 166.0 | 0 |
| 2 | c1 off | 433.1 | 209.2 | 949 |
| 2 | c2 off | 381.9 | 183.9 | 0 |
| 2 | k2 on | 363.8 | 165.9 | 0 |
| 2 | k3 on | 390.8 | 188.5 | 0 |
| 2 | c3 off | 379.1 | 183.7 | 0 |

The median of six is 364.5 MB with the files and 383.8 MB without, 19.3 MB
less; live data fell by 18 MB, as the sizes of the records predicted. A
private single-unit build measured 361.1 against 397.3 MB, which overstates
the change: two of its controls were heavy visits.

Open: heavy visits. Four of these twelve settled 27-50 MB higher, with and
without the files. The settled collection ran in them; 23-25 MB more is live,
always about the same amount. The cause is not known. One of them
also shows a one-pixel loading bar (949 pixels, y=167) in its capture.

Checks: the new tests catch all 24 mutations, in three allocator
configurations; 117 of 127 (first commit) and 79 of 86 (second) related css
test files pass, and the others fail the same way at `e4fe4bd44`; nine
archived sites without the cache (twice), cold and warm: 27 comparisons, no
different pixels; the code cache's fifteen test files in five configurations.

### Heavy visits and the resource-discovery document (`77f92d082`, `a7c0598d5`)

Visits that settle about 30 MB higher end in a different page state. In all 12
visits of the two cohorts above, heavy ones paint 925 or 926 commands instead
of 931 and compile a few more functions. The old load-render throttle
(`VOX_LOAD_RENDER_THROTTLE_RATIO=3`,
`VOX_LOAD_RENDER_THROTTLE_MAX_GAP_MS=500`) produced one in six of six tries.
The pattern matches the known hydration race, where React drops the server's
HTML and renders the page again; its error was not captured here.

`VOX_JS_HEAP_OBJECTS=PATH` (`a7c0598d5`) dumps every live object, and
`tools/js_heap_retainers.c` shows what keeps it alive. In a heavy visit:

- A removed tree of 1,926 elements (3,328 nodes), which light visits do not
  have, is alive. All detached nodes are 3,620, against 896 in a light visit.
- `libjsdom`'s host holds every node a script touched, with listeners, event
  objects and their closures, in tables that are only cleared when the page
  closes. Layout's retained snapshots hold 2,387 layout nodes of the removed
  tree, which point back at its elements. No single reference keeps the tree:
  releasing it needs both, so nothing was changed yet.

In every visit, the document parsed to discover resources was alive too:
2,558 elements, 5.8 MB with what they own. Its record and lists in permanent
memory, and stale words in other arenas, pointed at its nodes, which were in
the collected heap. It now uses an ordinary arena (`77f92d082`), which frees
all of it when the document retires.

Production bundle of `a7c0598d5` (parallel C units, executable SHA-256
`d6ffea4ad5e51f6ac429fc6755c519f6d73a9c9116797c0821e734da5997156a`), host load
5-14. Every visit passes every gate with no different pixels; `c1` has the old
throttle.

| Visit | Settled (MB) | Live in the heap (MB) | Paint commands |
| --- | --- | --- | --- |
| k1 | 349.2 | 161.0 | 931 |
| k2 | 353.9 | 161.4 | 931 |
| k3 | 355.1 | 161.2 | 931 |
| k4 | 355.7 | 161.2 | 931 |
| k5 | 349.3 | 161.5 | 931 |
| k6 | 350.6 | 161.3 | 931 |
| c1 | 388.2 | 183.8 | 925 |

The six default visits are all light: median 352.3 MB, at most 355.7 MB, and
a median peak of 620 MB. Light visits of the previous bundle settled at
362.1-365.0 MB with 165.6-166.0 MB live, so live data fell by 4.6 MB and
settled memory by about 10 MB. Six light visits in a row are not evidence that
heavy ones became rarer; nothing here changes what causes them.

Open: a retired document's storage frees nothing that is in the collected
heap. In a test, 29.4 of the 31.7 MB of a document stayed after it was retired
and collected, held by its own record in permanent memory. A page's document
is retired the same way, so leaving a page probably keeps its DOM until the
process exits; this was not confirmed in the browser.

Checks: the new test fails without the change; 8 of 12 related test files
pass, and the others fail the same way without it; eight archived sites render
the same pixels as the production bundle of `d191f9bea`.

### Leaving a page (`8d91d24f0`, `72a93bf2f`, `6e3e29003`, `e92292887`)

Releasing a page's storage used to free everything allocated in it. Since
pages moved to the collected heap it freed nothing: the document's record and
other permanent memory hold stale pointers to its nodes. Every page left
behind stayed until the process exited.

A local page of about 16,000 elements and a small one, loaded in turn through
the address bar with LibJS. Process footprint (MB) with the back/forward cache
off, and live data in the collected heap:

| After | Before (private build of `6d44b5ea5` with `72a93bf2f`) | Live | `e92292887` (production) | Live |
| --- | --- | --- | --- | --- |
| large page | 348 | 192 | 351 | 193 |
| small page | 304 | 192 | 95 | 4.5 |
| large again | 547 | 380 | 370 | 196 |
| small again | 505 | 380 | 118 | 8 |
| six navigations | 954 | 752 | 416 | 204 |

With the back/forward cache on, eight navigations end at 913 MB instead of
1,106: the cache keeps recent pages by design, and more than one page can now
be in the collected heap (up to eight).

- `6e3e29003`, `e92292887`: the heap knows which page an object belongs to, in
  a byte beside its block. Releasing a page's storage retires its objects; the
  next collection clears their marks before sweeping, and a second pass frees
  what only they referred to. The first version used a kind of object per
  page, which kept pages and JavaScript in separate, partly empty blocks:
  385 MB for a light GitHub visit against 370-372 MB in one build.
- `72a93bf2f`: libgc registered the static data of every system library, about
  a thousand ranges, and aborts at 2048. Focusing the address bar could end
  the process ("Too many root sets").
- `8d91d24f0`: V writes a header before a sliced array's data when the array's
  flags say there is one. Mapped stylesheet arrays (`4a918aa69`) had those
  flags and no header, so slicing a selector overwrote the record before it;
  going back to a page in one process could crash. Earlier checks revisited
  pages only in new processes.
- LibJS's source cache relied on the collected heap keeping a document's text
  alive. `VOX_JS_HEAP_POISON_RETIRED=1`, which overwrites retired pages, found
  it. 34 navigations among ten archived sites, with both engines, Back and
  Forward, poisoning and a collection every 8 MB, run without a failure.

Production bundle of `e92292887` (parallel C units, executable SHA-256
`e3eac03eb86d40abc72e11dca533aef4a4cb92d72b4779b6a90b61b124e69c5f`), host load
2-5, every visit valid with no different pixels: 367.0, 368.2 and 368.7 MB in
light visits (924 paint commands, 173.5 MB live, 33 MB empty), and 406.0 MB in
a heavy one (918).

Open:

- Light visits settled at 352 MB on `a7c0598d5`, with 161 MB live and 931 paint
  commands; on `4996b7fcf` at 365-370 MB with 173 MB live and 834 paint
  commands, after commits by others to the LibJS DOM bindings and the merged
  Ladybird ports. Records grew in between (elements 832 to 960 bytes, LibJS
  property tables 544 to 608, with 20% more of them), so the page differs. Of
  the changes above only copying document script texts could add memory; one
  binary with and without it settled at 370.1/369.0 and 369.2/368.8 MB (173 MB
  live in both): on repeat visits the texts come from the code-cache files.
- LibJS objects of a page left behind stay, about 50-60 MB for GitHub: words in
  permanent memory keep the closed page's objects reachable.
- Permanent arenas grow by about 19 MB per large page of the first table.
- Heavy visits, as above.

Checks: `platform/js_heap_scopes_test.v` catches 19 of 21 mutations (the other
two are equivalent), `js_heap_roots_test.v` and `compiled_stylesheet_test.v`
fail without their fixes; 57 of 66 test files of documents, navigation, memory
management and preloads pass, three of which failed before; of the other nine,
four do not compile alone and five fail the same way without the change; eight archived
sites render the same pixels with pages in ordinary arenas. A screenshot of
The Verge was missing once, on a loaded host; it could not be reproduced.
