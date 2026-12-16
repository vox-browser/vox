# BBC element wrapper construction, 14 December 2026

The first live proxy diagnostic recorded 2469 childNodes:64 queries.
In a separate instrumented JavaScriptCore run, 2419 such queries occurred
inside one execution interval of about 2695 million main-thread instructions.
That interval includes script execution, native DOM operations and layout.
Recording redraw stacks substantially raised counts and was excluded.

Before fa6df3a9f the element wrapper constructor allocated four own attribute methods
and deleted them after registration. Native HTML and SVG elements now
inherit these methods directly from Element.prototype. Legacy text and
fragment wrappers keep the original own properties in the same order.
VOX_RETAIN_OWN_ATTRIBUTE_METHODS=1 enables the old constructor and deletes
on the same executable.

## Fixture and pilots

The HTTP proxy at 127.0.0.1:52610 supplied the live document, native
cache and additional resources. page_archive.py and bbc_replay_clock.py
sealed 580 responses including 13 dynamically requested scripts and an
optional malformed Freight font URL. The original author scripts ran
with Date fixed to the HTTP response time. The initial reference attempt
rejected Vox before launch due to ambient NO_PROXY and no_proxy.
Brave exited zero at 14853866543–14856505977. The driver and guard exited
1. With all proxy environment variables cleared, the reference pair
passed at 19731617428 for Vox and 14153621784–14162330110 for Brave.

A separate pre-change tools/bbc_three_browser_instructions.py --pilot-only
launch on the same fixture recorded the following diagnostics. The first
invocation rejected an unsupported --timeout argument before any launch
(exit 2). Both successful pilot drivers, guards and browsers exited zero.
The Firefox bracket includes WebDriver screenshot delivery.

| Engine | Lower | Upper |
| --- | ---: | ---: |
| Vox | 20253189059 | 20253189059 |
| Brave | 14754986282 | 14759678007 |
| Firefox | 46382315272 | 46382958652 |

Vox matched its original reference exactly. Brave differed by 155 pixels
in this pilot. We kept the first complete pair's references unchanged.
The three body text hashes matched
716aa0dc1534b9b1253cf579bb38284f9719e3d232529aea241449549fb50d05.
A single Firefox capture does not establish a seven-round comparison.

| Input | SHA-256 |
| --- | --- |
| Original HTML | 64ab53eba4b866e18ba919fa7e62137e4ef2e0896bf1cbe28f63182c2c1e0066 |
| Fixed manifest | d1fabcca63d59ad9bf1323fdf7efb10dc807437f59bd263939cd37273ac54412 |
| Pre-change Vox, 33 parallel production C units | 33334fc07afdf54b33c3d2809dd36af75fcba34d4c1c4d714e8b7fcecca2def7 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox reference | c0df77eb738a22f8a0bdad9a63fbb581f6e0b3766a688717f5f7de03895ec0f0 |
| Brave reference | d5cdcb0d4753bd90c1d95ef369878ee07139ddb461d851de229dd57b10a82479 |
| Firefox pilot | b3ee3104e18083f289d03aa60c603c567cc057b4d804238dc9259455662513e4 |
| Measured Vox, 33 parallel -prod C units | 73de01f8ba024630fb5b410bea54cf231b71ef8d1d696d82169b478ca1198de9 |
| Build inputs, dirty a6b061f5d verified at 36cd57ca7 | 23457e5886e3d6da7283dc03d7227013a5f37239a50bc1f08194112df39d4b2d |
| Runtime libraries manifest | 1b870226d975bf2a8bf4a6a77f44abf75d11cbc9f15fc257fe35398e6b22f82e |
| Benchmark inputs manifest | 4222aaf5b5b62bdf55ec297334825a7cc1d6b51c63fc938a2b4ec97efca76280 |

## Instrumented replay

Runtime library discovery and verification used VOX_COMPACT_QUERY_DIAGNOSTICS,
VOX_DIAGNOSTIC_LOAD_STAGES and VOX_DIAGNOSTIC_THREAD_LOAD_STAGES separately
from the timed runs. All four exited zero and passed pixel and content
checks. JavaScriptCore loaded, the bootstrap evaluated, and author script
execution triggered live DOM queries. All four recorded 2469 child
prefetch requests. The execution interval with 2419 requests includes
a large synchronous layout. Subtracting outermost nested instruction stages
leaves JS and binding work including diagnostic overhead.

| Diagnostic | Control inclusive | Default inclusive | Control excluding nested | Default excluding nested |
| --- | ---: | ---: | ---: | ---: |
| Discovery | 4042560719 | 3934860080 | 2241111001 | 2171622038 |
| Verification | 3960238937 | 3896303401 | 2172315461 | 2160522251 |

## Launch instructions

The guarded tools/bbc_browser_instructions.py invocation used --archive,
--output, --timeout 60, --memory-guard-registry matching --adopt-pids-from,
--expected-vox and --expected-brave from --capture-reference, --repeat 7
and --control-vox-app Build/v/Vox.app. A wrapper set the control flag
only on the control launches. Order was control, default, Brave in odd
rounds and reversed in even rounds.

All launches used private empty profiles and caches, retained OS caches,
replay-only SOCKS/TLS, a 1024×768 document at 2× and two seconds of
settlement. Exclusive coalition counts include startup, native target
setup, owned services, exited helpers and readiness polling through
encoded PNG before file write for Vox and through CDP delivery for Brave.
Audits, teardown, GPU execution, replay and outside services are excluded.

| Round | Control | Default | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 20315720596 | 20075427448 | 14713672419 | 14722658801 |
| 2 | 20211783242 | 19923401934 | 14223741195 | 14227023899 |
| 3 | 20046209383 | 19887465986 | 14000666027 | 14002098049 |
| 4 | 20600417028 | 20035372073 | 14488607663 | 14511381064 |
| 5 | 20119825705 | 20079472831 | 14484747187 | 14506340450 |
| 6 | 20048951217 | 19842452210 | 14305545623 | 14305545623 |
| 7 | 20106760173 | 20009541097 | 14234688879 | 14241043757 |
| Median | 20119825705 | 20009541097 | 14305545623 | 14305545623 |

**The observed Vox median fell 0.55% (110284608 instructions).**
The default used fewer instructions than the control in each round.
The minimum and maximum were 19842452210 and 20079472831 for default,
20046209383 and 20600417028 for control. Maximum default divided by
minimum control was 1.00166. Host contention limits attribution.
This does not establish a 10% improvement or a wall-clock speedup.

**The browser comparison failed validation.** All 21 processes exited
zero and passed the body text and 88-headline checks. All 14 Vox PNGs
matched. Brave's seven audit exits were 1 due to pixel mismatches of
155, 155, 155, 155, 155, 257389 and 155. The two browser references
differed in 2439720 of 3145728 pixels. Vox had three decoded viewport
images and Brave had two. The Arial source for BBCReithSans-fallback
was unavailable in Vox. Maximum Vox divided by minimum Brave lower
bound was 1.43418. Matching Brave's observed median would require a
28.51% reduction. None of these Brave counts establish acceptance.

The rounds ran 16:44:00–16:48:19 MSK on 18 CPUs with one-minute
load 135.90–208.19. The memory guard adopted 81 processes without error,
observed 878477312 bytes peak RSS and exited 1 with the driver.
All inputs stayed pinned.

## Checks

V 0.5.3 4f0af06 initially exceeded the 3 GiB guard during compilation
(child 137, guard 125). The separate compile under the standard guard
used -memory-limit 10G -enable-globals -d vox_ui2 -w with the repository
module path and -skip-running -o CHECK compact/shared_properties_test.v.
Compilation and both 3 GiB test runs exited zero. The eight tests include
inherited method identity, attribute writes, reads and removal across 259
wrappers. A separate Node check compared the old and new literals for
div, img, svg, #document-fragment and #text. Own key order and method
bodies matched.

Guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh
exited zero with the measured binary. All eleven cases had zero differing
pixels, covering svg-image-source-switch-same-size, SVG and HTML paint
server ID collisions, gradient stop moveBefore, addition, color animation
and offset changes, transform and href updates, hidden inherited style
changes and gradient removal from defs.

A fresh six-second live HTTP proxy screenshot with the measured binary
and VOX_COMPACT_QUERY_DIAGNOSTICS=1 recorded 2462 child prefetch queries.
The browser and guard exited zero. This confirms live use only. Live
responses were not pinned across visits. The next expensive operation
to isolate is the synchronous layout inside the script interval above,
which used 1732446931–1797705124 thread instructions in the four traces.
