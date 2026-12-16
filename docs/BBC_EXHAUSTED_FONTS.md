# BBC fallback font measurements, 14 December 2026

## Workload

A six-second live capture through HTTP proxy 127.0.0.1:52610 and
eight-worker prefetch populated a private cache. tools/page_archive.py
and tools/bbc_replay_clock.py sealed 574 responses, including the
malformed Freight font URL's 404. Original-origin SOCKS/TLS replay
had no forwarding. Date was fixed at the document response time.
This affects author timers as described in [the timer report](BBC_TIMER_WAKEUPS.md).
Each browser launched fresh with an empty private profile and cache,
scripts enabled, a 1024×768 document at 2× and two seconds to settle.
OS filesystem and shader caches were retained.

Counts cover exclusive resource coalition creation through encoded
document PNG availability. They include startup, native target setup,
exited helpers and owned services. Vox stops before file write. Brave
brackets CDP delivery. Replay, audits, teardown, GPU execution and
outside services are excluded. These measurements cannot establish
isolated render time.

The instrumented tools/bbc_browser_instructions.py --capture-reference
--repeat 1 pilot recorded Vox 19174004806 and Brave 14415400606–14431092683.
Both browser, driver and guard exits were zero. Its PNGs remained fixed.
They differ across browsers at 2426413 of 3145728 pixels. Vox decoded
three visible images and Brave two. The text audit covered 86 headlines
and body SHA-256 a64cbac6cc62bfd1797fff5cd3cb0e0f5c4e22944b4f6af79392164e7242d7fa.

| Input | SHA-256 |
| --- | --- |
| Original HTML | 855c636530b5974b4a3f0df591112ca770ee2389eca1d145c0aa406598e936fd |
| Fixed manifest | effbfc686c45e6df9aca01c97a20e6819dfdad77aad19ce9fd3f8ba6554a7a0a |
| Pilot Vox | 7d3e602a5e6323864feca2cfd434ff7176d4a4562f62208dbf436b04266d872f |
| Vox reference | 97df44694d1b1510e28870639576aa6b481af3b91f0b73484fc29b4d638a3f37 |
| Brave reference | 34b5c29644abe9a17e60ecb6104b5eca21d75341353f74fc766211780b5995aa |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |

The driver used --archive, --output, --timeout 65, --repeat 7,
--control-vox-app Build/v/Vox.app, --expected-vox and --expected-brave.
A run_trial wrapper set VOX_RETAIN_EMPTY_FONT_BLOCK=1 only for controls.
Only runtime discovery and validation added font display, document layout
and load stage diagnostics. The driver held a canonical bundle lease,
verified hashes throughout and used the same private PID registry for
--memory-guard-registry and the 12 GiB guard's --adopt-pids-from.
The host had 18 CPUs. Vox builds used -prod with 33 parallel C units.

## Visible fallback

7d1db5b2e keeps status and set events asynchronous when there is no
loader, but no longer blocks rendering. Vox still lacks local() support
for BBCReithSans-fallback's Arial source. In separate diagnostics the
control ran a 420/415 million instruction layout after failure. The
candidate avoided that style pass but the following image layout cost
532/524 million instructions. The global font generation still changed.

| Round | Control | Vox | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 18565546414 | 18721444644 | 14681968945 | 14709895961 |
| 2 | 18685713383 | 19085497091 | 14558427990 | 14567561513 |
| 3 | 19261054946 | 18784177414 | 14440731934 | 14459791961 |
| 4 | 18821260007 | 18644089171 | 14235480285 | 14273024863 |
| 5 | 19025012826 | 18720375218 | 14302723206 | 14316682289 |
| 6 | 18885083706 | 18880743264 | 14176861381 | 14186174673 |
| 7 | 19034861803 | 19004947445 | 14362356224 | 14365706889 |

Medians were 18885083706, 18784177414 and 14362356224–14365706889.
Vox used 0.53% fewer instructions at the median and regressed in rounds
one and two. Worst Vox / lowest Brave was 1.34624. One-minute load
ranged from 9.95 to 63.77 at trial starts, 18:10:14–18:12:29 MSK.
Concurrent compilation and variation limit attribution.

All kernel exits were zero. The only failed trial was Brave round three,
238625 pixels different. All content audits passed. Driver and guard
exited 1 with 79 adopted processes, no adoption error and peak sampled
RSS 904216576 bytes. This cohort fails acceptance.

Build from dirty a45ba61e3 verified at 7d1db5b2e.

| Input | SHA-256 |
| --- | --- |
| Vox | a6469aaff815860d4d684833b6add63dd2f9c2a17501486000d65a21b01f1695 |
| Build inputs | 9c97510bdb773d462669a29bdd22ce9abe1834301b901c67c8e10b84aa2924f0 |
| Runtime library manifest | 868d56c78c5e7ce5067e2fe25b75e9fa5f4df77de8b4f49da6b1db9c89599778 |
| Benchmark inputs | ebb34d1048f4aa0172314fbdcf2778d4bdf2027e553219cd8b037a4d653068c6 |

## Retaining intrinsic geometry

8430374c6 allows reuse across a single generation only when the
exhausted source was the only pending face on every affected cached
list, with a concrete visible fallback and no competing range.
Expired cascades are still retired. The same control switch restores
both original behaviors. Discovery also traced JavaScriptCore timer
dispatch in this cohort.

| Round | Control | Vox | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 18538790413 | 18385164584 | 14727136349 | 14754260897 |
| 2 | 18668672709 | 18725517713 | 14291481320 | 14313623813 |
| 3 | 18831401944 | 18394266572 | 14308208957 | 14338697121 |
| 4 | 18860273946 | 18394300056 | 14278825967 | 14307063251 |
| 5 | 18721411001 | 18618178240 | 14243085553 | 14273792418 |
| 6 | 18880902913 | 18582678437 | 14258031143 | 14275275933 |
| 7 | 18716395107 | 18538699145 | 14431671460 | 14445581997 |

The combined change reduced median instructions from 18721411001
to 18538699145 (0.98%). Six pairs improved and round two regressed.
Brave medians were 14291481320–14313623813. Worst Vox / lowest Brave
was 1.31471. All Vox captures matched. All content checks passed and
kernel exits were zero. Brave round four differed by 240 pixels, so
the cohort fails both the pixel and instruction gates. No trials
were dropped. Driver and guard exited 1 with 78 adopted processes,
no adoption error and peak sampled RSS 905314304 bytes. Trial starts
had one-minute load 8.56–12.77 during 18:16:33–18:18:36 MSK.

Separate discovery and validation runs logged 375 and 364 geometry
reuses in Vox and zero in controls. First image layouts cost 237 and
230 million instructions. The control style passes cost 414 and 415
million. Image completion batches varied. The same-binary comparison
measures the combined change. It cannot isolate either component.

Build from dirty 8430374c6 verified at 45a0ba7c9.

| Input | SHA-256 |
| --- | --- |
| Vox | bb77fc4f228d9cdedc60328922492674e463bb9fb12fb117f4ebaf4b8b4d65da |
| Build inputs | bc59361e99e648d3a85b7a465e66c1cb820e2bf45c0088567bf1491163a8f265 |
| Runtime library manifest | e3ac7c6b0b24df386478fb81595b561f39dc43b5cf846a752f0ea5e11a6b2444 |
| Benchmark inputs | e6c7e80fa229a3ebdb86757b6c70c37a899e2cd840a10f06fbd7a7aca4fca20c |

## Checks

V 0.5.3 4f0af06 compiled css/font_loader_settled_test.v,
css/swap_fallback_test.v and layout/intrinsic_font_reuse_test.v with
-memory-limit 10G -enable-globals -d vox_ui2 -w -skip-running -o CHECK
and the repository and Build/v/modules on the module path. Default GC
tests ran under 3 GiB guards. Compilers, tests and guards exited zero.

On the second build, a guarded tools/bbc_three_browser_instructions.py
--pilot-only run recorded Vox 18577953306, Brave 14334230652–14357931987
and Firefox 162.0 through WebDriver PNG delivery 47787536131–47801271587.
All content checks passed, both existing references matched exactly,
and browser trials, driver and guard exited zero. Firefox decoded two
visible images. Its executable SHA-256 was
6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c
and its pilot PNG SHA-256 was
0bdf8636d4ed9e2b4e5c05fc92ed18a3279c4e8e72b2042fb0c727362e70da0b.
There was no prior Firefox reference for this fixture. This single
diagnostic is excluded from the medians.

The first live diagnosis and the second build's initial live check used
a 1024×796 document because the private profile had an 84 pixel toolbar.
A corrected second-build run with --window-width 1024 --window-height 852
verified 1024×768 at 2×. All used VOX_PROXY=http://127.0.0.1:52610,
private caches and profiles, six seconds of settlement and guarded
document-only capture. Browser and guard exits were zero. Both second-build
checks reached complete with 87 headlines and 121 images, with 228 and
198 geometry reuses respectively. The live page changed, so no live
performance gain is established. Replay and live audits confirmed configured
and running JavaScriptCore, including script execution and native timer
dispatch. NGAS dotcom-bootstrap.js failed CORS on both and timed out live.

Guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh produced
byte-identical actual PNGs across the two builds in all eleven cases.
Seven matched upstream. Both comparisons and guards exited 1 with
inline-node differing by 6106 pixels, ordered-list 2345, text-decorations
9976 and canvas-text 2033, as in the timer report.
