# BBC SVG viewport ancestry, 14 December 2026

Commit 03b227307 remembers when a layout node has no SVG viewport
ancestor. During the same coordinate projection a lookup can stop at
that node. Each entry records the node pointer as well as using its
layout index. The walk checks for a viewport before consulting a parent's
entry and follows layout parents even when the containing block skips
an ancestor. Nested projections have their own tables. A pointer per
coordinate entry is the extra storage cost. The same-binary control
retains this field.

## Workload and protocol

A six-second live capture and an eight-worker prefetch used HTTP proxy
127.0.0.1:52610. A first sampling attempt failed to attach. A second
live launch under sample captured style, layout and image decoding work
and little time in the resource scans. The live cache fed
tools/page_archive.py and tools/bbc_replay_clock.py. The sealed 581
responses included a malformed Freight URL's 404. Original author scripts
ran via original-origin SOCKS/TLS replay without forwarding. Date was
fixed at response time, which [amplifies timer work](BBC_TIMER_WAKEUPS.md).

Guarded tools/bbc_browser_instructions.py --capture-reference --repeat 1
recorded 20388893279 Vox instructions with stage and timer diagnostics
and 14687493885–14721913012 for Brave. Browser trials, driver and guard
exited zero. The comparison used --repeat 7 --timeout 65 with the original
per-engine references and --control-vox-app Build/v/Vox.app. A run_trial
wrapper set VOX_RETAIN_SVG_ANCESTOR_WALKS=1 only for control. Separate
discovery and validation runs enabled SVG ancestor, timer and thread
stage diagnostics. The seven alternating rounds ran without profiling.

Each fresh launch used an empty private profile and cache, a 1024×768
document at 2× and two seconds to settle. Filesystem and shader caches
were retained. Exclusive coalition counters cover startup, window and
target setup, exited helpers and owned services through encoded document
PNG availability. Vox ends before file write. Brave brackets CDP delivery.
Replay, semantic audits, teardown, GPU execution and outside services are
excluded.

## Path diagnostics

Both arms used a leased -prod parallel C build with 33 units from
03b227307 and a dirty checkout. VOX_SVG_ANCESTOR_DIAGNOSTICS counted
reused answers. VOX_DIAGNOSTIC_THREAD_LOAD_STAGES measured calling-thread
instructions. Discovery had ten passes in each arm and validation nine.

| Diagnostic | Reused answers | Scrollable overflow | Layout attachment commit | Paint projection |
| --- | ---: | ---: | ---: | ---: |
| Discovery control | 0 | 115442107 | 244211720 | 775660664 |
| Discovery candidate | 66170 | 110882406 | 241809670 | 774812820 |
| Validation control | 0 | 104183819 | 220635381 | 698352173 |
| Validation candidate | 59826 | 100442065 | 218667968 | 697516059 |

Overflow used 3.95% and 3.59% fewer instructions respectively.
These diagnostic differences are small relative to total launch cost.

## Input hashes

| Input | SHA-256 |
| --- | --- |
| Replay HTML | a5ad25e8a8ea89504bc0a7ed1d6aadd50691951fb89cce1b1928dafe65134d65 |
| Fixed manifest | 3450a4290a2c32bb41384c5501874c268367465bb12cca7558e56e762f6d68c7 |
| Vox reference | c5dd1779ddab5ff16ed6f9964ab4c818906a9660ef73182a39f790ddb841e713 |
| Brave reference | 6aa89023663118b923d5c7389c66a0f1cce33e0c7a87a30302cd6f206e2544a0 |
| Vox | 5a10cba16ca2ac851789c441530f8776e8f4e01c589f0c7a2a86a6e988b8ad3b |
| Build inputs | d68e400a063ee21e948c2e5e455cfc3407d36a161b1401f0a20eaf90bca52b11 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Benchmark inputs | 83bb2f685883a1588d92841acd79b15f4ad3dcbf5706b6be759edcbfed9fdc2c |
| Runtime library manifest | 941f072c6284c394dc8fde22e9b03cef2948e060e0e5bbe5220eb81fab132bde |

## Unprofiled launch instructions

| Round | Control | Candidate | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 18446209488 | 18382541990 | 14705299205 | 14717301738 |
| 2 | 18270390572 | 18148854757 | 14534523859 | 14554430261 |
| 3 | 18382147147 | 18221884716 | 14411922768 | 14436049840 |
| 4 | 18522868405 | 18289435846 | 14395768469 | 14424584457 |
| 5 | 18416680698 | 18522888456 | 14380801825 | 14406214975 |
| 6 | 18438217958 | 18367551720 | 14407775609 | 14407775609 |
| 7 | 18314413327 | 18411041653 | 14526215269 | 14526901590 |

The median fell from 18416680698 to 18367551720 instructions (0.27%).
Five rounds improved. Rounds five and seven regressed. This difference
is within run variation and the stage diagnostics explain only a small
part of it. Brave's median interval was 14411922768–14436049840. Vox
used 27.45% more instructions than the lower median. The highest Vox
divided by the lowest Brave was 1.28803. The 10% gate failed.

All 21 captures matched their engine's original reference and passed
content checks with 87 headlines and body text SHA-256
8c9fdb26523e506411e4fb2e086565b84ee3d80e5bdc081d6518e5f45b3a689b.
Vox decoded three visible images and Brave two. The two references
differ by 2415428 of 3145728 pixels. All kernel and browser trial exits
were zero. The driver and guard exited 1, adopting 77 processes with
no adoption error and peak sampled RSS 877379584 bytes. The 18-CPU host
saw one-minute load 10.04–12.61 at trial starts during
19:35:46–19:37:44 MSK.

## Live and comparison checks

The same build's guarded tools/bbc_three_browser_instructions.py
--pilot-only recorded Vox 18215589556, Brave 14467472818–14468029303
and Firefox 162.0 39977370633–40029905484 through WebDriver PNG delivery.
All content checks passed. Vox and Brave matched the original PNGs.
Firefox decoded two visible images and had no previous reference for
this archive. Its executable SHA-256 was
6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c
and its PNG SHA-256 was
981071ae599cc381fc27f52249b5c30c3dd799bcecea676d63a9a08109afae29.
Browser trials, driver and guard exited zero. This single launch per
engine is diagnostic only.

A fresh six-second live proxy check on the candidate reached complete
with 87 headlines and 125620 reused ancestry answers. Live and replay
ran JavaScriptCore with native timer dispatch. NGAS dotcom-bootstrap.js
failed CORS and timed out live. The live browser and guard exited zero.
This confirms use of the cache on live BBC without establishing a live
timing gain.

## Focused verification

V 0.5.3 4f0af06 compiled with -memory-limit 10G -enable-globals -d vox_ui2
-w, repository and Build/v/modules on the module path and -skip-running
-o CHECK. Separate 3 GiB guards ran layout/paint_coordinate_session_test.v
under default GC and -prealloc -gc none. The default run was repeated
after the layout index guard was refined. The default GC checks also
covered layout/chromium_svg_root_paint_offset_test.v and
layout/overflow_alignment_test.v. All final tests passed with the cache
on and off. Compilers, tests and guards exited zero.

Guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh produced
seven exact matches. Inline-node differed from upstream by 6106 pixels,
ordered-list by 2345, text-decorations by 9976 and canvas-text by 2033.
All four actual PNGs were byte-identical when repeated with
VOX_RETAIN_SVG_ANCESTOR_WALKS=1. Both comparisons and guards exited 1.

A separate guarded comparison of svg-nested-viewport-positioning,
svg-overflow-hidden, svg-overflow-visible, svg-image-clipped-to-viewport,
svg-relayout-preserves-fixed-foreignobject and
svg-foreignobject-replaced-background-in-paint-contained-svg matched all
six references exactly. The comparison and guard exited zero.
