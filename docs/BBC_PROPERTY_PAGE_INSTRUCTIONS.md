# Reusing computed property pages on BBC, 14 December 2026

Commit cb88fa328 reuses an element's prior immutable page when all 16 raw
value pointers match. Changed values and writable source pages take the
ordinary interning path. Preallocated builds require both stores to have
the same document recycling pool. The new path avoids hashing and lets the
invalidation comparison skip the entire page. Both broad restyles still
run. A separate diagnostic reported at least 1,000 page hits each in the
2,345 and 2,066 element passes.

## Same-binary control

Four alternating pairs used the production binary below. Only controls set
VOX_DISABLE_PREVIOUS_PROPERTY_PAGES=1. Median launch instructions fell
from 24,388,093,161.5 to 23,942,248,058 (1.83%). The second pair regressed
and the ranges overlap. The observed difference cannot be assigned entirely
to page reuse. No live timing or isolated rendering gain is established.

| Pair | First | Control | Candidate |
| --- | --- | ---: | ---: |
| 1 | Control | 24283461489 | 23292375993 |
| 2 | Candidate | 23968733452 | 24507860418 |
| 3 | Control | 24492724834 | 24466868157 |
| 4 | Candidate | 24987948419 | 23417627959 |

The HTTP proxy capture retained the malformed optional URL's 404. The
567-response discovery replay failed the headline audit (19608045832).
Adding 11 requested scripts through the proxy produced the 578-response
fixture used below. The new pilot (24531678938), diagnostic (24640623858)
and all eight trials passed the 87-headline audit with exact control
pixels. JavaScriptCore initialized and ran author scripts. The diagnostic
reported a bootstrap CORS error, two further chunk misses and an NGAS
timeout. The replay is incomplete.

The [previous launch protocol](BBC_TAG_LIST_INSTRUCTIONS.md) used
page_archive.py capture, bbc_replay_clock.py, bbc_browser_instructions.prepare_capture
and bbc_three_browser_instructions.measure with a 65-second timeout. Fresh
profiles and caches, retained OS caches, original HTTPS origins over private
SOCKS replay, fixed page date, author scripts, 1024 × 768 at 2× and two
seconds of settlement were shared. Exclusive macOS coalition counts include
startup, native window setup, exited tasks and owned services through encoded
document PNG. Vox ends before file write. External services, GPU work,
replay, post-capture audits and teardown are excluded.

Pilot and series exited zero under run_memory_bounded with separate shared
PID registries for guard and driver. The guard adopted 2 and 18 processes
respectively with peak sampled RSS 673579008 and 746127360 bytes. The
18-CPU host recorded one-minute loads 21.43–26.78 for the series starting
11:46 MSK. The dirty production receipt verified at cb88fa328 used V -prod
with 33 parallel C units. The driver checked pinned browser, dependency,
fixture and reference hashes around launches.

| Input | SHA-256 |
| --- | --- |
| Vox | d77cbd25cec482fd2d3f4f5139d0f052e1df6836a4af85b163dcb545609c7882 |
| Fixed manifest | bcbc5c8f432d1e330904bbd8a00293c6b3907c44a65a22b5111afcaa39c8dce4 |
| Control PNG | 36097474418acfea243072783c0ef280a8bcfb0fb1199e8b3b19b05bfcd02b4e |

## Focused checks

V 0.5.3 4f0af06 with -memory-limit 10G -enable-globals passed
css/previous_property_pages_test.v under default GC, -gc none and
-prealloc -gc none. The preallocated css/computed_property_recycling_test.v
also passed. The default-GC css/computed_property_store_test.v failed both
with and without reuse. Its expected 208-byte store measured 224 bytes and
the collection probe retained the document (mask 1). Neither assertion was
changed.

## Seven three-browser rounds

Brave led in all seven rounds. Vox's median was 23,794,942,767 against
14,119,768,039–14,131,826,209 for Brave and 47,078,969,477–47,113,301,872
for Firefox. Maximum Vox divided by minimum Brave was 1.753. Matching
Brave at the median requires about 40.7% fewer instructions.

The same Vox binary, fixture and conditions were used by
tools/bbc_three_browser_instructions.py with --archive, --output and
--memory-guard-registry under run_memory_bounded --adopt-pids-from.
Brave and Firefox bracketed screenshot delivery via CDP and WebDriver.
Odd rounds ran Vox, Brave, Firefox and even rounds reversed that order.
The 18-CPU host sampled one-minute loads of 55.09, 66.58, 26.55 and 16.44
during the run at 11:48–11:51 MSK. The guard adopted 159 processes,
sampled peak RSS 2526085120 bytes and reported no adoption error.
Guard, driver and all browsers exited zero. All 24 content audits
passed with identical body text hashes and 87 headlines. Each of the 21
measured captures matched its own browser's pilot. Vox's pilot matched
the control above. Vox reported three decoded viewport images and two
unavailable Arial fallbacks. Brave and Firefox had two decoded viewport
images. Cross-browser visual parity remains unverified.

A separate live HTTP proxy diagnostic with six seconds of settlement
exited zero and reached a complete BBC document with 87 headlines and
121 images. Both large passes reported at least 1,000 hits each. This
checks path eligibility only.

| Round | Vox | Brave lower | Brave upper | Firefox lower | Firefox upper |
| --- | ---: | ---: | ---: | ---: | ---: |
| Pilot | 24826597491 | 14507758881 | 14513698016 | 46705594696 | 46806169517 |
| 1 | 24107255730 | 14064720447 | 14066363691 | 45277645663 | 45278535228 |
| 2 | 23122261956 | 14222368330 | 14225523981 | 46209726474 | 46210165105 |
| 3 | 23627876461 | 14153909361 | 14183646455 | 47684109425 | 47725203862 |
| 4 | 23315713502 | 14171887247 | 14183308859 | 48378392604 | 48378586702 |
| 5 | 23794942767 | 14091139232 | 14131826209 | 48184770774 | 48185492342 |
| 6 | 24131316027 | 14109888309 | 14129959377 | 45974499581 | 45985025005 |
| 7 | 24661429304 | 14119768039 | 14120383931 | 47078969477 | 47113301872 |

| Input | SHA-256 |
| --- | --- |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| brave pilot | 95b0bbbe9989b09459daee83baaf8abc52747322fce7be555743c5e610255f55 |
| firefox pilot | 9d02b42a6c0a1ed62e1e02b4a291b13dbc98b23750499495464c778f5bb22a73 |
