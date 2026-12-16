# BBC homepage CPU instructions, 14 December 2026

Brave won all seven pairs. Vox used 75.5% more instructions at the
median and needs a further 43.0% reduction to draw level. The highest
Vox count divided by the lowest Brave lower bound was 1.829. Neither
the lower-instruction goal nor the 10% margin was met.

## Proxied replay, fresh launch through document PNG

| Pair | Vox | Brave lower | Brave upper |
| --- | ---: | ---: | ---: |
| 1 | 25951121549 | 14207253320 | 14235374609 |
| 2 | 25177805108 | 14255251162 | 14269378180 |
| 3 | 25158690570 | 14304471532 | 14309096404 |
| 4 | 25000676873 | 14366211592 | 14376339211 |
| 5 | 24950392698 | 14243317704 | 14253076957 |
| 6 | 25000426671 | 14187512332 | 14222420255 |
| 7 | 24910873607 | 14202219262 | 14209994671 |
| Median | 25000676873 | 14243317704 | 14253076957 |

Vox launched first in odd pairs. All attempts are included. The
[three-browser protocol](BBC_THREE_BROWSER_INSTRUCTIONS.md) ran with
Vox and Brave only, using the existing Python measure and compare functions,
a fresh profile and cache per launch, retained OS caches, author scripting,
1024 × 768 CSS pixels at 2× and two seconds of settlement. The proxy replayed
179 responses at original origins with a fixed page clock. The exclusive
macOS coalition counts include startup, window setup, exited helpers,
owned services and PNG encoding. Vox reports before file write. Brave's
interval brackets CDP delivery. Audits, teardown, external services,
GPU work and proxy CPU are outside the counts.

All 14 captures matched each engine's original pilot pixel for pixel and
passed content checks with identical body text hashes and 86 headlines.
Vox showed three decoded photos and Brave two. DOM and image counts
differed. Vox initialized JavaScriptCore, executed page code and reported
a CORS failure for dotcom-bootstrap.js. Two local Arial fallbacks were
unavailable. Cross-browser rendering and script parity remain open.
A separate live HTTPS proxy check completed with fonts loaded, 86
headlines and 117 image elements at 1024 × 768 after an initial 1024 × 796
check. Neither live check measured speed.

## Same executable controls

Each row lists every launch in order. The first comparison averaged
9.7% fewer instructions with both changes. The second comparison was
mixed and provides no independent gain for the class index.

| Settings | First | Second | Third | Fourth |
| --- | ---: | ---: | ---: | ---: |
| Both off, both on, both on, both off | 27839861551 | 25116076717 | 25749479164 | 28499928718 |
| Font batching only, both on, both on, font batching only | 26385460222 | 25977140051 | 25884592372 | 25016626143 |

The control set VOX_DISABLE_FONT_TASK_BATCHING=1 and
VOX_DISABLE_SHEET_CLASS_INDEX=1. Font batching alone set only the latter.
All eight PNGs matched and all audits passed. Separate stage traces found
13 flow layouts on the earlier build and seven on this one. The new trace
built four class indexes. Style passes still recomputed 1243, 2318, 2044
and 2379 elements. Instrumented costs are excluded from both tables.

The driver used bbc_browser_instructions.prepare_capture with
--capture-reference --timeout 150 and bbc_three_browser_instructions.measure
under run_memory_bounded with matching --adopt-pids-from and
--memory-guard-registry paths. All browser, driver and guard exits were
zero. The 18-CPU host ran controls then pairs from 09:32 to 09:35 MSK.
One-minute launch loads ranged from 13.44 to 18.60 during controls and
12.41 to 13.99 during pairs. The guards adopted 16 and 56 process
identities without errors and observed peaks of 821444608 and 911982592
bytes respectively.

## Pinned inputs

The production receipt at 005354ca2 recorded a dirty checkout and 33
parallel C units with V -prod. It includes c240b2527 and 5debe6b34.
Brave's framework version was 158.1.100.62. The driver verified hashes
before and after each launch. SHA-256 values follow.

| Input | SHA-256 |
| --- | --- |
| Vox | ac2f0559fe6642069ba71a898f6d2380a03dc1489b11909c3f269666fdad886a |
| Brave | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Brave framework | 356dae103e2ba20a6fb573b7ad85382bafcb691c0d46c6af7727632c0c4ca326 |
| Sorted JSON fingerprints of apps, libraries, services and tools outside scratch | 629657d66ad3bb0d3980eecef02f07b9c7cf932b3ab72a0255d6c2713d2b66dd |
| Replay manifest | d360569fc4fafee74a9f21f39d762d1475ec794782b8e5aa36c9e7935dc28620 |
| Homepage | c43460ae637d2a058224a51bf783803b4a54c5452796e95a95e09b37a3acde26 |
| Vox reference | af69bd34f381fe7c66c6e85c45169123162d5d9d8851bb85901625ae43779043 |
| Brave reference | 938cb63baca87f814027573519894fa1da090aa0017b109d33a7b36bebd666b4 |

The focused font and index tests passed with default GC and -gc none.
The event-loop step-one test passed with -gc none. The broader
style_sheet_invalidation_test.v failed at line 181 for :has(*) in both
modes and with the index disabled. No broad regression pass is claimed.
