# BBC CSS ancestor buffer reuse, 29 December 2026

Median Vox instructions fell 0.38% against the matched control, with
four wins in seven rounds. The effect was small relative to run variation.
Vox still used 13.10% more instructions than Brave's lower median.
Two Brave pixel failures invalidate acceptance. No elapsed rendering
time gain was established.

## Implementation and coverage

db812011a reads the class attribute once before the CSS ancestor visit.
If the existing visit and hash buffers can hold the entire visit, the
style computer can append to them without switching allocation scopes.
The bound includes the tag, ID, every attribute and at most one class
per two bytes rounded up. Class strings of 64 bytes or more still enter
the retained scope because the class cache may allocate. Pop and counter
saturation behavior stay unchanged. VOX_RETAIN_ANCESTOR_ARENAS=1 selects
the unconditional scope entry while retaining the shared class read.

The staged production compiler used -memory-limit 10G -enable-globals
-cc clang -w -d vox_sparse_ttf -d vox_ui2, production module paths and
-skip-running for css/ancestor_filter_visits_test.v. The resulting binaries
ran under the 3 GiB guard with tracing and with the control separately,
under default GC and -prealloc -gc none. All compilers, tests and guards
exited 0. Coverage includes 32 single-byte tokens fitting exactly, one
slot short, class cache eligibility, non-LIFO removal, attribute changes
and document-owned buffers outliving scratch storage.

## Isolated test

A temporary preallocated test measured 10000 pushes and pops of one
HTML div with a class and data-testid using processmetrics. The first
version warmed 20 nested visits. The 80-byte case repeats one token
20 times. Its 400 occurrences saturated the Bloom counters, which
intentionally remain at 255 until reset. Both runs and guards exited
1 on the test's incorrect zero assertion after the first long sample.
Compilation exited 0. Short samples were 90565330, 90537232, 90755230,
90911196, 90611966 for capacity checks and 93428800, 93223489, 93223361,
93223618, 93273938 for control. The long samples were 199449889 and
199188967 respectively. These failed runs are excluded.

Four warmup visits kept the counters below saturation. Compiler, tests
and guards exited 0. The candidate ran first. The 17-byte median fell
2.84%, while the 80-byte fallback median rose 0.23%. These sequential
samples do not establish a page-level improvement.

| Round | Short control | Short candidate | Long control | Long candidate |
|---|---:|---:|---:|---:|
| 1 | 93539042 | 90881866 | 290401339 | 291592492 |
| 2 | 93293407 | 90573396 | 290947909 | 291111763 |
| 3 | 93298640 | 90645507 | 290734561 | 291246275 |
| 4 | 93315053 | 90731949 | 291223695 | 291416079 |
| 5 | 93224077 | 90584880 | 290706460 | 291837721 |

## Live and screenshot checks

Fresh direct launches through socks5h://127.0.0.1:1342 used empty profiles
and caches, --enable-javascript, 1024 × 768 CSS pixels at 2× and six
seconds settling. Baseline and candidate reached BBC Home complete with
95 headlines and initialized JavaScriptCore (857 and 856 optimization
entries). Both reported bootstrap CORS failure and NGAS timeout. The
candidate logged 6187 visits without arena entry. Launches and guards
exited 0. Diagnostic launches are excluded from all performance figures.

Both SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh runs and
guards exited 1, with the same upstream differences on inline-node
(6106 pixels), ordered-list (2345) and text-decorations (9976). All
11 actual PNGs were byte-identical between builds.

## Proxy replay protocol

An eight-worker fetch through the same proxy and live cache URLs fed
tools/page_archive.py. The sealed replay contained 659 responses including
the malformed Freight URL's 404. tools/bbc_replay_clock.py fixed Date
at the HTTP response time [which can amplify timers](BBC_TIMER_WAKEUPS.md).
Original scripts ran via original-origin SOCKS/TLS replay with no
forwarding. Fresh private profiles and caches, the same viewport and
scale and two seconds settling were used throughout. OS filesystem
and shader caches remained.

The adoption-aware memory guard ran tools/bbc_browser_instructions.py
--capture-reference --repeat 1 on the baseline and Brave 159.1.101.67
(16495384950 and 14488545729–14495947895, all launch, driver and guard
exits 0). Both cohorts kept these exact --expected-vox and
--expected-brave PNGs and requested --repeat 7 with --control-vox-app
Build/v/Vox.app. A run_trial wrapper set the arena override only on
the control. Odd rounds ran control, Vox, Brave and even rounds reversed
order. The two configurations used one parallel -prod executable within
each cohort with tracing off.

Exclusive resource coalition counters cover startup and window/target
setup through encoded document PNG, including exited helpers and owned
services. Vox ends before file writing, Brave includes CDP delivery.
Later audits, teardown, GPU execution and outside services are excluded.
Per-engine references establish stability only. These counts measure
the entire capture workflow and cannot establish rendering time.

## Rejected cohort

The first --reference-engine vox diagnostic logged 2191 buffer reuses
before failing ownership. The first preflight failed the same way before
any measured round. Both observed other Vox screenshot processes from
a concurrent blur test (parent 28129) that vanished during verification.
Both trials, drivers and guards exited 1 without verified counts.
After those processes finished, a separate diagnostic passed with 6133
reuses and 824 JavaScriptCore optimization entries (17132516648, all
exits 0). The bootstrap CORS error persisted.

Discovery and validation passed (Vox 16587281202 and 16625988475,
control 16480022476 and 16987990496). The driver rejected a changed
executable in round six. Driver and guard exited 1, outer hash check 4.
All recorded roots were adopted, peak sampled RSS 858128384 bytes.
Load ranged from 102.04 to 123.63 on 18 CPUs at 16:40–16:43 MSK.
Brave five differed by 71389 pixels (trial 1, kernel status 0).
Other completed launches passed and exited 0. No credit.

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 16733933800 | 16266614481 | 14957978077 | 14974407919 |
| 2 | 16537437210 | 16473639406 | 14577280935 | 14595579766 |
| 3 | 16526334575 | 16348820514 | 14603470973 | 14603590862 |
| 4 | 16767943115 | 16624414521 | 14626932349 | 14628163178 |
| 5 | 16659151868 | 16579200704 | 14545164224 | 14552357359 |
| 6 | unmeasured | 16412663858 | 14619448952 | 14620404938 |

First executable SHA-256 28b79394c5586cf59374e334e127c8098e60cdc1f574cb6eda0776e16e2605aa

## Replacement executable

The shared worker published 2e9ef07bc with the same build input digest
c6beb443756d3bf2445c3db6eb57605f1b7255133f768f82d3cacba65223a16c
as the first build verified at db812011a. Both builds included concurrent
working-tree changes. The replacement trace used the original archive
and logged 6057 reuses, 826 JavaScriptCore optimization entries and
17048925264 instructions with an identical PNG (all exits 0). Discovery
and validation passed (Vox 16673108282 and 16649511096, control
16706446015 and 16680742185). The new cohort retained the original
references, ownership checks, timeout and schedule.

The driver again rejected a changed executable during round six
(driver and guard 1, outer check 4). Peak sampled RSS 894189568 bytes,
all recorded roots adopted, load 87.06–193.89 at 16:57–17:04 MSK.
Vox three failed ownership while concurrent blur-grid screenshot
processes from parent 59745 vanished. Brave four exited unsuccessfully
(kernel status 512). Vox six hit its exit watchdog. These trials exited
1. The two failed Vox launches lacked normal kernel exits. All other
completed launches passed and exited 0. No credit.

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 16627241686 | 16469630219 | 14515864647 | 14521651463 |
| 2 | 16496255664 | 16412651302 | 14550907872 | 14551232813 |
| 3 | 16587645980 | unavailable | 14459890882 | 14474450642 |
| 4 | 16603724412 | 16456322649 | unavailable | unavailable |
| 5 | 16685838845 | 16463732881 | 14608947097 | 14622607058 |
| 6 | unavailable | unavailable | 14565461895 | 14565461895 |

Replacement executable SHA-256 5f14990725255ebab00efbfaa90ad61dbc55655b3ef32795cf15f325f96e18a0

## Completed seven rounds

The published build verified at 27056d419 had the same build input digest
and a new executable hash. After concurrent screenshot activity subsided,
the original archive, both references and control settings were retained.
The diagnostic reached BBC Home, logging 6062 reuses and 865 JavaScriptCore
optimization entries, bootstrap CORS failure and NGAS timeout. Its PNG
matched the Vox reference byte for byte (17839061478 instructions, exits
0). Discovery and validation passed (Vox 17391851835 and 17196119651,
control 17040447097 and 16504127808).

All browser processes exited normally. All 14 Vox trials matched their
content and pixel references. Brave rounds five and six differed by
246732 and 71389 pixels respectively (trial exits 1). Remaining trials
passed with exit 0. Cross-engine references differed by 2421847 pixels.
Driver and guard exited 1. File hashes were stable. All roots were adopted
without registry errors. Peak sampled RSS was 920371200 bytes. One-minute
load ranged from 80.58 to 136.78 on 18 CPUs at 17:06–17:09 MSK.

Vox improved in rounds two, three, six and seven and regressed in one,
four and five. Medians were 16597349624 control, 16533977172 candidate
and 14618731412 Brave lower, including both pixel failures. Highest Vox
over lowest Brave lower was 16758718987 / 14467205466 = 1.1584,
missing parity and the 0.90 goal.

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 16460751852 | 16606576819 | 14467205466 | 14480170440 |
| 2 | 16613051864 | 16533977172 | 14537801363 | 14538751470 |
| 3 | 16870670404 | 16616049435 | 14700473413 | 14705644160 |
| 4 | 16417549726 | 16479313080 | 14664767120 | 14690187274 |
| 5 | 16597349624 | 16758718987 | 14524017007 | 14524017007 |
| 6 | 16559907440 | 16377445941 | 14618731412 | 14626177485 |
| 7 | 16886748864 | 16294780492 | 14713325768 | 14729693627 |

## SHA-256 identities

```
live Vox 97e94ce188351404b98ce9472e0839b6858c1c90188b5b3a55d6bebf2924a577
refs Vox 97e94ce188351404b98ce9472e0839b6858c1c90188b5b3a55d6bebf2924a577
cohort Vox 516a6c99b9111adc890de15c14b90536c406861ba32083d6854d35cacd243f59
cohort VoxAdblockWorker 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5
cohort libVoxAVIF.dylib 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9
cohort libVoxLaunch.dylib e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9
cohort libVoxSnapshotDeflate.dylib d85c2787836c97ba7ed21d9aa474162372bbe5cf5e3cd0ec913933f539e007b8
cohort libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650
Brave Browser Framework ebc3bdf41591312cf041591c46d6bf497395e6f6ba2fcb2b73da1959b2214220
Brave Browser d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb
vox PNG 5d129cd06aafa5cd05b2eaf14e558022347742f31f52042d6eeb5a58148787bd
brave PNG 972ed51360bc348e36eaf54c9f31bfc235c656b13008aa2538047425f104edfb
Original HTML 56b6a1db06b7c754dc67c7e05f3fc0b0fba326e6e13a2335f6e59bfbd610145a
Frozen HTML f6b087d7c655d518e39eed37ff771eba2d06ebab98842889e550baea46c758a4
Manifest e1755fc07bf4798a21bf2a35dc3095f9fdd90fe883a0b3e5a872e0a9bf18beb3
```
