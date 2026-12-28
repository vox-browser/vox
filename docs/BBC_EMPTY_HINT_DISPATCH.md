# BBC presentational hint collection, 28 December 2026

8913abd75 skips the CSS hint collectors and deduplication for HTML tags
known to supply no hints and for div, p and h1–h6 without a qualified
align attribute. It checks the live attributes on each pass. Anchors
keep legacy link colors. The control shares the tag classification helper.

## Verification

The staged V compiler used -memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -d vox_ui2 with production paths and -skip-running on
css/html_hint_dispatch_test.v. Default GC and -prealloc -gc none binaries
each ran under 3 GiB guards with the default path and with
VOX_RETAIN_EMPTY_HINT_DISPATCH=1. Compiler, test and guard exits were
zero. Tests cover align mutations, filtering, active links and image width.

Live https://www.bbc.com/ through VOX_PROXY=http://127.0.0.1:53164 used
private profiles and caches, --enable-javascript and a six-second settle.
Both launches reached BBC Home complete with JavaScriptCore initialized
and exited zero with guard exit zero. JSC_reportCompileTimes logged 801
and 804 optimization entries. VOX_TRACE_EMPTY_HINT_DISPATCH logged
3511 skips live and 3486 on a separate replay with 819 optimization
entries. Both live builds reported bootstrap CORS failure and NGAS timeout.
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
replay, later audits and teardown are excluded.

tools/bbc_browser_instructions.py --timeout 180 --capture-reference
--repeat 1 established separate references. --repeat 7 used
--control-vox-app Build/v/Vox.app with --expected-vox and --expected-brave
pointing to those PNGs. A wrapper around run_trial set
VOX_RETAIN_EMPTY_HINT_DISPATCH=1 only in the control environment and
restored it after each call. Diagnostic and reference counts are excluded
from medians. tools/bbc_three_browser_instructions.py --pilot-only used
the same archive without repeat pixel checks or separate Firefox kernel status.

## Launch instructions

| Round | Full dispatch | Vox | Brave | Firefox | Validation exits |
|---|---:|---:|---:|---:|---|
| refs | — | 16795544961 | 14223436169–14229677463 | — | vox 0, brave 0 |
| diag | — | 17482120910 | — | — | vox 0 |
| 1 | 17434861288 | 16917932115 | 14448849254–14462756146 | — | control 0, vox 0, brave 0 |
| 2 | 16750706355 | 16720824337 | 14253233438–14260059359 | — | control 0, vox 0, brave 0 |
| 3 | 16880837036 | 16787852487 | 14125693852–14126505744 | — | control 0, vox 0, brave 0 |
| 4 | 16926984958 | 16854221717 | 14126048051–14126729200 | — | control 0, vox 0, brave 0 |
| 5 | 16898845642 | 16736225807 | 14095588963–14235128918 | — | control 0, vox 0, brave 1 |
| 6 | 16620397457 | 16801870242 | 14077501580–14091324496 | — | control 0, vox 0, brave 0 |
| 7 | 16713424659 | 16929321629 | unavailable | — | control 0, vox 0, brave 1 |
| trio | — | 16716065762 | 14156719854 | 45039372617–45064531565 | vox 0, brave 0, firefox 0 |

Vox matched the original Vox reference and content checks in all 14
launches. Only the seven control launches set the switch. Candidate
instructions fell in rounds 1–5 and rose in 6 and 7. The median paired
change was −72763241. The candidate median 16801870242 was 0.47% below
control 16880837036. The large first control, later regressions and heavy
contention leave attribution uncertain.

Brave round 5 differed from its unchanged reference by 14622 pixels.
Round 7 exited unsuccessfully (raw kernel status 512) without a validated
interval. Other available kernel statuses were zero. The two engine
references differed by 2439401 pixels. No attempt was repeated or
reference changed. These failures invalidate acceptance. The six available
Brave lower bounds had median 14125870951.5, leaving Vox 18.94% higher
descriptively. Maximum Vox over minimum Brave lower was 1.2026. The
10% gate also fails on the counts (169293216290 > 126697514220).
The Firefox pilot supplies only one observation.

Runtime discovery and validation exited zero with Vox / control counts
17090442731 / 16924000362 and 16745355600 / 16727045663 respectively.
All launches used shared publication leases. Replay used matching private
registry paths for the driver and 12 GiB memory guard. Adoption errors
were null. The 18-CPU host was heavily contended. Times are MSK and loads
are one-minute averages sampled around launches.

| Job | Time | Load | Adopted PIDs | Peak RSS bytes | Driver and guard exit |
|---|---|---|---:|---:|---:|
| refs | 08:01:16–08:01:33 | 74.30–75.26 | 8 | 839892992 | 0 |
| diag | 08:09:30–08:09:35 | 83.21–85.58 | 2 | 707297280 | 0 |
| pairs | 08:10:59–08:15:27 | 86.31–166.25 | 79 | 931299328 | 1 |
| trio | 08:15:45–08:16:27 | 118.88–130.67 | 19 | 2365358080 | 0 |

## Identities

Vox 0.1.9 used -prod -parallel-cc with 33 C units for both builds.
Brave was 159.1.101.67 and Firefox 162.0.2. Dirty shared inputs included
other work between reference and candidate. The first two fields for
each build are input and verified HEAD. Both matched Vox arms ran the same
candidate executable and libraries. Remaining values are SHA-256.

```
refs d6a4f1014e18217e6502b762490e40fde903c968 50f2dc847c3eb1601b28213e568ae5e3fb4cee80
inputs f4f5ea2a180192852c0878b44c1ef7cd9806ca0cdf24d9475a59b80e17434962
Vox 360a21026d6d8ac7b5b07fc394908006804a4bb465bbe60782b76d6511c47581
pairs 8968364ddeaaf47dd1dd1a862cfb9613895622c4 ed15a619dd2bede0f156381b7856e0750090a1ce
inputs 046099df9827b4f75b9c0da93648b2f799559038cab1491e8f12345fe2d42aa2
Vox b756718e8ac3a3cfa4f6cf10314fb3e58f31df3dc62437f21dc5c3477c96b4fc
compiler 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5
source 542f42dc62754540e2d33c684939704b4d5acbbf677158887e487986827187e1
document a66d80b744be1afbed69e56d08437e4014f80103986cbb64e69f7bb6f28b376d
full/manifest.json 7b708254638ba622d50bdf7eb0800d60e8a889536bbf717035f5893b8d2ddea0
refs/pair-1-vox/document.png 5209ae611574ea30801c20e99657013cf62fd88cf8ca1349986528c3a37d62e6
refs/pair-1-brave/document.png 622d65cc1968ea726c23341e1d3a45f0c93f504dee307d18f75aa9b55a3cd432
pairs/inputs.json fdcfbcdaec9c05d8ee4f8465aa9a4cac4a5703e1072de079722c4b2c5c4075ca
pairs/pairs.json a8ab5b5f316294b149881f85ea0f075a184a5b6054622c1229a9832f3238dbeb
pairs/runtime-libraries.json a1393caae151f7bdbfa4bed9f8587a65863ef3d79079b81c542dedc1365aba91
trio/inputs.json 2bad96fbab4412f61117b7a8a46393e342eb58de9ab319b5092875e533435dd6
Brave Browser d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb
VoxAdblockWorker 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5
libVoxAVIF.dylib 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9
libVoxLaunch.dylib e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9
libVoxSnapshotDeflate.dylib a109c1b4e737db66e48ca1c247177a1f7bab7e973a387bd82b33cc93133bb6ac
libjs-bulk-runner 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650
firefox 4bc47f7801ecdc1052691f00c2f7a60d960fb299d727e9570e16a9e5d87cbbce
```
