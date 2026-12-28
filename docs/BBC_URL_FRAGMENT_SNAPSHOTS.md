# BBC URL fragment snapshots, 28 December 2026

ce52933df reads URL fragments directly from immutable snapshots. Clearing
an absent fragment uses the canonical snapshot and skips rebuilding the
URL. A present empty fragment still requires removing the trailing hash.
Edits continue to produce independent records.

## Verification

The staged V compiler used -memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -d vox_ui2 with production paths and -skip-running on
dom/url_record_snapshot_test.v (default GC and -prealloc -gc none)
and dom/url_cache_copy_owner_test.v (preallocation). Each binary ran under
3 GiB guards with default settings and VOX_COPY_URL_FRAGMENT_RECORD=1.
Compiler, test and guard exits were zero. Tests cover canonicalization,
empty fragments, direct edits, URL aliases and Blob ownership. Under
preallocation 32 paired absent reads and clears consumed no additional
thread arena space after warmup.

Live https://www.bbc.com/ through VOX_PROXY=http://127.0.0.1:53164 used
private profiles and caches, --enable-javascript and six seconds settling.
Both launches reached BBC Home complete with JavaScriptCore initialized
and exited zero with guard exit zero. JSC_reportCompileTimes logged 806
and 846 optimization entries. VOX_TRACE_URL_FRAGMENT_SNAPSHOT logged 1446
fragment reads and 1761 avoided rebuilds live. A separate replay logged
727 reads and 1042 avoided rebuilds with 824 optimization entries.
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
--repeat 1 established separate references. --repeat 7 used
--control-vox-app Build/v/Vox.app with --expected-vox and --expected-brave
pointing to those PNGs. A wrapper around run_trial set
VOX_COPY_URL_FRAGMENT_RECORD=1 only in the control environment and
restored it after each call. Diagnostic and reference counts are excluded
from medians. tools/bbc_three_browser_instructions.py --pilot-only used
the same archive without repeat pixel checks or separate Firefox kernel status.

## Launch instructions

| Round | Record copies | Vox | Brave | Firefox | Validation exits |
|---|---:|---:|---:|---:|---|
| refs | — | 16651964381 | 14349754868 | — | vox 0, brave 0 |
| diag | — | 17089140381 | — | — | vox 0 |
| 1 | 16821471643 | 16848142773 | 14501758162–14502889348 | — | control 0, vox 0, brave 0 |
| 2 | 16872741988 | 16792864485 | 14215140776–14231111812 | — | control 0, vox 0, brave 0 |
| 3 | 16855938842 | 16668988691 | 14335157728–14340563474 | — | control 0, vox 0, brave 0 |
| 4 | 17369496166 | 16836661293 | 14272112694–14289279467 | — | control 0, vox 0, brave 0 |
| 5 | 16861978836 | 16860368250 | 14053660281–14064807756 | — | control 0, vox 0, brave 0 |
| 6 | 16821644617 | 16801400799 | 13866258714–13876614253 | — | control 0, vox 0, brave 1 |
| 7 | 16673271933 | 16746604821 | 14242695182–14243728684 | — | control 0, vox 0, brave 0 |
| trio | — | 16765254350 | 14121680281–14130036775 | 47601035221–47602272478 | vox 0, brave 0, firefox 0 |

All 14 Vox launches matched the Vox reference and content checks. Only
the seven controls set the copy switch. Candidate instructions fell in
rounds 2–6 and rose in 1 and 7. The median paired change was −20243818.
The Vox median 16801400799 was 0.32% below control 16855938842.
Host contention and the large fourth control limit attribution.

Brave round 6 differed from its unchanged reference at 14622 pixels.
All content checks passed and all available kernel statuses were zero.
The two engine references differ at 2439401 pixels. No attempts were
repeated. The benchmark and guard exited 1 and the pixel failure invalidates
acceptance. Including all seven rounds, Vox used 17.97% more instructions
than Brave’s median lower bound 14242695182. Maximum Vox over minimum
Brave lower was 1.2159. The counts also fail the 10% gate (168603682500 >
124796328426). The Firefox pilot supplies a single observation.

Runtime discovery and validation exited zero with Vox / control counts
16848722381 / 16963814133 and 17010948985 / 17002255783 respectively.
All launches used shared publication leases. Replay used matching private
registry paths for the driver and 12 GiB memory guard. Adoption errors
were null. The 18-CPU host was heavily contended. Times are MSK and loads
are one-minute averages sampled around launches.

| Job | Time | Load | Adopted PIDs | Peak RSS bytes | Driver and guard exit |
|---|---|---|---:|---:|---:|
| refs | 08:40:45–08:40:57 | 105.81–108.84 | 8 | 842006528 | 0 |
| diag | 08:57:33–08:57:38 | 125.20–129.50 | 2 | 691929088 | 0 |
| pairs | 08:58:52–09:03:26 | 81.68–117.18 | 81 | 919814144 | 1 |
| trio | 09:03:45–09:04:19 | 121.56–125.26 | 19 | 2483552256 | 0 |

## Identities

Vox 0.1.9 used -prod -parallel-cc with 33 C units for both builds.
Brave was 159.1.101.67 and Firefox 162.0.2. Dirty shared inputs included
other work between reference and candidate. The first two fields for
each build are input and verified HEAD. Both matched Vox arms ran the same
candidate executable and libraries. Remaining values are SHA-256.

```
refs 9ab70be8cf0f393fc8ccebf0ec910be1f6d37f61 27bc523bfbc54a058ccec0c881a336a258185f10
inputs f145cbf739027c35157140d1798de2b6083774c78473368022cd183006e624a4
Vox cfcf39965502976dc6ecb0ca148d1a319cbb4a38aba3c5e60720e145cb37beb5
pairs ce52933df470b64f0be6c8ec6ef481f0ba37f358 f0c7924713c3abc8357e03a7a273b09df0f17b9f
inputs 61acf9cb38ad65b98bdf8fe42cacbb112b74973c36069beb4ced87b2ea50fa39
Vox 0379cdb274d66becb8e825f6ccad17b0aeb67440deabea5cdb9aa3e10e7ca070
compiler 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5
source 41b7a5eb560f20957f3698e54c2f3037ffd389ed676511e4864e64a3ce43a971
document 3fe341441100b4022ba1f871fcb0974e8ef078a330d854afeaec4e5931aced91
full/manifest.json 47458425064c22a21fff6d6671339130a37ac80eac9d3d5c45126436c04d71c7
refs/pair-1-vox/document.png cbb1eb25c83bdb8f81d55e5d20b2e82c961976448250cae6f9de457049652175
refs/pair-1-brave/document.png 622d65cc1968ea726c23341e1d3a45f0c93f504dee307d18f75aa9b55a3cd432
pairs/inputs.json 765e922d01e344ed467ad998f059b9c1ca729778a715efc7d60fdb80946b499e
pairs/pairs.json 57e0314652d6dc992769a68580e0b7a062c258571606743d878cd169cd22fcba
pairs/runtime-libraries.json f379b01d61e6cd86ac7d289bc4deea497d6af48ba0ff1cf34228eda266ab91a5
trio/inputs.json 29fdcfa6dd55b86c0836ab16ab4f9ffc72a56c7083d5d38caff0241cce105f64
Brave Browser d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb
VoxAdblockWorker 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5
libVoxAVIF.dylib 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9
libVoxLaunch.dylib e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9
libVoxSnapshotDeflate.dylib a109c1b4e737db66e48ca1c247177a1f7bab7e973a387bd82b33cc93133bb6ac
libjs-bulk-runner 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650
firefox 4bc47f7801ecdc1052691f00c2f7a60d960fb299d727e9570e16a9e5d87cbbce
```
