# BBC paint style checks, 15 December 2026

A six-second live https://www.bbc.com/ capture through HTTP proxy
127.0.0.1:52610 recorded 23 geometry passes. A second live trace
with thread substages recorded 17 paint projections totaling 1.024
billion calling-thread instructions. Both reached complete readiness
with 83 headlines. The two live executables differed and instrumentation
adds overhead, so these diagnostics do not measure an improvement.

Commit 10c2e5c00 reads the resolved layout filters when deciding whether
a box needs a full color context. This is the same data used to resolve
its filter operations. It also skips scrollbar and resize geometry for
non-viewport boxes whose two axes are visible or clip. A hidden axis can
still host a resize handle. The viewport can scroll with visible overflow.
The same-binary control sets `VOX_REPEAT_PAINT_STYLE_CHECKS=1`.

## Focused checks

The staged production compiler built layout/paint_color_context_demand_test.v
and layout/viewport_used_paint_values_test.v with `-memory-limit 10G -cc
clang -w -enable-globals -d vox_sparse_ttf -skip-running` and production
module paths in default GC and `-prealloc -gc none`. Both suites ran
with each switch value in both modes. Checks cover gradients, combined
filters, unfiltered boxes, viewport propagation, resizing and clipping.
All compilers, binaries and guards exited zero. Focused execution used
3 GiB guards and compilation and browser runs used 12 GiB guards.

A temporary preallocated test laid out 500 empty 200×80 divs at
1024×768. Every twentieth used blur, hidden overflow and resize both.
Calling-thread counts covered 20 iterations of shallow paint projection
for all 500 boxes and counting overlays and filters. Every run found
500 of each. Fresh processes in order used control 388661414, updated
375103731 and 374041267, control 388851592. Median instructions fell
3.65% in this isolated loop. All exits were zero. Test source SHA-256
was 4c1403b0544742be763cf5793abdda9e18e7a280320f09691cf49df22956ec5c.

## Browser protocol

The initial private resource cache and eight-worker proxy prefetch
supplied tools/page_archive.py. The capture sealed 536 responses,
including the malformed Freight URL's 404. tools/bbc_replay_clock.py
fixed JavaScript Date for replay, which [amplifies timers](BBC_TIMER_WAKEUPS.md).
Archive and guard exits were zero. Original author scripts ran on
original-origin SOCKS/TLS replay without forwarding. Every launch used
a fresh process, private profile and cache, 1024×768 document at 2×
and two seconds of settlement. OS file and shader caches were retained.

Exclusive coalition counts include startup, window or target setup,
owned services and exited helpers through document PNG encoding.
Individual exited identities are unavailable. Vox ends before file
write. Brave brackets CDP delivery and Firefox brackets WebDriver
delivery. Audits, teardown, replay, GPU execution and outside services
are excluded.

Guarded tools/bbc_three_browser_instructions.py --pilot-only recorded
Vox 16297165732, Brave 14406806816–14407405561 and Firefox
48185791887–48195705410. Browser, driver and guard exits were zero.
Firefox had no separate kernel status. All three reported 83 headlines
and body text SHA-256
fe4047280d234e136b75b83db36057b6c603297a59bcc059ed352eb4106a4af0.
Vox decoded three visible images versus two in each peer. Vox reported
a CORS error for dotcom-bootstrap.js. These pilots defined the separate
per-browser pixel references.

## Matched launch through capture

Guarded tools/bbc_browser_instructions.py used the fixed archive,
`--repeat 7 --timeout 90 --control-vox-app Build/v/Vox.app`, the
pilot Vox and Brave PNGs and a shared guard PID registry. A run_trial
wrapper enabled the switch for control launches only. Odd rounds ran
control, Vox, Brave and even rounds reversed that order. The same
production executable served both Vox arms under a publication lease.
The 33-unit C build used `-prod -parallel-cc` on the active shared
checkout, starting at 8fe5c3785 with the change present and verifying
the same inputs at 10c2e5c00. The pilot was a different build.

Only separate discovery and validation launches enabled layout, paint
style, timer and receiver diagnostics. Both arms executed JavaScriptCore
callbacks and passed content and pixel checks. The updated launches
reported at least 17000 and 19000 cached filter checks and 16000 and
18000 overlay skips respectively. The diagnostic logs every thousandth
hit. Neither control logged either shortcut.

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 16691567044 | 16680216851 | 14065749776 | 14095229641 |
| 2 | 16592740590 | 16600427740 | 14126966694 | 14159049927 |
| 3 | 16693462390 | 16757801932 | 14046609112 | 14051716988 |
| 4 | 16719177496 | unavailable | 14020611619 | 14038268140 |
| 5 | 16735874961 | 16392736951 | 14080309583 | 14104229170 |
| 6 | 16500109643 | 16584973941 | 14164995461 | 14189395299 |
| 7 | 16833469794 | 16434976350 | 14043167935 | 14070399518 |
| Six complete rounds, median | 16692514717.0 | 16592700840.5 | 14073029679.5 | 14099729405.5 |

The comparison ran 05:08:58–05:10:56 MSK on 18 CPUs with one-minute
load 13.63–19.19. Round four failed the private-process ownership check.
PID 11075 (parent 10130) had a concurrent headless chat screenshot
command line. It exited before the diagnostic could verify identity
or coalition membership. The driver rejected the launch in coalition
149688 and terminated it during cleanup (status 15). Trial, driver and
guard returned 1. No retry or ownership exemption was applied. All
other trials passed their content and per-engine pixel audits and
returned zero with zero kernel status. Vox and Brave references
differed by 2,413,777 pixels. Pilot and comparison guards adopted
20 and 77 processes with no adoption errors and sampled peak RSS
2465972224 and 865959936 bytes respectively.

The cohort is invalid for acceptance. In six complete rounds the Vox
median was 0.60% below control, within the observed variation. Three
favored each arm. Vox was 17.90% above Brave's median lower bound.
Highest available Vox over lowest Brave lower bound was 1.1952
including all attempts with counts, or 1.1933 in complete rounds.
Neither statistic meets the 0.90 goal. No whole-page speedup is
established. A separate six-second live proxy check reached 83
headlines and complete readiness with JavaScriptCore callbacks,
17 layout updates, at least 36000 cached filter checks and 34000
overlay skips. Browser and guard returned zero.

## Input identities

| Input | SHA-256 |
|---|---|
| Initial live Vox | 8dfe14a0f7897a34e812831efb70cbd6766a825ba0d94bab8d8db2b7603445a3 |
| Original HTML | 7b50c0cb209e0426b26bcc2b6d4b8f0d3335a23feb59bd2dcf9bb76de37c830a |
| Thread trace and pilot Vox | 0f4cbb3a28da244b09f02693d2be6af002c992c401f3bb32050f01876204e969 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 2a738f2d2262961e24e28d95661a68b553d7d5a60a59d4646ac814419f63a108 |
| Build inputs | b5569eefdcf249b32d0cb597d83a0a0ba8d286a270786c5b73a1da036250ac92 |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| fixed/manifest.json | 461eb843d84b5f346dc06a3f5ba752e2fbcc5815e478a38b025e881ac00c82d8 |
| refs/inputs.json | 282677b99e35c2551f189078a526afe6af38c732f96eb549ab698804c823fa68 |
| paired/inputs.json | c453bd929b71ddf5841aba3441aff931fd64f90a946081edef39dba6d14190db |
| paired/runtime-libraries.json | 08704a3222a9d491cc16bb9fa8c2606aaf65353069eaaacbd592f98d42329ff8 |
| refs/vox-0/document.png | 9c2a0b19bb19672b9bbe35f39735ed60d31369f14cf2131dd0ddf7f23d59ea9d |
| refs/brave-0/document.png | 1331cbc57e8c988da2162a844db1e8eaedf7693c533a2192f77f2d8bbe8f024f |
| refs/firefox-0/document.png | 43c6a4f817dca33eed3c87e441f83b9d014f8fdaf3a85eff3aa4aa8ceec0f8a2 |
| after/document.png | 66252e0fb682ffbf16e62ad358dfdfdaae915b48055a07a4aafc4a9f19f4d24c |

## Screenshot checks

Guarded `SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh`
passed seven exact cases and canvas-text within tolerance (2033 pixels).
Three upstream differences persisted for inline-node (6106), ordered-list
(2345) and text-decorations (9976). A control run of these four non-exact
cases produced byte-identical PNGs to the updated path. Both suites and
guards returned 1. No tolerance or reference changed.
