# Hacker News load times on 14 December 2026

Only the 1,390-row discussion reached the target of 15% less elapsed time.
It improved in all seven pairs. The smaller discussion improved by less, and
the homepage results changed direction between cohorts. This measurement
does not establish a general 15% gain or a live-network speedup.

## Retired CPU instructions

Seven fresh alternating pairs per page confirmed a reduction above 15% only
on the largest discussion. That page grew by two rows between the timing and
instruction runs. Both variants replayed the same new 1,392-row snapshot.
The homepage improved in four pairs and regressed in three.

| Page | Control median | Default median | Reduction | Pairs at or above 15% | Worst default vs best control |
| --- | ---: | ---: | ---: | ---: | ---: |
| Home | 1,620,164,444 | 1,612,945,524 | 0.45% | 0/7 | 1.15% more |
| Item 50231722, 130 rows | 4,580,697,790 | 4,323,353,095 | 5.62% | 0/7 | 5.17% fewer |
| Item 50812260, 1,392 rows | 52,259,706,363 | 43,167,079,589 | 17.40% | 7/7 | 16.92% fewer |

The last column compares the highest default count with the lowest control.
Only the large thread satisfies `100 × max(default) <= 85 × min(control)`.
Each count covers a fresh macOS resource coalition from creation through
`capture_document_encoded`, including startup, native setup, page loading,
capture audit, rendering and PNG encoding. File output, teardown, the
external replay server, GPU execution and services outside the coalition
are excluded. These counts measure CPU work and cannot predict elapsed time.

| Pair | Home control | Home default | 130 control | 130 default | 1,392 control | 1,392 default |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1640593887 | 1600257151 | 4580697790 | 4287902190 | 60076252723 | 43069359955 |
| 2 | 1604045917 | 1615766294 | 4585439280 | 4314061570 | 52140443627 | 43078194175 |
| 3 | 1617723092 | 1612324209 | 4570443847 | 4334346476 | 51989230304 | 43191279902 |
| 4 | 1605797076 | 1612945524 | 4574969245 | 4330530987 | 54375775683 | 43167079589 |
| 5 | 1622155167 | 1614988355 | 4585224398 | 4328981120 | 54248836092 | 43139372475 |
| 6 | 1624630764 | 1609227045 | 4576376877 | 4323353095 | 52188817810 | 43168883675 |
| 7 | 1620164444 | 1622444015 | 4595705034 | 4311454570 | 52259706363 | 43172378007 |

The counts include exited tasks whose individual identities cannot be
recovered. The first large-thread control also had an owned Metal compiler
service alive at the endpoint. It is retained in the table. A separate
Vox-process-only reading immediately after the coalition marker gave large
thread medians of 52,260,455,072 and 43,167,859,399, again 17.40% fewer.
The process checkpoints from `build_tree_total` to `formatting_contexts`,
summed across layout passes, fell from 31.16 to 22.35 billion at the median
on that page. The same interval on home fell from 110.48 to 107.41 million.

### Instruction run conditions

The production receipt `20261214-015827-d419dfb1` at `3b2c81f31` used the
same build input hash as the timing build, with 33 parallel C units and V
`-prod`. The executable SHA-256 was
`f8e9582758d926be8f76a6bc972acb82ef0dc3bc2dba083dc156205c4bf3f02c`.
Both variants used that executable with the four controls listed below
enabled only on the control side. Control ran first in odd rounds.
The driver used `tools/hacker_news_browser_instructions.py`'s `run_browser`
in launch scope with endpoint ownership checks and `tools/page_archive.py`'s
original-origin HTTPS replay. It kept the viewport, scale, JavaScriptCore,
readiness, settlement and cache settings below. The OS file and shader
caches were retained. One-minute load ranged from 107 to 154 on 18 CPUs.

The homepage and smaller thread retained their HTML hashes below. The new
large-thread HTML SHA-256 was
`5e3470279e3a9cabc1adc934100bc74e9023b918ee16f09622226cf36f744962`.
The driver checked 81 pinned inputs before and after each launch. All 42
captures matched the ordered row IDs and six archived requests. All had zero
pixel differences against the checked-in homepage reference or the separate
pre-cohort discussion control captures. Their PNG hashes were
`c5f031146c993ab9a75b6e23aed4d17373f1a0823906510975636785f8a7c085` and
`1fa57f3d53d8cd3128ef9bf8ee6015b5808a5d0c414867635902cc9e9421bb59`
for the small and large discussions respectively. The memory guard adopted
all 42 browser roots and recorded a 1,327,136,768-byte peak. Browser, driver
and guard exits were zero. V profiling and JavaScript sampling were disabled
in the counted runs. Separate JavaScriptCore sampling captures recorded
executing `hn.js` frames for both variants on all three pages.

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
