# BBC layout size readings, 15 December 2026

Commit 08729a6e0 reads a replaced box's live dimensions once per layout
snapshot. Both the individual hash and the running hash use those dimensions
with separate seeds. The next pass reads the dimensions again.

The isolated hash calculation took fewer instructions. **A BBC launch
speedup remains unproven.** The shared reading won four rounds and lost
three. Its median of 16143659073 was 0.16% below the control median of
16168965575. The median paired change was −26652754 instructions.
The launch spread was much larger. The candidate exceeded Brave's median
lower bound of 14487553893 by 11.43%. Maximum Vox divided by minimum
Brave lower bound was 1.1348 against the 0.90 goal.

## Focused checks

The initial live proxy diagnostic recorded 16 layout input snapshots.
The first sampling attempt captured the wrapper and the second PID
lookup missed the browser. Only the verified Vox sample (PID 50669)
informed the investigation. It showed layout work during geometry
queries. Code inspection found the two reads.

The staged V compiler used production paths with -memory-limit 10G
-cc clang -w -enable-globals -d vox_sparse_ttf -d vox_ui2 -skip-running.
Compiles and browser runs used 12 GiB guards and focused executions used
3 GiB. Both initial layout_input_snapshot_test.v compiles exited 1 due
to a test width type mismatch. After using u32, default GC and
-prealloc -gc none passed with both paths, including changing a video's
width twice on the same box. layout/image_contents_repaint_test.v passed
both paths with preallocation. All final focused exits were zero.

A temporary preallocated probe without -prod warmed 1000 iterations
and calculated both hashes 100000 times per box, feeding the sum into
the next iteration. Calling-thread instructions in execution order follow.

| Box | Two reads | Shared | Shared | Two reads |
|---|---:|---:|---:|---:|
| Undecoded image | 100672121 | 66143123 | 66097218 | 100622313 |
| Video 640×360 | 196951143 | 120570372 | 119770884 | 196655098 |

## Launch through document PNG

HTTP proxy 127.0.0.1:52610 supplied https://www.bbc.com/ and the resources
for tools/page_archive.py using the private cache and eight-worker prefetch.
The archive contained 574 responses including a malformed Freight 404.
tools/bbc_replay_clock.py fixed Date, [increasing timer activity](BBC_TIMER_WAKEUPS.md).
The cohort used original scripts, original-origin SOCKS/TLS replay without
forwarding, fresh processes, private profiles and caches, a 1024×768
viewport at 2× and two seconds to settle. Replay missed site.webmanifest.
OS filesystem and shader caches remained. Vox ran offscreen and Brave
used secondary display placement.

Exclusive coalition counters cover startup, window or target setup,
readiness polling, owned services, exited helpers and PNG encoding.
Individual exited task identities are incomplete. Vox ends before disk
write, Brave includes CDP delivery and Firefox brackets WebDriver delivery.
Later audits, teardown, replay, outside services and GPU execution are
excluded. The counts cover the full capture workflow.

tools/bbc_three_browser_instructions.py --pilot-only captured the fixed
references. The earlier Vox 0.1.9 binary recorded 16146389525, Brave
158.1.100.62 recorded 14716254642–14721373296 and Firefox 162.0 recorded
45796448766–45814944507. All three saw 87 headlines and body text hash
10675296342c0c94670855224e0c0549213cb9db2a3f640bfe66d40f034e3e2c.
Vox had three visible decoded images and the others two.

Both Vox builds used -prod -parallel-cc with 33 units. The candidate
started on dirty 08729a6e0 and verified at 678fa616c with identical
build input hashes. tools/bbc_browser_instructions.py --repeat 7
--timeout 90 --control-vox-app Build/v/Vox.app used both pilot PNGs.
A wrapper set VOX_REREAD_NATURAL_SIZE=1 only for control in the same
binary. Odd rounds ran control, candidate, Brave and even rounds reversed
that order.

| Round | Two reads | Shared | Brave | Shared minus two reads |
|---|---:|---:|---:|---:|
| 1 | 16255459527 | 16036179989 | 14954129064–14970157955 | -219279538 |
| 2 | 16266848182 | 16171360558 | 14670410922–14699265280 | -95487624 |
| 3 | 16056113251 | 16249230461 | 14487553893–14513632459 | 193117210 |
| 4 | 16148468915 | 16121816161 | 14374503467–14378393635 | -26652754 |
| 5 | 16050337707 | 16094775548 | 14509090806–14536791545 | 44437841 |
| 6 | 16168965575 | 16311568526 | 14471205363–14497047953 | 142602951 |
| 7 | 16189089644 | 16143659073 | 14422874389–14425395647 | -45430571 |

All 21 browser and validation exits were zero with exact content and
per-engine references. All 14 Vox ownership audits passed. Cross-engine
references differed by 2460294 pixels. No attempts were dropped or retried.

Trial start loads ranged from 32.39 to 67.55 on 18 CPUs during
16:12:57–16:15:28 MSK. Pilot, diagnostic and cohort guards adopted
20, 2 and 78 processes through shared PID registries without errors.
Peak sampled cohort RSS was 915947520 bytes. Pilot and diagnostic
drivers and guards exited zero. Cohort driver and guard exited 1
because the instruction target failed.

## Diagnostics and broader checks

A separate --capture-reference with VOX_TRACE_NATURAL_SIZE_SNAPSHOT=1
logged 1653 shared readings. JavaScriptCore initialized and the thread
trace recorded 5946 JavaScript execution and binding stages.
dotcom-bootstrap.js failed CORS. Full script parity remains unverified.
The same binary reached BBC Home through the live proxy with complete
readiness, 87 headlines and 3581 shared readings after a six-second
settle. Browser and guard exited zero. This establishes live coverage only.

Both SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh runs exited
1 with stable executable hash. All 11 actual PNGs matched byte for byte
between modes. Seven matched upstream exactly. Canvas-text passed with
2033 differing pixels. Inline-node (6106), ordered-list (2345) and
text-decorations (9976) exceeded upstream tolerances in both modes.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | ae9dd1ef9d98aa31236ea2c8a6a53e53f28bcfd38592ac6f1439bfdaba4130ac |
| Replay HTML | 0f7ad075f333b1c4de1b4939955f13eaae406b75776e0fabc85bdf3d34a81279 |
| Pilot Vox | b135d4b74c21ac8fa9358872f62013d4524bea3c69a822e4fee8c5dda4a50f91 |
| Build inputs | 2a3b4ac1e6439ffb2ea9969f493f3841ea20340bf346a7e697afc11e7ba50a36 |
| Compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Probe source | f86e3757d501873d9447f71c215cf8018ccd834f2c62e9dd92ab471ccaf3bc99 |
| probe | 4375643bb255bfc5f749baa205e5b13db7cf7c8d9abcb91f8a8a65b9f56a3a2f |
| raw/manifest.json | b249d694f451671ddff09c9b00b3a13dc9685f6ea1ea5e2578fa3a7b590c4728 |
| frozen/manifest.json | 32fa6e2c5fa12af92d3de3f3327b025f8590b2b25bcb93575f2bdc3a47695f63 |
| refs/inputs.json | c7a28d511c195f9a16e3715e6f0915840d34fd963e91524b8d25efd14e58c874 |
| cohort/inputs.json | f5b66c4bd02ef0fac1f29e33ca1fb0b714ddf9a71fb88faf5c2a506afc5420e8 |
| cohort/pairs.json | 91b841f4976fdbbcd0fa903d692fa2a19c377ed7d127603c73b56d0280915f77 |
| refs/vox-0/document.png | 5d588611e96f0f3e005c27c3d1239acb1be1b9478ce2d377b8829a73ab2a3ba1 |
| refs/brave-0/document.png | 8051e4eeb2df1c2be713d579d45a5ddcd9e5d66fa71e8d1b313bdf4ac0736a70 |
| refs/firefox-0/document.png | 910d63853718fc1ffa21d6815a4c2b64d9efbd976f891bf727895cf8047adb95 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox | fc9dc469712150f10e2b3d5c302c222f733397a0d0e2a6720425e603df43eac7 |
| VoxAdblockWorker | 542832b9ef8b13b48abe00d37eb205f25b1a3bcac829e47d1078efb4af7936c6 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
