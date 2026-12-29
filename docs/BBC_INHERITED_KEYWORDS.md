# BBC inherited CSS keyword checks, 29 December 2026

The compact cache reduced instructions by 29.38% in a focused restore
test. The full proxy replay showed no reliable page-level gain. Across
six matched Vox pairs the median increased 0.33%. The observed candidate
median was 12.25% above Brave's lower median. The comparison failed
validation and cannot establish a browser speed or rendering time gain.

## Implementation

5721ff997 stores inherited keyword inputs as a wrapper, property index
and frozen keyword enum. The cache verifies the original typed payload
on every hit. A distinct current wrapper must also match the saved
type and value. This preserves mutation and collision checks while
avoiding a general snapshot per inherited keyword. Other payloads and
explicit non-inherited dependencies keep the existing representation.
VOX_GENERAL_PARENT_KEYWORDS=1 restores the general representation.

The staged production V compiler used -memory-limit 10G -cc clang -w
-enable-globals -d vox_sparse_ttf -d vox_ui2 with production module paths
and -skip-running on css/computed_longhand_reuse_test.v. The resulting
tests ran separately under a 3 GiB guard with default GC and -prealloc
-gc none, each with tracing and the general control separately. Compilers,
tests and guards exited 0. Tests cover payload mutation, type changes,
missing handles, hash collisions and comparison with uncached styles.

## Proxy and rejected preparation

The live baseline used VOX_PROXY=socks5h://127.0.0.1:1342 with
--enable-javascript, a private empty profile and cache, 1024 × 768 CSS
pixels at 2× and six seconds settling. BBC Home reached complete with
96 headlines but logged 11 diagnostics including TLS timeouts on scripts,
bootstrap CORS failure and NGAS timeout. JavaScriptCore logged 101
optimization entries. VOX_LONGHAND_INPUT_CHECK_DIAGNOSTICS=1 reported
285402 checks with identical wrappers. Launch and guard exited 0.

The first eight-worker proxy fetch and tools/page_archive.py sealed 644
responses. Dynamic scripts were missing. Both engines failed the source
headline audit (Vox 12402399793, Brave 12963726835–12967095635, browser
exits 0, trial, driver and guard exits 1). A supplemental URL extraction
failed on a non-request log entry, and a reference command exited before
launch for lack of an archive (both jobs and guards 1). Filtering the
log for missing BBC static resources added 13 responses. No original
HTML, headline requirements or pixel tolerances changed.

## Measurement

The 657-response archive includes the malformed Freight font URL's 404.
tools/bbc_replay_clock.py froze Date at the HTTP response time
[which can amplify timer work](BBC_TIMER_WAKEUPS.md). Both browsers
ran original scripts at original origins over SOCKS/TLS replay without
forwarding. Fresh processes, private empty profiles and caches, 1024 × 768
CSS pixels at 2× and two seconds settling were used throughout. OS file
and shader caches were retained.

tools/bbc_browser_instructions.py --capture-reference --repeat 1 passed
for Vox (15450778780) and Brave (14358843556–14368375878). Browsers,
driver and adoption-aware memory guard exited 0. The unchanged PNGs
supplied --expected-vox and --expected-brave for --repeat 7 with
--control-vox-app Build/v/Vox.app. A run_trial wrapper set the general
override only on controls. Odd rounds ran control, Vox and Brave. Even
rounds reversed that order. The uninstrumented Vox variants shared one
managed parallel -prod executable.

Exclusive resource coalition counters include startup, target and native
window setup, exited helpers and owned services through document PNG
encoding. Vox stops before file write. Brave includes CDP delivery.
Later audits, teardown, external GPU work and outside services are excluded.

## Isolated longhand restore

A temporary -prealloc -gc none test used the existing styled div/span
fixture, a 70px width and a warmed key. Each process ran seven samples
of 500 successful restores with processmetrics instruction snapshots.
The compact run preceded the general run. Compilation, tests and guards
exited 0. Median instructions fell 29.38% from 21115712 to 14911425.
This measures cache hits in isolation.

| Sample | General | Compact |
|---|---:|---:|
| 1 | 21115712 | 14860966 |
| 2 | 21140244 | 14938099 |
| 3 | 21139593 | 14882985 |
| 4 | 21081856 | 15012791 |
| 5 | 21088446 | 14902572 |
| 6 | 21120270 | 14911425 |
| 7 | 21047397 | 15089988 |

## Production diagnostics

The 657-response diagnostic used the published Vox executable
3f6805c06af259d89469e5e0a425215133ffcecabbec97c1345ad909e94157d2.
Its working-tree build at d6cb7be79 had the same verified input digest
b6cdc46dda4a4786fcea6088e720e3419e7c0fb3b2d97ceb31e5c4f9c443c211
as the build started at 5721ff997. The latter was superseded, and a
subsequent attempt rejected a changed Metal blur source.

The same live launch settings with VOX_TRACE_PARENT_KEYWORDS=1 and
JSC_reportCompileTimes=true reached BBC Home complete with 95 headlines,
861 JavaScriptCore optimization entries and 317762 keyword checks in
4234 batches. Bootstrap CORS failure and NGAS timeout persisted. Browser
and guard exited 0. The live content and script availability differed
from the baseline. Both SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh
runs and guards exited 1 with unchanged upstream failures on inline-node
(6106 pixels), ordered-list (2345) and text-decorations (9976). All 11
actual PNGs matched the baseline byte for byte.

The replay diagnostic matched the earlier PNG, logged 305162 keyword
checks in 4066 batches and 755 JavaScriptCore optimization entries
(16026032436 instructions, launch, driver and guard 0). Three additional
dynamic script requests returned 404. The shared executable changed
during uninstrumented preflight. Discovery and validation recorded
15671907043 and 15571885314 for Vox and 15519579107 and 15586891209
for control with exact pixels. The driver rejected the identity change
before round one (driver and guard 1, outer hash check 4). No credit.

## 660-response replay

The three missing scripts were fetched through the same SOCKS proxy.
The sealed fixture retained the same HTML and clock. New references
were captured on the published replacement with the original general
format for Vox. No counts from the other archives enter these medians.

The published build at c48643e10 included concurrent working-tree
changes. Both settings used the same executable with verified input
digest b51e5fda1a140e2f5d35507ebe25164da32c522b8213c5846966c83f5b0b424d.
The 95-headline references passed with Vox 16507265732 and Brave
14923408762–14926193725 (launches, guard and driver 0). A separate
--reference-engine vox trace logged 151080 keyword checks in 2013
batches and 31 JavaScriptCore optimization entries before a helper
ownership failure. Trial, driver and guard exited 1 without a verified
kernel exit or count. The initial measured Vox audit reported the
bootstrap CORS failure and initialized JavaScriptCore.

Uninstrumented discovery and validation passed with Vox 16498804659
and 16495929577, control 16567532305 and 16499047706. Seven rounds
used the protocol above, with the unchanged 660-response references.

On the 18-CPU machine, one-minute load ranged from 72.70 to 133.79
during measurements at 16:17–16:20 MSK. The shared PID registry and
run_memory_bounded recorded all browser roots without adoption errors,
peak sampled RSS 865320960 bytes. The executable and library hashes
stayed fixed throughout this run.

All seven Brave 159.1.101.67 processes exited normally and passed
content checks but differed from their fixed reference by 14622 pixels
each. Every Brave trial therefore exited 1. The two engines' reference
PNGs differed by 2408408 pixels. In round five a private Vox helper
was outside the coalition (trial 1, no verified normal exit or count).
All other 13 Vox launches passed content, pixel and ownership checks
and exited 0. Driver and guard exited 1.

Matched medians were 16343880891 control and 16398303276 candidate.
Vox saved instructions in rounds one and seven and used more in two,
three, four and six. The large round-seven control and high host load
complicate attribution. The isolated result supports retaining the
change for cache restores. Across all available counts Brave's lower
median was 14608335164. Highest observed Vox / lowest Brave lower
was 16476759264 / 14472878288 = 1.1385. Both parity and 0.90 remain
out of reach on this run.

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 16464567436 | 16421883532 | 14660560244 | 14669894659 |
| 2 | 16265842695 | 16372159652 | 14526669815 | 14546731126 |
| 3 | 16214777707 | 16476759264 | 14658917919 | 14671017976 |
| 4 | 16312688286 | 16344602303 | 14472878288 | 14488329314 |
| 5 | 16389543534 | ownership failure | 14632137029 | 14639403247 |
| 6 | 16375073496 | 16403882823 | 14608335164 | 14626041579 |
| 7 | 17129000671 | 16392723729 | 14573579589 | 14577665729 |

## SHA-256 identities

```
live Vox 75ced3e2b339425f460d6ee87b0fd5abf61e7b20131a1c0f226644b3846aba92
fixed Vox 0c1bf36cc22a71b280dbc194d03226ef0d4ce5a8bb09ab85415c4ef5012a8e56
rounds Vox 0c1bf36cc22a71b280dbc194d03226ef0d4ce5a8bb09ab85415c4ef5012a8e56
rounds VoxAdblockWorker 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5
rounds libVoxAVIF.dylib 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9
rounds libVoxLaunch.dylib e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9
rounds libVoxSnapshotDeflate.dylib d85c2787836c97ba7ed21d9aa474162372bbe5cf5e3cd0ec913933f539e007b8
rounds libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650
Brave Browser Framework ebc3bdf41591312cf041591c46d6bf497395e6f6ba2fcb2b73da1959b2214220
Brave Browser d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb
vox PNG 75964333d34a18536cf86a86ea951a89d8abb8173896a566418f825999ddc5f0
brave PNG 93e6e0a1b204ae1a86e514322b69df201bf28db8e9b883ec583c963d1531d98d
Original HTML bef258a0881139b53760dbf22d8cfe179b75933ee1b0bf1feae65698dabc85fc
Frozen HTML 213e4c2a447bae4041906f6b8975d4f0516037401786b6afd00ae8c499956963
Manifest fefc44a7de0b93d85c3d21717cce02503fad18f96a037c82adfb54cb14d088af
```
