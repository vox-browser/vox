# BBC paint tree traversal, 15 December 2026

The first six-second live proxy trace recorded 18 paint projections
totaling about 1.07 billion instrumented main-thread instructions.
Commit 4a10bf91d walks direct siblings in order, using one scratch
stack across all parents to flatten unboxed descendants. It filters
truncated, collapsed and disabled children while their layout data
is available and appends accepted nodes directly to the breadth-first
plan. VOX_SEPARATE_PAINT_CHILDREN=1 restores separate child vectors
and repeated layout queries in the same binary.

## Focused checks

layout/typed_paint_arena_test.v passed with default GC and -prealloc
-gc none. The initial validation failed under preallocation in both
modes because the reference compared independently allocated SVG hit
data by address. The test helper now checks those fields by value.
A negative test distinguishes a changed stroke flag. Tests also cover
flattening order, generated boxes, child slice ownership, mutation and
paint commands. layout/legacy_line_clamp_truncation_test.v passed
under preallocation. Each test ran in both traversal modes.

The staged compiler used the production module path and
`-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf
-d vox_ui2 -skip-running`. Focused executions used 3 GiB guards and
compiles and browser jobs used 12 GiB.

A temporary preallocation test wrapped each of the 83 escaped pilot
headlines in section, div, article, div, p, span and strong, followed
by a 10px inline block inside the span. Paragraphs were 180px wide
with 16px/20px sans-serif and Chromium font policy in a 1024×768
viewport. Every process observed 25000 plan entries over 50 passes
and five root children in total across five full paint tree builds.
Source, executable and fixture held their hashes. All four processes
and guards exited zero.

| Calling-thread instructions | Control | Candidate | Candidate | Control |
|---|---:|---:|---:|---:|
| 50 plans | 89438586 | 38207102 | 37939361 | 89532974 |
| Five tree builds | 137629770 | 131752786 | 132344398 | 137759496 |

Median instructions fell 57.45% for planning and 4.10% for tree
construction in this isolated test without -prod.

## Launch through document PNG

HTTP proxy 127.0.0.1:52610 supplied the homepage and private cache
with eight prefetch workers. tools/page_archive.py sealed 536 responses
including the malformed Freight URL's 404. tools/bbc_replay_clock.py
fixed Date, [increasing timer work](BBC_TIMER_WAKEUPS.md). Original
scripts ran over original-origin SOCKS/TLS replay without forwarding.
Fresh processes used private profiles and caches, a 1024×768 document at
2× and two seconds to settle. OS filesystem and shader caches persisted.

Exclusive coalition counters include startup, target or window setup,
readiness polling, owned services, exited helpers and PNG encoding.
Exited helper identities are unavailable. Vox ends before disk write,
Brave includes CDP delivery and Firefox brackets WebDriver delivery.
Audits, teardown, replay, GPU execution and outside services are excluded.

tools/bbc_three_browser_instructions.py --pilot-only recorded Vox
15725036054, Brave 14325224921–14326237395 and Firefox
48255039562–48261651524. Browser, driver and guard exits were zero.
Firefox lacks a separate kernel exit record. These single trials supplied
per-engine references. Body text SHA-256 was
1adf7d770de0f60677a3c0a06c12f44a8e21abcb8c09580ed021104d6ae33193
with 83 headlines. Vox reported three visible decoded images and each
peer two. Brave 158.1.100.62 and Firefox 162.0 used the
[same binaries as the prior comparison](BBC_TIMER_LONG.md).

The managed -prod parallel C build used 33 units, starting at
4a10bf91d and verified at 6eced0d20 with stable build inputs.
A separate VOX_TRACE_PAINT_CHILDREN replay logged 9 direct plans
covering 19682 entries. Its 23904099740 instrumented instructions
are excluded. Diagnostic browser, driver and guard exited zero.

tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app ran under a shared publication lease
with pilot PNGs and a run_trial wrapper setting the control flag only
for controls. Runtime discovery ran separately. Odd rounds ran control,
candidate and Brave. Even rounds reversed order.

| Round | Control | Candidate | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15883088528 | 15526833178 | 14741876202 | 14744091969 |
| 2 | 15895519378 | 15816295078 | 14354313163 | 14367174842 |
| 3 | 16170313101 | 15851112129 | 14332564723 | 14335115500 |
| 4 | 15835567916 | 16297883179 | 14230869717 | 14234756515 |
| 5 | 15817742582 | 15808600274 | 14296471623 | 14307217460 |
| 6 | 15725949300 | 15881293703 | 14330364774 | 14333654199 |
| 7 | 15813068408 | 15789445580 | 14218185254 | 14219845488 |
| Median | 15835567916 | 15816295078 | 14330364774 | 14333654199 |

Candidate minus control median was -19272838 instructions (-0.122%).
The candidate won 5 of seven rounds. Maximum candidate over minimum control
was 1.0364. Candidate versus Brave lower median was +10.37%.
Maximum candidate over minimum Brave lower bound was 1.1463.
The 0.90 gate failed. Driver and guard exited 1.
Launches spanned 10:10:19–10:14:04 MSK
with one-minute loads 99.14–153.34 on 18 CPUs. Reference and cohort guards
adopted 21 and 79 processes. Peak sampled cohort
RSS was 908083200 bytes.

**Target missed.** Rounds 4 and 6 regressed against control. Under
heavy contention the median change was much smaller than launch
variation. The isolated savings do not establish a reproducible gain
for whole-page CPU instructions or elapsed render time. The focused
test compile and checks overlapped the start of the benchmark.

All 21 content and per-engine PNG checks passed with zero browser and
kernel exit statuses. The Vox and Brave references differed by 2427048
pixels. Vox captured offscreen and Brave used the secondary display
policy. All 14 Vox endpoint ownership audits passed. The sampler also
recorded six unstable membership scans, four unstable ownership checks
and three scans reporting a helper outside the coalition. The endpoint
checks require stable matching task totals. No launch was excluded.

The diagnostic PNG matched the pilot byte for byte. JavaScriptCore
initialized and the trace recorded 5879 JavaScript execution and binding
stages. Those stages totaled 5925 million inclusive calling-thread
instructions compared with 528 million for paint projection. Tracing
adds overhead and nested stage costs overlap. The audit reported
a CORS error for dotcom-bootstrap.js.

## Offscreen validation

The original viewport_paint_interest_test.v missed the blue background
under default GC in both modes. A diagnostic run crashed printing the
shared commands. Keeping the display list in a local variable before
accessing its commands (de4b538da) preserved the assertion and passed
both modes under default GC and preallocation, plus three default-GC
candidate repeats. The underlying lifetime issue remains unconfirmed.

## Live and screenshot verification

The measured executable reached complete readiness on BBC Home through
the live proxy, with 83 headlines and 21 direct plans covering 45614
entries. This six-second check used a fresh private profile and cache.
Browser and guard exited zero. It establishes path coverage only.

With SCREENSHOT_REUSE_PRODUCTION=1, both guarded compare_screenshots.sh
runs exited 1. The 11 actual PNGs matched byte for byte between arms.
Seven matched upstream exactly. Canvas-text passed with 2033 differing
pixels. Inline-node (6106), ordered-list (2345) and text-decorations
(9976) exceeded upstream tolerances in both arms. The executable hash
remained stable across live and screenshot checks.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | 84701194be07fd051324d997a05624e5d64f514c7c3fe7f55cb8b2c1ada51e7c |
| Reference Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Reference firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Reference Vox | a18f674ce5e91931a32c235741d7de7dbd036219debe31645fd2d5cb420fef6f |
| Matched Vox | 8979eb05df5e81cf64d2b94413cefc3841d0b9b9981a5a98bb4542273d064713 |
| Build inputs | 1ff4de6de1b22ee01f4deba2e8dd7d5725fff25c62cd735665efea078f6babba |
| Compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| frozen/manifest.json | 2cd9e5b59abc5055e6da409de3e3d5514fa37bd3cb6af5a73c6e9707ad83962f |
| refs/vox-0/document.png | a867024a1bf2de6ac857d54caf523df72569a5e6f5e7c849b1111838be624751 |
| refs/brave-0/document.png | 5a33991ed1ba791c300380030c896e9fe51edb125223b83829893c38afe02ac1 |
| refs/firefox-0/document.png | 759430418a5f6610a5eea167a0b78b179ca016ce500e23855c0d157ccbfbbc3a |
| cohort/inputs.json | 22e171290ec803af042daa641641f432cd2b23051862d6fdaeb2f6c1ef1c7f73 |
| cohort/pairs.json | becc6ac92124c52116aa24ff767a748b0cb5b34cabf352e9c970479514574e3e |
| probe | 40891000f357547462818c0844758eedb6d61ff0a743032b78d018302ccc975f |
| fixture.html | 02c9fabb652fa76a759564271f0dcffdb3740e53faf2be107ff178bab08b55df |
| Test source | 0cee0e3b357d88996ad7ebe892134fa41f020dc69a2442ece46a92f7ef762c14 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
