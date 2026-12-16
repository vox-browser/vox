# BBC JavaScriptCore DFG warm-up, 15–16 December 2026

Commit 9b10d17d0 delays optimizing compilation on macOS. The three
JSC_thresholdForOptimize options AfterWarmUp, AfterLongWarmUp and
Soon change from 1000 to 10000. If the caller specifies any of them,
Vox leaves all three alone. Baseline warm-up stays at 10000 and FTL
warm-up at 1000000. This applies to all macOS pages. A moderately hot
function may run longer at baseline speed. Sustained throughput and
other sites are unverified. An [earlier ChatGPT experiment](CHATGPT_BRAVE_INSTRUCTIONS.md)
found no clear improvement with longer DFG warm-up.

**Vox still uses more instructions than Brave.** All seven production
Vox and Brave rounds passed ownership, content and per-engine pixels.
Median Vox was 15067002515 versus Brave lower bound 14319875726,
5.22% above Brave. Highest Vox / lowest Brave was 1.0782 against
the 0.90 target. One additional old-policy control failed ownership.
The six matched controls gave medians of 15309106959.5 old and
15067339056.5 new, a 1.58% reduction. Four paired changes favored
the new policy with median change −339375827.5. This is diagnostic
evidence under contention. It does not establish a render time gain.

## Protocol

Same launch-through-PNG scope as the [link checks](BBC_LINK_MATCHING.md).
HTTP proxy 127.0.0.1:52610 supplied https://www.bbc.com/ and the
private resource cache. Eight-worker curl prefetch, page_archive.py
and bbc_replay_clock.py sealed 580 responses including a malformed
Freight 404. Fixed Date [affects timers](BBC_TIMER_WAKEUPS.md).
Original scripts ran at original origins over SOCKS/TLS replay without
forwarding. Replay missed site.webmanifest and the pilot also missed
apple-touch-icon.png. Fresh processes and private profiles/caches,
retained OS caches, 1024×768 at 2×, two seconds to settle, Vox
offscreen and Brave on the secondary display.

Exclusive coalition counts include startup, window and target setup,
owned services, exited helpers, readiness polling and PNG encoding.
Individual exited helper identities are incomplete. Vox ends before
disk write, Brave includes CDP delivery and Firefox brackets WebDriver
delivery. Audits, teardown, GPU execution, outside services and
replay are excluded.

tools/bbc_three_browser_instructions.py --pilot-only recorded Vox 0.1.9
15214843473, Brave 158.1.100.62 14722733891–14746626147 and Firefox
162.0 45821179591–45821508661. The drivers reported zero exits,
with no separate Firefox kernel status. All agreed on 88 headlines
and body text SHA-256
7bcd8c724caba937fd202e932498a69a62b8d505bad531ab76b102ab2086dc75.
Visible decoded images numbered 3, 2 and 2. Cross-engine references
differed by 2446825 pixels.

Under shared publication leases, tools/bbc_browser_instructions.py
--repeat 7 --timeout 90 --control-vox-app Build/v/Vox.app used both
pilot PNGs unchanged. A run_trial wrapper set only the three DFG
options on the indicated Vox arms. Even rounds reversed column order.
Each cohort used one -prod -parallel-cc binary with 33 units and
verified build inputs. The shared browser changed between cohorts.
Compare within each cohort only. No retries.

## A. Default 1000 versus explicit 10000

Six of seven paired changes favored 10000. Medians fell 1.44% from
15314723782 to 15094396638, median paired change −283061028. Brave
median lower bound was 14315133891 and worst ratio 1.0630. Brave
round five failed reference validation by 79870 pixels, exit 1.
23:46:23–23:48:30 MSK, one-minute loads 14.74–28.36.

| Round | Control | Candidate | Brave | Candidate minus control |
|---|---:|---:|---:|---:|
| 1 | 15314723782 | 15153539515 | 14406322666–14406322666 | -161184267 |
| 2 | 15359982510 | 15076921482 | 14336680032–14337075044 | -283061028 |
| 3 | 15045239425 | 15094396638 | 14283194097–14307768399 | 49157213 |
| 4 | 15390021135 | 15092252120 | 14289431789–14294947594 | -297769015 |
| 5 | 15286412510 | 14901424804 | 14331842465–14331842465 | -384987706 |
| 6 | 15255156378 | 15095978972 | 14254923315–14255692438 | -159177406 |
| 7 | 15502170336 | 15128764552 | 14315133891–14342810612 | -373405784 |

## B. Explicit 10000 versus explicit 50000

The six matched rounds split evenly. Medians rose 0.12% from
15010016975.5 to 15028475599.5. Median paired change was −30271608.5.
All seven candidate and Brave counts gave 15008812917 and
14233243313 medians with worst ratio 1.0723. Control four failed
ownership for coalition 188985 when Discord screenshot process
39309 vanished during verification. 23:51:25–23:53:26 MSK,
one-minute loads 11.57–19.11. The larger delay was discarded.

| Round | Control | Candidate | Brave | Candidate minus control |
|---|---:|---:|---:|---:|
| 1 | 15048937926 | 15201349433 | 14301053458–14302684336 | 152411507 |
| 2 | 15037955786 | 14894632964 | 14233243313–14234516093 | -143322822 |
| 3 | 15257392004 | 15170114035 | 14267267794–14289001954 | -87277969 |
| 4 | unavailable | 14913579588 | 14320824498–14327996400 | unavailable |
| 5 | 14904735030 | 14780570394 | 14178859588–14199809152 | -124164636 |
| 6 | 14982078165 | 15008812917 | 14175929109–14186240981 | 26734752 |
| 7 | 14973934993 | 15048138282 | 14215354873–14220414779 | 74203289 |

## C. Explicit 1000 versus installed default 10000

The candidate had no JSC environment overrides. Control six failed
ownership for coalition 189051 when GitHub code-cache helper 55533
was found in coalition 88610. 23:56:39–23:59:06 MSK, one-minute
loads 11.46–43.64.

| Round | Control | Candidate | Brave | Candidate minus control |
|---|---:|---:|---:|---:|
| 1 | 15302528801 | 15318792355 | 14571056634–14583674761 | 16263554 |
| 2 | 15315685118 | 15368534129 | 14378164268–14400770123 | 52849011 |
| 3 | 15428154361 | 15067675598 | 14312133126–14312654002 | -360478763 |
| 4 | 15237356465 | 14729423267 | 14375359018–14377740955 | -507933198 |
| 5 | 15193937513 | 14799847534 | 14289754432–14291466838 | -394089979 |
| 6 | unavailable | 15049002977 | 14319875726–14324066836 | unavailable |
| 7 | 15385275407 | 15067002515 | 14253516835–14277248110 | -318272892 |

Both failed controls had validation exit 1 and cleanup kernel status
15. All other launches had zero kernel exits and exact content.
All remaining validations exited zero except Brave A5. All cohort
drivers and guards exited 1. On 18 CPUs the 12 GiB run_memory_bounded
guards adopted 76, 78 and 75 processes through shared PID registries
without errors. Peak sampled RSS was 887848960, 926171136 and
940654592 bytes. Pilot and six diagnostics adopted 20 and two each
without errors, with driver and guard exits zero.

## Separate diagnostics and functional tests

--capture-reference --reference-engine vox --repeat 1 with
JSC_dumpOptions=2, JSC_reportCompileTimes=true and load-stage logs
confirmed the three requested values and all JIT tiers enabled.
JavaScriptCore initialized in all six captures. Counts of intact
compilation log markers can miss interleaved lines. The instrumented
counts include tracing and are excluded from the comparisons.

| Arm | Baseline | DFG | FTL | Instrumented launch |
|---|---:|---:|---:|---:|
| A control | 360 | 365 | 3 | 24289377036 |
| A candidate | 366 | 213 | 2 | 23384813681 |
| B control | 342 | 195 | 3 | 23602454248 |
| B candidate | 349 | 77 | 3 | 22784867640 |
| C control | 340 | 353 | 2 | 24003295969 |
| C candidate | 349 | 199 | 3 | 25525051682 |

BBC bootstrap failed CORS and NGAS timed out in A. Full script
parity is unverified. Six-second live proxy captures with A candidate
settings and C defaults both reached complete with 88 headlines.
C logged 221 DFG compilations. All live browser and guard exits
were zero.

script/javascript_startup_test.v passed under default GC and
-prealloc -gc none using the staged compiler, production module path,
-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf
-d vox_ui2 -skip-running and separate 3 GiB guarded execution.
Option dumps confirmed all three 10000 thresholds. Overrides, a real
JS loop, WebAssembly and Intl passed. Compilers, tests and guards
exited zero.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh and its guard
exited 1 for both arms of A and C. Each pair had 11 byte-identical
actual PNGs. Both policies failed inline-node (6106 differing pixels),
ordered-list (2345) and text-decorations (9976).

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | 795f3af9562b83aeab2ae47fb7ab71ab6d0f6a33c258441fc77a88a529067d6c |
| Replay HTML | 1c68af5b7a8d40f241565b19dfec2d325e82c0ed5916de1c1c1cf69afa7ede30 |
| Pilot Vox | 7742e8d063460f31d9db3d13f70b2910aa2e5268bcce4a3d522a97b747723207 |
| A Vox | 7742e8d063460f31d9db3d13f70b2910aa2e5268bcce4a3d522a97b747723207 |
| A inputs 55f989b75 to 55f989b75 | 22f3c0fcc147a5f1908d65f95c324ac68c7ca319ecd6c6702a71300e21813e33 |
| A compiler | d797ea7481123d9f7cf4634c913193ea7a06a5c14c8b3bc1913ba3b406e1c134 |
| VoxAdblockWorker | 930a746b06a8530e88dfa95121f9eb1d68c51d3503b1d3e142e918aa2a1302a2 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib | 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650 |
| B Vox | da51b087e84885a8beb28053732e02fa1ec48019b0f23f4622f0129ccd8a28ec |
| B inputs 3caafca68 to 3caafca68 | 39c705d5daa8e494bbd6d4228a62be89219418943898f0f60dc7589f8784910b |
| B compiler | d797ea7481123d9f7cf4634c913193ea7a06a5c14c8b3bc1913ba3b406e1c134 |
| C Vox | b7a058b13c55cf9fa8a2e670d22130070d0020ecf5e4bdb4c38de9d217a9b607 |
| C inputs 37b0797ae to 9b10d17d0 | 97f014ab007dc3a2804d8f6d1eae7fbf1bd9b655ecc81bbf9ceaebd6def95ff9 |
| C compiler | d797ea7481123d9f7cf4634c913193ea7a06a5c14c8b3bc1913ba3b406e1c134 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| raw/manifest.json | 584adb2a27dbbd8bcea1a647a24bd099e2d65cfab224e084584cd5451fc56041 |
| frozen/manifest.json | 7c8d3d7ebd19d8cf3a36c3c3602cc18d60a4ede7b140cc9a2c7e3569c05fc3a9 |
| refs/inputs.json | a7ba125f38dfaf381dc4ba275ad41029170185d908e64ace57ac65f432bd631c |
| refs/vox-0/document.png | 51be3953e857473e5d9db8ea2b31100ce5151ee6461fff6f3dc13af0af817983 |
| refs/brave-0/document.png | 102e8c0e5554184ceb99d0426c146fcd9cbffcf817667e45ec85379d205a2730 |
| refs/firefox-0/document.png | 2d89080831bd8609e6d67c67260d63f18f8a86b60899baab525fa4421c759fa3 |
| cohort/inputs.json | cf81a7d7f5db32f607c62ebaf3e41c7de5793ea5c590276b071955f7efc68627 |
| cohort/pairs.json | 7926efdb7fd11243a422e8fb5e79195204766afaab4f05216f232b7a997ca46a |
| step/inputs.json | 528b24e130edafbab71487a36be54b76cce56c6446efc1a5a41dd8086108002f |
| step/pairs.json | 16f9ab8fad527b7cab70d13f26c64f2f0c0c3a5343d3a71db07560a60cbe5ee7 |
| finalrun/inputs.json | eb59cba8b9c5a82ee0be932a4fd67bf4ef7b38fde0c3f87b548d4b700cb022bb |
| finalrun/pairs.json | de312e64e3f39871fbd794fa8f4ac7e850cfb52f58d7687d0a29b9d47481a423 |
