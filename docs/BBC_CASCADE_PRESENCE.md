# BBC CSS cascade presence flags, 29 December 2026

Vox used 10.17% more median launch instructions than Brave's lower
median on the replacement build. Two validation failures preclude
acceptance. The isolated cascade improvement did not translate into a
demonstrable page-level gain.

## Implementation and checks

928ebbffc restores CSS property presence flags in the same loop that
restores active property heads. A fresh cascade drops reverted properties
from its active list even when it retains an empty key. General snapshots
still scan the independently mutable bitmap. VOX_SCAN_CASCADE_PRESENCE=1
selects the old scan for the control.

The staged production compiler used -memory-limit 10G -cc clang -w
-enable-globals -d vox_sparse_ttf -d vox_ui2, production module paths and
-skip-running on css/cascade_reuse_test.v. Both default GC and -prealloc
-gc none passed separately with tracing, the old scan, and
VOX_SCALAR_CASCADE_SCRATCH=1. All compiler, test and guard exits were 0.
The test compares every flag against the scan after reverting one of
129 properties, including across scratch reuse.

A temporary preallocated test alternated scan and active-head snapshots
of eight properties. Each sample measured 200 snapshots and scratch
replays with processmetrics and checked the entire restored bitmap.
Compilation, runtime and guard exits were 0. Median instructions fell
60.08% from 4020601 to 1604968. This isolates a small operation.

| Round | Scan | Active heads |
|---|---:|---:|
| 1 | 4000733 | 1654410 |
| 2 | 4007574 | 1600201 |
| 3 | 4035945 | 1600229 |
| 4 | 4069026 | 1600226 |
| 5 | 4021953 | 1615634 |
| 6 | 4019249 | 1609707 |

## Comparison protocol

The proxy at socks5h://127.0.0.1:1342 supplied the document and an
eight-worker resource fetch including URLs from the live cache.
tools/page_archive.py sealed 659 responses including the malformed
Freight URL's 404. tools/bbc_replay_clock.py fixed Date at 1798546949000 ms
[which can amplify timer work](BBC_TIMER_WAKEUPS.md). The replay kept the
original author scripts and served original origins over SOCKS/TLS without
forwarding. Each launch used a private empty profile and cache, 1024 × 768
CSS pixels at 2× and two seconds settling. OS file and shader caches remained.

tools/bbc_browser_instructions.py --capture-reference --repeat 1 passed
for Vox (18287960580) and Brave 159.1.101.67 (14654933775–14662305419).
Both browsers, driver and guard exited 0. The 95-headline page and both
PNGs stayed fixed for --repeat 7 --control-vox-app Build/v/Vox.app
--expected-vox and --expected-brave. The run_trial wrapper set the scan
override only on controls. Odd rounds ran control, Vox and Brave. Even
rounds reversed this order. Measurements used one managed parallel -prod
Vox executable with tracing off.

The exclusive resource coalition interval includes startup, native window
and target setup, exited helpers and owned services through encoded
document PNG availability. Vox stops before the file write. Brave includes
CDP delivery. Later audits, teardown and external GPU work are excluded.
These are launch and capture instructions, not elapsed rendering times.

## Live checks

Fresh direct launches used --enable-javascript with VOX_PROXY set to
the SOCKS proxy above, private profiles and caches, the same viewport
and six seconds settling. The earlier baseline traced 5794 cascade keys
and 813 JavaScriptCore optimization entries. The first managed candidate
was superseded after build inputs changed. The published candidate at
66c9ef233 had matching before/after build inputs
0a08e5926c87364cdd8ee62f90034557bb990d6b8fb850deb13f13e433d49916
including concurrent work in the shared checkout. With
VOX_TRACE_CASCADE_PRESENCE=1 and JSC_reportCompileTimes=true it avoided
739 scans and logged 853 optimization entries. Both reached BBC Home
complete (95 and 96 headlines respectively) and reported bootstrap CORS
failure and NGAS timeout. Browser and guard exits were 0. Live page
content changed, so these diagnostics supply no timing comparison.

Both SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh runs and
guards exited 1. All 11 actual PNGs were byte-identical. The upstream
failures remained inline-node (6106 pixels), ordered-list (2345) and
text-decorations (9976).

The separate --capture-reference --reference-engine vox replay diagnostic
logged 320 avoided scans and 122 JavaScriptCore optimization entries
before a private helper was reported outside the coalition. Trial,
driver and guard exited 1 with no verified kernel exit, count or PNG.
This diagnostic never supplied a reference. The uninstrumented rounds
retained the earlier reference files and all ownership checks.

## Interrupted run

The first uninstrumented cohort used Vox
bdc18a8721ea9c83920d9c5c599c9eafabfef3d0dafa11846d65daf1876ada24.
Discovery and validation passed (Vox 16595431013 and 16978886583,
control 15914968630 and 15983763450). The benchmark rejected a changed
executable during round three. Driver and guard exited 1, outer hash
check exited 4. No performance credit. All roots were adopted. Peak
sampled RSS was 854441984 bytes, load 111.26–144.02 at 15:35–15:37 MSK.
Brave one exited abnormally (kernel status 512), and Brave three differed
by 71389 pixels (kernel status 0). Both trial exits were 1. Remaining
launches passed content and pixels and exited 0.

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 16795491286 | 15688108062 | None | None |
| 2 | 15923469565 | 15684821651 | 14620144675 | 14620342052 |
| 3 | 15809779707 | 15827544988 | 14377223045 | 14379297760 |

## Replacement build

The shared worker published 58f825b61 with the same verified build input
digest but a different executable hash. A separate seven-round cohort
used that binary and the original archive, references and checks.

Discovery and validation passed (Vox 15737924397 and 15803318577,
control 16111139966 and 16115351424, exits 0). All recorded roots were
adopted with no registry errors. Peak sampled RSS was 887848960 bytes.
One-minute load ranged from 110.48 to 170.52 on 18 CPUs, 15:40–15:47
MSK. The control in round six encoded an identical PNG at 16054820277
but hit the watchdog without a verified exit or final root record.
Brave seven exited normally but differed by 304916 pixels. Both trial
exits were 1. Driver and guard exited 1. All other 19 launches exited 0
with exact content and per-engine pixels. Cross-engine references
differed by 2422023 pixels. File hashes remained stable.

The six completed Vox pairs split evenly. The candidate used fewer
instructions in rounds 1, 3 and 5 and more in 2, 4 and 7. Medians
were 15915557440 candidate and 15838879170.5 control (+0.48%).
The seven candidate and Brave counts including the pixel failure gave
15989565220 and 14513780193 respectively. Highest Vox / lowest Brave
was 16662744377 / 14056213809 = 1.1854, missing both parity and 0.90.
Heavy contention and variation preclude attributing the difference
to this code. Only the isolated test establishes savings.

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15873419582 | 15841549660 | 14056213809 | 14059481348 |
| 2 | 15819881671 | 15989565220 | 14647859943 | 14648200523 |
| 3 | 15818619964 | 15598105750 | 14593766311 | 14593849598 |
| 4 | 15857876670 | 16036750472 | 14239984815 | 14249766459 |
| 5 | 15893347998 | 15761676084 | 14211772757 | 14216964053 |
| 6 | None | 16662744377 | 14837685912 | 14851580530 |
| 7 | 15802409967 | 16019375837 | 14513780193 | 14515733535 |

## SHA-256 identities

```
live Vox 2840fc130582ce3d425a10f2b08367dbbe79f298c1b5c32c864b856e3f51cba9
refs Vox f330dc6735bb26e4f5c7ca393875397371927ca49bafbf48a271e99e60befffa
latest Vox 330db698b344b2fc996c29c4fe8925806748590096b01268dd81f50fe52483c2
latest VoxAdblockWorker 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5
latest libVoxAVIF.dylib 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9
latest libVoxLaunch.dylib e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9
latest libVoxSnapshotDeflate.dylib d85c2787836c97ba7ed21d9aa474162372bbe5cf5e3cd0ec913933f539e007b8
latest libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650
Brave Browser Framework ebc3bdf41591312cf041591c46d6bf497395e6f6ba2fcb2b73da1959b2214220
Brave Browser d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb
vox PNG e13921ff06d4d2de2ee55df5239f2904d60d6d65957831edceb82a1decdfe4fa
brave PNG 2d2b98ed22ad1892937349efaa25d3393c72ca7b0fc8c8907c5919eb35aec16a
Original HTML 57494214025a80c0223be9c84944f9a69c0e06138d029668c5bfda62a64b2ab0
Frozen HTML 2d3651938b6c5660317a5bd40b9cce23d93b7ae1eaa757421f8e42d8548da151
Manifest f5d863e59323e2c277e437e28674926082867b42588aa68e424834911979ab08
```
