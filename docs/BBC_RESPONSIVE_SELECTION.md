# BBC responsive image selection, 15 December 2026

The live proxy trace recorded 12 layout passes. Image boxes recheck
their source before each pass. Commit 40e917891 selects the first URL
with the lowest qualifying density, or the first at the greatest density,
in one pass. It preserves the sorting path for NaN densities. Commit
5383bccf1 reuses a fallback URL on an image box only when src, srcset,
sizes and display scale are unchanged. A live available request takes
precedence. The cache does not store decoded data or intrinsic dimensions.

## Checks

The staged compiler used -memory-limit 10G -enable-globals -cc clang
-w -skip-running. html/source_set_test.v compared unsorted, duplicate,
width and density candidates against the old algorithm. The layout test
layout/image_layout_source_test.v checked request replacement, attribute
edits and scale changes with default GC and again with -prealloc -gc none.
Both modes of each binary ran with 3 GiB guards. All compiler, test and
guard exits were 0.

## Capture

A six-second live capture and eight-worker prefetch used HTTP proxy
127.0.0.1:52610. tools/page_archive.py and tools/bbc_replay_clock.py
sealed 578 responses, including a malformed Freight URL returning 404.
The replay kept author scripts at original origins with a fixed Date
and no forwarding. [Fixed Date increases timer activity](BBC_TIMER_WAKEUPS.md).
Each launch used a fresh process, private profile and cache, OS caches
retained, 1024×768 document at 2× and two seconds to settle.

Exclusive coalition instructions include startup, window setup, owned
services and exited helpers through encoded document PNG. Vox ends before
file write. Brave brackets CDP delivery and Firefox brackets WebDriver
delivery. Replay, audits, teardown, GPU execution and outside services
are excluded. Both drivers used 12 GiB guards with PID adoption.

tools/bbc_three_browser_instructions.py --pilot-only recorded Vox
17016685640, Brave 158.1.100.62 14614977782–14618328570 and Firefox
162.0 49478187587–49486890383. All three passed with 89 headlines and
body text SHA-256 b3eb7d9c5ae2884ad2d0895ec2385c6211eff9eef611566e03cf47242649048d.
Vox decoded three visible images and its peers two. Pilot browser, driver
and guard exits were 0. Firefox has only this pilot.

## Comparison

tools/bbc_browser_instructions.py --repeat 7 --timeout 65 used unchanged
pilot PNGs and --control-vox-app Build/v/Vox.app. A run_trial wrapper set
VOX_SORT_IMAGE_CANDIDATES=1 and VOX_REPARSE_LAYOUT_SRCSET=1 only on control.
Image and timer host diagnostics ran only during discovery and validation
and in a separate live check. A shared lease pinned the production binary.

The dirty -prod -parallel-cc build used 33 units, starting at 40e917891
and verified at 5383bccf1 with identical input SHA-256
c45e0ca9a63ac311eb63567344b3f837a87688fed358d62bada8ef11a82c0011.

| Diagnostic | Mode | Trial exit | Launch instructions | Linear selections | Reuses |
| --- | --- | ---: | ---: | ---: | ---: |
| discovery | control | 0 | 17451558585 | 0 | 0 |
| validation | control | 0 | 17295233228 | 0 | 0 |
| discovery | vox | 0 | 17430798526 | 148 | 662 |
| validation | vox | 0 | 17266316183 | 148 | 596 |

Both candidate diagnostics recorded 58 seven-candidate and 90 nine-candidate
selections. The JavaScriptCore runtime initialized and timer callbacks ran.
The following uninstrumented rounds ran left to right in odd rounds and
in reverse in even rounds.

| Round | Control | Updated | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 17110585902 | 17108828268 | 14690248363 | 14716538083 |
| 2 | 17259122222 | 16928240333 | 14211637005 | 14211945903 |
| 3 | 16897878673 | unavailable | 14180319630 | 14180319630 |
| 4 | 17189965520 | 17279173749 | 14186556365 | 14204633695 |
| 5 | 16897437457 | 17023913040 | 14135668255 | 14161447232 |
| 6 | 16921586520 | 17048544758 | 14087565244 | 14098719680 |
| 7 | unavailable | 17168787272 | 14573517168 | 14573991078 |
| Median | 17016086211.0 | 17078686513.0 | 14186556365 | 14204633695 |

The updated path used fewer instructions in 2 of 5 rounds with both Vox counts.
Within those pairs, the median change was -0.363%.
The change between all available medians was +0.368%.
Vox was 20.39% above Brave's lower median.
Maximum observed Vox divided by minimum Brave was 17279173749/14087565244 = 1.2266.
The 18-CPU host had one-minute load averages of 11.74–19.97
between 01:24:22 and 01:26:28 MSK.
The result misses the Brave target and does not establish a live speedup.

| Guard | Driver and guard exit | Peak RSS bytes | Adopted PIDs | Adoption error |
| --- | ---: | ---: | ---: | --- |
| tri | 0 | 2535325696 | 20 | None |
| paired | 1 | 917258240 | 76 | None |

All 19 completed browser processes exited 0 with matching per-engine
pixels and text. Vox and Brave references differed by 2436633 of 3145728
pixels. Updated round 3 and control round 7 each failed ownership checks
and exited the trial with status 1, cleanup status 15. PID 82603 was
an ad-blocking worker gone before verification. PID 86417 belonged to
a concurrent code-cache workload outside the measured coalition.
The driver and guard exited 1.

The comparison fails acceptance. No rounds were retried. The combined
measurement cannot attribute a change to either optimization individually.
Concurrent workloads included another production build.

## Live check and regressions

Both six-second proxy captures reached completion with 89 headlines.
The updated capture recorded 148 linear selections and 931 reuses
with JavaScriptCore initialized. Browser and guard exits were 0.
Live resources can change between requests.

SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh passed
svg-image-source-switch-same-size exactly (command and guard exit 0).
The smoke set had seven exact matches and canvas-text within tolerance
(2033 pixels). Inline-node (6106), ordered-list (2345) and text-decorations
(9976) failed. All four nonexact images matched the control byte for byte.
Both smoke commands and guards exited 1.

## Isolated diagnostic

A temporary layout test used the same staged flags as the preallocated
layout test, without -prod. The fixture retained the src, srcset and sizes
of all 71 responsive img tags in the archived HTML. Each fresh process
read calling-thread counters around ten passes of select_layout_source
at display scale 2 with one initially empty image box per element.
Parsing the document and writing output were outside the counters.

In order the counts were 106296987 control, 12978396 updated, 12972956
updated and 105774320 control. Median instructions fell 87.8% in this
isolated loop. All 710 selected URLs were equal across runs. Compiler,
test and guard exits were 0. This diagnostic does not include network,
decoding, full layout or painting.

## SHA-256 identities

| Input | SHA-256 |
| --- | --- |
| test4 | 26ab243bddea1d40aa8ba01c469dc9e31840f67db31cddc22dccab89ea7a5211 |
| images.html | 79feb4afc2093537cb3c407a2ea0ddda469a74af25fc4aa412e319389cecb482 |
| selected1 | 14bf9218b1b4089d69d832fd075c17fd38b25fe04815af450521307b6bedafe7 |
| Original HTML | c4a7a46fef76df23aac7a52b6a3a0606d34f2f570bdcf0929f482f7b58a4ae8a |
| Pilot Vox | 78352f06f0c8edaa6c7ca5c72d7ffb586f85d6fddbcd96b9c68030fb4a084459 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | fb5db93e0cf26144c10fff7392fca7e60e31bf7cfae465a8b27a1d2d65b6fcc3 |
| fixed/manifest.json | 16ae3447ce39707f862636e96bac44c463c0e39c3333440e8c05abf75c9aa6a4 |
| tri/inputs.json | ee007b3c7bda40dce97025dbb4e1a1470bcaab717a4ccbf07dfe79a4bc8c9d70 |
| paired/inputs.json | 752829da850bee4a4df79772bdf60f7d6d0610d84685597c3837a223a0e8aed7 |
| paired/runtime-libraries.json | 737bfe96f79365630660b2cc3ce182e5eacc6fb9fbf44e10a1396d84a00af71b |
| tri/vox-0/document.png | 2225cde1bcbd8b857a958f36a55456e79df0018bca382c62dacc67e389c61713 |
| tri/brave-0/document.png | b8f1873bff848a8a5309bdc8a74bc4c9dee3b9c019b8583888b0f4c505a86687 |
| tri/firefox-0/document.png | 0172a58cb43e90178f3cdaecbf2466dcb2163c91b0b6e5992ca7825e924314f4 |
| after/document.png | e70d05f4614ffd653c2a96f07a887dfc35ba80d1f80b8568aabab2ed757818b7 |
