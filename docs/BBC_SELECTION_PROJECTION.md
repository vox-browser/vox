# BBC retained text selection, 15 December 2026

The initial six-second live trace had eight layout passes. Initial flow
layout accounted for about 1669 million main-thread instructions outside
its measured children. Later passes repeatedly spent about 64–68 million
instructions projecting layout into paint boxes. Fresh line construction
already memoized selection styles. Rebuilding the retained lines still
walked the ancestors of every text fragment.

Commit 5c5f45162 reuses the last text node's selection style and shares
the existing bounded memo of ancestors without selection styles during
one call to rebase_retained_inline_lines. A fragment without a layout
handle retains its own style. No result survives across calls, so a
style change with unchanged geometry takes effect on the next replay.

## Focused checks

The staged compiler used -memory-limit 10G -enable-globals -cc clang
-w -skip-running and the production module path. The layout tests were
retained_inline_paint_slot_test.v with default GC, selection_style_memo_test.v
and retained_inline_paint_test.v with -prealloc -gc none. Each binary
ran under a 3 GiB guard in both modes. These cover adjacent fragments
across lines, mixed styles, unbound fragments, decorations, saturation,
style mutation and old display list ownership.

All compiler, test and guard exits were zero.

## Isolated rebase check

A temporary preallocated layout test rendered the 84 pilot headlines
as escaped paragraph text in a section, div, article and div at 180px
width and 16px/20px sans-serif in a 1024×768 viewport. It constructed
lines before the interval. Calling-thread counters covered ten passes
of rebase_retained_inline_lines with zero horizontal displacement and
20 pixels of vertical displacement. Each process handled 232 fragments
per pass and 2320 lines in total. Outside the interval a zero-offset
rebase had to match the original paint data exactly.

Fresh process counts were 24638588 control, 15030843 updated,
14463950 updated and 24658419 control. Median instructions fell 40.2%
for this isolated operation. The test omits script execution, normal
page layout and rasterization from the interval. Test source SHA-256
was 31e95e36c7af7a8912e9852cc2f81abff7c8064801182a0d4b06da3b9f8b7a4b.
Compiler, test and guard exits were zero.

## Browser workload

Two live six-second captures used HTTP proxy 127.0.0.1:52610 and
executable SHA-256
01e5c39c1b6803efb8b12b43c75b21a6af39833e0914942da7a3dfe4430d2ab6.
Browser and guard exits were zero. The private cache and eight-worker
prefetch supplied tools/page_archive.py and tools/bbc_replay_clock.py
with 543 responses, including a malformed Freight URL's 404. Replay
retained author scripts with [fixed Date](BBC_TIMER_WAKEUPS.md)
at original origins over local SOCKS/TLS without forwarding.
Each launch used a fresh process, private cache and profile, retained
OS caches, 1024×768 document at 2× and two seconds to settle.

Exclusive coalition counts include startup, native window setup,
owned services and exited helpers through document PNG encoding.
Vox ends before file write. Brave brackets CDP delivery and Firefox
brackets WebDriver delivery. Individual exited identities are unavailable.
Replay, audits, teardown, GPU execution and outside services are excluded.

tools/bbc_three_browser_instructions.py --pilot-only recorded Vox
16844673199, Brave 158.1.100.62 14740553270–14741625616 and Firefox
162.0 48415349878–48420704905. All passed with 84 headlines and body
text SHA-256 d679c39f49d72588bc2e31bf9ca8676108faa2dab11effa7a633f63106b08f7d.
Vox decoded three visible images and its peers two. Browser, driver
and guard exits were zero. Firefox has only this pilot.

## Retained-line discovery failure

The -prod -parallel-cc build used 33 units, started at 096334eb8 and verified at 5c5f45162.
Discovery ran with stage tracing and retained selection logging. Vox
matched its reference with 24978670458 instructions and exited zero.
Control failed before capture. The ownership audit found PID 67527
outside the measured coalition. Its recorded command was a different
screenshot job, and it exited before identity verification. The control
trial exited 1, with cleanup status 15. Driver and guard exited 1 with
three adopted processes, 677412864 peak sampled bytes and no adoption
error. The one-minute load average at control launch was 166.69.
No comparison rounds started. This attempt was not retried.

No retained selection reuse was observed in discovery or on the live
BBC page. Native paint tree recycling bypasses retained line templates.
The six-second live check reached 83 headlines and exited zero with
its guard. This build has no BBC instruction credit.

## Fresh text projection

Commit e9f7f2721 shares the negative selection ancestor memo inside
a paint coordinate session. It remembers only elements whose inheritance
chain has no selection style. Each new or nested session starts empty.
Commit c97fa50d8 uses a direct slot for the shared memo, verifying the
full pointer on each lookup. A collision evicts a negative answer.

The same headline fixture and compiler flags measured ten fresh line
projections, including paint coordinate sessions, with 232 fragments
per pass. All four processes per build checked each paragraph against
fresh paint data outside the counters and produced 2320 lines. The
temporary test's source SHA-256 was
2f4afae5cd405b9de8973787e42536d042849240bef57be6832fffb96bc1a24c.

| Version | Control | Shared | Shared | Control | Median change |
| --- | ---: | ---: | ---: | ---: | ---: |
| Linear scan | 74986759 | 79195656 | 79082487 | 75817093 | +4.96% |
| Direct slot | 75938223 | 74840339 | 74977425 | 75171735 | −0.86% |

The preallocated selection_style_memo_test.v passed in both modes
for each version, including toggling inherited styling between sessions
and an explicit collision test for the final version. Default GC
paint_coordinate_session_test.v passed in both modes on e9f7f2721.
All focused compilers, tests and guards exited zero.

## Launch protocol

tools/bbc_browser_instructions.py --repeat 7 --timeout 90 used unchanged
pilot references and --control-vox-app Build/v/Vox.app under a shared
publication lease. The first build used VOX_REFRESH_FRAGMENT_SELECTION=1
as control. The fresh projection comparison used VOX_LOCAL_SELECTION_MEMO=1
only on its control. A run_trial wrapper enabled diagnostics only in
discovery and validation. The projection instruction totals below
include instrumentation. The drivers used 12 GiB guards with PID adoption.

The production build used -prod -parallel-cc and 33 C units.
The dirty checkout started at 3e2c7f3ec and verified at f9fa50e1b.
Both build input SHA-256 values were
afa82b35793722500ff84d4df40a52b54f05ede695dd68b7cde30ee6dab63833.

| Diagnostic | Path | Exit | Instructions | Reuses | Projection calls | Projection thread instructions | JSC initialized | Timer dispatched |
| --- | --- | ---: | ---: | ---: | ---: | ---: | --- | --- |
| discovery | control | 0 | 24884563525 | 0 | 7 | 464159567 | True | True |
| validation | control | 0 | 24888522514 | 0 | 9 | 596007034 | True | True |
| discovery | vox | 0 | 24492075482 | 2216 | 6 | 398702571 | True | True |
| validation | vox | 0 | 23932599845 | 2210 | 6 | 398122318 | True | True |

Odd rounds ran left to right and even rounds in reverse.

| Round | Control | Updated | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 16609462409 | 16788555176 | 14739944089 | 14741551966 |
| 2 | 16717385570 | 16681048653 | 14266396027 | 14266812515 |
| 3 | 16715392921 | 16456187157 | 14336482407 | 14352936783 |
| 4 | 16353657588 | 16688656119 | 14323574904 | 14349876250 |
| 5 | 16754293038 | 16714392672 | 14616691751 | 14620903764 |
| 6 | 16541359000 | 16657329049 | 14344165188 | 14364594991 |
| 7 | unavailable | 16422323932 | 14242035692 | 14264727528 |
| Median | 16662427665.0 | 16681048653 | 14336482407 | 14352936783 |

The updated path used fewer instructions in 3 of 6 rounds with both Vox counts.
The change between available medians was +0.112%.
Vox was 16.35% above Brave's lower median.
Maximum observed Vox divided by minimum Brave was 16788555176/14242035692 = 1.1788.
The 18-CPU host had one-minute load averages of 28.64–93.14
between 02:32:54 and 02:35:12 MSK.
The result misses the Brave target and does not establish a live speedup.

| Guard | Driver and guard exit | Peak RSS bytes | Adopted PIDs | Adoption error |
| --- | ---: | ---: | ---: | --- |
| tri | 0 | 2476146688 | 21 | None |
| projection | 1 | 862404608 | 84 | None |

**The cohort failed acceptance.** Brave round 5 passed content but
differed by 238041 pixels from its reference, with 212 pixels off
by more than three channel levels. The browser exited zero and the
trial exited 1. Control round 7 failed the same ownership gate as the
earlier discovery. PID 41181 was running a separate screenshot job
and vanished before identity verification. No instruction count was
available. The trial exited 1 with cleanup status 15. Every other trial
and browser exited zero with matching content and per-engine pixels.
All attempts are shown, with no retries or exclusions. The two engines'
references differed by 2438525 pixels. Runtime library validation passed.

For the six rounds with both Vox counts the updated median was
16684852386 versus 16662427665 control (+0.135%). The updated path
regressed in rounds 1, 4 and 6. Timing variation, host contention and
the failed checks prevent a page-level optimization claim. The
isolated tests show lower costs on the headline fixture.

## Live and screenshot checks

The final live proxy launch reached the complete BBC homepage with
83 headlines and JavaScriptCore initialized. It logged 5964 selection
ancestor hits. Browser and guard exited zero. The live page differed
from the archive, so this verifies use of the path only.

On each experimental build SCREENSHOT_REUSE_PRODUCTION=1 sh
compare_screenshots.sh produced seven exact matches and canvas-text
within tolerance at 2033 differing pixels. Inline-node (6106),
ordered-list (2345) and text-decorations (9976) failed. All four
nonexact images matched their corresponding control byte for byte.
The two smoke sets, their four-case controls and their guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
| --- | --- |
| Original HTML | 499ddf5786b8292304bf09c0aa8adcf283a2ccbf2f6fb7c001cb955686d99790 |
| Pilot Vox | 01e5c39c1b6803efb8b12b43c75b21a6af39833e0914942da7a3dfe4430d2ab6 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Retained Vox | b1a3ab85afd5398c3af9204d9ebdb33ab054689e3c3ea529277eff0b7fbd3fc7 |
| Retained build inputs | 052c500c8041e7bc17783b5d8823f268cb78b541ad31ee4b14433bb676f90a7c |
| Matched Vox | 5595f3d36edeee767d56f60bc6705c126e2c16024ae0f589d14986e94a057bf0 |
| fixed/manifest.json | ee27fd2311a4190693bf6579ad8bff3ba1bb40191da465e3fceeffef2a13ff91 |
| tri/inputs.json | 84c76eba5682a2cec46fba6c5e7896ea921f6e74516dfb0034b4dc2f4f094571 |
| paired/inputs.json | 407fa72947c1961e52a372ab077c5255d027a1d26197f646b540abd0f70a2f68 |
| paired/runtime-libraries.json | 21f4ad4f4f0b683b8f3550a4c39eaac3f54f37dca7c0e569aac4e119f4d41b56 |
| tri/vox-0/document.png | bdf9f007e75885f9ec213a58ab5766f9b78c7078947757e47cf195167d795fd7 |
| tri/brave-0/document.png | 118c92d1b180517803b0af6c9947ae7e6681c180576bbd2ba15c132b3d0b3cbd |
| tri/firefox-0/document.png | 7ab6b8c80989d9ef4dde4fa3799336acb8fb627012062d5b00430b2fa522b0e9 |
| after/document.png | 5afaf768c0b5c8ac2bd59d3c1544a1401dd116e951dceae53f387f1ca1f6674f |
| testiso | 0354b60ad322a21a0feb8daf96cbec58ae8f06c86cdea2f6d98b6969a8f175d0 |
| titles.html | 57a936d54d5399dbcaa952d2a2a38cd98fcae2751695e762c258261e688f9102 |
| testfresh | cb0c4508c6e0595dcff67d6202fb4a8055e395f344d121ac273289324996e29c |
| testdirect | f93c13a0d1c00bb69308af119e7aebd1fbf9956dabd1380d5c75573d3614d788 |
| projection/inputs.json | 46269147d0665de5cb4324b689a4f22365f53d0a447eeabacad2f4e22d1b89d1 |
| projection/runtime-libraries.json | b0acc2c2d1b605991e9085fc3a833bb8be29a430109d4cabc88b02e642000826 |
| updated/document.png | b718263507764fc2b7f1ed9c04de488234359471db95beecbf52bc31a8403ff4 |
