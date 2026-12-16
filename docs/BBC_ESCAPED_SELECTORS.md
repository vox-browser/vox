# BBC escaped selectors, 15 December 2026

Commit 52920f772 decodes a single layer of escaped quotes and backslashes
in the selector of an ordered ASCII DOM query. The ordinary path runs
first. Pending snapshots, control escapes, Unicode and malformed inputs
still use the general decoder. VOX_GENERAL_ESCAPED_SELECTORS=1 selects
the previous path. A six-second live proxy trace counted 267 appendNode
calls, which carry nested JSON in this field.

## Focused verification

The staged compiler used production paths and
`-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf -d vox_ui2 -skip-running`.
browserjs/querywire/compact_envelope_test.v passed with default GC and
-prealloc -gc none. Tests compare against json2, overwrite input bytes
and cover truncation and unsupported escapes. The new nested selector
test in compact/query_request_test.v passed with -prealloc -gc none
with and without pending writes. Both modes ran for each test. All
compiler, test, probe and associated guard exits were zero. Compilers
and browsers used the 12 GiB guard and focused executions 3 GiB.

A temporary preallocated probe without -prod warmed each input and
decoded it 5000 times, retiring each workspace and checking the total
selector length. Calling-thread instructions in execution order follow.

| Input | General | Direct | Direct | General |
|---|---:|---:|---:|---:|
| appendNode | 250201027 | 66410976 | 66565442 | 250308124 |
| matches with quoted title | 214020331 | 46239856 | 46433750 | 214277024 |
| childNodes | 15697722 | 15679611 | 15686162 | 16014055 |

## Launch through encoded document PNG

HTTP proxy 127.0.0.1:52610 supplied https://www.bbc.com/ through a
private cache and eight-worker prefetch. After 48 curl errors during
prefetch, tools/page_archive.py sealed 581 HTTP 200 responses and one
malformed Freight font URL returning 404. tools/bbc_replay_clock.py
fixed Date, [amplifying timer work](BBC_TIMER_WAKEUPS.md).
Original scripts ran through original-origin SOCKS/TLS replay without
forwarding. Each launch used a fresh process, private profile and cache,
1024×768 CSS pixels at 2× and two seconds to settle. OS filesystem and
shader caches remained. Vox ran offscreen and Brave used secondary
display placement.

Exclusive coalition counters include startup, window or target setup,
readiness polls, owned services, exited helpers and PNG encoding.
Individual exited identities are unavailable. Vox stops before disk
write, Brave includes CDP delivery and Firefox brackets WebDriver
delivery. Post-capture audits, teardown, replay server, outside services
and GPU execution are excluded.

tools/bbc_three_browser_instructions.py --pilot-only measured Vox 0.1.9
at 16121243745, Brave 158.1.100.62 at 14798968631–14820273990 and
Firefox 162.0 at 51155029738–51155404682. All returned 87 headlines
and body text SHA-256
d98ab7468a432dd69eca91387e0213aea1c97a1f088b965b88b37fa0550ce6e0.
Vox had three visible decoded images and each peer two. These single
launches supplied fixed per-engine references. Firefox was pilot only.

Both production builds used -prod -parallel-cc with 33 units. The
matched build began on dirty d01657387 and verified at 52920f772
with identical build input hashes. A separate --capture-reference
diagnostic with VOX_TRACE_ESCAPED_SELECTORS=1 logged 551 direct decodes
including 267 appendNode, 66 documentCreateElementNS and 57 nativeAttribute.
JavaScriptCore initialized. The trace recorded 6005 JavaScript execution
and binding stages. The audit reported a CORS failure for
dotcom-bootstrap.js. Full script parity is unverified.

tools/bbc_browser_instructions.py ran with --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app, both pilot PNGs and a wrapper
setting VOX_GENERAL_ESCAPED_SELECTORS=1 only for control. Both drivers
shared their private PID registries with run_memory_bounded.

| Round | General | Direct | Brave | Direct minus general |
|---|---:|---:|---:|---:|
| 1 | 17305432053 | 16021601437 | 14885902590–14887858931 | -1283830616 |
| 2 | 16294302358 | 16200851602 | 14659884873–14685677083 | -93450756 |
| 3 | 16242221918 | 16035053345 | 14533827209–14540788184 | -207168573 |
| 4 | 16152732398 | 16352828009 | 14406175082–14407309102 | 200095611 |
| 5 | 16315557474 | 16306552574 | 14369716209–14380973145 | -9004900 |
| 6 | 16270690082 | 16065565967 | 14500144407–14512176202 | -205124115 |
| 7 | 16209276362 | 16186299905 | 14400355388–14400899285 | -22976457 |

**Target missed.** Direct decoding won six rounds. Median instructions
fell from 16270690082 to 16186299905 (−0.52%). The median paired
difference was −93450756. Vox used 11.63% more than Brave's median
lower bound of 14500144407. Maximum Vox over minimum Brave lower bound
was 1.1380, above 0.90. The first control was unusually expensive.
One-minute load ranged from 150.06 to 177.71 on 18 CPUs between
14:07:08 and 14:11:24 MSK. Contention and variability limit attribution
of the launch difference. No elapsed rendering improvement was established.

All 21 kernel and validation exits were zero. Content, endpoint ownership
and per-engine pixel checks passed. Cross-engine references differed
by 2428935 pixels. No attempt was excluded. Pilot and cohort guards
adopted 20 and 78 processes without errors. Peak sampled cohort RSS was
869416960 bytes. Pilot and diagnostic drivers and guards exited zero.
The cohort driver and guard exited 1.

## Live and screenshot checks

The first six-second live check returned a navigation error with zero
headlines. A curl check timed out partway through the response. A fresh
private profile and cache on the same proxy then reached BBC Home with
complete readiness, 87 headlines and 551 direct decodes. Both live
browser and guard exits were zero. Neither contributed timing samples.

Both guarded compare_screenshots.sh runs with SCREENSHOT_REUSE_PRODUCTION=1
exited 1. All 11 actual PNGs matched byte for byte between modes.
Seven matched upstream exactly and canvas-text passed with 2033
different pixels. Inline-node (6106), ordered-list (2345) and
text-decorations (9976) exceeded upstream tolerances in both modes.

The SVG run matched svg-image-source-switch-same-size exactly, then
exited 1 because a nested fixture needed its full path. With corrected
paths both driver and guard exited zero. Both paint server ID collisions,
gradient stop addition, moveBefore, color animation, transform and href
updates, gradient removal and hidden inherited style updates matched
exactly. The executable hash stayed stable throughout these checks.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | fe7a3b9016e20a67d72a203895270a6bcecbb9e2d41d4545e5ccf6a0736b71f9 |
| Pilot Vox | 92d27d34ada8da549826bfbd3e6ddcf689873a9329e959ffab190c304b2af019 |
| Build inputs | 995ea74daaf4c1fe214f5414c9773f39a4eca9d28f1e13b9aeece05efeaac107 |
| Compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Probe source | e6fe0bc783b8e4ef4be17a17bafcbb73c76c02e7fdb624d7f890d18017f4ab87 |
| probe | 1b719bdaa9bb8d625694f4f97a7fdcb88f91f194b116969088749b02891001a7 |
| raw/manifest.json | 1684043d3b5ff5096074592b03edddbfd02541f585e1e397b05b3510f2b73b3a |
| frozen/manifest.json | 7093e865e86f510efd309eaf7cb6b5976c76143e515b7a3fcccf51057aba3caa |
| refs/inputs.json | 731d782a7c1cce72ea50b112a8c0ff713d8cd8a19865be075e77a523f7c2a5f3 |
| cohort/inputs.json | ca841044a7f40c7a2f249d49711af197ae767fd92a36bd34c9436fac3c9bb695 |
| cohort/pairs.json | 21b0096c90d45b9537f97c4729fbddcf9deb724ff812763ecdeca20e95d72c0c |
| refs/vox-0/document.png | 1db9631a31e3933e4007ee50f6285a9158afab34532854a0d08353b2f9a7d6e4 |
| refs/brave-0/document.png | adcef06fe031401b05c4fef0fda3a032fcb0ff33e9ecd9a881ed466d2d98b32a |
| refs/firefox-0/document.png | e60acc06ee0a48eba5b26825715ca49c06e07ea282bb4162f1f13b8be590ecd2 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox | 42aa80e0914e600b0de508157f7582ae4da190a9decb6506d12240dc8a57d91b |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
