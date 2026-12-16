# BBC element geometry descriptors, 15 December 2026

**The target remains open.** Commit 04914bdcb builds a combined
descriptor table once in the realm for HTML wrappers. Foreign elements
retain the common set. The owner-bound offsetParent remains separate.
VOX_SPLIT_GEOMETRY_DESCRIPTORS=1 restores two installations on HTML.

The six rounds with counts had medians of 15422981039.5 split,
15333393943.5 combined and 14652592961.5 Brave lower bound.
Combined was 0.58% below split and 4.65% above Brave. Four paired
differences favored combined, with median change −56188807.5.
Maximum available Vox / minimum Brave lower bound was 1.0862
against the 0.90 goal. The seventh Vox count is unavailable and two
Brave captures failed pixel checks. These diagnostic counts include
both pixel failures. Host contention and variation limit attribution.
The results establish neither a launch win nor a rendering time gain.

## Focused checks

The initial six-second proxy trace logged 2130 childNodes:64 queries.
compact/shared_geometry_test.v passed under default GC and -prealloc
-gc none for split and combined, including own key order for HTML and
SVG, receiver checks, deletion, scrolling and live reads. The staged
compiler used -memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -d vox_ui2 -skip-running and the production module
path. Compiler, focused runtime, probe and guard exits were zero.
Jobs used run_memory_bounded with 12 GiB and 3 GiB for focused runs.

A temporary preallocated JavaScriptCore test warmed 2000 objects
then measured 20000 HTML geometry installations on the calling thread.
It retained the objects and checked the final object's 14 keys.
Fresh processes in split, combined, combined, split order used
334006650, 330756517, 327782493 and 336153984 instructions.
Median cost fell 1.73% in this non-production test.

A standalone jsc timing screen suggested individual definitions might
be cheaper. The same V probe rejected a loop over cached keys with
353507320, 476612753, 472589542 and 350121252 instructions in bulk,
loop, loop, bulk order. A separate JavaScriptCore C API diagnostic
recorded 351490268 and 351325549 for bulk, 475076527 and 474245916
for the loop, 365788425 and 364733840 for fixed names and 338529186
and 337099819 for a combined table. Only the combined implementation
went into the measured production build.

## Launch through document PNG

The [previous protocol](BBC_OVERFLOW_CONTAINMENT.md) applies. HTTP
proxy 127.0.0.1:52610 supplied live resources and a fresh GET for
https://www.bbc.com/ with eight-worker curl prefetch. page_archive.py
and bbc_replay_clock.py sealed 580 responses including a malformed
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
15537482282, Brave 158.1.100.62 14548327480–14561907332 and Firefox
162.0 47792779895–47793322708. All three exits were zero, with no
separate Firefox kernel status. The single pilots agreed on 88 headlines
and body text SHA-256
336cba1a7605285cf8a170d1d230aa6407c8e32e5d5d9d2035e27ea72a7c9aa1.
Visible decoded images numbered 3, 2 and 2.

The managed -prod -parallel-cc build used 33 units with identical
input hashes at dirty 96c3b9729. Under a shared publication lease,
tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app used both pilot PNGs. A wrapper
set the split option only for control. Even rounds reversed the
column order. No benchmark retries.

| Round | Split | Combined | Brave | Combined minus split |
|---|---:|---:|---:|---:|
| 1 | 15375699214 | 15312158214 | 14971280447–14971864785 | -63541000 |
| 2 | 15423016260 | 15425582997 | 14557881792–14560802714 | 2566737 |
| 3 | 15473666286 | 15325638663 | 14653897248–14662541683 | -148027623 |
| 4 | 15389985839 | 15341149224 | 14677624708–14681143432 | -48836615 |
| 5 | 15856328743 | 15310696283 | 14651288675–14653530627 | -545632460 |
| 6 | 15422945819 | 15426971750 | 14203198794–14205592836 | 4025931 |
| 7 | 15820010196 | unavailable | 14214992977–14228541142 | unavailable |

Round seven Vox failed ownership validation. A code-cache helper
PID 19006 referenced gh2246/probe/candidate-1 and belonged to
coalition 88610 outside the measured 188762. Validation exited 1
and cleanup recorded kernel status 15. The other 20 captures passed
content checks with zero kernel exits. All 13 measured Vox ownership
and pixel checks passed. Brave validation exited 1 for rounds one
and five with 3 and 56645 differing pixels. Other validations exited
zero. Cross-engine references differed by 2425403 pixels.
One-minute loads ranged from 42.29 to 63.93 on 18 CPUs during
23:05:36–23:08:31 MSK. Pilot, diagnostic and cohort guards adopted
20, 2 and 80 processes via shared PID registries without errors.
Peak cohort RSS was 932298752 bytes. Pilot and diagnostic drivers
and guards exited zero. Cohort driver and guard exited 1.

## Independent validation

A separate --capture-reference with VOX_TRACE_GEOMETRY_DESCRIPTORS=1
logged the 2500th combined installation. JavaScriptCore initialized
with 5838 execution and binding stages. The bootstrap script failed
CORS. Scripting parity remains unverified. The separate six-second
live proxy check reached complete with 88 headlines and also logged
the 2500th installation. Both live browser launches and guards exited
zero.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh and its guard
exited 1 in both modes. All 11 actual PNGs matched byte for byte
across modes. Both failed inline-node (6106 differing pixels),
ordered-list (2345) and text-decorations (9976). A separate run of
svg-image-source-switch-same-size, svg-gradient-in-defs-removed-repaint
and svg-paint-server-hidden-inherited-style-update matched exactly
with script and guard exit zero.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | d2c5b2e5df6e0af0fd07f554bdcd830828c4ec67f05a9d0f7b9ef14d816a3035 |
| Replay HTML | d7fdfda0cc47f9b339ad7c0fecfa28ad5c1fd112c68d8cb766059d77788840f4 |
| Pilot Vox | 01bdaeaec90c16e28835d5cf98c7592c51725603927ac5615d4074d70b761011 |
| Build inputs | b67d15ab9a2dfc914a607ec62432637eb4f6beb7473dea45cea78992ff1864fa |
| Compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Focused compiler | 45c7e3f95a83198bf22cbf67d1f6a394c5938ac5027df3054b3e83d32197fbfb |
| Probe source | 336fb01bb2a485a1a41bf7df60f598022955bd8b87ae8e3f7be35ff9f7ae3abe |
| probe | a1d16d9b014bcb442ef816640e53f9f750349f18ef03fab76da8def253d71446 |
| direct/probe | 3a8c13d47592dc9d4e9b5213827284bae65162916e736a3ebf39ad2652be2966 |
| raw/manifest.json | b5b5dc54ca9b5172e3f8aab6b05c965a8d1ef0cfa7a52392a506a9e753fd85ab |
| frozen/manifest.json | 38e1c8dfbcc2251acf7496cb2f9e45747b75c5c24120bd3272a30aa8fe5f4944 |
| refs/inputs.json | 4a690a163776653da2e3b9172c1d4e81d764a0d4dea00e9616c49fc595be0349 |
| cohort/inputs.json | bc6a807f8dd7b41ee5ad32e971d8d6dbbb28531945c890a7b0413b46a8380f20 |
| cohort/pairs.json | c81f0dcda337c3fe8fade9dc4c53b0fc4cc26f4611b236f34cd46105d95708a0 |
| refs/vox-0/document.png | f993ac978ae75305dee4b378b84d17f27dafbcbbf3d731edf2551ac49c68e20c |
| refs/brave-0/document.png | 735cec7c06061069202fb55effb15dd32598d8b501c0f4e6b4a3279c29897a5a |
| refs/firefox-0/document.png | 475f13d7c6c50efd0bbe85c05487ae6040ab5c00cd406820cd2a831b2daf6298 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox | 4e9cb7dc02e0c95b86752ba199216b357094063f87fd9bf50045185aed334b9b |
| VoxAdblockWorker | 930a746b06a8530e88dfa95121f9eb1d68c51d3503b1d3e142e918aa2a1302a2 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib | 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650 |
