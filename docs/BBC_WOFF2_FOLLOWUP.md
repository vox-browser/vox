# BBC decoder follow-up, 28 December 2026

The [WOFF2 change](BBC_WOFF2_GLYPHS.md) saved 11.32% in isolated
conversion of the six fonts on the earlier page. This fresh snapshot
shows no reliable whole-browser improvement. The default won four of
seven matched rounds and the median difference was only 0.03%.
Six Brave pixel failures invalidate acceptance. Observed instructions
also missed the 10% gate. Host contention was severe on the 18-CPU
machine. These numbers cannot establish a change in rendering time.

## Validation

The earlier archive was gone. HTTP proxy 127.0.0.1:52996 replaced the
unavailable prior port. A live six-second screenshot of https://www.bbc.com/
with VOX_TRACE_WOFF2_BROTLI=1 logged six decodes and completed with
browser and guard exits 0. The fresh curl prefetch encountered HTTP/2
and tunnel errors. Its guard exited 1, as did a resume attempt that
failed creating an existing directory. Reusing the finished downloads
and fetching remaining resources over persistent HTTPS tunnels succeeded.
tools/page_archive.py sealed 621 responses plus 14 from the live cache,
including the malformed Freight URL's 404. tools/bbc_replay_clock.py
fixed Date to the HTTP date. [Timer behavior differs from live](BBC_TIMER_WAKEUPS.md).

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh returned 1,
as did its guard. Seven cases were exact. The other cases repeated
the previous differing-pixel counts for inline-node (6106), ordered-list
(2345), text-decorations (9976) and canvas-text (2033). Earlier PNGs
were unavailable for direct comparison.

Commit e7b789c18 adds --control-retain-woff2-glyph-allocations to
tools/bbc_browser_instructions.py and records it in inputs.json.
It sets VOX_RETAIN_WOFF2_GLYPH_ALLOCATIONS=1 only for the Vox control.
python3 tools/bbc_browser_instructions_test.py passed 127 tests under
the 3 GiB guard, both exits 0.

## Launch through PNG

The driver used --capture-reference --repeat 1 for fresh references.
With JSC_reportCompileTimes and font tracing enabled, Vox logged
JavaScriptCore compilation and six decodes. Diagnostic instructions
were 18062959763 Vox and 15036236676–15040945582 Brave. Both browsers,
driver and guard exited zero. The reference PNGs differ across engines
by 2443558 pixels. Scripting and rendering parity remain unverified.

The unprofiled comparison used --repeat 7 --timeout 180 with both
unchanged PNGs via --expected-vox and --expected-brave, the new control
flag and --control-vox-app Build/v/Vox.app. Both arms used the same
Vox 0.1.9 production executable, built from dirty 612f921f4 with
-prod -parallel-cc in 33 units. Brave was 159.1.101.67. Odd rounds
ran control, default and Brave. Even rounds reversed that order.
The driver checked input hashes throughout under a publication lease.

Original-origin SOCKS/TLS replay retained author scripts and disabled
forwarding. Fresh processes with empty profiles and caches used 1024×768
at 2× with two seconds of settlement and retained OS caches. Vox was
offscreen and Brave on the secondary display. Exclusive coalition
instructions include startup, native setup, readiness, exited helpers
and owned services. Individual exited identities are incomplete.
Vox stops before PNG file write and Brave includes CDP delivery.
GPU work, outside services, replay, subsequent audits and teardown
are excluded. All 21 content audits passed with 92 headlines.
All kernel exits were zero. The 12 GiB guard shared the driver's PID
registry, adopted 83 processes without errors and sampled peak RSS of
846282752 bytes. Driver and guard returned 1. All attempts follow.

02:10:48–02:25:26 MSK, one-minute load 111.01–303.01.

| Round | Control | Default | Brave interval | Default minus control |
|---|---:|---:|---:|---:|
| 1 | 16825957139 | 16560279934 | 15068626666–15072853831 | -265677205 |
| 2 | 17237165172 | 17231507441 | 14366761655–14441577082 | -5657731 |
| 3 | 16729712684 | 17300520366 | 15316626190–15706341854 | 570807682 |
| 4 | 17483471272 | 16925684421 | 14634844329–14655911187 | -557786851 |
| 5 | 17086951934 | 17648304349 | 14681194755–14700917312 | 561352415 |
| 6 | 17410911144 | 16545972336 | 14350525530–14350525530 | -864938808 |
| 7 | 17479199768 | 17932213746 | 14987751287–15036194780 | 453013978 |

Brave validation exited 1 in rounds 2 through 7 for differing pixels
(14622, 69726, 14622, 14622, 14622 and 350560 respectively).
All other browser exits and audits passed.
Control and default medians were 17237165172 and 17231507441 (-0.03%).
Default won 4 rounds, median paired change -5657731.
Brave lower median was 14681194755. Vox used +17.37% relative to Brave.
Maximum Vox over minimum Brave was 1.2496. The 10% target requires 10 × 17932213746 ≤ 9 × 14350525530.

## Three-browser pilot

tools/bbc_three_browser_instructions.py --pilot-only on the same archive
reported 17098811426 Vox, 14410709440–14430034159 Brave and
46997020502–47007765810 Firefox 162.0.2 instructions. Firefox includes
Marionette screenshot delivery. All three browser exits, driver and
guard exits were zero. Firefox lacks separate kernel status in this
driver. The pilot pins its own references and measures only one launch
per browser. It cannot establish repeatability.

## SHA-256

| Input | Digest |
|---|---|
| Vox | e25567bca46d6b931c903dece522c943b1388c71c362ff33b38cbf169939fba3 |
| Build inputs | 05d4136c9f6154019bc939c811dc7faafc5ca097867eaf5640c4ac3e70ef3253 |
| Compiler | 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5 |
| Brave Browser | d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb |
| VoxAdblockWorker | 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | a109c1b4e737db66e48ca1c247177a1f7bab7e973a387bd82b33cc93133bb6ac |
| libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib | 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650 |
| firefox | 4bc47f7801ecdc1052691f00c2f7a60d960fb299d727e9570e16a9e5d87cbbce |
| Original HTML | 5627e94d5033f1aca66f81ae01a86d01affa2931b56881869c9a391ec34f260a |
| Replay HTML | 50db06872dae4bd2c57dc5831eb79acaeebd0e39e4971ffff53a8a0fd92f01ae |
| full/manifest.json | 483daac41decce3f480c89d0c42dae9cca595582bf28d7b91ab2b83ea26b24d3 |
| refs/pair-1-vox/document.png | 2913d1ce4229d557f2ccb1431f23afa0f17cee382110842dc054ac7662320e92 |
| refs/pair-1-brave/document.png | 781bf147ff3035fd05f3ab513a429433fa61e2157806dfd1496e30f22a43f995 |
| cohort/inputs.json | 08a300476068986c775a855054a4e75a9ec16ada3e007f8733823b6f433f81b3 |
| cohort/pairs.json | 3d12f73ef70e6cbf81c44ec293181daaf210b838dbd1a099e12c7b6d9dd32e1d |
| cohort/runtime-libraries.json | 09df3392a8901876b89b6ab476edf5e7a265b35ad49f4de538f0548aea41332d |
| trio/inputs.json | 9f946c07e11323f3535f5d4393518e84dfc12788fd6d0dde51aeb2fd2daa75e7 |
