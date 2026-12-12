# Hacker News homepage render time against Brave

The [December 2 follow-up](#december-2-first-complete-frame) measures further
work on both Vox engines against same-executable controls. The
[December 9 follow-up](#december-9-main-thread-waits-and-start-up) removes
main-thread waits and repeated work from the JavaScriptCore launch.

The December 1 production build completed the archived Hacker News homepage
capture in a median of **632.577 ms with JavaScriptCore** and **571.746 ms with
LibJS**, compared with **910.542 ms in Brave 158.1.100.59**. Median elapsed time
was 30.5% lower with JavaScriptCore and 37.2% lower with LibJS. Both Vox engines
finished ahead of Brave in all seven rounds. The slowest optimized Vox launches
were 684.540 ms and 627.262 ms, against Brave's fastest launch of 831.842 ms.

Commit `a7fc0790c` lets the tab favicon reuse an in-flight image request owned
by the same document. Hacker News declares the same SVG as its favicon and
header logo. Previously the favicon's response could arrive during the initial
layout, before the logo's own response had been adopted. Publishing that SVG
through the background loader triggered another complete layout. Reuse lets
the document image loader publish the logo bytes and wake the browser. A failed
image request still leaves the favicon eligible for its ordinary fetch.

## Timing cohort

| Round | JSC control (ms) | JSC (ms) | Brave (ms) | LibJS (ms) | LibJS control (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 636.000 | 593.842 | 831.842 | 553.591 | 595.940 |
| 2 | 654.118 | 627.086 | 894.337 | 627.262 | 598.753 |
| 3 | 673.603 | 617.543 | 1020.377 | 595.726 | 607.167 |
| 4 | 642.524 | 653.910 | 853.511 | 564.162 | 592.147 |
| 5 | 663.385 | 649.229 | 910.542 | 600.082 | 633.455 |
| 6 | 639.385 | 684.540 | 1053.578 | 571.746 | 624.145 |
| 7 | 636.864 | 632.577 | 1072.274 | 563.617 | 587.940 |
| Median | 642.524 | 632.577 | 910.542 | 571.746 | 598.753 |

The same-executable controls set `VOX_DISABLE_TAB_FAVICON_IMAGE_REQUEST_REUSE=1`.
Median paired savings were **14.156 ms for JSC** and **27.985 ms for LibJS**,
with five and six wins respectively. Every attempt is listed above. The
18-CPU macOS 27.2 host had one-minute loads of 24.79–47.65 during the cohort.
Timing varied across runs and the control and default ranges overlapped.

The timer started immediately before launching each browser through
LaunchServices with `open -n -g` and the page URL on its command line. This
followed the [existing launch-to-capture benchmark](../tools/measure_load_against_brave.py)
with LaunchServices used for both browsers after direct Brave launches stalled
before DevTools started. Each trial used a fresh process, profile and HTTP
cache. The original HTTPS origin was replayed locally from the frozen archive,
with no added settle time and with OS filesystem and shader caches retained.
Each browser used a 1024×768 document viewport at 2×. Vox's endpoint was a
complete document PNG on disk, detected by polling at 1 ms. Brave's endpoint
was the completed PNG written after its load and font readiness checks and
the CDP screenshot response. The interval includes startup, window setup,
resource loading, script execution, layout, rasterization and PNG encoding.
Brave's DevTools readiness-to-file span was 107.7–126.8 ms. Vox includes its
native capture audit. The timing is for the capture workflow on the replayed
homepage.

All 35 browser processes exited zero. Their screenshots matched all 3,145,728
reference pixels, and the audits matched all 30 ordered story IDs, the original
URL and every archived resource hash. The 3 GiB memory guard adopted all 36
fresh browser PIDs including Brave's viewport calibration, peaked at
686,194,688 bytes and exited zero. JSC initialized its native context. LibJS
executed the author script without a JSC context. On every cold LibJS capture
the native cache recorded six misses, six pending executables and zero hits,
compiler invocations and compiled executables at the capture boundary.

Separate stage diagnostics ran two alternating pairs per Vox engine. Both
controls performed two viewport layouts inside document installation. Each
default run performed one. The skipped layout used 264–267 million
main-thread instructions. The CSS background still refreshed 30 paint boxes
while retaining geometry. These instrumented runs are separate from the table.

## Build and validation

Receipt `20261201-170502-4ab73ba0` built the canonical bundle with V
`-prod -parallel-cc`, 33 C units and production preallocation. The same
binary underlies every Vox control and default. The managed build and its
fresh headless smoke exited zero. Strict deep signature verification also
passed. The compiler SHA-256 was
`1a7a1fa0cf5a6777e8e3b027d127a4c42140ec2499554a6b4cd584a17d5cd873`.

| Pinned input | SHA-256 |
| --- | --- |
| Vox executable | `41aefc520d2dab1e1122fe197a9acbafabcd792d0a55bf160ebd8c6056addcb1` |
| Vox adblock worker | `bda671c05bb0cce97b80f47b6c129dc2dc9bda334be79e7ea9fc4ff2a44ab4fc` |
| Bundled AVIF library | `ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202` |
| Brave executable | `16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3` |
| Brave framework, Chromium 158.0.8127.92 | `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc` |
| Replay archive manifest | `e1425162ca7c3373275914a5e7373f4a6a240ae4ce05d3160cf7039371c63ce0` |
| Reference PNG | `e19c2f094456366ca3ddcaac9032f4696c98b17c8705bdf6f875fb6bc95b15fb` |

The focused tab favicon and decoded SVG checks passed with `-enable-globals
-memory-limit 10G -prealloc -gc none`, including success and failure of the
shared request and preservation of replaced-image geometry. Each 3 GiB test
guard exited zero. Fresh live HTTPS captures for both engines completed on
the same production executable with 30 matching story IDs, byte-identical
PNGs and no script or native errors. The live launches were functional checks.

The broader screenshot run passed 11 of 14 cases, with 10 exact and
`canvas-text` within its existing tolerance. The three SVG image refresh
reftests passed exactly. `inline-node`, `ordered-list` and
`text-decorations` exceeded their existing reference tolerances by differing
in 6,106, 2,345 and 9,976 pixels respectively. The same-executable control
reproduced byte-identical actual PNGs for all three. Both screenshot guards
reported exit 1 for those reference failures. A standalone layout test
compilation reached the 12 GiB guard, with child exit 137. The focused
browser-linked decoded SVG tests completed with a fresh compilation and run
under their guards.

## December 2 first complete frame

The combined changes lowered the archived homepage's median
LaunchServices-to-PNG time by **7.52% in JavaScriptCore** and **5.04% in LibJS**.
The additional 10% target remains open. All seven JavaScriptCore pairs and
five of seven LibJS pairs improved. Median paired savings were 53.784 ms and
16.696 ms respectively.

Commit `f82ed7ca1` starts load-frame throttling after the first frame with
document pixels. Document-only captures can proceed while an independent
fallback favicon request runs. Whole-window captures and document requests
for the same URL retain the ordinary readiness gate. Commit `02e1fe48c`
gives the first parser-blocking script up to 16 ms before building initial
capture geometry. In the stage diagnostics, the initial viewport layout
ran after document installation in both default runs. The controls with
the short wait disabled laid out inside document installation. The archived
script ran through the selected engine and all six diagnostic captures
exited zero.

| Round | JSC control (ms) | JSC default (ms) | LibJS control (ms) | LibJS default (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 835.953 | 576.922 | 578.463 | 608.322 |
| 2 | 710.706 | 655.335 | 653.972 | 590.470 |
| 3 | 612.866 | 577.777 | 617.810 | 601.114 |
| 4 | 673.548 | 605.811 | 567.624 | 592.650 |
| 5 | 691.632 | 650.404 | 668.817 | 626.218 |
| 6 | 696.450 | 695.514 | 673.028 | 621.747 |
| 7 | 697.851 | 644.067 | 640.577 | 636.593 |
| Median | 696.450 | 644.067 | 640.577 | 608.322 |

The controls set `VOX_THROTTLE_BEFORE_FIRST_DOCUMENT_FRAME=1`,
`VOX_BLOCK_DOCUMENT_CAPTURE_ON_FAVICONS=1` and
`VOX_DISABLE_INITIAL_SCRIPT_LAYOUT_WAIT=1` on the same executable. Trials
used fresh processes opened through LaunchServices, fresh profiles and HTTP
caches, original-origin replay, a 1024×768 viewport at 2×, and zero added
settle. The endpoint was the complete audited document PNG with 1 ms polling.
Capture files were on the same RAM-backed scratch volume for both arms,
after SSD space exhaustion ended the preceding cohort in round seven. The
18-CPU host's one-minute load was 13.75–29.34 in the complete cohort.

Seven further matched pairs per engine launched the executable directly.
Their medians were 578.846 → 536.627 ms for JavaScriptCore (7.29% lower) and
532.943 → 494.924 ms for LibJS (7.13% lower). The direct cohort's one-minute
load was 25.07–27.51. Its JavaScriptCore and LibJS paired median savings were
30.935 and 43.886 ms, with seven and six paired wins. All 56 timed runs
matched the previously pixel-verified PNG byte for byte, verified all
30 story IDs, the viewport and archived response hashes, and exited zero.
Both 3 GiB guards exited zero. The LaunchServices guard adopted all 28
browser PIDs and peaked at 318,390,272 bytes. The direct guard peaked at
266,780,672 bytes.

The earlier complete same-executable cohort on `d9230168…`, before the
initial script wait, measured LaunchServices medians of 492.312 → 447.365 ms
for JSC and 464.002 → 462.472 ms for LibJS. Its direct launch medians were
556.103 → 543.074 ms and 534.895 → 508.674 ms. Those runs used SSD scratch
and ran at different host loads. The cohorts cannot isolate the effect of
the script wait from timing changes across build and host conditions. A
five-pair JSC pilot on the earlier `c3d34900…` executable measured 608.917 →
584.422 ms by medians. Initial LibJS diagnostics on that executable exited
with SIGBUS during shutdown in both arms. Commit `d3114fe43` fixes the
indirect map storage used by the heap cleanup code. The focused map test
checks that clearing a map also clears an old deleted value slot.

Receipt `20261202-090249-d673ee28` supplies the final executable
`ac4fbdf39e055d412c38cdcbd93cc39fecebcfbd5412322d98166e73eaf83f67`.
The identical build-input hashes before and after commit `02e1fe48c`,
the executable's script-wait symbol and the stage diagnostics verify that
the candidate contains the change. The managed build used 33 parallel C
units with V `-prod -parallel-cc` and production preallocation. Its compiler
SHA-256 was `eb075871640a403b03d1ef6f53c6e8063bbf3673bb5cd7a76578aff78cc7ba99`.
The build passed headless smoke and the bundle passed strict signature
verification. The earlier production attempts that exhausted disk space
and the diagnostic batch rejected after a harness file changed supplied
no acceptance credit.

The guarded focused tests passed for placeholder throttling, favicon
sharing and escalation to document readiness, font and script readiness,
and the map cleanup regression. The 13 Python benchmark harness checks
also passed. Both engines loaded the live HTTPS homepage at the expected
viewport with 30 stories, zero reported script errors and normal process
exits.

The broader screenshot run passed 11 of 14 cases, including the three
SVG refresh cases exactly and `canvas-text` within its existing tolerance.
The three December 1 reference failures recurred with the same differing
pixel counts. Disabling all three December 2 changes reproduced the actual
PNGs byte for byte. Both screenshot guards reported exit 1 for those
reference failures.

## December 9 main-thread waits and start-up

A main-thread stack sampler with wall-clock timestamps (diagnostic only)
showed where a 2x JavaScriptCore launch of the archived homepage spent its
time. Six commits remove main-thread waits and repeated work. Each keeps the
previous behavior behind a same-executable switch:

| Commit | Change | Control |
| --- | --- | --- |
| `34d1fc262` | Attribute-bucket selector summaries recorded with the rule cache. The adblock cosmetic sheet puts 844 `[href…]` rules in one bucket; style matching walked each selector again for every link (19 of 69 ms of style). | `VOX_RETAIN_LIVE_ATTRIBUTE_BUCKET_SELECTORS=1` |
| `f639aeaf9` | Identical whole-surface SVG image draws (the vote arrows) reuse the leaf raster cache instead of one GPU read-back each (11-15 read-backs, 22-27 ms waiting). | `VOX_RETAIN_UNCACHED_SVG_IMAGE_DRAWS=1` |
| `4c62657a6` | The LibJS heap registers static roots only for images outside the shared cache, skipping libgc's per-image section scan at start-up (9-11 ms). | `VOX_RETAIN_LIBGC_IMAGE_ROOTS=1` |
| `45386a996` | A worker encodes the GG Metal queue's first render pass, so the first leaf read-back no longer waits 8-23 ms for queue start-up. | `VOX_RETAIN_COLD_GG_METAL_QUEUE=1` |
| `480d66b2d` | A worker parses the 547 KB JavaScriptCore host bootstrap into the main thread's agent group while AppKit starts; the runtime reuses the parsed program and factory body. | `VOX_RETAIN_COLD_JAVASCRIPT_BOOTSTRAP=1` |
| `619f9d738` | The startup filter thread warms the worker's request and cosmetic paths, removing the 9-10 ms wait for the document's cosmetic CSS. | `VOX_RETAIN_COLD_FILTER_WORKER=1` |

### Matched timing

`tools/measure_load_parallelism.py` launched the executable directly with
fresh profiles and HTTP caches, original-origin replay of the archive
(manifest `e1425162…`), a 1024×768 viewport at 2× and no added settle. The
interval runs from process launch to the completed document PNG. Controls set
all six switches on the same executable; rounds alternate the order.

| Cohort | Bundle | Pairs | Control median | Default median | Change | Paired wins | Main-thread CPU |
| --- | --- | ---: | ---: | ---: | ---: | ---: | --- |
| 1 | `480d66b2d` (first five) | 10 | 406.0 ms | 365.8 ms | −9.9% | 9 | 264.7 → 248.9 ms |
| 2 | `619f9d738`, executable `79a52a45…` | 12 | 765.4 ms | 678.9 ms | −11.3% | 11 | 347.6 → 310.7 ms |

The 18-CPU host's one-minute load was 13-16 during the first cohort and
44-63 during the second, which inflates both arms; the median paired saving
in the second cohort was 104 ms. All 44 captures matched PNG SHA-256
`a72f7c96…` and replayed the same six requests. These are launch-to-capture
timings on a frozen page with retained OS caches.

### Remaining main-thread time

Samples of the default build (sampler overhead included) put the launch at
about 460 ms: start-up 27 ms, `-[NSApplication init]` 45 ms plus 50 ms
blocked in `TCCAccessLaunchDisclosurePromptIfNeeded`, window creation and
finish-launching 44 ms, document install 20-30 ms, JavaScript set-up 50 ms,
style 47-52 ms, layout 75-89 ms (table min-content measurement 25 ms), GG
pipeline creation 16 ms, paint 34-41 ms and PNG encoding 9 ms.

The TCC call is a synchronous XPC to tccd, which forwards it to the system
tccd. For this bundle identifier the system tccd performs a LaunchServices
application lookup that takes about 42 ms; a fresh identifier with the same
Info.plist answers in 2 ms. The call returns nothing and tccd presents any
prompt itself. With the user's approval, `f5167589f` and `9a065d28e` add
`libVoxLaunch.dylib`, which the executable loads weakly at launch; its
`__interpose` tuple makes AppKit's call on a background queue
(`VOX_RETAIN_SYNC_TCC_LAUNCH_DISCLOSURE=1` keeps it synchronous). Tuples in
the executable and `dyld_dynamic_interpose()` do not reach calls inside the
shared cache. A main-thread sample shows the 56 ms TCC phase only with the
control.

### All seven changes

Bundle `9a065d28e` (executable `1c43ec88…`) passed its build smoke test and
strict signature verification. Twelve alternating pairs on that executable,
with all seven switches set in the control, measured:

| Control median | Default median | Change | Paired median saving | Paired wins | Main-thread CPU |
| ---: | ---: | ---: | ---: | ---: | --- |
| 369.6 ms | 282.9 ms | −23.5% | 68.4 ms | 12 of 12 | 242.6 → 209.3 ms |

One-minute load was 23-29. All 24 captures matched PNG SHA-256
`a72f7c96…` with the same six replayed requests.

`hn.js` is requested only when the main thread installs the document,
120-170 ms after the stylesheet. The main thread then idles 7-9 ms for it,
or, when the 16 ms script wait expires, lays the page out before the script
and again after it (20 ms). The early classic-script preload is limited to
cross-site, uncredentialed scripts and documents without a CSP.


## December 9 second round

The goal of this round was another 10% on the same launch-to-PNG interval.
Main-thread samples of bundle `9a065d28e`'s successors (sampler overhead
included) showed three avoidable costs: a second layout for the logo, an
idle wait for `hn.js` followed by 24 ms of JavaScript runtime set-up, and a
RunningBoard App Nap call during start-up. Each commit keeps the previous
behavior behind a same-executable switch:

| Commit | Change | Control |
| --- | --- | --- |
| `9b4d0e544` | When capture resolves the deferred first geometry, buffered background results (the logo, an `<img>` SVG requested at installation) are adopted before it is built, instead of completing afterwards and laying the page out again (6-8 ms). | `VOX_RETAIN_INITIAL_BACKGROUND_COMPLETION_ORDER=1` |
| `928edd9ea` | While capture withholds the first geometry for a parser-blocking script whose response has not arrived, the document's script runtime is created, after the same resource and stylesheet installation as the first script. The parser has not moved, so the runtime sees the document the script will; the script wait's deadline moves by the set-up time. | `VOX_RETAIN_SCRIPT_RUNTIME_AT_FIRST_SCRIPT=1` |
| `661a5bb1c` | `libVoxLaunch.dylib` interposes `rbs_acquire_appnap_assertion()`, which CoreFoundation resolves with `dlsym()` and calls on the main queue when the run loop starts. The synchronous XPC to runningboardd took 6-13 ms for Vox (0.6 ms in a minimal application); the caller only logs a nonzero status, so the copied 64-byte policy is applied in order on a serial queue. | `VOX_RETAIN_SYNC_APP_NAP_ASSERTION=1` |

`928edd9ea` and `661a5bb1c` were each measured alone against their control
on their own bundles, with eight alternating pairs (one-minute load 6-8):

| Commit | Control median | Default median | Paired median saving | Paired wins |
| --- | ---: | ---: | ---: | ---: |
| `928edd9ea` | 250.1 ms | 235.2 ms | 10.7 ms | 7 of 8 |
| `661a5bb1c` | 189.2 ms | 183.1 ms | 5.4 ms | 6 of 8 |

The `928edd9ea` cohort includes its first launch after the rebuild (654.5 ms
against a 386.7 ms control).

### All three changes

Bundle `661a5bb1c` (executable `98318d65…`) passed its build smoke test.
Twelve alternating pairs on that executable, with all three switches set in
the control, measured:

| Control median | Default median | Change | Paired median saving | Paired wins | Main-thread CPU |
| ---: | ---: | ---: | ---: | ---: | --- |
| 202.8 ms | 180.5 ms | −11.0% | 21.5 ms | 12 of 12 | 145.1 → 140.5 ms |

One-minute load was 5-7. All 24 captures matched PNG SHA-256 `a72f7c96…`
with the same six replayed requests. The control keeps every earlier change,
so this is the saving of the second round alone. The launch-interposer test
(`tools/test_native_launch_interpose.py`) checks that the queued App Nap
policies are accepted and that the control queues none.

The remaining main-thread time is mostly engine work: JavaScript runtime
set-up spread across many bindings, style (about a quarter of it building
the rule cache, including parsing the 41 KB adblock user sheet), layout,
glyph rasterization (already batched across workers) and GG Metal pipeline
creation with its first read-back. `gg.canvas` requires a GPU context to be
used on the thread that created it, so that set-up was not moved to a
worker.

## December 9 third round

The goal of this round was another 15% on the same interval. Main-thread
samples showed the hidden capture host doing foreground-application work it
never needs, window-server round trips that could start earlier or not at
all, a 10 ms sleep in every resource fetch's connect phase, and per-run work
in GG, adblock and text shaping. Each change keeps its previous behavior
behind a same-executable switch:

| Commit | Change | Control |
| --- | --- | --- |
| `d7cfb9f45` | Test and capture launches register `NSTreatUnknownArgumentsAsOpen=NO`, so `finishLaunching` no longer opens the URL argument as a document and activates the application. | `VOX_RETAIN_APPKIT_ARGUMENT_OPEN=1` |
| `1e9843bc8` | The hidden (accessory) host skips Sokol's main menu, which it never shows (4-10 ms in the menu bar agent). | `VOX_RETAIN_HIDDEN_CAPTURE_MAIN_MENU=1` |
| `1f74e62e2` | Once the options select the hidden host, a worker creates the window-server connection that `NSApplication` would otherwise create. | `VOX_RETAIN_MAIN_THREAD_WINDOW_SERVER_CONNECTION=1` |
| `16f1e7caf` | The same worker creates the cached default Metal device, about 8 ms of display-state queries in Sokol's launch handler. | `VOX_RETAIN_MAIN_THREAD_METAL_DEVICE=1` |
| `a2f6cf6fe`, `66f960657` | The hidden window defers its window-server device (window creation fell from about 20 to 10 ms), and a deferred offscreen window's frame is current when it matches the redraw generation, so capture still copies the presented frame. | `VOX_RETAIN_HIDDEN_CAPTURE_WINDOW_DEVICE=1` |
| `61b373424` | The hidden host drops Sokol's synthetic application-activated event, which ran AppKit's did-become-active work (4.5-13 ms). | `VOX_RETAIN_HIDDEN_CAPTURE_ACTIVATION_EVENT=1` |
| `85a7d5aee`, `c8acff1a4` | The shared GG Metal context is created during an idle page-preload wait, and its command queue and warm-up pass start before the page installs; pipelines still compile at the first draw. | `VOX_RETAIN_FIRST_USE_GG_CONTEXT=1` |
| `be11e5543` | The cancellable resource transport waits only until libcurl's next timer when no descriptor is ready, instead of 10 ms: curl's connect time through the replay proxy fell from 11 ms to 0.1-0.35 ms, and each fetch from 14-16 ms to 3.4-4.9 ms. | `VOX_RETAIN_COARSE_RESOURCE_CURL_WAIT=1` |
| `8c6d286c6` | The tokenized preload collects the `#id`/`.class` tokens up to the first parser-blocking script, and a worker asks the filter worker for that cosmetic CSS and the URL's scriptlets while the stylesheets load; installation and script setup hit the memo. | `VOX_RETAIN_SYNC_DOCUMENT_FILTERS=1` |
| `c94d99978` | The hidden host omits window title updates, which laid out AppKit's title cell (about 1.9 ms). | `VOX_RETAIN_HIDDEN_CAPTURE_WINDOW_TITLE=1` |
| `d063e6454` | Native advances reuse the last 16 exact CoreText copies of registered faces instead of creating one per shaped run (about 2 ms). | `VOX_DISABLE_EXACT_STRIKE_CACHE=1` |

`358c5ddad` and `383f8028e` tried to clear the deferred canvas's display bit
before capture; setting `needsDisplay` to NO does not clear a layer-backed
view's bit once its superview is dirty, and `66f960657` replaced them.
`605603999` warmed CoreText family lookups on a background queue, but the
drawing thread's first lookups stayed at 0.14-0.37 ms each because the cache
does not carry across threads; `1ddd55ad0` reverted it.

### All eleven changes

Bundle `d063e6454` (executable `35b68384…`) and its successors with
unrelated commits passed their build smoke tests. Every cohort alternated
the order of the two variants on one executable, with all eleven switches set
in the control:

| Cohort | Pairs | Control median | Default median | Change | Median per-pair change | Paired wins |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 16 | 307.1 ms | 271.7 ms | −11.5% | | 14 of 16 |
| 2 | 24 | 410.9 ms | 348.1 ms | −15.3% | −16.3% | 23 of 24 |
| 3 | 12 | 331.1 ms | 284.9 ms | −13.9% | −16.5% | 12 of 12 |

All 104 captures matched PNG SHA-256 `a72f7c96…` with the same six replayed
requests. The host was contended throughout: one-minute load stayed at 8-14
with two browser content processes using 100-250% CPU, and both arms ran far
above the 160-180 ms seen in quiet two-trial probes. Several of these changes
remove window-server waits, which grow with contention, so the percentage
under quiet conditions is likely at the lower end of this range. Earlier
cohorts with the first nine changes measured −13.5% and −14.6% at loads
of 7-10.

The remaining main-thread time is mostly engine work: JavaScript runtime set-up
(about 25 ms), style (about 21 ms), layout (28-35 ms) and paint (about 24 ms,
including the first GG draw's pipeline compilation and read-back).

## December 12 offscreen document capture

Vox took **10.15% and 10.60% less median time** to launch and save the archived
home page in two separate cohorts. The new host finished first in 39 of 40
pairs. The median of individual paired reductions was 11.19% (24.63 ms median
saving). Pooling the two cohorts before computing each arm's median gives a
slightly smaller 9.96% reduction, from 229.92 to 207.02 ms. The data support
roughly 10% on this workload. Visible windows still use the regular AppKit
host. These measurements cover neither live navigation nor isolated layout.

Commit `35a703ac5` kept a deferred window but removed the unused MetalKit
parent and interactive launch work. That saved only 6.41% in the first
cohort. Commit `9e121195f` instead runs the native document view with its
own layer on the main run loop, without creating a window. The same canvas
callbacks initialize, render and clean up. Captures requiring chrome, a
visible window or dimensions outside the direct copy limits retain the
ordinary host. A separate diagnostic pair on each build verified the host
selection and reuse of the presented raster.

| Build | Pairs | Control ms | Default ms | Wins | Main-thread CPU ms | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Deferred window | 16 | 357.304 | 334.394 | 9 | 231.94 → 223.52 | 153–166 |
| Detached canvas | 16 | 226.077 | 203.120 | 15 | 178.88 → 158.32 | 31–42 |
| Detached canvas confirmation | 24 | 232.787 | 208.101 | 24 | 184.15 → 159.46 | 15–20 |

Each row compares alternating variants on one production executable. Host
contention varied greatly on this 18-CPU Mac, so compare within rows.
The control set `VOX_RETAIN_SOKOL_CAPTURE_HOST=1`. Both builds used parallel
C production compilation with 33 units. Their SHA-256 identities were
`d6ebce7b6dd76b1c43353302fafcff396cceda7f82380b7f86495284186b1f06`
and `3e78d6f06c4cde1693bb47bacaa766c8ba207fd58951e6eb53303065d6b32479`.
The shared checkout had concurrent DOM work. Executable, helper, bundled
libraries, harness, reference and archive hashes were checked around each
trial.

The driver used `tools/measure_load_parallelism.py` with
`--archive Tests/Browser/Brave/hn-home-instructions --screenshot-scale 2
--ready-selector tr.athing --sample-interval .001 --timeout 20` and the
control environment above. A wrapper supplied per-run capture audit paths
and checked the ordered IDs with `hacker_news_browser_instructions.check_content`.
Times use the driver's `png_ms` from just before process creation through
complete PNG availability, before teardown. Each launch had a private
profile and empty HTTP cache, retained OS caches, original-origin replay,
zero added settle time and a 1024×768 document viewport. JavaScriptCore
initialized in both arms. All 112 timed launches replayed six requests and
passed URL, readiness, viewport and 30-story checks. Each produced SHA-256
`2d11943df165339aa9508d7f14501fc0c5e842d7351b20db0ac4add7085f9e94`,
verified against all 3,145,728 pixels of the unchanged Brave reference with
zero differences. All timed browsers, drivers and 3 GiB guards exited zero.

The staged Sokol host, window placement and ARC/MRC layer pool tests passed.
At 1×, the two hosts produced byte-identical files for inline-node,
ordered-list, canvas-text and a timer-driven DOM update. An initial attempt
to pass inline-node as literal HTML hit an about:srcdoc origin panic before
host setup. The checks used local files in private profiles instead.
