# BBC geometry commit, 15 December 2026

The initial six-second proxy run on https://www.bbc.com/ reached
83 headlines and logged 16 layouts. Eight incremental passes each
relaid 127–348 nodes. Attachment still rebuilt the DOM links twice
for the whole tree of about 2700 nodes per pass. This run used
VOX_INCREMENTAL_LAYOUT_DIAGNOSTICS=1 and executable SHA-256
039a16dc986a8f668172661a1461359ae39dd252ea1213f08440f430b5cc4771.

Commit d8c1ae2e1 preserves the DOM links installed before synchronous
formatting. Commit still walks the tree in preorder and refreshes text,
fragment geometry, visual line providers and paintables. It takes the
original path for unindexed trees, tree mutations, refreshed preorder
ranges or changed containing blocks. VOX_REBUILD_DOM_ATTACHMENT=1
selects the old path in the same build.

## Focused checks

The staged compiler used production module paths with
`-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf
-d vox_ui2 -skip-running` on layout/prepared_dom_attachment_test.v.
Default GC and `-prealloc -gc none` both passed on both paths.
Tests include changed tree revisions and generations, late children,
reflow, retained paint snapshots, text and positioning flags.
VOX_TRACE_DOM_ATTACHMENT=1 logged 14 fast commits per candidate
execution and zero per control.

Separate instrumented runs of the preallocated test used
VOX_PROFILE_INSTRUCTIONS=1, VOX_DIAGNOSTIC_LOAD_STAGES=1 and
VOX_DIAGNOSTIC_THREAD_LOAD_STAGES=1. The calling thread recorded
17 preparations and 15 commits in each process. The summed commit
median fell 16.41%. These counts include instrumentation.

| Run | Prepare | Commit |
|---|---:|---:|
| Control | 1785639 | 2519329 |
| Candidate | 1781741 | 2073960 |
| Candidate | 1803089 | 2103580 |
| Control | 1773554 | 2478238 |

Preallocated layout/attached_inline_pieces_test.v and
layout/generated_pseudo_primary_bridge_test.v also passed with one
and three fast commits respectively. All focused compiler, runtime
and guard exits were zero. Runtime guards used 3 GiB and build and
browser guards used 12 GiB.

## Browser comparison

The [previous replay protocol](BBC_STREAMED_COMPONENTS.md) used
a fresh native cache and eight-worker prefetch through HTTP proxy
127.0.0.1:52610, including a separate HTML fetch. tools/page_archive.py
sealed 536 responses including the malformed Freight URL's 404.
tools/bbc_replay_clock.py fixed Date, which amplifies timer activity.
Archive and guard exited zero. Original scripts ran on original-origin
SOCKS/TLS replay without forwarding. Each fresh launch used private
profiles and caches, a 1024×768 document at 2× and two seconds of
settlement. OS file and shader caches persisted.

Exclusive coalition CPU instructions include startup, native window
or target setup, readiness polling, exited helpers, owned services
and PNG encoding. Vox ends before PNG write. Brave includes CDP
delivery and Firefox brackets WebDriver delivery. Exited helper
identities are unavailable. Audits, teardown, GPU execution, replay
and outside services are excluded.

tools/bbc_three_browser_instructions.py --pilot-only produced
unchanged per-engine references and launch counts of 15974869887 for
Vox, 14440706367–14464850557 for Brave and 48567103914–48581934396
for Firefox. All pilot results, driver and guard exited zero.
Firefox is a single pilot with no separate kernel exit record.
Each engine reported 83 headlines and body text SHA-256
32806705241caaa5e875125bc8a5a3e942ae617abfe7f03fe6ec43eacab971e2.
Vox reported three visible decoded images versus two in each peer
and a CORS error for dotcom-bootstrap.js.

tools/bbc_browser_instructions.py used `--repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app`, the fixed archive, pilot PNGs
and a shared guard PID registry. A run_trial wrapper enabled the
rebuild switch only on control launches. Odd rounds ran control,
candidate, Brave and even rounds reversed order. Both Vox arms used
one production build under a publication lease. Only separate runtime
diagnostics enabled attachment, layout, query, receiver and timer traces.

| Round | Control | Candidate | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15876447693 | 15748048262 | 14523864745 | 14547697615 |
| 2 | 15780142288 | 16030621479 | 14141645598 | 14154948133 |
| 3 | 15740017348 | 15816716997 | 14145433852 | 14169592151 |
| 4 | 15929379596 | 15739117508 | 14072879171 | 14096827359 |
| 5 | 16058710511 | 15761907129 | 14092528055 | 14108943896 |
| 6 | 15559684025 | 15850563109 | 14185600189 | 14186107202 |
| 7 | 15986975018 | 16031529528 | 13986423471 | 14014330239 |
| Median | 15876447693 | 15816716997 | 14141645598 | 14154948133 |

**No acceptance claim.** All 21 kernel exits were zero and all content
audits passed. Every Vox capture matched its reference. Brave round 6
differed in 219543 pixels and returned 1. The other 20 trials returned
zero. Driver and guard exited 1. The failed trial is retained without
retry. Cross-engine references differed by 2416628 pixels.

The median dropped 59730696 instructions (0.38%) versus control.
Rounds 2, 3, 6 and 7 regressed. The highest candidate divided by
the lowest control was 1.0303. Run variation and host contention
leave the full-page effect inconclusive. Median candidate instructions
exceeded the Brave lower median by 11.84%. Highest candidate over
lowest Brave lower bound was 1.1462, missing the 0.90 goal.

Trials ran 07:04:30–07:06:54 MSK on 18 cores with one-minute load
13.43–42.29. Pilot and comparison guards adopted 20 and 77 processes
without errors and peaked at 2469724160 and 918126592 RSS bytes.
The shared production build used -prod -parallel-cc with 33 units.
The checkout was dirty and advanced from d8c1ae2e1 to d88bd038a
with an unchanged build input digest.

The candidate used the prepared links in all seven discovery layouts
and all ten validation layouts. Controls logged zero uses across ten
layouts each. All four diagnostic results matched the reference and
exited zero. The final six-second live proxy check reached complete
readiness with 83 headlines and used the shortcut on 22 of 22 layouts.
Both live browser and guard runs exited zero. Live and replay
diagnostics recorded 732 insertions, initialized JavaScriptCore and
actual timer and receiver calls. These checks establish path use only.

With SCREENSHOT_REUSE_PRODUCTION=1, compare_screenshots.sh recorded
seven exact matches and canvas-text passed with 2033 different pixels.
Inline-node (6106), ordered-list (2345) and text-decorations (9976)
failed upstream tolerances. All four nonexact PNGs were byte-identical
when repeated on the control. Both scripts and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Original HTML | cca1183ebd50b12e16c19dc795b9cab62c63fd1ad8daa1750ae358713a2000c3 |
| Pilot Vox | 1fa7b9687b695d71ef28fd6ecb1022b554a466a2d3103d2af53754ecf57798f9 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 263060932b790a840ed86b69af26147b8162d6b270b184fd6d3630131275abac |
| Build inputs | bc910e39d7590f1e392ce32e259066d3ce061b7767f46b6c4d6f9b4d1322bb51 |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| testpre | 63ac48184bdf6ab1a61193e9b71926a0214b66fa1784912e2d1c68259450adfe |
| fixed/manifest.json | 9e6f455ad88b3a091513aa583e7ff34c4e50a914adb49d99fa9da28c26b1bb69 |
| refs/inputs.json | f189573f76a45e958f2dac77bf3c36d5191fc94f6411fb2947115ea1c25aaf46 |
| cohort/inputs.json | 73f5eb1d3da731306dd741385912f84dca34591b72421b004ccae22b72411bdd |
| cohort/runtime-libraries.json | 7b2e8f174aba0903630e65c832d2ca423546b3e385f9d7d9285a4a21c2bc8abc |
| refs/vox-0/document.png | fd3bd5bbeb49ef8ef2f9efa7650e8ea33bc97aff6c44071fed6056b7fc0a8af8 |
| refs/brave-0/document.png | 7af6c79237c095d4474b07f2fe423c9d4696f0b22ad656bce9eba6b47b5cd601 |
| refs/firefox-0/document.png | 9ea936cde6ea1fd0d0dfa809d0e3401df37b7e056478c1b8e30b4264ab134eef |
| after/document.png | 456411ff5d3b054b8d5a95b200459a6887de9bf08a39f54ecdaf0f3fa066c0e7 |
