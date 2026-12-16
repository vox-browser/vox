# BBC initial fallback fonts, 14 December 2026

Commit 5d4bb95d5 prepares the same font faces and starts their display
periods during initial text discovery. It defers creating an invisible
fallback variant until shaping requests one. The previous scan looked
up the variant for each code point and then discarded the return value.

## Diagnostics

Separate instrumented production launches during runtime library discovery
and verification measured the initial_font_text_walk thread stage.
The first walk used about **93% fewer instructions**. The second walk,
after pending fonts settled, changed little. All four launches matched
the original Vox PNG and passed content checks. These traces establish
component behavior only.

| Diagnostic | Control first | Default first | Control second | Default second |
| --- | ---: | ---: | ---: | ---: |
| Discovery | 285568473 | 20671785 | 5268366 | 5361285 |
| Verification | 283618555 | 20745665 | 5292271 | 5332683 |

The reference pilot on the preceding production build sampled JavaScriptCore
at the capture audit. Of 1530 traces, 632 showed a host call under
__queryElements, including synchronous geometry reads that can trigger
layout. Those inclusive samples cannot separate binding overhead from
layout. The pilot also reported the unavailable Arial source for
BBCReithSans-fallback. Its instrumented launch counts were 29695682131
for Vox and 14760095392–14763558415 for Brave. Both browsers, driver
and guard exited zero.

## Protocol

A fresh BBC homepage fetched through HTTP proxy 127.0.0.1:52610 was
sealed with page_archive.py and bbc_replay_clock.py. The 580 responses
include the malformed Freight font URL's 404. Both engines used the same
author scripts, fixed Date, local replay, 1024×768 document viewport,
2× scale, two-second settlement, fresh profiles and private caches.
OS caches were retained. The exclusive macOS coalition counts include
startup, native target setup, owned services and exited helpers through
PNG encoding in Vox and the CDP delivery bracket in Brave. Capture audit,
teardown, replay, GPU execution and outside services are excluded.

The guarded tools/bbc_browser_instructions.py run used --archive,
--output, --timeout 60 and --memory-guard-registry matching the guard's
--adopt-pids-from after clearing ambient proxy variables. The
--capture-reference pilot fixed each engine's own reference.
--expected-vox and --expected-brave used those unchanged PNGs with
--repeat 7 and --control-vox-app Build/v/Vox.app. A wrapper set
VOX_RETAIN_INITIAL_FONT_VARIANTS=1 only on controls. Tracing was confined
to pilot and library diagnostics. Vox used JavaScriptCore. The measured
order was control, default, Brave in odd rounds and reversed in even rounds.

| Input | SHA-256 |
| --- | --- |
| Original document | c77198d44c59cf8b61e4d778e63e0ec699e47736a6cad83c8d8b0a31aff5fce5 |
| Fixed manifest | 6e95de5a5c3fe9ffb5c58e79761f7b675077d8098445c2f9edf46f6bd4b7a1c9 |
| Pilot Vox | afe76032b341a8ac5c05206c9312a4728d483f4b888a028fde1ccb2b4e8fd7d0 |
| Vox 0.1.9 dirty ebc813ff8 verified against 5d4bb95d5, -prod 33 parallel C units | bfd5b47cba129b9955d1a6e047ea56d90d185fb804e15275f1373c362400aca3 |
| Runtime library manifest | f580c848b1f4f9a83a9c33fd210e4f722cc97bf1bfb39bbfda63089d88610747 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Vox pilot PNG | cc4266d112c1ec78abc047084e27d21ac93f62cfba816c2716d9507adc60f84c |
| Brave pilot PNG | 28f220454f579ed0120547d873c7a1285bdc0744b440f69bc4f7a1a51de5c551 |

## Observed launch instructions

| Pair | Control | Default | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 20154737382 | 20095284083 | 14393612833 | 14395999351 |
| 2 | 20033781021 | 20138640629 | 14448486203 | 14478458298 |
| 3 | 20470969808 | 20815398299 | 14295133976 | 14304482661 |
| 4 | 20278745541 | 19941286264 | 14347821600 | 14355965699 |
| 5 | 20445072669 | 20857318797 | 14373499797 | 14398591230 |
| 6 | 20222982237 | 20435467351 | 14360120327 | 14361690045 |
| 7 | 20296256296 | 20284583420 | 14061659379 | 14062098400 |
| Median | 20278745541 | 20284583420 | 14360120327 | 14361690045 |

**No full-page gain established.** Default beat control in three rounds
and lost four. Its median rose 0.029%. Maximum default divided by minimum
control was 1.0411. Maximum default divided by minimum Brave lower bound
was 1.4833. Vox would need to remove 29.21% of its median instructions
to match the Brave lower median. The 90% gate failed. These instructions
do not establish elapsed rendering time.

All 21 launches exited zero and matched their engine's reference, 87
headlines and body SHA-256
c770bc302ac5b4c4646bd19990e491fbd0ef3f851dfc527a291b24f8fab1f061.
Between engines, 2446457 of 3145728 pixels differed. The driver and
guard exited 1 on performance. The guard adopted 80 processes without
error and observed peak RSS of 922173440 bytes. The run spanned
16:23:41–16:27:10 MSK on 18 CPUs with one-minute load 24.33–46.44.
Contention and variation limit attribution. Firefox was outside this run.
The [earlier three-browser attempt](BBC_MEDIA_INSERTION.md) used another
fixture and failed helper ownership verification.

## Where the difference narrowed

Median cumulative Vox process checkpoints in the same seven rounds
exclude other coalition members. The difference had largely disappeared
by capture. These checkpoints cannot assign the cause.

| First checkpoint | Control | Default |
| --- | ---: | ---: |
| install_total | 3042027296 | 2685235117 |
| paint_commands | 6948451694 | 6776905415 |
| capture_started | 19412497359 | 19409308100 |

Median frame_prepared counts were 379 and 382. A separate default
VOX_TRACE_REDRAWS=1 replay with --capture-reference --reference-engine vox
recorded 293 frame preparations and 1887 redraw requests including 258
from browserjs callbacks. Browser, driver and guard exited zero.
Measure callback and synchronous layout costs separately before changing
redraw scheduling.

## Checks

Fresh six-second live proxy diagnostics on the pilot and measured builds
showed JavaScriptCore script activity. The initial text walks used
285414257 and 20171270 thread instructions. Both browsers and guards
exited zero. Live responses and builds were unmatched, so these only
confirm the path ran.

With V 0.5.3 4f0af06, -memory-limit 10G -enable-globals -d vox_ui2
and the repository module path, layout/initial_document_fonts_test.v
and the isolated test_font_preparation_respects_coverage_and_defers_invisible_fallback_storage
passed under a 3 GiB guard. The full css/font_cascade_test.v exited 1
with default GC and -gc none. The registration width and old family
assertions at lines 151 and 453 fail outside the changed lookup.

Guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh exited
1 in both modes with the same pinned executable. All eleven actual PNGs
were byte-identical across modes. Four differed from upstream in both
runs, inline-node by 6106 pixels, ordered-list by 2345, text-decorations
by 9976 and canvas-text by 2033.
