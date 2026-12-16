# BBC shaping font lookup, 15 December 2026

A sample during a six-second live proxy capture showed string comparisons
in ShapingCache.font_index. Commit 597bd68b9 checks the most recently
matched slot before walking the font array. The first slot already gets
checked first. The hint retains only an integer and validates bounds and
the entire key on each use. A miss falls back to the original search.

## Checks and protocol

The staged V compiler built platform/platform_test.v with -enable-globals
-memory-limit 10G -cc clang -skip-running. The new test exercises equal
keys in distinct allocations, recency, deletion, shifted slots and reuse.
platform/shaping_cache_arena_test.v additionally used -prealloc -gc none
-d vox_js_heap. Both ran with VOX_SHAPING_SLOT_DIAGNOSTICS=1 and again
with VOX_LINEAR_SHAPING_FONTS=1 under 3 GiB guards. All compiler, test
and guard exits were 0.

The live capture and eight-worker prefetch used HTTP proxy 127.0.0.1:52610.
tools/page_archive.py and tools/bbc_replay_clock.py sealed 587 responses
including a malformed Freight URL returning 404. Original scripts ran
at original origins over SOCKS/TLS replay without forwarding.
[Fixed Date increases timer activity](BBC_TIMER_WAKEUPS.md).

Exclusive coalition instructions cover fresh launch, window setup,
owned services and exited helpers through encoded document PNG. Vox ends
before writing the file. Brave brackets CDP delivery and Firefox brackets
WebDriver delivery. External services, GPU execution, replay, content audits
and teardown are excluded. Each launch used a private profile and cache,
retained OS caches, a 1024×768 document at 2× and two seconds to settle.
Browser drivers used 12 GiB guards with PID adoption.

tools/bbc_three_browser_instructions.py --pilot-only supplied unchanged
per-engine PNGs. Vox used 18149347615 instructions, Brave 158.1.100.62
used 14976068838–14981841853 and Firefox 162.0 used
51484744846–51488165897. All had 88 headlines and body text SHA-256
e09796bd9a79ce8760f6ff3306e933fb5a0e98dc440f90daa8e42da4753cd501.
Vox decoded three visible images, Brave and Firefox two. All browsers,
driver and guard exited 0. Firefox has only this pilot.

## Comparison

tools/bbc_browser_instructions.py --repeat 7 --timeout 65 used the pilot
references and --control-vox-app Build/v/Vox.app under a shared publication
lease. A run_trial wrapper set VOX_LINEAR_SHAPING_FONTS=1 only for control.
Both arms maintained the index. Only discovery and validation enabled
VOX_SHAPING_SLOT_DIAGNOSTICS=1.

The -prod build at dirty 597bd68b9 used 33 parallel C units with
verified input hash
acfc1e235c90d37a0ab4b8e4453f89abeeefd91d75d3495c7cedb10c87536470.
Discovery counted 17236038287 control and 17251753470 candidate.
Validation counted 17819486489 control and 17160720974 candidate.
All four exited 0 with exact content and pixels. Both candidates
recorded at least 4000 recent slot hits.

| Round | Linear | Recent slot | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 16833585934 | 17209885926 | 14520843654 | 14523017214 |
| 2 | 17284363599 | 17289582534 | 14461140677 | 14463290370 |
| 3 | 17245250511 | 16868305481 | 14307790973 | 14316063952 |
| 4 | 16878394213 | 17235627099 | 14119916822 | 14147948902 |
| 5 | 17100655489 | 16869494896 | 14118776187 | 14119158156 |
| 6 | 17295834727 | 17010869254 | 14169849990 | 14170409125 |
| 7 | 17181997143 | 17263999713 | 14128330346 | 14140090489 |
| Median | 17181997143 | 17209885926 | 14169849990 | 14170409125 |

**Invalid for acceptance.** Brave round 6 differed from its reference
by 55228 pixels within a 472×266 rectangle at (32,882). No retries.
All kernel exits were 0. That trial, driver and guard exited 1.
Other trials exited 0 with exact per-engine pixels. All content checks
passed. Vox and Brave references differed at 2432554 of 3145728 pixels.
Pilot and comparison guards adopted 20 and 75 PIDs without errors,
peaking at 2526380032 and 936558592 bytes respectively.

Odd rounds ran left to right, even rounds reversed. One-minute load
ranged from 16.85 to 26.35 on 18 CPUs between 00:15:19 and 00:17:42 MSK.
Vox regressed in four rounds. Its median rose 0.16% amid wider variation
and remained 21.45% above Brave's median lower bound. The observed
maximum Vox to minimum Brave ratio was 1.225. No page-level gain or
rendering-time improvement is established.

## Isolated lookup

A temporary -prod platform test cycled 24 distinct equal-length keys
for 240000 font_index calls per row. Process instruction deltas exclude
cache setup. Runs used the same executable and 3 GiB guards in column
order. Compiler, tests and guards exited 0. The compiler warned about
a mutating setup assertion. Summed indices confirmed the populated
cache on every run, 2760000 except 2756544 for the partial final cycle
at 64. These synthetic keys and run lengths isolate the tradeoff.

| Calls per font | Linear | Recent | Recent | Linear |
| --- | ---: | ---: | ---: | ---: |
| 1 | 229133189 | 246046397 | 245938663 | 229615993 |
| 2 | 229163983 | 138789147 | 138647678 | 229513946 |
| 4 | 229218264 | 85125109 | 85089018 | 229430957 |
| 8 | 229157225 | 58447221 | 58337569 | 229400155 |
| 16 | 229149417 | 45035950 | 44939668 | 229419013 |
| 64 | 229106686 | 34899009 | 34905992 | 228953417 |

Switching every call cost about 7% more. Two calls per font saved
about 39%. The benefit grows with consecutive use of the same font.

## Live and screenshot checks

Both live checks completed with 88 headlines, 124 image elements and
an initialized JavaScriptCore context. The candidate dispatched timers
and recorded at least 4000 slot hits. Browser and guard exits were 0.

Guarded compare_screenshots.sh with SCREENSHOT_REUSE_PRODUCTION=1
had seven exact matches. Canvas-text passed within tolerance (2033
different pixels). Inline-node (6106), ordered-list (2345) and
text-decorations (9976) failed. All four PNGs were byte-identical
with linear lookup. Both commands and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
| --- | --- |
| Original HTML | 4da3652bda0c72efa1986b0816404694019426921d5b967b4e3e49bbbb4b5924 |
| Pilot Vox | ca8e3a7ef51d64070c16097a1f25616468bd46e0d846449cf66d3affcc675363 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 1af8597f9a903cd44fbb36b404b4053b9d6b211c4402d7c8e467bdb5bf3261bd |
| fixed/manifest.json | 2fc0a84d144c6e96b4862bff388734ee85720de9982b6e24e66b7913847ea282 |
| tri/inputs.json | bf1d4a734866bf807b5219f8dc5c2d4cb4c8624fafcf3c4380d9e13dc9134ab9 |
| paired/inputs.json | 511861d00d6d6d5e4505b05a71abbe53efb4e50e00f397d78cfae827a6ce94a6 |
| paired/runtime-libraries.json | f5c6a14b8669c1c30dcc0da7be5b419fc500e8d2d9e94dc08ef726d899731def |
| tri/vox-0/document.png | 52cc1cccc52d11e82ae2c367bc3556dcacb9b138c8917be92ee9b1100b8d20d4 |
| tri/brave-0/document.png | 63b83770757d02a0649ef9989e88ebc684a591456ee5728a898de3f1027811c4 |
| tri/firefox-0/document.png | c0b60d6050554c3b26f5f3483dffb44e675c1e8af555bd01af01b1b009d21e61 |
| paired/pair-6-brave/document.png | 9ae245231c3f58356dfa159e6845b22a6bc2f9525d9d8c70b1350f31f57d4ed5 |
| after/document.png | 573dc355ba9be72fa906614c2e1e21faceb32b24cf50b8ba6a117ba1be5f5d85 |
| micro | 11a0225a2d48e38458955d19c186db9ec927f49cb01c7e56828528c564b250da |
