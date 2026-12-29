# Ladybird continuation through December 29, 2026

The five weekly inventories cover **10,710 commits**. The behavioral review and
translation are partial. Keep the prior forward-sync cursor until the remaining
changes have individual dispositions.

[PR #73](https://github.com/vox-browser/vox/pull/73) recorded the last
[screened interval](2026-11-26.md), ending November 26 at 19:25:29 UTC.
[PR #91](https://github.com/vox-browser/vox/pull/91) continued through December 6.
Its [December 10 report](2026-11-27_12-06.md) explicitly leaves part of those
2,463 commits open. The later April ports cover earlier upstream changes.

## Reproducible inventory

The range starts after `26bd20b057427042dc356ab97ae7afc38d3df887` and ends at
`496e12f05854d271c5a3db63e94a92cb3e53fb2c` (December 29, 00:26:11 UTC).
Each row begins after the preceding endpoint. All five sets of IDs matched
`git rev-list START..END` exactly. Dates use UTC committer timestamps.

| Interval | Inclusive end | Total | LibWeb | LibJS | Other libraries | Tests only | Other |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Nov 26 tail–Dec 2 | `680743f140e8` | 1,079 | 611 | 49 | 266 | 44 | 109 |
| Dec 3–9 | `e62b694f12b0` | 2,191 | 1,336 | 201 | 309 | 152 | 193 |
| Dec 10–16 | `93da1d281c7a` | 2,708 | 1,336 | 464 | 496 | 122 | 290 |
| Dec 17–23 | `249b28c4b031` | 2,483 | 1,204 | 387 | 528 | 77 | 287 |
| Dec 24–29 | `496e12f05854` | 2,249 | 1,250 | 356 | 420 | 58 | 165 |

Using `git log --no-renames --format=%x00%H --name-only START..END`, assign
each commit to the first matching directory in the table under `Libraries/`,
then to Tests only if every path starts with `Tests/`, then to Other. These
counts describe paths. They do not measure applicability or completed ports.

## Selected unresolved changes

- Nov 26–Dec 2 includes meter and progress updates (`3b8457521012`), slider drag
  capture and release (`33231606db1f`, `f62b907b2164`), drag images
  (`64576c837e3b`) and hard-wrapped textarea submission (`690336455f47`).
- Dec 3–9 includes changes to preload media matching (`ea5c7dbfcb57`) and
  stylesheet removal when the link URL becomes invalid (`5379ee7d19d0`).
- Dec 10–16 includes ruby alignment and position (`8a966c739df3`), font palette
  rules (`06be18ea9ef5`) and SVG markers (`276f04d3bd1c`, `f1f088ba1c10`).
- Dec 17–23 includes comment filtering (`a8959860a4b5`) and whitespace checks
  for binary plus and minus in CSS calculations (`8de1845b19a5`).
- Dec 24–29 includes zoom for natural object sizes (`085ffe3b02b8`),
  `:host-context()` (`5d0766944cc6`) and additional OffscreenCanvas contexts
  (`41f61a27f907`).

This list is illustrative. Unreviewed commits remain unclassified, including
engine changes under Rust paths. Concurrent work on the same master checkout may
resolve additional items independently.

## Implemented and tested in this continuation

| Ladybird | Vox behavior | Focused test files (suffix `_test.v`) |
| --- | --- | --- |
| `90d48832900c` | Commit each value-changing range key step once | `html/html_input_element` |
| `a3d60471467a` | Decode SVG image bytes before XML parsing | `html/svg_decoded_image_encoding` |
| `535b0a12bb54` | Clamp auto-height column wrapping to the min/max content box and size to the largest line | `layout/column_wrap_auto_height` |
| `2198f9867d4f` | Compare unitless zero with lengths and numbers and retain attribute taint on registered values | `css/style_query` |
| `7268a152d4a6` | Reject partial text boundaries before descending into children | `editing/node_identity` |
| `a974eeed0525` | Handle special CSS log arguments before dividing logarithms | `css/calc_log`, `css/calc_resolve` |
| `de657cd2d846` | Include rendered frames in focusable areas | `css/focusable_area` |
| `b838742fe5ce` | Distinguish invalid and omitted attr types | `css/arbitrary_substitution_syntax` |
| `1438dc0503de` | Cycle implicit sizes backwards before explicit grid tracks | `layout/grid_track_resolution_cache` |
| `33742fc79939` | Preserve File timestamps, sampling native defaults once per insertion | `html/data_transfer_fileapi`, `browserjs/data_transfer_{fileapi,items_add,items_binding,files_binding}` |
| `c41d0530acde` | Exclude replaced boxes from scroll containers while preserving computed overflow for sizing | `layout/box_classification_allocation` |
| `ead5c0f2ba06` | Send navigation fetch metadata for hyperlink downloads | `fetch/runtime` |
| `9aa02f18fd59` | Reflect invalid script URLs verbatim | `html/resource_elements` |
| `fe3a68f224b6` | Consume unterminated comments through EOF | `css/tokenizer_comment_entry` |
| `ea58ced171ff` | Serialize HTML fragments iteratively, included in concurrent caret commit `d9877738d` | `dom/foreign_fragment_serialization` with both buffer modes |
| `7c00a8df410c` | Collect rendered text iteratively and coalesce line breaks in one pass | `html/html_element_algorithms` |
| `61b95e466335` | Require two linear easing arguments before expanding positions | `css/linear_easing_arguments` |
| `474ae52be6d4`, `853b12d0cd89` | Grow an aspect-ratio grid to its content minimum, size absolute children to the final height, and check existing flexed row sizing | `layout/grid_final_size` |

The rendered text change covers the existing collector. It leaves the separate
upstream select collector open. The wrapping regression covers a border-box
column with competing length limits. Orthogonal and percentage sizing still
need dedicated coverage.

### Focused checks

V 0.5.3 `b8ab354` on arm64 macOS ran all 23 files above successfully with
`v -memory-limit 10G -enable-globals FILE`, selecting `-cc clang` explicitly for
later jobs. The DOM serialization test also passed with
`VOX_SEPARATE_HTML_BUFFERS=1`. Each run used `run_memory_bounded`. The initial
combined compiler/test jobs for three grid or flex cases, box classification,
and the browser File API reached the 3 GiB cap (exit 137). The layout and
browser binding reruns used `-skip-running -o BINARY` under the default 12 GiB
build budget and ran each binary separately under 3 GiB. Both stages exited 0.

Initial failures exposed lost attribute taint after registered value conversion,
a 200 px grid and then a 200 px absolute child where 300 px was required.
The final regressions pass after the fixes. Tests also caught old assumptions
about filter clamping, clearing drag items and cross-realm Blob lookup. The
updated assertions check computed clamping from PR #89, removal of files as
well as strings from PR #73, and the shared context-group receiver lookup
from `86ea41fa0`. No screenshot reference or tolerance changed.

### Browser checks

The shared pre-sync baseline was the parallel production executable
`b6dc1e612b8ac841e1f4ac7249cf73f7d713e7d01d1a0bb9916e67165c94ad22`.
The first comparison used
`6369049199bc997c1126dce6a88dbf541175ccfb84c9316ebdd44e6436c03e6d`,
with the earlier grid code. It includes concurrent changes from other sessions.

The guarded `SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh` launches
produced 11 identical document PNG hashes between these builds. Both commands
exited 1. Against the checkout at Ladybird `963d46a829f3`, seven cases match
exactly and canvas-text passes its existing sparse allowance (2,033 different
pixels). Inline-node (6,106), ordered-list (2,345) and text-decorations (9,976)
fail on both.

The guarded `python3 tools/measure_browser_instructions.py --engine vox --url
Tests/Browser/scroll-raster-content-damage.html --width 800 --height 600
--settle-seconds 1 --repeat 7` runs pinned the native libraries and used fresh
processes. Counts cover launch through capture and teardown. These are observed
process-tree lower bounds. All root final samples were available. The static
fixture SHA-256 was `0a72ce70f01235c7dd0b7c47123550c6eee49e9e2b5fad5f1dec8bfd18e38663`.
All document PNGs had SHA-256 `654184406cd34d5e39dcfc1df6be2b5e16083d5b6d9bbafff6b6f8310152c8f1`.
No scrolling or live navigation was measured.

| Build | Instructions by launch | Median |
| --- | --- | ---: |
| Baseline | 1889978089, 1854580362, 1860155858, 1853522408, 1876146626, 1882853993, 1854872947 | 1,860,155,858 |
| First comparison | 1932699981, 1902213111, 1918389266, 1940849204, 1895573833, 1923924803, 1937515994 | 1,923,924,803 |
| Final comparison | 1906341883, 1872445297, 1883750736, 1868552746, 1882743691, 1811783057, 1886317267 | 1,882,743,691 |

The final parallel production executable was
`0b71dfa99acf1c6fc6eb789f217f74b98625ab82f6db3242588569df106f91f6`.
Its build input digest was
`18db0bae19c3501ce910f3e8282976057d1e29356a1f81a369c6705001984788`.
The input inventory includes the final grid files from `f57fd0bc8`.
It also includes concurrent work, including a later version of `libjs/expressions.v`.
The native library hashes were unchanged. The three instruction guards exited
0. Medians increased 3.43% and 1.21% respectively over baseline. The cohorts
ran sequentially under changing load on an 18-core host. The final range
overlaps baseline. These observations cannot isolate the cost of any one
translation or establish regression-free performance.

The final screenshot guard exited 1 with the same three failures. All 11
document PNGs matched the baseline byte for byte. The final seven fixture
captures also matched baseline. The executable and native library digests
were checked again after each comparison. The 1, 5 and 15 minute load
averages at the final run's start were 42.39, 69.65 and 109.56.
