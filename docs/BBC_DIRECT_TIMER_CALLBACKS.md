# BBC timer callback dispatch, 15 December 2026

The initial six-second live proxy trace recorded 448 HTML timer tasks.
Commit ac29adc8b removes two closures per delivered HTML timer. The
clock queues the task callback directly. Cancellation is checked before
entering the current execution context. The callback retains nesting
and interval rearming, and non-task timeout steps still run directly.
VOX_SEPARATE_TIMER_CALLBACKS=1 restores the two wrappers for comparison.

## Checks

The staged V compiler used the production module path and
`-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf
-d vox_ui2 -skip-running`. Focused executions used 3 GiB guards,
compilers and browsers used 12 GiB. The two callback paths passed
html/timer_interval_coalescing_test.v and
html/window_or_worker_global_scope_test.v with -prealloc -gc none,
and html/timer_string_csp_test.v and html/timer_source_task_test.v
with default GC. Interval and source task tests also passed in both
modes with the other allocator. All final compiler, test and guard exits were zero.

The initial source task test failed in both modes (test and guard
exit 1). It expected a new policy to cancel previously accepted code.
Commit 850c9c53a moved that check to installation. Commit 443516099
updates the conflicting test to queue a firing before the policy
change, verify rejection of a new timer and verify report-only execution.
Policy enforcement is unchanged.

A temporary preallocated test installed 32 groups of 100 one-shot
250 ms timers on a window event loop with a manual clock. Each group
ran through process_timers(250). All 3200 callbacks fired and the map
emptied on every run. Calling-thread counts for control, candidate,
candidate, control were 143342907, 130406945, 130829565 and 143331024.
The median decreased 8.87% for this isolated test. The executable hash
held. Tests and guards exited zero. No author JavaScript ran in this test.

## Browser protocol

HTTP proxy 127.0.0.1:52610 supplied the private live cache, entry HTML
and eight-worker prefetch. tools/page_archive.py sealed 536 responses
including the malformed Freight URL's 404. tools/bbc_replay_clock.py
fixed Date, which [amplifies timer work](BBC_TIMER_WAKEUPS.md).
Capture and guard exited zero. Original scripts ran on original-origin
SOCKS/TLS replay without forwarding. Each fresh launch used a private
profile and cache, 1024×768 document at 2× and two seconds to settle.
OS filesystem and shader caches persisted.

Exclusive coalition counts include launch, window or target setup,
readiness polling, exited helpers and owned services through document
PNG encoding. Vox ends before writing, Brave includes CDP delivery
and Firefox brackets WebDriver delivery. Exited helper identities are
unavailable. Audits, teardown, replay, GPU execution and outside
services are excluded.

tools/bbc_three_browser_instructions.py --pilot-only recorded Vox
15842964244, Brave 14716561302–14717065745 and Firefox
48254528147–48263884133. All trials, driver and guard exited zero.
Firefox has no separate kernel exit record. The pilots supplied
per-engine references only. All reproduced 83 headlines and body text
SHA-256 5c9d5c546dc4b623bda592a854a562f4759c9d2868ee45de8abd402abda30341.
Vox reported three visible decoded images versus two in each peer.

## Launch comparison

The managed parallel C production build used 33 units. The shared
checkout was at 181efd219 when compilation began and
7877a4de6 at verification with stable build inputs.
A publication lease protected the comparison. The diagnostic replay
logged 3338 direct task callbacks. Its instrumented
24023551288 instructions are excluded. Browser, driver and guard exited
zero. Runtime discovery and validation ran separately for both Vox arms.
The diagnostic PNG matched the pilot byte for byte. All 3338 timer tasks
used the shortcut. The trace showed 5835 JavaScript execution and binding
stages and an initialized JavaScriptCore runtime. dotcom-bootstrap.js
reported a CORS error. Two earlier production builds were superseded
after shared checkout inputs changed and supplied no measurements.

tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app used the pilot references. A run_trial
wrapper set VOX_SEPARATE_TIMER_CALLBACKS only for controls. Odd rounds
ran control, candidate and Brave. Even rounds reversed order.

| Round | Control | Candidate | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15974201715 | 15668334566 | 14651588202 | 14681931533 |
| 2 | 15779299519 | 15916598974 | 14192257076 | 14201693319 |
| 3 | 16207094818 | 15904823314 | 14328277600 | 14329427688 |
| 4 | 15870627795 | 15885822764 | 14332898837 | 14345194298 |
| 5 | 15965464456 | 15776360441 | 14318231052 | 14325385711 |
| 6 | 15931736278 | 15966440770 | 14250059629 | 14265307218 |
| 7 | 15827836091 | 16042015328 | 14335693297 | 14335693297 |
| Median | 15931736278 | 15904823314 | 14328277600 | 14329427688 |

Candidate minus control median was -26912964 instructions
(-0.169%). The candidate improved in 3
of seven rounds. Highest candidate over lowest control was 1.0166.
Candidate median versus Brave lower median was +11.00%.
Highest candidate divided by lowest Brave lower bound was 1.1303.
Driver and guard exited 1. The statistics retain every round.

The 18-CPU host had one-minute load averages of 36.07–48.53
during launches. The pilot and cohort guards adopted 20 and
80 processes respectively. Peak sampled cohort RSS was
921026560 bytes.
Launches ran from 08:30:51 to 08:33:35 MSK.

**Target missed.** The driver failed the 0.90 instruction gate. All
21 trial and kernel exits were zero. Content and per-engine pixel
checks passed. Cross-browser references differed by 2411398 pixels.
Rounds 2, 4, 6 and 7 regressed against the control. Variation and
contention leave the page-level effect inconclusive. The isolated
reduction and fewer callback allocations support retaining the change.

## Live and screenshot checks

A separate six-second live proxy capture on the matched executable
reached complete readiness with 83 headlines and logged 450 direct
timer callbacks. Browser and guard exited zero. The frozen replay
exercises far more timers and cannot establish a live speedup.


With SCREENSHOT_REUSE_PRODUCTION=1, compare_screenshots.sh produced
byte-identical actual PNGs in all 11 cases across control and candidate.
Seven matched upstream exactly and canvas-text passed with 2033 differing
pixels. Inline-node (6106), ordered-list (2345) and text-decorations
(9976) exceeded upstream tolerances in both runs. Both scripts and
guards exited 1. The executable hash held across both runs.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | f9c6faaed3882e595e3ca98b2d60de88691d9b4c4bebfdf53abaee346a39ff92 |
| Pilot Vox | b515344633d55f9ce149cb3f9292556cace8b02ba1b5edc930880d829cf35dc0 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | efd0dcbd4e8df0c1a01d2563950dc9ba2a4d122cddadc988614bf346722ed57e |
| Build inputs | 763144f1d448b8a13dc2fe667da7f3278e43dbad3c4bd48a6b2cf85b23dc2cbb |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| probe | 323f239e356d0a078e7ebe80f72a6055ee0d30f64d3d30065cf849e3dd1a25fd |
| frozen/manifest.json | 141d34968f17d27337cb298e917a2542dccea8e38127016cc27cf4ff82d57595 |
| pilots/vox-0/document.png | ff0af9fb2d173b3766680ae4bee7ddfafe128bf2569144f6e1e40096d56711eb |
| pilots/brave-0/document.png | c416eb6badaaf300fd8328bb0f38bccf4b538ac8808a3d8ba74b224cc4e6654d |
| pilots/firefox-0/document.png | 6d63eb0ced069686b06c8804b366d96a8b9219d9d0a68dac643a686057d8f1f6 |
| after.png | 9b48c35ab8a85570ce16b94d6d67b90171eb2fb04b56533ea179772c0ed7a2dd |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
