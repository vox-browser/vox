# BBC link matching, 15 December 2026

**No launch improvement established.** Commit d83d8cff7 checks the
local name before reading the namespace for :link. Only HTML areas and
HTML, SVG and MathML anchors can match. The live href check remains.
VOX_NAMESPACE_FIRST_LINKS=1 restores the prior test.

Round four lacks a Vox count. The six complete rounds had diagnostic
medians of 15352594296.5 control, 15483528882 candidate and
14364164910.5 Brave lower bound. Vox was 0.85% above control and
7.79% above Brave. Two paired differences favored the candidate and
the median paired change was +212477478.5. Maximum available Vox /
minimum Brave lower bound across all attempts was 1.1045 against the
0.90 goal. Contention and variation limit attribution. Neither the
instruction target nor a rendering time improvement is established.

## Focused checks

dom/link_pseudo_class_test.v passed with default GC and -prealloc
-gc none in both modes. It covers namespaces, prefixes, case,
empty href, removal and visited state. Staged V used -memory-limit
10G -cc clang -w -enable-globals -d vox_sparse_ttf -d vox_ui2
-skip-running with production module path. Compiler, focused runtime,
probe and guard exits were zero. Jobs used run_memory_bounded with
12 GiB and focused executions used 3 GiB.

A temporary preallocated test used Python HTMLParser to collect 2833
ASCII alphanumeric start tag names and href presence from the archived
document. It created all elements in the HTML namespace with a fixed
href where present. Across 100 passes both modes counted 31200 matches.
Fresh control, candidate, candidate, control processes used 148464301,
83000244, 82943523 and 148513306 calling-thread instructions, excluding
setup. Median cost fell 44.12% in this simplified non-production test.
The change is retained for that isolated saving.

## Launch through document PNG

The [previous protocol](BBC_CLEAN_DOM_READS.md) applies. HTTP proxy
127.0.0.1:52610 supplied live resources and a fresh GET for
https://www.bbc.com/ with eight-worker curl prefetch. page_archive.py
and bbc_replay_clock.py sealed 582 responses including a malformed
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
15330824871, Brave 158.1.100.62 14202759971–14212919103 and Firefox
162.0 46121472099–46127996762. All three exits were zero, with no
separate Firefox kernel status. The pilots agreed on 88 headlines
and body text SHA-256
908a10b75ce90288d2eb7d26cdcdafac35fb80523d29aca97bc0670a643dd0fa.
Visible decoded images numbered 3, 2 and 2.

The managed -prod -parallel-cc build used 33 units with identical
build input hashes at dirty d83d8cff7. Under a shared publication
lease, tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app used both pilot PNGs. A wrapper
set the namespace-first option only for control. Even rounds reversed
the column order. No retries.

| Round | Control | Candidate | Brave | Candidate minus control |
|---|---:|---:|---:|---:|
| 1 | 15482379099 | 15351566267 | 14678078805–14678578635 | -130812832 |
| 2 | 15386695773 | 15673908976 | 14248028835–14264331691 | 287213203 |
| 3 | 15294590301 | 15501134129 | 14377974473–14380601998 | 206543828 |
| 4 | 15810754910 | unavailable | 14191304458–14191304458 | unavailable |
| 5 | 15318492820 | 15536903949 | 14316000376–14326766229 | 218411129 |
| 6 | 15541806256 | 15428426396 | 14377082909–14398692519 | -113379860 |
| 7 | 15245359819 | 15465923635 | 14351246912–14370180557 | 220563816 |

Round four Vox failed ownership validation for coalition 188869.
The concurrent dsc2328/extra/53-vox.png process PID 2443 and its
adblock worker PID 2485 vanished before verification. Validation
exited 1 and cleanup recorded kernel status 15. All other 20 captures
passed content and per-engine pixel checks with zero kernel and
validation exits. All 13 measured Vox ownership checks passed.
Cross-engine references differed by 2446822 pixels. One-minute loads
ranged from 12.57 to 43.60 on 18 CPUs during 23:37:05–23:39:32 MSK.
Pilot, diagnostic and cohort guards adopted 19, 2 and 76 processes
via shared PID registries without errors. Peak cohort RSS was
872300544 bytes. Pilot and diagnostic drivers and guards exited zero.
Cohort driver and guard exited 1.

## Independent validation

A separate --capture-reference with VOX_TRACE_LINK_CANDIDATES=1
logged 2834 skipped namespace checks. JavaScriptCore initialized
with 6040 execution and binding stages. The bootstrap script failed
CORS. Scripting parity remains unverified. The separate six-second
live proxy check reached complete with 88 headlines and logged 2809
skipped checks. Both live browser launches and guards exited zero.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh and its guard
exited 1 in both modes. All 11 actual PNGs matched byte for byte
across modes. Both failed inline-node (6106 differing pixels),
ordered-list (2345) and text-decorations (9976).

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | 5641dc426d5799e513334185939c9970a94a1aac2ba1ddfd21fba19d0cfc7d1d |
| Replay HTML | 039a7eb4c82359d2b60aa3433e63a862bbc23843fe65cffdd1d1db294a450e55 |
| Pilot Vox | 204f68066ffff18566d6aef0021b136a9d1169f122cf7bf31750879ebf0805b1 |
| Build inputs | 22f3c0fcc147a5f1908d65f95c324ac68c7ca319ecd6c6702a71300e21813e33 |
| Compiler | d797ea7481123d9f7cf4634c913193ea7a06a5c14c8b3bc1913ba3b406e1c134 |
| Probe source | e78803db950bd2b8ac96263bc1170e467fc275699e4b7f25e22b785db9a94abd |
| tags | a2c1d7123e611fdd83e5a71e7a4dc1abe6a5a3d030189b3485e9a38c98b7492e |
| probe | 3282f0f1e6df072f76e969e6c3d6c3eb8e068e188770c57cc309ab753d1e9f5a |
| raw/manifest.json | 0f5d178ed518bc07b7ecf76ac3c6ff417692f0f610e1031fb360a436f15c98f9 |
| frozen/manifest.json | ca5f8bab07212a67b20b7f7fac6197007b27bee701cb561876de285f28d8c5b4 |
| refs/inputs.json | e949d8748b8e9a10ac474b499c5c5170e0a7431d5e739508174363e484e69994 |
| cohort/inputs.json | 5d407f5357c553a8e0e6d005950410df86f2df3607638358b63563e51a3c816a |
| cohort/pairs.json | 8c7a68a4d958b46902fb343a29b5022f1b56a01821198deca3d401b2fa427298 |
| refs/vox-0/document.png | d89937c3ac2bfa0e52e9aeb90f053beac37dc05cdbd24750ff2aa5c525ea824a |
| refs/brave-0/document.png | 102e8c0e5554184ceb99d0426c146fcd9cbffcf817667e45ec85379d205a2730 |
| refs/firefox-0/document.png | 2d89080831bd8609e6d67c67260d63f18f8a86b60899baab525fa4421c759fa3 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox | 759687801604e2fb5de69240e9c9147bf0fc5010a32c784b7b5ca8df1839b54a |
| VoxAdblockWorker | 930a746b06a8530e88dfa95121f9eb1d68c51d3503b1d3e142e918aa2a1302a2 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib | 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650 |
