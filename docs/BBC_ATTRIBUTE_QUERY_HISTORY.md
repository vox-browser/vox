# BBC document attribute queries, 28 December 2026

50f2dc847 reuses the document’s per-tag attribute history for selectors
without a type. An attribute missing from every tag rules out its compound.
Other branches of a selector list can still match. Collisions, removals,
non-ASCII or colon-containing names and histories over 128 tags can all
retain a live walk. Element and detached scopes keep the existing path.

## Checks

The staged compiler used -memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -d vox_ui2 and production paths with -skip-running on
css/document_tag_absence_query_test.v. Default GC and -prealloc -gc none
binaries each ran under 3 GiB guards with default settings and
VOX_RETAIN_ATTRIBUTE_QUERY_WALK=1. Compiler, test and guard exits were
zero. Tests compare direct traversal with first and all matches around
mutation and removal, including mixed selector lists and case folding.

Live https://www.bbc.com/ through VOX_PROXY=http://127.0.0.1:53164 used
private caches and profiles, --enable-javascript, six seconds settling and
document capture at 1024 × 768 CSS pixels, scale 2. The first sample could
not attach. A separate delayed sample showed independent query traversal.
Both reference launches and the candidate reached BBC Home complete and
exited zero with guard exit zero. JavaScriptCore initialized. Candidate
JSC_reportCompileTimes logged 855 optimization entries live and 824 on
diagnostic replay. VOX_TRACE_ATTRIBUTE_QUERY_SKIP logged data-next-hide-fouc
once live and once on replay, plus id once on replay. Both live builds
reported bootstrap CORS failure and NGAS timeout. Replay reported CORS
failure. Full script parity and live elapsed-time gains remain unverified.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh and guards exited
1 twice. All 11 actual PNGs were byte-identical before and after. Eight
passed. Upstream differences persisted for inline-node (6106 pixels),
ordered-list (2345) and text-decorations (9976).

## Scope

The live cache plus eight-worker proxy prefetch fed tools/page_archive.py
and tools/bbc_replay_clock.py. The 635 responses included a malformed
Freight font URL returning 404. Original-origin SOCKS/TLS replay had no
forwarding, 92 headlines and author scripts enabled. Fixing Date at the
response time can [amplify timers](BBC_TIMER_WAKEUPS.md).

Counts include fresh startup, native window and target setup, readiness,
two seconds settling and encoded document PNG at the same size and scale.
Vox ends offscreen before file write, Brave on the secondary display
includes CDP delivery and Firefox includes Marionette delivery. Private
profiles and caches start empty. OS caches persist. Exclusive coalition
counters include exited helpers and owned services. Exited identities may
be incomplete. GPU work, outside services, replay, subsequent audits and
teardown are excluded.

tools/bbc_browser_instructions.py --timeout 180 --capture-reference
--repeat 1 established separate engine references. --repeat 7 used
--control-vox-app Build/v/Vox.app with --expected-vox and --expected-brave
pointing to those original PNGs. A wrapper around run_trial set
VOX_RETAIN_ATTRIBUTE_QUERY_WALK=1 only in the control environment and
restored it after each call. The separate diagnostic and reference counts
are excluded from medians. tools/bbc_three_browser_instructions.py
--pilot-only used the same archive without repeat pixel checks or a
separate Firefox kernel status.

## Launch instructions

| Round | Original walk | Vox | Brave | Firefox | Validation exits |
|---|---:|---:|---:|---:|---|
| refs | — | 16425496981 | 14581178323–14590089229 | — | vox 0, brave 0 |
| diag | — | 16801065498 | — | — | vox 0 |
| 1 | 16616869462 | 16455888503 | 14353708732–14356558103 | — | control 0, vox 0, brave 0 |
| 2 | 16651137643 | 16688932708 | 14015936216–14024975792 | — | control 0, vox 0, brave 1 |
| 3 | 16560809750 | 16743493871 | unavailable | — | control 0, vox 0, brave 1 |
| 4 | 16825589191 | 16662695092 | 14045442188–14054073575 | — | control 0, vox 0, brave 0 |
| 5 | 16658238672 | 16688956586 | 14034578149–14035407668 | — | control 0, vox 0, brave 1 |
| 6 | 16729259101 | 16715615047 | 14376179230–14388864753 | — | control 0, vox 0, brave 0 |
| 7 | 16629494293 | 16901541434 | 14334324087–14341487401 | — | control 0, vox 0, brave 0 |
| trio | — | 16868750790 | 14224920546–14238155110 | 46622211408–46634851291 | vox 0, brave 0, firefox 0 |

All seven controls and seven candidates passed the original Vox pixel
and content checks. The switch was present only in the seven controls.
Candidate instructions fell in rounds 1, 4 and 6 and rose in the other
four. The median paired increase was 30717914. The candidate median
16688956586 exceeded control 16651137643 by 0.23%. This does not support
an end-to-end speedup.

Brave rounds 2 and 5 differed from its own reference at 283561 and 49502
pixels respectively. Round 3 exited unsuccessfully (raw kernel status
512) without a validated launch interval. All other available kernel
statuses were zero. The cross-browser references differed at 2439225
pixels. No tolerance or reference changed and no attempts were retried.
The comparison is invalid for acceptance. Across six available Brave lower
bounds the median was 14189883137.5, leaving Vox 17.61% higher descriptively.
Maximum Vox over minimum Brave lower was 1.2059. Even the available counts
fail the 10% gate (169015414340 > 126143425944). Firefox had one pilot.

Runtime discovery and validation both exited zero. Their Vox / control
counts were 16827139985 / 16797363026 and 16807510219 / 16782450521.
All jobs used shared publication leases. Replay used matching private
registry paths for the driver and 12 GiB memory guard. Adoption errors
were null. The 18-CPU host was heavily contended. Times are MSK and loads
are one-minute averages sampled around launches.

| Job | Time | Load | Adopted PIDs | Peak RSS bytes | Driver and guard exit |
|---|---|---|---:|---:|---:|
| refs | 07:37:33–07:37:47 | 91.91–94.12 | 9 | 837402624 | 0 |
| diag | 07:45:12–07:45:17 | 85.31–86.82 | 2 | 661716992 | 0 |
| pairs | 07:46:14–07:51:38 | 76.92–160.35 | 78 | 880099328 | 1 |
| trio | 07:52:00–07:52:35 | 126.62–135.83 | 21 | 2504228864 | 0 |

## Isolated selector diagnostic

A temporary CSS test used the same staged flags with -prealloc -gc none
and the same two environments (all guard, compiler and test exits zero).
It created an HTML main with 3000 div children, each class=item, and
data-component=first on the first div. After warming both query APIs,
processmetrics.thread_instruction_snapshot bracketed 20 document queries
per cell. Result lengths and hit counts were checked.

| Selector | API | Original | Candidate |
|---|---|---:|---:|
| [data-next-hide-fouc] | querySelectorAll | 48498600 | 128339 |
| [data-next-hide-fouc] | querySelector | 48503752 | 133988 |
| [data-component] | querySelectorAll | 48541530 | 49293111 |
| [data-component] | querySelector | 167488 | 200488 |

The shortcut saves a traversal on a proven miss and adds work for hits.
These single-process-per-arm thread counters cannot establish browser
performance. The live page exercised the miss only once.

## Identities

Vox 0.1.9 used -prod -parallel-cc with 33 C units in both builds.
Brave was 159.1.101.67 and Firefox 162.0.2. Dirty shared inputs included
other work between reference and candidate. The first two fields for
each build are input and verified HEAD. Both matched Vox arms ran the same
candidate executable and libraries. Remaining values are SHA-256.

```
refs acfd29ff658a7d76e1fd8cad82c4cab874564d14 793211b273c019699631b3dcae35c8cc7e1dd637
inputs ff94929fdd710c9087490865208725437954a07606175306ccbb86470d13c09a
Vox d99fb7eafa31fd248c025f0601fd395ae9e5fdecbbbca2f2bbe5fe8746a0e658
pairs d6a4f1014e18217e6502b762490e40fde903c968 50f2dc847c3eb1601b28213e568ae5e3fb4cee80
inputs f4f5ea2a180192852c0878b44c1ef7cd9806ca0cdf24d9475a59b80e17434962
Vox 360a21026d6d8ac7b5b07fc394908006804a4bb465bbe60782b76d6511c47581
compiler 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5
source 50b186e6a9125c30ee8b3e5c867b99771f2cafe0e1888bde7d2ba88a63a60f85
document 951adbc60e98fe262a6926a5bc707e3736bb8e623c615cd86ebffc7ca7913ed0
full/manifest.json 5424726fdbc62129f8190d3cc32dffe0d624261bc3cbae7399ddded179826d74
refs/pair-1-vox/document.png 7ae3dcb5c4378f6163d27a089035cdc236cc43ed74e170590e0b75a5da34aaa6
refs/pair-1-brave/document.png 8300230094a4c5c7d4bad18ef5e02f6577b1352b383b20b69b65b976baa50d1a
pairs/inputs.json daf976748b451698653939d19c3e0cd1aa044b2278b68dcd9428b2c701c5873b
pairs/pairs.json 87cf283dcf399f729112204646b3731e815d8d79707c6a47de79dc29b4e19ee2
pairs/runtime-libraries.json b2ccb1d3f93802cc3d334473cfb356c1d352965ce7d6ce3de77e3feb1de50e13
trio/inputs.json efcbae948403143b1e15e8c83395e68ca760271e3fba568d3ec2068ccfacb586
Brave Browser d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb
VoxAdblockWorker 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5
libVoxAVIF.dylib 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9
libVoxLaunch.dylib e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9
libVoxSnapshotDeflate.dylib a109c1b4e737db66e48ca1c247177a1f7bab7e973a387bd82b33cc93133bb6ac
libjs-bulk-runner 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650
firefox 4bc47f7801ecdc1052691f00c2f7a60d960fb299d727e9570e16a9e5d87cbbce
```
