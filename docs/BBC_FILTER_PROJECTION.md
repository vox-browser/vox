# BBC paint projection and CSS cache follow-up

28 December 2026, MSK. The benchmark has **no qualifying win**. Its unit is
retired CPU instructions from a fresh launch through document PNG capture.
This includes startup and window setup and cannot measure isolated rendering time.

## Change and checks

The first live https://www.bbc.com/ capture and stage diagnostic used
VOX_PROXY=http://127.0.0.1:52996, private caches and six seconds of settling.
Both exited zero under the memory guard. With VOX_DIAGNOSTIC_THREAD_LOAD_STAGES
and VOX_DIAGNOSTIC_LOAD_STAGES, the main thread recorded 12059310226
instructions. Exclusive costs included 1093202872 for 18 paint projections,
1275176976 for 11 flow layouts and 1045188249 for 2844 style constructions.
The launch coalition was shared, so these diagnostics are outside the comparison.

Commit 014a5e63e checks both computed filter lists once per box and skips
resolution for empty lists. The same check determines color context demand.
The independent resolution path remains available with VOX_REPEAT_PAINT_STYLE_CHECKS=1,
which also changes overlay checks and cannot isolate this optimization.

The initial default compiler job was interrupted without an exit receipt.
After strengthening the getter assertion, the staged V compiler used
`-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf -d vox_ui2`
with production module paths and `-skip-running layout/paint_color_context_demand_test.v`.
Default GC and `-prealloc -gc none` builds each ran with the repeat flag set
to 0 and 1 under 3 GiB guards. Both compiler, all four test and all guard
exits were zero. Cases include missing cache, transforms, explicit none,
backdrop filters and gradients.

For [the earlier CSS change](BBC_CSS_CACHE_READS.md), xcrun llvm-objdump
on the cssrun Vox binary showed no ARM64 bl instructions in position,
writing_mode, contain, appearance, isolation or continue_value.

## Workload and boundaries

Proxy acquisition supplied 621 responses and the native cache supplied 14.
tools/page_archive.py and tools/bbc_replay_clock.py sealed 635 responses,
including a font 404. Original-origin SOCKS/TLS replay never forwards misses.
The page has 92 audited headlines. Author scripts are enabled with Date fixed
to the HTTP date, which can [affect timers](BBC_TIMER_WAKEUPS.md).
Vox uses JavaScriptCore. Each trial gets a fresh profile and browser cache.
OS caches remain warm or cold as found. The document is 1024 × 768 at 2×
with a two-second settle. Vox captures offscreen before file write. Brave
uses the secondary display and includes CDP delivery. Firefox includes
Marionette delivery. Check pixels against each engine's own original PNG.
There is no cross-engine pixel equality claim.

Exclusive coalition counters include exited helpers and owned services.
Individual exited identities may be incomplete. GPU execution, outside services,
the proxy, later audits and teardown are excluded. The 18-CPU host was busy.
The shared publication lease and input checks pin builds during each run.
All pairs use tools/bbc_browser_instructions.py with `--archive full --timeout 180
--repeat 7 --expected-vox refs/pair-1-vox/document.png --expected-brave refs/pair-1-brave/document.png`
and matching driver and guard PID registries under the 12 GiB guard.
Vox runs first in odd rounds. Acceptance requires seven complete valid
pairs and maximum Vox at most 90% of minimum Brave lower bound. Descriptive
statistics include all available launch intervals, even failed pixel checks.
No alternating Vox control and candidate trials isolate a source change.

## References and pilot

Vox 0.1.9, Brave 159.1.101.67 and Firefox 162.0.2. Reference capture
(`--capture-reference --repeat 1`, JSC_reportCompileTimes=true on Vox)
recorded Vox 16974733378 and Brave 15077095217–15093372819.
Browser, driver and guard exits were zero, with eight adopted processes.
The reference audit showed an initialized JavaScriptCore context, 817
JSC optimization log entries and a BBC bootstrap CORS failure.

A separate CSS build live check via http://127.0.0.1:53164 with private
caches, a six-second delay, JSC_reportCompileTimes and
VOX_PAINT_STYLE_CHECK_DIAGNOSTICS reached BBC Home, ready state complete,
with JavaScriptCore initialized and 857 optimization entries. Browser
and guard exited zero. The bootstrap CORS error and NGAS timeout preclude
a full script parity claim. At least 54000 cached checks ran on this older
build, which predates the new skip.

The CSS build's tools/bbc_three_browser_instructions.py --pilot-only run
recorded Vox 16742890784, Brave 16537018155–16539885161 and Firefox
46478993460–46488908391. Browser, driver and guard exits were zero, with
20 adopted processes. Firefox lacks a separate kernel exit status and a
repeat pixel check. This single pilot cannot establish a ranking.

## Interrupted CSS build series

Round six stopped after the Brave PNG without a completed result. Browser,
driver and guard status for that interruption are unavailable.

03:18:59–03:22:01 MSK, one-minute load 144.37–167.35.

| Round | Vox | Brave interval |
|---|---:|---:|
| 1 | 16998231392 | 14349060366–14356118172 |
| 2 | 16860603253 | 14215329370–14230601458 |
| 3 | 16798414551 | 14097059543–14104251283 |
| 4 | 16760985965 | 14321344535–14325072918 |
| 5 | 17034944642 | 14163291219–14168324966 |


All completed browser exits and audits passed.
Available Vox and Brave lower medians were 16860603253 and 14215329370 (+18.61%).
Maximum Vox over minimum Brave was 1.2084. The 10% target requires 10 × 17034944642 ≤ 9 × 14097059543.

## CSS build series under concurrent compilation

04:35:40–04:42:51 MSK, one-minute load 172.67–298.79.

| Round | Vox | Brave interval |
|---|---:|---:|
| 1 | 17353967046 | 14635062157–14643333080 |
| 2 | 16503118843 | 13859311617–13870936542 |
| 3 | 16911603158 | missing |
| 4 | 16850760642 | 13909845905–13923707887 |
| 5 | 16658826193 | 14173613436–14254085421 |
| 6 | 16924406851 | 13755168935–13763629646 |
| 7 | 16843113866 | 14096541669–14133865626 |

brave 3 exit 1, kernel 512, Brave exited unsuccessfully, pixels differing unavailable.

brave 5 exit 1, kernel 0, Captured document differs from its unchanged pixel reference, pixels differing 14622.
Other browser exits and audits passed.
Available Vox and Brave lower medians were 16850760642 and 14003193787.0 (+20.34%).
Maximum Vox over minimum Brave was 1.2616. The 10% target requires 10 × 17353967046 ≤ 9 × 13755168935.
Driver and guard exit 1, 62 adopted processes and peak sampled RSS 884932608 bytes.
The cross-browser reference comparison differed at 2458216 of 3145728 pixels.
Round three Brave had only a navigation interval of 7850910427–7856704499. It cannot replace a launch interval.

## Validation still outstanding

The CSS build's `SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh`
baseline passed eight of eleven cases. The suite and guard exited 1.
inline-node differed at 6106 pixels, ordered-list at 2345 and
text-decorations at 9976. No references or allowances changed.

The managed worker built 20261228-042912-db3249cc and 20261228-044429-8474a3a9
with the filter change. Both builds and smoke checks exited zero. Both
receipts marked the outputs superseded because build inputs changed during
compilation. The published bundle still lacked 014a5e63e when the ancestry
check stopped the benchmark wrapper (exit 2). There are no filter-build
production diagnostics, screenshot results or browser measurements here.
A stable publication is needed for those checks and a matched comparison.


## Production builds

- refs — 612f921f4d, dirty True, prod True, parallel C, 33 units, Vox e25567bca46d
- cohort — 5f7f816da2, dirty True, prod True, parallel C, 33 units, Vox 1a3049207fd3
- trio — 5f7f816da2, dirty True, prod True, parallel C, 33 units, Vox 1a3049207fd3
- cssrun — 5f7f816da2, dirty True, prod True, parallel C, 33 units, Vox 1a3049207fd3
- csslive — 5f7f816da2, dirty True, prod True, parallel C, 33 units, Vox 1a3049207fd3
- before — 5f7f816da2, dirty True, prod True, parallel C, 33 units, Vox 1a3049207fd3

## SHA-256

Identical files appear once under the first listed run that used them.

| Input | SHA-256 |
|---|---|
| refs Vox | e25567bca46d6b931c903dece522c943b1388c71c362ff33b38cbf169939fba3 |
| refs compiler | 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5 |
| refs build inputs | 05d4136c9f6154019bc939c811dc7faafc5ca097867eaf5640c4ac3e70ef3253 |
| refs Brave Browser | d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb |
| refs VoxAdblockWorker | 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5 |
| refs libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| refs libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| refs libVoxSnapshotDeflate.dylib | a109c1b4e737db66e48ca1c247177a1f7bab7e973a387bd82b33cc93133bb6ac |
| refs libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib | 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650 |
| cohort Vox | 1a3049207fd3cfe685b36188a3cae72ca9c7076664cee49dae50434e9d9fe67c |
| cohort build inputs | 3883d5b7c69519403dbd58b6e29b1a618156be16df122b50a72b5f1e4e014811 |
| trio firefox | 4bc47f7801ecdc1052691f00c2f7a60d960fb299d727e9570e16a9e5d87cbbce |
| full/manifest.json | ee970990e3155a0ff2aa4076f72ad3d0455234f332feab24a702e0d6fa382662 |
| refs/pair-1-vox/document.png | b737f0c2fc0a36bfe16988549c9679b45441c4d42aa3238f47d92e3cac1f9e43 |
| refs/pair-1-brave/document.png | 51334b86a5f81c6d3018e5b5a474cf3f1ec07e9bd6fd31fd5b4e96bf780c1ec3 |
| trio/inputs.json | 1a41d4b94a72ba7c072739f185607e346b49cf31cb9346161a0123d244cc3aac |
| cohort/inputs.json | 73d1fef64148df1814d32e725435a05ec55f3bf41eeeb0a63a2069f8b680a4d1 |
| cohort/pairs.json | fdc012eeff7f44bb6154571acca16e2a216759e63dc4950ec66a7c412c614e00 |
| cohort/runtime-libraries.json | 0a8d2652c4a29dec1cfb5dd7769f5a250fc5d70da8dd3766270ddc796801495b |
| cssrun/inputs.json | cd0380f1d285962328c952ef642398c00fb998de38bef5361f15fcbc805870f9 |
| cssrun/pairs.json | 9bb36c655217868edf3d58a05875d901f2719fe2ece864a4f8ab5a5f566b5d5d |
| cssrun/runtime-libraries.json | 8f7b259359218baca9dfc16dfe5030ef1137b1e3565456e9d061c213c9c7eb82 |
| Original HTML | d8569448b6779ac29ac2a5342d8b00c014a7aeb3d31f8a8699e310dc2f96378d |
| Replay HTML | f08773e4bdbae438cf26785a455532f968967b10170157662a5a56150c089d2f |
