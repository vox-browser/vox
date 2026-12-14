# BBC layout input snapshot, 14 December 2026

Commit 2ff667cd8 collects the last committed container dimensions during
the existing image and replaced-size walk. This removes a separate tree
traversal and its temporary stack on every geometry pass. Continuations
still share a single entry and the DOM mirrors are reset only after collection.

## Matched replay

The observed median fell from 24973919639.5 to 24945755482 instructions
(0.113%). **The page-level effect is inconclusive.** Four pairs regressed.
The number of layout attachments varied and the spread exceeded the
difference. The prepared DOM attachment test overlapped the diagnostics
and early pairs through approximately 12:53:28. One-minute load sampled
6.88–10.94 on 18 CPUs during the 12:52–12:54 MSK series.

| Pair | First | Control | Combined | Control attachments | Combined attachments |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | Control | 25472010449 | 24750189598 | 14 | 12 |
| 2 | Combined | 25334235496 | 25962507337 | 13 | 15 |
| 3 | Control | 25023934382 | 24960607200 | 13 | 12 |
| 4 | Combined | 24923904897 | 24717106206 | 13 | 12 |
| 5 | Control | 24712599559 | 24930903764 | 12 | 13 |
| 6 | Combined | 24777334447 | 25144066007 | 13 | 13 |
| 7 | Control | 24749874546 | 25119307660 | 12 | 13 |
| 8 | Combined | 25597828412 | 24640680446 | 13 | 12 |

The control set VOX_SEPARATE_CONTAINER_SCAN=1 in the same production
executable. The series used bbc_browser_instructions.prepare_capture
and bbc_three_browser_instructions.measure with pinned inputs and the
guard's shared adoption registry. All 18 launches including diagnostics
exited zero, passed content checks with 88 headlines and matched the
original pilot PNG exactly. The pilot used 24572961953 instructions.
Driver and guard exited zero with 36 adopted processes, no adoption
error and sampled peak RSS of 851312640 bytes.

Separate VOX_DIAGNOSTIC_LOAD_STAGES=1 and
VOX_DIAGNOSTIC_THREAD_LOAD_STAGES=1 captures recorded the
layout_input_snapshot main-thread interval. Combined ran first with
11 calls totaling 102240807, median 8529230, and 41573195621 launch
instructions. Control had 12 calls totaling 113711990, median 8849989.5,
and 41728394500 launch instructions. The different call counts prevent
attributing the total difference to the traversal. The live pre-change
profile saw 24 geometry passes, including seven incremental rejections
due to an environment change. That check covers viewport, scale, fonts
and style environment. The profile does not distinguish the cause.

## Inputs and checks

A live HTTP proxy capture, raw resource cache and six-worker prefetch
provided 580 responses for page_archive.py and bbc_replay_clock.py.
One malformed optional font URL returned 404. Replay used original HTTPS
origins through a local non-forwarding SOCKS proxy, fresh processes and
private caches, retained OS caches, author scripting, a 1024×768 viewport
at 2× and two seconds of settlement. JavaScriptCore initialized and ran
scripts. The BBC bootstrap CORS failure persisted.

Both V -prod receipts used 33 parallel C units and marked the checkout
dirty. Counts cover exclusive macOS coalition creation to encoded document
PNG, including startup, window setup, owned services and exited helpers.
Vox ends before file write. The proxy, outside GPU and service work,
post-capture audits and teardown are excluded. No live time gain is claimed.

| Input | SHA-256 |
| --- | --- |
| Fixed manifest | 75eca1ddc456037d11a7630115ac73c645f051baecfafefddac138c44bdd6ba6 |
| Vox bb8d2139f | 720b0a00a216ee1b228d6cc42ee4fe4863698380a0d1a428e352acbb97e0c7fe |
| Original PNG | 08b9d7d9cc9d0149c455c9c75c9c354fc15dde7425c21f5b790604139052a290 |
| Vox 2ff667cd8 | 87ca7bf3bf3fffb3586abbeb9b5a1fb61492cb8876f9beb765fdee5e2e27075b |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Brave pilot | 07eaceee360d54d2d44a2febf933920e3bbd2edb08737caeaab42b6b6c33a08c |
| Firefox pilot | 3973fe1afb727a2f6cd12d256ed88a41464955149284c77b63ba75980e55702b |
| Pinned .dylib entries, Python json.dumps with sort_keys=True | dc39ff34467d03ddc297917e42696e7ccff3d71a8ed82389a3859fc9ddb39b7f |

## Three browsers

Brave used fewer instructions in all seven rounds. Median launch counts
were 25101181614 for Vox, 14354583530–14363373762 for Brave and
46778814844–46779560623 for Firefox. Maximum Vox divided by minimum
Brave was 1.861. Vox would need 42.8% fewer instructions to match the
lower Brave median. Firefox round 6 is retained.

The memory-guarded tools/bbc_three_browser_instructions.py run used
--archive, --output and --memory-guard-registry with --adopt-pids-from
pointing to the same registry. Inputs were checked around every launch.
Odd rounds ran Vox, Brave, Firefox and even rounds reversed that order.
Brave and Firefox endpoints bracket CDP and WebDriver delivery respectively.
Sampled one-minute loads were 5.40, 6.64, 7.71 and 10.19 between
12:55 and 12:57 MSK. The guard adopted 155 processes with no adoption error
and sampled 2493136896 bytes peak RSS. Driver, guard and all browsers exited zero.

All 24 captures passed the 88-headline audit with identical body text hashes.
Every measured PNG matched its own engine's pilot. The Vox pilot matched
the pre-change reference. This fixture differs from the [previous
comparison](BBC_EMPTY_TASK_INSTRUCTIONS.md), whose Brave failure remains
unresolved. Vox had three visible decoded images versus two in Brave and
Firefox. Cross-browser pixel equality is unverified.

| Round | Vox | Brave lower | Brave upper | Firefox lower | Firefox upper |
| --- | ---: | ---: | ---: | ---: | ---: |
| Pilot | 24741860749 | 14705866541 | 14717387794 | 45103809214 | 45113882222 |
| 1 | 25133840840 | 14480043491 | 14486662294 | 46943863851 | 46943863851 |
| 2 | 25101181614 | 14354583530 | 14363373762 | 46742801001 | 46742859300 |
| 3 | 24657654222 | 14321273424 | 14326004171 | 46317863306 | 46377063523 |
| 4 | 25316545317 | 14222825046 | 14258843042 | 46778814844 | 46779560623 |
| 5 | 24784284464 | 14485341405 | 14522782195 | 50589643011 | 50601624676 |
| 6 | 24860901359 | 14229738677 | 14257726231 | 94747090650 | 94782859660 |
| 7 | 26462353221 | 14399980998 | 14399980998 | 46705101852 | 46705625917 |

## Regression checks

V 0.5.3 4f0af06 with -memory-limit 10G -enable-globals -d vox_ui2
and staged modules ran the layout tests under the 3 GiB guard.
layout_input_snapshot_test.v passed with default GC and -gc none.
container_query_stabilization_test.v and prepared_dom_attachment_test.v
passed with default GC. dom_layout_bridge_test.v exited 1 on both paths,
with an accessible-name whitespace failure at line 176 and a missing
hidden-descendant style at line 429.

SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh exited 1
on both paths. All 11 actual PNGs were byte-identical between paths.
Both failed upstream comparisons for inline-node (6106 pixels),
ordered-list (2345) and text-decorations (9976). No tolerance changed.

A separate live HTTP proxy check with the production executable,
JavaScriptCore, six seconds to settle and thread diagnostics exited zero
with a complete BBC document, 88 headlines, 121 images and 30 snapshot
stage entries. The executable hash was unchanged throughout validation.
