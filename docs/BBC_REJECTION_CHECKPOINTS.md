# BBC promise rejection checkpoints, 15 December 2026

Commit be5f5a07f checks related globals for pending promise rejections
after draining microtasks. A quiet checkpoint avoids copying the settings
list and cloning empty rejection queues. If any global has work, the
full ordered snapshot still protects notification against changes to
the settings list. IndexedDB cleanup, WeakRef cleanup and VM generation
updates run in both cases. VOX_ALWAYS_SNAPSHOT_SETTINGS=1 restores the
unconditional snapshot.

## Focused checks

In html/, event_loop_checkpoint_storage_test.v adds a rejection in the
last microtask and checks that the same checkpoint queues notification.
It also checks that a quiet checkpoint leaves snapshot capacity unchanged,
that reused storage releases pointers and that both VMs advance once per
checkpoint. Both paths passed with default GC. With -prealloc -gc none
the candidate passed the existing allocation limit of less than 1024
bytes for 1024 quiet checkpoints. The control failed it with 49152 bytes
after the rejection. Its test and guard exited 1. The expanded fixture
includes a real global scope whose emptied promise queue retains capacity.
event_loop_rejected_promises_test.v passed with preallocation in both modes.

The staged compiler used the production module path and
`-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf -d vox_ui2 -skip-running`.
Compilers and browser jobs used 12 GiB guards and focused executions
used 3 GiB. Other focused test and guard exits were zero.

A temporary preallocated worker test bound and attached one VM. It
warmed each configuration once and checked generation advancement by
20000 and an empty snapshot after 20000 quiet checkpoints per row.

| Calling-thread instructions | Control | Candidate | Candidate | Control |
|---|---:|---:|---:|---:|
| One global | 32579892 | 18140537 | 18121788 | 32626161 |
| Four globals | 66409736 | 23821780 | 23825948 | 66427864 |

Median counts fell 44.39% and 64.13% respectively without -prod.

## BBC launch through document PNG

The initial six-second live trace recorded 450 timer tasks. HTTP proxy
127.0.0.1:52610 supplied the live cache and eight-worker prefetch.
tools/page_archive.py sealed 536 responses including a malformed Freight
URL returning 404. tools/bbc_replay_clock.py fixed Date,
[increasing timer work](BBC_TIMER_WAKEUPS.md). Original scripts ran
through original-origin SOCKS/TLS replay without forwarding. Fresh private
profiles and caches, 1024×768 at 2×, two seconds to settle and retained
OS filesystem and shader caches applied throughout. Vox ran offscreen
and Brave used secondary display policy.

Exclusive coalition counters include startup, window or target setup,
readiness polls, owned services, exited helpers and PNG encoding.
Exited helper identities are unavailable. Vox ends before disk write,
Brave includes CDP delivery and Firefox brackets WebDriver delivery.
Post-capture audits, teardown, replay, GPU execution and outside services
are excluded.

tools/bbc_three_browser_instructions.py --pilot-only recorded the
[earlier Vox callback experiment](BBC_HOST_ARGUMENTS.md) at 15800556835,
Brave at 15390631125–15715375808 and Firefox at 50124688369–50131403070.
All three passed content checks with 83 headlines and body text SHA-256
4c8e8ed0db718d0ea94c1a693bb10df3d9d8c2d9276b9ebf07d15d471b65a37e.
Vox reported three visible decoded images and each peer two. Browser,
driver and guard exits were zero. Firefox lacks a kernel exit record.
These single launches supplied per-engine references only.

The managed -prod parallel C build used 33 units
starting at be5f5a07f and verified at
35563c952 with stable build inputs. A separate
VOX_TRACE_REJECTION_SNAPSHOTS replay recorded 6623 skipped snapshots,
2210 timer tasks and 4579 JavaScript execution and binding stages.
JavaScriptCore initialized. The audit reported a CORS error for
dotcom-bootstrap.js. The PNG matched the Vox pilot byte for byte.
The diagnostic (23754657547 instructions) is excluded.

tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app used a shared publication lease
and a run_trial wrapper setting the snapshot flag only for controls.
Odd rounds launched control, candidate and Brave. Even rounds reversed order.

| Round | Control | Candidate | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15539925598 | 15585423466 | 14644205131 | 14656442859 |
| 2 | 15651419535 | 15422453133 | 14409887259 | 14416530828 |
| 3 | 15767096575 | 15466177951 | 14837644755 | 14842889609 |
| 4 | 15605855925 | 15595886853 | 14589263413 | 14602666866 |
| 5 | 15564120403 | 15531997849 | 15058783159 | 15061364361 |
| 6 | 15478274349 | 15726705395 | 14670799336 | 14673201810 |
| 7 | 15344011063 | 16080507240 | 14707238651 | 14742912597 |
| Median | 15564120403 | 15585423466 | 14670799336 | 14673201810 |

Candidate minus control median was +21303063 instructions (+0.137%).
The candidate won 4 rounds. Maximum candidate over minimum
control was 1.0480.
Against Brave lower median the difference was +6.23%.
Maximum candidate over minimum Brave lower bound was 1.1159.
The cohort failed acceptance. Driver and guard exited 1.

From 11:25:29 to 11:32:44 MSK the one-minute load ranged
from 81.94 to 242.56 on 18 CPUs. Pilot and cohort guards adopted
20 and 79 processes. Peak sampled cohort RSS was
863666176 bytes. All 21 kernel exits were zero.
Endpoint ownership and content checks passed.
Pixel failures by round, engine and differing pixels were
1 brave 14622, 2 brave 14622, 3 brave 14622, 4 brave 14622, 5 brave 14622, 6 brave 273366, 7 brave 14622.
Cross-engine references differed by
2420293 pixels. No launch was excluded.

All 14 Vox validations exited zero. All seven Brave validations exited
1 on pixels even though their audit files matched the pilot byte for
byte. Six had identical PNG hashes and differences confined to a
354×76 region starting at (1633,598). Round 6 differed across a
1451×833 bounding rectangle. The reference and tolerance stayed fixed.
The sampler also reported eight unstable ownership checks, three
unstable membership scans and one helper outside the coalition.
Every Vox endpoint passed the required stable task count audit.

**Diagnostic only.** The candidate regressed in rounds 1, 6 and 7.
The median increase was smaller than launch variation under heavy
contention. Kept the change for the verified quiet checkpoint and
allocation savings. No end-to-end CPU or elapsed rendering improvement
was established.

## Live check

The same binary reached BBC Home through the live proxy, with
82 headlines, 3053 skipped snapshots and 444 timer tasks.
The six-second diagnostic used a fresh profile and cache. Browser
and guard exited zero. It establishes path coverage only.

The live page differed from the 83-headline archive. It was excluded
from the frozen comparison.

With SCREENSHOT_REUSE_PRODUCTION=1, both guarded compare_screenshots.sh
runs exited 1. All 11 actual PNGs matched byte for byte between arms.
Seven matched upstream exactly. Canvas-text passed with 2033 differing
pixels. Inline-node (6106), ordered-list (2345) and text-decorations
(9976) exceeded upstream tolerances in both arms. The executable hash
remained stable across live and screenshot checks.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | 39cb754d99eb156f79325fbd08b177c5c3313bf3ed1c905a51914855090be338 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Pilot Vox | ee37ef1441b37808b996acdc2df655733394b07bdb73ae25c9d51ffb1ba3db83 |
| Matched Vox | eec8d515cbc85beec894bb16234b972e87587c429d362afd3b4a0d83fe10670a |
| Build inputs | c4479c318631869088d1b9f7641a5549422e471710245bfbe7c81d1be669db8b |
| Production compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Focused compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| probe | 120b9689363d1077b03353ec5a2ea835d1125a39fd8e275669abfe857a0dd810 |
| frozen/manifest.json | 82104a8d0487382a57d93faf6875456df7661090f8e0fc836b06f5f54bf15dfb |
| refs/vox-0/document.png | 784737a82def96a2343aeb6ed4178aa6416c26494251d236e64de5e559a5b15d |
| refs/brave-0/document.png | 10b2fa0d82875d4e45833ea153be41eb28feb63d8deaa65582c1cccd591425df |
| refs/firefox-0/document.png | a56d59e7a45d9da792c41faac1dd47883acd3e4001fbf36d752315ec8620cb34 |
| cohort/inputs.json | 5cef658f2a892745f7d31df5ca873af294641934c45e2adf0431f849c4e1e9bf |
| cohort/pairs.json | 4234b2cdf2ef4f4983fcef9d5684202fe0d391417739718c47e21cd0e64f49de |
| Probe source | 15788e640ac7f8ff904f3b959e3852dd3d45bf176b46af2a5e25ed31f3d5cb79 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
