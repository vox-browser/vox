# Hacker News load times on 14 December 2026

Only the 1,390-row discussion reached the target of 15% less elapsed time.
It improved in all seven pairs. The smaller discussion improved by less, and
the homepage results changed direction between cohorts. This measurement
does not establish a general 15% gain or a live-network speedup.

## Production results

Each time is the median in milliseconds from a fresh process launch through
the first observed complete document PNG. Lower is better. Each pair used
the same executable, starting with the control and reversing order in each
successive pair.

| Page | Pairs | Control | Default | Elapsed change | Faster pairs | Main-thread CPU control → default |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Home, 30 stories | 7 | 299.279 | 326.347 | +9.04% | 2 | 201.405 → 204.513 |
| Item 50231722, 130 rows | 7 | 673.593 | 622.265 | −7.62% | 6 | 549.009 → 517.512 |
| Item 50812260, 1,390 rows | 7 | 6516.235 | 5525.466 | −15.20% | 7 | 6032.460 → 5132.987 |
| Home follow-up | 21 | 295.550 | 291.765 | −1.28% | 13 | 209.104 → 206.427 |
| Item 50231722 follow-up | 21 | 635.550 | 606.390 | −4.59% | 18 | 551.696 → 527.502 |

The 18-core host was heavily contended. One-minute load ranged from 137 to
169 in the first cohort and 120 to 137 in the follow-up. A separate 15-pair
homepage comparison toggling only early background discovery went from
297.960 to 300.483 ms, with seven wins. The first follow-up attempt stopped
after six measured launches when 1 ms polling missed the PNG before the
seventh browser exited. It exited 0 and wrote the expected image, but the
driver and guard returned 1. The table keeps the subsequent 0.5 ms polling
cohort separate. All completed cohorts had browser, driver and guard exits 0.

## What changed

Separate baseline `v -profile -profile-no-inline -profile-fns` diagnostics
covered document layout and script runtime initialization. The 130-row page
made 32,657 overflow split attempts, 309,238 text-spacing lookups and 3,621
measurement releases. The homepage ran 542 overflow checks but never split
a word. The instrumented discussion hit an 80 s timeout on the busy host and
completed with a 420 s limit. No profiled times enter the tables.

* `b4b7d73d2` measures independently breakable glyphs in disposable
  min-content probes and leaves the last glyph for ordinary line layout.
* `a4ba9dd3c` clears newly exposed directory slots in bulk and resets
  scratch-owned measurement storage once.
* `69e068cfd` avoids resolving font size for spacing already stored as a length.
* `9b9ff9a44` and `41b6b7117` start computed background requests during
  style calculation, following the quirks-mode body before the head. A
  production trace on the homepage and smaller discussion showed one request
  at element 39, one response before geometry and no duplicate request.

The control set `VOX_RETAIN_SCALAR_OVERFLOW_SPLITS`,
`VOX_RETAIN_SCALAR_MEASUREMENT_PAGES`, `VOX_RETAIN_EAGER_SPACING_BASIS` and
`VOX_RETAIN_POST_STYLE_BACKGROUND_PRELOAD` to `1`. A separate unprofiled
single-unit diagnostic build with Clang `-O0` showed elapsed changes of
+14.05% on home, −11.58% on 130 rows (five pairs each) and −24.06% on
1,390 rows (two pairs). Those results are excluded from production medians.

## Workload and checks

The managed build `20261214-014104-a00f4bd4` verified inputs at `41b6b7117`
in the shared checkout. V used `-prod -parallel-cc` with 33 C units.
Executable SHA-256 was `bf80a3e8077b6ac6cbe9aee9fef574b80571bd81dba957f9f170275e1d6e8448`.
The prior build timed out after 45 minutes and supplied no candidate timings.

The guarded driver used `tools/measure_load_parallelism.py`'s `run_trial`
with original-origin HTTPS replay, author scripts enabled, an offscreen
1024 × 768 document at 2× scale, zero added settle time, and readiness on
`tr.athing` or `tr.comtr`. Each launch used an empty profile and HTTP cache
with OS caches retained. The endpoint includes startup, native setup and PNG
encoding. Teardown and external content checks follow it. Executable, native
libraries, driver and input hashes were checked throughout. Each completed
trial replayed six requests without misses, initialized JavaScriptCore and
reported no JavaScript diagnostics or native errors.

The homepage used `Tests/Browser/Brave/hn-home-instructions`. The two
discussion snapshots were captured locally with `tools/page_archive.py`.

| Page | HTML SHA-256 |
| --- | --- |
| Home | `d5e63157ceadf74ed71d03dcce668588521fb18cf7479acf27c6c74344b2fc53` |
| 50231722 | `fd1ae1609020064c5bc255db158ecd45565bdf166a8e935d77a91f1502bc1f6f` |
| 50812260 | `6d0cd574f77971f9357e91dd0bdf2f4cc318e9d795d0e0c9e11aa44a4e2c9611` |

All audited story and comment row IDs matched the frozen HTML in order.
Viewport PNG hashes matched the pre-change captures. The archived homepage
had zero differing pixels against the checked-in reference. Separate live
launches loaded 30 stories and 130 and 1,390 comment rows without errors.
The pixel comparisons cover only the visible viewport.
