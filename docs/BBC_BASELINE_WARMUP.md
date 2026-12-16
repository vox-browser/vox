# BBC baseline compilation and short strings, 16 December 2026

**Production result** — Vox 0.1.9 used 14892551622 median instructions against
Brave 158.1.100.62 at 14335802194 (lower bound), 3.88% higher. The worst ratio
was 1.0719. All seven production rounds passed content, pixel and ownership
checks. The new default lowered the median 1.12% against explicit 10000 on this
build, but lost four paired comparisons with a median increase of 51204155. This
is mixed evidence under contention. The 10% target remains open.

The [DFG warm-up change](BBC_DFG_WARMUP.md) delayed optimizing compilation.
I tested how long JavaScriptCore should interpret a function before starting
baseline compilation. In the first experiment on a single binary, 2500 reduced median launch instructions
by 1.99% against 10000 and won six of seven pairs. The candidate still used
3.18% more than Brave's median lower bound. The maximum Vox to minimum Brave
ratio of 1.0600 missed both parity and the 0.90 goal. The 50000/10000
experiment lost every matched pair. It also changed JITSoon, so it cannot
isolate either threshold. The selected macOS default changes only
JSC_thresholdForJITAfterWarmUp to 2500, respects caller overrides and
leaves JITSoon, DFG and FTL alone. Other sites and long-running workloads
may pay extra compilation costs. These measurements cover the launch
workflow. They do not establish elapsed rendering time.

## Protocol and failed preparation

The six-second live launch used VOX_PROXY=http://127.0.0.1:52610 for
https://www.bbc.com/ with an empty profile and resource cache, exit 0.
Eight-worker curl prefetch and tools/page_archive.py first produced 567
responses. tools/bbc_replay_clock.py rejected missing HTTP Date, exit 1.
Refetching the main response with headers fixed the timestamp. This
first fixture missed a script chunk and returned zero card headlines
in both browsers. Rejected diagnostic launches recorded Vox 20150410588
and Brave 12572095842–12696720329, then Vox 21557117392 at 50000.
Both drivers and guards exited 1, kernel exits 0. No references retained
from this fixture.

Adding the other 18 live-cache URLs via --extra-url produced 585 sealed
responses, including the malformed Freight URL's 404. Date was fixed to
the HTTP date, which [amplifies timer traffic](BBC_TIMER_WAKEUPS.md).
Original scripts ran through non-forwarding SOCKS/TLS replay. The manifest
request for site.webmanifest missed. Fresh processes and private caches,
OS caches retained, 1024×768 at 2×, two seconds to settle, Vox offscreen
and Brave on the secondary display. The pilot had 88 headlines, three
visible decoded images in Vox and two in Brave, and matching body hash
dc76e1d01afb21cb6db8f7373b913e24cebb3ee6c372287094dfa59fd0782a3a.
Cross-browser pixels differed at 2446825 positions. The BBC bootstrap
CORS failure remains. Script parity is unverified.

tools/bbc_browser_instructions.py --capture-reference --repeat 1 with
JSC_dumpOptions=2, JSC_reportCompileTimes=true and process/thread load
stages on Vox recorded the following separate diagnostics. JavaScriptCore
initialized and compiled code. Log interleaving can hide markers. The pilot
also captured Brave 14297519423–14303137178. Later diagnostics used
--reference-engine vox without replacing the original reference PNGs.

| Warm-up / soon | Baseline markers | DFG | FTL | Instrumented launch |
|---|---:|---:|---:|---:|
| 10000 / 100 | 341 | 193 | 3 | 23719534735 |
| 50000 / 10000 | 133 | 106 | 3 | 24219263198 |
| 2500 / 100 | 611 | 230 | 2 | 23490412085 |

Uninstrumented comparisons used --repeat 7 --timeout 90 --control-vox-app
Build/v/Vox.app with --expected-vox and --expected-brave from the pilot.
The late arm used --jsc-baseline-warmup 50000. A run_trial wrapper set
only JSC_thresholdForJITAfterWarmUp for the early arm and the later
production control. Odd rounds ran control, candidate, Brave and even
rounds reversed them. No retries. Each run held a shared publication
lease with pinned files, runtime discovery and validation. Each Vox
build used -prod -parallel-cc with 33 units. Compare only within a table.
Host contention included concurrent builds and focused checks.

Exclusive coalition instructions include startup, native target setup,
exited helpers, owned services, readiness and PNG encoding. Individual
exited identities are incomplete. Vox ends before file write and Brave
includes CDP delivery. GPU execution, external services, replay, subsequent
audits and teardown are excluded. The 12 GiB run_memory_bounded guard
used the driver's private PID registry with no adoption errors. Browser
and guard exits were zero unless noted. Failed checks invalidate acceptance.

## Later baseline compilation

00:07:46–00:09:52 MSK, one-minute load 8.64–23.10.
Driver and guard exit 1, 78 adopted, peak sampled RSS 933183488 bytes.

| Round | Control | Candidate | Brave interval |
|---|---:|---:|---:|
| 1 | 15211615260 | 15634582174 | 14282695077–14296300383 |
| 2 | 15143903417 | 15844291685 | 14277066428–14290366447 |
| 3 | 15144242939 | 15665694532 | 14318254398–14330487868 |
| 4 | 15561297898 | 16239017558 | 14272209678–14274179181 |
| 5 | 14926362910 | 15312432463 | 14341388763–14345136082 |
| 6 | 15253756500 | 15615102741 | 14262088335–14285098308 |
| 7 | 15047491640 | 15638363842 | 14396199941–14397086612 |

Brave round 7 failed validation with 79870 differing pixels, exit 1, kernel 0.
Across 7 valid Vox pairs the medians were 15144242939 and 15638363842 (+3.26%).
Candidate won 0, median paired change 521451593.
Observed Brave lower median 14282695077, maximum paired Vox over minimum observed Brave 1.1386.
Build dd3a4d315 verified at 3ecd677e5, dirty=True.

## Earlier baseline compilation

00:10:27–00:12:52 MSK, one-minute load 14.85–33.04.
Driver and guard exit 1, 78 adopted, peak sampled RSS 924844032 bytes.

| Round | Control | Candidate | Brave interval |
|---|---:|---:|---:|
| 1 | 15035935930 | 14819010408 | 14362488199–14368555203 |
| 2 | 15012311609 | 14943628877 | 14473073523–14474768577 |
| 3 | 15119306618 | 14559957797 | 14377072521–14397468487 |
| 4 | 15142323897 | 14897774479 | 14390048659–14394597997 |
| 5 | 14678088235 | 14945980344 | 14100557967–14101091969 |
| 6 | 15137411801 | 14746003876 | 14219134083–14241245165 |
| 7 | 15123141010 | 14672656969 | 14344256236–14373409418 |


Across 7 valid Vox pairs the medians were 15119306618 and 14819010408 (-1.99%).
Candidate won 6, median paired change -244549418.
Observed Brave lower median 14362488199, maximum paired Vox over minimum observed Brave 1.0600.
Build dd3a4d315 verified at 3ecd677e5, dirty=True.

## Production default versus explicit 10000

00:19:00–00:21:37 MSK, one-minute load 22.87–46.00.
Driver and guard exit 1, 80 adopted, peak sampled RSS 848855040 bytes.

| Round | Control | Candidate | Brave interval |
|---|---:|---:|---:|
| 1 | 15085107911 | 14806477041 | 14343593289–14345247481 |
| 2 | 15060551239 | 15234252241 | 14211735634–14221315511 |
| 3 | 15274456753 | 14867605694 | 14289769499–14308298444 |
| 4 | 14921109229 | 14988194350 | 14435419705–14443625246 |
| 5 | 14895125866 | 14946330021 | 14282914169–14288983966 |
| 6 | 15152637628 | 14892551622 | 14388863807–14400161900 |
| 7 | 14797126228 | 14854524582 | 14335802194–14358058824 |


Across 7 valid Vox pairs the medians were 15060551239 and 14892551622 (-1.12%).
Candidate won 3, median paired change 51204155.
Observed Brave lower median 14335802194, maximum paired Vox over minimum observed Brave 1.0719.
Build cb60f4e35 verified at cb60f4e35, dirty=True.

## Browser checks

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh on build
60bebbfd9 with explicit 10000 and 2500 yielded byte-identical actual
PNGs in all 11 cases. Both drivers and guards exited 1. The same
inline-node, ordered-list and text-decorations mismatches remained
(6106, 2345 and 9976 differing pixels). A separate six-second live
capture on this build at explicit 2500 reached complete with 88 headlines
and 134 images, JavaScriptCore initialized, browser and guard exit 0.
The production comparison followed publication of the dirty cb60f4e35 build,
which contained the string change and the updated startup policy. A separate
default launch confirmed 2500 / 100 and recorded 606 baseline, 227 DFG and 2 FTL
compilation markers, 23144751237 instrumented instructions and exit 0.

The same published binary then repeated the broad checks without an
override, driver and guard exit 1 with the same three failures. All 11
actual PNGs were byte-identical to the control. A fresh six-second live
proxy capture confirmed the default, complete readiness, 88 headlines
and 134 images, browser and guard exit 0.

## Three-browser pilot

tools/bbc_three_browser_instructions.py --pilot-only used the same archive
and production binary. Vox recorded 14773591314, Brave 14650661807–14661576642
and Firefox 162.0 recorded 45993320317–45999482723 through WebDriver PNG
delivery. All passed content checks including 88 headlines and matching
body text. Vox and Brave PNGs matched the original pilot byte for byte.
Browser, driver and guard exits were zero with 21 adopted processes.
Firefox has no separate kernel status. This single round is diagnostic.

## Focused checks

Commit 30ea9e3be changes the baseline threshold. Commit cb60f4e35 separately
checks and copies short ASCII strings in complete eight-byte words. The string
change was absent from the two exploratory experiments and present in both production arms. No BBC instruction savings
are attributed to the string change.

browserjs/source_string_darwin_test.v and script/javascript_startup_test.v
passed default GC and -prealloc -gc none under the staged compiler
f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3.
Used production module paths, -memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -d vox_ui2 -skip-running followed by separate 3 GiB execution.
Both startup runs with JSC_dumpOptions=2 confirmed 2500, JITSoon 100 and
DFG warm-up 10000. Initial module-path glob included lock files and failed
to launch the compiler twice, exit 1. With directory paths all compilers,
tests and guards exited zero.

An isolated clang -O3 C driver linked JavaScriptCore and CoreFoundation.
Each row is a proc_pid_rusage RUSAGE_INFO_V4 instruction delta over 50000
conversions and releases of ASCII with offsets cycling from 0 to 7, checking
JSStringGetLength. The driver compiled against the canonical header before
and after editing. Both binaries kept their hashes. All four executions
and guards exited zero. This measures a conversion loop only.

| Bytes | Original | Word copy | Word copy | Original |
|---|---:|---:|---:|---:|
| 5 | 59253563 | 59215583 | 59292179 | 59271554 |
| 12 | 57491173 | 55323598 | 55333151 | 57383987 |
| 24 | 62043294 | 55514294 | 55414400 | 61991963 |
| 64 | 75353780 | 57577238 | 57585152 | 75308243 |
| 128 | 99316467 | 63631589 | 63567776 | 99258268 |
| 256 | 147830793 | 76387689 | 76226224 | 148175933 |
| 512 | 248681782 | 105051766 | 104774463 | 249167946 |
| 1023 | 448807365 | 163514682 | 162909886 | 448845289 |

## SHA-256

| Input | SHA-256 |
|---|---|
| baseline/inputs.json | e6b1b143b1c681154be75a11f6896458726542e3717e2305096f342b4e00067b |
| baseline/pairs.json | dab9a35328ea07e605ee9fb9f63367dbe33a7d12b5d35ca2132f7f30a1e0bbd2 |
| baseline/runtime-libraries.json | 2595746358e89bc6f2c5cc5355c844f680eef0b9de8b75723182beadbac5740d |
| baseline Vox | 4a62ea18e91ae9df29de45d2417e78410c4cc8dcac1acc68742990f02f678562 |
| baseline compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| baseline build inputs | 26602d0edb02f1285c6801d47448e0e21bbcb27110cd3519a3f5d8684167e307 |
| baseline Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| baseline VoxAdblockWorker | 930a746b06a8530e88dfa95121f9eb1d68c51d3503b1d3e142e918aa2a1302a2 |
| baseline libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| baseline libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| baseline libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| baseline libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib | 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650 |
| early/inputs.json | ee4e32b22bdf46c45553fb3f2c6d23309c0ad135419760bf22b417482c5d6073 |
| early/pairs.json | 523b9fc00415069b6d234b5d1f2877d5099cf9c08f354592a3c887d6766320b6 |
| early/runtime-libraries.json | db8bf4a03fd51138dfad6b10898c773d0dab1665503ba66fd04f864e854e9518 |
| finalrun/inputs.json | 3911505b9feb6fb31e8e1ce57326e19472d74a1dbfe1fcba1d80cf9a9f984047 |
| finalrun/pairs.json | 854d18ad812683ba7f4a7496a4fda7fab4b89b3320efe46c951752ad4e3e4b38 |
| finalrun/runtime-libraries.json | abe64474459fa03945a31bb966be5462afa5017a0ba1e7dfff549c1a16e1123e |
| finalrun Vox | 818f4485280c838049da9ac728df00445f032fb8c64634e9e066e75cf1a77a17 |
| finalrun compiler | d797ea7481123d9f7cf4634c913193ea7a06a5c14c8b3bc1913ba3b406e1c134 |
| finalrun build inputs | 1658992f57922f6dcc5f10a1c51f73f65d14f928a7747609105421869971d716 |
| old | f367ccc123fff35f7db93d4cca5f3f6ac10493a689ecf6e3042597d6335f8e9d |
| new | 789812160a32d01fc3e169002e88edc26c18ffbf0c7aaa8cc0204d00cfe9cfd7 |
| fullraw/manifest.json | 09ac20a302581693c9a6008e47a5f3ae988878a995ab69efcda64ec94d0b0e34 |
| fullclock/manifest.json | 035314d1ecaba1549b59a6eb19225018648ecd8b33bb493cf3a7e0078ad9b5be |
| pilot/pair-1-vox/document.png | 51be3953e857473e5d9db8ea2b31100ce5151ee6461fff6f3dc13af0af817983 |
| pilot/pair-1-brave/document.png | 102e8c0e5554184ceb99d0426c146fcd9cbffcf817667e45ec85379d205a2730 |
| Original HTML | afc00043293084b3cd19410c4255cc40cf90dcd310097c6f62ad4ec55cfb6a60 |
| Replay HTML | 55f7240be57416906e984139815dfea4ea06e0c50c8a3c28fb01b54f2b9b0fb6 |
| Smoke checks | 6e9485c7badd88f97770a862f0795579b529956b909509f75780454e1e8ac48a |
| Firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| trio/inputs.json | 366e6ea5b4c64f72a62a777905b6ce70cdcd393d57eb18f814270df2f8d75219 |
| trio/firefox-0/document.png | 2d89080831bd8609e6d67c67260d63f18f8a86b60899baab525fa4421c759fa3 |
