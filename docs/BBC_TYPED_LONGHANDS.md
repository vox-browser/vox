# BBC typed CSS longhands, 28 December 2026

Commit a02c1b31b checks the type of a retained longhand before assigning it.
Ordinary values can bypass substitution and rollback checks while keeping
the original wrapper, source and logical-to-physical mapping. Pending,
unresolved, guaranteed-invalid, revert, revert-layer, untyped and shorthand
values keep the general path.

## Checks

The staged V compiler used -memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -d vox_ui2 and production module paths with -skip-running
on css/cascade_value_borrow_test.v. Both default GC and -prealloc -gc none
binaries ran separately under 3 GiB guards with the default settings and
VOX_RETAIN_CASCADE_VALUE_COPIES=1. A further default GC test used
VOX_CASCADE_VALUE_BORROW_DIAGNOSTICS=1. All compiler, test and guard exits
were zero. The copy setting affects additional checks and is unsuitable
as an isolated performance control.

The live reference launch used https://www.bbc.com/ through
VOX_PROXY=http://127.0.0.1:53164 with private caches, a six-second settle
and document-only capture. A sample and VOX_DIAGNOSTIC_THREAD_LOAD_STAGES,
VOX_DIAGNOSTIC_LOAD_STAGES and VOX_PROFILE_INSTRUCTIONS were enabled.
tools/summarize_thread_load_stages.py reported 5630 computed-property
calls and 726 style_cascade spans with 61422242 exclusive main-thread
instructions. That stage alone cannot explain the previous gap. The live
launch inherited a shared coalition. No live coalition totals enter the
comparison.

The live candidate launch used the same settings with JSC_reportCompileTimes
and VOX_CASCADE_VALUE_BORROW_DIAGNOSTICS in place of stage tracking.
The diagnostic identified the direct longhand branch on https://www.bbc.com/.
There were 846 JavaScriptCore optimization log entries. Both live checks
reached BBC Home with ready state complete and JavaScriptCore initialized.
Both logged a bootstrap CORS error and NGAS timeout, so full script parity
remains unverified. Browser and guard exits were zero.

The worker superseded four builds as inputs changed before publishing the
binary verified at 5ee34bedb. That build also includes layout and shadow
changes. Both SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh runs
and guards exited 1. Eight cases passed and all eleven actual PNG files
were byte-identical between builds. Against upstream, inline-node differed
at 6106 pixels, ordered-list at 2345 and text-decorations at 9976.
No allowances changed.

## Browser comparison

The same proxy and live cache supplied 640 responses, including a malformed
font URL returning 404. tools/page_archive.py and tools/bbc_replay_clock.py
retained author scripts and fixed Date at response time, which can
[amplify timers](BBC_TIMER_WAKEUPS.md). Local original-origin SOCKS/TLS
replay never forwards misses. The fixture has 92 headlines. The
[previous comparison](BBC_PAINT_FLAGS.md) used different HTML.

Each fresh launch includes native startup, window and target setup, readiness,
two seconds of settling and document PNG encoding at 1024 × 768 CSS pixels,
2×. Vox 0.1.9 ends offscreen before file write. Brave 159.1.101.67 on the
secondary display includes CDP delivery. Firefox 162.0.2 includes Marionette
delivery. Browser caches and profiles are fresh. OS caches are retained.
Exclusive coalition counters include exited helpers and owned services,
though individual exited identities may be incomplete. GPU execution, outside
services, replay, later audits and teardown are excluded.

tools/bbc_browser_instructions.py --timeout 180 --capture-reference --repeat 1
on the reference binary preceded --repeat 7 with --expected-vox and
--expected-brave pointing to those unmodified PNGs. Vox starts odd rounds.
Pixel checks test stability within each engine. tools/bbc_three_browser_instructions.py
--pilot-only uses the same archive without repeat pixel checks or a separate
Firefox kernel status. Each driver uses a shared publication lease, pinned
inputs and matching --adopt-pids-from and --memory-guard-registry paths under
a 12 GiB guard. Other source changes and the absence of alternating Vox
controls prevent attributing a page-level change to the patch.

## Launch instructions

| Round | Vox | Brave | Firefox | Validation exits |
|---|---:|---:|---:|---|
| Reference | 16436887308 | 14517250616–14523784159 | — | brave 0, vox 0 |
| 1 | 16712137731 | 14288500812–14305177097 | — | brave 0, vox 0 |
| 2 | — | 14315153038–14323165498 | — | brave 0, vox 1 |
| 3 | 16797226262 | 14187375478–14190625741 | — | brave 0, vox 0 |
| 4 | 16663934516 | 14351937453–14372034870 | — | brave 0, vox 0 |
| 5 | 16548505781 | 14306963652–14314845861 | — | brave 0, vox 0 |
| 6 | 17006105471 | 14220077048–14220529694 | — | brave 0, vox 0 |
| 7 | 16736835987 | 14355717408–14365546251 | — | brave 0, vox 0 |
| Pilot | 16789591724 | 14256640380–14273263947 | 46758223371 | vox 0, brave 0, firefox 0 |

Round two failed before Vox captured a PNG. PID 2377 exited with signal
11 reported by Vox (kernel wait status 35584, exit 139). No interval exists.
The stack ran through dom.URL.serialize, loader.SiteCompatibilityRule.matches
and browsernet.request_user_agent on a fetch_queued_browser_images worker.
All other paired kernel exits were zero. All six completed Vox and seven
Brave PNGs matched their respective references. Cross-engine images differed
at 2456637 of 3145728 pixels. The series fails validation. The descriptive
medians include all available intervals (six Vox, seven Brave).

Vox median 16724486859, Brave lower median 14306963652 (+16.90% for Vox).
Maximum Vox / minimum Brave 1.1987. The 10% gate fails because 10 × 17006105471 > 9 × 14187375478.

- refs driver and guard exit 0, 8 adopted processes, peak sampled RSS 825114624 bytes.
- pairs driver and guard exit 1, 59 adopted processes, peak sampled RSS 916717568 bytes.
- trio driver and guard exit 0, 20 adopted processes, peak sampled RSS 2447949824 bytes.

Measured rounds 06:18:14–06:20:14 MSK on 18 CPUs, one-minute load 75.59–86.62.

refs from 26389be67, verified at 35d710a18, -prod parallel C, 33 units.

pairs from 66be4794c, verified at 5ee34bedb, -prod parallel C, 33 units.

trio from 66be4794c, verified at 5ee34bedb, -prod parallel C, 33 units.

## URL cache follow-up

The image thread in the failed launch serialized a URL while checking
site compatibility. dom_url_record_cache was a process-wide map with
unsynchronized lookups and insertions. Commit 41beda501 protects those
operations with one mutex, keeps parsing outside the lock and rechecks
the key before publishing. Instance snapshots bypass the map. The stack
identifies a plausible race but does not establish the exact crash cause.

dom/url_record_snapshot_test.v used the same compilation options as above
and separate 3 GiB runtime guards. Eight workers alternate common keys with
independent insertions and verify canonical text and stable snapshot identity.
Both configurations passed, followed by ten more fresh runs per configuration.
Compiler, test and guard exits were zero. The following independent series
uses the same fixture and references. It does not replace the failed series.

## Launch instructions after cache synchronization

| Round | Vox | Brave | Firefox | Validation exits |
|---|---:|---:|---:|---|
| 1 | 16593277928 | 14610548698–14626944010 | — | brave 0, vox 0 |
| 2 | 16709222714 | 14223243680–14238081359 | — | brave 0, vox 0 |
| 3 | 16608733401 | 14154110809–14159416056 | — | brave 0, vox 0 |
| 4 | 16772426716 | 14462202314–14474232078 | — | brave 0, vox 0 |
| 5 | 16772923993 | 14338721594–14347038400 | — | brave 0, vox 0 |
| 6 | 16619147892 | 14371194414–14387009300 | — | brave 0, vox 0 |
| 7 | 16458326789 | 14300424945–14303617157 | — | brave 0, vox 0 |
| Pilot | 16859234688 | 14368039793–14374873623 | 34929117701–34934998356 | vox 0, brave 0, firefox 0 |

All fourteen paired browser launches exited normally and passed content
and per-engine pixel checks. The driver returned 1 because the instruction
target failed. No crash recurred in these seven Vox launches. The build
had concurrent local edits, so this is not an isolated lock-cost comparison.

The follow-up live proxy diagnostic reached BBC Home and confirmed direct
longhand eligibility with JavaScriptCore initialized. Browser and guard
exited zero. The bootstrap CORS failure and NGAS timeout persisted. The
screenshot suite and guard exited 1 with the same three existing failures.
All eleven actual files were identical to the pre-change baseline.

Vox median 16619147892, Brave lower median 14338721594 (+15.90% for Vox).
Maximum Vox / minimum Brave 1.1850. The 10% gate fails because 10 × 16772923993 > 9 × 14154110809.

- repaired driver and guard exit 1, 61 adopted processes, peak sampled RSS 849690624 bytes.
- pilot driver and guard exit 0, 20 adopted processes, peak sampled RSS 2236825600 bytes.

Measured rounds 06:34:52–06:37:23 MSK on 18 CPUs, one-minute load 77.79–83.89.

repaired from 41beda501, verified at 41beda501, -prod parallel C, 33 units.

pilot from 41beda501, verified at 41beda501, -prod parallel C, 33 units.

## SHA-256

Unchanged binaries appear once.

| Input | Digest |
|---|---|
| Original HTML | 6d03be311264872c7f90c997adada945da6c9661468e28999e1b6927101eff6e |
| Replay HTML | 85cfa67bc59573de16b68ba9537ba360a1fd1862c2528bf27f1131e3a600f006 |
| refs build inputs | dadb7949d242918fd8bc388478bb39d6a20eb309355597b3f16ae3e75a8c2dae |
| refs compiler | 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5 |
| refs Brave Browser | d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb |
| refs Vox | 846e18d394bb9beda404290e6134a20b8397d82f9d01b3588c2ac03b581ebb9a |
| refs VoxAdblockWorker | 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5 |
| refs libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| refs libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| refs libVoxSnapshotDeflate.dylib | a109c1b4e737db66e48ca1c247177a1f7bab7e973a387bd82b33cc93133bb6ac |
| refs libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib | 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650 |
| pairs build inputs | 2a0d47559b035d94819e58c59b866d62c0cdcb843bee9f232c4d171c2d9dbb29 |
| pairs compiler | 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5 |
| pairs Vox | 51e428f5236db7ebcb0c7a8b33d11d67534b3c0e3a66d75cbd3e23179de6addc |
| trio build inputs | 2a0d47559b035d94819e58c59b866d62c0cdcb843bee9f232c4d171c2d9dbb29 |
| trio compiler | 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5 |
| trio firefox | 4bc47f7801ecdc1052691f00c2f7a60d960fb299d727e9570e16a9e5d87cbbce |
| repaired build inputs | 2792a835b0a364db2a9cfb64773a726ae4ccb5692bb7f630833d751767fab89f |
| repaired compiler | 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5 |
| repaired Vox | aab777db099c898d84ed1e93b830fb0ee85414a6285d81fda28977a5cb749432 |
| pilot build inputs | 2792a835b0a364db2a9cfb64773a726ae4ccb5692bb7f630833d751767fab89f |
| pilot compiler | 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5 |
| full/manifest.json | 0f5d8e44ead04102b22be51a14b836265758649c257073f701f5bb739313a052 |
| refs/pair-1-vox/document.png | eb2350ec8bc40784a20e65f7438d54cbb613fecdbef3a9144f5b886c36bbf07f |
| refs/pair-1-brave/document.png | fe5228ae7ff8b11349f7b1cd07439933239a9075d4d848a836e6d4ac62d06002 |
| refs/inputs.json | 187ea6ef69bff4653fd7a48a683966a4280684af4daf12258eee7398163d6b71 |
| pairs/inputs.json | d98352dca709a5767f9115269edb97659479704df40957ce4621290f7dc0ad46 |
| pairs/pairs.json | 767276ce4a8a2709603ea19714835e669255a52f8c4ff352ddd06182717d2bcf |
| pairs/runtime-libraries.json | fb4102ce7d5e226bc0f4f7be5ad9874dd939814c3e7b63dfbf9c4a8c37de1189 |
| trio/inputs.json | 5f7f23ca657d02079453816d092aa6e730a043599fee7d1fbdb0541b3707a4c2 |
| repaired/inputs.json | 275f7465dc4a46f4c452ff1729ebbd350910013392aa761ebbd9c96b873fdf91 |
| repaired/pairs.json | 1627791afdbf9e4ab62e3be204b42d64ed07b9f822cc2d6d35ce6c25e37b9c38 |
| repaired/runtime-libraries.json | 7213e6d58305eaf86281d7fce791a2a6b6ee2ff175c7f8b81f56187645c09cb3 |
| pilot/inputs.json | a1ce6f270ca4756b16424945ef66a70407def7f656816e9ad29a4bb614abe217 |
