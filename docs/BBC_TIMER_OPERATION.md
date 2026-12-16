# BBC timer operation experiment, 14 December 2026

**Rejected.** 49ca34693 sent a boolean repeat flag and an undefined
argument list through the private JavaScriptCore bridge when a timer had
no trailing arguments. This avoided converting the operation string in
addition to [omitting the empty array](BBC_TIMER_INSTRUCTIONS.md).
The launch median rose by 0.09% and four of seven rounds regressed.
Restored the original implementation and retained a test distinguishing
zero arguments from explicit undefined across one-shot and repeating timers.

## Proxy capture and audit

HTTP proxy 127.0.0.1:52610 served a six-second live check and eight-worker
prefetch. tools/page_archive.py fetched the entry HTML separately through
the proxy. tools/bbc_replay_clock.py fixed Date for original-origin
SOCKS/TLS replay without forwarding. This [amplifies timer work](BBC_TIMER_WAKEUPS.md).
Author scripts were retained.

The first 567-response fixture missed dynamic chunks. Both browsers
displayed zero headlines. The diagnostic reference attempt counted Vox
23014935978 and Brave 13225792711–13249003170. Trials, driver and guard
exited 1. A second capture was discarded before replay because its raw
HTML changed. Importing the first archive with --from-archive preserved
all 567 body hashes and added 11 script chunks and one web manifest
requested during the failed replay. The first verification mistakenly
read the discarded manifest and failed. Checking the actual extended
manifest succeeded. The only optional HTTP failure was the malformed
Freight URL's 404.

On that 579-response fixture, guarded tools/bbc_browser_instructions.py
--capture-reference --repeat 1 recorded diagnostic Vox 23275412203 and
Brave 14190651998–14218306137. Both reproduced 87 headlines. Trials,
driver and guard exited zero. No reference launch supplies performance
credit. The comparison used those fixed per-engine PNGs.

## Measurement

The same driver ran --repeat 7 --timeout 65 --control-vox-app Build/v/Vox.app
with --expected-vox and --expected-brave. A run_trial wrapper set
VOX_RETAIN_EMPTY_TIMER_ARRAYS=1 only on control. The leased production
build used -prod parallel C with 33 units, dirty 667752027 verified at
49ca34693. Vox ran JavaScriptCore with observed native timer dispatch.
Brave 158.1.100.62 used V8.

Only discovery and validation enabled timer, layout and instruction-stage
diagnostics. They logged 2899 and 2898 omitted arrays on candidate and
none on control. Candidate processed 2554 and 2552 timer tasks versus
1597 and 1593 for control. Per-call logging and different task counts
prevent attributing diagnostic differences to the shortcut.

Fresh processes, private empty profiles and caches, 1024×768 at 2×,
two seconds to settle, OS filesystem and shader caches retained. Exclusive
coalition counters include launch, setup, owned services and exited helpers
through document PNG encoding. Vox stops before file write. Brave brackets
CDP delivery. External replay, audits, teardown, GPU execution and outside
services are excluded.

## Unprofiled launch instructions

| Round | Control | Candidate | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 16794812623 | 16834734034 | 14179291168 | 14197762854 |
| 2 | 17027967558 | 17046630913 | 13781419808 | 13801017526 |
| 3 | 17195143540 | 16819099738 | 13812883212 | 13825119299 |
| 4 | 16787009341 | 16797061461 | 13918392249 | 13936575158 |
| 5 | 16804382703 | 16787687542 | 13963574488 | 13981890131 |
| 6 | 16839975116 | 16798609750 | 13746994176 | 13758593600 |
| 7 | 16795694516 | 16842851713 | 13640010579 | 13656069413 |

Medians were 16804382703, 16819099738 and 13812883212–13825119299.
Candidate exceeded Brave's lower median by 21.76%. Highest candidate
divided by lowest Brave was 1.24975. The 10% gate failed. Controls
spanned 408134199 instructions, well above the median difference of
14717035. Load at trial starts ranged from 124.74 to 168.33 on 18 CPUs
during 20:32:43–20:36:30 MSK. The smaller totals than the prior
[attribute experiment](BBC_ATTRIBUTE_LOOKUP.md) involve different
fixtures and builds and cannot be credited to this change.

All 21 browser trials and kernel exits were zero. Every capture matched
its engine's reference and body SHA-256
9f86b450a813dc2c130169c8b1edd0ab50ff64e3b57c1a09af395f1bdd417ef1.
Vox decoded three visible images and Brave two. Their references differ
by 2420245 of 3145728 pixels. Driver and guard exited 1 with 79 adopted
processes, no adoption error and 924975104 bytes peak sampled RSS.

## Separate checks

Guarded tools/bbc_three_browser_instructions.py --pilot-only measured
Vox 17069602199, Brave 13785992398–13807978151 and Firefox 162.0
43860665212–43876161938. Vox and Brave reproduced the reference PNGs.
Firefox established a reference with two visible decoded images.
This single pilot does not establish a Firefox median.
Browser trials, driver and guard exited zero.

A separate six-second candidate live check through the proxy reported
complete, 87 headlines and 436 omitted arrays. The NGAS bootstrap failed
CORS and timed out. Browser and guard exited zero. No live timing claim.

V 0.5.3 4f0af06 compiled browserjs/timer_host_roots_test.v with
-memory-limit 10G -enable-globals -d vox_ui2 -w -skip-running -o CHECK,
repository and Build/v/modules on the module path. Both default GC and
-prealloc -gc none passed in both modes under separate 3 GiB runtime
guards. The first builds began before the interval test switched to two
explicit deadlines. A subsequent default build and browserjs/timer_host_test.v
also passed in both modes. The restored implementation passed the roots
test again with -cc clang. Compilers, tests and guards exited zero.

Guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh passed
seven of eleven cases. Differences against upstream were inline-node 6106,
ordered-list 2345, text-decorations 9976 and canvas-text 2033 pixels.
Rerunning those four with VOX_RETAIN_EMPTY_TIMER_ARRAYS=1 produced
byte-identical PNGs. Both scripts and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
| --- | --- |
| Replay HTML | 1092f2f441678dc456339efb93ff49ea9be046aef8ec7caa78df99f7df5c7b8d |
| Vox ref2 | 20d63d6449b6fd66a8743590e57d823977bb9d4c5ff35bb41ee386e4ffdbaec0 |
| Vox paired | de58ed0b92c9e862f4e66283b1fd4aa5a6fae80677bbad3891d392a484743bcb |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| fixed/manifest.json | cb0f00a6536a2447d361aba3dcdd148aa7f2b47c3cbd463dd1a81942e118943a |
| full/manifest.json | b91572a7f06801cb47a384a19b574e9d5257e56832fa54ca064da501e734a294 |
| paired/inputs.json | 2184d57ecbce02872477dbbbc6a542d6d323e540a9261d3045ce0e8c04d1ff14 |
| paired/runtime-libraries.json | 36d70d9c380ac0af35b8dd75b9d211cb86d9a3b1af556357ec5fa3c4dbab753e |
| ref2/pair-1-vox/document.png | de261794c60fb279b200af78b851e7bf5db8b87bbe75923a78a76d4efe54a4db |
| ref2/pair-1-brave/document.png | 4d91a289c6cb748aecdbfc0cfdf24d3ca88f9c62fbf425a2e27a84b872c3cb42 |
| tri/firefox-0/document.png | cc0dbdcc48bb91986d042d517518e16ca98d2247e72a6022a973476849a4a7ce |
