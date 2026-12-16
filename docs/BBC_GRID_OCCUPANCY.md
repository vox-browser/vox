# BBC grid occupancy, 15 December 2026

A live six-second proxy trace showed 104786396 calling-thread
instructions in 1429 grid placement passes during one synchronous
relayout. Commit ca7a4a891 stores cells in rows 0–15 and columns 0–63
as bits. The sparse map handles all other cells, including implicit
negative tracks. VOX_GRID_CELL_MAP=1 selects map storage in the same
binary. Both modes share the new wrapper and per-cell branch.

## Focused verification

The boundary test in layout/grid_occupancy_test.v passed under default
GC and -prealloc -gc none. The grid subset of formatting_contexts_test.v
passed under default GC with `-run-only 'test_grid_*'`. Both modes ran
in each configuration. The staged compiler used production module paths
and `-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf
-d vox_ui2 -skip-running`. Compiler and browser jobs used the 12 GiB
guard, focused executions 3 GiB. All focused exits were zero.

A temporary preallocated test without -prod created 10000 grids per
width. It checked each cell before marking it, then checked the entire
row for overlap and verified the accumulated result. Calling-thread
instruction counts in execution order follow.

| Columns | Map | Bits | Bits | Map | Median reduction |
|---|---:|---:|---:|---:|---:|
| 3 | 45814219 | 16193483 | 16384484 | 45862134 | 64.5% |
| 12 | 147708573 | 44749713 | 44653372 | 147708046 | 69.7% |
| 65 | 915924679 | 225543246 | 226007699 | 916712014 | 75.4% |

## BBC homepage through encoded document PNG

The private cache and eight-worker prefetch through HTTP proxy
127.0.0.1:52610 supplied tools/page_archive.py with 564 responses
including a malformed Freight font URL returning 404.
tools/bbc_replay_clock.py fixed Date, [amplifying timer work](BBC_TIMER_WAKEUPS.md).
Original author scripts ran on original-origin SOCKS/TLS replay with
no forwarding. Each fresh process used a private profile and cache,
1024×768 CSS pixels at 2× and a two-second settle. OS filesystem and
shader caches remained. Vox ran offscreen, Brave used secondary display
placement. The exclusive coalition count starts at launch and includes
window or target setup, readiness checks, exited helpers and owned
services. Individual exited identities are unavailable. Vox stops
before writing the PNG, Brave includes CDP delivery and Firefox brackets
WebDriver delivery. Post-capture audits, teardown, replay server,
outside services and GPU execution are excluded.

tools/bbc_three_browser_instructions.py --pilot-only measured Vox
0.1.9 at 16088885037, Brave 158.1.100.62 at 14960432094–14971263005
and Firefox 162.0 at 49561715686–49585913491. Each passed with 86
headlines and body text SHA-256
cb07dfcb8e2ab90292496ca34d5344cf924ef292aef73f41272cba6d1af3ff18.
Vox had three visible decoded images and the others two. These single
launches supplied fixed per-engine references. Firefox was pilot only.

The matched build used dirty master ca7a4a891 with identical initial
and verified build input hashes. Both builds used -prod -parallel-cc,
33 units. A separate --capture-reference diagnostic with
VOX_TRACE_GRID_BITS=1 logged 1693 placements with first-row bits set,
all with zero sparse cells. JavaScriptCore initialized and the trace
recorded 5943 JavaScript execution and binding stages. The audit
reported a CORS failure for dotcom-bootstrap.js. Full script parity
is unverified.

tools/bbc_browser_instructions.py ran with --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app, both pilot references, and a wrapper
setting VOX_GRID_CELL_MAP=1 only for control. Both drivers shared their
private PID registries with run_memory_bounded for browser adoption.

| Round | Map | Bits | Brave | Bits minus map |
|---|---:|---:|---:|---:|
| 1 | 15851789932 | 16501049141 | 15052643290–15061050062 | 649259209 |
| 2 | 16105406529 | 15821877333 | 14930662198–14967887031 | -283529196 |
| 3 | 16089074452 | 16222144935 | 14878928214–14880720600 | 133070483 |
| 4 | 16018197227 | 16219348477 | 14500874462–14509997260 | 201151250 |
| 5 | 15989881776 | 16162865371 | 14754698471–14759389423 | 172983595 |
| 6 | 16427218586 | 15928890721 | 14936325810–14949193904 | -498327865 |
| 7 | 16120524280 | 16605021819 | 14691051436–14702928002 | 484497539 |

**Target missed.** The median rose from 16089074452 to 16219348477
(+0.81%). Bits won two rounds and lost five, with a median paired
increase of 172983595. Brave's median lower bound was 14878928214,
so Vox used 9.01% more. Maximum Vox divided by minimum Brave lower
bound was 1.1451, above the 0.90 gate. All 21 kernel and validation
exits were zero. All content, endpoint ownership and per-engine pixel
checks passed. The references differed by 2430825 pixels across
engines. No attempt was excluded. The driver and guard exited 1.

Between 13:23:36 and 13:30:20 MSK one-minute host load ranged from
127.93 to 173.79 on 18 CPUs. Pilot and cohort guards adopted 20 and
81 processes with no adoption errors. Peak sampled cohort RSS was
887406592 bytes. Pilot and diagnostic guards and drivers exited zero.

Two additional instrumented reference captures used
VOX_DIAGNOSTIC_LOAD_STAGES=1 and VOX_DIAGNOSTIC_THREAD_LOAD_STAGES=1,
without bitset logging. Both matched the pilot Vox PNG byte for byte.
Across 1722 grid_item_placement stages each, calling-thread totals were
125556723 with the map and 123975632 with bits (−1.26%). The difference
is about 0.01% of launch instructions. The isolated savings support the
grid change, but neither a launch improvement nor a reduction in elapsed
rendering time was demonstrated.

## Live check and screenshots

The same executable reached BBC Home through the live proxy with 86
headlines, complete readiness and 1813 first-row bitset diagnostics.
The six-second check used a fresh profile and cache. Browser and guard
exited zero.

Both guarded compare_screenshots.sh runs with SCREENSHOT_REUSE_PRODUCTION=1
exited 1. All 11 actual PNGs matched byte for byte between modes.
Seven matched upstream exactly and canvas-text passed with 2033
different pixels. Inline-node (6106), ordered-list (2345) and
text-decorations (9976) failed upstream tolerances in both modes.
The executable hash remained stable.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | a118116bfd43daa5f351ba6ab5a7f411f6980859fcc5953c98b587d8a60178e9 |
| Pilot Vox | 7502ebc2e453a588b802024c8b49837c0deb9987694b7fc52ce8602b219029f6 |
| Build inputs | dec9bddbdef73582e4fc7b5ee854fb4146eecc51a4c52277e44cb45bd0020cfb |
| Compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Probe source | ed0dcfa37d6c6f989a25f5fd9bbb97bc3e405faafd4bc96ab1c2bd912f1494f8 |
| probe | 17709a0dbf5422e18942dc4a7af71937d46b6d5eb40b375bf8d54d9d7225eebb |
| raw/manifest.json | 689f271adae3695fe7274a960b7d5286d3828f69e0b8954447aff1c85dd05922 |
| frozen/manifest.json | 16ad9f59958c47eae47d4de033f5ff0e2cb9166579091a612b12256231e50371 |
| refs/inputs.json | a896297ade000c53ab2b5a68639ad0f45c644c68715012ced11e8c1bb9cf7599 |
| cohort/inputs.json | fb35bf395b8ca2aec97762d8b7431b940ac3609d05708b8d11408db26f6c0aed |
| cohort/pairs.json | a7ef665e629ef93e6dedcdc6164f36a805c0658a9993f26bdfdc99a7ac55998c |
| refs/vox-0/document.png | b33db005354de5ca918ea9ea0de9cf661f97b0b0e94d685b3a66f156e761ca9c |
| refs/brave-0/document.png | 42c3813f34011c50b3d99a034b443a03c9a71f4623a972a9308517de6935e851 |
| refs/firefox-0/document.png | f7b90035f8bb037b0910b63de2fa6e6eae05530c2e813c224e310cb9dc01f052 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox | 92d27d34ada8da549826bfbd3e6ddcf689873a9329e959ffab190c304b2af019 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
