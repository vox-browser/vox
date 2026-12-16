# BBC positioning effects, 14 December 2026

Commit d770a9a7b checks whether computed style can rule out positioning
effects before consulting each transform, filter, mask and clip property.
Absolute and fixed positioning share the remaining tests. Stacking still
checks position, z-index, isolation, blending, opacity and view transitions.
Styles with rare data, will-change, hidden backfaces or possible containment
keep the general checks.

## Launch through encoded document PNG

The six-second live BBC capture through HTTP proxy 127.0.0.1:52610
completed with 87 headlines. The private cache and eight-worker prefetch
fed tools/page_archive.py and tools/bbc_replay_clock.py. They sealed 580
responses including a malformed Freight font URL returning 404. Replay
retained original author scripts and used original-origin SOCKS/TLS
without forwarding. Fixed Date [amplifies timers](BBC_TIMER_WAKEUPS.md).

Fresh process, private profile and cache per launch, OS caches retained,
1024×768 at 2× with two seconds to settle. Exclusive coalition counters
include startup, native target setup, owned services and exited helpers.
Vox ends before PNG file write. Brave brackets CDP delivery and Firefox
brackets WebDriver delivery. Replay, audits, teardown, external services
and GPU execution are excluded. This measures whole-workflow instructions.

The first guarded tools/bbc_browser_instructions.py --capture-reference
--repeat 1 attempt rejected inherited NO_PROXY and no_proxy before Vox
launch. Brave recorded 14657301479–14680794118. Driver and guard exited 1.
With those variables cleared, the instrumented reference recorded Vox
26075454305 and Brave 14228269313–14252338804. Browser, driver and guard
exits were zero. Two of the eight layout calls explicitly reported image
changes. Live loading had many more individual paint recordings.

A separate guarded tools/bbc_three_browser_instructions.py --pilot-only
run used the reference-era Vox build. Vox recorded 17682853137, Brave
14684617380–14692953950 and Firefox 162.0 recorded 49100175233–49104480088.
All browsers, driver and guard exited zero. All body text hashes agreed.
Vox and Brave each reproduced the reference PNG byte for byte. Firefox
has only this single observation.

## Matched comparison

The BBC driver ran --repeat 7 --timeout 65 --control-vox-app Build/v/Vox.app
with --expected-vox and --expected-brave from the successful reference.
A run_trial wrapper set VOX_RETAIN_POSITIONING_CHECKS=1 only for control.
Both arms shared the refactored helper and one leased production executable
with -prod and 33 parallel C units, built at
45ef1020a and verified at d770a9a7b
(dirty=True). Brave 158.1.100.62 used V8.
Separate discovery logged JavaScriptCore timer dispatch and
34377 stacking shortcuts and
35284 containing-block shortcuts.
The seven alternating rounds ran without these traces.

| Round | Control | Vox | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 18060461989 | 18108359544 | 14725736744 | 14733279298 |
| 2 | 18127853140 | 18168668097 | 14318018223 | 14330239050 |
| 3 | 18256951613 | 18056824876 | 14356105517 | 14362854532 |
| 4 | 18162086977 | 18111805851 | 14081605342 | 14081605342 |
| 5 | 18051656075 | 17960175975 | 14326447310 | 14351504639 |
| 6 | 18073443923 | 18135285597 | 14237721287 | 14250945400 |
| 7 | 18072582975 | 18020030873 | 14398734274 | 14401397545 |

Medians were 18073443923, 18108359544 and 14326447310–14351504639. Vox changed +0.19%
against control, with four improvements and three regressions.
The median paired saving was 50281126 instructions.
Vox used 26.40% more than Brave's lower median. The conservative
ratio was 1.29024. The 10% gate failed.
Host load on 18 CPUs ranged from 116.98 to 160.88
at launch during 22:02:10–22:06:28 MSK.

All 21 browser and kernel exits were zero. Each capture matched its
engine's reference with 87 headlines and body text SHA-256
7cce975752416e1a4691d36584889486fdcb37e9e70b378a83a55c92cb0fd3df.
Vox decoded three visible images and Brave two. The two references differed
by 2437053 of 3145728 pixels.
Driver and guard exited 1, with 83 adopted processes,
no adoption error and peak sampled RSS 864911360 bytes.

## Focused diagnostics

The marginal and paired medians point in different directions. The spread
and heavy host load preclude a BBC performance claim. The shortcut stays
because it consistently reduced work in the following isolated check.

After the BBC cohort, a 3 GiB guarded diagnostic used the same pinned
executable and verified bundle, libraries and fixture before and after
each launch. One thousand alternating-color sections, each 4 px tall
with three nested empty divs, exercised positioning on ordinary boxes.
The local document used 1024×768 at 2×, zero settle delay, empty profiles
and fresh processes. VOX_TRACE_POSITIONING_CHECKS=1 logged 8006
containing-block and 8002 stacking shortcuts in a separate pilot.
Eight further runs used VOX_PROFILE_INSTRUCTIONS, VOX_DIAGNOSTIC_LOAD_STAGES
and VOX_DIAGNOSTIC_THREAD_LOAD_STAGES without shortcut logging. The table
sums calling-thread instructions for layout_attach_prepare and
layout_attach_commit. The two stages refresh DOM layout metadata and
publish geometry. The last columns show paint_record_display_list separately.

| First | Control attachment | Shortcut attachment | Control paint | Shortcut paint |
| --- | ---: | ---: | ---: | ---: |
| Control | 48318309 | 42365059 | 52032720 | 51936291 |
| Shortcut | 48109684 | 42635480 | 52317143 | 53158576 |
| Control | 47842534 | 42193614 | 52064743 | 51711336 |
| Shortcut | 48309570 | 42350670 | 51972437 | 52273138 |

Median attachment cost fell 12.14% on this synthetic document. Median
paint cost rose 0.11%. All nine browser exits and the guard exit were
zero. The checks overlapped upstream screenshot tests. Instrumentation
and the different workload exclude these counts from BBC acceptance.

Fixture SHA-256 0c8e0e80c5de7d843310122db9d720d7010333d8f35ebe8de1caed3f2ff3f6df.
All nine PNGs shared SHA-256 18446d90557b9301310655e81a095d47d05b7a0f5bbf0ee2b8eb46b21cca8ec6.

The candidate live proxy check overlapped discovery only. It completed
with 87 headlines, 121 images, JavaScriptCore timer execution and 12 of
18 layout calls reporting image changes. Browser and guard exited zero.
The replay coalesced many of these updates. Live latency remains unverified.

## Regressions

The staged V 0.5.3 compiler (SHA-256
c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736)
ran layout/layout_containment_baseline_test.v with -memory-limit 10G
-enable-globals -prealloc -gc none -d vox_js_heap -cc clang and
VOX_ARENA_POISON=1. Both modes and their 3 GiB guards exited zero.

Guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh gave
seven exact matches in eight positioning cases. Inline stacking differed
by 592 pixels. The command and guard exited 1 at a missing will-change
input. Supplying the four full -1.html paths for opacity, transform,
position and filter gave four exact matches and zero exits.

The default suite had seven exact matches and canvas-text passed its
existing tolerance with 2033 different pixels. Inline-node (6106),
ordered-list (2345) and text-decorations (9976) failed. Repeating all
five non-exact cases with VOX_RETAIN_POSITIONING_CHECKS=1 produced
byte-identical PNGs to the candidate. The default and control commands
and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
| --- | --- |
| Original HTML | d4f3ba97bc42c4333c65b241f2a79b6601c2a82561d5da8882fe0e9351e39294 |
| Reference Vox | 43ccfaf17bf6d62a61b2177337f5842cb0bae5386c846522de730c66b14926f8 |
| Paired Vox | 18999330cec96d4eb2daafe1e86275e8017406cc8d7d65b5ff14203efff17a67 |
| Brave | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| fixed/manifest.json | 7fd19e5ebac5ac2d5ad980c5b504cbbaaa0438d9c4a016a69a025eed088e1210 |
| paired/inputs.json | 14d81994ca4dab708aae4879ff210aec29e7818f210d00b58a0a34c76d30592f |
| paired/runtime-libraries.json | 66f846dba0132ec161229dcdaacfbbc9d833db3b63b83e628b95112410a925a0 |
| baseline/pair-1-vox/document.png | debc24b19d29b0f005482974ecd5f3b0adfd155aaf3b6c743591b48bf7ea54ae |
| baseline/pair-1-brave/document.png | 88baae12c058acbdf8190f31add5ae47733caa5123f9c8206097c76dc3ffdbc1 |
| tri/firefox-0/document.png | 6e9a3f145ad3bed037bbd116e4e81f383e15d8750b5806f292294e17a23656a2 |
