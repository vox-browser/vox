# Hacker News load times on 14 December 2026

Only the 1,390-row discussion reached the target of 15% less elapsed time.
It improved in all seven pairs. The smaller discussion improved by less, and
the homepage results changed direction between cohorts. This measurement
does not establish a general 15% gain or a live-network speedup.

## Later 1,392-row comparison

[Progressive discussion layout](HACKER_NEWS_PROGRESSIVE_LAYOUT.md) brought
the median launch through first viewport PNG to **8.57 billion** instructions
against **12.44 billion** for Brave on a new frozen capture of item 50812260.
Vox finishes offscreen layout after the first paint. The earlier full-layout
measurements below remain separate.

## Vox optimization follow-up

The three Vox columns use one production executable. **Control** disables
the earlier optimizations and the new one.
**Previous** restores just the per-glyph lookup. **Current** uses the
defaults. The percentage compares current with control. Brave and Firefox
come from the separate three-browser series below with identical page bytes.
The intervals bracket PNG delivery. All values are median retired instructions.

| Page | Vox control | Vox previous | Vox current | Total reduction | Brave | Firefox |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Homepage | 1,613,401,251 | 1,606,717,194 | 1,604,155,553 | 0.57% | 7,691,012,919–7,696,494,273 | 30,729,824,618–30,741,059,130 |
| 50231722 (130 rows) | 4,625,973,481 | 4,365,283,483 | 4,339,164,538 | 6.20% | 7,924,545,690–7,933,638,121 | 31,026,251,852–31,041,314,027 |
| 50812260 (1,392 rows) | 54,127,476,901 | 43,797,471,841 | 43,358,702,093 | 19.90% | 12,515,956,919–12,535,581,686 | 39,171,944,926–39,184,763,775 |

| Page | New change alone | Fewer than previous | ≥15% below control | Highest current / lowest control |
| --- | ---: | ---: | ---: | ---: |
| Homepage | -0.16% | 3/7 | 0/7 | 1.001389 |
| 50231722 (130 rows) | -0.60% | 6/7 | 0/7 | 1.012862 |
| 50812260 (1,392 rows) | -1.00% | 7/7 | 7/7 | 0.805431 |

Only the large discussion cleared 15% when comparing the highest current
count with the lowest control. The new optimization saved 438,769,748
instructions there at the median. The smaller thread regressed in round
three. All results, including that run and two high controls, are retained.
The median process cost of formatting contexts fell from 1,521,944,746
to 1,496,550,938 on the small thread and from 22,738,219,379 to
22,284,191,791 on the large thread with the new change alone.

Both current discussion medians were about 0.9% **higher** than the
earlier executable in the three-browser comparison. The 19.90% reduction is relative
to the current executable with all optimizations in this series disabled.

### Batched glyph checks

Commit `005354ca2` checks the font, spacing and shaping cache once per
eligible text run when calculating the minimum width of text that may break
anywhere. Every glyph still needs independent boundaries and an exact
advance. Unsafe splits fall back to the regular line builder.

An isolated layout probe used V 0.5.3 `4b29c60` with `-profile`,
`-profile-no-inline` and `-profile-fns` covering
`layout__LineBuilder__measure_independent_overflow_prefix`. It laid out
the frozen HTML with the CSS inlined, Chromium font policies and a 2×
coordinate scale, without scripts or network. Cached width lookups within
that function fell from 21,342 to 4,468 on the smaller discussion and
372,072 to 76,117 on the larger one. Spacing lookups fell from 42,684 to
8,936 and 744,144 to 152,234. The homepage never entered this path.
Its small difference cannot be attributed to this change.

### Matched Vox trials

Seven rounds per page ran control, previous and current, reversing order
on even rounds. All used the same checks and fresh HTTPS launch scope as
the next section. Previous set `VOX_RETAIN_PER_GLYPH_BREAK_LOOKUPS=1`.
Control also set the four switches in [What changed](#what-changed).
The managed build `20261214-093041-be219a53` at `005354ca2` used V
`-prod -parallel-cc` with 33 C units. Executable SHA-256 was
`ac2f0559fe6642069ba71a898f6d2380a03dc1489b11909c3f269666fdad886a`.
The SHA-256 of the sorted app file hash list was
`1d6a92c039e10ca40f8599c566da0eb8d037496d270c084b24881938ce6bd4e5`.
The production compiler and source inputs changed between browser series.
Use only the same-binary trials to isolate the new code.

All 63 launches passed the content and pixel checks. The memory guard
adopted all 63 roots, recorded a 1,310,818,304-byte peak and exited zero.
All driver and browser exits were zero. One-minute load on the 18-CPU
host ranged from 9.94 to 14.78.

| Page | Round | Vox control | Vox previous | Vox current |
| --- | ---: | ---: | ---: | ---: |
| Homepage | 1 | 1611056655 | 1605347999 | 1604155553 |
| Homepage | 2 | 1616281140 | 1595184281 | 1600906892 |
| Homepage | 3 | 1614175359 | 1596479257 | 1600689659 |
| Homepage | 4 | 1613401251 | 1608881302 | 1595127877 |
| Homepage | 5 | 1610996258 | 1606999787 | 1613233343 |
| Homepage | 6 | 1611763369 | 1606717194 | 1612656145 |
| Homepage | 7 | 1620801864 | 1610300346 | 1608926594 |
| 50231722 | 1 | 4978566785 | 4365283483 | 4361332373 |
| 50231722 | 2 | 4621768931 | 4372180724 | 4346273153 |
| 50231722 | 3 | 4619996693 | 4360103052 | 4674601121 |
| 50231722 | 4 | 4625973481 | 4367588651 | 4338516030 |
| 50231722 | 5 | 4987096968 | 4357945794 | 4339164538 |
| 50231722 | 6 | 4615241212 | 4366945263 | 4332874805 |
| 50231722 | 7 | 4630795642 | 4359737238 | 4330225286 |
| 50812260 | 1 | 54175461882 | 43914277284 | 43471186889 |
| 50812260 | 2 | 54217887241 | 43894430284 | 43538466992 |
| 50812260 | 3 | 54116713914 | 43781301654 | 43327442443 |
| 50812260 | 4 | 54058628128 | 43797471841 | 43383626745 |
| 50812260 | 5 | 54129428628 | 43790375858 | 43337942044 |
| 50812260 | 6 | 54127476901 | 43873810190 | 43358702093 |
| 50812260 | 7 | 54056102558 | 43787956274 | 43325483231 |

### Regression checks

The managed production smoke test passed. V `4b29c60` ran the following
tests with `-memory-limit 10G -enable-globals`. All exited zero.

* `platform/safe_break_width_cache_test.v` with default GC and a separate
  `-gc none` profile
* `layout/intrinsic_width_only_test.v` with `-gc none`
* `layout/chromium_safe_line_end_test.v` with default GC

Direct profiling of the intrinsic test failed to resolve embedded assets.
The separate layout probe imported `v.embed_file` explicitly. Adding the
temporary probe during an earlier queued build changed its input inventory.
The worker rejected that build, then built the requested commit with the
probe present as an unlinked tool. It was removed after publication.

The 137 focused Python benchmark tests passed. The broader suite first
failed one test because it looked for the pixel comparator under
`Build/pixel-equality`. With a temporary link to the same verified
`Build/pixel-tools/pixel_diff`, all 323 passed. No references changed.

## Three-browser comparison

Each cell gives the median number of retired CPU instructions from a fresh
launch through PNG capture. Intervals bracket delivery of the encoded PNG.
These seven rounds per page used the original production executable from
[the first paired results](#retired-cpu-instructions), before the glyph lookup change.

| Page | Vox | Brave | Firefox |
| --- | ---: | ---: | ---: |
| Homepage | 1,610,561,571 | 7,691,012,919–7,696,494,273 | 30,729,824,618–30,741,059,130 |
| 50231722 (130 rows) | 4,301,963,350 | 7,924,545,690–7,933,638,121 | 31,026,251,852–31,041,314,027 |
| 50812260 (1,392 rows) | 42,960,799,816 | 12,515,956,919–12,535,581,686 | 39,171,944,926–39,184,763,775 |

Vox used the fewest instructions on the homepage and the smaller discussion.
On the large discussion, Vox used about 3.43 times Brave’s instructions
and 1.10 times Firefox’s. The highest Vox count divided by the lowest
competitor lower bound was 0.218595, 0.548475 and 3.498013 against Brave,
and 0.054997, 0.143017 and 1.169929 against Firefox, in table order.
Only the first two pages meet the conservative 15% CPU reduction test
against either browser. These comparisons include browser startup and
automation overhead. They cannot establish isolated rendering speed.

### Capture checks

All 63 launches passed ordered ID, URL, viewport, readiness, coalition,
exit and per-browser pixel checks. All used the six archived resources.
Vox and Brave matched the unchanged homepage reference. Discussion images
were compared to separate pre-cohort captures for each browser. Firefox
also had a separate homepage reference. Across 3,145,728 viewport pixels,
Vox differed from Brave by 0, 0 and 3 pixels and from Firefox by 122,875,
462,811 and 436,456 pixels. Comparisons with different rendering are
diagnostic. Offscreen rows were checked by ID only.

The homepage and small discussion used the HTML hashes in the workload
table below. The large thread still had 1,392 rows but its HTML changed to
`2ce4d14d7403dca7a076e23f98518528a5455ba9a0020fc45163239fb866e18e`.
All three browsers used that same snapshot. One pilot stopped before
launch because of ambient proxy variables. Another reached the large page
but exceeded the 1,000-element selector limit. The final audit checked the
first 1,000 IDs and the remaining 392 with a second selector, retaining
the full count and order. Neither pilot contributed counts.

| Page | Round | Vox | Brave | Firefox |
| --- | ---: | ---: | ---: | ---: |
| Homepage | 1 | 1617928336 | 7699041318–7712064152 | 31495990815–31521600894 |
| Homepage | 2 | 1601045255 | 7760915690 | 30776703477–30806284191 |
| Homepage | 3 | 1609423846 | 7672112958–7678245180 | 30496300185–30508586325 |
| Homepage | 4 | 1610075569 | 7654579610–7654859674 | 30729824618–30741059130 |
| Homepage | 5 | 1666994482 | 7693144762–7706228702 | 30553230380–30607664546 |
| Homepage | 6 | 1610561571 | 7625937586–7642501668 | 30310792953–30324045739 |
| Homepage | 7 | 1617113332 | 7691012919–7696494273 | 32461788035–32490090102 |
| 50231722 | 1 | 4326454166 | 8017008879–8038899787 | 30950998976–30971320161 |
| 50231722 | 2 | 4296356880 | 7892951980–7896362763 | 31701676009–31712109525 |
| 50231722 | 3 | 4301963350 | 7925075959–7931032783 | 31061757545–31087907726 |
| 50231722 | 4 | 4284077970 | 7916801814–7936795992 | 30903473924–30918756946 |
| 50231722 | 5 | 4278032170 | 7924545690–7933638121 | 31026251852–31041314027 |
| 50231722 | 6 | 4329090488 | 7909874065–7913145728 | 31028966895–31051824393 |
| 50231722 | 7 | 4328550068 | 7978998625–7998796025 | 30269737202–30279448424 |
| 50812260 | 1 | 43084645806 | 12644319573–12660650907 | 39717738221–39750878146 |
| 50812260 | 2 | 42912579165 | 12643936054–12661133305 | 39572198115–39598981182 |
| 50812260 | 3 | 43007816840 | 12316890207–12336166199 | 39171944926–39184763775 |
| 50812260 | 4 | 42960799816 | 12515956919 | 38382193281–38394249450 |
| 50812260 | 5 | 42971081759 | 12572360760–12576470730 | 36826725529–36828002118 |
| 50812260 | 6 | 42929444606 | 12502511779–12520593521 | 37755601621–37786744635 |
| 50812260 | 7 | 42943905185 | 12507676064–12535581686 | 41195172485–41206570909 |

### Reproduction and identity

The guarded driver called `tools/hacker_news_browser_instructions.py`’s
`run_browser` with launch scope and Vox endpoint ownership checks, and
`tools/hacker_news_firefox_instructions.py`’s `capture` over Marionette.
Each round ran Vox, Brave and Firefox, reversing order on even rounds.
Original-origin HTTPS replay used `tools/page_archive.py` with the
repository homepage and re-captured discussion URLs. Each fresh process
had an empty profile and cache, scripts enabled, 1024 × 768 CSS pixels
at 2× scale, zero added settling time and retained OS caches.

Vox used its offscreen document host and sampled immediately after native
PNG encoding, including the capture audit. Brave and Firefox opened windows
on the test display. Their intervals include blank target creation, resizing,
readiness polling, PNG encoding and base64 delivery through CDP or
Marionette. Their ID audits followed delivery. All three used exclusive
macOS resource coalitions including exited tasks and owned system helpers.
Exited tasks cannot be individually identified after exit. Replay server,
GPU execution, other coalitions, file output and teardown are excluded.

The host had 18 CPUs and one-minute load between 20.49 and 155.92.
The memory guard and driver shared one private PID registry. The guard
adopted all 63 browser roots, recorded a 2,373,828,608-byte peak and exited
zero, as did all browsers and the driver. App files, dependencies, fixtures,
references and tools were pinned and rechecked throughout.
Separate JavaScriptCore samples captured executing `hn.js` frames on all
three pages for this build and both glyph lookup modes on the next build.
All counted runs excluded V profiling and JavaScript sampling. The SHA-256
of the sorted JSON list of absolute app paths and file SHA-256 pairs was
`a50b7c74c673bdeb1170ae7b15d2e4408ac29095da40b56657ab675e21bbfd26`.

| Browser | Executable SHA-256 |
| --- | --- |
| Vox 0.1.8 | `f8e9582758d926be8f76a6bc972acb82ef0dc3bc2dba083dc156205c4bf3f02c` |
| Brave 158.1.100.62 | `a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3` |
| Firefox 162.0 | `6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c` |

## Retired CPU instructions

These are the original four-switch measurements before the follow-up.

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
