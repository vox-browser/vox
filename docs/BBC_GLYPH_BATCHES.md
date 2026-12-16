# BBC glyph advance batching, 15 December 2026

Commit 59157ffbf asks CoreText for up to 64 nominal glyph advances per
call using 1 KiB of stack scratch. HarfBuzz still handles positioning.
Both modes use the [same strike cache](BBC_FILE_STRIKES.md).
Setting VOX_SCALAR_GLYPH_ADVANCES=1 limits each query to one glyph.

## Focused checks

The staged V compiler built cpuraster/exact_strike_cache_darwin_test.v
and platform/chromium_harfbuzz_advance_test.v with production module
paths and `-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf
-d vox_ui2 -skip-running` in default GC and `-prealloc -gc none`.
Compiles, test binaries and guards exited zero. Runtime checks used
3 GiB guards, compilation and browser comparisons used 12 GiB.
For registered and file-backed Ahem at 13.375 points the native fixture
checks call counts, output bounds and byte equality against one-glyph
queries at lengths 1, 2, 63, 64, 65, 128 and 137.

A clang -O3 C11 loop measured calling-thread instructions for 1,500
cpuraster_ct_advances calls per length, in table order, on Arial at
16 points with glyph IDs 36 + i % 50. Each column used a fresh process
and obtained a 137-glyph scalar reference before measurement. Every
iteration included a byte comparison against the corresponding prefix.
Compiler, runs and guards exited zero.

| Glyphs | Scalar | Batch | Batch | Scalar |
|---|---:|---:|---:|---:|
| 1 | 78994948 | 79181964 | 78785480 | 78853512 |
| 8 | 85891389 | 80548944 | 80605095 | 85542162 |
| 32 | 109274463 | 82281921 | 82248217 | 108991012 |
| 137 | 212350339 | 91363611 | 91314286 | 211631722 |

Median instructions fell about 25% for 32 glyphs and 57% for 137.
Single-glyph reads rose 0.08%. These changes apply to the loop alone.

## Browser measurements

A six-second diagnostic capture of https://www.bbc.com/ through HTTP
proxy 127.0.0.1:52610 supplied a private resource cache. Eight workers
prefetched through the proxy. tools/page_archive.py sealed 536 responses
including one malformed Freight URL returning 404. Archive and guard
exited zero. tools/bbc_replay_clock.py fixed Date, which
[amplifies timers](BBC_TIMER_WAKEUPS.md). Replay used original scripts
over original-origin SOCKS/TLS without forwarding, fresh processes,
private profiles and caches, 1024×768 document viewports at 2× and
two seconds to settle. OS file and shader caches persisted.

Exclusive coalition CPU instructions run from launch through document
PNG encoding including startup, window or target setup, owned services
and exited helpers. Individual exited identities are unavailable. Vox
ends before writing the PNG. Brave brackets CDP delivery and Firefox
brackets WebDriver delivery. Audits, teardown, replay, GPU execution
and outside services are excluded.

The guarded tools/bbc_three_browser_instructions.py --pilot-only run
established fixed per-browser references. Pilot Vox used 15769783560
instructions, Brave 14505508216–14522020818 and Firefox
46998845115–47004045686. Browser, driver and guard exits were zero.
Firefox lacked a separate kernel status. All three reported 83 headlines
and body text SHA-256
626a55c811090a939043cb470274252f80f4b814c52e5f1bfd485e73d1d0ddf9.
Vox reported three visible decoded images versus two for each peer,
and a CORS failure for dotcom-bootstrap.js.

The comparison used tools/bbc_browser_instructions.py with
`--repeat 7 --timeout 90 --control-vox-app Build/v/Vox.app`, the fixed
archive, pilot PNGs and shared PID registry under run_memory_bounded.
A run_trial wrapper enabled scalar mode only for control. Odd rounds
ran control, Vox, Brave and even rounds reversed that order.
Discovery and validation alone enabled glyph, layout, timer and
receiver diagnostics. Both Vox arms used one production binary under
a shared publication lease. The 33-unit `-prod -parallel-cc` build
started at 59157ffbf on a shared dirty checkout. HEAD advanced to
068df5444 by verification and the build input hash stayed identical.

| Round | Scalar Vox | Batched Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 16024350965 | 15812317172 | 14383236202 | 14383236202 |
| 2 | 15955270230 | 16116183001 | 14140033137 | 14140033137 |
| 3 | 16038887520 | 15772213647 | 14057245711 | 14071435091 |
| 4 | 16011832500 | 15931968080 | 14239806529 | 14271116350 |
| 5 | 15938871630 | 16060823083 | 14057463983 | 14076516005 |
| 6 | 16013712195 | 15957377831 | 14183177891 | 14196066553 |
| 7 | 16445962591 | 15855578205 | 14116458567 | 14130004880 |
| Median | 16013712195 | 15931968080 | 14140033137 | 14140033137 |

All 21 measured browser and kernel exits were zero. All matched their
own reference pixels and content. Vox and Brave references differed at
2413744 pixels. The pilot and comparison guards adopted 20 and 77
processes with no adoption errors and sampled peak RSS of 2464776192
and 871940096 bytes respectively.

The cohort ran 05:47:26–05:50:16 MSK on 18 CPUs under heavy contention
(one-minute load 45.57–121.37). Batching used fewer instructions in five
rounds and more in rounds 2 and 5. Its median was 81744115 lower
(0.51%). Highest batched over lowest scalar was 1.0111. The overlap,
variable layout counts and host load leave the full-page benefit
uncertain. Vox remained 12.67% above Brave's median lower bound.
Highest Vox over lowest Brave was 1.1465, missing the 0.90 goal.
Comparison driver and guard exited 1. No wall-time gain is established.

All four separate replay diagnostics matched Vox pixels and executed
JavaScriptCore callbacks with 83 headlines and complete readiness.
Each batched launch used 1064 CoreText calls for 27992 glyphs across
939 multi-glyph runs. Scalar launches reported no batching. Discovery
and validation logged seven and eight document layouts for batched
Vox and nine each for scalar.

Both live proxy diagnostics used fresh private profiles and caches,
JavaScript enabled and a six-second screenshot delay. Each reached
83 headlines and complete readiness, executed JavaScriptCore callbacks
and exited zero with its guard. The updated build logged 908 batched
runs covering 26835 glyphs in 1026 calls.

The default compare_screenshots.sh run had seven exact matches.
Canvas text passed tolerance with 2033 differing pixels. Inline-node
(6106), ordered-list (2345) and text-decorations (9976) failed.
Repeating those four nonexact cases with scalar mode produced
byte-identical PNGs. Both scripts and guards exited 1. Both runs used
SCREENSHOT_REUSE_PRODUCTION=1 with separate output directories.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Arial.ttf | 525979822591a3447cfc49d943d6f7683508e25543407871c0ed8fed05fd2bd9 |
| Loop executable | 7e7de2702748137d4d3961036ae15388a872d6c6a65b8d635a02c29102754f21 |
| glyph_coretext.h | cfa4aac97dd7b27007817cfd195f27ac17284db423e90744b058858d1d5daf1a |
| Original HTML | 887ac742bf8d2def7754c55e767a85bfa4c2d59a9c9818891e8c2caff3e66a5a |
| Pilot Vox | 7cb5115229100461ce7d836db9bbb22f08a958ac79cf9ec44d27146ec0020a19 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | a13d742c04b184db44ead499d1b1884344d54f9c9b3545afd5a32183877b0872 |
| Build inputs | d3159c2c913d81054f7a276603a68cdae21c1c5c633dfb8b1b2d7d7af38294d3 |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| fixed/manifest.json | f62d8b49de1dfbb82fcc0558eecc416491703de2b6e3529a052998963e1b3b46 |
| refs/inputs.json | ca26c2943b7e63efc510074dce4416c08df8abd6844ffab48ab5bfb6390a7732 |
| paired/inputs.json | f9492f70fd2edbf8c4fed8deab2a488c9c937a85f3b68fd28f2637a0bb9168ba |
| paired/runtime-libraries.json | f1aa9aecb4fe3949d3d667d9f2b52033616e85dc7f6542b0ae61815f4568d78b |
| refs/vox-0/document.png | 917c85a183065caeaded41924baec3694090190bc4cf37ca23fef50a21e37bda |
| refs/brave-0/document.png | 2346224526fc24ef1cec80f182470a18d81bc01fa000526b6e7ce86a12166d2c |
| refs/firefox-0/document.png | 0519960bb4a55d1b39d2ec207a1baf15588962330f0d8f69babc7c7a9fba86ed |
| after/document.png | 3ec4c838d69b61a1a036704e35c58b26b6f75393929e2c5997a55ce46f15eca2 |
