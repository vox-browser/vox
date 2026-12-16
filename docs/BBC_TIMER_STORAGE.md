# BBC timer storage, 15 December 2026

**Reverted in 9dd105759.** Both launch medians increased. The restored
implementation passed the timer roots suite with both allocators,
including the retained nested callback regression test. The following
measurements describe the experiment.

Commit 72f542d34 shares the Web IDL value converter within a timer
host and stores the protected callback pointer in the timer record.
Additional arguments retain individual protections. Each callback still
captures its incumbent settings. VOX_SEPARATE_TIMER_STORAGE=1 creates a
converter per callback and appends the callback to the roots array.
Both modes share the new record type and cleanup routine.

## Focused checks

The staged compiler used production module paths and
`-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf -d vox_ui2 -skip-running`.
browserjs/timer_host_roots_test.v passed with default GC and
-prealloc -gc none in both modes. It checks repeated arguments,
cancellation, intervals, callbacks scheduling timers and retained
value counts. The new nested test initially used run_all_timers twice.
The first turn already sets the clock to max_i64, leaving a nested
60-second delay beyond the next turn. Both candidate executions and
a preallocated control exited 1. The corrected test advances through
two finite deadlines and checks intermediate roots. All final compiler,
test, probe and associated guard exits were zero. Compilers and browsers
used 12 GiB guards and focused executions used 3 GiB.

A temporary preallocated test without -prod warmed 100 callbacks,
then measured 32 batches of 100 no-argument JavaScript timeouts
scheduled at 60000 ms and delivered with run_all_timers. It checked
3300 callbacks, an empty ID map and restoration of the protected value
count. Calling-thread instructions in order were 230073634 separate,
219313785 shared, 220319657 shared and 230304551 separate.
The median reduction was 4.51%.

## Proxy capture and launch protocol

HTTP proxy 127.0.0.1:52610 supplied https://www.bbc.com/ via a private
cache and eight-worker prefetch. tools/page_archive.py sealed 567
responses including a malformed Freight font URL returning 404.
The pilot lacked 11 dynamic chunks. Vox recorded zero headlines.
All three failed the headline inventory check. The pilot driver and
guard exited 1. Diagnostic counts were Vox 13161850905, Brave
13283338803–13301378784 and Firefox 46876837390–46904731002.
The first expansion added those 11 scripts. Three further requests
then appeared. A second expansion added those scripts. Each expansion
verified the hashes of every previously captured body and HTTP 200 for
every new script. The cohorts below remain separate.

tools/bbc_replay_clock.py fixed Date, [amplifying timer work](BBC_TIMER_WAKEUPS.md).
Author scripts used original-origin SOCKS/TLS replay without forwarding.
Each launch used a fresh process, private profile and cache, 1024×768
CSS pixels at 2× and two seconds to settle. OS filesystem and shader
caches remained. Vox ran offscreen, Brave used secondary display placement.
Exclusive coalition counters include startup, target or window setup,
readiness polling, owned services, exited helpers and PNG encoding.
Exited task identities are unavailable. Vox stops before disk write,
Brave includes CDP delivery and Firefox brackets WebDriver delivery.
Post-capture audits, teardown, outside services, replay server and GPU
execution are excluded.

tools/bbc_three_browser_instructions.py --pilot-only supplied per-engine
references for each fixture before measurement. Vox 0.1.9, Brave
158.1.100.62 and Firefox 162.0 returned 87 headlines on each expanded
fixture. Vox showed three visible decoded images and each peer two.
Firefox was pilot only. Both Vox builds used -prod -parallel-cc,
33 units. The matched production build began on dirty 8ad309cdd
and verified at 72f542d34 with identical build input hashes.

tools/bbc_browser_instructions.py ran with --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app, fixed pilot references and a wrapper
setting VOX_SEPARATE_TIMER_STORAGE=1 only for control. Both drivers shared
their private PID registries with run_memory_bounded. Separate
--capture-reference diagnostics used VOX_TRACE_TIMER_STORAGE=1 with
thread load stages. JavaScriptCore initialized. The audit reported
a CORS failure for dotcom-bootstrap.js. Full script parity is unverified.

## Incomplete replay with 578 responses

Pilot Vox 15295293958, Brave 14780305317–14782560683, Firefox
45997550779–46002063571. Body text SHA-256 was
8b9ecb8798cf382abaa6f68a05c717605a6157e701b399c68dde091c45b4522c.
The diagnostic recorded 3433 JavaScript execution and binding stages,
1829 no-argument registrations and HTTP 404 for three dynamic scripts.

| Round | Separate | Shared | Brave | Shared minus separate |
|---|---:|---:|---:|---:|
| 1 | 15035827588 | 15173375815 | 14370014729–14384125080 | 137548227 |
| 2 | 15139957821 | 15038533233 | 14243404449–14245150943 | -101424588 |
| 3 | 15161079279 | 15490831552 | 14076021186–14077306712 | 329752273 |
| 4 | 15376023577 | 15095292481 | 14301902502–14303021026 | -280731096 |
| 5 | 15101119209 | 15166743567 | 14348320688–14357835988 | 65624358 |
| 6 | 15716624840 | 15285505774 | 13970707982–13995299698 | -431119066 |
| 7 | 15020293012 | 15485921260 | 14154949057–14155781595 | 465628248 |

Median instructions rose from 15139957821 to 15173375815 (+0.22%).
Brave's median lower bound was 14243404449 (+6.53% for Vox).
Maximum Vox over minimum Brave lower bound was 1.1088.
From 14:50:13 to 14:54:31 MSK one-minute load ranged from 148.38 to
175.91 on 18 CPUs. The next fixture's pilot overlapped the last round.
Pilot and cohort guards adopted 20 and 80 processes. Peak sampled
cohort RSS was 856981504 bytes. All 21 kernel and validation exits
were zero. Content, ownership and per-engine pixels passed. Cross-engine
references differed by 2420634 pixels. Driver and guard exited 1.

## Replay with 581 responses

Pilot Vox 16144202913, Brave 14697350912–14712326000, Firefox
45911398291–45913740761. Body text SHA-256 changed to
e71032298d676827fc62a74e0fb6f1c88fa20c3f51842dd503ebfe30f4063cee.
The diagnostic logged 5952 JavaScript execution and binding stages
and 3799 no-argument registrations. There were no missing scripts.
The cohort replay missed site.webmanifest. The pilot also missed
apple-touch-icon.png. This fixture's pilot used the matched Vox binary.

| Round | Separate | Shared | Brave | Shared minus separate |
|---|---:|---:|---:|---:|
| 1 | 16183718757 | 16264089102 | 14436812878–14438258118 | 80370345 |
| 2 | 16127967207 | 16236146800 | 14237564923–14239810708 | 108179593 |
| 3 | 16048859789 | 16562094396 | 14388179730–14411798581 | 513234607 |
| 4 | 16267544450 | 16027156954 | 14608491716–14627388134 | -240387496 |
| 5 | 16019458175 | 16303822945 | 14519152875–14520581698 | 284364770 |
| 6 | 16190692492 | 16477801957 | 14691752404–14698893619 | 287109465 |
| 7 | 16391238713 | 16291001446 | 14714655452–14739366835 | -100237267 |

**Rejected.** Median instructions rose from 16183718757 to 16291001446
(+0.66%). The shared version lost five rounds. Its median paired
increase was 108179593. The observed Brave median lower bound was
14519152875 (+12.20% for experimental Vox). Maximum Vox over minimum
Brave lower bound was 1.1633, above the 0.90 gate.

All 21 kernel exits were zero and all content checks passed. All 14
Vox ownership and pixel checks passed. Brave differed from its pilot
by 65836 pixels in rounds 1–5 and 7 and three pixels in round 6.
All seven Brave validations exited 1. The cross-browser result is
diagnostic only. Cross-engine references differed by 2428499 pixels.
Driver and guard exited 1. No launch was excluded or retried.
Both expanded pilots and diagnostic drivers and guards exited zero.

From 14:59:58 to 15:04:31 MSK one-minute load ranged from 121.24 to
150.82 on 18 CPUs. Pilot and cohort guards adopted 20 and 80 processes.
Peak sampled cohort RSS was 910213120 bytes. Contention and variation
limit attribution. Neither fixture established a page-level benefit.
No elapsed rendering improvement was demonstrated.

## Live and screenshot checks

The same experimental binary reached BBC Home through the live proxy
with 87 headlines, complete readiness and 437 no-argument timer
registrations. The six-second diagnostic used a fresh profile and
cache. The audit included a bootstrap CORS failure and NGAS timeout.
Browser and guard exited zero.

Both guarded compare_screenshots.sh runs with SCREENSHOT_REUSE_PRODUCTION=1
exited 1. All 11 actual PNGs matched byte for byte between modes.
Seven matched upstream exactly and canvas-text passed with 2033
different pixels. Inline-node (6106), ordered-list (2345) and
text-decorations (9976) exceeded upstream tolerances in both modes.
The executable hash stayed stable throughout these checks.

## SHA-256 identities

The complete/ prefix identifies the 581-response fixture.

| Input | SHA-256 |
|---|---|
| Raw HTML | f41219b54064397b76bc89109d8cc2010afb77d7f6a6a329e7d0872657e1e53d |
| Pilot Vox (567 and 578) | 121e372f17ca262edbc809429c4ec506d10d31780cf63115b7642e802b369394 |
| Build inputs | 24c47999d80b89a0168b477d4bc54623831f7a3d1ffe815eb0995f1865ad840e |
| Compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Probe source | b685c1f63c1ba038146d4fbf828ca7ba97a00c3f80b32a17176ec1f1dcbfcae8 |
| probe | 2a06f2c86f12f783ea0d75d0323542aebb8c3c7bc33b96848d1a5e969ffa0042 |
| initial-frozen/manifest.json | 54786f523baaaab08ccd42191a27be7fa3c849bbfe0b8fdd46c2671f854dbdff |
| initial-refs/inputs.json | d5271ffa2cdd0e656ca7dc0caf9e2484a66cb336ce74e989d3b238a6bcfba0f8 |
| raw/manifest.json | e8a35d6c7bde1492ad4aa20d6fff7176d86dbf8f9f05c9828a89e3292a1f8d68 |
| frozen/manifest.json | ad7b9ae26d40b97fcfae047dabccb6b0605d09fdf9700b32d020ca4eb93ed07d |
| refs/inputs.json | 17086999034ed395fa727e81c75c68c4a0d66652f01beea5d67601a995e4804d |
| cohort/inputs.json | e7f3faeaccec2114348c3f361b0084f1857fb005ae9c612676dd9cbf9eabb78c |
| cohort/pairs.json | 2a5a618dae342133c9cc12237e7dca4ac4090b6cda5fb78b98b395960f001874 |
| refs/vox-0/document.png | 3eadd14b2276047805cca592c3b6160a738744460101aa0a19d5db371fbb9ebe |
| refs/brave-0/document.png | 011fcf6237b3b7fe3942f44a17bbb1c2cc421740b18410f8b53999ba16fda9ee |
| refs/firefox-0/document.png | 82366afc517d8ca3c97d1e7a8a05c9b2093a8c8fa989acf61ad42b19d8514865 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox | cd2975690887de74d79dff4a0c54d6b4ab85e7902a88de760818c1d65e23f97e |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
| complete/raw/manifest.json | 5180efe76c9fd1c79763c10562639b7ac4cf8546ee7a40809e82d817e5f44587 |
| complete/frozen/manifest.json | 78847222a351e7b3e4f909d3784b717397978d9ed94e5f39c6e791aed3202fd9 |
| complete/refs/inputs.json | c71cca110bc347e8b1e50276c3ee4bf4b98edb05fbb2545b2c4b4ae8d24e358b |
| complete/cohort/inputs.json | f4aec91e305c9c7c9917619314b363386f8720299c37e618203ac778496f9420 |
| complete/cohort/pairs.json | 0768b307e472b3a3a0f9265c15c95c2a4c535e6429972d977e4672102077d60f |
| complete/refs/vox-0/document.png | 04b7d533993d4bd99dfba36c0e214585bead2944e62d6088bedf01c988fbe425 |
| complete/refs/brave-0/document.png | ebdfb8a193a6278a11514c4f87c74aecfbc9fb52a4a87b10ace64e86be7abc22 |
| complete/refs/firefox-0/document.png | 82366afc517d8ca3c97d1e7a8a05c9b2093a8c8fa989acf61ad42b19d8514865 |
