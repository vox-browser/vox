# BBC fragment serialization, 15 December 2026

Commit 65a5d0314 shares a builder across nested HTML and returns a sole
text child's value directly for textContent. The innerHTML shortcut
retains escaping and raw-text handling and defers to normal serialization
for templates and shadow hosts. VOX_SEPARATE_HTML_BUFFERS=1 selects
recursive buffers and copied DOM text in the same binary. Both arms
share the refactored leaf dispatch and closing tag writes.

## Focused verification

dom/foreign_fragment_serialization_test.v passed in both modes under
default GC and -prealloc -gc none. The initial shadow test failed during
setup with HierarchyRequestError. Using the public attach_shadow result
fixed the setup. The staged compiler used the production module path and
`-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf
-d vox_ui2 -skip-running`. Execution guards used 3 GiB and compiler and
browser guards used 12 GiB. All four final runs and guards exited zero.

A temporary preallocation test with the same flags read the largest
inline script (149332 bytes) ten times with both getters. It also
serialized the script under sixteen nested divs once and checked the
markup. These are isolated current-thread instructions without -prod.
All processes and guards exited zero with stable input and binary hashes.

| Operation | Control | Candidate | Candidate | Control |
|---|---:|---:|---:|---:|
| Ten getter pairs | 3232686 | 17370 | 17377 | 3347829 |
| Nested serialization | 7344262 | 255026 | 254661 | 7526321 |

## Launch through document PNG

HTTP proxy 127.0.0.1:52610 supplied the BBC homepage and cache including
an eight-worker prefetch. tools/page_archive.py sealed 536 responses
including a malformed Freight URL returning 404. tools/bbc_replay_clock.py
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
15562115128, Brave 14709622141–14710130001 and Firefox
48273117926–48276009250. Browser, driver and guard exits were zero.
Firefox lacks a separate kernel exit record. These single trials supplied
per-engine references. Body text hash was
e880d5344687f3c92abcdb12c0a0ad832410d70c43b5178f0142cdd780e2d91b
with 83 headlines.

The managed -prod parallel C build used 33 units, starting at
65a5d0314 and verified at 16f530eb8. A separate
VOX_TRACE_HTML_BUFFERS replay counted 486 direct DOM reads,
0 direct HTML reads and 0 nested element writes.
Its 23134158171 instrumented instructions are excluded.

tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app ran under a shared publication lease
with pilot PNGs and a run_trial wrapper setting the control flag only
for controls. Runtime discovery ran separately. Odd rounds ran control,
candidate and Brave. Even rounds reversed order.

| Round | Control | Candidate | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15623621370 | 15499412047 | 14741199859 | 14768604919 |
| 2 | 15663643437 | 15493019499 | 14431232146 | 14431232146 |
| 3 | 15521490106 | 15441907256 | 14393156709 | 14406433823 |
| 4 | 15744657394 | 15681038791 | 14081770876 | 14096384594 |
| 5 | 15350073800 | 15826732767 | 14347993379 | 14374762050 |
| 6 | 15740521115 | 15570497133 | 14311609839 | 14334804599 |
| 7 | 15692613217 | 15641939478 | 14482471940 | 14501423890 |
| Median | 15663643437 | 15570497133 | 14393156709 | 14406433823 |

Candidate minus control median was -93146304 instructions (-0.595%).
Candidate won 6 rounds. Maximum candidate over minimum control
was 1.0311. Candidate versus Brave lower median was +8.18%.
Maximum candidate over minimum Brave lower bound was 1.1239.
The 0.90 gate failed. Driver and guard exited 1.
Launches spanned 09:06:20–09:08:53 MSK
with one-minute loads 64.90–84.21. Pilot and cohort guards
adopted 21 and 78 processes. Peak sampled cohort
RSS was 851214336 bytes.

All 21 content and per-engine pixel audits passed. Each browser trial
and kernel exit was zero. Cross-engine references differed by 2411030
pixels. Vox reported three visible decoded images versus two for Brave
and Firefox in the pilots. Brave 158.1.100.62 and Firefox 162.0 used the
[same binaries as the suffix comparison](BBC_SUFFIX_INDEX.md).

**Brave still leads.** Round five regressed by 476658967 instructions
against control. The 18-CPU host was heavily loaded. Variation exceeds
the median change, so the results do not establish a page-level gain
from the optimization. Only the DOM shortcut appeared in the trace,
covering 565666 bytes. The isolated nested markup result does not
explain any change on BBC.

The diagnostic PNG matched the pilot byte for byte. Browser, driver
and guard exited zero. JavaScriptCore initialized and the trace contained
5830 JavaScript execution and binding stages. dotcom-bootstrap.js
reported a CORS error. Nine recursive style updates accounted for
roughly 4.22 billion inclusive thread instructions in that diagnostic.
Those counts include instrumentation and overlap other stages.

## Live and screenshot verification

A six-second live capture through the same HTTP proxy with a new
profile and cache reached complete readiness on BBC Home, with 83
headlines and 473 direct DOM reads. Browser and guard exited zero.
No live speed claim follows from this check.

With SCREENSHOT_REUSE_PRODUCTION=1, both guarded compare_screenshots.sh
runs exited 1. The 11 actual PNGs matched byte for byte between arms.
Seven matched upstream exactly. Canvas-text passed with 2033 differing
pixels. Inline-node (6106), ordered-list (2345) and text-decorations
(9976) exceeded upstream tolerances in both arms. The executable hash
remained stable across live and screenshot checks.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | ab9c387eafbcb48817ebc02df9726d626e6e1c5992dc38af5bb42d7260d8a70d |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Pilot Vox | ac8ee54154c8a5ade765ec5b8c580fa3d57a392f290a1387a79d03ed9be2b724 |
| Matched Vox | bf0aa5b0f5aa354a5c4646404a19b220a9bd7924ed46cd3732a762d21157adba |
| Build inputs | 574c58d077046f0b2ed92d99bbb833792e32c5c4e703ae7259f5d7760a002fa7 |
| Compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| frozen/manifest.json | c03ee74829d2b308a716d513bb8f22fa8da6daccca893ac0a4f4485c0c68350c |
| pilots/vox-0/document.png | 6c2e84632bb0db7fdab0db789081255d08387a99764ee523944c460fde96a5d0 |
| pilots/brave-0/document.png | 57d156dd5be1648387c525a91478616855672811914738536c54897288a0e63d |
| pilots/firefox-0/document.png | cfe600d1b798d656aacb94a587fef8479eb56a2b5f51e54acdfee0810a90e26d |
| cohort/inputs.json | 6490f004d136290b29c496d92b8960348dd02c4ca0d4c0210899d6640c9f9d32 |
| cohort/pairs.json | 0f70cd09adcf00dca27f005e0c198ddb71760184257c80559fc2adb33f577b52 |
| probe | c3b505497b0261e8b2285aa55579b79db373dd097296c82b501c01e74fada0a5 |
| script | 604789250d5f96dff5d70dedbd1b98c45d2d883a3489b090e010852f233f2b79 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
