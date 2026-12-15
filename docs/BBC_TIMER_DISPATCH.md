# BBC timer dispatch, 15 December 2026

Commit 80352b82d passes a repeat flag or null through the private
JavaScriptCore timer binding. It preserves the argument array, receiver,
delay conversion, source policy and handle cleanup. This isolates the
operation change from the [earlier argument experiment](BBC_TIMER_OPERATION.md).
VOX_TIMER_STRING_TAGS=1 selects the original string tags.

**No demonstrated BBC speedup.** Timer installation used about 6.5%
fewer instructions in isolation. In seven full launches the flag path
won four times and lost three. Its median (16087220444) was 0.05%
higher than control (16079133765). Median paired change was −8483368
instructions. Host load and run variation preclude attributing the
difference to the change. The candidate exceeded Brave's median lower
bound (14264245981) by 12.78%. Worst candidate / best Brave lower
bound was 1.1431 versus the 0.90 target.

## Focused checks

The initial test and probe builds exited 1 because the selected failed
build receipt lacked the production module path for sparse fonts.
The successful receipt supplied the path. Staged V used -memory-limit
10G -cc clang -w -enable-globals -d vox_sparse_ttf -d vox_ui2
-skip-running with separate execution. Compilation and browser guards
used 12 GiB and focused executions 3 GiB. browserjs/timer_host_roots_test.v
and browserjs/timer_host_test.v passed both modes under default GC and
-prealloc -gc none. The new case checks cross-cancellation and an
interval installed during timeout coercion. Final focused exits were zero.

A temporary preallocated probe measured calling-thread instructions for
32 groups of 100 JavaScriptCore setTimeout calls with a 250 ms delay.
Each group drained outside measurement using run_all_timers and verified
release. Each batch checked the cumulative callback count. Columns show
fresh processes in execution order.

| Batch | Strings | Flags | Flags | Strings |
|---|---:|---:|---:|---:|
| First | 103317862 | 95952126 | 97010605 | 103144942 |
| Second | 103906949 | 97527807 | 97647424 | 104890965 |

## Launch through document PNG

HTTP proxy 127.0.0.1:52610 supplied https://www.bbc.com/ via a private
cache and eight-worker prefetch. tools/page_archive.py sealed 575
responses including one malformed Freight 404. tools/bbc_replay_clock.py
fixed Date, [amplifying timer activity](BBC_TIMER_WAKEUPS.md). Trials
used original scripts, original-origin SOCKS/TLS replay without forwarding,
fresh profiles and caches, 1024×768 at 2× and two seconds to settle.
Cohort replay missed site.webmanifest. OS caches remained. Vox ran
offscreen and Brave used secondary display placement.

Exclusive coalition counters include startup, window or target setup,
readiness polling, owned services, exited helpers and PNG encoding.
Individual exited task identities are incomplete. Vox ends before disk
write, Brave includes CDP delivery and Firefox brackets WebDriver
delivery. Later audits, teardown, replay, outside services and GPU work
are excluded. These counts measure the entire capture workflow.

tools/bbc_three_browser_instructions.py --pilot-only provided the fixed
references. Earlier Vox 0.1.9 recorded 15983017266, Brave 158.1.100.62
recorded 14719218348–14720653384 and Firefox 162.0 recorded
45690822651–45699396918. All saw 87 headlines and body text SHA-256
e2b5b2360ad5ea23d2cfd08722d056d196dde6eff1584c42d7205b8da1d1cad6.
Vox had three visible decoded images and the others two.

Both Vox builds used -prod -parallel-cc with 33 units. Following a
compiler bootstrap conflict, the cached parallel compiler matched the
pilot compiler hash. One build failed input validation and a superseded
build was excluded before measurement. The measured build began on dirty
f53db9b06 and verified at 8ff60969e with identical build input hashes.

tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app used both pilot PNGs. A wrapper set
VOX_TIMER_STRING_TAGS=1 only for control in the same executable. Odd
rounds ran control, candidate, Brave and even rounds reversed that order.

| Round | Strings | Flags | Brave | Flags minus strings |
|---|---:|---:|---:|---:|
| 1 | 16079133765 | 16124276694 | 14785786036–14787214390 | 45142929 |
| 2 | 15980018040 | 16141352126 | 14249571337–14253012585 | 161334086 |
| 3 | 15985337745 | 16087220444 | 14524721190–14540293653 | 101882699 |
| 4 | 17451950776 | 16020744392 | 14121031494–14129562379 | -1431206384 |
| 5 | 16127546443 | 16015300774 | 14216812515–14217734740 | -112245669 |
| 6 | 16114406363 | 16105922995 | 14264245981–14276945564 | -8483368 |
| 7 | 15937913243 | 15917137773 | 14409534111–14422997135 | -20775470 |

All 21 kernel exits were zero and content matched. All 14 Vox ownership
and pixel audits passed. The first Brave validation exited 1 with three
differing pixels, invalidating acceptance. Other validations exited zero.
Cross-engine references differed by 2421827 pixels. No retries or omissions.

Start loads ranged from 102.89 to 144.64 on 18 CPUs during
16:47:49–16:52:10 MSK. Pilot, diagnostic and cohort guards adopted
21, 2 and 79 processes through shared PID registries without errors.
Peak sampled cohort RSS was 859144192 bytes. Pilot and diagnostic
drivers and guards exited zero. Cohort driver and guard exited 1.

## Diagnostics and broader checks

A separate --capture-reference with VOX_TRACE_TIMER_TAGS=1 logged 4221
timeouts, one interval and 88 cancellations. JavaScriptCore initialized
and the thread trace recorded 6595 JavaScript execution and binding
stages. dotcom-bootstrap.js failed CORS. Script parity remains unverified.
A six-second live proxy check of the same binary reached BBC Home with
complete readiness and 87 headlines. It logged 524 timeouts, one
interval and 89 cancellations. Browser and guard exited zero.
This confirms live coverage only.

Both SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh runs exited
1 with stable executable hash. All 11 actual PNGs matched byte for byte
between modes. Seven matched upstream exactly. Canvas-text passed with
2033 differing pixels. Inline-node (6106), ordered-list (2345) and
text-decorations (9976) exceeded upstream tolerances in both modes.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | 53f143f873ff1d37f8544b9cbe340162d99bdf0cdd444d1b246ccdc2f561586a |
| Replay HTML | 43c215295bb05629bbd4290b5122fd7eaae81f55baa2fe65804711b70763c061 |
| Pilot Vox | fc9dc469712150f10e2b3d5c302c222f733397a0d0e2a6720425e603df43eac7 |
| Build inputs | ec0c873fc2095074460d7eada81f2fbf909ee445e767b9ee3c590a81f3d286b2 |
| Compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Probe source | b8b42d25506345b48aaf38cace8150fe60c918dea0fd8d5f396d5ff7c3fe389c |
| probe2 | 5a24f6c9e701bd1ea808c8ad6badb61e2b5b827bb1f9092759ae4a068c2a38a0 |
| raw/manifest.json | 618ff6f9e4b5ac9a1583f97e4b937dd988e2873014e05cb77e5b8d382488fe8e |
| frozen/manifest.json | d4e13bd7b1d39c29757daaa329df2f710bac4ab745e776266f473a554f41545a |
| refs/inputs.json | 1829a629925b3758bf716787c35de9416e4df3fe6edf0167796996a2268305f9 |
| cohort/inputs.json | 2bc638c8839f93a2de1a97ecdd0cf5405982d49c8fa245de6c63346c820b7361 |
| cohort/pairs.json | 83d276aa631aad6d8e025a41018790069e1148b42699db061dd175903fc578e7 |
| refs/vox-0/document.png | 7ef10ae53e74362fb38c03234f36dff8f07f1d55f27835e89fe76ffca213bc39 |
| refs/brave-0/document.png | 0b80829f093f3bc541e4702df949e7d8dd0b684cd7bb97fd4c6b74a730efe6b5 |
| refs/firefox-0/document.png | 266243b1351a7d78ccfea415e5667f2cdd17e2c3c1f56aa4a3a7d2987ef70f01 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox | 98f5462a3bb10d60e0b52141e1052e1ea9b93e95f2ddfd5ad72a6f74e057bf6f |
| VoxAdblockWorker | 542832b9ef8b13b48abe00d37eb205f25b1a3bcac829e47d1078efb4af7936c6 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
