# BBC paint coordinate lookups, 29 December 2026

I withdrew the direct coordinate shortcut after all three archived
BBC projection comparisons regressed. The published baseline used
6.55% more median launch instructions than Brave's lower median.
Two Brave reference mismatches invalidate acceptance.

## Implementation and focused checks

119a9fba4 returns the position directly for a completed projection entry.
The supplied node, cached owner and live layout slot must agree. Misses
still run the recursive calculation, including its cycle, depth and
fixed-point saturation checks. A regression replaces the record in the
same slot and changes the old record's offset before reading both.

The staged V compiler (SHA-256
`6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5`)
ran with `-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf
-d vox_ui2`, production module paths and `-skip-running`. Separate
3 GiB guarded runs used VOX_TRACE_DIRECT_COORDINATES=1 for diagnostics
and VOX_RETAIN_COORDINATE_LOOKUPS=1 for controls. The layout tests
paint_coordinate_session_test.v and paint_offsets_test.v ran with
default GC and with `-prealloc -gc none`. All compilers, tests and
guards exited 0.

A temporary preallocated test warmed the leaf of the 32-node chain in
one projection. Each processmetrics interval covered 10,000 reads
and position assertions. The untraced candidate ran first, then the
control in a fresh process. Compiler, tests and guards exited 0.
Median instructions fell 7.82%. This isolates hits and excludes cache
population and misses.

| Sample | Control | Direct |
|---|---:|---:|
| 1 | 3676777 | 3386773 |
| 2 | 3676844 | 3408714 |
| 3 | 3687069 | 3389359 |
| 4 | 3676666 | 3410669 |
| 5 | 3676591 | 3386749 |
| 6 | 3676666 | 3411079 |
| 7 | 3681309 | 3386799 |

## Workload

The baseline live launch used https://www.bbc.com/ through
socks5h://127.0.0.1:1342 with JavaScript enabled, private profiles
and caches, 1024 × 768 at 2× and six seconds of settlement. BBC Home completed with
93 headlines, an initialized JavaScriptCore context and 811 optimization
entries. The bootstrap CORS failure and NGAS timeout remained. Browser
and guard exited 0.

The first proxy fetch stopped on curl exit 18 (job and guard 1).
Five workers resumed from completed downloads, including URLs from
the live cache. tools/page_archive.py sealed 645 responses including
the malformed Freight URL's 404. tools/bbc_replay_clock.py fixed Date
at 1798556025000 ms. The resumed job and guard exited 0.
[Fixed Date can increase timer work](BBC_TIMER_WAKEUPS.md).

The adoption-aware run_memory_bounded guard ran
tools/bbc_browser_instructions.py with the 93-headline archive.
Original author scripts ran via local original-origin SOCKS/TLS
replay without forwarding. Each launch used an empty private profile
and cache, the same viewport and scale, and two seconds of settlement.
OS filesystem and shader caches stayed warm where available.

Exclusive coalition instructions cover fresh launch through encoded
document PNG, including startup, native window and target setup,
readiness polling, exited helpers and owned services. Vox stops before
file write and Brave includes CDP delivery. Later audits, teardown,
GPU execution, replay and outside services are excluded. This measures
whole workflow instructions. Elapsed rendering time remains unmeasured.

The baseline and Brave 159.1.101.67 passed --capture-reference --repeat 1
(15654619047 and 14418978114–14425368744 instructions, all exits 0).
The comparison kept those PNGs via --expected-vox and --expected-brave.

## Archived HTML projection

A temporary preallocated layout test parsed the original HTML without
scripts, ran run_document_layout at 1024 × 768, then measured seven
calls to renderer_box_from_document_layout_result. Each included a
fresh coordinate session. Parsing and initial layout were outside the
interval. The trace process reported 613 direct hits per projection.
Each measured row used a fresh untraced process with the same binary
(SHA-256 0297184781348d1bcad5ac2a72c6b82eec04dfa6ba0c18a6be33e29ed5a3e1b9).
Compiler, trial and guard exits were 0. After the initial regression
I added two more pairs, reversing the order then restoring it.

| Process | Seven instruction counts | Median |
|---|---|---:|
| Direct 1 | 106396424 105823969 104856234 109086408 110172387 109305459 105692026 | 106396424 |
| Control 1 | 102613184 102811393 103557328 103357865 103027429 103067865 104039393 | 103067865 |
| Control 2 | 102852196 102850284 102925926 103961417 103611943 103601960 102519929 | 102925926 |
| Direct 2 | 104276848 103124349 104214592 104821672 103747993 104854819 103268418 | 104214592 |
| Direct 3 | 105346858 104210620 105650749 104000690 104794004 104649280 105150099 | 104794004 |
| Control 3 | 104281713 103914835 103395560 102927461 102399051 102741384 102620722 | 102927461 |

The candidate medians rose 3.23%, 1.25% and 1.81%. Misses now perform
extra checks before the original lookup. These results include other
projection work and cannot isolate the cost of those checks.

The first managed build lost access to sokol_v_post_owner.c during
parallel compilation. The single-unit fallback could not pin the
compression library and exited 1. The worker kept the previous bundle.
The replacement parallel build at 1a33da53e and its headless smoke
test both exited 0. The worker rejected it after its input digest
changed from 7a1d972e to 021ca3fc. No candidate browser launched.
The projection regressions outweighed the isolated hit result, so
e8cda5e37 withdrew the shortcut. The slot replacement test remains.
The restored paint_coordinate_session_test.v ran under both memory
configurations with all exits 0.

## Production baseline

The existing 33-unit parallel C production bundle predates 119a9fba4.
It was built with `-prod -parallel-cc` and verified at a866c0e0c with
local changes (build input SHA-256
fee67496c4202d29cd6a2af0783023a66eb90f07eb9990f277cad25e1a00a8dc).
Its guarded compare_screenshots.sh run exited 1. Seven cases passed.
Upstream differences in pixels were inline-node 6106, ordered-list
2345, text-decorations 9976 and canvas-text 2033.

The uninstrumented --repeat 7 run alternated Vox first in odd rounds
and Brave first in even rounds. Each engine used its original reference.
The preliminary discovery and validation Vox launches recorded
15753172879 and 15514280340 instructions and passed with exits 0.
JavaScriptCore initialized and the bootstrap CORS error remained.
The 18-CPU host had one-minute load averages of 87.22–186.57 over
the launches from 20:21:51 to 20:30:05 MSK. Other builds and focused
test compilation were active. All browser roots were adopted without
registry errors. The guard sampled peak RSS of 835895296 bytes.
File identities stayed fixed.

| Round | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|
| 1 | 15483211001 | 16422199221 | 16427974056 |
| 2 | 15426615432 | 13942675949 | 13950376313 |
| 3 | 15503985751 | 14335430413 | 14447915142 |
| 4 | 15859852917 | 14532032982 | 14586447105 |
| 5 | 15467037785 | 15103541673 | 15118128088 |
| 6 | 15461088454 | 14574738368 | 14587411598 |
| 7 | 15616746455 | 14458583985 | 14471335723 |

All 14 browsers exited 0 and passed content checks. Brave rounds 2
and 3 each differed from their own reference by 14622 pixels (trial
exit 1). Other trials passed with exit 0. Driver and guard exited 1.
The two engine references differed by 2426622 pixels.

Vox used fewer instructions only in round 1. Including all attempts,
medians were 15483211001 for Vox and 14532032982 for Brave lower.
Highest Vox upper / lowest Brave lower was 15859852917 / 13942675949
= 1.1375. Neither parity nor the 0.90 threshold passed. This baseline
cannot establish any browser gain for the withdrawn change.

## SHA-256 identities

```
live Vox e7688cd23d2884e9543ec0b2c9fec4ab9056f558bb98f7c29e3a864b93bf604c
before Vox c4b7138ce811e9218cc7dcff1a9db34e54bfe121988f3dcdad360be81ee4ca02
refs Vox c4b7138ce811e9218cc7dcff1a9db34e54bfe121988f3dcdad360be81ee4ca02
rounds Vox c4b7138ce811e9218cc7dcff1a9db34e54bfe121988f3dcdad360be81ee4ca02
rounds VoxAdblockWorker 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5
rounds libVoxAVIF.dylib 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9
rounds libVoxLaunch.dylib e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9
rounds libVoxSnapshotDeflate.dylib d85c2787836c97ba7ed21d9aa474162372bbe5cf5e3cd0ec913933f539e007b8
rounds libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650
Brave Browser Framework ebc3bdf41591312cf041591c46d6bf497395e6f6ba2fcb2b73da1959b2214220
Brave Browser d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb
reference PNG brave d6992bec6c5c4c4deeeee87c344f32d3be3fab44a835306dd3ee4c160402c598
reference PNG vox a7efa17fbb25ee87d75b2d70e19f2ca3d14145b23d65f5f40803f38ab094e06d
original HTML a404535a94583c24ac7b916169728a045f145e139f0db3f2d4e327f8fe19c798
frozen HTML d15d7ea517f37fa30543f750e5be2486e8934682206bf223303b53b6d2bead71
manifest c3dfec1915cb22ede29a797a6306171797a5fc8666465a477a341ce9be3c4b4f
```
