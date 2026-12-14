# BBC timer turns, 14 December 2026

Commit 640a8cc85 lets adjacent runnable window timer tasks share one
native wakeup. It checks the front of the queue after each HTML turn
and microtask checkpoint, stopping at another source, pending step-one
work, pause, eight turns or a two-millisecond deadline. It skips the
end-of-turn native rearm only when the next turn follows immediately.
A running callback can exceed the time budget. Manual processing and
worker loops still take one turn. The [earlier shared clock](BBC_TIMER_WAKEUPS.md)
groups deadlines before tasks are queued.

## Protocol

A six-second BBC capture used HTTP proxy 127.0.0.1:52610. The private
resource cache and eight-worker proxy prefetch fed tools/page_archive.py
and tools/bbc_replay_clock.py. The archive sealed 581 responses including
the malformed Freight URL's 404. Original scripts ran through original-origin
SOCKS/TLS replay without forwarding. Fixed Date amplifies timer work.
The reference launch logged 3414 timer tasks versus 599 in the initial
live check. Monotonic time continued advancing.

Guarded tools/bbc_browser_instructions.py --capture-reference --repeat 1
recorded 21337033453 Vox instructions with stage and timer diagnostics
and 14411724918–14415780903 for Brave. Browser trials, driver and guard
exited zero. The comparison used --repeat 7 --timeout 65 with those
unchanged per-engine references and --control-vox-app Build/v/Vox.app.
A run_trial wrapper set VOX_SEPARATE_TIMER_TURNS=1 only for control.
Both Vox arms used one leased production executable built with -prod
and 33 parallel C units from dirty 885d2030e before the commit.

Each fresh launch used an empty private profile and cache, a 1024×768
document at 2× and two seconds to settle. Filesystem and shader caches
were retained. Exclusive coalition counters cover startup, window and
target setup, exited helpers and owned services through encoded document
PNG availability. Vox ends before file write. Brave brackets CDP delivery.
Replay, semantic audits, teardown, GPU execution and outside services are
excluded. All seven rounds ran without diagnostic logging.

## Path checks

Separate discovery and validation runs enabled VOX_TIMER_TURN_DIAGNOSTICS,
VOX_TIMER_HOST_LOOKUP_DIAGNOSTICS and VOX_DIAGNOSTIC_LOAD_STAGES.
JavaScriptCore dispatched timers on the current global. Both candidate
runs completed more HTML timer tasks than their controls.

| Run | HTML timer tasks | Additional turns on shared wakeups | Platform timer deliveries |
| --- | ---: | ---: | ---: |
| Discovery control | 3413 | 0 | 7714 |
| Discovery candidate | 3420 | 2939 | 4508 |
| Validation control | 3411 | 0 | 7708 |
| Validation candidate | 3458 | 2941 | 4650 |

## Unprofiled launch instructions

| Round | Control | Candidate | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 18297170919 | 18249354912 | 14630882930 | 14642415370 |
| 2 | 18466942051 | 18157008846 | 14434103716 | 14459675708 |
| 3 | 18627464958 | 18037395268 | 14245523461 | 14245996844 |
| 4 | 18553370867 | 18385806825 | 14381570324 | 14416151545 |
| 5 | 18446503037 | 18252192060 | 14406628003 | 14406628003 |
| 6 | 18439496931 | 18139538685 | 14546648362 | 14550093419 |
| 7 | 18644045228 | 18408478780 | 14419534367 | 14446529454 |

All seven Vox rounds improved. The median fell from 18466942051 to
18249354912, a reduction of 217587139 instructions (1.18%). Brave's
median interval was 14419534367–14446529454. Vox used 26.56% more
than the lower median. The highest Vox divided by lowest Brave was
1.29223. The 10% gate failed.

All content checks passed with 87 headlines and body text SHA-256
ca6a8d79797c4b05883c93f166b9074795880ff8c7217070d82b964a5ee47bb7.
Vox decoded three visible images and Brave two. Both Vox arms matched
the Vox reference every time. Brave rounds three and four differed by
278489 and 188 pixels respectively, invalidating acceptance. The
references themselves differ across engines by 2436895 of 3145728
pixels. All kernel exits were zero. Only those two Brave verdicts failed.
The driver and guard exited 1, with 79 processes adopted, no adoption
error and peak sampled RSS 932184064 bytes. The 18-CPU host saw one-minute
load 9.85–11.80 at trial starts during 19:20:16–19:22:11 MSK. Focused
compilation overlapped part of the run.

## Input identities

| Input | SHA-256 |
| --- | --- |
| Replay HTML | 50cb900c8c4f19e8b9d3c4976057665d9089e9dd335540b183cc457f9d2cd8b6 |
| Fixed manifest | ccab8a4a89e8a34c77bafaa6360d7529e5344509f0aece460cdb7824bd3d386e |
| Vox reference | d2cb9e5b4045dee141e54e3b98ca17fcf5ca89f5b9ed2001ff9ef58dc791f029 |
| Brave reference | 9126a9fc3eab1ade82794e6ded028f7ec99334bef22fcd3dcc70833a8ee5901e |
| Vox | 37ac9e859e5d9e588124c1e3919efaddaba12d5677457be895957f86b8f81d72 |
| Build inputs | d7c15430fef6b08e0d5a101048927e09eaaae0a3a08ee503ca451a2e5ab2d8b7 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Benchmark inputs | 1626db5af1dfadb5d33d31dfab4d453ded77a02b5cd0b3ce4c149960d4a4621d |
| Runtime library manifest | 3185f31b570d6a4bddbb6d577660f7bd5ac517d6c5f2131b4d08b3aab2612d7a |

## Additional checks

Guarded tools/bbc_three_browser_instructions.py --pilot-only on the
same build recorded Vox 18534996946, Brave 14171844821–14203310793
and Firefox 162.0 44982737564–44993757367 through WebDriver PNG
delivery. All content checks passed, Vox and Brave matched their
original references and Firefox decoded two visible images. No prior
Firefox reference was used on this archive. Browser trials, driver and
guard exited zero. Firefox executable SHA-256 was
6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c
and PNG SHA-256 was
5ef33b9c5dff38574c1524954b7bcc70d20e7735c39289b29abc72512d490ec8.
This single pilot does not establish a Firefox median.

V 0.5.3 4f0af06 used -memory-limit 10G -enable-globals -d vox_ui2
-w with repository and Build/v/modules on the module path and
-skip-running -o CHECK. Separate 3 GiB guards executed the tests.
html/timer_wakeup_test.v passed under default GC and -prealloc -gc none,
including a separate preallocation control run. html/message_wakeup_test.v
and html/font_task_batch_test.v passed with default GC. Compilers, those
tests and guards exited zero. html/timer_source_task_test.v compiled
but failed at line 81 with exit 1 in both modes of the timer switch.
That test expects a policy installed after timer registration to block
execution. The current implementation checks at registration. Its manual
run_all_timers path calls process directly and does not share wakeups.
The existing policy behavior and assertion were left unchanged.

Guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh matched
seven upstream cases. Inline-node differed by 6106 pixels, ordered-list
by 2345, text-decorations by 9976 and canvas-text by 2033. Repeating
those four with VOX_SEPARATE_TIMER_TURNS=1 produced byte-identical actual
PNGs. Both comparisons and guards exited 1.

## Live diagnostics

The measured build's six-second proxy checks reached complete with 87
headlines and JavaScriptCore timer dispatch. The first candidate saw two
script TLS timeouts and ran 14 timer tasks with zero shared turns.
A separate control ran 576 tasks. The subsequent candidate saw two
transport errors and ran 23 tasks with seven shared turns. NGAS failed
CORS and timed out. All browser and guard exits were zero. These live
loads are not comparable for performance.

A final live check used the then-current parallel production build
c0ad2a07a, executable SHA-256
a5e615fc4ac9a586f17d6506bbf1ef8af3387ebc3938ca0f33b75655fdeb5c38.
It reached complete with 87 headlines but reported five transport
timeouts in addition to NGAS errors. It ran 14 timer tasks with zero
shared turns. Browser and guard exited zero. No live speedup is claimed.
