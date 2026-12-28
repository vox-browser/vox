# BBC remote SVG probes, 28 December 2026

b59135379 skips HTTP(S) layout probes for an empty response store before
parsing absolute URLs. For parsed remote URLs the loader checks the
fragmentless canonical address before constructing an image request.
Missing entries are checked again on subsequent probes. Registered
responses retain filtering, blocked-port, MIME and status checks.

## Verification

The staged V compiler used -memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -d vox_ui2 with production paths and -skip-running on
layout/remote_svg_image_test.v (default GC and -prealloc -gc none).
Both binaries ran under 3 GiB guards with default settings and
VOX_RETAIN_MISSING_SVG_REQUESTS=1. Compiler, test and guard exits were
zero. Coverage includes late registration, fragment and query handling,
relative resolution, response replacement, blocked ports and pending count.

Live https://www.bbc.com/ through VOX_PROXY=http://127.0.0.1:53164 used
private profiles and caches, --enable-javascript and six seconds settling.
Both launches reached BBC Home complete with JavaScriptCore initialized
and exited zero with guard exit zero. JSC_reportCompileTimes logged 849
and 850 optimization entries. VOX_TRACE_SVG_STORE_MISSES logged 1248
empty-store skips live. A separate replay logged 986 with 823 optimization
entries. Neither diagnostic observed a missing key in a populated store.
These probes consult registered responses without initiating network I/O.
Both live builds reported bootstrap CORS failure and NGAS timeout.
Replay reported CORS failure. Full script parity and improved live elapsed
time remain unverified.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh and guards exited
1 on both builds. All 11 actual PNGs were byte-identical across builds.
Eight passed. Upstream differences persisted for inline-node (6106 pixels),
ordered-list (2345) and text-decorations (9976).

## Scope

The live cache and eight-worker proxy prefetch supplied tools/page_archive.py
and tools/bbc_replay_clock.py with 635 responses including the malformed
Freight URL returning 404. Original-origin SOCKS/TLS replay had no forwarding,
92 headlines and author scripts enabled. Fixing Date to the HTTP response
date can [amplify timer work](BBC_TIMER_WAKEUPS.md).

Fresh launch through encoded document PNG includes startup, native target
setup, readiness and two seconds settling at 1024 × 768 CSS pixels, 2×,
the same viewport as live. Vox ends offscreen before file write. Brave
on the secondary display includes CDP delivery. Firefox includes Marionette
delivery. Fresh private profiles and browser caches retain OS caches.
Exclusive coalition counters include exited helpers and owned services.
Exited identities may be incomplete. GPU execution, outside services,
replay, subsequent audits and teardown are excluded.

tools/bbc_browser_instructions.py --timeout 180 --capture-reference
--repeat 1 established separate references. An interruption while waiting
for the production build preceded all candidate launches. --repeat 7 used
--control-vox-app Build/v/Vox.app with --expected-vox and --expected-brave
pointing to the original PNGs. A wrapper around run_trial set
VOX_RETAIN_MISSING_SVG_REQUESTS=1 only in the control environment and
restored it after each call. Diagnostic and reference counts are excluded
from medians. tools/bbc_three_browser_instructions.py --pilot-only used
the same archive without repeat pixel checks or separate Firefox kernel status.

## Launch instructions

| Round | Original probes | Vox | Brave | Firefox | Validation exits |
|---|---:|---:|---:|---:|---|
| refs | — | 16429623615 | 14615743877 | — | vox 0, brave 0 |
| diag | — | 16934773901 | — | — | vox 0 |
| 1 | 16748508527 | 16689302459 | 14238616213–14247461772 | — | control 0, vox 0, brave 0 |
| 2 | 16747750116 | 16614999058 | 14048444924–14060453141 | — | control 0, vox 0, brave 0 |
| 3 | 16796551686 | 16689954485 | 14395718150–14411151486 | — | control 0, vox 0, brave 0 |
| 4 | 16772375955 | 16765662229 | 14184108483–14192971861 | — | control 0, vox 0, brave 0 |
| 5 | 16761403163 | 16838855952 | 14281286272–14293987238 | — | control 0, vox 0, brave 0 |
| 6 | 16594339350 | 16538113954 | 14227590435–14236665457 | — | control 0, vox 0, brave 0 |
| 7 | 16934887975 | 16728474064 | 14387738449–14395796792 | — | control 0, vox 0, brave 0 |
| trio | — | unavailable | 14346738362–14353327357 | 47136727977–47155506112 | vox 1, brave 0, firefox 0 |

All 21 measured launches passed content checks, matched their respective
reference PNGs and exited zero. Only controls set the retention switch.
The references differed by 2443877 pixels across browsers. Vox used
fewer instructions in six rounds and 77452789 more in round five.
The median paired change was −59206068. The candidate median 16689954485
was 0.43% below control 16761403163. The small difference under heavy
contention does not establish a repeatable elapsed time improvement.

Vox exceeded the Brave median lower bound 14238616213 by 17.22%.
Maximum Vox over minimum Brave lower was 1.1986. The 10% gate failed
(168388559520 > 126436004316). Benchmark and guard exited 1.

The separate pilot failed because a private Vox helper was outside
the resource coalition (cleanup kernel status 15). Firefox passed its
content audit, but there is no valid three-way comparison. Other available
kernel statuses were zero. No failed attempt was repeated.

Runtime discovery and validation exited zero with Vox / control counts
16756639181 / 17157205467 and 16566266060 / 16855132420 respectively.
All launches used shared publication leases. Replay used matching private
registry paths for the driver and 12 GiB memory guard. Adoption errors
were null. The 18-CPU host was heavily contended. Times are MSK and loads
are one-minute averages sampled around launches.

| Job | Time | Load | Adopted PIDs | Peak RSS bytes | Driver and guard exit |
|---|---|---|---:|---:|---:|
| refs | 09:30:19–09:30:33 | 91.19–93.21 | 8 | 824868864 | 0 |
| diag | 09:40:33–09:40:38 | 107.20–108.96 | 2 | 668401664 | 0 |
| pairs | 09:41:52–09:46:47 | 110.25–138.10 | 78 | 886849536 | 1 |
| trio | 09:47:10–09:47:46 | 126.27–132.30 | 19 | 2439348224 | 1 |

## Identities

Vox 0.1.9 used -prod -parallel-cc with 33 C units for both builds.
Brave was 159.1.101.67 and Firefox 162.0.2. Dirty shared inputs included
other work between reference and candidate. The first two fields for
each build are input and verified HEAD. Both matched Vox arms ran the same
candidate executable and libraries. Remaining values are SHA-256.

```
refs 48ce2385d02a4acacc3e6c6ae4aa4e1a909d8e83 48ce2385d02a4acacc3e6c6ae4aa4e1a909d8e83
inputs 9ddeb31b9d2aec54f80d4b2f20f2b5c8d1cfa7fc1fd87137750d4284eec58062
Vox 4085de2b929bbd65f98ae5642df568bd8801b22fef6caa2ba2a2efdfe9609a19
pairs b591353797dac46c5963b88ec9a3b3185df1edcf 0559df48d3d862f5ab29821b6c0f2e48a67fc7a0
inputs b7f70ee4610b67bee9e77ca13173f5ccb2692b4a0bf8c41ae25e57db0fa3313c
Vox 6f600e321121821ce361320d2f3986fef44285fd6047a71410bc3a71bbd514e6
compiler 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5
source ae218757069f7be8d2da93f960e189766910055abc8cb0c82a3e304ac4e32ae1
document b8a1aa3e72a2e244afe7b9a6193ca301b8f9ddcd81cd0b5c98c75850b5af08fc
full/manifest.json fb21d6fa5995587a041d3c12b0ebd423e24b831886c1781c1a9471406eb7720d
refs/pair-1-vox/document.png 81c0ef1f68d44721ed5b3c221d51060261d9cfbcdcbd1b54a298ad1a209ea4ba
refs/pair-1-brave/document.png 2a5ca4bc7d8ea2930bf5b55159632e024970bffa2e1fa6c4f17e3c400f3be0fd
pairs/inputs.json f40b83c4d5713b9505ca8c1e1ff3dba44d773c72be4fe40caba4212d9cf2d917
pairs/pairs.json c9419c34bc134d877fac60c7c697c1d3a1cd83bfd4b4cf7704449dcfa35e6b83
pairs/runtime-libraries.json 3fece954e90437dbdc767c3619493ce1103316325aabe578c37690f5f8ac9e02
trio/inputs.json f442ef8fb18d04a264f950a235c0985d6642cee6ca140e554141980b695d83c3
Brave Browser d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb
VoxAdblockWorker 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5
libVoxAVIF.dylib 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9
libVoxLaunch.dylib e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9
libVoxSnapshotDeflate.dylib a109c1b4e737db66e48ca1c247177a1f7bab7e973a387bd82b33cc93133bb6ac
libjs-bulk-runner 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650
firefox 4bc47f7801ecdc1052691f00c2f7a60d960fb299d727e9570e16a9e5d87cbbce
```
