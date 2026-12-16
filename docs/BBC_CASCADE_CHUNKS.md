# BBC cascade entry cleanup, 15 December 2026

**Diagnostic only.** Commit 3ec88f932 reduced instructions in an
isolated CSS test. The full launch comparison had an ownership failure
and a pixel mismatch. No BBC speedup or win over Brave was established.

When a scratch cascade finishes, it first detaches borrowed cache
entries. It now resets the used portion of its own storage in four-entry
chunks, including the unused tail of a partial chunk. A fixed template
preserves absent options and the −1 chain terminator. The active property
list and presence bitmap still reset separately. VOX_RESET_CASCADE_NODES=1
selects the previous individual writes in the same executable.

## Focused checks

css/cascade_scratch_test.v passed with both paths using default GC and
-prealloc -gc none. The new test fills different numbers of entries in
successive leases, checking links and cleared references after each
release. css/cascade_reuse_test.v passed both ways with preallocation,
including nested leases and copy-on-write snapshots. Staged V used
production module paths and `-memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -d vox_ui2 -skip-running`. Compiles and browser jobs used
12 GiB guards, focused processes 3 GiB. All focused exits were zero.

A temporary preallocated probe without -prod warmed each size, then
acquired, filled and released 10000 cascades per size, checking the
total allocated entries. Calling-thread instructions in execution order
include setup of each lease and writing each property.

| Entries | Individual | Chunk | Chunk | Individual | Median reduction |
|---|---:|---:|---:|---:|---:|
| 4 | 47103648 | 43531284 | 43740063 | 47023207 | 7.28% |
| 17 | 182009504 | 166858597 | 167551082 | 181983659 | 8.13% |
| 64 | 668428603 | 608167060 | 610655204 | 670204661 | 8.95% |

## Launch through encoded document PNG

HTTP proxy 127.0.0.1:52610 supplied https://www.bbc.com/ via a private
cache and eight-worker prefetch. tools/page_archive.py sealed 574
responses including the malformed Freight URL returning 404.
tools/bbc_replay_clock.py fixed Date, [amplifying timer work](BBC_TIMER_WAKEUPS.md).
Original scripts ran through original-origin SOCKS/TLS replay without
forwarding. The cohort replay missed only site.webmanifest. Processes used fresh private profiles and caches, 1024×768
CSS pixels at 2× and two seconds to settle. OS filesystem and shader
caches remained. Vox ran offscreen and Brave used secondary display
placement. Exclusive coalition counters include startup, target or
window setup, readiness polls, owned services, exited helpers and PNG
encoding. Individual exited task identities are unavailable. Vox stops
before disk write, Brave includes CDP delivery and Firefox brackets
WebDriver delivery. Post-capture audits, teardown, outside services,
replay server and GPU execution are excluded.

tools/bbc_three_browser_instructions.py --pilot-only supplied fixed
per-engine references. Vox 0.1.9 recorded 16118121431, Brave
158.1.100.62 recorded 14871742423–14874443220 and Firefox 162.0
recorded 47581249900–47592352076. The published pilot Vox still
contained the [reverted timer experiment](BBC_TIMER_STORAGE.md).
Firefox was pilot only. Each browser returned 87 headlines and body
text SHA-256
589774b137dd53817a66bfa6a4348a82136ea951c60272933e455a97957252d5.
Vox had three visible decoded images and the others two.

Both production builds used -prod -parallel-cc with 33 units. The
matched build began on dirty d71ee939d and verified at 3ec88f932
with identical input hashes. A separate --capture-reference diagnostic
with VOX_TRACE_CASCADE_CHUNKS=1 logged 422 resets covering 4907 chunks
and 19022 entries. JavaScriptCore initialized and thread load stages
recorded 6408 JavaScript execution and binding stages. The audit
reported a CORS failure for dotcom-bootstrap.js and NGAS timeout.
Full script parity is unverified.

tools/bbc_browser_instructions.py ran with --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app, both pilot PNGs and a wrapper
setting VOX_RESET_CASCADE_NODES=1 only for control. Both drivers shared
their private PID registries with run_memory_bounded.

| Round | Individual | Chunk | Brave | Chunk minus individual |
|---|---:|---:|---:|---:|
| 1 | 16187077554 | 15904906389 | 14796487831–14809657528 | -282171165 |
| 2 | 16047980751 | 16074826538 | 14507028076–14509246651 | 26845787 |
| 3 | Ownership failure | 15927758603 | 14545168596–14558909483 | — |
| 4 | 15984662885 | 15913438140 | 14637467191–14643123869 | -71224745 |
| 5 | 15945331360 | 15926656513 | 14669563300–14685076089 | -18674847 |
| 6 | 16107752078 | 16198954488 | 14956466156–14981870904 | 91202410 |
| 7 | 15792596451 | 15801394401 | 14389016328–14397409597 | 8797950 |

The third control encountered a private helper outside the resource
coalition. Validation exited 1, cleanup kernel status was 15 and no
launch count was available. The other 20 kernel exits were zero and
content passed. Brave's second validation exited 1 with 258744 differing
pixels. All other completed captures passed their respective pixel
checks. All 13 completed Vox endpoints passed ownership checks.
Cross-engine references differed by 2427898 pixels. No trial was retried.

The six completed Vox pairs split three wins each. Their median paired
change was −4938448.5 instructions. The seven candidate observations
had median 15926656513, 8.81% above Brave's observed median lower
bound of 14637467191. Maximum candidate divided by minimum Brave
lower bound was 1.1258, above 0.90. The two validation failures
invalidate acceptance regardless of these ratios.

From 15:27:10 to 15:32:44 MSK one-minute load ranged from 125.69 to
157.10 on 18 CPUs. Pilot and cohort guards adopted 20 and 79 processes
with no adoption errors. Peak sampled cohort RSS was 918159360 bytes.
Pilot and diagnostic drivers and guards exited zero. Cohort driver
and guard exited 1. Contention and launch variation limit attribution.

## Live and screenshot checks

The same binary reached BBC Home through the proxy with complete
readiness and 87 headlines. This fresh six-second diagnostic logged
435 resets covering 5065 chunks and 19655 entries. Browser and guard
exited zero. This establishes live coverage only.

Both guarded compare_screenshots.sh runs with SCREENSHOT_REUSE_PRODUCTION=1
exited 1. All 11 actual PNGs matched byte for byte between modes.
Seven matched upstream exactly and canvas-text passed with 2033
different pixels. Inline-node (6106), ordered-list (2345) and
text-decorations (9976) exceeded upstream tolerances in both modes.
The executable hash stayed stable throughout these checks.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | 992900773699842be94123d245afd8b60d08033b50309141ab2e85260b86d878 |
| Pilot Vox | cd2975690887de74d79dff4a0c54d6b4ab85e7902a88de760818c1d65e23f97e |
| Build inputs | 471b317195aeec0d036a63343392881ac8788ede1f3683385a1c89011b463167 |
| Compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Probe source | df2932f775571f19d68e3a8ed41f6cbd21333efe6fe2c89a7d41ddc50b135448 |
| probe | b5b44634b377aa87b3dd3b318d6ecd3818d62e5738c1527e0586058750bcd1e1 |
| raw/manifest.json | fefb84ffad73ca599036b7f6d1ade2bf65248c970c998442c23f853235fc27eb |
| frozen/manifest.json | af0b9d22170bdacb9fb4dc99866de62038da061edab5777c90f18181fccd98c1 |
| refs/inputs.json | 7ea89c9044c53cf7f8f05ae03129b46471d6e2e6754d59a47a550147cc9e7fc4 |
| cohort/inputs.json | 5c71f51e83e3f11fb85354cfa55a3d45e86456f92763fcaa1167f559565de52d |
| cohort/pairs.json | 5231f502f7cf5a98b8a38494fdefcdf1cebc569f00491ae90011aeabc484c369 |
| refs/vox-0/document.png | 59903c468c90213bb0293940397ca64dcaac2353a3a7a69f3d1cf375d8f2f43c |
| refs/brave-0/document.png | da2b22a58f55b061bf37092f091280f0d8bd11f57874edddd6d92a79464c2e51 |
| refs/firefox-0/document.png | f25c81f80eaa3be9f6a5dfef7c9c300e3c73b67f97c5cceeb9e05b8a6897e056 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox | 33a67190da6aa20e76331051dde737fe96d995a2322d1c9114ca5becf8592aca |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
