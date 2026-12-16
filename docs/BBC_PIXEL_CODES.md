# BBC snapshot compression, 16 December 2026

Vox reduced median instruction count by 3.66% over seven matched pairs, with a
reduction in every pair. Median PNG work dropped 88.54%. **The comparison with
Brave is inconclusive.** The observed median was 0.08% lower than Brave's
lower-bound median. Six Brave pixel failures invalidate the comparison and the
worst ratio of 1.0335 exceeds the 0.90 target.

Commit 8ec416006 changes macOS PNG encoding. It does not change page layout,
painting or JavaScript. The previous encoder tried a fixed Huffman block,
reached the size limit on a BBC capture and started again with six zlib bands.
A precomputed dynamic DEFLATE tree gives short codes to 255 and 0 and uses
one bit for the only distance emitted. Opaque pixels always contain a 255
alpha byte. Inputs below 64 KiB keep fixed codes. The sampling rules,
compressed-size ceiling, Adler-32 checks and fallback paths are unchanged.

**Tradeoff.** The same pixels produced a 2054494-byte PNG instead of
1475343 bytes (+39.3%). Encoding finished with less CPU work. This is a
launch-through-PNG improvement, with no claim of faster first paint.
Writing or transferring the larger file can cost more after this endpoint.

## Focused measurements

A six-second live proxy capture recorded 465739472 root instructions from
capture_converted to capture_document_encoded. The initial sample failed to
identify Vox, so it was discarded. A second live launch sampled PID 80365.
Both browsers and guards exited zero. I inflated the first PNG's unfiltered
2048×1536 RGBA stream, preserving each row's zero filter byte. A diagnostic
flat encoder without the output ceiling needed 2627666 bytes against a
2582425-byte budget. The ordinary fixed block returned zero. The new
encoder used 2054344 bytes under the original limit.

A separate clang -O3 driver used the same 8193-byte pitch for both arms,
calling ladybird_v_snapshot_compress_png_rows then native_snapshot_deflate_rows
on a decline. It alternated order across seven pairs in one process. Each
result was independently inflated and compared with all 12584448 input bytes.
The measurement covers the compression calls through their return, excluding
joining the chunks, decoding, PNG framing and disk writes. RUSAGE_INFO_V4
process instructions and monotonic nanoseconds include dispatch work.
This test was under the 3 GiB guard. Two setup builds failed on missing C
declarations. The corrected driver and its guard exited zero.

| Round | Fixed + bands | Pixel codes | Fixed + bands ns | Pixel codes ns |
|---|---:|---:|---:|---:|
| 1 | 463220960 | 46748731 | 18464000 | 5101000 |
| 2 | 459199681 | 46788960 | 20554000 | 6261000 |
| 3 | 453959098 | 46657317 | 18744000 | 5093000 |
| 4 | 454514416 | 46684755 | 18916000 | 5147000 |
| 5 | 454171636 | 47001967 | 21260000 | 6599000 |
| 6 | 454468234 | 46797092 | 20463000 | 6054000 |
| 7 | 454557559 | 46786985 | 19129000 | 6976000 |

Median compression time fell from 19.129 to 6.054 ms. Median process
instructions fell from 454514416 to 46786985 in this isolated loop.

## Full workflow

The HTTP proxy at 127.0.0.1:52610 supplied https://www.bbc.com/ and its
resources. Eight curl workers supplemented a private native cache.
tools/page_archive.py and tools/bbc_replay_clock.py sealed 580 responses
including the malformed Freight URL's 404. The fixture fixes Date, which
[amplifies timers](BBC_TIMER_WAKEUPS.md). Original scripts ran over
original-origin SOCKS/TLS replay without forwarding. Replay missed site.webmanifest. The bootstrap CORS
failure remains. The homepage audit found 88 headlines and body SHA-256
8dab8adbce25856b4bbbc67f008243215472cf34a27fef153f9d94fc65413d39.

I used tools/bbc_browser_instructions.py --capture-reference --repeat 1.
The initial Vox launch was blocked by ambient NO_PROXY and no_proxy, with
no measurement. Brave returned 14856530661–14868942193 and supplied its
reference. Driver and guard exited 1. With both variables removed the
Vox-only reference recorded 15073516406 and exited zero. Both reference
images stayed pinned throughout. An instrumented candidate launch recorded
14970666354, logged pixel_codes=1 and confirmed JavaScriptCore initialization
and compilation. It used 53727372 root instructions for PNG encoding.
The separate fixed-code diagnostic failed ownership validation when an
unrelated adblock worker PID 98527 vanished. No count or kernel status was
available, driver and guard exit 1. The separate library discovery and
validation launches for both arms passed. Diagnostics receive no credit.

The uninstrumented command used --repeat 7 --timeout 90 --control-vox-app
Build/v/Vox.app with --expected-vox and --expected-brave set to the original PNGs. A run_trial wrapper
added VOX_FIXED_PIXEL_CODES=1 only to control. The same leased production
build used -prod -parallel-cc with 33 units, dirty 68401b701 verified at
8ec416006. Original order was control, Vox, Brave, reversed on even rounds.
Fresh private profiles and caches, retained OS caches, 1024×768 at 2×,
two seconds to settle, Vox offscreen and Brave on the secondary screen.
The 12 GiB run_memory_bounded guard used --adopt-pids-from with the same
private registry as --memory-guard-registry. Other builds shared this
18-CPU host. Every attempt is included.

Exclusive resource coalition counts run from process creation through
encoded document PNG including startup, setup, readiness, exited helpers
and owned services. Individual exited identities are incomplete. Vox ends
before disk write, Brave includes CDP delivery. GPU execution, replay,
outside services, later audits and teardown are excluded. PNG columns
are root-process deltas between conversion and encoding and are already
included in the total. They isolate the encoder more closely than the
launch medians. The 10% criterion requires ten times maximum Vox to be
at most nine times minimum Brave lower bound and every validation to pass.

00:31:55–00:34:24 MSK, one-minute load 18.22–46.35.

| Round | Control | Candidate | Brave interval | PNG control | PNG candidate |
|---|---:|---:|---:|---:|---:|
| 1 | 14933179466 | 14680210210 | 14389969048–14411826738 | 468825163 | 53735193 |
| 2 | 15308391026 | 14380981691 | 14344685345–14346233453 | 469412682 | 53637036 |
| 3 | 14815047264 | 14256292098 | 14204387742–14228968434 | 471435114 | 53788712 |
| 4 | 14800177089 | 14349699825 | 14453695342–14479168991 | 469097607 | 53795588 |
| 5 | 14958933405 | 14676948631 | 14395307254–14415687415 | 469655042 | 54059729 |
| 6 | 14929454605 | 14519596785 | 14476906352–14484873161 | 470746163 | 53797207 |
| 7 | 14532770942 | 14383214789 | 14441722628–14441722628 | 468875085 | 53806145 |

All 21 content and ownership checks passed and all kernel exits were zero.
All 14 Vox captures matched their original reference. Brave rounds 1–4
and 6 differed by 79870 pixels in a 472×266 region at (32, 882). Round 7
differed by 79873 pixels. Those six validation exits were 1. All other
validation exits were zero. No pixel tolerances or references changed.
The two engine references differed by 2446835 pixels.

Across 7 valid Vox pairs the medians were 14929454605 and 14383214789 (-3.66%).
Candidate won 7, median paired change -409857820.
PNG medians were 469412682 and 53795588.
All observed Vox and Brave lower medians were 14383214789 and 14395307254
(-0.08%). Maximum Vox over minimum Brave was 1.0335.
Driver and guard exit 1, 78 adopted processes and peak sampled RSS 931250176 bytes.

## Correctness checks

tools/native_snapshot_pixel_runs_test.cpp passed with clang++ -std=c++20
-O3 -Wall -Wextra -Werror and again at -O1 with address and undefined
behavior sanitizers. The new mixed opaque fixture exercises the original
limit, checks that fixed codes overflow and verifies the decoded dynamic
stream. All 328 bounded round trips, noisy fallback and 44 pitched-row
cases passed. tools/test_native_snapshot_png.py --compression-library
with a locally compiled service passed Cocoa comparisons under ARC and
non-ARC. Compiler, test and guard exits were zero. Execution used 3 GiB
guards with pinned libdeflate 1.24.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh on the earlier
build with the control option and on the published candidate produced
11 byte-identical actual PNGs. Both drivers and guards exited 1 with the
same upstream failures in inline-node (6106 pixels), ordered-list (2345)
and text-decorations (9976). A six-second live proxy check of the candidate
confirmed complete readiness, 88 headlines, 134 image elements and the
new codec in use (2172124 payload bytes), browser and guard exit 0.

## Separate pilot

tools/bbc_three_browser_instructions.py --pilot-only used the same archive
and candidate binary. Vox 0.1.9 returned 14386017502 and Brave 158.1.100.62
returned 14576985503–14577244037. Firefox 162.0 had a plugin-container
outside the verified coalition during ownership sampling. The browser
reported exit 0 with no separate kernel status. The driver and guard
exited 1. No valid Firefox count or three-browser comparison resulted.
The [previous Firefox pilot](BBC_BASELINE_WARMUP.md) used a different
archive and remains separate.

## SHA-256

| Input | SHA-256 |
|---|---|
| refs Vox | eb57ecda5be15cb6c26c40b1922789fa5d95892b3663c1b7b808ef26ce6332f8 |
| refs compiler | d797ea7481123d9f7cf4634c913193ea7a06a5c14c8b3bc1913ba3b406e1c134 |
| refs build inputs | 2bcacd3d8b8c3aa88a33a8e46c90033afea9d8c8ad3967affad01c5e5727a81c |
| refs Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| refs VoxAdblockWorker | 930a746b06a8530e88dfa95121f9eb1d68c51d3503b1d3e142e918aa2a1302a2 |
| refs libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| refs libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| refs libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| refs libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib | 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650 |
| cohort Vox | 5b1190f2862837f3d4e93f46bd418bf0122277de573b24686332eb43785583be |
| cohort compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| cohort build inputs | 05bf54f386c8b084bca5dad91121405ed5e555bf6f0bef328fc91781f9ce35f5 |
| cohort libVoxSnapshotDeflate.dylib | a109c1b4e737db66e48ca1c247177a1f7bab7e973a387bd82b33cc93133bb6ac |
| trio firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| native/include/native_snapshot_pixel_runs.h | 02778ca6591277bf5a2d9a208562eafabef32b568b1c990b6bab3983f522eea4 |
| tools/native_snapshot_pixel_runs_test.cpp | 214afa74948b98c7dc813b29f3a985c0725666fc602c6df6dadb15e46fbfac0a |
| raw/manifest.json | 6f8f1361268a3a2022fbe78b6ae969fab21156aa516533de769f5f3cf237ea03 |
| frozen/manifest.json | 5bd2bc966eb1afa338a549747d2be5efa8cbccf80cbcfea5f2e21ef32ed861ec |
| refs/pair-1-brave/document.png | 29c924b6af49b5bb56b0b186a98dcdd6d428e1d2547943cd57292746f828d461 |
| pilot/pair-1-vox/document.png | 6a8b11c096ee3450f78eaa8d7dd4bc722f419e3bb87d91edd1b73bb7f343386a |
| cohort/inputs.json | 8602776d3f412df27cad7d384114c6c369cd6260f531036fe373a85ea98f03e4 |
| cohort/pairs.json | 4763af4c140857d512310b6ddd7ef349375d7caf9cbd5b5cc35e5dff116356dc |
| cohort/runtime-libraries.json | 94aee01ef82c1b82cb05a4c75f8ee54f0c2892b6d1191c02439c461cc9e80524 |
| trio/inputs.json | cc6ff65ca50cecd1fdf9c055634c50130fe43954207bf171bc95993987470e20 |
| test.dylib | 08fd3611de37704b525324042a2ed073a4835dfe10fbd8e7075dde8ca2e89382 |
| kern | 767c4986dc2efe69bbb82e264f782fd3525167712c90b3be78b9bc03e35d3b67 |
| rows | c605ef670efc191734af3669240aff7bcab06947f9e353d63b6648c924cc65f1 |
| Original HTML | 6c4f4e11ec478392acb69fa7aa713ae80a93645ead4b3a926297b8558539dba1 |
| Replay HTML | 4b60b59ed433f7ae4d67fa88eb1038394da1a69b3bde3d98934030b29568986f |
