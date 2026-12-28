# BBC resource loader messages, 28 December 2026

3700685ba skips formatting start, success, failure and filter messages
whose return values the loader discards. The timer, filtering, request
accounting and returned errors are unchanged. The control retains formatting.

## Verification

The staged V compiler used -memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -d vox_ui2 with production paths and -skip-running on
loader/resource_loader_test.v (default GC and -prealloc -gc none).
Both binaries ran under 3 GiB guards with default settings and
VOX_RETAIN_DISCARDED_LOADER_LOGS=1. Compiler, test and guard exits were
zero. The added regression checks a missing registered response, the error
and protocol, timer initialization, pending count and formatting paths.

Live https://www.bbc.com/ through VOX_PROXY=http://127.0.0.1:53164 used
private profiles and caches, --enable-javascript and six seconds settling.
Both launches reached BBC Home complete with JavaScriptCore initialized
and exited zero with guard exit zero. JSC_reportCompileTimes logged 850
and 858 optimization entries. VOX_TRACE_LOADER_LOG_SKIPS logged 1403
skipped start and 1403 skipped failure messages live. A separate replay
logged 985 of each with 823 optimization entries. These counts include
internal loader probes and cannot establish external network failure counts.
Both live builds reported bootstrap CORS failure and NGAS timeout.
Replay reported CORS failure. Full script parity and improved live elapsed
time remain unverified.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh and guards exited
1 on both builds. All 11 actual PNGs were byte-identical across builds.
Eight passed. Upstream differences persisted for inline-node (6106 pixels),
ordered-list (2345) and text-decorations (9976).

## Scope

The live cache and eight-worker proxy prefetch supplied tools/page_archive.py
and tools/bbc_replay_clock.py with 635 responses including the malformed
Freight URL returning 404. Original-origin SOCKS/TLS replay had no forwarding,
92 headlines and author scripts enabled. Fixing Date to the HTTP response
date can [amplify timer work](BBC_TIMER_WAKEUPS.md).

Fresh launch through encoded document PNG includes startup, native target
setup, readiness and two seconds settling at 1024 × 768 CSS pixels, 2×,
the same viewport as live. Vox ends offscreen before file write. Brave
on the secondary display includes CDP delivery. Firefox includes Marionette
delivery. Fresh private profiles and browser caches retain OS caches.
Exclusive coalition counters include exited helpers and owned services.
Exited identities may be incomplete. GPU execution, outside services,
replay, subsequent audits and teardown are excluded.

tools/bbc_browser_instructions.py --timeout 180 --capture-reference
--repeat 1 established separate references. An interruption while waiting
for the production build preceded all candidate launches. --repeat 7 used
--control-vox-app Build/v/Vox.app with --expected-vox and --expected-brave
pointing to the original PNGs. A wrapper around run_trial set
VOX_RETAIN_DISCARDED_LOADER_LOGS=1 only in the control environment and
restored it after each call. Diagnostic and reference counts are excluded
from medians. tools/bbc_three_browser_instructions.py --pilot-only used
the same archive without repeat pixel checks or separate Firefox kernel status.

## Launch instructions

| Round | Formatting | Vox | Brave | Firefox | Validation exits |
|---|---:|---:|---:|---:|---|
| refs | — | 17000901236 | 14484192409–14502668097 | — | vox 0, brave 0 |
| diag | — | 17138672566 | — | — | vox 0 |
| 1 | 16406093002 | 16543614108 | 14555821129–14560573304 | — | control 0, vox 0, brave 0 |
| 2 | 16396881867 | 16802067618 | 14188203692–14195595492 | — | control 0, vox 0, brave 1 |
| 3 | 16564833856 | 16573029294 | 14282130978–14301119621 | — | control 0, vox 0, brave 0 |
| 4 | 16564103599 | 17143499649 | 14086011650–14093571525 | — | control 0, vox 0, brave 0 |
| 5 | 16860359724 | unavailable | 14062780543–14068878317 | — | control 0, vox 1, brave 0 |
| 6 | 16649140085 | 16465739089 | 14205713733–14225947217 | — | control 0, vox 0, brave 0 |
| 7 | 16625803923 | 16510436676 | 14212736770–14213516991 | — | control 0, vox 0, brave 0 |
| trio | — | 16384471916 | 14398634120–14409779742 | 47298405274–47304136322 | vox 0, brave 0, firefox 0 |

Thirteen completed Vox launches matched the original Vox reference and
content checks. Only the controls set the formatting switch. Candidate
instructions rose in rounds 1–4 and fell in 6 and 7. Across six completed
pairs the median paired change was +72858272. The candidate median
16558321701 was 0.04% below the corresponding control median 16564468727.5.
The seven controls had median 16564833856. These observations do not
establish an end-to-end speedup.

Brave round 2 differed from its unchanged reference at 268086 pixels.
Round 5 Vox failed the private helper coalition check and was terminated
(cleanup kernel status 15) without a validated count. All other available
kernel statuses were zero. The two engine references differed by 2443902
pixels. No attempt was repeated. The benchmark and guard exited 1.
Acceptance is invalid. The available Vox median exceeded the Brave median
lower bound 14205713733 by 16.56%. Maximum Vox over minimum Brave lower
was 1.2191. The available counts fail the 10% gate (171434996490 >
126565024887). Firefox had one pilot launch.

Runtime discovery and validation exited zero with Vox / control counts
16696701368 / 16658632506 and 16840611782 / 16638377877 respectively.
All launches used shared publication leases. Replay used matching private
registry paths for the driver and 12 GiB memory guard. Adoption errors
were null. The 18-CPU host was heavily contended. Times are MSK and loads
are one-minute averages sampled around launches.

| Job | Time | Load | Adopted PIDs | Peak RSS bytes | Driver and guard exit |
|---|---|---|---:|---:|---:|
| refs | 09:09:50–09:10:05 | 106.47–112.51 | 8 | 878608384 | 0 |
| diag | 09:17:57–09:18:02 | 120.84–122.94 | 2 | 681082880 | 0 |
| pairs | 09:18:55–09:23:17 | 96.29–122.70 | 79 | 927449088 | 1 |
| trio | 09:23:38–09:24:10 | 105.86–115.43 | 21 | 2484584448 | 0 |

## Isolated loader diagnostic

A temporary loader test used the same staged flags with -prealloc -gc none.
After one warmup per case, thread_instruction_snapshot bracketed three
batches of 1000 synchronous ResourceLoader.load calls reusing one image
request for https://missing-image.test/asset/thumbnail/123456789/image.webp.
The first case had no registered response. The second registered a single
byte. Each batch checked all success flags and zero pending loads.
Compiler, tests and guards exited zero.

| Case | Formatting | Candidate |
|---|---|---|
| Missing | 30080317, 30069292, 30108084 | 12792933, 12775166, 12767145 |
| Registered | 33415779, 33416333, 33406813 | 16335137, 16335853, 16342895 |

Median calling-thread instructions fell 57.5% on misses and 51.1% on hits.
The change is retained for this local saving. These batches exclude network
transport, browser startup and rendering.

## Identities

Vox 0.1.9 used -prod -parallel-cc with 33 C units for both builds.
Brave was 159.1.101.67 and Firefox 162.0.2. Dirty shared inputs included
other work between reference and candidate. The first two fields for
each build are input and verified HEAD. Both matched Vox arms ran the same
candidate executable and libraries. Remaining values are SHA-256.

```
refs ce52933df470b64f0be6c8ec6ef481f0ba37f358 f0c7924713c3abc8357e03a7a273b09df0f17b9f
inputs 61acf9cb38ad65b98bdf8fe42cacbb112b74973c36069beb4ced87b2ea50fa39
Vox 0379cdb274d66becb8e825f6ccad17b0aeb67440deabea5cdb9aa3e10e7ca070
pairs 3700685ba52f2e81e6a13f9c00aa9833b4a7c0c6 088d02111190b20182afa09fdf0566576a08177b
inputs 9ddeb31b9d2aec54f80d4b2f20f2b5c8d1cfa7fc1fd87137750d4284eec58062
Vox 1cf4b9b3519b417b32808da001e5e4aad60c93ac3f5f85867f32099244aa1f50
compiler 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5
source 7454d299fa97865b3ab66f26159f97aa0ff691dcd47cc28eef3a7a7c581de28f
document d9723c0415fe3f4373ac8c0ec78158ca06e8b87803c5f7d8f19a0b46113105e0
full/manifest.json 680a190631a5bd848f3921f10b00cd4b91c83c42daa1f576dbcb092b3b15de19
refs/pair-1-vox/document.png e89bf2ae25b3eabd8a3787f24da957a458eea9c769fad8c4a695fc03d9e2054b
refs/pair-1-brave/document.png 464b73d11131a1d66386ae52ea5f01cfdb5619bc9f6cb72399cc0e69323e9362
pairs/inputs.json 8a8004508c3b0f96dae738743f94f712e9a09218eaeb1be11470bd5eb1ec6c5a
pairs/pairs.json 47398cffee40e57fe64dc5ded21834653fd0d7797c615af7be1e05a8d08e1de1
pairs/runtime-libraries.json f89f1261012e5ab225ae171fc0d83f8166bac97b4e4b92914f26fc3e80ba78bc
trio/inputs.json 46c9161c0f934ab5adb4973823ac9a4e7194c5b77965b34d16f35dac21b77c7e
Brave Browser d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb
VoxAdblockWorker 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5
libVoxAVIF.dylib 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9
libVoxLaunch.dylib e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9
libVoxSnapshotDeflate.dylib a109c1b4e737db66e48ca1c247177a1f7bab7e973a387bd82b33cc93133bb6ac
libjs-bulk-runner 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650
firefox 4bc47f7801ecdc1052691f00c2f7a60d960fb299d727e9570e16a9e5d87cbbce
```
