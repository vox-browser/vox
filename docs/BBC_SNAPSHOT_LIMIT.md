# BBC snapshot compression, 29 December 2026

## Why the encoder ran twice

The saved BBC reference spent 599125706 process instructions between
capture_converted and capture_document_encoded. The [pixel codec](BBC_PIXEL_CODES.md)
sampled 75.57% repeated pixels, passed the 75% check, then exceeded its
2582425-byte ceiling. Six zlib bands compressed the same image again.

Commit 3f4d797d6 keeps a completed stream up to one quarter of the uncompressed
size when that exceeds the original allowance of one fifth plus 64 KiB.
The caller's capacity always wins. Small images, fixed codes, the sample
threshold and fallback codecs are unchanged. The tradeoff on this image
was a 29.3% larger PNG (2260619 to 2922903 bytes). File writes and transfers
can cost more. This improves snapshot encoding only. It does not accelerate
layout or first paint.

## Focused checks

The 3 GiB memory guard ran clang++ -O3 -std=c++17 -fconstexpr-steps=10000000
with pinned libdeflate 1.24 and -lz on tools/native_snapshot_pixel_runs_test.cpp.
All 328 round trips and 44 pitched cases passed along with the new limit,
capacity, inflate and fallback checks. Compiler, test and guard exits were 0.

The first local probe lacked the nested include path (exit 1). The second
omitted RowSource.load() before direct encoding (exit 139 in the probe).
The corrected probe inflated and compared all 12584448 bytes (exit 0).
The comparison used the production compress_rows and native_snapshot_deflate_rows
entry points with 8192-byte rows, 8193-byte pitch and 1536 rows from the
unfiltered Vox reference. The original limit used VOX_RETAIN_PIXEL_RUN_LIMIT=1.
RUSAGE_INFO_V4 instructions include compression through return, excluding
joining chunks, inflation, PNG framing and writes. Order alternated in one
process, control first. All 14 streams inflated exactly. Both exits were 0.

| Round | Original, 2260409 bytes | New, 2922753 bytes |
|---|---:|---:|
| 1 | 588349371 | 55959128 |
| 2 | 586262732 | 56202451 |
| 3 | 580947381 | 56244378 |
| 4 | 578357448 | 55934492 |
| 5 | 583328244 | 56757893 |
| 6 | 580975533 | 56189071 |
| 7 | 580610901 | 56510415 |
| Median | 580975533 | 56202451 |

## Browser protocol

The existing proxy capture through http://127.0.0.1:53164 and prefetch
supplied 635 responses including the malformed Freight URL's 404.
tools/page_archive.py and tools/bbc_replay_clock.py retained original
author scripts at the original HTTPS origins, fixing Date to the HTTP
response time. [This can inflate timer work](BBC_TIMER_WAKEUPS.md).
The sealed SOCKS/TLS proxy did no forwarding. Content checks include 92
headlines. Separate per-engine PNGs were retained unchanged.

Fresh launch through encoded document PNG includes startup, native target
setup, readiness and two seconds settling at 1024 × 768 CSS pixels, 2×.
Vox ends offscreen before file write. Brave includes CDP delivery on the
test display. Private profiles and caches retain OS caches. Exclusive
coalitions include exited helpers and allowed owned services. Individual
exited identities can be incomplete. GPU execution, outside services,
replay, subsequent audits and teardown are excluded.

The previous build stopped before publishing ff1af3172. Production builds
were busy and shared inputs changed. The completed parallel -prod Vox
0.1.9 bundle predates the attribute filter. Both Vox configurations loaded
the same separately compiled native/snapshot_deflate_darwin.cpp via
DYLD_INSERT_LIBRARIES and the existing RTLD_DEFAULT lookup. The build used
the production clang++ -std=c++20 -O3 dynamic library flags. Only controls
set VOX_RETAIN_PIXEL_RUN_LIMIT=1. The wrapper around run_trial checked
the library hash before and after each trial. The benchmark pinned the
browser, runtime libraries, fixture and references. No shared files were
replaced. Results apply to this combination.

tools/bbc_browser_instructions.py --capture-reference --repeat 1 rejected
Vox before launch because NO_PROXY and no_proxy were set. Brave passed
(14995799843–15007128847 instructions, driver and guard 1). With those
variables removed --reference-engine vox passed (17941408179, both 0).
The separate diagnostic (17729075733, both 0) logged VOX_PIXEL_RUN_CODEC
output 2922753 and 863 JavaScriptCore compilation entries. The native
context initialized. Bootstrap CORS failure and NGAS timeout persisted.
These launches are excluded from the comparison.

## Matched replay

The adoption-aware guard ran --repeat 7 --control-vox-app Build/v/Vox.app
--expected-vox and --expected-brave with the original references. Order
was control, Vox, Brave in odd rounds and reversed in even rounds.

| Round | Control | Vox | Brave lower | Brave upper | Brave differing pixels | PNG control | PNG new |
|---|---:|---:|---:|---:|---:|---:|---:|
| 1 | 17040124261 | 16294121616 | 15033022939 | 15051622262 | 294415 | 592253873 | 61537667 |
| 2 | 16297303236 | 15958327577 | 13704808143 | 13716758663 | 14622 | 588230849 | 60714819 |
| 3 | 16642003048 | 15762321255 | 14491495601 | 14500358698 | 0 | 589252458 | 61100070 |
| 4 | 16890677092 | 16035161299 | 14406814234 | 14408466190 | 294415 | 590469791 | 60505615 |
| 5 | 16506468656 | 15963120161 | 14389987181 | 14405038292 | 0 | 591039420 | 60570719 |
| 6 | 16588618528 | 15987060225 | 14206064449 | 14219400548 | 0 | 589203645 | 60742276 |
| 7 | 16535422770 | 16928089229 | 15490117008 | 15490615663 | 0 | 587726938 | 61674024 |

All 21 browser processes exited 0 and passed content checks. All Vox
ownership and pixel checks passed. Brave validation exited 1 in rounds
1, 2 and 4 for pixel differences. All other validation exits were 0.
Driver and guard exited 1. Adoption included every root (80 adopted PIDs,
no errors, peak sampled RSS 913391616 bytes). The references differ by
2445784 pixels across engines. The 18-CPU host's one-minute load ranged
from 211.24 to 264.15 during the seven rounds (02:45:16–02:54:13 MSK).

Vox median launch instructions fell 3.63% from 16588618528 to
15987060225. Six pairs improved. Round seven increased by 392666459.
The median paired reduction was 601558303. The last two columns are
Vox process deltas from capture_converted through capture_document_encoded.
Their medians fell 89.69% from 589252458 to 60742276. Other work varied
substantially. Only the encoding savings have a demonstrated cause.

The observed Vox median exceeded Brave's lower median 14406814234 by
10.97%. Maximum Vox over minimum Brave lower was 1.2352. The 10% gate
failed (169280892290 > 123343273287). The failed Brave checks also
preclude acceptance. These are diagnostic instruction counts, with no
elapsed rendering time claim.

## Attribute filter follow-up

ff1af3172 remains unverified in a browser. The saved compilation and run
receipts for dom/named_node_map_enumeration_test.v show zero exits with
the staged V compiler, -memory-limit 10G -enable-globals -cc clang
-d vox_sparse_ttf -d vox_ui2 -skip-running and production paths, both
default GC and -prealloc -gc none. Each binary ran in a 3 GiB guard
with and without VOX_SCAN_ALL_ATTRIBUTE_NAMES=1. On 2770 attribute lists
from the fixture, four process instruction samples per path showed the
following tradeoff. The temporary diagnostic source was already removed
at resumption. These counts cannot establish page savings.

| Queries | Original scan | Filter |
|---|---|---|
| 27700 mixed, 4324 hits | 10432161, 10007732, 9965498, 9954912 | 8655689, 8632529, 9268510, 8441875 |
| 2770 class, 2201 hits | 1625150, 1622520, 1622520, 1622520 | 1774939, 1891122, 1782145, 1774939 |
| 2770 inert, zero hits | 1457098, 1457098, 1457098, 1457098 | 616720, 616729, 616729, 616729 |

## Live and screenshot checks

A fresh six-second capture of https://www.bbc.com/ through
VOX_PROXY=http://127.0.0.1:50080 reached BBC Home complete with 115
headlines at the same viewport. JavaScriptCore initialized and logged
121 compilation entries. Browser and guard exited 0. The bootstrap
CORS error, NGAS timeout and an SSL connection timeout on a script
limit the live result. The pixel codec produced 211844 bytes, already
within the old budget. No live improvement was demonstrated.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh used a temporary
SCREENSHOT_BROWSER launcher to load the test library for candidate checks.
All 11 actual PNGs were byte-identical to the saved originals.
Both suites and guards returned 1. Existing upstream failures were
inline-node (6106 differing pixels), ordered-list (2345) and
text-decorations (9976). Canvas-text's 2033 differences were within
the existing allowance. The managed build from ff1af3172 was marked
superseded when inputs changed. The replacement build remains pending.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Vox | 6f600e321121821ce361320d2f3986fef44285fd6047a71410bc3a71bbd514e6 |
| VoxAdblockWorker | 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | a109c1b4e737db66e48ca1c247177a1f7bab7e973a387bd82b33cc93133bb6ac |
| libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib | 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650 |
| Test library | 92a14f3dbbe620142f282351c988caf198a37fe5b372caa0a8dd45914e9de009 |
| Brave 159.1.101.67 | d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb |
| Brave framework | ebc3bdf41591312cf041591c46d6bf497395e6f6ba2fcb2b73da1959b2214220 |
| Original HTML | 1eb90755704e2b576f05a91826424f667a1ad3849457fb5b7ab267904f450d74 |
| Replay HTML | eea54b2b9034735a275fafaba9097123679f556abc526fa6373c8d4e13c0a598 |
| Manifest | 937c4374582dfe7904c905521c3ee9b6746ea100342fa6ef0cdd7bfccb1f4546 |
| Vox reference | ee1999df3ec4d69d54669766b20491e47a517af51613696c3e0fa6a64d003453 |
| Brave reference | e40845305758d8de2f9ad15484f838c2ec67131e0b1ab06fc8549df4d76ac390 |
| Inflated rows | f81cab0f36c932eeb98dbf9d9308e0cecc4655753597a1739db5b39fef314de7 |
| Diagnostic PNG | cc6ef8d73cde9196ca3862554fac15b6212cd9c82f91548d0a7752173569df8e |
| Pixel diff | d9341be4e660cd1ebfa3c9810f228552187e74a5921b8b1eeccde2985e63b448 |
| BBC driver | eff8516c9da743095967ceb63ad2f5b3ec9efc4f151f2d41a6eea6cf0d0e784d |
