# BBC timer integer conversion, 15 December 2026

The initial six-second live proxy trace recorded 577 HTML timer tasks.
Commit aaaf71ba5 truncates signed 32-bit timer delays and cancellation
IDs after JavaScriptCore number coercion. It checks the range before
casting. Nonfinite and out-of-range inputs still use WebIDL conversion.
VOX_GENERAL_TIMER_LONG=1 forces that conversion for every input.

## Focused checks

In browserjs/, timer_long_test.v passed under -prealloc -gc none,
including signed boundaries, fractions, wrapping, NaN and infinities.
timer_host_roots_test.v passed with default GC and -gc none. It covers
single coercion, cancellation with a wrapped ID, callback argument
counts and root lifetimes. Each test ran with both conversion paths.
The staged compiler used the production module path and
`-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf
-d vox_ui2 -skip-running`. All compiler, test and guard exits were zero.
Execution guards used 3 GiB and compiler and browser guards used 12 GiB.

A temporary preallocated test measured 4096 conversions of i + 0.75
and then ran 32 batches of 100 JavaScriptCore setTimeout calls with
250 ms delays. Each batch drained via run_all_timers. All runs checked
the conversion sum, empty map and 3200 callbacks. The test source and
binary held their hashes. All four processes and guards exited zero.

| Calling-thread instructions | Control | Candidate | Candidate | Control |
|---|---:|---:|---:|---:|
| Conversions | 7596996 | 272115 | 272115 | 7558297 |
| JavaScriptCore timer workflow | 238187040 | 232348315 | 230492580 | 236788756 |

The timer workflow median fell 2.55% in this isolated test without -prod.

## Launch through document PNG

HTTP proxy 127.0.0.1:52610 supplied the homepage and private cache
with eight prefetch workers. tools/page_archive.py sealed 536 responses
including the malformed Freight URL's 404. tools/bbc_replay_clock.py
fixed Date, [increasing timer work](BBC_TIMER_WAKEUPS.md). Original
scripts ran over original-origin SOCKS/TLS replay without forwarding.
Fresh processes used private profiles and caches, a 1024×768 document at
2× and two seconds to settle. OS filesystem and shader caches persisted.

Exclusive coalition counters include startup, target or window setup,
readiness polling, owned services, exited helpers and PNG encoding.
Exited helper identities are unavailable. Vox ends before disk write,
Brave includes CDP delivery and Firefox brackets WebDriver delivery.
Audits, teardown, replay, GPU execution and outside services are excluded.

tools/bbc_three_browser_instructions.py --pilot-only recorded Vox
15649215007, Brave 14293506329–14318526063 and Firefox
48709608317–48712927392. Browser, driver and guard exits were zero.
Firefox lacks a separate kernel exit record. These single trials supplied
per-engine references. Body text SHA-256 was
3a816aa4ad9c97b45f85d53c8e9c155bc87ae5f37c83ffbb3d4d8894c7e8ba70
with 83 headlines. Vox reported three visible decoded images and each
peer two. Brave 158.1.100.62 and Firefox 162.0 used the
[same binaries as the prior comparison](BBC_TIMER_RECORDS.md).

The managed -prod parallel C build used 33 units. It compiled the
working source before commit, at dbb1f7c84, with stable build inputs.
A separate VOX_TRACE_TIMER_LONG replay logged
3813 direct conversions. Its 23731426792 instrumented instructions
are excluded. Diagnostic browser, driver and guard exited zero.
The diagnostic PNG matched the pilot byte for byte. JavaScriptCore
initialized and the trace contained 5883 JavaScript execution and binding
stages. dotcom-bootstrap.js reported a CORS error.

tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app ran under a shared publication lease
with pilot PNGs and a run_trial wrapper setting the control flag only
for controls. Runtime discovery ran separately. Odd rounds ran control,
candidate and Brave. Even rounds reversed order.

| Round | Control | Candidate | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15693974354 | 15507764585 | 14455686948 | 14468961343 |
| 2 | 15689247119 | 15723863302 | 14255631609 | 14284177139 |
| 3 | 15883245816 | 15700475676 | 14328491200 | 14330262851 |
| 4 | 15792453914 | 15545887240 | 14312324858 | 14336653933 |
| 5 | 15696840311 | 16011854022 | 14268270892 | 14268693364 |
| 6 | 15741272751 | 15914918018 | 14259851739 | 14292624229 |
| 7 | 15660744584 | 15931601257 | 14437773988 | 14468190257 |
| Median | 15696840311 | 15723863302 | 14312324858 | 14330262851 |

Candidate minus control median was +27022991 instructions (+0.172%).
The candidate won three of seven rounds. Maximum candidate over minimum control
was 1.0224. Candidate versus Brave lower median was +9.86%.
Maximum candidate over minimum Brave lower bound was 1.1232.
The 0.90 gate failed. Driver and guard exited 1.
Launches spanned 09:49:24–09:51:26 MSK
with one-minute loads 15.45–29.05 on 18 CPUs. Reference and cohort guards
adopted 20 and 79 processes. Peak sampled cohort
RSS was 858488832 bytes.

**Target missed.** The candidate used more instructions than control
in rounds 2, 5, 6 and 7. The median difference was smaller than the
variation across launches. The isolated timer improvement warrants
keeping the shortcut, but these measurements establish no page gain.

All 21 content audits passed and kernel exits were zero. Brave round
seven differed from its unchanged reference by 258744 pixels. That
trial exited 1 and invalidates acceptance. Every other trial exited
zero with matching per-engine pixels. The cross-engine references
differed by 2411155 pixels. No samples were excluded.

## Live and screenshot verification

The measured executable also reached complete readiness on BBC Home
through the live proxy, with 83 headlines and 756 direct conversions.
This six-second check used a fresh private profile and cache. Browser
and guard exited zero. It establishes path coverage only.

With SCREENSHOT_REUSE_PRODUCTION=1, both guarded compare_screenshots.sh
runs exited 1. The 11 actual PNGs matched byte for byte between arms.
Seven matched upstream exactly. Canvas-text passed with 2033 differing
pixels. Inline-node (6106), ordered-list (2345) and text-decorations
(9976) exceeded upstream tolerances in both arms. The executable hash
remained stable across live and screenshot checks.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | a93f423be69fb5124db9bc1c2edb1be3c8d1775d26c9761b12b92a775558383f |
| Reference Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Reference firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Reference Vox | 03887e714e3aeb2237407f8a382c839312486504cad2a9925235347fe73ca77b |
| Matched Vox | d8c45c13b83f41491a7c2d9bc4bcf691b47757fd8b5bea883dd1eda8d2cccef4 |
| Build inputs | 410ce6ac77f69ef673ca01a7f91b27b4ab45f00c72d3974c1e5092ddf5bb8051 |
| Compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| frozen/manifest.json | 2dc3b1bd7e36556b35d67adb656bfbf07ebc9cf9d96ff79d61f307a742b8ba84 |
| refs/vox-0/document.png | ea37f22f55634956f630d1f571aea63baa421034913ccd6d768bd90e74fb8e85 |
| refs/brave-0/document.png | 4504c6cc0e23a99f32c2fa82764cfc0fdd71ce8ff81c49a2ef43a210a58d537a |
| refs/firefox-0/document.png | 67dd188409091647a1a313b0e5a0f6b3e2598961f506754141e7ad1fa4cfb047 |
| cohort/inputs.json | 699d4c1a5e98ad0bdb89136698b2b67f56b1948faebe04b13cacfa82d53de15c |
| cohort/pairs.json | 9c53bfb6452f7475c9909fb7714ce36d0a4764c227222ff791b882807961a2ec |
| probe | e970c46700d2adae635acef587ffcfc47991c2f875422e6e4a87b674aa996cd9 |
| Test source | c091a09a1b2ddd53bc01e13a69e5778a88592d5244ee80c96415cd8893f4936a |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
