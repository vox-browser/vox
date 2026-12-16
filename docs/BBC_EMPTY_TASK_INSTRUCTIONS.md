# BBC empty JavaScript tasks, 14 December 2026

## Rejected change

Commit 07fe5b252 skipped full DOM snapshots and empty output decoding
for JavaScript tasks with no pending effects. A separate diagnostic
counted 799 shortcuts, 808 frame preparations and 25158297568 instructions.
The focused compact/mutation_boundary_test.v passed with V 0.5.3 4f0af06,
-enable-globals, -d vox_ui2 and default GC using the staged modules.
An earlier invocation lacked the canvas helpers and failed to compile.

In seven complete alternating pairs the median **rose 0.315%** from
25290631744 to 25370218417 instructions. Four pairs regressed. The eighth
candidate exited 1 after two document paints with
`could not allocate 7089279780757463914 bytes`. The cause is unknown.
The driver stopped before control 8. Driver and guard exited 1 with 32
adopted processes and 775815168 bytes sampled peak RSS. No trial was retried.
Commit f6a13bb13 reverted the experiment.

| Pair | First | Control | Candidate | Control frames | Candidate frames |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | Control | 25403227420 | 25099518276 | 367 | 821 |
| 2 | Candidate | 25294705139 | 24564518407 | 70 | 363 |
| 3 | Control | 25890649307 | 25370218417 | 793 | 409 |
| 4 | Candidate | 25033523742 | 25616462745 | 814 | 793 |
| 5 | Control | 23978550024 | 26057210114 | 299 | 819 |
| 6 | Candidate | 24802313153 | 24956686528 | 348 | 381 |
| 7 | Control | 25290631744 | 25562509575 | 361 | 832 |
| 8 | Candidate | — | failed | — | 3 |

Frames count frame_prepared checkpoints, including startup. All 14
completed captures exited zero, passed the 87-headline audit and matched
the pre-change pilot exactly. Controls used the same experimental executable
with VOX_RETAIN_EMPTY_TASK_SNAPSHOTS=1. Only the diagnostic enabled
VOX_EMPTY_TASK_DIAGNOSTICS. The 18-CPU host was heavily loaded at
12:32–12:34 MSK with sampled one-minute load above 110.

The controls logged 10–14 matched build_tree_total to attach_layout
intervals each. Summing the process counter deltas within each capture
gave a median 7253685992 instructions for controls and 7201000191 for
candidates. These intervals include geometry, DOM attachment and concurrent
work. Profiling repeated geometry passes separately would help distinguish
their cost from other threads.

## Workload

Live BBC traffic through the HTTP proxy and a cache prefetch supplied
580 responses for page_archive.py and bbc_replay_clock.py. A malformed
font URL returned 404. The live instrumented trace saw 8239 redraw requests
and 126 frame preparations. It supplies no live speed estimate.

The frozen replay used the original HTTPS origins through a non-forwarding
local SOCKS proxy, fresh processes, private profiles and caches, retained
OS caches, author scripts, a 1024×768 viewport at 2× and two seconds
to settle. JavaScriptCore ran scripts with a BBC bootstrap CORS error.
The harness used bbc_browser_instructions.prepare_capture and
bbc_three_browser_instructions.measure under run_memory_bounded with
a shared PID registry. The scope was exclusive macOS coalition creation
through encoded document PNG, including startup, window setup, exited
helpers and owned services. Vox ends before file write. External services,
GPU work outside the coalition, the proxy, subsequent audits and teardown
are excluded. These counts do not measure elapsed rendering time.

Both Vox builds used V -prod with 33 parallel C units. The experimental
receipt recorded a dirty checkout. The original pilot used 24367746798
instructions and did not enter the medians.

| Input | SHA-256 |
| --- | --- |
| Fixed manifest | 3b0378525adf4a41b6e91d542e032520ec8b96093c89693481b15038136273c7 |
| Vox 859065615 | 2ef27b12e51e16bc66ee92482186366ae64bf5e07abb5480d48215ddaa730ce9 |
| Original PNG | c3eb12fd8089be1ea1930f9ccdb6cf62826a8de92d2a9813cdb9a160c09a434a |
| Vox 07fe5b252 | 53f3bac5cf8540bad6a51c8f11d8013a96622907a242b00d1a75435ceeeed2ce |
| Restored Vox f6a13bb13 | bf98184c553f190e7c723d0d6f7584130c3373d4528580faaeaa6b089b33b01b |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Brave pilot | 79ac71880e488e4b7aa6dcc3c54aef25210d36e98c5f71803f2c5681fb409756 |
| Firefox pilot | fd086973505362afb6cac5695ee9fd2adc1029f5d152308dd8ac82bc5c045471 |

## Restored build and three-browser comparison

The restored production build also used 33 parallel C units. Its dirty
receipt had identical build input hashes before and after compilation.
The executable no longer contained the experimental environment switch.
All ten compare_screenshots.sh checks passed pixel-exactly with guard
exit zero, including image source replacement, SVG paint server mutations
and selection insertion between boundaries. The restored Vox pilot matched
the original PNG.

The guarded tools/bbc_three_browser_instructions.py run used --archive,
--output and --memory-guard-registry with the same --adopt-pids-from
registry. The driver checked pinned inputs around each launch. Odd rounds
ran Vox, Brave, Firefox and even rounds reversed the order. Brave and
Firefox intervals bracket CDP and WebDriver PNG delivery respectively.

**Validation failed.** Brave round 1 differed from its pilot by 67145
pixels, the same count as in the [previous run](BBC_TIMER_INSTRUCTIONS.md).
The differences fit exactly inside the emergency workers image at
(32, 882), 472×266 device pixels. The pilot and round 1 audits reported
the same selected WebP URL, complete image and geometry. Maximum channel
error was 5. The cause remains unresolved. The reference and zero tolerance
were unchanged.

All other captures matched their own pilot. All 24 browsers exited zero
and passed the content audit with identical body text hashes and 87
headlines. Vox had three visible decoded images versus two in Brave and
Firefox. Cross-browser pixel equality is unverified. The driver and guard
exited 1. The guard adopted 156 processes with no adoption error and
sampled 2502885376 bytes peak RSS. One-minute host load sampled at 152.19,
147.14, 112.14 and 109.76 during 12:40–12:44 MSK.

Diagnostic medians excluding pilots were 25062646995 for Vox,
14322896759–14334311374 for Brave and 46531091926–46537982926 for
Firefox. Maximum Vox divided by minimum Brave was 1.789. Matching the
lower Brave median would require about 42.9% fewer instructions.

| Round | Vox | Brave lower | Brave upper | Firefox lower | Firefox upper |
| --- | ---: | ---: | ---: | ---: | ---: |
| Pilot | 25329571758 | 14306015824 | 14308242453 | 45942472547 | 45961717816 |
| 1 | 25193867840 | 14387191000 | 14389248197 | 46531091926 | 46537982926 |
| 2 | 25045696965 | 14129503513 | 14142630342 | 46783971928 | 46786093063 |
| 3 | 24841218349 | 14322896759 | 14334311374 | 47102992313 | 47111743963 |
| 4 | 25062646995 | 14294565660 | 14317429253 | 47044234309 | 47094648339 |
| 5 | 25105464706 | 14373713494 | 14386888569 | 46304907676 | 46314039351 |
| 6 | 24676826027 | 14284330205 | 14316182440 | 45999148380 | 46010856771 |
| 7 | 25283557343 | 14479589534 | 14484224376 | 46250103352 | 46254830352 |
