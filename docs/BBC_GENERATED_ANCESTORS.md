# BBC generated pseudo-element styles, 29 December 2026

Vox still used 13.17% more median instructions than Brave's lower
median across six complete rounds. The Vox change reduced the median
by 1.28% against its control. One ownership failure invalidated the
seven-round comparison. These results are diagnostic.

## Change and focused checks

ac8d1bc72 uses the ancestor filter already populated during a top-down
style update to rule out impossible ::before and ::after candidates.
Shadow roots, hosts, slotted elements and unseeded lookups retain the
conservative check. The regression changes a parent's class and checks
both the appearance and removal of generated styles.

The staged production V compiler ran with -memory-limit 10G -cc clang
-w -enable-globals -d vox_sparse_ttf -d vox_ui2, production module paths
and -skip-running on css/pseudo_recompute_inventory_test.v. The resulting
binaries ran separately under a 3 GiB guard with default GC and with
-prealloc -gc none, each with the filter on and off. All compiler, test
and guard exits were 0.

A temporary preallocated test used a BBC .dmFbl descendant anchor rule
with a negated descendant selector and ::before. Each sample counted
100 style recomputations after warmup using processmetrics. Both runs
asserted the expected generated style and exited 0 with their guards.

| Parent class | Control instructions | Filter instructions |
|---|---|---|
| outside | 57482471, 56605114, 56913846, 56587376, 56547164 | 56135706, 56052589, 56070414, 56345005, 56024375 |
| dmFbl | 90502094, 90506913, 90610822, 90974564, 90641064 | 90853737, 91738990, 90891447, 90819564, 90981600 |

The missing-parent median fell 0.94%. The matching-parent median rose
0.31%. The two runs were sequential and isolate a single rule.

## Live proxy and screenshots

A live HTTP proxy launch on port 53066 reached BBC Home but logged 60
diagnostics including script TLS timeouts (browser and guard 0, separate
curl 28). A SOCKS diagnostic on port 1342 reported 5664 pseudo recomputes
and 5832 style computations. Its executable changed on disk during the
check, so this only motivated investigation.

The candidate ran with VOX_PROXY=socks5h://127.0.0.1:1342, fresh profile
and cache, --enable-javascript, 1024 × 768 CSS pixels at 2×, six seconds
settling, VOX_TRACE_GENERATED_ANCESTORS=1 and JSC_reportCompileTimes=true.
BBC Home reached complete with 96 headlines. JavaScriptCore initialized
and logged 807 optimization entries. The bootstrap CORS error and NGAS
timeout persist. The filter rejected 477 before and 1548 after candidates.
Browser and guard exited 0 and the executable and libraries stayed fixed.

Both guarded SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh runs
exited 1 with unchanged failures on inline-node (6106 pixels), ordered-list
(2345) and text-decorations (9976). All 11 actual PNGs matched byte for byte.

## Replay protocol

The SOCKS capture and eight-worker fetch supplied tools/page_archive.py
with 657 responses including the malformed Freight URL's 404.
tools/bbc_replay_clock.py fixed Date at 1798544245000 ms, which
[can amplify timer work](BBC_TIMER_WAKEUPS.md). Original scripts ran
over original-origin SOCKS/TLS replay with forwarding disabled. Both
engines used fresh private profiles and caches, retained OS filesystem
and shader caches, 1024 × 768 at 2× and two seconds settling.

The adoption-aware run_memory_bounded guard and tools/bbc_browser_instructions.py
shared a private PID registry. --capture-reference --repeat 1 produced
the fixed 95-headline references (Vox 16463737661, Brave
14383496795–14384359316). A separate --reference-engine vox trace
recorded 475 before and 1534 after rejections, 827 JavaScriptCore
optimization entries and 16958577442 instructions. Both drivers,
guards and all three browsers exited 0. No trace counts enter medians.

The first preflight recorded Vox 16683632261 (exit 0). The control
encoded an identical PNG at 16535625319 but exceeded the 180-second
watchdog without a verified normal exit. Driver and guard exited 1
before any rounds. A separate run kept both references, timeout and
executable unchanged. Discovery and validation passed (Vox 16838417724
and 16994032025, control 16474885059 and 17000236557, exits 0).

--repeat 7 --control-vox-app Build/v/Vox.app --expected-vox and
--expected-brave used a run_trial wrapper setting only
VOX_RETAIN_GENERATED_ANCESTOR_WALK=1 on controls. Odd rounds ran
control, Vox, Brave and even rounds reversed order. Counters cover
exclusive resource coalition creation through encoded document PNG,
including startup, native window and target setup, exited helpers and
owned services. Vox stops before writing its offscreen capture and
Brave includes CDP delivery. Later audits, teardown and external GPU
services are excluded. These counts cannot establish rendering time.

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 16537479717 | 16269215987 | 14525024695 | 14533534997 |
| 2 | 16610830328 | 16420513272 | 14674779678 | 14689842851 |
| 3 | 16517717858 | 16690195755 | 14381749467 | 14392092927 |
| 4 | 16941637050 | 16456083105 | 14496262888 | 14496775337 |
| 5 | 17092375819 | 16354699029 | 14502823108 | 14503846001 |
| 6 | 16661333238 | ownership failure | 14739522270 | 14747950456 |
| 7 | 16632643421 | 16397162473 | 14032827549 | 14044297034 |

All roots were adopted without registry errors. Peak sampled RSS was
926515200 bytes. The 18-CPU host was heavily loaded (one-minute load
117.57–150.34 during trials, 15:02–15:05 MSK). Round six reported a
private Vox helper outside its coalition, trial exit 1 with no verified
kernel exit. Driver and guard exited 1. All other 20 launches exited 0
with exact content and per-engine pixels. The two engines' references
differ by 2425820 pixels.

Complete-round medians were 16621736874.5 control, 16408837872.5 Vox
and 14499542998 Brave lower. Vox won five control pairs and regressed
1.04% in round three. The highest observed Vox / lowest Brave lower
ratio was 16690195755 / 14032827549 = 1.1894. Even these observed
counts miss both the faster-than-Brave and 10% thresholds.

## SHA-256 identities

Managed parallel -prod Vox and Brave 159.1.101.67. The benchmark
checked file identities throughout. The later fedaa7e69 change is
outside this comparison.

```
Reference Vox 81f75557822d41c3def0477066698507c40b6d27b1d1a694da09bb424e90ee4b
Vox 12e07478e979f5a7cfb1593d05f71f81022509de6614f361d33e0436c36bfaed
VoxAdblockWorker 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5
libVoxAVIF.dylib 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9
libVoxLaunch.dylib e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9
libVoxSnapshotDeflate.dylib d85c2787836c97ba7ed21d9aa474162372bbe5cf5e3cd0ec913933f539e007b8
libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650
Brave Browser Framework ebc3bdf41591312cf041591c46d6bf497395e6f6ba2fcb2b73da1959b2214220
Brave Browser d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb
Original HTML e4817fee1547bf697eeec0a1ca36923f21a338ca05b3b261d3a464c714cc03bb
manifest_sha256 5a67d4cbffd490571ee3d2bc7815f0f22b8b3ba430cd5944cfe94711b11b6431
document_sha256 878e08a123e979ea98ee08a48c21a323331b1a3621c5ced347e2fda2a5aeec59
vox PNG 8045a5b30a0da9d8bd7c477a4ac324cb64055443752470abc9b7a747df5dc3b2
brave PNG 6ef00439c122af9dc6a8a7be6f0f5e59800d70901e6f6b9804ff8d09e2dc5dda
```
