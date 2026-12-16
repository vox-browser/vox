# BBC overflow containment, 15 December 2026

**No launch gain established.** Commit 0c8685b57 shares the existing
layout-or-paint containment check when propagating scrollable overflow.
The child border contributes before containment stops the descendants.
VOX_SEPARATE_OVERFLOW_CONTAINMENT=1 restores both separate checks.

Only six rounds completed. Their diagnostic medians were 15896706974
control, 16029931597.5 combined and 14315717279 Brave lower bound.
Combined was 0.84% above control and 11.97% above Brave. Two paired
changes favored combined and the median paired change was +137584628.5.
Even the available maximum Vox / minimum Brave ratio was 1.1684
versus the 0.90 goal. The seventh Vox count is unavailable.
These data cannot establish a rendering time gain.

## Focused checks

The initial six-second live proxy trace showed 16 layouts, nine led
by image changes. A temporary test parsed the proxied HTML with
html.parse_document, ran document layout at 1024×768 and measured
20 calls to measure_document_scrollable_overflow. Each thread counter
interval excluded clearing cached overflow. Four fresh preallocated
processes ran control, candidate, candidate, control.

* An abandoned shortcut for empty non-scrolling boxes used 719593592,
  722379600, 720030610 and 722855354 instructions. Median savings
  below 0.01% did not justify another index lookup.
* Combined containment used 716990956, 693961115, 694359271 and
  720439709 instructions. Median cost fell 3.42% in this isolated
  non-production test. This is the basis for retaining the change.

layout/overflow_alignment_test.v passed in both modes under default GC
and -prealloc -gc none, including border and descendant extents for
none, size, layout and paint containment. The staged compiler used
-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf
-d vox_ui2 -skip-running and the production module path. Compiler,
focused runtime, probe and guard exits were zero. Jobs used
run_memory_bounded with 12 GiB and 3 GiB for focused runtime checks.

## Launch through document PNG

The [previous protocol](BBC_TEXT_RUN_POSITIONS.md) applies. HTTP proxy
127.0.0.1:52610 supplied live resources and a fresh GET for
https://www.bbc.com/ with eight-worker curl prefetch. page_archive.py
and bbc_replay_clock.py sealed 573 responses including a malformed
Freight 404. Fixed Date [affects timers](BBC_TIMER_WAKEUPS.md).
Original scripts ran on original origins over SOCKS/TLS replay
without forwarding. Replay missed site.webmanifest and the pilot
also missed apple-touch-icon.png. Fresh processes, private profiles
and caches, retained OS caches, 1024×768 at 2× and two seconds to
settle. Vox ran offscreen and Brave used the secondary display.

Exclusive coalition counts include startup, window and target setup,
owned services, exited helpers, readiness polling and PNG encoding.
Individual exited helper identities are incomplete. Vox ends before
disk write, Brave includes CDP delivery and Firefox brackets WebDriver
delivery. Audits, teardown, GPU execution, outside services and
replay are excluded.

tools/bbc_three_browser_instructions.py --pilot-only recorded Vox 0.1.9
15954257624, Brave 158.1.100.62 14569548315–14575555213 and Firefox
162.0 46566807174–46612867180. All three exits were zero, with no
separate Firefox kernel status. The single pilots agreed on 87 headlines
and body text SHA-256
a2491cc42417eb893e9f8d81c6d52edbeb751cda53450e0f1480e19af00a62e0.
Visible decoded images numbered 3, 2 and 2.

The managed -prod -parallel-cc build used 33 units with identical
input hashes at dirty 61470fb27 and dirty 65b64b01b. Under a shared
publication lease, tools/bbc_browser_instructions.py --repeat 7
--timeout 90 --control-vox-app Build/v/Vox.app used both pilot PNGs.
A wrapper set the separate option only for control. Even rounds reversed
the column order. No benchmark retries.

| Round | Separate | Combined | Brave | Combined minus separate |
|---|---:|---:|---:|---:|
| 1 | 16141362611 | 16549664915 | 14778059363–14783652389 | 408302304 |
| 2 | 16058182429 | 15970910774 | 14387915481–14388435270 | -87271655 |
| 3 | 15873527934 | 16112074359 | 14455393246–14466136102 | 238546425 |
| 4 | 15831580138 | 16088952421 | 14171871993–14239412481 | 257372283 |
| 5 | 15854321654 | 15890944486 | 14243519077–14270600360 | 36622832 |
| 6 | 15919886014 | 15840775805 | 14163895986–14165816979 | -79110209 |
| 7 | 16522781529 | unavailable | 14435755346–14442896272 | unavailable |

Round seven Vox PID 3707 failed the ownership check. A concurrent
code-cache helper PID 3734 referenced gh2157/ab/control-2 and vanished
before identity verification. Validation exited 1 and cleanup recorded
kernel status 15. The other 20 captures passed content and per-engine
pixel checks with zero kernel and validation exits. All 13 measured
Vox ownership checks passed. Cross-engine references differed by
2425580 pixels. One-minute loads ranged from 110.65 to 169.64 on 18
CPUs during 22:27:46–22:33:08 MSK. Heavy contention limits attribution.
Pilot, diagnostic and cohort guards adopted 20, 2 and 81 processes via
shared PID registries without adoption errors. Peak cohort RSS was
862584832 bytes. Pilot and diagnostic drivers and guards exited zero.
Cohort driver and guard exited 1.

## Independent validation

A separate --capture-reference with VOX_TRACE_OVERFLOW_CONTAINMENT=1
logged 18667 combined checks. JavaScriptCore initialized with 4515
execution and binding stages. The bootstrap script failed CORS.
Scripting parity remains unverified.

The first post-build live proxy check returned a navigation error
after CONNECT timed out. A separate six-second live check after proxy
recovery reached complete with 88 headlines and initialized JavaScriptCore.
It logged no combined checks, so eligibility is confirmed only for replay.
Both live browser and guard exits were zero despite the first error.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh and its guard
exited 1 in both modes. All 11 actual PNGs matched byte for byte
across modes. Both failed inline-node (6106 differing pixels),
ordered-list (2345) and text-decorations (9976).

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | 1a703f7f99535f2c2579665d929a8115471a7ef3ab4e18c1f3c4add5cb6a4a40 |
| Replay HTML | 33cda5938ab1c3d2fe09d3360873abd4df06ef2a3ecf0fe0992426bb79c2ca96 |
| Pilot Vox | 30f2032d12acfde69ccd990527eae1ae48e92a6a11ae1afcb1f10f7460451ff3 |
| Build inputs | bf295c409216f14c0b06febba4177e51356c56cd2357d0ca2631cf95f4929cbb |
| Compiler | 45c7e3f95a83198bf22cbf67d1f6a394c5938ac5027df3054b3e83d32197fbfb |
| Focused compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Probe source | a984191fdc2076d8d5b9636cbd76480d49a9f9c8b647df2e14307e5a60d05f65 |
| probe | 93cf8a9c292b6165c2d9e8ef73bddb930a482d42aed083c5622890bc06f87f3b |
| ct/probe | c9bbb49c0a2ee1175fd9331a93f3197ec7531b71a51a90776daab81557b75b40 |
| raw/manifest.json | 86d6ff668dc52975154447bb4dd3346962d1ec317e04a2da6c1820360bde927c |
| frozen/manifest.json | b28ec5bdef30784edb01289f067a0f96a996285f28daf7be77297534baea2e76 |
| refs/inputs.json | 6fac3b4d247176a5964366208815ceea57364f2791d830404ebac98b38080b22 |
| cohort/inputs.json | 0818e397121801616918c4774cc4cc5e59216f22095f86f806574d9ee88f9a25 |
| cohort/pairs.json | be50c0a301ca25d00259375d37a2fada969d3130fd195d12c3865cff66f4a6c5 |
| refs/vox-0/document.png | a44baeda24f8f488648e573b89d33a204f776f13a44e33e9a83681230ceda12d |
| refs/brave-0/document.png | 422aed9f7d29f3d92d58d36fce1b7a5bef3961cb4f3c7ca0a210ef7fc159176f |
| refs/firefox-0/document.png | 94f625ffd13226ed312e2d0cc603e3496c2e17304c691ea8043de5a608de9122 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox | 01bdaeaec90c16e28835d5cf98c7592c51725603927ac5615d4074d70b761011 |
| VoxAdblockWorker | 930a746b06a8530e88dfa95121f9eb1d68c51d3503b1d3e142e918aa2a1302a2 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
| libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib | 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650 |
