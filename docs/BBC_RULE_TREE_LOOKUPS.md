# BBC selector tree lookups, 15 December 2026

The first live pass computed 2340 elements. Commit b2ff648ba resolves
the subject's tree root, shadow host, attached root, slot and primary
scope root once per synchronous rule set. The record expires before the
next match. VOX_REPEAT_RULE_TREE_LOOKUPS=1 resolves it again for each
origin and layer in the same binary. Both modes check for a shadow root
before testing the slot tag.

## Focused checks

Under css/, combined_author_matching_test.v passed with default GC and
-prealloc -gc none, slotted_reslot_test.v with preallocation and
shadow_part_matching_test.v with default GC. All ran in both modes.
An initial test compile failed until the new text fixture used as_node().
The compiler used the production module path and `-memory-limit 10G
-cc clang -w -enable-globals -d vox_sparse_ttf -d vox_ui2 -skip-running`.
Final compiles, tests and guards exited zero. Focused executions ran
under a 3 GiB guard and compiler and browser jobs under 12 GiB.

A temporary test with those preallocation flags measured the current
thread while building matching rule sets on a plain div chain, one
lookup per start tag at its source depth from Python HTMLParser.
The 2694 depths ranged up to 22 and summed to 36540. This approximates
tree walks without BBC's rules or element mix. The sum of UA rules,
user rules and author layer counts was 10777 in each process.
Instructions in control, candidate, candidate, control order were
115588776, 113536310, 113835185 and 115359430. The median fell 1.55%
without -prod. The binary and depth list held their hashes throughout.
All four runs and guards exited zero.

## Launch through document PNG

HTTP proxy 127.0.0.1:52610 supplied the BBC homepage and private cache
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
15565004174, Brave 14690781961–14693552589 and Firefox
49369838750–49375611349. Browser, driver and guard exits were zero.
Firefox lacks a separate kernel exit record. These single trials supplied
per-engine references. Body text SHA-256 was
a5bc9bdb6107f98e2bc7230509c3d59a4e2123ddebc5d789366c46cd0f9020cd
with 83 headlines. Vox reported three visible decoded images and each
peer two. Brave 158.1.100.62 and Firefox 162.0 used the
[same binaries as the prior comparison](BBC_FRAGMENT_SERIALIZATION.md).

The managed -prod parallel C build used 33 units, starting at
c151f4014 and verified at a32e92cfc with stable build inputs.
A separate VOX_TRACE_RULE_TREE_LOOKUPS replay logged
6108 reuses. Its 24104033595 instrumented instructions
are excluded. Diagnostic browser, driver and guard exited zero.

tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app ran under a shared publication lease
with pilot PNGs and a run_trial wrapper setting the control flag only
for controls. Runtime discovery ran separately. Odd rounds ran control,
candidate and Brave. Even rounds reversed order.

| Round | Control | Candidate | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15665384527 | 15670336732 | 14644133297 | 14648539124 |
| 2 | 15638416662 | 15673158365 | 14209485494 | 14216806999 |
| 3 | 15494137508 | 15687281891 | 14408995868 | 14408995868 |
| 4 | 15361351004 | 15859787036 | 14358000084 | 14358492126 |
| 5 | 15687276872 | 15505844186 | 14305605801 | 14312206398 |
| 6 | 15537859213 | 15694981387 | 14309188503 | 14314986530 |
| 7 | 15499211949 | 15945043257 | 14277106492 | 14303545353 |
| Median | 15537859213 | 15687281891 | 14309188503 | 14314986530 |

Candidate minus control median was +149422678 instructions (+0.962%).
Candidate won one round. Maximum candidate over minimum control
was 1.0380. Candidate versus Brave lower median was +9.63%.
Maximum candidate over minimum Brave lower bound was 1.1221.
The 0.90 gate failed. Driver and guard exited 1.
Launches spanned 09:22:07–09:24:47 MSK
with one-minute loads 40.77–67.82 on 18 CPUs. Pilot and cohort guards
adopted 20 and 81 processes. Peak sampled cohort
RSS was 911507456 bytes.

**Rejected.** Only round five favored reuse. Contention and variation
make the size and cause of the regression uncertain. The matched
control repeats lookups inside the refactored code, so these numbers
do not measure a separately rebuilt original executable. Commit 002c8be36
restores the previous implementation and retains the new shadow-tree
move test. The combined author matching tests passed again under both
GC configurations after restoring the source.

All 21 content and per-engine pixel audits passed. Each trial and
kernel exit was zero. Cross-engine references differed by 2411026 pixels.
The diagnostic PNG matched the pilot byte for byte. JavaScriptCore
initialized and the trace contained 5869 JavaScript execution and
binding stages. dotcom-bootstrap.js reported a CORS error.

## Live and screenshot verification of the experimental binary

A six-second live capture through the same HTTP proxy with a new
profile and cache reached complete readiness on BBC Home, with 83
headlines and 6068 rule tree reuses. Browser and guard exited zero.
This verifies execution only.

With SCREENSHOT_REUSE_PRODUCTION=1, both guarded compare_screenshots.sh
runs exited 1. The 11 actual PNGs matched byte for byte between arms.
Seven matched upstream exactly. Canvas-text passed with 2033 differing
pixels. Inline-node (6106), ordered-list (2345) and text-decorations
(9976) exceeded upstream tolerances in both arms. The executable hash
remained stable across live and screenshot checks.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | 647f76e5a96f30d65cbe548bd947d4249ac922a54e881cfdfd846356b2d9e692 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Pilot Vox | bf0aa5b0f5aa354a5c4646404a19b220a9bd7924ed46cd3732a762d21157adba |
| Matched Vox | a40a289d06791280a1ce327db715d838411df4e608f3b96bcf4d952b7e40ec49 |
| Build inputs | 5a0702533174df60e3cdb8be62f5d8d0b39115d486228b8f2af21a6027a72be2 |
| Compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| frozen/manifest.json | 30f75298792f6740d898cb1219da30af77cb797583c6f747e7db11da1fc7d409 |
| pilots/vox-0/document.png | ca6e5faa842dfe176bae46906a6f8a68fe6c1f2bed30436e36264e9ecab69400 |
| pilots/brave-0/document.png | 5537355b0867b0bda523692dda58a9b6d4fc21486a64aad319fed63d295fd904 |
| pilots/firefox-0/document.png | 7d76f29fa876026de180d27d2ccc47fd7fdd77b145c2e5c4a81f661320989286 |
| cohort/inputs.json | ad7b395c834cf7cb57c9057af81e6e05c37fc5e78f81df50f4b25dd87d04dae5 |
| cohort/pairs.json | 4a2a38229afa63312d4b76fd746491c092fc2139d99b20c3a4c504591a7b2c32 |
| probe | 5f2a4b00083864a3d8b1644638ca5e3e6e91a524855adab0913530340aa301e3 |
| depths | 3ed15319d359e63b74a1b2f96b1bfe9d3e01aa849fe7a4bcd4e9cd525e403125 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
