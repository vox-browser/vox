# BBC CSS cascade keys, 15 December 2026

The six-second live proxy trace recorded 3574 style construction stages.
Commit be03cf0a5 counts the words for the two rule origins, author layers,
hints and fixed fields before filling a cascade key. Only a growing key
requires entering the scratch arena. The lease retains its buffer and
each cache entry still takes a private copy. Callers outside the scratch
pool append words individually. VOX_APPEND_CASCADE_KEY=1 selects that
append strategy for the control, including the previous arena switch.
Both arms share the serializer.

## Focused checks

css/cascade_reuse_test.v passed with default GC and -prealloc -gc none
in both modes. The new case compares the entire key against the append
path across growth and refill. It includes a shadow root, two author
layers, direction, a presentation hint and both rule origins. The suite
also checks nested leases, snapshot ownership and cascade equivalence.
Staged V used the production module path and
`-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf -d vox_ui2 -skip-running`.
Browser and compiler guards used 12 GiB, focused executions 3 GiB.
All focused compiler, test and guard exits were zero.

A temporary preallocated test used one UA rule and one author layer
with the listed number of rules. After warming each configuration,
each process built and hashed 20000 keys. It checked key lengths and
the accumulated hash. Counts are calling-thread instructions without
-prod.

| Author rules | Append | Sized | Sized | Append | Median change |
|---|---:|---:|---:|---:|---:|
| 0 | 84709718 | 79582853 | 79618471 | 84713662 | -6.03% |
| 8 | 151989006 | 143901925 | 143622274 | 152078383 | -5.44% |
| 48 | 488049209 | 464286153 | 465884221 | 486686968 | -4.57% |

## Launch through document PNG

HTTP proxy 127.0.0.1:52610 supplied the live cache and eight-worker
prefetch. tools/page_archive.py sealed 564 responses including a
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
[previous Vox build](BBC_CASCADE_SCRATCH.md) at 15903985498,
Brave at 15039378164–15066872813 and Firefox at 47506303045–47517426085.
All three passed content checks with 86 headlines and body text SHA-256
bcea66c37355781ea9e05c8bd4685e4f747894cc04b12d41e2ad115364abefeb.
Vox reported three visible decoded images and each peer two.
Browser, driver and guard exits were zero. Firefox lacks a kernel exit
record. These single launches supplied per-engine references only.

The managed -prod parallel C build used 33 units
starting at be03cf0a5 and verified at
82faa163b with stable build inputs. A separate
VOX_TRACE_CASCADE_KEY replay recorded 3113 keys totaling 75986 words.
Only one key required allocation or growth. JavaScriptCore initialized
and the trace recorded 5936 JavaScript execution and binding stages.
The audit recorded a CORS error for dotcom-bootstrap.js.
The PNG matched the Vox pilot byte for byte.
The diagnostic (24226710522 instructions) is excluded.

tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app used a shared publication lease
and a run_trial wrapper setting the append flag only for controls.
Odd rounds launched control, candidate and Brave. Even rounds reversed order.

| Round | Control | Candidate | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15983341067 | 15918028257 | 15072736358 | 15082193454 |
| 2 | 16019540392 | 15944531361 | 14465614514 | 14466819073 |
| 3 | 15776722414 | 16088913067 | 15029355805 | 15043880028 |
| 4 | 15904493704 | 16466495535 | 14491520053 | 14510408693 |
| 5 | 16207285337 | 16132821923 | 14792986050 | 14806423554 |
| 6 | 16235010170 | 16137173327 | 14681591033 | 14687589123 |
| 7 | 16058144079 | 15980305437 | 14709073741 | 14717189924 |
| Median | 16019540392 | 16088913067 | 14709073741 | 14717189924 |

Candidate minus control median was +69372675 instructions (+0.433%).
The candidate won 5 rounds. Maximum candidate over minimum
control was 1.0437.
Against Brave lower median the difference was +9.38%.
Maximum candidate over minimum Brave lower bound was 1.1383.
The 0.90 gate failed. Driver and guard exited 1.

From 12:31:37 to 12:37:10 MSK the one-minute load ranged
from 107.52 to 178.54 on 18 CPUs. Pilot and cohort guards adopted
20 and 80 processes. Peak sampled cohort RSS was
901971968 bytes. All 21 kernel exits were zero.
Endpoint ownership and content checks passed.
Cross-engine references differed by
2430910 pixels. No launch was excluded.

All 21 validations exited zero and matched their respective PNGs.
The sampler also recorded six unstable ownership checks, four
unstable membership scans and three scans with a helper outside
the coalition. All 14 Vox endpoints passed the required stable
task count checks.

**Target missed.** In rounds 3 and 4 the candidate used 312190653
and 562001831 additional instructions. The median within-round
difference was −74463414 instructions, while the difference between
the two overall medians was positive. The launch variation and high
contention leave the page-level effect unresolved. Kept the change
for the isolated key construction and hashing savings. No elapsed
rendering improvement was established.

## Live check

The same binary reached BBC Home through the live proxy, with
86 headlines, 3114 keys, 76005 words and one buffer allocation.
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
| Raw HTML | 35661dc7b250cf506fa5e4d445afb1b9550893d581fd87e3b4050ff45eb35f33 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Pilot Vox | d9cfad95680847c59b2839cacf25668fc120bc084e595d4633dcf631da20ac8a |
| Matched Vox | 7502ebc2e453a588b802024c8b49837c0deb9987694b7fc52ce8602b219029f6 |
| Build inputs | c39755665654e5903630768e0680549d515b1a4f34b3e3e938c53396829272b9 |
| Production compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Focused compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| probe | cc9ecdac3ec03115a78e7d462fc12eada0d623172420a7cf00ddd3b26a2b2aba |
| frozen/manifest.json | 2cd0ced0e606858f8ef7241f1d194dcdff560796b85de40f50a619b84c07e002 |
| refs/vox-0/document.png | ea6a0031d14f3f66921c386edd3dcead8ab4bd249c91dcc3fa27a07f3d3fb63f |
| refs/brave-0/document.png | 5df39f87f0d438cbf7ee1aa62b3c31eee8115f9cd630fa0d00b6156723e339d5 |
| refs/firefox-0/document.png | d7462b6735f20ab3789c3dcc15d1dbfe67d3ebefabb43c2d67f627435976a6f0 |
| cohort/inputs.json | 8ce9c78917e301e25b3f594f12055df267ef9806a408e45d29dc551c5624c2ca |
| cohort/pairs.json | 8cd2e46303f8e069c19d2d5e1f11defd5794a5d37407367c6687176c90b452a1 |
| Probe source | 51000d33dae4cae5e8d8ae45fdbcb343c20b04d7ed38e5bb64ced831967c7051 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
