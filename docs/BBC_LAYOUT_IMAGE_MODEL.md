# BBC image model reads, 28 December 2026

27bc523bf resolves the HTML image model once within each source or natural
size read. This avoids repeated installation of the adoption hook. Later
reads still fetch the live model. Decoded SVGs keep their isolated document
and inherit font policy. Input and object providers retain their paths.

## Verification

The staged V compiler used -memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -d vox_ui2 with production paths and -skip-running on
layout/image_layout_source_test.v (default GC and -prealloc -gc none)
and layout/svg_image_tree_reuse_test.v (default GC). Each binary ran under
3 GiB guards with default settings and VOX_REPEAT_LAYOUT_IMAGE_MODEL=1.
Compiler, test and guard exits were zero. Tests cover changing dimensions,
availability, live sources and SVG replacement with bitmap data.

Live https://www.bbc.com/ through VOX_PROXY=http://127.0.0.1:53164 used
private profiles and caches, --enable-javascript and six seconds settling.
Both launches reached BBC Home complete with JavaScriptCore initialized
and exited zero with guard exit zero. JSC_reportCompileTimes logged 857
and 852 optimization entries. VOX_TRACE_LAYOUT_IMAGE_MODEL logged 2927
size and 1415 source reads live. A separate replay logged 2248 size and
910 source reads with 822 optimization entries. A single image can
account for multiple reads. Both live builds reported bootstrap CORS failure and NGAS
timeout. Replay reported CORS failure. Full script parity and improved
live elapsed time remain unverified.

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
VOX_REPEAT_LAYOUT_IMAGE_MODEL=1 only in the control environment and
restored it after each call. Diagnostic and reference counts are excluded
from medians. tools/bbc_three_browser_instructions.py --pilot-only used
the same archive without repeat pixel checks or separate Firefox kernel status.

## Launch instructions

| Round | Repeated reads | Vox | Brave | Firefox | Validation exits |
|---|---:|---:|---:|---:|---|
| refs | — | 16735829196 | 14457639909–14461940243 | — | vox 0, brave 0 |
| diag | — | 17103864859 | — | — | vox 0 |
| 1 | 16720334935 | 16826642760 | 14421224405–14429803580 | — | control 0, vox 0, brave 0 |
| 2 | 17127772081 | 16659451303 | 14185747885–14190326377 | — | control 0, vox 0, brave 0 |
| 3 | 16835763473 | 16803165953 | 14124341873–14124933850 | — | control 0, vox 0, brave 0 |
| 4 | 16847208311 | 16625428955 | 14060549389–14077577631 | — | control 0, vox 0, brave 0 |
| 5 | 16718189482 | 16833386079 | 14257406938–14276888963 | — | control 0, vox 0, brave 0 |
| 6 | 16747415285 | 16560765076 | 14234254400–14237764603 | — | control 0, vox 0, brave 0 |
| 7 | 16758574920 | 16649265360 | 14167187291–14176634857 | — | control 0, vox 0, brave 0 |
| trio | — | 16748088990 | 14273082497–14292300627 | 46295245075–46297485552 | vox 0, brave 0, firefox 0 |

All 21 round launches passed content checks and matched their own original
reference exactly. The two engine references differ at 2439401 pixels.
All available kernel statuses were zero. There were no retries. Only the
seven control launches had the switch set. Candidate instructions fell
in rounds 2–4, 6 and 7 and rose in 1 and 5. The median paired change
was −109309560. The Vox median 16659451303 was 0.59% below control
16758574920. Host contention and the large second control limit attribution.

Vox used 17.44% more instructions than Brave’s median lower bound
14185747885. Even the lowest Vox count exceeded the highest Brave upper
bound. Maximum Vox over minimum Brave lower was 1.1972. The benchmark
and guard exited 1 because the 10% gate failed (168333860790 >
126544944501). The Firefox pilot supplies a single observation.

Runtime discovery and validation exited zero with Vox / control counts
17041588674 / 16765189849 and 16827801812 / 17005855540 respectively.
All launches used shared publication leases. Replay used matching private
registry paths for the driver and 12 GiB memory guard. Adoption errors
were null. The 18-CPU host was heavily contended. Times are MSK and loads
are one-minute averages sampled around launches.

| Job | Time | Load | Adopted PIDs | Peak RSS bytes | Driver and guard exit |
|---|---|---|---:|---:|---:|
| refs | 08:22:20–08:22:39 | 105.17–115.67 | 8 | 905543680 | 0 |
| diag | 08:29:58–08:30:03 | 79.06–83.38 | 2 | 661831680 | 0 |
| pairs | 08:30:49–08:34:37 | 71.78–121.25 | 78 | 872054784 | 1 |
| trio | 08:34:54–08:35:24 | 108.49–115.62 | 20 | 2419343360 | 0 |

## Identities

Vox 0.1.9 used -prod -parallel-cc with 33 C units for both builds.
Brave was 159.1.101.67 and Firefox 162.0.2. Dirty shared inputs included
other work between reference and candidate. The first two fields for
each build are input and verified HEAD. Both matched Vox arms ran the same
candidate executable and libraries. Remaining values are SHA-256.

```
refs 8968364ddeaaf47dd1dd1a862cfb9613895622c4 ed15a619dd2bede0f156381b7856e0750090a1ce
inputs 046099df9827b4f75b9c0da93648b2f799559038cab1491e8f12345fe2d42aa2
Vox b756718e8ac3a3cfa4f6cf10314fb3e58f31df3dc62437f21dc5c3477c96b4fc
pairs 9ab70be8cf0f393fc8ccebf0ec910be1f6d37f61 27bc523bfbc54a058ccec0c881a336a258185f10
inputs f145cbf739027c35157140d1798de2b6083774c78473368022cd183006e624a4
Vox cfcf39965502976dc6ecb0ca148d1a319cbb4a38aba3c5e60720e145cb37beb5
compiler 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5
source a555ab53d3c22bfc626e19b698a6b84d9c6af14fe41e1e1f9811e3e25707b80f
document 474f1534ff2d621e4c19342ae238d13b70cde8e748e71b56a5dfd7f0ed0a6693
full/manifest.json a30c77e704bcda375a94e1fab75af211e9109dd491ee85343ce7442699afecca
refs/pair-1-vox/document.png ebbd09547865aaeaeb81c0ffb1c2e364ad89a7aefa64b33d6c4d9723f2802def
refs/pair-1-brave/document.png 622d65cc1968ea726c23341e1d3a45f0c93f504dee307d18f75aa9b55a3cd432
pairs/inputs.json ec4be386c134234cb73d50a18754d79e46b25a08469cb6331b77a4c63e26f10a
pairs/pairs.json a449dbef18c7bf3dc8f7f4077254d47ce02f758d2a28db732ad7879d635dd02c
pairs/runtime-libraries.json a8905e4389db687c5253a2c73e39365dbdc603238151d756b4ff9e1018be3912
trio/inputs.json 9b578ad783c6443efdca897bb701dd6a39206acc7479b5cb6b9f3997bb213e1a
Brave Browser d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb
VoxAdblockWorker 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5
libVoxAVIF.dylib 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9
libVoxLaunch.dylib e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9
libVoxSnapshotDeflate.dylib a109c1b4e737db66e48ca1c247177a1f7bab7e973a387bd82b33cc93133bb6ac
libjs-bulk-runner 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650
firefox 4bc47f7801ecdc1052691f00c2f7a60d960fb299d727e9570e16a9e5d87cbbce
```
