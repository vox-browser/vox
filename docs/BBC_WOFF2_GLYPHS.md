# BBC WOFF2 glyph reconstruction, 16 December 2026

Commit 246f2d1ae reuses scratch storage across glyphs in a font. The
output writer copies each glyph before reuse. Each slice retains the
current glyph's size limit. The checksum loop loads full big-endian
words up to the four-byte boundary and pads the tail as before.

## Focused measurements

The initial six-second proxied launch showed woff2_reconstruct_glyf
and woff2_compute_ulong_sum in worker stacks. Two temporary -prod builds
of a V driver ran convert_woff2_to_sfnt on 20 distinct archived BBC
fonts and 92 tracked files before and after the change. All 110 accepted
sfnt lengths and SHA-256 digests matched. Both rejected the same two
invalid files.

Each row below is a fresh process with three consecutive passes on each
corpus (separate processes per corpus). Counts cover the first conversion
pass with input bytes in memory and exclude output hashing. Parentheses
show the next two passes. Control set VOX_RETAIN_WOFF2_GLYPH_ALLOCATIONS=1
on the updated executable for original allocations and checksum reads.
The six fonts are the exact files in the Vox reference resource cache.

| Policy | Six loaded fonts | All 20 BBC fonts |
|---|---:|---:|
| Control | 92313818 (86278492, 78540908) | 274646905 (260805218, 259859010) |
| Default | 82139803 (70806500, 74508313) | 243855888 (224079933, 230640472) |
| Default | 81638650 (71190043, 74643605) | 243891102 (223883904, 228916287) |
| Control | 92130532 (80826749, 84123461) | 273583553 (260684181, 259905577) |
| Control | 92314800 (80762924, 83954271) | 274051625 (261684499, 260392210) |
| Default | 81609402 (71020544, 74505910) | 243867950 (223433730, 229504292) |
| Default | 82088828 (71143965, 74604898) | 243187572 (223075996, 229205521) |
| Control | 92622697 (81400543, 84929742) | 274234245 (260828249, 259846987) |

Six loaded fonts used 92314309 control and 81863739 default median first-pass instructions (-11.32%).
All 20 fonts used 274142935 control and 243861919 default median first-pass instructions (-11.05%).

The staged V compiler used -memory-limit 10G -cc clang -enable-globals
-skip-running. gfxfont/woff_test.v passed default GC, -gc none and
-prealloc -gc none with both flag values. Compiler, driver, tests and
guards exited zero. Runtime tests used 3 GiB and builds and browsers
used 12 GiB through run_memory_bounded.

## Browser validation is pending

The live launch used VOX_PROXY=http://127.0.0.1:52610 with a private
profile and cache. An eight-worker curl prefetch through that proxy
plus 13 additional live cache resources supplied tools/page_archive.py
with 580 responses including the malformed Freight URL's 404.
tools/bbc_replay_clock.py fixed Date at the HTTP date. The live launch,
archive creation and guards exited zero.

On the previous production bundle, tools/bbc_browser_instructions.py
--capture-reference --repeat 1 recorded 14721520169 Vox and
14415631453–14443313934 Brave instructions. This diagnostic used
original-origin SOCKS/TLS replay without forwarding, author JavaScript,
fresh profiles and caches, retained OS caches, 1024×768 at 2× and two
seconds of settlement. JavaScriptCore initialized and logged compiled
functions. VOX_TRACE_WOFF2_BROTLI=1 logged the six decodes. Both
content checks passed for 88 headlines. Both browser exits, driver and
guard exits were zero with seven adopted processes.

Exclusive coalition counts cover startup through encoded PNG including
window setup, readiness, exited helpers and owned services. Vox ran
offscreen ending before file write. Brave used the secondary display and
includes CDP delivery. GPU execution, outside services, observer,
replay, later audits and teardown are excluded. This single instrumented
reference cannot establish a browser advantage.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh on the previous
bundle finished 11 cases, command and guard exit 1. Prior upstream
differences remained in inline-node (6106 pixels), ordered-list (2345),
text-decorations (9976) and canvas-text (2033).

The managed -prod -parallel-cc build 20261216-005705-ac75092f passed
compilation and smoke but was superseded after its inputs changed.
The replacement was still building when the publication check exited
2. One-minute load reached 99.85 on 18 CPUs. No candidate browser trial
started. The post-change screenshot suite, live proxy check and seven
alternating control, default and Brave rounds remain unverified.
Use the same binary for both Vox arms with the control flag above,
unchanged per-engine references and launch-through-PNG scope. The
10% gate requires 10 × maximum Vox ≤ 9 × minimum Brave lower bound.
The [prior comparison](BBC_CACHE_FONT_KEYS.md) predates this decoder.

## SHA-256

| Input | Digest |
|---|---|
| live Vox | 4d59b2b8913b399fcd0b23edc47828845f8ae6fd0c3af6236baecd228a6f236c |
| refs Vox | 568888482b8d2654257906feba80c33df14686cfdffbd7838f5e68f27da61daf |
| old | 98d8eca2209f465ac7d00660d30a9380bf56a3dc085701eba68e1145ac438679 |
| new | 26e0990c37936a7981a22b44d41c29bfefd4dcab456e34eca3cf1d9b1261a460 |
| new.out | 528a6290bcad520775ce8f36855b034bbbc6f0a2a277c8afcd99016ca02876a8 |
| all/manifest.json | 0584433092e6f479760ceba403fe1cd52e63b47924a292ea766adff7bcae9f32 |
| full/manifest.json | 1908199519527292a1aa5f87691304cddc52f3bb4a88a4dea3fbbbd7e4042e75 |
| refs/inputs.json | 81144bf80ba74134a54f29a258423d370b61f3170a118a63c56bd1cc26951586 |
| refs/pairs.json | 2c9df7fdb0bc8b9b23878f800c305ab2e422f1f23fec69e2108010dbab91508a |
| refs/pair-1-vox/document.png | 4933bb874e2fd111b3e141e5d2efbaead806135b07f52ef93f300604d4ccab0b |
| refs/pair-1-brave/document.png | f5fd5c2023347a2267f36e520ad4bacbd41b6a914b50c7da93f05cf7766bf03c |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| VoxAdblockWorker | 1d22e1033f5c05b253600f693253edd7ca78f15dad38fb9d9ca70889fd221cad |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | a109c1b4e737db66e48ca1c247177a1f7bab7e973a387bd82b33cc93133bb6ac |
| libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib | 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650 |
| Decoder | ddcb2ebc8af11116d7e1045d1997ea00e9a69ddf379706fd560a94382f9c26dd |
| Focused compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
