# BBC layout reuse after font loads, 14 December 2026

## Same-executable comparison

Commit 620526e64 reduced the median launch instruction count by **3.05%**
from 24872675290.5 to 24113646576 in eight alternating pairs. All eight
counts fell. Layout pass counts varied. The gain covers the full capture
workflow and does not establish an elapsed-time gain on live BBC.

The [preceding profile](BBC_LAYOUT_INPUT_INSTRUCTIONS.md) found repeated
environment changes. A live pre-change proxy trace here had five full
layouts after environment changes. A new font generation still rules out
incremental layout. During a full pass over a retained tree, clean
formatting contexts can now reuse committed or measurement results when
every relevant original font cascade remains current. This includes
ancestor fonts used for relative units. Missing or replaced cascades,
a further generation change during the pass, and changes in viewport,
scale, font policy or style environment prevent this reuse.

| Pair | First | Control | Reuse | Control attachments | Reuse attachments |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | Control | 25016019752 | 24405082831 | 12 | 12 |
| 2 | Reuse | 24746637655 | 24135654241 | 11 | 11 |
| 3 | Control | 26127427086 | 24021193799 | 13 | 11 |
| 4 | Reuse | 24352499687 | 24091638911 | 10 | 11 |
| 5 | Control | 24508447205 | 24270410092 | 11 | 12 |
| 6 | Reuse | 24998712926 | 24060246816 | 12 | 11 |
| 7 | Control | 24738446136 | 23627200672 | 12 | 10 |
| 8 | Reuse | 25092260703 | 24250562169 | 12 | 11 |

The control set VOX_DISABLE_FONT_SUBTREE_REUSE=1. The pre-change pilot
used 24488577398 instructions. Two separate diagnostics enabled
VOX_INCREMENTAL_LAYOUT_DIAGNOSTICS=1 and VOX_VERIFY_INCREMENTAL_LAYOUT=1.
The candidate used 29096267276 instructions and recorded 3482 successful
font checks allowing reuse. Ten comparisons against full geometry checked
24772 entries with zero mismatches. Control used 27940084055 instructions
with zero hits and six comparisons covering 14775 entries, also exact.
Neither diagnostic entered the medians. All 18 captures passed content
checks with 88 headlines and matched the original pilot pixel for pixel.
The guarded driver and all browsers exited zero. The guard adopted 36
processes without error and sampled 814006272 bytes peak RSS. One-minute
load ranged from 7.13 to 8.32 on 18 CPUs at 13:05–13:06 MSK.

## Inputs and scope

A live HTTP proxy capture, raw cache and six-worker prefetch supplied
580 responses to page_archive.py and bbc_replay_clock.py. A malformed
optional font URL returned 404. The fixed-clock archive replayed original
HTTPS origins through a local non-forwarding SOCKS proxy. Fresh processes,
private profiles and caches, retained OS caches, author scripts, a 1024×768
viewport at 2× and two seconds of settlement were used throughout replay.
JavaScriptCore initialized and executed scripts. The BBC bootstrap CORS
failure persisted.

The paired driver used bbc_browser_instructions.prepare_capture and
bbc_three_browser_instructions.measure with --capture-reference and
--timeout 60. Both cohorts used run_memory_bounded with --adopt-pids-from
and the same registry for --memory-guard-registry. Inputs were fingerprinted
around each launch. Exclusive macOS coalition counters include startup,
window setup, owned services and exited helpers through document PNG
encoding. Vox ends before file write. The replay proxy, work outside the
coalition including external GPU work, subsequent audits and teardown are
excluded.

The managed worker superseded the first build of 620526e64 for a concurrent
0.1.9 version bump affecting only packaging. The measured executable was
94ff8d2c3 with identical layout sources and unchanged build input hashes
during compilation. Both production receipts used V -prod with 33 parallel
C units and reported a dirty checkout.

| Input | SHA-256 |
| --- | --- |
| Fixed manifest | 8194cfc03415aa6e255d4c2362fb916ec659247fe8158cc32b9a37cd17c44e63 |
| Vox 81d787979 | 40c90688d97e783fdf0e437c9bdecdc6b433f938dc495d8dc2f6c3c24db3a5cb |
| Original PNG | 937d80fe22547f6ab9481250319f76dd2fe6c79332560629e55b4db5d9eef898 |
| Vox 94ff8d2c3 | cb1236db7b35187e25e16e69eb4a03af683ff95cfc4e5db709b70b6dce054f23 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Brave pilot | f3d3d70b199ef8743134d28227663f48fc53bb65f474de07ad7a869f6cf16f6f |
| Firefox pilot | 5aee674a48d77b9da829961bd95f300a910bff22d2812b09f2e65efd34fb0550 |
| Pinned .dylib entries, Python json.dumps with sort_keys=True | dc39ff34467d03ddc297917e42696e7ccff3d71a8ed82389a3859fc9ddb39b7f |

## Seven rounds with Brave and Firefox

Brave used fewer instructions in all seven rounds. The medians were
24189012948 for Vox, 14332069105–14332550946 for Brave and
47654280427–47667741508 for Firefox. Maximum Vox divided by minimum
Brave was 1.741. Vox would need another 40.7% reduction to match the
lower Brave median.

The tools/bbc_three_browser_instructions.py driver used --archive,
--output and --memory-guard-registry. Odd rounds ran Vox, Brave and
Firefox in that order, even rounds reversed it. Brave and Firefox
intervals bracket CDP and WebDriver PNG delivery respectively.
The 18-CPU host sampled one-minute loads of 7.17, 9.33, 8.01 and 7.04
from 13:06 to 13:08 MSK. The guard adopted 162 processes with no errors
and sampled 2451390464 bytes peak RSS. Driver, guard and browsers exited
zero. All attempts are included.

All 24 captures passed the 88-headline audit with identical body text.
Each engine matched its own pilot exactly. The Vox pilot matched the
pre-change PNG. Vox showed three decoded viewport images versus two in
Brave and Firefox. Cross-engine pixel equality remains unverified.

| Round | Vox | Brave lower | Brave upper | Firefox lower | Firefox upper |
| --- | ---: | ---: | ---: | ---: | ---: |
| Pilot | 24313439743 | 14536201435 | 14569178902 | 48275050011 | 48275366825 |
| 1 | 24019923020 | 14234982528 | 14251580101 | 47529283044 | 47532020846 |
| 2 | 24228793346 | 14332069105 | 14332550946 | 46743013754 | 46760509023 |
| 3 | 24779664953 | 14336453072 | 14365053937 | 47654280427 | 47667741508 |
| 4 | 24340850111 | 14310718458 | 14311619383 | 97456075251 | 97482701425 |
| 5 | 24189012948 | 14406107615 | 14407045704 | 48371654360 | 48376452915 |
| 6 | 24177492175 | 14354091668 | 14354091668 | 47491607063 | 47510743155 |
| 7 | 23958347021 | 14278178707 | 14295456041 | 47694416458 | 47697568716 |

## Validation

The 3 GiB memory guard ran V 0.5.3 4f0af06 with -memory-limit 10G
-enable-globals -d vox_ui2 and the staged modules. The layout tests
intrinsic_font_reuse_test.v, first_call_answer_test.v and
measurement_subtree_reuse_test.v passed with default GC. The intrinsic
font suite also passed with -gc none. All test and guard exits were zero.

SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh exited 1 on
both paths. All 11 actual PNGs were byte-identical between them. The
same three upstream comparisons failed as in the preceding run.
Inline-node differed by 6106 pixels, ordered-list by 2345 and
text-decorations by 9976. Tolerances were unchanged.

A separate live proxy launch with six seconds of settlement, thread
diagnostics and JavaScriptCore exited zero. It reported a complete BBC
document with 88 headlines, 121 images and 6413 successful reuse checks.
This establishes live eligibility only. The executable hash remained
unchanged across the measurements and checks.
