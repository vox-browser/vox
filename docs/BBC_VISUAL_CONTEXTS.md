# BBC visual context assignment, 14 December 2026

Commit 9e5f9636a skips 3D participation checks when a box has flat
transform style and no transform matrix to emit. Such a box cannot
create a synthetic preserve-3d plane. Backface visibility and descendant
perspective are still handled independently. Absent perspective no
longer requires checking whether the box is transformable.

## Protocol

A six-second BBC capture used HTTP proxy 127.0.0.1:52610. The private
cache and eight-worker proxy prefetch fed tools/page_archive.py and
tools/bbc_replay_clock.py. The archive sealed 581 responses including
the malformed Freight URL's 404. Original scripts ran via original-origin
SOCKS/TLS replay without forwarding. Date was fixed to response time,
which [amplifies timer work](BBC_TIMER_WAKEUPS.md).

Guarded tools/bbc_browser_instructions.py --capture-reference --repeat 1
recorded 19982564914 Vox instructions with stage and timer diagnostics
and 14552000083–14573369813 for Brave. Browser trials, driver and guard
exited zero. The comparison used --repeat 7 --timeout 65 with both original
per-engine reference PNGs and --control-vox-app Build/v/Vox.app.
A run_trial wrapper set VOX_RETAIN_FLAT_PLANE_CHECKS=1 only on control.
Both arms reuse a box's transform and preserve-3d decisions within the
pass, so the comparison gives no credit for eliminating duplicate calls.
Only discovery and validation enabled flat-plane, timer, load and thread
stage diagnostics. The seven alternating rounds ran without profiling.

Each fresh launch used an empty private profile and cache, a 1024×768
document at 2× and two seconds to settle. Filesystem and shader caches
were retained. Exclusive coalition counters include startup, target
and window setup, exited helpers and owned services through encoded
document PNG availability. Vox stops before file write. Brave brackets
CDP delivery. Replay, semantic audits, teardown, GPU execution and
outside services are excluded.

Both Vox arms used a leased -prod parallel C build with 33 units from
9e5f9636a and a dirty checkout. JavaScriptCore ran page scripts and
logged native timer dispatch. Brave 158.1.100.62 ran V8.

## Path diagnostics

Both candidate runs logged the skipped checks. Neither control did.
The calling-thread stage measured visual context assignment after
scroll-frame setup. Per-pass medians fell 59.33% and 58.38%. Pass counts
varied, so the totals cannot isolate the effect of this change.

| Diagnostic | Passes | Total instructions | Median per pass |
| --- | ---: | ---: | ---: |
| Discovery control | 9 | 29571747 | 3230190 |
| Discovery candidate | 10 | 13368638 | 1313623.5 |
| Validation control | 10 | 32711314 | 3232275 |
| Validation candidate | 7 | 9476310 | 1345118 |

## Input hashes

| Input | SHA-256 |
| --- | --- |
| Replay HTML | 261cd1a2daba1b3767e5daf5041840efd4c89fc7bf9e17a951f82f94dbca45b7 |
| Fixed manifest | daec3e0e19567fe443d5cc21d431185c0ec5d9a0a677b988ed61404305b3354e |
| Vox reference | 37afa36f51cb93d68fb843e6c5a18a2c7f3c8657709951dcc416dc3a523ab5e5 |
| Brave reference | 25e11484bd39275cef59f51bb4fd747ccc5c019c7c4f4f55c04ed5e3988c8c64 |
| Vox | ea400d4dbb4e4ce1c798fb4f778c99ea0453dc3e06a9c586e6fdddf1c40e5c9e |
| Build inputs | 2eb05ea0b168fbdb1452e15454c038d6ee21fd0fcf79a68f9cba63530323c785 |
| Brave | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Benchmark inputs | f789d68467b5ef89dd2549c89cbbc3360d9de4886f421a4d15262a7f58d03c65 |
| Runtime library manifest | df1a77c7468f8f92f8c87cf18f1260baccc199654940c42a2545c39658e8021d |

## Unprofiled launch instructions

| Round | Control | Candidate | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 18205336016 | 18121840002 | 14507750257 | 14521542157 |
| 2 | 18013401173 | 18199555696 | 14283374844 | 14288593630 |
| 3 | 18185242158 | 18011478344 | 14263201680 | 14276340375 |
| 4 | 18255517744 | 18220004180 | 14275596911 | 14304818221 |
| 5 | 18125624621 | 17990562011 | 14257910996 | 14258078259 |
| 6 | 18126246949 | 18031813208 | 14329804164 | 14331876024 |
| 7 | 18203582237 | 18225702183 | 14536406211 | 14551615279 |

Five rounds improved and rounds two and seven regressed. The median
fell from 18185242158 to 18121840002 instructions (0.35%). Brave's
median interval was 14283374844–14304818221. Vox used 26.87% more
instructions than the lower median. The highest Vox divided by lowest
Brave was 1.27829. The 10% gate failed.

All 21 captures matched their engine's reference. Content checks passed
with 87 headlines and body SHA-256
13fda778cffd3ffd9fbe2588af0de6ffe9627b3dd2db548919a758d01ef74e01.
Vox decoded three visible images and Brave two. The two references
differ by 2422508 of 3145728 pixels. All kernel and browser trial
exits were zero. Driver and guard exited 1 with 74 processes adopted,
no adoption error and peak sampled RSS 935165952 bytes.

The 18-CPU host saw one-minute load 11.51–41.11 at trial starts
during 19:47:07–19:49:08 MSK. Load rose sharply during round five.
The median change is within trial variation. The per-pass reduction
supports the shortcut, but contention and variable pass counts prevent
attributing the entire launch difference to it.

## Separate checks

The same build's guarded tools/bbc_three_browser_instructions.py
--pilot-only recorded Vox 17997743210, Brave 14090949640–14091417669
and Firefox 162.0 45460075622–45471090118 through WebDriver PNG
delivery. Browser trials, driver and guard exited zero. Content checks
passed, Vox and Brave matched their original PNGs and Firefox decoded
two visible images. Firefox had no prior reference for this archive.
Its executable SHA-256 was
6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c
and PNG SHA-256 was
93c351fe4c2d60fabc28a3d04da3dfba3672902a1ddeef039619e7353ddab85a.
This single pilot does not establish a Firefox median.

V 0.5.3 4f0af06 compiled with -memory-limit 10G -enable-globals -d vox_ui2
-w, repository and Build/v/modules on the module path and -skip-running
-o CHECK. Separate 3 GiB guards executed layout/nested_backface_visibility_test.v
under default GC and -prealloc -gc none, and layout/visual_context_memo_test.v
under default GC. All passed with the shortcut on and off. The first
default build preceded the main-thread guard on the diagnostic print.
Compilers, tests and guards exited zero.

A fresh six-second proxy check reached complete with 87 headlines
and confirmed the shortcut and JavaScriptCore timer dispatch. The
NGAS bootstrap request failed CORS and timed out. Browser and guard
exited zero. This diagnostic establishes live use of the path without
establishing a live timing gain.

Guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh matched
seven upstream smoke cases exactly. Inline-node differed by 6106 pixels,
ordered-list by 2345, text-decorations by 9976 and canvas-text by 2033.
The four actual PNGs were byte-identical with the shortcut disabled.

The same command with the perspective and 3D fixtures matched
backface-hidden-ancestor-culls-only-its-plane and
preserve-3d-transformless-flatten-boundary exactly.
Perspective-property-function-equivalence differed by 12000 pixels and
backface-hidden-ancestor-keeps-descendant-3d-context by 43600. All four
actual PNGs were byte-identical in both modes. Both sets of comparisons
and their controls exited 1, as did their guards. The switch isolates
the shortcuts and leaves shared code in place, so this does not verify
the two differing cases against a pre-change binary.
