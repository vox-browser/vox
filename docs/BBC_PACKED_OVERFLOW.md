# BBC scrollable overflow, 29 December 2026

Skipping duplicate unions reduced the isolated overflow pass by 4.23%.
The full proxy replay showed no reliable improvement. Across five
matched Vox pairs the candidate median rose 0.35%. Vox used 8.17% more
median instructions than Brave's lower median across available counts.
Five trial failures invalidate acceptance.

## Overflow changes

6393cd4a6 collects boxes in preorder while counting the children of each
containing block. A reverse fill converts cumulative counts into ordered
ranges in one array. Subtree passes and outlying indices retain the
sparse map. The extra preorder storage replaces a second tree traversal.
a98b5aeba borrows each box's used values for this synchronous pass so
a child already measured recursively can be skipped. 625ba8ade still
measures the child, then omits a second transform and union if the
result exactly equals its border rectangle. This leaves both clipping
and axis reachability rules intact.

The staged production V compiler ran with -memory-limit 10G -cc clang
-w -enable-globals -d vox_sparse_ttf -d vox_ui2, production module paths
and -skip-running on layout/overflow_alignment_test.v. All three revisions
ran separately with default GC and -prealloc -gc none under the 3 GiB
runtime guard. The first two tested the packed and separate groups.
The last tested the duplicate-union shortcut enabled and disabled.
All compiler, test and guard exits were 0. Coverage includes interleaved
groups, sparse indices, preserved child order, containment, margins,
padding and translated children with and without extra descendant extent.

## Isolated overflow measurement

A temporary preallocated layout test parsed the original BBC HTML from
the proxy without executing scripts and laid it out at 1024 × 768. Each
sample cleared prior overflow outside the interval, used processmetrics
to count one measure_document_scrollable_overflow call and checked the
root rectangle against the initial layout. Each candidate ran before
its control in separate processes. Compilers, tests and guards exited 0.

The first packed pass increased median instructions by 0.93%. Skipping
previously measured entries brought the difference to a 0.15% reduction.
With that version held fixed, avoiding duplicate rectangle unions saved
4.23%. These sequential diagnostics do not establish page-level gains.

| Pass | Original A | Packed | Original B | Packed with records | Repeated unions | Skip identical |
|---|---:|---:|---:|---:|---:|---:|
| 1 | 34713590 | 35052971 | 34819392 | 34896427 | 34722566 | 33110425 |
| 2 | 34719128 | 35155069 | 34771028 | 34573772 | 35314268 | 33103454 |
| 3 | 34750609 | 35017243 | 34813589 | 34877288 | 34977902 | 33140735 |
| 4 | 34729999 | 35074291 | 34845186 | 34659085 | 34565153 | 33112883 |
| 5 | 34726043 | 35043415 | 34759114 | 34845692 | 34542929 | 33103250 |
| 6 | 34740604 | 35044865 | 34739288 | 34753940 | 34542592 | 33109398 |
| 7 | 34741617 | 35102268 | 34807203 | 34670525 | 34570194 | 33103282 |

## Live and replay protocol

Fresh launches through socks5h://127.0.0.1:1342 used --enable-javascript,
empty private profiles and caches, 1024 × 768 CSS pixels at 2× and six
seconds settling. Baseline, first packed and final launches reached BBC
Home complete with 95, 94 and 93 headlines and 854, 812 and 805
JavaScriptCore optimization entries respectively. All reported bootstrap
CORS failure and NGAS timeout. All launches and guards exited 0. The first
candidate packed 16 passes. The final candidate packed 15 and skipped
27087 duplicate unions. Live content changed so these instrumented
runs only check behavior.

An eight-worker fetch and live cache URLs fed tools/page_archive.py
through the same proxy. The 659 responses include a 404 for the malformed
Freight URL. tools/bbc_replay_clock.py fixed Date at 1798553836000 ms
[which can amplify timer work](BBC_TIMER_WAKEUPS.md). The 95-headline
replay ran original author scripts at original origins via SOCKS/TLS
without forwarding. Fresh processes, private empty profiles and caches,
the same viewport and scale, and two seconds settling were used throughout.
OS file and shader caches remained.

The adoption-aware run_memory_bounded guard ran tools/bbc_browser_instructions.py
--capture-reference --repeat 1 with the baseline and Brave 159.1.101.67.
Both passed (16219555659 and 14602066033–14614341094, launches, driver
and guard 0). --expected-vox and --expected-brave retained those PNGs.

Exclusive resource coalition counters include startup, window and target
setup, exited helpers and owned services through encoded document PNG.
Vox stops before file write. Brave includes CDP delivery. Later audits,
teardown, GPU execution and outside services are excluded. The scope
does not establish elapsed rendering time.

## First packed build

Vox 6617b4b05e80fe50e7c88a85a2be597cd6ab6b7fe5bd203bbea5ee1e119d855f
ran a separate --reference-engine vox trace with 10 packed passes and 824
JavaScriptCore optimization entries (16016223045, all exits 0). Discovery
recorded 15876138555 for Vox. Control discovery rejected an outside
Vox process (PID 29955) during ownership verification before round one.
Control trial, driver and guard exited 1 without a verified control count.
No measurements from this version enter the final medians.

## Final build

The managed parallel -prod build verified at 625ba8ade included
concurrent working-tree changes. Its build input SHA-256 was
215dfc180da53b62922a6f374a1ebeb656e9fafe25a3d52ba64b0f85fe40f0c8.
All three SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh
runs and guards exited 1. All 11 actual PNGs matched byte for byte
between baseline, first packed and final. Existing upstream failures
were inline-node (6106 pixels), ordered-list (2345) and text-decorations
(9976). These checks do not imply upstream pixel parity.

The first final-build trace failed ownership while concurrent blur
screenshot processes from parent 80285 exited during inspection (trial,
driver and guard 1, no verified count). Once that job ended, the same
diagnostic logged nine packed passes, 16529 duplicate unions avoided
and 822 JavaScriptCore optimization entries. The bootstrap CORS error
remained. The PNG matched the original Vox reference exactly
(16892540923 instructions, all exits 0).

Uninstrumented --repeat 7 --control-vox-app Build/v/Vox.app used
one executable. A run_trial wrapper set VOX_SEPARATE_OVERFLOW_GROUPS=1
and VOX_REPEAT_OVERFLOW_UNIONS=1 only for controls. Odd rounds ran
control, Vox, Brave and even rounds reversed order. The comparison
measures the combined changes. Tracing was confined to diagnostics.

Discovery and validation passed (Vox 16018636442 and 15868634579,
control 15802511178 and 15889901353, exits 0). File identities stayed
fixed. The guard adopted all recorded browser roots without a registry
error. Sampled peak RSS was 932888576 bytes. The 18-CPU host had
one-minute load 90.62–127.34 during trials at 17:47–17:49 MSK.

Brave rounds three and four each differed from their reference by 71389
pixels (browser exits 0, trial exits 1). Control six and both Vox
configurations in seven failed ownership when concurrent blur screenshot
processes disappeared during verification. Those trials exited 1 with
no verified normal browser exit or count. All other launches passed
content and per-engine pixel checks with exit 0. The two engines'
references differed by 2421993 pixels. Driver and guard exited 1.

Vox used fewer instructions in rounds one, two and four and more in
three and five. Matched medians were 15792702170 candidate and
15737470743 control. Including the unpaired sixth candidate and
all seven Brave counts, medians were 15755667125 and 14566133697
respectively. Highest observed Vox / lowest Brave lower was
15889113524 / 14352467914 = 1.1071. Neither parity nor the 0.90
threshold was met. Contention and mixed pairs limit attribution.

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15822030480 | 15792702170 | 14686915033 | 14689837772 |
| 2 | 15737470743 | 15604598323 | 14482722418 | 14496377235 |
| 3 | 15737690655 | 15889113524 | 14352467914 | 14357867485 |
| 4 | 15725442318 | 15676409642 | 14623025820 | 14637913010 |
| 5 | 15735802304 | 15875204544 | 14522345203 | 14522764661 |
| 6 | unavailable | 15718632080 | 14566133697 | 14579814062 |
| 7 | unavailable | unavailable | 14643832230 | 14653507911 |

## SHA-256 identities

```
live Vox 668e50f6880a5e50a632452580712a60ba134f9cc24afe73fd4922a042cbe05e
refs Vox 668e50f6880a5e50a632452580712a60ba134f9cc24afe73fd4922a042cbe05e
rounds Vox e7688cd23d2884e9543ec0b2c9fec4ab9056f558bb98f7c29e3a864b93bf604c
rounds VoxAdblockWorker 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5
rounds libVoxAVIF.dylib 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9
rounds libVoxLaunch.dylib e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9
rounds libVoxSnapshotDeflate.dylib d85c2787836c97ba7ed21d9aa474162372bbe5cf5e3cd0ec913933f539e007b8
rounds libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650
Brave Browser Framework ebc3bdf41591312cf041591c46d6bf497395e6f6ba2fcb2b73da1959b2214220
Brave Browser d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb
vox PNG d7e3b081b7d6d5a5bc44d9162ee7b9b3530774dab549ac3995cbfe7e7b6759e9
brave PNG 668c028e89876c05964617c589b38b9af91024bdb932155673183e627a1d425c
Original HTML dd35c93f12a0d80e4753e5a875ac3a8319583ca73a0b4062d69bd3afef28dfa4
Frozen HTML dfcb5e008e4cdc55c012039c787c860ac597ab2689b5339c9796a2e64b91c21a
Manifest ac0848820fdba58c8ceca4818e3ad105c65edadc590ff5d588c351f05dbdc9f4
```
