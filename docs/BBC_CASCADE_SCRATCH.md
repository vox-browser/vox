# BBC CSS cascade scratch storage, 15 December 2026

The six-second live proxy trace recorded 3507 style construction stages
with 3225 million inclusive calling-thread instructions. Tracing adds
overhead and nested stage costs overlap.

Commit 7cf0d8a09 reserves the full active property list before replaying
a cached cascade into empty scratch storage. Each live property has
exactly one snapshot entry. The loop restores its ID, entry index and
one-based position. An existing active list retains individual updates.
Only growth requires entering the scratch arena during bulk replay.
Returning a lease clears the entire presence bitmap in place, including
stale public bits. VOX_SCALAR_CASCADE_SCRATCH=1 restores the previous
per-head updates, arena switch and byte loop in the same executable.

## Focused tests

In css/, cascade_reuse_test.v passed with default GC and -prealloc
-gc none in both modes. It exercises a reverted key among 129 properties,
active order, swap removal, reused capacity, stale bits, nested leases
and copy-on-write changes. Both modes passed cascade_scratch_test.v
under preallocation. Initial builds warned about array.grow_len and
array.reset. The final source marks the two calls unsafe explicitly.
The focused benchmark predates that annotation. All compilers, focused
tests and guards exited zero. Staged V used the production path and
`-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf -d vox_ui2 -skip-running`.
Browser and compiler guards used 12 GiB, test execution guards 3 GiB.

A temporary preallocated test built a snapshot for each property count,
then measured 20000 acquire, replay and release cycles without -prod.
Each measured process verified the total number of active properties.

| Properties | Control | Bulk | Bulk | Control | Median change |
|---|---:|---:|---:|---:|---:|
| 0 | 343448832 | 14631609 | 14637309 | 344188715 | -95.74% |
| 24 | 576711471 | 218021422 | 218352728 | 576716369 | -62.17% |
| 128 | 1557597517 | 1064794778 | 1065040091 | 1557724366 | -31.63% |

## Launch through document PNG

HTTP proxy 127.0.0.1:52610 supplied the live cache and eight-worker
prefetch. tools/page_archive.py sealed 553 responses including a
malformed Freight URL returning 404. tools/bbc_replay_clock.py fixed
Date, [increasing timer work](BBC_TIMER_WAKEUPS.md). Original scripts
ran through original-origin SOCKS/TLS replay without forwarding.
Fresh processes used private profiles and caches, 1024×768 at 2×,
two seconds to settle and retained OS filesystem and shader caches.
Vox ran offscreen and Brave used secondary display policy.

Exclusive coalition counters include startup, window or target setup,
readiness polls, owned services, exited helpers and PNG encoding.
Exited helper identities are unavailable. Vox ends before disk write,
Brave includes CDP delivery and Firefox brackets WebDriver delivery.
Post-capture audits, teardown, replay, GPU execution and outside services
are excluded.

Vox 0.1.9, Brave 158.1.100.62 and Firefox 162.0 were installed.
tools/bbc_three_browser_instructions.py --pilot-only recorded the
[previous Vox build](BBC_REJECTION_CHECKPOINTS.md) at 15825925535,
Brave at 14853971967–14859822674 and Firefox at 45141694599–45157817952.
All three passed content checks with 85 headlines and body text SHA-256
048008cf4b89450a84b8b717f3af0aa9807105d3f07240b53508d5d160b5d886.
Vox reported three visible decoded images and each peer two.
Browser, driver and guard exits were zero. Firefox lacks a kernel exit
record. These single launches supplied per-engine references only.

The managed -prod parallel C build used 33 units
starting at 7cf0d8a09 and verified at
4f9b9c409 with stable build inputs. A separate
VOX_TRACE_CASCADE_SCRATCH replay recorded 2637 bulk replays covering
116118 active properties and 5863 JavaScript execution and binding stages.
JavaScriptCore initialized. The audit reported a CORS error for
dotcom-bootstrap.js. The PNG matched the Vox pilot byte for byte.
The diagnostic (24044249558 instructions) is excluded.

tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app used a shared publication lease
and a run_trial wrapper setting the scalar flag only for controls.
Odd rounds launched control, bulk and Brave. Even rounds reversed order.

| Round | Control | Bulk | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15953270840 | 15647366532 | 14642316283 | 14669486140 |
| 2 | 15941201966 | 16095515685 | 14286037100 | 14294556443 |
| 3 | 15887367163 | 15820390490 | 14320074517 | 14342076002 |
| 4 | 15843244557 | 15985836470 | 14446454818 | 14452488579 |
| 5 | 16192870144 | 15683197980 | 14610623630 | 14631980730 |
| 6 | 16434802093 | 15828105401 | 14296473368 | 14303372475 |
| 7 | 15713345162 | 15908111533 | 14650431089 | 14654765266 |
| Median | 15941201966 | 15828105401 | 14446454818 | 14452488579 |

Bulk minus control median was -113096565 instructions (-0.709%).
Bulk won 4 rounds. Maximum bulk over minimum
control was 1.0243.
Against Brave lower median the difference was +9.56%.
Maximum bulk over minimum Brave lower bound was 1.1267.
The 0.90 gate failed. Driver and guard exited 1.

From 12:01:08 to 12:05:35 MSK the one-minute load ranged
from 112.57 to 137.75 on 18 CPUs. Pilot and cohort guards adopted
20 and 79 processes. Peak sampled cohort RSS was
910868480 bytes. All 21 kernel exits were zero.
Endpoint ownership and content checks passed.
Cross-engine references differed by
2422826 pixels. No launch was excluded.

All 21 browser validations exited zero and matched their own PNGs.
The sampler also reported ten unstable membership scans, two unstable
ownership checks and four scans with a helper outside the coalition.
All 14 Vox endpoints passed the required stable task count checks.

**Target missed.** The candidate regressed in rounds 2, 4 and 7.
The median difference is smaller than the launch variation under
heavy contention. The isolated instruction savings and repeated
path use support keeping the change. This cohort does not establish
a reproducible end-to-end improvement or elapsed rendering speedup.

## Live check

The same binary reached BBC Home through the live proxy, with
86 headlines and 2694 bulk replays covering 118868 properties.
The six-second diagnostic used a fresh profile and cache. Browser
and guard exited zero. It establishes path coverage only.

With SCREENSHOT_REUSE_PRODUCTION=1, both guarded compare_screenshots.sh
runs exited 1. All 11 actual PNGs matched byte for byte between arms.
Seven matched upstream exactly. Canvas-text passed with 2033 differing
pixels. Inline-node (6106), ordered-list (2345) and text-decorations
(9976) exceeded upstream tolerances in both arms. The executable hash
remained stable across live and screenshot checks.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | 2a76bc4aabdd14db4da89c256599eb981c04ff35d7e258de7c665097bcbbecd2 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Pilot Vox | eec8d515cbc85beec894bb16234b972e87587c429d362afd3b4a0d83fe10670a |
| Matched Vox | d9cfad95680847c59b2839cacf25668fc120bc084e595d4633dcf631da20ac8a |
| Build inputs | a5fa05ce6fc1f8273a1234e0a7fff928a4f6e79b3b05fcce0ae169e50ec7ae94 |
| Compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| probe | afbf52aa67e70adafc08e31df372f4e51dcc17eaf3dded2f2cda2af84c7cfdbc |
| frozen/manifest.json | 35ad9543c6424437e4e1110903eec4606f2e81d412ed1387d2992b6d91441785 |
| refs/vox-0/document.png | 2177b7516afda713afec2c999b33734c8972d14890a7ac205a0b9b4239d99464 |
| refs/brave-0/document.png | 6a5feeaf4b7f085a71e574a6c67e4e81f433b6d28af5846c97cc524b2103064b |
| refs/firefox-0/document.png | 51e6bb12061b35e957551ca6dca4bc1a32673bfd4cbfd3a59be3ee6b8fea6a4c |
| cohort/inputs.json | f760e2c6ecb80d48dfb95f1c86f48c63a9ee963520510c7712406920cba4a6ec |
| cohort/pairs.json | a04b2bf57b06339408da072b629c3b5222976d94f5dec81949ce2cea01b7fcae |
| Probe source | c7bf15ca91ead42faa8126e0a0f1d43a2fa5ea266f83c1c0e60871e48f347281 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
