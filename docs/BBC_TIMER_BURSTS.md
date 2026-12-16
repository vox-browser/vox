# BBC timer bursts, 15 December 2026

The initial six-second live trace recorded 467 HTML timer tasks and
983 platform deliveries. 45 wakeups reached the eight-turn limit.
Commit 6491bb2a3 gives each active timer a slot in the array that keeps
it alive. Removing a timer moves the last entry to the vacated slot.
The native clock and deadline queue still decide delivery order.

Commit a2d2e0ced allows up to 32 adjacent window timer tasks in a
wakeup when more than eight tasks are already queued. The two-millisecond
budget is checked between turns. Each callback keeps its microtask
checkpoint. A change of source ends the batch. Networking keeps its
eight-turn limit.

## Verification

The staged V compiler used -enable-globals -memory-limit 10G -cc clang
-w -skip-running for platform/native_timer_test.v, platform/task_deadlines_test.v
and html/timer_wakeup_test.v with default GC and html/timer_interval_coalescing_test.v
with -prealloc -gc none. Each binary ran with a 3 GiB guard in both
modes. All compiler, test and guard exits were zero.

## Browser workload

The live capture of https://www.bbc.com/ and eight-worker prefetch used
HTTP proxy 127.0.0.1:52610. tools/page_archive.py and tools/bbc_replay_clock.py
sealed 578 responses including a malformed Freight URL returning 404.
Original-origin replay kept author scripts, fixed Date and disabled
forwarding. [Fixed Date amplifies timer work](BBC_TIMER_WAKEUPS.md).
Each launch used a new process and private profile and cache, retained
OS caches, a 1024×768 document at 2× and two seconds to settle.

Exclusive coalition counters include startup, window setup, owned
services and exited helpers through encoded document PNG. Vox ends before
file write. Brave brackets CDP delivery and Firefox brackets WebDriver
delivery. Replay, audits, teardown, GPU execution and outside services
are excluded. Exited helpers contribute to totals without individual
identities. Both drivers used 12 GiB guards with PID adoption.

tools/bbc_three_browser_instructions.py --pilot-only recorded Vox
16843502792, Brave 158.1.100.62 14100927303–14122193465 and Firefox
162.0 48334686206–48336895550. All passed with 89 headlines and body
text SHA-256 ab9339472f51ea7ab779cc11d3db2aaa1cda4eda01c079a825995d4141041c6e.
Vox decoded three visible images and each peer two. Pilot browser,
driver and guard exits were 0. Firefox has only this pilot.

## Same-build comparison

tools/bbc_browser_instructions.py --repeat 7 --timeout 65 used the pilot
PNG references and --control-vox-app Build/v/Vox.app under a shared
publication lease. A run_trial wrapper set VOX_SCAN_TIMER_ROOTS=1 and
VOX_SHORT_TIMER_BATCHES=1 only for control. Timer diagnostics and
instruction stages ran separately in discovery, validation and live checks.

The dirty -prod -parallel-cc build used 33 C units at 2a362ef16.
The build input SHA-256 before and after compilation was
c13ab3dc5c24f3533bc6754b23b74297b2f90ac5d11c0e30c3a31a91d2dd55e1.

JavaScriptCore initialized and the timer host logged direct dispatch on
the current global. The following instrumented counts include logging
overhead. The turns column counts tasks beyond eight in a single wakeup,
summed over the run. Timer task volume varied between launches.

| Phase | Mode | Exit | Instructions | Root swaps | Max turns | Turns beyond eight | HTML timers | Platform deliveries |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| discovery | control | 0 | 19272228750 | 0 | 8 | 0 | 3468 | 4837 |
| validation | control | 0 | 19358913394 | 0 | 8 | 0 | 3453 | 4818 |
| discovery | vox | 0 | 19413185903 | 4493 | 32 | 1710 | 3453 | 4319 |
| validation | vox | 0 | 19342506563 | 3272 | 32 | 1052 | 2450 | 3228 |

Odd rounds ran left to right and even rounds in reverse.

| Round | Control | Updated | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 16908755567 | 16901617471 | 14134670372 | 14136549892 |
| 2 | 16985860386 | 16835512205 | 14115191361 | 14115770171 |
| 3 | 16926580002 | 16876525330 | 14338276952 | 14338740361 |
| 4 | 16924012504 | 16936416203 | 14288329405 | 14306414304 |
| 5 | 16952353391 | 16669175014 | 14123895227 | 14136979572 |
| 6 | 16837961804 | 16925169376 | 14206581053 | 14230178099 |
| 7 | 16946321170 | 16640260961 | 14210570767 | 14215910714 |
| Median | 16926580002 | 16876525330 | 14206581053 | 14215910714 |

The updated path used fewer instructions in 5 of 7 rounds with both Vox counts.
The change between available medians was -0.296%.
Vox was 18.79% above Brave's lower median.
Maximum observed Vox divided by minimum Brave was 16936416203/14115191361 = 1.1999.
The 18-CPU host had one-minute load averages of 36.04–68.51
between 01:35:53 and 01:38:41 MSK.
The result misses the Brave target and does not establish a live speedup.

| Guard | Driver and guard exit | Peak RSS bytes | Adopted PIDs | Adoption error |
| --- | ---: | ---: | ---: | --- |
| tri | 0 | 2449195008 | 20 | None |
| paired | 1 | 852361216 | 81 | None |

All 21 trials and their kernel exits were zero. Content and per-engine
pixel checks passed. Vox and Brave references differed at 2435985 of
3145728 device pixels. Runtime library validation passed. The performance
gate failed. Rounds 4 and 6 regressed and the median difference is
small relative to the variation. The host was heavily loaded.

## Isolated timer list

The discovery log often showed 406 roots during swaps. A temporary
platform test started with that many rooted timers and measured calling
thread instructions around ten passes of release then reacquire,
visiting indices (173 × i) modulo 406 for i from 0 through 405.
Timers were created before the interval and released afterward.
This measures a synthetic permutation without native scheduling,
script execution or rendering. The test used the preallocation flags
above. Its source SHA-256 was
d2a9664ef9b532ced0729f3ed9145c13b3482ce1b50d29a0faec2f5d685a2150.

Fresh processes recorded 10809226 control, 4882056 updated, 4882047
updated and 10798481 control. The median fell 54.8% for this loop.
Compiler, test and guard exits were zero.

## Live checks and screenshot suite

The six-second live checks used fresh profiles, private caches and
the same proxy. Both reached the complete BBC homepage, initialized
JavaScriptCore and exited zero along with their guards. Initial binary
SHA-256 was 5f8f094e60eb10c287e29bbf3f5103dbbfe43c5c0c250bd8df181d61c6b4aea8.
The matched build logged 642 root swaps, up to 22 turns per wakeup,
563 HTML timer tasks and 1125 platform deliveries. The live headline
count changed from 89 to 84 with ten titles gone and five new.
These captures only check path execution.

SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh had seven
exact cases and canvas-text within tolerance (2033 differing pixels).
Inline-node (6106), ordered-list (2345) and text-decorations (9976)
failed. The four nonexact images were byte-identical to a control
run with both switches. Both commands and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
| --- | --- |
| Original HTML | 6ee978477d27f55e99824fb3324a1ea343fdda21d2592267b4ed35673506ddf6 |
| Pilot Vox | 7e669c9d1a440d3a4e62730edfe86cabe0920960af14578629bb988fce8b3b96 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 9c7c2c4b2df4b301cdda3ae3661083b6b29a3c3d9313cf2b8ddb6e7e6ac75f36 |
| fixed/manifest.json | b692b3fc6eab3572331eb34bf05db624c92632d82a407d3e291fd371d21642ae |
| tri/inputs.json | 7f3792d43dc0cbd01179357713f8586f2e21d9846d653907e1cacc40b27fd696 |
| paired/inputs.json | 045765be365b45a529026a483d80dc543919cd848320b51f4c7570698491d630 |
| paired/runtime-libraries.json | 598263bccd23d8af25cb4709c2a6b53c70af2ff2466511e7aca3183da3f32b33 |
| tri/vox-0/document.png | f9c0a905319687cf712a010e6dbfd3d44397a7608f0190155a6488501157c88f |
| tri/brave-0/document.png | d8326b029133fa6706667b646d5890442fa131b7b2950cf90a27670218ad4e7d |
| tri/firefox-0/document.png | 03b1d8e3917c10da430e50475f3f926cb7fd0a2ec9490417aabae5a7fb05fda3 |
| after/document.png | 9e4734ac654bf12869fd4cba75167edc01795d8fe443d9fe1e446d9646c246d2 |
| test5 | 0098b8481daacc3e1fb181b2f5cfe8c79cb9c2e81a2994a9dc0c7f0c656677ea |
