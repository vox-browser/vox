# BBC event-loop queue selection, 28 December 2026

The experiment in 7c282d147 checked a runnable regular task at the
front once and dequeued it. Paused execution, nested rendering, idle tasks
and blocked fronts retain the general scan and its cancellation policy.
133f6e3ec adds the isolated control switch. The same candidate binary runs
both paths. Other work landed between reference and candidate builds.

## Verification

The guarded staged V compiler used -memory-limit 10G -cc clang -w
-enable-globals -d vox_sparse_ttf -d vox_ui2 with the production module
paths and -skip-running on html/event_loop_test.v. Both default GC and
-prealloc -gc none binaries ran under 3 GiB guards with the default path
and VOX_RETAIN_TURN_QUEUE_SCAN=1. All compilers, tests and guards exited
zero. PYTHONPATH=tools python3 -m unittest bbc_browser_instructions_test
passed 129 tests (driver and guard exit 0). Commits c9dc1136c and
63d374f38 restored the driver and event loop respectively. The original
128 driver tests and default-GC event-loop tests passed again under the
guards. The four files matched 0f7973893 exactly.

Fresh live launches of https://www.bbc.com/ through the local proxy used
private profiles and caches, --enable-javascript and a six-second document
capture at 1024 × 768, scale 2. Both exited 0 with guard exit 0, BBC Home
complete, JavaScriptCore initialized and JSC_reportCompileTimes logging
850 and 851 optimized entries. Both audits report bootstrap CORS failure
and NGAS timeout. Replay also reports CORS failure. Full script parity
and faster live wall time remain unverified.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh and its guard
exited 1 on both builds. All 11 actual PNGs matched across builds. Eight
passed upstream checks. The same inline-node (6106), ordered-list (2345)
and text-decorations (9976) pixels differed with unchanged allowances.

## Workload and counters

The live cache and proxy supplied 640 responses including a malformed font
URL returning 404. tools/page_archive.py and tools/bbc_replay_clock.py
preserved scripts and fixed Date to the HTTP response date. This can
[amplify timer activity](BBC_TIMER_WAKEUPS.md). The reference profile
recorded 3850 event-loop turns. A separate candidate diagnostic using
VOX_TRACE_TURN_QUEUE=1 logged 3794 direct dequeues and 823 JavaScriptCore
optimization entries. Both instrumented launches are excluded from medians.

The 92-headline page ran via local original-origin SOCKS/TLS replay with
no forwarding. Launch through encoded document PNG includes startup, native
target setup, readiness and two seconds settling at 1024 × 768 CSS, 2×.
Vox captures offscreen before file write. Brave includes CDP delivery
on the secondary display and Firefox includes Marionette delivery.
Processes, private profiles and browser caches start fresh. OS caches
persist. Exclusive coalition counts include exited helpers and owned
services though exited identities may be incomplete. GPU work, outside
services, replay, later audits and teardown are excluded.

tools/bbc_browser_instructions.py --timeout 180 --capture-reference
--repeat 1 established separate engine references before testing with
--repeat 7 --control-vox-app Build/v/Vox.app --control-retain-turn-queue-scan
and --expected-vox / --expected-brave set to those PNGs. Engine-local
stability permits cross-engine pixel differences. The separate
tools/bbc_three_browser_instructions.py --pilot-only uses the same archive
without repeat pixel validation or a separate Firefox kernel status.
All replay runs used shared publication leases and matching guard adoption
and driver registry paths with 12 GiB bounds.

## Launch instructions

| Round | Original scan | Vox | Brave | Firefox | Validation exits |
|---|---:|---:|---:|---:|---|
| profile | — | 28138525898 | — | — | vox 0 |
| refs | — | 16832882449 | 14182430400–14199255135 | — | vox 0, brave 0 |
| diag | — | 28343729609 | — | — | vox 0 |
| 1 | 16826784308 | 16856134320 | 14518243967–14535630372 | — | control 0, vox 0, brave 1 |
| 2 | 16749883367 | 16849196629 | 14321502047–14334222424 | — | control 0, vox 0, brave 1 |
| 3 | unavailable | 16855579477 | 14375933616–14385942707 | — | control 1, vox 0, brave 1 |
| 4 | 16819967660 | 16894911335 | 14528438098–14547043223 | — | control 0, vox 0, brave 1 |
| 5 | 16603244303 | 16810868439 | 14367810695–14378724159 | — | control 0, vox 0, brave 1 |
| 6 | 16751031319 | 16837705394 | 14435364610–14439866432 | — | control 0, vox 0, brave 1 |
| 7 | 16790962608 | 16832353784 | 14281412382–14281532979 | — | control 0, vox 0, brave 1 |
| trio | — | 16648442095 | 14344380513–14353794487 | 46696694157–46742959497 | vox 0, brave 0, firefox 0 |

**Rejected and withdrawn.** The candidate used more instructions in all
six measured control comparisons. The control in round 3 failed private
helper coalition ownership and was terminated (cleanup kernel status 15).
No count is available. All other recorded kernel statuses were zero.
Discovery launches of Vox (16979274021) and control (16924898464) passed
outside the rounds. Only control launches had the scan switch set.

All completed Vox and control captures matched their original reference.
Every Brave launch in rounds 1–7 differed by 333063 pixels against its own
reference. In round 1 the difference was confined to a 1480 × 549 region
at (32,882), with maximum channel error 12. The two engine references
differed at 2439734 pixels. No references changed and no attempts were
retried. These failures invalidate acceptance irrespective of counts.

Descriptive medians were 16849196629 candidate and 14375933616 Brave
lower (+17.20%). The highest candidate over lowest Brave lower was 1.1830.
The 10% gate fails (168949113350 > 128532711438). The six recorded controls
had median 16770996963.5. Load and the fixed Date workload prevent causal
attribution. No speedup is established, including against Firefox, whose
single pilot only provides context.

## Run records

The 18-CPU host was busy. Times are MSK and load ranges use the one-minute
averages sampled around launches. All guard adoption error fields were null.

| Job | Time | Load | Adopted PIDs | Peak RSS bytes | Driver / guard |
|---|---|---:|---:|---:|---|
| profile | 06:57:20–26 | 69.50–70.85 | 2 | 679051264 | 0 / 0 |
| refs | 06:59:24–35 | 65.49–66.17 | 8 | 843726848 | 0 / 0 |
| diag | 07:21:25–31 | 92.41–95.15 | 2 | 675069952 | 0 / 0 |
| rounds | 07:22:45–07:26:42 | 58.00–86.38 | 81 | 883982336 | 1 / 1 |
| trio | 07:27:06–46 | 87.28–90.95 | 20 | 2442952704 | 0 / 0 |

Vox 0.1.9 used -prod -parallel-cc with 33 units in both builds. Brave was
159.1.101.67 and Firefox 162.0.2. Both build receipts recorded dirty inputs.
The first two fields after each build label give input and verified HEAD.
The matched control and candidate used the same pinned candidate libraries.
The remaining values are SHA-256 digests.

```
refs 1c0ca1b0058d60602e86f919d14ed0cd82f9718c 1c0ca1b0058d60602e86f919d14ed0cd82f9718c
inputs 3d27143facfe2ba458e51bb362d1cd30f8f706692dcf99ac66b6a3e7ccb604e1
Vox c06817055fa36fd043252973e4c82fcfdfa347b372cb5701e1c78aa8b8b4e102
pairs acfd29ff658a7d76e1fd8cad82c4cab874564d14 793211b273c019699631b3dcae35c8cc7e1dd637
inputs ff94929fdd710c9087490865208725437954a07606175306ccbb86470d13c09a
Vox d99fb7eafa31fd248c025f0601fd395ae9e5fdecbbbca2f2bbe5fe8746a0e658
compiler 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5
source c5db65e350bb9d65bc396f7d4beecf79c7a75c5e17568111e5064639266af615
document 703d4e3aeb93f7533d407809ebf777eb995957700acfa7ae3167af1f9a35450a
full/manifest.json dbb8d03c20831ae59f85d96e7ba086b81225034cf4fa6ebbfdf13af88fee04e7
refs/pair-1-vox/document.png 09d8500733ad4899735f5bc4983d7cbe9639ae728395882854cab2f9532e4984
refs/pair-1-brave/document.png bab0357faf95a7ecc9579d67bc1c84f6609b325cb2d6a72dfd743c543da783f6
pairs/inputs.json 1407b804aa8f8e01aa5ebf93cbcfbf77b208f2e9e547d1d84e4002b88e5178f4
pairs/pairs.json 83b37e9fb09f957eb3c9060f1263b31c8f1a701abdaedd191eb6c231c67144b5
pairs/runtime-libraries.json 99e95d72821785c2e7b9aa73f59f42ddcd299c555000ebd88d0576793baaeda2
trio/inputs.json f99ff6d7fc553cd73fa83aa23fcc2e6af2e88d9e7d908c468f7be862879efa8b
Brave Browser d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb
VoxAdblockWorker 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5
libVoxAVIF.dylib 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9
libVoxLaunch.dylib e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9
libVoxSnapshotDeflate.dylib a109c1b4e737db66e48ca1c247177a1f7bab7e973a387bd82b33cc93133bb6ac
libjs-bulk-runner 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650
firefox 4bc47f7801ecdc1052691f00c2f7a60d960fb299d727e9570e16a9e5d87cbbce
```
