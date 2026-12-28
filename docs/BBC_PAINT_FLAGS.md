# BBC paint flags, 28 December 2026

Commit a7b672280 shares computed position, display, inline and table
classification and flex/grid membership across paint flags. Static items with
a z-index still participate in positioned painting. On ARM64, llvm-objdump
on uncached_block_box_from_typed_layout_shallow showed separate calls to
is_inline, is_inline_block, is_inline_table, is_absolutely_positioned,
is_sticky_position, paintable_is_positioned and Node.display in the reference
build. The candidate reads ComputedValues.position and display directly once
each without those calls. This is a static check. The shared builds include
other changes and lack alternating Vox controls, so these measurements
cannot attribute a page-level improvement to this patch.

## Checks

The staged V compiler used -memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -d vox_ui2 and production module paths with -skip-running
on layout/paint_box_flags_test.v. Both default GC and -prealloc -gc none
binaries ran separately under 3 GiB guards. All compiler, test and guard
exits were zero.

Separate live https://www.bbc.com/ launches used VOX_PROXY=http://127.0.0.1:53164,
private caches, six seconds of settling, document-only screenshots and
JSC_reportCompileTimes. Both reached BBC Home with ready state complete,
initialized JavaScriptCore and logged 849 and 806 optimization entries
respectively. Both logged the bootstrap CORS failure and NGAS timeout.
Full script parity remains unverified. Both browser and guard exits were zero.

Both SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh runs and guards
exited 1. All eleven actual PNGs were byte-identical between builds. Eight
cases passed on each. Against upstream, inline-node differed at 6106 pixels,
ordered-list at 2345 and text-decorations at 9976. No allowances changed.

## Scope

The proxy and reference live cache supplied a new archive of 640 responses,
including a malformed font URL returning 404. tools/page_archive.py and
tools/bbc_replay_clock.py sealed the original author scripts and fixed Date
at the response time. This can [amplify timers](BBC_TIMER_WAKEUPS.md).
Local original-origin SOCKS/TLS replay does not forward misses. The audit
covers 92 headlines. The [previous workload](BBC_BORDER_BOX_REUSE.md)
has different HTML.

Fresh launches include native startup, target setup, readiness, two seconds
of settling and encoded document PNG capture at 1024 × 768 CSS pixels, 2×.
Vox 0.1.9 ends offscreen before file write, Brave 159.1.101.67 on the secondary
display includes CDP delivery, Firefox 162.0.2 includes Marionette delivery.
Profiles and browser caches are fresh, OS caches retained. Exclusive coalition
instruction counters include exited helpers and owned services. Individual
exited identities may be incomplete. GPU execution, outside services,
proxy, later audits and teardown are excluded.

tools/bbc_browser_instructions.py --timeout 180 --capture-reference --repeat 1
on the prior binary preceded --repeat 7 with --expected-vox and --expected-brave
pointing to those unmodified PNGs. Vox starts odd rounds. Pixel checks test
stability within each engine. tools/bbc_three_browser_instructions.py --pilot-only
uses the same archive without repeat pixel checks or a separate Firefox kernel
status. Drivers use shared publication leases, pinned inputs and matching
--adopt-pids-from and --memory-guard-registry paths under 12 GiB guards.

## Launch instructions

| Round | Vox | Brave | Firefox | Validation exits |
|---|---:|---:|---:|---|
| Reference | 16659783376 | 14233822056–14236251787 | — | brave 0, vox 0 |
| 1 | 16699220880 | 14049561658–14069741816 | — | brave 0, vox 0 |
| 2 | 16651555158 | 14181229100–14200073037 | — | brave 0, vox 0 |
| 3 | 16619844302 | 14057876845–14271034794 | — | brave 1, vox 0 |
| 4 | 16692717013 | 14400604414–14415297355 | — | brave 0, vox 0 |
| 5 | 16725607493 | 14315840878–14332911718 | — | brave 0, vox 0 |
| 6 | 16722323249 | 14325475904–14338617528 | — | brave 1, vox 0 |
| 7 | 16418596721 | 14251327955–14254777217 | — | brave 0, vox 0 |
| Pilot | 16778035892 | 14180274087 | 46359341809–46359764380 | vox 0, brave 0, firefox 0 |

All seven Vox PNGs matched. Brave rounds three and six each differed from
the unchanged Brave reference by 213 pixels. Kernel exit statuses were zero
for all pairs. The series fails validation. All intervals remain included.
The cross-engine comparison differed at 2456623 of 3145728 pixels.

Vox median 16692717013, Brave lower median 14251327955 (+17.13% for Vox).
Maximum Vox / minimum Brave 1.1905. The 10% gate fails because 10 × 16725607493 > 9 × 14049561658.

- refs driver and guard exit 0, 8 adopted processes, peak sampled RSS 850345984 bytes.
- pairs driver and guard exit 1, 61 adopted processes, peak sampled RSS 921845760 bytes.
- trio driver and guard exit 0, 19 adopted processes, peak sampled RSS 2438938624 bytes.

Measured rounds 05:41:23–05:44:40 MSK on 18 CPUs, one-minute load 85.43–108.33.

refs from b0eaa52b0, verified at 53b8762d8, -prod parallel C, 33 units.

pairs from 26389be67, verified at 35d710a18, -prod parallel C, 33 units.

trio from 26389be67, verified at 35d710a18, -prod parallel C, 33 units.

## SHA-256

Unchanged binaries appear once.

| Input | Digest |
|---|---|
| Original HTML | c888259ddd0bc40b5200f1a29be7f5632b0d2c2ef7f5b947074e00788bbef61e |
| Replay HTML | f875e548841176def8331dc313655e67be8b0037b6814217d5ace6126f7dd499 |
| refs build inputs | 0972d1d963aac7398a379b36e26bc309992eba593213d0cb106160d8bce80782 |
| refs compiler | 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5 |
| refs Brave Browser | d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb |
| refs Vox | bed224a867877fad432300e14e65c0b1b992e9ffe939b536826110952a5d70a7 |
| refs VoxAdblockWorker | 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5 |
| refs libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| refs libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| refs libVoxSnapshotDeflate.dylib | a109c1b4e737db66e48ca1c247177a1f7bab7e973a387bd82b33cc93133bb6ac |
| refs libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib | 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650 |
| pairs build inputs | dadb7949d242918fd8bc388478bb39d6a20eb309355597b3f16ae3e75a8c2dae |
| pairs compiler | 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5 |
| pairs Vox | 846e18d394bb9beda404290e6134a20b8397d82f9d01b3588c2ac03b581ebb9a |
| trio build inputs | dadb7949d242918fd8bc388478bb39d6a20eb309355597b3f16ae3e75a8c2dae |
| trio compiler | 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5 |
| trio firefox | 4bc47f7801ecdc1052691f00c2f7a60d960fb299d727e9570e16a9e5d87cbbce |
| full/manifest.json | ea8b1c6a3617d6671943c9c0490d16f73b553b5f0aef57aad2b7487f11debf0a |
| refs/pair-1-vox/document.png | dca09932636c2b4cc08a46a4002e79c275b4a18421cdadc672188a4c437febcd |
| refs/pair-1-brave/document.png | fe5228ae7ff8b11349f7b1cd07439933239a9075d4d848a836e6d4ac62d06002 |
| refs/inputs.json | 5c407f523f12d98ee1f5d9f1dab631380f09f3684f0c27d59a04f0271d68eab2 |
| pairs/inputs.json | 236a25c232d039ae2f3b711edd3acd87c23c2e9aef87d2a7ceffb6e28f6e216c |
| pairs/pairs.json | 878c7868c58a0bc85a65ccb8c59abaa7c5fb59bd925d6fa4d88b31b928422db5 |
| pairs/runtime-libraries.json | d5d581fbb0b0b4db7c3730bf90b324e84e2ec19500807999e12234d80e570b23 |
| trio/inputs.json | defde72557f9f053611cf003d4526e36a9066cfdcf5159518ddd6564c5e7e59b |
