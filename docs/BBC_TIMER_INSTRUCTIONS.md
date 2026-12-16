# BBC grid and timer experiments, 14 December 2026

## Rejected automatic grid placement

A live HTTP proxy trace counted 8,687 grid placement calls. Commit
0590e030d placed automatic unit spans directly in order-modified sequence.
The diagnostic replay selected it 5,975 times and used ordinary placement
560 times for nonempty grids. The test layout/sequential_grid_placement_test.v
passed under default GC and -prealloc -gc none. The existing
layout/grid_writing_axes_test.v passed under default GC.

Vox regressed in seven of eight pairs. The control median was 24,638,028,139
and the candidate median 25,335,425,258, up 2.83%. The first four regressions
prompted four further alternating pairs with reversed starting order. Frame
counts varied widely. A separate thread trace counted 6,535 grid calls and
seven flow layouts for the control against 7,202 and ten for the candidate.
Instrumented grid work totaled about 481 and 488 million instructions
respectively. Those traces cannot isolate the cause. Commit e1ddbdb26
reverted the experiment.

All eight controls set VOX_DISABLE_SEQUENTIAL_GRID_PLACEMENT=1. Each
candidate and control passed the content audit and matched the unchanged
pre-change Vox reference. All guarded browser runs exited zero. The
pre-change pilot used 25638108666 instructions, the eligibility diagnostic
24746208794, and the instrumented control/candidate 40211286649 and
41740267562. None enter the medians.

| Pair | First | Control | Candidate |
| --- | --- | ---: | ---: |
| 1 | Control | 24327812494 | 25554598584 |
| 2 | Candidate | 24612965456 | 25221524177 |
| 3 | Control | 24986378722 | 25449326339 |
| 4 | Candidate | 24304945767 | 24441255208 |
| 5 | Candidate | 24741444955 | 25066700722 |
| 6 | Control | 24495049931 | 25614714888 |
| 7 | Candidate | 25214774354 | 24642776908 |
| 8 | Control | 24663090822 | 25745918026 |

## Protocol

The [previous launch protocol](BBC_PROPERTY_PAGE_INSTRUCTIONS.md) used
a fresh 580-response archive from the HTTP proxy and private native cache.
The malformed optional font URL returned 404. page_archive.py and
bbc_replay_clock.py sealed the replay with original HTTPS origins, private
SOCKS proxy, original scripts and JavaScript date fixed to the response
date. Each trial used a fresh process, private profile and cache, retained
OS caches, 1024 × 768 at 2× and two seconds of settlement. Exclusive
coalition totals include startup, native window creation, exited tasks and
allowed owned services through encoded document PNG. Vox ends before file
write. External services, GPU work, replay, audits and teardown are excluded.

The driver called bbc_browser_instructions.prepare_capture and
bbc_three_browser_instructions.measure with a 65-second timeout under
run_memory_bounded with shared PID registry. Application, dependency,
reference and archive hashes were checked around launches. Production
receipts used V -prod and 33 parallel C units. The 18-CPU host's one-minute
load was around 7–11 during the grid trials starting 11:57 MSK.

| Input | SHA-256 |
| --- | --- |
| Pre-change Vox 34792c38b | b423bedcb9668c1b44dcee440fec7e2f2fde60c781c07fb9cdb6e9e8bd6a1cf2 |
| Grid Vox 0590e030d dirty | e5bde5ca2c25b6ea6db2eca1e5cf99ddbf293a10c0914611f1af8ec824f54d8e |
| Manifest | 15094f8682c348157d089c0d3c12619fda9a729b746caeccb5ef5284203a1f24 |
| Vox reference | 36097474418acfea243072783c0ef280a8bcfb0fb1199e8b3b19b05bfcd02b4e |

## Rejected empty timer argument shortcut

The grid comparison's separate thread trace showed thousands of HTML timer
tasks. Commit 9de05522d tried omitting the private JavaScript argument array
for timers without extra arguments. Both sides used direct dispatch for the
current window. Controls set VOX_RETAIN_TIMER_ARGUMENT_ARRAYS=1. The
diagnostic confirmed the shortcut ran. All 16 measured captures matched
the reference, but the median rose from 24,856,433,834 to 25,320,370,842
instructions (1.87%). Seven pairs regressed. Frame preparation counts
varied. The implementation restored the ordinary array path.

The trials started at 12:05 MSK using a dirty production receipt verified
at 9de05522d. The diagnostic and series exited zero.
The guard adopted 34 processes and sampled 804454400 bytes peak RSS.
Vox SHA-256 was cbac11a147cc9b3a0ddd8685a41e0a244178b825c78f19399a8904d9cae4fed2.
The separate diagnostic used 24946552694 instructions.

| Pair | First | Control | Candidate | Control frames | Candidate frames |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | Control | 24698726068 | 25424855017 | 364 | 395 |
| 2 | Candidate | 24757376514 | 25093185466 | 401 | 718 |
| 3 | Control | 24542537970 | 24725040708 | 360 | 503 |
| 4 | Candidate | 25238781646 | 26006848900 | 520 | 735 |
| 5 | Control | 25724769320 | 24519707288 | 501 | 514 |
| 6 | Candidate | 24955491154 | 25215886667 | 499 | 500 |
| 7 | Control | 24265598872 | 25876711887 | 388 | 992 |
| 8 | Candidate | 25324794735 | 25568595880 | 295 | 490 |

## Current-window dispatch

Commit eeb92b78e recognizes a timer's own JavaScript global before searching
registered windows. It avoids a recursive dispatch and a second operation
string conversion. Borrowed methods still resolve other window receivers.
The diagnostic reported direct dispatch. The native timer tests covered
argument counts, explicit null and undefined values, cancellation, callback
receivers and root lifetimes. With V 0.5.3 4f0af06, -memory-limit 10G and
-enable-globals, browserjs/timer_host_roots_test.v passed under default GC
and browserjs/timer_host_test.v passed with -gc none.

The eight alternating pairs used VOX_RETAIN_TIMER_HOST_LOOKUP=1 only in
controls. At 12:09 MSK the dirty production receipt verified at eeb92b78e
gave 25,195,675,528.5 control and 25,120,791,587 candidate median
instructions. The 0.30% reduction is inconclusive. Four pairs regressed.
Frame counts below are frame_prepared log entries, not displayed frames.
All 16 trials passed content checks and matched the pre-change reference.
The driver and guard exited zero.
The guard adopted 34 processes and sampled 795852800 bytes peak RSS.
Vox SHA-256 was 76fbf38840c934e1ea4aabd2d0fa27c60007fc4b90886435d2c3eeb7263eaf3c.
The separate diagnostic used 24427766329 instructions.

| Pair | First | Control | Candidate | Control frames | Candidate frames |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | Control | 24607119189 | 25318641082 | 515 | 425 |
| 2 | Candidate | 25321795409 | 24922942092 | 520 | 518 |
| 3 | Control | 25069555648 | 25370245810 | 395 | 1016 |
| 4 | Candidate | 25603035348 | 24625973305 | 981 | 371 |
| 5 | Control | 25673093254 | 24542765378 | 883 | 364 |
| 6 | Candidate | 24801693693 | 25324194331 | 370 | 888 |
| 7 | Control | 24856552813 | 25468175421 | 377 | 388 |
| 8 | Candidate | 25947094808 | 24381615026 | 905 | 367 |

## Three browsers, diagnostic only

The first Brave capture differed from its pilot by 67,145 pixels. All
other measured captures matched their own references. No trials were
discarded. All browsers exited zero, but validation failed and the driver
and guard exited 1. Brave used fewer instructions in all seven rounds.
The observed median was 25,481,253,715 for Vox, 14,436,279,746–14,455,191,779
for Brave and 47,953,071,314–47,977,645,811 for Firefox. Maximum Vox
divided by minimum Brave was 1.856. Closing the median gap would require
about 43.3% fewer instructions.

The same binary and fixture ran under tools/bbc_three_browser_instructions.py
with --archive, --output and --memory-guard-registry, sharing the registry
with the guard's --adopt-pids-from. It adopted 159 processes and sampled
2491449344 bytes peak RSS. The 18-CPU host sampled one-minute load 10.09,
46.39 and 28.66 at 12:11–12:14 MSK. Odd rounds ran Vox, Brave, Firefox
and even rounds reversed the order. Brave and Firefox intervals bracket
CDP and WebDriver screenshot delivery respectively.

All 24 content audits recorded 87 headlines and identical body text hashes.
The Vox pilot matched the pre-change reference. Vox showed three decoded
viewport images, Brave and Firefox two. JavaScriptCore initialized and
executed scripts. The bootstrap CORS error persisted. Cross-engine pixel
equality is unverified. A separate live HTTP proxy launch exited zero and
confirmed direct timer dispatch on a complete BBC document with 87 headlines
and 121 images. This establishes eligibility only.

| Round | Vox | Brave lower | Brave upper | Firefox lower | Firefox upper |
| --- | ---: | ---: | ---: | ---: | ---: |
| Pilot | 24561626316 | 14777669460 | 14808655088 | 47630056265 | 47633142772 |
| 1 | 26310275186 | 14550127889 | 14552297387 | 47953071314 | 47977645811 |
| 2 | 25752673497 | 14421851569 | 14449761884 | 47420645496 | 47428203161 |
| 3 | 24283525559 | 14436279746 | 14465777223 | 48453390519 | 48461623266 |
| 4 | 25481253715 | 14486203592 | 14486804252 | 80431826955 | 80483933859 |
| 5 | 26750958033 | 14419319665 | 14436364962 | 45929788806 | 45937243078 |
| 6 | 24600084269 | 14414823884 | 14421055433 | 89043889539 | 89088140613 |
| 7 | 25213257143 | 14444240999 | 14455191779 | 46574971832 | 46590769184 |

| Input | SHA-256 |
| --- | --- |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| brave pilot | 95b0bbbe9989b09459daee83baaf8abc52747322fce7be555743c5e610255f55 |
| firefox pilot | 9d02b42a6c0a1ed62e1e02b4a291b13dbc98b23750499495464c778f5bb22a73 |
