# BBC border box reuse, 28 December 2026

The production worker verified the same inputs from b0eaa52b0 with local
changes through 53b8762d8. This includes the [filter change](BBC_FILTER_PROJECTION.md)
and reuses current color and border geometry for box effects. macOS V
-prod -parallel-cc, 33 units. The published ARM64 shallow projection function
now calls the color getter once and computes width and height once before
gradient and clip projection. The earlier 1a3049207fd3 binary emitted two
color reads and three width/height pairs there (llvm-objdump). Separate legend
measurements remain. Different fixtures and concurrent changes preclude
attributing a page-level saving to either patch.

## Verification

Staged V with -memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf
-d vox_ui2 and production module paths compiled layout/paint_color_context_demand_test.v
with -skip-running. Default and -prealloc -gc none binaries ran under separate
3 GiB guards. Both initial builds passed compilation but tests exited 1 because
the new padded case inherited the old 80px expectation. With the corrected
90 × 50 border box, both compilers, tests and guards exited zero.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh and guard exited 1.
Eight passed. inline-node (6106 differing pixels), ordered-list (2345) and
text-decorations (9976) matched the prior failure counts. No tolerances changed.

A separate live https://www.bbc.com/ check with VOX_PROXY=http://127.0.0.1:53164,
private caches, six seconds of settling and document-only capture reached BBC
Home and ready state complete. Browser and guard exited zero. With JSC_reportCompileTimes
and VOX_PAINT_STYLE_CHECK_DIAGNOSTICS, the JavaScriptCore context initialized,
805 optimization entries were logged and at least 38000 cached filter checks ran.
These count checks, not empty resolutions skipped. BBC's bootstrap failed CORS
and NGAS timed out. Full script parity is unverified.

## Comparison protocol

A fresh proxy capture supplemented the live cache. tools/page_archive.py and
tools/bbc_replay_clock.py sealed 640 responses including a malformed font URL
returning 404. A local non-forwarding SOCKS/TLS replay preserves origins,
author scripts and a shared Date override. The fixture has 92 headlines.
This measures launch through encoded PNG, including startup, window setup,
readiness and two seconds of settling. Vox 0.1.9 ends offscreen before file
write. Brave 159.1.101.67 includes CDP delivery on the secondary display.
Firefox 162.0.2 includes Marionette delivery. Fresh processes and private
profiles, 1024 × 768 at 2×, OS caches retained. Exclusive coalition counters
include exited helpers and owned services, with incomplete individual exited
identities. GPU execution, outside services, proxy, subsequent audits and
teardown are excluded. Host load on 18 CPUs limits timing conclusions.

tools/bbc_browser_instructions.py --timeout 180 --capture-reference --repeat 1
preceded --repeat 7 with --expected-vox and --expected-brave pinned to the
respective reference PNGs. Vox starts odd rounds. References test stability
within each browser, not cross-browser equality. tools/bbc_three_browser_instructions.py
--pilot-only used the same archive without repeat pixel checks. All drivers
used a shared publication lease, input fingerprint checks and 12 GiB guards
with matching --adopt-pids-from and --memory-guard-registry paths.

## Launch instructions

| Round | Vox | Brave | Firefox | Driver exits by engine |
|---|---:|---:|---:|---|
| Reference | 16564049757 | 14176377161–14183563840 | — | brave 0, vox 0 |
| 1 | 16667733376 | 14034999003–14054148214 | — | brave 0, vox 0 |
| 2 | 16730363250 | 14201467947–14207058036 | — | brave 0, vox 0 |
| 3 | 16674102618 | 14388094890–14404411879 | — | brave 0, vox 0 |
| 4 | 16747076955 | 14434198280–14439527945 | — | brave 1, vox 0 |
| 5 | 16515010369 | 14393051646–14407638080 | — | brave 0, vox 0 |
| 6 | 16775979947 | 14172726274–14187059314 | — | brave 0, vox 0 |
| 7 | 16775327548 | 14487062278–14495657776 | — | brave 0, vox 0 |
| Pilot | 16790762700 | 14218488104–14242199569 | 46024059979–46034237925 | vox 0, brave 0, firefox 0 |

All seven Vox images matched. Brave round four differed by 213 pixels.
All paired kernel exit statuses were zero. The fourth Brave validation
failed and invalidates acceptance. All intervals remain in the statistics.
Firefox has no separate kernel exit status and only a single pilot observation.

Vox median 16730363250, Brave lower median 14388094890 (+16.28% for Vox).
Maximum Vox / minimum Brave 1.1953. The gate fails because 10 × 16775979947 > 9 × 14034999003.

- refs driver and guard exit 0, 9 adopted processes, peak sampled RSS 823558144 bytes.
- pairs driver and guard exit 1, 62 adopted processes, peak sampled RSS 912474112 bytes.
- trio driver and guard exit 0, 21 adopted processes, peak sampled RSS 2449326080 bytes.

Measured rounds 05:24:10–05:26:41 MSK, one-minute load 79.55–110.65.

## SHA-256

| Input | Digest |
|---|---|
| Build inputs | 0972d1d963aac7398a379b36e26bc309992eba593213d0cb106160d8bce80782 |
| Compiler | 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5 |
| Original HTML | 25117cd47dbd808da7c2abe733110532046d9d0dcc30a8b53b66bf0b303e191e |
| Replay HTML | 99ca84cedf055d26a96cb17ad6c5b5d507e76fbd5d9ae0c98199a41fc2485b5f |
| Brave Browser | d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb |
| firefox | 4bc47f7801ecdc1052691f00c2f7a60d960fb299d727e9570e16a9e5d87cbbce |
| Vox | bed224a867877fad432300e14e65c0b1b992e9ffe939b536826110952a5d70a7 |
| VoxAdblockWorker | 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | a109c1b4e737db66e48ca1c247177a1f7bab7e973a387bd82b33cc93133bb6ac |
| libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib | 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650 |
| full/manifest.json | 53c0cbc0b9b852c4495375c195096c9ea5f60faf437d5f816307d7d7c792de46 |
| refs/pair-1-vox/document.png | fb61f508221a9ce954355b1e7c5532130d1b154a3750db450a0e37759869f2ae |
| refs/pair-1-brave/document.png | fe5228ae7ff8b11349f7b1cd07439933239a9075d4d848a836e6d4ac62d06002 |
| refs/inputs.json | 384ae8f26313884374e70015a58a4165dfc4b9cbf9982ff48f2164698cd8298e |
| pairs/inputs.json | 9ebf6ce3d90fbd52553133a7f2f460bce73a666eaa5c052f4068cab7fa26f79f |
| pairs/pairs.json | ac2cd6fac9aaf395b3cb92bafd2553b1c980c6c357e5b42d0f4c0e83c4b440d4 |
| pairs/runtime-libraries.json | 079d1666ba905b9ed091aa2309214fb5119b53e2f0e1d67f40ded19ae61bc190 |
| trio/inputs.json | 5b2a6a6dcd083eee81228f4235ae6bd798613567f4a916c3fe4e30a837683b94 |
