# Hacker News long-thread memory

Report: scrolling `https://news.ycombinator.com/item?id=50812260` (998
comments, 1.65 MB HTML) used about 2 GB.

## Measurement

Live page, fresh private profile per run, `VOX_TEST_WINDOW=1`, 1024×876
document viewport at backing scale 2, automatic script policy (JavaScriptCore).
`tools/measure_precise_scroll.py` waits for the title, settles 5 s, then sends
3,600 precise wheel inputs at 120 Hz with `--delta 20 --reverse-every 100000`
(top to bottom, ~136,000 px). An external sampler read the browser process's
physical footprint (`proc_pid_rusage`) every 250 ms. All runs used the
12 GiB/6 GiB memory guard, and every browser and guard exited 0. The host was
shared with other sessions (load 10–12), so scroll FPS (104–114) is reported
only as a check that nothing regressed.

| Build | At scroll start | Peak after full scroll |
| --- | ---: | ---: |
| Before (`0d924ed69` tree) | 1,423 / 1,445 MiB | 1,684 / 1,683 MiB |
| Hit-test memo + shaping cache | 1,251 / 1,263 MiB | 1,382 / 1,402 MiB |
| All three fixes below | 1,265 / 1,242 MiB | 1,411 / 1,414 MiB |

A 60-second down-and-up scroll (7,200 inputs, reversing every 3,400) on the
final build peaks at 1,424 MiB, the same as one 30-second pass. Before the
fixes, base-arena growth alone was ~4 MiB/s for as long as scrolling lasted.

A 1024×6000 capture of the pinned page (`<base href>` added) is
pixel-identical before and after (0 of 6,144,000 pixels differ). Repeated
captures are also identical.

## Causes and fixes

Attribution used `VOX_ARENA_BLOCKS_AT` dumps (resident bytes per arena label
plus the collected-heap census) and a `VOX_PREALLOC_SAMPLER=1` private bundle
with `VOX_PREALLOC_SAMPLE_TRIGGER` armed at `SCROLL_START`.

- **Hit-test point memo** (`5c35187a8`). Every wheel event's hit test
  allocated two vectors sized to the visual-context tree (~33 KB on this page).
  They were never reclaimed: 120 MB of the 132 MB of base-arena growth sampled
  during scrolling. Main-thread memos now share one buffer whose entries are
  stamped with each query's generation.
- **Text shaping cache** (`c8c580d12`). The cache stored 228 MiB. About 205 MB
  of it came from line-end width probes (`chromium_line_end_width`), each of
  which kept a line substring's full glyph vector and an 8-byte-per-code-unit
  break index. Those probes now cache only width, length and face. The
  cache's bump arena also never reclaimed evicted entries. A store beyond
  64 MiB now restarts the cache and bumps the safe-break generation. After
  load the cache holds 53.5 MiB.
- **Wheel target walk** (`aecd9a348`). Each ancestor's `paintables()` was
  cloned per wheel event. Base-arena growth during the scroll is now
  12.8 MB per 31 s, down from 132.5 MB.

## What remains

Arena dump of the final build after load:

| Owner | Resident |
| --- | ---: |
| Collected document heap (DOM, style, layout) | 620 MiB heap, ~430 MiB live after collection |
| Base arena | ~105 MiB |
| Paint tree projections | 87 MiB |
| Text shaping cache | 54 MiB |
| Native layout pass | 28 MiB |

The rest of the footprint (~350 MiB) is native: JavaScriptCore malloc, Metal
and IOSurfaces, the scroll raster ring, and system libraries.

- The document heap's live data is spread across DOM nodes, computed-property
  pages, inline line copies and glyph runs; no single site dominates. That is
  about 10 KB per node for ~45,000 nodes. Reducing it is structural work.
- While scrolling continues, the document heap also gains about 1.7 MB/s of
  garbage. Each scrolled frame allocates a new scroll-state snapshot of 16
  bytes per scroll frame, and this page has ~900 scroll containers because
  HN's CSS gives comments `overflow: hidden`. Garbage is collected after
  JavaScript tasks and at idle cleanup (32 MiB growth threshold), so it does
  not accumulate across separate scroll gestures.
- Paint-phase command caches fill as boxes first scroll into view (~75 MB
  sampled on one full pass). They are bounded by the page, not by scroll
  time.
- Remaining per-frame base-arena leaks, about 0.4 MB/s while scrolling:
  DOM `WheelEvent` objects, browser chrome state strings (`URL.serialize`,
  tab titles) and `prepare_frame_page_input` inlined callees.
