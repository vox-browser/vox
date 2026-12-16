# BBC public suffix lookups, 15 December 2026

A separate diagnostic replay on the pilot build recorded 542 calls to
the document cookie binding. Its sampled inclusive cost suggested
examining repeated URL work. That diagnostic counted 15507538493 launch
instructions and exited zero, including driver and guard. It does not
establish the cost of public suffix matching alone.

Commit 16a028a00 builds a read-only index of byte offsets into the
unchanged 10239-rule reversed public suffix list at module initialization.
Linear probing compares complete lines on collisions. The 16384 slots
use 64 KiB per process. Domain normalization, wildcard and exception
handling, the public suffix rules and cookie policy are unchanged.
VOX_BINARY_SEARCH_SUFFIXES=1 skips the index and uses the original search.

## Focused checks

The staged compiler used the production module path with
`-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf
-d vox_ui2 -skip-running`. url/public_suffix_test.v and
browsercookies/session_test.v passed under default GC and
-prealloc -gc none with each search. url/origin_test.v passed with preallocation and
url/host_record_test.v with default GC in both modes. The tests cover all snapshot
rules, near misses, collisions, unterminated final lines, Unicode,
wildcards and exceptions. Focused executions used 3 GiB guards and
compiler and browser jobs used 12 GiB.

A temporary test called get_public_suffix once per hostname in the
536-response archive, in manifest order including duplicates. It also
timed a separate index construction using calling-thread instructions.
Each run returned a total of 2672 suffix bytes. The executable, input
and rule table hashes held. All compilers, tests and guards exited zero.

| Preallocated test | Binary search | Index | Index | Binary search |
|---|---:|---:|---:|---:|
| Lookups | 107058704 | 27752369 | 27435373 | 107110667 |
| Build index separately | 19274872 | 19216519 | 19193921 | 19200901 |
| Lookups with -prod | 23355635 | 6021991 | 5981729 | 23338257 |
| Build index separately with -prod | 2267165 | 2255571 | 2256070 | 2255566 |

With -prod the lookup median fell 74.29%. Adding one median construction
cost to the indexed median gives an estimated 64.63% reduction for this
input. Small workloads can spend more on initialization than they save.
The launch comparison includes actual startup in each process.

## Browser protocol

HTTP proxy 127.0.0.1:52610 supplied the private live cache, entry HTML
and eight-worker prefetch. tools/page_archive.py sealed 536 responses
including the malformed Freight URL's 404. tools/bbc_replay_clock.py
fixed Date, which [amplifies timer work](BBC_TIMER_WAKEUPS.md).
Capture and guard exited zero. Original scripts ran on original-origin
SOCKS/TLS replay without forwarding. Each fresh launch used a private
profile and cache, a 1024×768 document at 2× and two seconds to settle.
OS filesystem and shader caches persisted.

Exclusive coalition counts include launch, window or target setup,
readiness polling, exited helpers and owned services through document
PNG encoding. Vox ends before writing, Brave includes CDP delivery
and Firefox brackets WebDriver delivery. Exited helper identities are
unavailable. Audits, teardown, replay, GPU execution and outside
services are excluded.

tools/bbc_three_browser_instructions.py --pilot-only recorded Vox
15850735640, Brave 14728816222–14742164866 and Firefox
49872824945. All trials, driver and guard exited zero. Firefox has no
separate kernel exit record. The pilots supplied per-engine references
only. All reproduced 83 headlines and body text SHA-256
cbd7ab4eb4016183fe39cc37b18d8b8099ba5ad1f73d55a4f9b696f4fb175b8d.
Vox reported three visible decoded images versus two in each peer.

## Launch comparison

The managed parallel C production build used 33 units. The shared
checkout was at 16a028a00 when compilation began and
0f6c891d8 at verification with stable build inputs.
A publication lease protected the comparison. The diagnostic replay
logged 8645 index probes. Its instrumented
23994030924 instructions are excluded. Browser, driver and guard exited
zero. Runtime discovery and validation ran separately for both Vox arms.

tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app used the pilot references. A run_trial
wrapper set VOX_BINARY_SEARCH_SUFFIXES only for controls. Odd rounds
ran control, candidate and Brave. Even rounds reversed order.

| Round | Control | Candidate | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15689739728 | 15542569256 | 14492567064 | 14510972851 |
| 2 | 15249667549 | 15759720937 | 14302667342 | 14337441230 |
| 3 | 15789387047 | 15668227772 | 14294871403 | 14319372442 |
| 4 | 15721062132 | 15440046159 | 14166673529 | 14177729243 |
| 5 | 15397309345 | 15714917384 | 14206973068 | 14214242188 |
| 6 | 15892204769 | 15619582418 | 14313637879 | 14326550322 |
| 7 | 15779739582 | 15683540070 | 14338945285 | 14339434686 |
| Median | 15721062132 | 15668227772 | 14302667342 | 14326550322 |

Candidate minus control median was -52834360 instructions
(-0.336%). The candidate improved in 5
of seven rounds. Highest candidate over lowest control was 1.0334.
Candidate median versus Brave lower median was +9.55%.
Highest candidate divided by lowest Brave lower bound was 1.1125.
Driver and guard exited 1. The statistics retain every round.

The 18-CPU host had one-minute load averages of 39.06–53.53
during launches. The pilot and cohort guards adopted 20 and
79 processes respectively. Peak sampled cohort RSS was
915439616 bytes.
Launches ran from 08:48:14 to 08:51:08 MSK.

**Target missed.** The 0.90 instruction gate failed. All 21 kernel exits
were zero and the content audits passed. Brave round 3 differed by
70996 pixels from its unchanged reference (trial exit 1). All other
trials exited zero with matching per-engine references. The cohort is
ineligible for acceptance. Cross-browser references differed by 2411016
pixels. Vox rounds 2 and 5 regressed against the control. Variation
and contention leave the page-level effect uncertain.

The diagnostic PNG matched the pilot byte for byte. The initial count
of 8533 lines included lines with multiple probe markers. Counting
occurrences instead gives 8645. The trace logged 5776 JavaScript execution
and binding stages and an initialized JavaScriptCore runtime.
dotcom-bootstrap.js reported a CORS error.

## Live and screenshot checks

A separate six-second live proxy capture on the matched executable
reached complete readiness with 83 headlines and logged 10733 index
probes. Browser and guard exited zero. No live speed claim.


With SCREENSHOT_REUSE_PRODUCTION=1, compare_screenshots.sh produced
byte-identical actual PNGs in all 11 cases across control and candidate.
Seven matched upstream exactly and canvas-text passed with 2033 differing
pixels. Inline-node (6106), ordered-list (2345) and text-decorations
(9976) exceeded upstream tolerances in both runs. Both scripts and
guards exited 1. The executable hash held across both runs.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | 12d9573c0a9b5799c42800e2c22cedaf21ce62576b2b16da642642af77b76afd |
| Pilot Vox | efd0dcbd4e8df0c1a01d2563950dc9ba2a4d122cddadc988614bf346722ed57e |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | ac8ee54154c8a5ade765ec5b8c580fa3d57a392f290a1387a79d03ed9be2b724 |
| Build inputs | e9bcf879a021c6576bcacc23403ba6f9ccb0f521b6c237b286dfa3941d1d037b |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| probe | e47d41bc932392ea2e76c11cfc0d9f704687a0e4603474d3224044ca449472a7 |
| prodprobe | 5f1bbaca9eae48ceb8fd9d6c62f19957aac8b301a88b90fd3799c76ebd6e649f |
| hosts | 60c46eb947201ef638451e2c9460dff0d1dbf9f2f5fc27169ca8a8529e4d6367 |
| url/public_suffix_list_reversed.dat | a57cb89160bc348f19977174645ec9f475674ec3f764c7fa5f1b0f6c881f8375 |
| frozen/manifest.json | 3d2bd9d72c1144826849048c5dd54031b708836cbb3a93485e8874d70fffc567 |
| pilots/vox-0/document.png | 9b48c35ab8a85570ce16b94d6d67b90171eb2fb04b56533ea179772c0ed7a2dd |
| pilots/brave-0/document.png | c416eb6badaaf300fd8328bb0f38bccf4b538ac8808a3d8ba74b224cc4e6654d |
| pilots/firefox-0/document.png | 6d63eb0ced069686b06c8804b366d96a8b9219d9d0a68dac643a686057d8f1f6 |
| after.png | 6c2e84632bb0db7fdab0db789081255d08387a99764ee523944c460fde96a5d0 |
| cohort/pair-3-brave/document.png | 03f44487af15510663e0e25f3755f4a34bd1f6bee17cefd2aa2ff3477571af8e |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
