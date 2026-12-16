# BBC clean DOM reads, 15 December 2026

**No launch improvement established.** Commit 9f21ac34c skips creating
and enumerating the pending element map for clean queries. Forced
snapshots and canvas transfers still gather their state. Cancelled edits
still reach the usual cleanup. VOX_COLLECT_EMPTY_EDITS=1 restores
unconditional collection in the same binary.

The seven launch medians were 15443318257 control, 15449442832
candidate and 14590976043 Brave lower bound. Vox was 0.04% above
control and 5.88% above Brave. Three paired differences favored the
change and the median paired change was +10043887. Maximum Vox /
minimum Brave lower bound was 1.0987 against the 0.90 goal. Three
Brave pixel failures also invalidate acceptance. These counts do
not establish a rendering time gain.

## Focused checks

The first six-second live proxy trace logged 4264 compact queries,
including 2129 childNodes:64 requests. compact/mutation_boundary_test.v
passed with default GC and -prealloc -gc none in both modes. It covers
clean reads with queued output, body-only and operation-only edits,
cancelled and element-only edits, reentry and canvas transfers.
The staged compiler used -memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -d vox_ui2 -skip-running with production module path.
Compiler, focused runtime, probe and guard exits were zero. Jobs used
run_memory_bounded with 12 GiB and focused runs used 3 GiB.

A temporary preallocated JavaScriptCore test warmed 5000 reads then
measured 100000 calls to __compactTakePendingDOMState(false,false,false)
on the calling thread. It queued a focus operation every 50 reads and
verified 98000 empty results. Fresh control, candidate, candidate,
control processes used 633137541, 385806048, 385235450 and 632711074
instructions. Median cost fell 39.09% in this isolated non-production
test, the reason for retaining the shortcut.

## Launch through document PNG

The [previous protocol](BBC_GEOMETRY_DESCRIPTORS.md) applies. HTTP
proxy 127.0.0.1:52610 supplied live resources and a fresh GET for
https://www.bbc.com/ with eight-worker curl prefetch. page_archive.py
and bbc_replay_clock.py sealed 580 responses including a malformed
Freight 404. Fixed Date [affects timers](BBC_TIMER_WAKEUPS.md).
Original scripts ran on original origins over SOCKS/TLS replay
without forwarding. Replay missed site.webmanifest and the pilot
also missed apple-touch-icon.png. Fresh processes, private profiles
and caches, retained OS caches, 1024×768 at 2× and two seconds to
settle. Vox ran offscreen and Brave used the secondary display.

Exclusive coalition counts include startup, window and target setup,
owned services, exited helpers, readiness polling and PNG encoding.
Individual exited helper identities are incomplete. Vox ends before
disk write, Brave includes CDP delivery and Firefox brackets WebDriver
delivery. Audits, teardown, GPU execution, outside services and
replay are excluded.

tools/bbc_three_browser_instructions.py --pilot-only recorded Vox 0.1.9
15612100668, Brave 158.1.100.62 14593450865–14594150311 and Firefox
162.0 47117541746–47122112642. All three exits were zero, with no
separate Firefox kernel status. The pilots agreed on 88 headlines
and body text SHA-256
c3c4a5c04fe6d3b424524eb32a1c73821a5602466641e61eb7a484dbae7af20b.
Visible decoded images numbered 3, 2 and 2.

The managed -prod -parallel-cc build used 33 units with identical
build input hashes at dirty 9f21ac34c and dirty d56fff181.
No competing GitHub helper was observed at the preflight check.
Ownership checks were unchanged. Under a shared publication lease,
tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app used both pilot PNGs. A wrapper
set the collection option only for control. Even rounds reversed
the column order. No retries or exclusions.

| Round | Control | Candidate | Brave | Candidate minus control |
|---|---:|---:|---:|---:|
| 1 | 15287041590 | 15808813240 | 14958187798–14974169917 | 521771650 |
| 2 | 15506157358 | 15327366185 | 14422837203–14436499049 | -178791173 |
| 3 | 15386653129 | 15531007152 | 14670334223–14672079813 | 144354023 |
| 4 | 15443318257 | 15453362144 | 14635508239–14635662753 | 10043887 |
| 5 | 15799166809 | 15303043201 | 14389212392–14408015020 | -496123608 |
| 6 | 15490219510 | 15449442832 | 14519377203–14530217617 | -40776678 |
| 7 | 15238866685 | 15395264856 | 14590976043–14598606331 | 156398171 |

All 21 captures passed content checks with zero kernel exits. All
14 Vox ownership and pixel checks passed. Brave validation exited 1
for rounds one and seven with three pixels at (2000,1311) in a 1×3
strip, and round six with 79870 pixels at (32,882) in a 472×266
region. Other validations exited zero. Cross-engine references
differed by 2445066 pixels. One-minute loads ranged from 23.35 to
38.08 on 18 CPUs during 23:22:27–23:25:16 MSK. Contention and
variation limit attribution. Pilot, diagnostic and cohort guards
adopted 21, 2 and 79 processes via shared PID registries without
errors. Peak cohort RSS was 926220288 bytes. Pilot and diagnostic
drivers and guards exited zero. Cohort driver and guard exited 1.

## Independent validation

A separate --capture-reference with VOX_TRACE_EMPTY_EDITS=1 logged
the 4000th clean read. JavaScriptCore initialized with 5946 execution
and binding stages. The bootstrap script failed CORS. Scripting
parity remains unverified. The separate six-second live proxy check
reached complete with 88 headlines and logged the 4000th clean read.
Both live browser launches and guards exited zero.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh and its guard
exited 1 in both modes. All 11 actual PNGs matched byte for byte
across modes. Both failed inline-node (6106 differing pixels),
ordered-list (2345) and text-decorations (9976). A separate run of
svg-image-source-switch-same-size, svg-gradient-in-defs-removed-repaint
and svg-paint-server-hidden-inherited-style-update matched exactly
with script and guard exit zero.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | 50f2ebc01a74a05dd11416634cbb69ce10e36a4f011bb6661cc51488e9107ea5 |
| Replay HTML | 7b90a0b2168e7fdaa3e69d8753c97fe76a462a22b4df83da1d7352084766e515 |
| Pilot Vox | 4e9cb7dc02e0c95b86752ba199216b357094063f87fd9bf50045185aed334b9b |
| Build inputs | 11c8f3b534ea59c153b462a1abe62b10cd2fc37c452e5c9b227df8a81c43be6a |
| Compiler | d797ea7481123d9f7cf4634c913193ea7a06a5c14c8b3bc1913ba3b406e1c134 |
| Focused compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Probe source | 22d12fecd959d1824bcf4b5ac4aa50aa9fa89e7b936ab2ac735d1888891379b7 |
| probe | 1627fbd79556512c492ae85b01af8a5e7c4501c3d537915f7827e990d06358ea |
| raw/manifest.json | 96c9aaee4cfd2b4a27a0f0d70c22e827ab6dc837ed0dee0d3f706a0eec6bd613 |
| frozen/manifest.json | 5681478cb2a85d39de5eee91b751b58f3e03a42faafc779210cb8bf2c2aa3ddc |
| refs/inputs.json | fc54c115d5b37b4b1d1a62918838e6ff99054cb32bee3f79bf5c5084193aca9d |
| cohort/inputs.json | db0b8d882b1e05cea7a04eed1f5e6250988150e3d20046d9d7f5acd6429fc428 |
| cohort/pairs.json | 304e8684a1375025448dcb57f8cda6efbc592d1770a9a0306d654f87397cc5a5 |
| refs/vox-0/document.png | fa292ea8c97e74761675fd863bca4433306061838a62b98e0b1b42f1540107c3 |
| refs/brave-0/document.png | 65487e4e62bdf741152629345855f682fca9df03a21855f52ff47b957ec68ec9 |
| refs/firefox-0/document.png | 314f18efb5cd55e927b724e265cd6d3f96cf37dd5017630f13d3305c44a950d5 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox | 204f68066ffff18566d6aef0021b136a9d1169f122cf7bf31750879ebf0805b1 |
| VoxAdblockWorker | 930a746b06a8530e88dfa95121f9eb1d68c51d3503b1d3e142e918aa2a1302a2 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib | 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650 |
