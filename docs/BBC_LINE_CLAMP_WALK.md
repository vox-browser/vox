# BBC layout and attribute checks, 29 December 2026

Vox used 12.15% more median launch instructions than Brave's lower
median. The combined optimizations had no demonstrated page-level
benefit. The [completed comparison](#completed-run-at-ba149bdfe)
covers the proxy replay through PNG encoding.

## Layout change

03efd30d5 checks the occupied slots in the layout pass's used-value
pages before walking the tree to apply line-clamp clips. The walk
still runs for a clamp point, invisible content or any existing clip
that may need resetting. The extra scan can add work on a page that
has clamps. ff1af3172 separately filters impossible attribute name
matches. See [attribute microbenchmarks](BBC_SNAPSHOT_LIMIT.md).

The guarded staged V compiler used -memory-limit 10G -cc clang -w
-enable-globals -d vox_sparse_ttf -d vox_ui2 -skip-running and the
production module paths. With both default GC and -prealloc -gc none,
layout/line_clamp_edge_test.v passed with and without
VOX_RETAIN_LINE_CLAMP_WALK=1. Compiler, test and guard exits were 0.
Coverage includes sparse pages, hidden boxes and clearing an old clip
without copying borrowed line boxes. The 3 GiB runtime guard also ran
layout/line_clamp_float_clip_test.v. Both compiles passed, but all four
runs and their guards exited 1 at line 36. Hit testing returned the
float at (25, 50). A trace confirmed the original traversal ran on this
fixture. That hit-testing issue remains open.

## Isolated layout

A temporary preallocated layout test parsed the original proxy HTML
(SHA-256 a9a172b079a5fca2cda06b0ca1fc93b28be747a6b13dfdf462463b1b203233d0)
without running scripts, laid it out at 1024 × 768 and checked the same
185-page state ten times per sample. No clamp was needed. Alternating
direct tree traversal with the new check in one process gave the following
process instruction counts. Compilation, test and guard exits were 0.

| Round | Tree | Page scan |
|---|---:|---:|
| 1 | 69065575 | 1662363 |
| 2 | 68993122 | 1662363 |
| 3 | 69036110 | 1662351 |
| 4 | 69028798 | 1662351 |
| 5 | 69053546 | 1681426 |
| 6 | 68889328 | 1662363 |
| 7 | 68893826 | 1692990 |

The median fell 97.59% from 69028798 to 1662363. This isolates one
layout pass and cannot establish a whole-browser improvement.

## Live and screenshot verification

Three guarded live attempts through HTTP proxy 127.0.0.1:50080 produced
navigation errors despite zero process exits. A tunnel failure interrupted
prefetch (exit 1). Supplemental fetching logged failed requests despite
exit 0. The saved SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh
runs and guards exited 1. The 11 actual PNGs were byte-identical before
and after. Upstream differences persisted on inline-node (6106 pixels),
ordered-list (2345) and text-decorations (9976). The parallel production
executables were 6f600e321121821ce361320d2f3986fef44285fd6047a71410bc3a71bbd514e6
and b6dc1e612b8ac841e1f4ac7249cf73f7d713e7d01d1a0bb9916e67165c94ad22.

After resumption the current parallel -prod bundle at 2fa151d6c
reached BBC Home complete through http://127.0.0.1:53066 with an empty
private profile and cache. The 1024 × 768 document at 2× settled for six
seconds with --enable-javascript. JavaScriptCore initialized, logged 816
optimization entries and reported the bootstrap CORS failure and NGAS
timeout. The launch and guard exited 0. VOX_TRACE_LINE_CLAMP_WALK
reported five skipped walks. VOX_TRACE_ATTRIBUTE_REJECTIONS logged
272289 rejected names. Tracing excludes this launch from performance
results.

## Rejected preparations

The 777-response archive assembled from the earlier HTML and resumed
fetch missed dynamically requested scripts. Its reference attempt failed
Vox ownership verification and Brave timed out. No usable counts.
Adding 23 live cache responses gave 800 responses. Both engines removed
the same first live headline (114 of 115 remained), so both references
failed the source inventory check. Vox recorded 27031110326 instructions
and Brave 18391286359–18402331149. Both processes exited 0. Both
reference drivers and guards exited 1. No acceptance trials ran on
either archive. The current HTML had 96 headlines, matching the live
capture. Its initial prefetch stopped on a reset image connection (exit 1).

## Matched browser protocol

The current 96-headline response, live private cache and eight-worker
prefetch supplied tools/page_archive.py. The successful resume reused
already downloaded images at identical URLs. tools/bbc_replay_clock.py
fixed Date to the HTTP response time. [This can amplify timer work](BBC_TIMER_WAKEUPS.md).
The archive held 665 responses including the malformed Freight URL's 404.
The reference replay lacked site.webmanifest and blocked external Brave
service connections. The original scripts ran over original-origin
SOCKS/TLS replay with no forwarding.

tools/bbc_browser_instructions.py --capture-reference --repeat 1 used
the original Vox behavior and Brave 159.1.101.67. Both references passed
(17110519379 and 14967587356–14980832746). A separate --reference-engine
vox diagnostic logged 172473 rejected names, six skipped walks and 867
JavaScriptCore optimization entries (26412256210 instructions). Both
drivers, guards and all three launches exited 0. These counts are excluded
from medians. The adoption-aware memory guard ran --repeat 7 with
--control-vox-app Build/v/Vox.app, --expected-vox and --expected-brave
using those unchanged PNGs. A run_trial wrapper set VOX_SCAN_ALL_ATTRIBUTE_NAMES=1
and VOX_RETAIN_LINE_CLAMP_WALK=1 for controls only, restoring the environment
on return. This measures the combined changes. Bookkeeping for attribute
insertion remains enabled in both paths.

Fresh launch through encoded document PNG includes startup, native target
setup, readiness and two seconds settling at 1024 × 768 CSS pixels, 2×.
Vox ends offscreen before file write. Brave includes CDP delivery on the
test display. Fresh private profiles and browser caches retain OS caches.
Exclusive coalitions include exited helpers and allowed owned services.
Individual exited identities can be incomplete. GPU execution, outside
services, replay, subsequent audits and teardown are excluded. Order was
control, Vox, Brave in odd rounds and reversed in even rounds.

The sealed 665-response archive included one malformed Freight font
URL returning 404. The original reference
PNGs remained fixed for both builds.

### Interrupted run at 2fa151d6c

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 17104226439 | 16333797577 | 14425873761 | 14431446242 |
| 2 | 16212699650 | 17105632520 | 14344775826 | 14352822584 |
| 3 | 16919619707 | 16892241226 | 14323950005 | 14334730797 |
| 4 | 17235966627 | 16516354904 | 14423429106 | 14434101959 |
| 5 | watchdog | 16525367712 | 14541187855 | 14541620363 |
| 6 | unrun | 16444141857 | 14604004442 | 14609254220 |

Control five hit the browser exit watchdog (validation 1, no kernel
exit or count). The other launches returned 0 and passed their checks,
but the post-launch hash check for Vox six detected a new executable.
The driver and guard exited 1. Adoption reported no errors (70 PIDs,
867319808 bytes peak sampled RSS). No round seven. The whole group is
excluded from acceptance. The newly published executable began its own
series using the original archive and references.

### Completed run at ba149bdfe

A separate diagnostic on the new production build logged six skipped
walks and 172752 name rejections, with 866 JavaScriptCore optimization
entries and 26690971430 instructions. Browser, driver and guard exited 0.
Tracing was disabled for all measured launches.

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 16543527067 | 16968756731 | 14843336632 | 14844523281 |
| 2 | 16491318962 | 16485297322 | 14723053734 | 14732027665 |
| 3 | 16494789561 | 16540148056 | 14793004717 | 14802674760 |
| 4 | 16487336731 | 16300408059 | 14676534643 | 14688822636 |
| 5 | 16606263763 | 16717285599 | 14674107296 | 14689270335 |
| 6 | 16506160183 | 16512120080 | 14790015808 | 14795854589 |
| 7 | 16513761031 | 16377750794 | 14665160210 | 14678237665 |
| Median | 16506160183 | 16512120080 | 14723053734 | 14732027665 |

All 21 kernel and validation exits were 0. Content, reference pixels
and ownership passed. The two engines' references differ by 2426310
pixels. The guard adopted all roots among 79 PIDs with no errors and
913178624 bytes peak sampled RSS. On 18 CPUs, one-minute load ranged
from 112.52 to 147.91 between 14:05:31 and 14:09:13 MSK.

Vox won rounds 2, 4 and 7 against the control and regressed in the
other four. The median paired change was +5959897 instructions.
The median rose 0.036%. This small change under contention is
inconclusive. Even the lowest Vox count exceeded the largest Brave
upper bound. The worst ratio was 1.1571. The 10% gate failed
(169687567310 > 131986441890), so driver and guard exited 1.
These results do not establish elapsed rendering time or live speed.

## SHA-256 identities

| Input | Digest |
|---|---|
| Vox 2fa151d6c | 1a1a6b9ad7ff45cd37a6f5b7dc3ff3590d2e7b77500541ab7620b8186402ccb5 |
| Vox ba149bdfe | 041d8c35b0b5804159f6e90a81a6f7b67083c7228f1f578e241eadfc14ef12fa |
| Adblock worker | 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5 |
| AVIF | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| Launch | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| Snapshot deflate | d85c2787836c97ba7ed21d9aa474162372bbe5cf5e3cd0ec913933f539e007b8 |
| LibJS bulk runner | 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650 |
| Brave | d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb |
| Brave framework | ebc3bdf41591312cf041591c46d6bf497395e6f6ba2fcb2b73da1959b2214220 |
| HTML | 6aa843cc4004608d66cacca485abac54894ebad951fa02b528a4836e775df913 |
| Replay HTML | 302c4d11a19b7e2ace8131ab8cf4db386764631cb25db789dff12806dea8fea6 |
| Manifest | a40c0a3302cf0b410de0c44a89d32ebfcedd75fe76ac5e168ae236a2a4b992cb |
| Vox PNG | a46ffaaaa104b66b5f3a8d459f341dc7658141fecacc07f77ca4b182319b0e97 |
| Brave PNG | 129d7648ab72aafacb31b893b2b964d475918aa6f0a0c4737c83e03088c31d74 |
| Pixel diff | d9341be4e660cd1ebfa3c9810f228552187e74a5921b8b1eeccde2985e63b448 |
| Driver | eff8516c9da743095967ceb63ad2f5b3ec9efc4f151f2d41a6eea6cf0d0e784d |
