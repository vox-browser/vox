# BBC border and outline projection, 15 December 2026

Commit 753e97beb reads each resolved border side once for both color
and line style. Boxes and inline fragments skip outline color and
width reads for outline-style none. The offset still contributes to
ink bounds. VOX_REPEAT_EDGE_READS=1 restores separate reads and full
outline handling. Both modes share the local outline style variable.

**No demonstrated BBC speedup.** The candidate lost five rounds and
won two. Its median of 16210106996 instructions was 0.24% above the
control median of 16171736196. Median paired change was +44163863.
Heavy contention and launch variation limit attribution. The candidate
exceeded Brave's observed median lower bound (14366960111) by 12.83%.
Maximum candidate / minimum Brave lower bound was 1.1683 against
the 0.90 target. All seven Brave pixel checks also failed.

## Focused checks

Staged V used production module paths and -memory-limit 10G -cc clang
-w -enable-globals -d vox_sparse_ttf -d vox_ui2 -skip-running with
separate execution. Compilers and browser runs used 12 GiB guards and
focused binaries used 3 GiB. layout/local_outline_style_refresh_test.v
passed under default GC and -prealloc -gc none in both modes. It now
checks four different border styles with a negative outline offset
across outline changes. layout/chromium_rounded_outline_test.v passed
both ways with preallocation. These checks exited zero.

The preallocated layout/typed_paint_adapter_test.v exited 1 in both
modes. The original source compiled and ran separately with the same
13 failures at lines 467, 1163, 1569, 2328, 2840, 2857, 2916, 2976,
3212, 3365, 3832, 4309 and 4389. The candidate was restored before
commit. A build spanning this temporary source change lacked the
candidate switch and was excluded before measurement.

A temporary preallocated probe without -prod warmed 1000 calls then
read border and outline data 100000 times per style, checking the
results. Columns give calling-thread instructions in execution order.

| Outline | Separate | Shared | Shared | Separate |
|---|---:|---:|---:|---:|
| None | 83941920 | 49329298 | 49390419 | 83927363 |
| 2px dashed red | 89346648 | 67216047 | 66753945 | 89014181 |
| Auto | 93874179 | 72151359 | 71686313 | 94023585 |

A separate preallocated synthetic page with 50 articles and every fifth
headline outlined warmed three refreshes, then refreshed the paint tree
30 times and checked the final box's offset. The same four modes used
143905513, 143767540, 143892652 and 146313233 calling-thread instructions.
All probe exits were zero. A separate trace saw only 219 shared border
sets and 209 absent outlines across setup and all 33 refreshes. Retained
paint limits coverage. These counts cannot establish a projection gain.

## Launch through document PNG

The first proxied diagnostic returned a TLS timeout page despite
exiting zero. A separate successful load recorded 23 paint projections
and 1385297404 instrumented calling-thread instructions. The private
cache and eight-worker prefetch through HTTP proxy 127.0.0.1:52610
supplied https://www.bbc.com/ to tools/page_archive.py. The archive
contained 573 responses including a malformed Freight 404.
tools/bbc_replay_clock.py fixed Date, [increasing timer work](BBC_TIMER_WAKEUPS.md).
The cohort used original scripts, original-origin SOCKS/TLS replay
without forwarding, fresh processes, private profiles and caches,
1024×768 at 2× and two seconds to settle. Replay missed site.webmanifest.
OS filesystem and shader caches remained. Vox ran offscreen and Brave
used secondary display placement.

Exclusive coalition counters include startup, window or target setup,
readiness polling, owned services, exited helpers and PNG encoding.
Individual exited task identities are incomplete. Vox ends before disk
write, Brave includes CDP delivery and Firefox brackets WebDriver
delivery. Later audits, teardown, replay, outside services and GPU work
are excluded. The counts cover the entire capture workflow.

tools/bbc_three_browser_instructions.py --pilot-only supplied the fixed
references. Earlier Vox 0.1.9 recorded 15632484262, Brave 158.1.100.62
recorded 14365161893–14383592193 and Firefox 162.0 recorded
45918279410–45920179914. All three saw 87 headlines and body text hash
7cde9993cac76fc3080b1cff14889c5056bbe9812e8ae936bbf4aa498ca727fa.
Vox had three visible decoded images and the others two.

Both production builds used -prod -parallel-cc with 33 units. The
candidate build started and verified at dirty 0f0034fe6 with identical
input hashes. tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app used both pilot PNGs. A wrapper set
VOX_REPEAT_EDGE_READS=1 only for control in the same executable. Odd
rounds ran control, candidate, Brave and even rounds reversed that order.

| Round | Separate | Shared | Brave | Shared minus separate |
|---|---:|---:|---:|---:|
| 1 | 16173769008 | 16198881473 | 14443042757–14472042593 | 25112465 |
| 2 | 16313492481 | 16157370823 | 14301064257–14317965868 | -156121658 |
| 3 | 16469716905 | 16213878051 | 14366960111–14393425961 | -255838854 |
| 4 | 15968636762 | 16060667041 | 14255012042–14260099356 | 92030279 |
| 5 | 15974429202 | 16210106996 | 14457880592–14476299250 | 235677794 |
| 6 | 15825267719 | 16371839159 | 14013424538–14013989671 | 546571440 |
| 7 | 16171736196 | 16215900059 | 14837449766–14857001378 | 44163863 |

All 21 kernel exits were zero and content matched. All 14 Vox
ownership and pixel audits passed with validation exit zero. Brave
validation exited 1 each time. Its first six PNGs were identical to
each other and differed from the pilot by 208176 pixels in the central
lead photo. Round seven differed by 277481 pixels across two photos.
Cross-engine references differed by 2421946 pixels. No retries or exclusions.

Start loads ranged from 198.48 to 265.46 on 18 CPUs during
17:50:26–17:57:18 MSK. Pilot, diagnostic and cohort guards adopted
20, 2 and 80 processes through shared PID registries without errors.
Peak sampled cohort RSS was 836157440 bytes. Pilot and diagnostic
drivers and guards exited zero. Cohort driver and guard exited 1.

## Diagnostics and broader checks

A separate --capture-reference with VOX_TRACE_EDGE_READS=1 logged
26312 shared reads of border sets and 26056 absent outlines.
JavaScriptCore initialized and thread tracing recorded 4946 JavaScript
execution and binding stages. dotcom-bootstrap.js failed CORS and
NGAS timed out. Script parity remains unverified. The same binary
reached BBC Home through the live proxy with complete readiness and
87 headlines. This six-second diagnostic logged 66554 shared border
sets and 65908 absent outlines. Browser and guard exited zero.
This establishes live coverage only.

Both SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh runs exited
1 with stable executable hash. All 11 actual PNGs matched byte for byte
between modes. Seven matched upstream exactly. Canvas-text passed with
2033 differing pixels. Inline-node (6106), ordered-list (2345) and
text-decorations (9976) exceeded upstream tolerances in both modes.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | 65d729f671bac370f2492efb096eb3737c8dd1a39c3ba453d18cafbba9d3305a |
| Replay HTML | 27e38285dc8d048a7193fd1b1db8f9b8ca55623115c30e9247bbb74f140f2c5c |
| Pilot Vox | 98f5462a3bb10d60e0b52141e1052e1ea9b93e95f2ddfd5ad72a6f74e057bf6f |
| Build inputs | b249a0004102b75833dfc49717ba0af3db6b16d6d98c28109a977db0ec36e84c |
| Compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Probe source | ce061d348826b34ab22d8f89ab5419ecd332828d238deadae28df5b4f790f18d |
| Projection probe source | 85fa32079dced3c1c595a1b631b83bfb50cba330a467c00ef77e20cfd8245758 |
| probe | 8be5225fdb70618cccd20c184ab96ab784309a1ffaa6af6d59b4feb7203056f0 |
| full | 9b1a44d42b012afa58565ef09145d95fd56cfee68d639070734a61bdd2b827c2 |
| raw/manifest.json | 0faeb7828b3dab9e6f206cdbae430f7f928d35ba1954fb2dd2d807bfa044e678 |
| frozen/manifest.json | a868727d0b9fdd62647e7247ee7724e8e0034007c9f8ca04711ea8bd8566627f |
| refs/inputs.json | 6e70c3f51bebff4820615d43390cf26087b3177191b6544594101411555c1a76 |
| cohort/inputs.json | 01d4006d6b183fc815eed26ea80cc64484f9c68b5e4b73ee836d48988e7ecebf |
| cohort/pairs.json | 34963de848a6ba7cb6b0427341230a72a7c91622fd9a264fdbf875e703aa0333 |
| refs/vox-0/document.png | b698534712dfe214358ca58283cbc3ff447957fb49f7dc65cf8e36a0f170b65d |
| refs/brave-0/document.png | 8115e3f9138afd00db13511abd5ddd2d9d5b2fa730ca319a40c7ce5751e4f79d |
| refs/firefox-0/document.png | 237606511b6331d44336ce72fa358553ba78e1d343dae90c1f07820ebff32915 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox | 871a5c0dba36ee19f1ce7e225f8637e2a99d777a8eb42962799e0e920f43c6bb |
| VoxAdblockWorker | 542832b9ef8b13b48abe00d37eb205f25b1a3bcac829e47d1078efb4af7936c6 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
