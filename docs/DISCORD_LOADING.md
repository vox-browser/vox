# Discord homepage over SOCKS5

On 2026-12-14 the public [Discord homepage](https://discord.com/) rendered
in Vox on macOS through the configured SOCKS5 proxy. The headline, artwork,
login link and both main buttons were visible. The status bar reported an
unhandled promise rejection ("Request has been terminated"). No account was
used. Login, chat, calls and signed-in advertising remain untested.

A sample showed JavaScriptCore assigning a media source and waiting for a
proxied download on the main thread. Vox now stages up to four progressive
downloads per document on workers. It still downloads whole files before
opening them locally.

The original log allowed Discord's `/api/v9/track/ott`. A separate updated
run blocked it and Google Tag Manager. Chrome also requested
`/api/v9/science`. Focused tests cover Science, tracking and Quest routes,
the disabled setting and unrelated URLs. Blocking Quest requests can make
Quests unavailable. This does not establish universal ad or tracker coverage.

## Live timing diagnostics

Each trial used a fresh process, private profile and empty browser cache,
the same SOCKS5 endpoint, default scripting, a 1280 × 800 document target
and a two-second settle setting. OS caches were retained. Vox used default
filters and a window PNG including chrome. Its time includes process exit.
Chrome for Testing 159.0.8154.6 used Playwright from launch through the
viewport PNG after the load event, excluding shutdown.

| Trial order | Vox seconds | Chrome seconds |
| --- | ---: | ---: |
| Chrome then Vox | 14.88 | 14.114 |
| Vox then Chrome | 14.91 | 64.895 |
| Chrome then Vox | 16.73 | 12.132 |
| Median | 14.91 | 14.114 |

All six guarded commands exited zero. The second Chrome capture lacked
navigation items. Network responses were live, other compiles were active
and the endpoints differ. **No speed win is established.** A separate Vox
trace showed background images pending until about 8.5 seconds, interactive
readiness at 11.2 seconds and capture readiness at 14 seconds.

Earlier exploratory runs used different settings. Vox with request logging,
the shared disk cache and a taller window took 109.55 seconds. Chrome's
first connection closed (exit 1), then a logged run took 19.644 seconds.
These are unsuitable for calculating an improvement percentage.

The measured parallel production build included the media change before
its commit. Executable SHA-256 values were
`fd88e0017c5aac5023388c372a8adc29ae19af65da9ee0c215dff10d87da5996` for Vox
and `cc8feb37062c287a2670c2dcb5d4de081a5fbeeb4a1a152e0ad2399b5bc6416f` for Chrome.
The Vox executable and Build/v dylib hashes stayed unchanged across the trials.

## Saved chat benchmark, 2026-12-14

This separate offline test uses the local HTML export in `cached/`. The
export contains 20 message bodies, 722 linked stylesheets and 381 saved
JavaScript files. It measures startup and static rendering. It does not
exercise Discord's live application, authentication, filtering of live
traffic or scroll performance.

For both engines, serve the saved resources from an adjacent `assets`
symlink to the original folder and replace that folder name followed by
a slash with `assets/` in the temporary HTML. Otherwise the literal
`#` starts a fragment. Add `display:none` to the 1,729 px loading
placeholder before the messages because the export lost its scroll offset.
Leave all message nodes untouched. The resulting HTML SHA-256 was
`e29742cc5ac0dbd1d24d4664ee5827a29c27506bbdc2e0f9ed8eaa870ab32a0d`.
The original files, temporary HTML, executables and Vox libraries were
hashed before and after trials. Browser identities match the live section.

Launch a fresh process with an empty profile and cache, retain OS caches,
disable page JavaScript, and direct network requests to an unavailable
loopback SOCKS5 endpoint. Use the local file URL in Chrome via Playwright
and local path in Vox. Measure wall time from the browser launch call to
PNG modification time, excluding shutdown. Use no added settle time.
Vox uses `--disable-javascript --headless=screenshot --window-width 1280
--window-height 884` with `LADYBIRD_SCREENSHOT_DELAY_SECONDS=0` and
includes 84 px of chrome. Chrome waits for load and captures the 1280 × 800
document. Both use 1× output. Readiness and encoding costs differ.

| Launch order | Vox ms | Chrome ms |
| --- | ---: | ---: |
| Vox then Chrome | 9451 | 2385 |
| Chrome then Vox | 8315 | 1521 |
| Vox then Chrome | 10918 | 1916 |
| Median | 9451 | 1916 |

All six commands and the memory guard exited zero. Chrome took another
30 seconds or so to close after writing each PNG. Both browsers showed
messages, but Vox omitted server icons and had different message spacing.
The 18-logical-CPU host had one-minute load averages above 100 during
the batch. Treat the 4.93× median time ratio as diagnostic only.

A separate 7-second Vox sample at 5 ms intervals found 268 of 1118 main
thread samples in initial viewport layout and 119 in style updates below
`FontFaceSet.switch_to_loaded`. The sample covers only part of startup.
Investigate font-triggered style recalculation and layout before attributing
the gap to a particular subsystem.

Earlier runs used 2× Chrome PNGs and 1× Vox PNGs. With placeholders visible
the times were 7725 ms for Vox and 5398 ms for Chrome. After hiding the
placeholder, the visual check took 7385 and 2545 ms respectively. Subsequent
Vox times were 9652, 14246 and 12738 ms and Chrome times were 1414, 2445
and 1906 ms. These runs are excluded from the 1× comparison.

### Font fallback profile, 2026-12-14

A separate diagnostic used the same saved HTML, 1× settings and published
binaries above. With `VOX_PROFILE_INSTRUCTIONS=1` and
`VOX_DIAGNOSTIC_LOAD_STAGES=1`, Vox reported 45,141,681,470 cumulative
process instructions through PNG encoding. Ten font-loading tasks each
exceeded 10 million instructions. Together the font-loading stages covered
20,166,848,345 instructions (44.7%). The intervals include concurrent work
and nested style and layout stages. They cannot be added to those stages
or treated as achievable savings.

The export references 48 swap faces but contains no WOFF2 files. The
profile showed repeated style and layout cycles as fonts failed. Code
inspection found that even when an exact weight was declared, failure
could select unrelated weights and trigger more downloads. Commit
`5465130f6` restricts those retries to ranges covering the requested weight
before moving to the next family. The existing nearest-weight search
still applies when no declared range covers the weight.

The focused test in `css/font_author_family_candidates_test.v` passed with
V 0.5.3 4f0af06, globals enabled and Clang. A single uninstrumented
**pre-change** pair took 28,295 ms for Vox and 10,646 ms for Chrome.
Both exited zero. The host was heavily contended, with one-minute load
averages above 250 on 18 logical CPUs. No post-change result is established
by these measurements.

### Failed font downloads and fallback geometry

A second profile of the same saved chat and published Vox binary added
`VOX_FONT_DISPLAY_INVALIDATION_DIAGNOSTICS=1`. The trace recorded 25
font display invalidations, including weights 400, 500, 600, 700 and 800
for both gg sans and Noto Sans. Font-loading tasks spanned 20,057,978,596
of 41,885,605,966 cumulative process instructions through PNG encoding
(47.9%). This was another pre-change diagnostic. The count includes
concurrent work and does not predict the savings.

Two follow-up changes address the repeated work.

- `e203c2cb9` chooses the CSS weight using the endpoints of the declared
  ranges even when the requested value is absent. A failed download can
  still use an overlapping face covering the selected weight.
- `3c798ca39` lets style refresh retain existing text geometry after
  failed swap downloads when the resolved fallback fonts stay identical.
  A pending replacement, previously hidden fallback or successful font
  load still requires the normal invalidation checks.

The guarded `css/font_author_family_candidates_test.v` and
`css/font_recompute_snapshot_test.v` runs exited zero with
`v -memory-limit 10G -enable-globals -cc clang -w -path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`.
The production worker had not published these changes when the checks
finished. A fresh matched browser comparison is still required.

### Saved chat after font changes, 2026-12-14

The follow-up build includes the weight and geometry changes above and
`59cbc5ac8`, which skips the document style walk when a visible swap
fallback stays unchanged after the last eligible font fails. The guarded
`css/swap_fallback_test.v` run used the compiler flags above and exited
zero. All three tests in `python3 tools/measure_discord_chat_test.py` passed.

With `CHROME` pointing to Chrome for Testing and `PW` to the Node Playwright
package, run the saved-chat protocol above from the repository root.
Use a fresh directory for each batch and replace `--pairs 3` with
`--profile` for a separate Vox instruction trace. Remove the directory
after checking the private screenshots.

```sh
d=$(mktemp -d Build/chat.XXXXXXXX)
sh tools/run_v_tool.sh run_memory_bounded --lock "$d/run.lock" \
  --report "$d/run.json" -- python3 tools/measure_discord_chat.py \
  "$d/captures" --pairs 3 --require-commit 59cbc5ac8
```

| Production build | Vox ms | Chrome ms | Median Vox / Chrome ms |
| --- | --- | --- | --- |
| 25fe43da1 | 10895, 12980, 15195 | 3897, 3426, 4614 | 12980 / 3897 |
| 95a01d3c9 | 7747, 8206, 6470 | 4082, 1883, 2250 | 7747 / 2250 |

Each row ran Vox first, Chrome first, then Vox first. All captures,
drivers and guards exited zero. Both browsers displayed messages.
All six Vox 1280 × 800 document crops starting at y=60 had SHA-256
`d2becc856c3e38aed46aa3ee1c2fa70a678eec166aaa53aea0242fc5f4158ef0`.
Vox still lacked icons visible in Chrome. The latest Vox median was
3.44 times Chrome's. Both medians fell under changing contention
(one-minute load about 133–193 on 18 logical CPUs). Both production
builds used parallel C and dirty source trees, with different compiler
hashes and unrelated changes. These batches cannot isolate a timing gain.

| SHA-256 identity | Digest |
| --- | --- |
| Vox 25fe43da1 | `fd88e0017c5aac5023388c372a8adc29ae19af65da9ee0c215dff10d87da5996` |
| Vox 95a01d3c9 | `03148b16a398afc7a0830580c18c7f33a6a78ba3b5cbcb5c7607623152b7125c` |
| Vox libraries | `7ee7a7f4f79d52fe9e72b46bf0883d97e8d8ca1be92128a5a739fc95b8885d7e` |
| Chrome for Testing 159.0.8154.6 | `cc8feb37062c287a2670c2dcb5d4de081a5fbeeb4a1a152e0ad2399b5bc6416f` |
| Saved files | `572461f9a213ac92bc35c73bc18c27a5876b4244f0a379a10866e212b6664bbf` |

Separate instrumented Vox runs recorded cumulative process instructions.
Stage intervals include concurrent and nested work and cannot be added.

| Diagnostic | 25fe43da1 | 95a01d3c9 |
| --- | ---: | ---: |
| Through PNG encoding | 43,539,560,680 | 20,504,213,047 |
| Font loading tasks | 17,400,665,710 | 2,692,595,159 |
| Style updates | 19,461,813,671 | 5,199,211,523 |
| CSS parsing | 4,235,762,978 | 4,209,933,250 |
| Font display invalidations | 25 | 13 |

### Linked stylesheet deferral, 2026-12-14

Of 722 saved CSS files, 703 were below the 16 KiB threshold. Commit
`0ffaf57e4` defers style declarations in linked sheets until matching or
CSSOM access. Small inline sheets retain their previous behavior. The
guarded `css/deferred_declarations_test.v` run with the flags above exited
zero. Separate runs with `VOX_CSS_PARSE_DIAGNOSTICS=1` in the Vox child
confirmed the change from 24 to 727 deferred parses out of 728 total.

The next shared production binary had SHA-256
`9489a9a5efec2304f161192e39c46f594d8d5b66b5867a0e2fc27474b4e2f8f5`.
Its receipt recorded dirty HEAD `fd1565abf`, including a concurrent flex
change. It used the same parallel production compiler as `95a01d3c9`
(`89f6c0ff7a4c65d4e0f919288d804b5b643cbada3233afc2ef118f35c3b8cf5a`).
The library, Chrome and fixture hashes above stayed unchanged.

Repeating the commands with `--require-commit 0ffaf57` gave the following
launch-to-PNG results under one-minute loads of 231–239 on 18 CPUs.
All browser, driver and guard exits were zero.

| Launch order | Vox ms | Chrome ms |
| --- | ---: | ---: |
| Vox then Chrome | 5860 | 3445 |
| Chrome then Vox | 6046 | 2658 |
| Vox then Chrome | 5173 | 1912 |
| Median | 5860 | 2658 |

The three Vox document crops matched the previous six byte for byte.
Chrome showed messages in every capture, with a different PNG hash on
its second run. Vox took 2.20 times as long at the median. This is a
static export comparison with different capture paths and no live page
scripts. Host contention and concurrent edits prevent attributing the
wall-time difference to declaration deferral alone.

The separate profile counted 18,330,709,145 instructions through encoding,
including 2,250,732,458 in CSS parsing (down 46.5% from the previous
profile). Document layout spanned 6,033,742,106 and style updates
5,201,479,195. These overlapping stages warrant further profiling.

### Adjacent swap fonts, 2026-12-14

The saved chat requests multiple web fonts before reaching a local fallback.
When two adjacent swap faces cover the same characters, `e127bff98`
carries glyph demand to the secondary face after the primary fails.
A successful load still invalidates the retained cascade. A separate run
with `VOX_FONT_COMPLETION_DIAGNOSTICS=1` and `VOX_STYLE_PASS_DIAGNOSTICS=1`
showed the reverse order could still trigger two passes of 2,954 elements
each. In that run the gg sans 500 and Sakura 400 failures each marked the
root. Commit `9aac92ee4` handles that order and nearest-weight selection.

The first draft of the new test exited 139. A debug run exited 1 on an
assertion expecting a missing local font to remain in progress. The test
now covers synchronous failure and separately holds a load open to check
later success. Guarded runs of `css/swap_fallback_test.v` and
`css/font_recompute_snapshot_test.v` exited zero using the flags above.
The expanded swap tests also passed after the reverse-order change.

The first build verified at `e127bff98` had executable SHA-256
`d95e473ffc4004b8e1a48c3dcc2bdadf6addfc9977e89effd3e15484c28d0d5a`.
It retained 28 cached cascades on the first gg sans failure and still
processed the secondary Noto Sans failures. Some work moved to frame
preparation. The cumulative instruction count is the useful comparison.

The final production build verified at `feff38ba1` had executable SHA-256
`4adfc6119e7bb51ee0efceb565aab18d1bc4bf1a50abf6e448ef3b717ab74ffe`.
It included unrelated media-query and LibJS changes. Both builds had
dirty inputs, the same parallel production compiler as `fd1565abf` and
unchanged library, fixture and Chrome hashes. Two superseded builds
were never measured. Repeating the extra diagnostic on the final build
showed zero font refresh or recompute passes, with all 13 font display
notifications still delivered.

| Separate profile | Through PNG encoding | Font tasks | Style updates | Document layout |
| --- | ---: | ---: | ---: | ---: |
| fd1565abf | 18,327,766,052 | 2,649,431,564 | 5,202,618,419 | 6,020,445,303 |
| e127bff98 | 17,343,173,163 | 12,412,012 | 4,912,067,212 | 4,999,482,862 |
| feff38ba1 | 15,307,563,961 | 6,091,647 | 3,651,155,650 | 3,430,027,485 |

The final trace used 16.5% fewer cumulative instructions than the fresh
baseline. Stage counts overlap. Initial style computation alone spanned
2.80 billion instructions, with 2.24 billion in stylesheet parsing.

The saved-chat commands above used `--require-commit e127bff98` and then
`--require-commit 9aac92ee4`, each with a separate `--profile` run and
`--pairs 3`. The final build also ran `--pairs 7`. Each batch started
with Vox and alternated the launch order. Times are milliseconds from
launch through PNG write. Every browser, driver and benchmark guard
exited zero.

| Verified build | Vox | Chrome | Median Vox / Chrome | One-minute load, 18 CPUs |
| --- | --- | --- | --- | --- |
| e127bff98 | 3568, 3705, 3357 | 2232, 1568, 1483 | 3568 / 1568 | 96–104 |
| feff38ba1 | 1187, 1863, 1701 | 1046, 878, 813 | 1701 / 878 | 14–15 |
| feff38ba1 | 1559, 1937, 1787, 1805, 1671, 2202, 2049 | 778, 943, 994, 945, 854, 872, 929 | 1805 / 929 | 13–15 |

All 13 uninstrumented Vox document crops matched the previous SHA-256.
Chrome reported 723 sheets and 20 message bodies throughout, with four
distinct PNG hashes on the final build's batches. The seven-pair median
ratio was 1.94 and Chrome finished first in every pair. The drop in host
load and other source changes preclude attributing the timing difference
across builds to the font changes. These results cover the static chat
only, with the visual differences and capture limitations described above.

### Iframe navigation and unit layout scale, 2026-12-14

The saved chat has a hidden 1 × 1 iframe. On the previous build,
`VOX_DOCUMENT_LAYOUT_DIAGNOSTICS=1` identified a parent tree rebuild
after cross-document navigation spanning 1,099 million instructions.
`VOX_STYLE_PASS_DIAGNOSTICS=1` identified an initial pass over 2,952
elements during resource preload, before the main 2,954-element pass.
The first diagnostic also ran macOS sample, so its timing is excluded.

- `d3ee22946` retains committed iframe geometry across child replacement,
  updates the incoming viewport and replaces the child in the retained
  paint data. A missing child or unavailable snapshot keeps the rebuild
  path. Objects with intrinsic SVG dimensions also keep normal layout.
- `5e4b66ecf` skips checking embedding visibility when CSS and device
  coordinates already coincide. A different scale still queries styles.

The guarded tests in `layout/hosted_scene_storage_test.v`,
`layout/navigable_container_document_test.v` and
`paint/device_layout_test.v` passed with the V flags above. The first
iframe draft lost the replacement scene because activation had already
torn down the parent. The regression now checks viewport size, parent
layout identity, new content and a reader of the outgoing scene. The
scale test needed an active browsing context to observe style work.

The measured production executable had SHA-256
`afe76032b341a8ac5c05206c9312a4728d483f4b888a028fde1ccb2b4e8fd7d0`.
The receipt verified dirty HEAD `158b41cbe` with build input digest
`c18a7b8e20a0eacd84f699437a9e039429594956b7647e712d39d81c3c42984f`.
The scale change was present before its commit. Both new functions were
in the binary. With the two diagnostics above, only the main 2,954-element
pass remained and there was no navigation-triggered parent layout.
The compiler, parallel production mode, libraries, Chrome and fixture
identities matched the preceding comparison.

The separate standard `--profile --require-commit d3ee22946` run counted
11,402,253,713 instructions through encoding, 25.5% below the earlier
15,307,563,961. Style updates spanned 2,795,974,260, CSS parsing
2,256,651,735 and document layout 1,777,975,650. These intervals overlap.
Other changes were present, so the difference cannot be attributed to
these two changes alone.

The same driver with `--pairs 7 --require-commit d3ee22946` produced
these uninstrumented launch-to-PNG times in milliseconds.

| First browser | Vox | Chrome |
| --- | ---: | ---: |
| Vox | 4363 | 2213 |
| Chrome | 2430 | 2023 |
| Vox | 3660 | 1931 |
| Chrome | 2488 | 1741 |
| Vox | 2610 | 1852 |
| Chrome | 4523 | 2767 |
| Vox | 5510 | 4354 |
| Median | 3660 | 2023 |

All seven Vox document crops matched the previous SHA-256. Chrome
reported 723 sheets and 20 message bodies each time with four distinct
PNG hashes. All capture, driver and benchmark guard exits were zero.
Chrome won every pair. Vox took 1.81 times as long at the median.
Both medians rose with one-minute loads of 68–127 on 18 CPUs, compared
with 13–15 previously. There is no demonstrated wall-time gain across
builds. The saved file still excludes live scripts and network loading.

### Selector construction and stylesheet synchronization, 2026-12-14

The saved chat triggered 728 stylesheet parses. A separate diagnostic
with `VOX_DIAGNOSTIC_THREAD_LOAD_STAGES=1` counted 11,913 style
construction calls and 3,142 computed-property calls. The macOS CPU
sample and diagnostic runs are excluded from timing.

- `7965d97d6` handles simple ASCII compound selectors directly. Tests
  compare the resulting metadata against the general parser.
- `46137180d` avoids resolving stylesheet links twice and uses structured
  keys for stylesheet identity, avoiding copies of entire CSS bodies.
  Tests include ambiguous URL and body boundaries.
- `1f529a120` tried borrowing flat declaration spans. We reverted it
  after the paired trials below.

Both production builds used parallel C and the preceding compiler,
libraries, Chrome and saved inputs. Both receipts verified dirty trees
with concurrent changes. The following SHA-256 values identify them.

| Build | HEAD | Executable | Build inputs |
| --- | --- | --- | --- |
| A | `5d4bb95d5` | `bfd5b47cba129b9955d1a6e047ea56d90d185fb804e15275f1373c362400aca3` | `3e3f77c915cb60a36ba8b45734f05326a065dd2a0b800dfc8b244cd38804cc9c` |
| B with declaration experiment | `1f529a120` | `33334fc07afdf54b33c3d2809dd36af75fcba34d4c1c4d714e8b7fcecca2def7` | `187ea02ca10dd0ce378ac18ca7189303f5fb4385e71fbfc361be3f8250b93757` |

We used the same guarded `tools/measure_discord_chat.py` protocol with
`--require-commit 46137180d` for A and `--require-commit 1f529a120` for B.
Separate `--profile` runs counted the following instructions.

| Build | Through PNG encoding | CSS parsing |
| --- | ---: | ---: |
| A | 10,954,012,326 | 2,197,378,593 |
| A with `VOX_DISABLE_SIMPLE_SELECTOR_CONSTRUCTION=1` | 11,191,740,031 | 2,269,230,627 |
| B | 10,871,011,593 | 2,134,404,033 |

The selector switch also disables previously supported cases. The
difference includes their cost. On B, style updates used 2,770,935,944
instructions and document layout used 1,767,308,516. Intervals overlap.

Uninstrumented `--pairs 7` launch-to-PNG times in milliseconds follow.

| First | A | Chrome | B | Chrome |
| --- | ---: | ---: | ---: | ---: |
| Vox | 2031 | 2653 | 1545 | 1309 |
| Chrome | 2043 | 1595 | 1212 | 819 |
| Vox | 1839 | 1574 | 1176 | 891 |
| Chrome | 1988 | 1580 | 1556 | 1105 |
| Vox | 1912 | 1529 | 1357 | 954 |
| Chrome | 2092 | 1518 | 1516 | 990 |
| Vox | 2226 | 1629 | 1447 | 995 |
| Median | 2031 | 1580 | 1447 | 990 |

One-minute load on 18 logical CPUs fell from 38–45 to 27–37. Both
browsers sped up, so cross-build timings cannot isolate an improvement.
Chrome won six pairs against A and all seven against B. Chrome reported
723 sheets and 20 message bodies each time, with three distinct PNG
hashes for A's cohort and two for B's. All Vox crops matched the previous
reference. The known visual differences remain.

#### Declaration experiment

Using the same driver's capture helper on B, we alternated the default
with `VOX_DISABLE_PLAIN_STYLE_BLOCK=1` in the Vox child. The first batch
started with the shortcut disabled and the second started enabled.
Each row lists launch-to-PNG milliseconds in pair order.

| Load | Shortcut disabled | Shortcut enabled |
| --- | --- | --- |
| 24–25 | 1317, 1395, 1311 | 1757, 1664, 1346 |
| 18–21 | 1641, 1941, 1743, 1788, 1931, 1674, 1732, 1762, 1928, 1680 | 1580, 1762, 1736, 2412, 1935, 1843, 1778, 2020, 1848, 1669 |

The enabled median rose from 1317 to 1664 ms in the first batch and
from 1752.5 to 1810.5 ms in the second. Separate profiles showed fewer
CSS instructions (2,204,060,815 disabled and 2,140,729,704 enabled)
but little change through encoding (10,883,333,124 and 10,871,978,190).
All 28 crops matched. All comparison captures, drivers and guards exited
zero. The extra parser path had no demonstrated wall-time benefit.
Neither A nor B measures the exact tree after the revert.

After reverting the shortcut in `a6b061f5d`, the guarded
`declaration_value_span`, `deferred_declarations`,
`simple_selector_construction` and `remote_link_style_sheet` tests passed
with V 0.5.3 `4f0af06` and the flags above. The production worker marked
the rebuild superseded when source inputs changed during compilation.
The published bundle still contained the shortcut at the time of the
check, so there is no post-revert timing for this revision.

### Child and descendant selectors, 2026-12-14

A scan of the saved CSS found roughly 2,000 rules shaped like `.a .b`.
Commit `0f78338a0` extends direct name construction to child and
descendant chains. It reuses the general ancestor hash computation and
keeps the 16-name limit. Escapes, pseudos, sibling combinators and
longer chains still use the general parser. The guarded
`css/simple_selector_construction_test.v` and
`css/selector_graph_validation_test.v` runs passed with the V flags above.

The baseline includes the declaration revert. Both builds used parallel
production C with the previous compiler, libraries, Chrome and cached
inputs. The receipts verified dirty trees with concurrent changes.

| Verified HEAD | Executable SHA-256 | Build input SHA-256 |
| --- | --- | --- |
| `36cd57ca7` | `73de01f8ba024630fb5b410bea54cf231b71ef8d1d696d82169b478ca1198de9` | `23457e5886e3d6da7283dc03d7227013a5f37239a50bc1f08194112df39d4b2d` |
| `8ea135f7e` | `5c758dc91b930113705099bd6a14bdc5071bc0b380b210cd20d8c73817facebd` | `e342b378f06b8b8e6b95b6b472fa34aeab03c467c9a5850166d235e9b31cfc9b` |

Using the saved-chat driver above with `--require-commit 36cd57ca7`
and then `--require-commit 0f78338a0`, separate `--profile` runs counted
the following instructions. Stage intervals overlap.

| Build | Through PNG encoding | CSS parsing (728 sheets) | Style update | Layout |
| --- | ---: | ---: | ---: | ---: |
| Baseline | 11,297,875,582 | 2,204,889,023 | 2,794,224,920 | 1,781,805,949 |
| Selector chains | 11,166,632,488 | 2,169,247,902 | 2,782,004,702 | 1,744,770,520 |

Uninstrumented `--pairs 7` launch-to-PNG times in milliseconds follow.

| First | Baseline | Chrome | Selector chains | Chrome |
| --- | ---: | ---: | ---: | ---: |
| Vox | 2915 | 3629 | 2024 | 2214 |
| Chrome | 3165 | 2218 | 2418 | 2237 |
| Vox | 3926 | 2506 | 2003 | 1907 |
| Chrome | 5055 | 2495 | 2547 | 1751 |
| Vox | 6183 | 3350 | 2401 | 1866 |
| Chrome | 5975 | 3460 | 2114 | 1972 |
| Vox | 4963 | 2411 | 2186 | 1669 |
| Median | 4963 | 2506 | 2186 | 1907 |

Chrome won six of seven pairs in each batch. The latest median gap
was 279 ms (14.6%). One-minute load on 18 logical CPUs fell from
139–163 to 61–94. Both browsers sped up. Changes in host contention
and concurrent source edits prevent attribution across builds.
Chrome reported 723 sheets and 20 message bodies with three distinct
PNG hashes per batch. All 14 Vox crops matched the prior reference.

On the second binary, the driver's capture helper set
`VOX_DISABLE_SELECTOR_CHAINS=1` only in control children. The separate
control profile counted 2,182,807,255 CSS instructions and 11,128,090,270
through encoding. With the shortcut enabled these were 2,174,155,575
and 11,142,942,729. The 0.4% lower CSS count did not carry over to the
total. Frame presentation ran 13 times disabled and 15 times enabled.

Eight uninstrumented pairs alternated launch order, starting disabled.
One-minute load ranged from 102 to 112.

| Path | Milliseconds in pair order | Median ms |
| --- | --- | ---: |
| Disabled | 2346, 2472, 2298, 2200, 2542, 2464, 2038, 2452 | 2399 |
| Enabled | 2742, 2119, 2279, 2336, 1901, 2396, 1808, 2218 | 2248.5 |

The enabled path finished sooner in six pairs. The median was 6.3%
lower, with two regressions and substantial variation under load.
The small profile difference and host contention leave the size of any
repeatable speedup uncertain. All 18 additional crops and both earlier
profile crops matched the reference. All captures, drivers and guards
exited zero. The static export still excludes live scripts and network
traffic, and the known visual differences remain.

### Reusing local link responses, 2026-12-14

A separate macOS `sample` run on the previous selector build showed
`sync_document_style_elements` opening local stylesheets during repeated
layout passes. A thread-stage trace showed 728 CSS parses. Both diagnostic
captures matched the Vox reference and are excluded from timing.

Commit `b2fd3356e` reuses the previous synchronization's local response
when the owner, href, document base and file stamp agree. The stamp
includes device, inode, size and nanosecond modification and status-change
times. Vox checks regular files before and after reading them and keeps
checking the live link type and document policy. Filesystems with coarse
timestamps can miss same-size edits inside one timestamp interval.
Remote response checks and imported sheet loading are unchanged.

The first media test failed at CSSOM insertion because the fixture used
opaque file origins. The test now opts into tuple file origins and sets
the document origin. Production policy is unchanged. Guarded runs of
`css/link_media_mutation_test.v`, `css/remote_link_style_sheet_test.v`
and `css/fallback_stylesheet_links_test.v` passed with the V flags above.

The parallel production receipt verified dirty HEAD `19bc30ba1` with
build inputs `4942b972045dac5b80eae082c59413dffda4840ad20bc15a6a3ba34146b61d3d`
and executable `52eb5bafa5af6ef07842ac246b904564a32dc97af980977858c84e643a05d9cd`.
The compiler, libraries, Chrome and fixture identities matched the
previous comparison. The saved-chat driver's capture helper used
`VOX_TRACE_LOCAL_SHEET_REUSE=1` for one diagnostic launch, which logged
1,444 reuses across 722 linked sheets. Separate profiles of this same
binary counted 11,163,974,537 instructions through PNG encoding with
`VOX_DISABLE_LOCAL_SHEET_REUSE=1` and 10,676,285,943 by default, a 4.4%
decrease. Both parsed 728 sheets.

The same driver with `--pairs 7 --require-commit b2fd3356e` measured
uninstrumented launch-to-PNG times in milliseconds.

| First | Vox | Chrome |
| --- | ---: | ---: |
| Vox | 3236 | 2313 |
| Chrome | 2831 | 1611 |
| Vox | 3726 | 1835 |
| Chrome | 3845 | 1736 |
| Vox | 2987 | 2287 |
| Chrome | 2854 | 2504 |
| Vox | 3130 | 2522 |
| Median | 3130 | 2287 |

Chrome won all seven pairs. Vox took 36.9% longer at the median.
One-minute load was 151–170 on 18 logical CPUs, much higher than in the
previous comparison. Chrome had four distinct PNG hashes and reported
723 sheets and 20 message bodies each time. The known visual differences
and static export limitations still apply.

Two uninstrumented same-binary batches alternated order, starting
disabled in the first and enabled in the second. Each row gives times
in milliseconds in pair order.

| Load | File reuse disabled | File reuse enabled |
| --- | --- | --- |
| 100–166 | 2450, 2595, 3730, 2967, 2760, 3205, 4090, 2513 | 2446, 2772, 3570, 4235, 3051, 3579, 3231, 2374 |
| 148–168 | 2394, 2739, 2527, 2250, 2500, 3282, 2841, 3056, 3650, 4068, 2857, 3112 | 2687, 2895, 3123, 3014, 2492, 2887, 2774, 4593, 3974, 3349, 3856, 2779 |

Enabled medians were higher in both batches (3141 vs 2863.5 ms and
2954.5 vs 2849 ms). Reuse won nine of 20 pairs. All 50 Vox crops,
including the three profiles, matched the reference. The benchmark
captures, drivers and guards exited zero. Given the elapsed times and
file freshness tradeoff, we removed the file response cache.

### Reusing link locations only, 2026-12-14

Commit `caea8ff67` keeps resolved URLs and local paths in document order.
A hit requires the same base and href. Vox still reads the current file
or remote response and rechecks the link policy on every pass.
After correcting a duplicate loop variable, the three guarded stylesheet
suites above passed again, including href and document base changes.

The parallel production receipt verified dirty HEAD `caea8ff67`, build
inputs `25a4ab5e573e06f8122649c78973e86c623bfcc09e3e01decf336a2615e69196`
and executable `114329e4857aad7cf14b70d7e2ef2df54ac67a12d302907dc4a8fd6dd82a8d10`.
The other identities were unchanged. A separate diagnostic using
`VOX_TRACE_LINK_LOCATION_REUSE=1` logged 1,444 hits. Profiles through
encoding counted 11,199,105,392 instructions with
`VOX_DISABLE_LINK_LOCATION_REUSE=1` and 11,117,274,173 by default,
a 0.7% decrease.

Uninstrumented `--pairs 7 --require-commit caea8ff67` results in
milliseconds follow.

| First | Vox | Chrome |
| --- | ---: | ---: |
| Vox | 2697 | 2815 |
| Chrome | 2627 | 1775 |
| Vox | 3561 | 2265 |
| Chrome | 2568 | 1956 |
| Vox | 3296 | 1906 |
| Chrome | 2951 | 2009 |
| Vox | 3493 | 2730 |
| Median | 2951 | 2009 |

Chrome won six pairs. Its captures had five PNG hashes with 723 sheets
and 20 message bodies each. Vox took 46.9% longer at the median. Host
load ranged from 100 to 116 on 18 logical CPUs. This comparison cannot
isolate the effect of the changed code across builds.

Uninstrumented same-binary trials used the same alternating schedule as
the file experiment, starting disabled and then enabled in batch two.

| Load | Location reuse disabled (ms) | Location reuse enabled (ms) |
| --- | --- | --- |
| 111–135 | 2338, 2597, 2530, 4479, 3349, 2827, 2779, 2216 | 2459, 3326, 3107, 2477, 3105, 3177, 2752, 2562 |
| 81–95 | 2068, 3050, 1820, 1869, 1966, 2117, 2247, 2607, 2938, 2792, 2329, 2241 | 2658, 2086, 2042, 2121, 2243, 2293, 2717, 2041, 2851, 2254, 2193, 2571 |

The enabled median rose from 2688 to 2928.5 ms in the first batch and
from 2244 to 2248.5 ms in the second. Reuse won eight of 20 pairs.
Pooled means were close (2558 ms disabled, 2552 ms enabled), while
the pooled median rose from 2434 to 2519.5 ms. The retained change
avoids repeated URL parsing, with no demonstrated wall-time win.
All 50 Vox crops matched the existing reference. All browser captures,
drivers and benchmark guards exited zero. This offline test does not
measure the signed-in Discord app, live proxy or ad filtering.

### Bounded allocation for large static documents, 2026-12-14

On the preceding `caea8ff67` build, separate saved-chat profiles with
`LADYBIRD_DEBUG_TIMING=1` and `VOX_JS_HEAP_DIAGNOSTICS=1` counted
11,132,765,835 instructions through encoding by default, 10,035,743,905
with `VOX_JS_HEAP_DOCUMENT=0` and 10,121,638,116 with `VOX_JS_HEAP=0`.
These diagnostic overrides change memory management throughout the load.
All three document crops matched the prior reference.

Commit `9b4b178ee` uses the existing document arena for up to 32 MiB
of initial allocations on local HTML navigations with scripting disabled
and an active collected heap. It uses the browser's existing estimate of
at least 1,024 start tags. The prefix grows on demand and stays until
document storage retires. Once an allocation exceeds the remaining
allowance, it and subsequent allocations use the collected heap.

The guarded `platform/document_heap_test.v` passed under the default GC
and the staged production compiler with `-prealloc -gc none -d vox_js_heap`.
The staged `platform/js_heap_trigger_test.v` and
`platform/js_heap_scopes_test.v` passed, including a second scope run
with `VOX_JS_HEAP_POISON_RETIRED=1`. The tests used
`-memory-limit 10G -enable-globals -cc clang -w`.

The parallel production receipt verified dirty HEAD `c0f860973` with
build inputs `154fe04b36cce78e9772202d7c7781ef01a521f8e83cb2ed0921ef0ba25842b3`
and executable `7384b233e3271f3823e5eede6528633203c1e1b69f494f12135756a41d456938`.
Compiler, libraries, Chrome and saved inputs matched the preceding
comparison. The build includes concurrent changes. All paired controls
used this executable with `VOX_LOCAL_HTML_ARENA_RESERVE=0`.

Four separate profiles used the saved-chat driver's capture helper,
`/usr/bin/time -l` and `VOX_TRACE_LOCAL_HTML_ARENA_RESERVE=1`.
Both enabled runs reported `prefix=33554432 collected=true`.

| Prefix | Instructions through encoding | Peak RSS bytes | Peak footprint bytes |
| --- | ---: | ---: | ---: |
| Off | 11,001,613,549 | 563,396,608 | 672,564,664 |
| On | 10,839,259,859 | 557,989,888 | 662,848,952 |
| On | 10,890,556,470 | 556,498,944 | 665,978,320 |
| Off | 10,996,638,295 | 563,724,288 | 673,514,936 |

The enabled averages were 1.2% lower for instructions and 6.0 MiB lower
for peak RSS. These peaks cover browser processes during the captures.
They do not measure long-term memory retention across navigations.

The guarded saved-chat driver with `--pairs 7 --require-commit 9b4b178ee`
measured these uninstrumented launch-to-PNG times in milliseconds.

| First | Vox | Chrome |
| --- | ---: | ---: |
| Vox | 3437 | 2261 |
| Chrome | 2766 | 1825 |
| Vox | 2535 | 1805 |
| Chrome | 3350 | 1470 |
| Vox | 3599 | 1576 |
| Chrome | 2647 | 2157 |
| Vox | 2698 | 1889 |
| Median | 2766 | 1825 |

Chrome won all seven pairs. The median gap was 941 ms (51.6%).
One-minute load was 116–134 on 18 logical CPUs. Chrome reported 723
sheets and 20 message bodies in all seven captures with three PNG
hashes. The known visual differences remain. This comparison covers
static rendering with page JavaScript disabled and excludes live
network requests, authentication and ad filtering.

Two uninstrumented batches alternated the same executable with and
without the prefix. Batch one started disabled and batch two started
enabled. The times below are in pair order in milliseconds.

| Load | Disabled | Enabled |
| --- | --- | --- |
| 76–138 | 3330, 3086, 2579, 3110, 2925, 3353, 3242, 2832, 3040, 3205, 3071, 4915 | 3128, 2994, 3089, 3403, 3464, 4327, 3192, 2574, 3049, 3498, 3289, 4301 |
| 84–128 | 2770, 3495, 2622, 3040, 2902, 2490, 1812, 1540, 1299, 1460, 1536, 1507 | 3143, 2505, 2369, 2902, 2745, 2151, 1901, 1252, 1275, 1496, 1505, 1678 |

Enabled median time increased from 3098 to 3240.5 ms in batch one and
decreased from 2151 to 2026 ms in batch two. The prefix won 13 of
24 pairs. The pooled means were 2715 ms disabled and 2718 ms enabled.
We retained the bounded prefix for the lower instruction counts and
peak RSS. These timings do not establish a repeatable load-time gain.

When host load fell to 55–68, a separate seven-pair comparison repeated
the same command and pinned identities. All times are milliseconds.

| First | Vox | Chrome |
| --- | ---: | ---: |
| Vox | 1399 | 1041 |
| Chrome | 1656 | 1066 |
| Vox | 1473 | 962 |
| Chrome | 1574 | 953 |
| Vox | 2979 | 1713 |
| Chrome | 2311 | 1666 |
| Vox | 2467 | 1673 |
| Median | 1656 | 1066 |

Chrome won all seven again, with 723 sheets and 20 message bodies and
four distinct PNG hashes. All 66 Vox document crops on the new build
matched the existing reference. All browser captures, drivers and
memory guards exited zero. Both engines sped up as contention fell.
The lower times do not represent a change in either executable.

### Positioned descendants of grids, 2026-12-14

Three macOS `sample` captures on the preceding `c0f860973` build found
grid area resolution under nested grid and flex layout. Inspection showed
that grid placement ran before checking which box owned each positioned
descendant. Commit `979d5b5ae` checks first and limits grids that cannot
contain positioned descendants to their direct children. Direct children
still use grid alignment. The guarded `layout/grid_abspos_descendant_test.v`
passed with the default GC and V flags above, including a fixed descendant
of a transformed grid and an absolute descendant of a static grid.

The parallel production receipt verified dirty HEAD `979d5b5ae`, build
inputs `d42c324fb9d12347285e7f05362e6c3ba8863356992fbfb2c121540981608276`
and executable `3b6034b716f106f2c021b10e24a8c5683e6dc3e1554afd5eb7a63af4b427b36e`.
Compiler, libraries, Chrome and fixture hashes matched the preceding
comparison. A separate `VOX_GRID_ABSPOS_DIAGNOSTICS=1` run counted 19
walks limited to direct children and 5,256 skipped placement calculations.
These are repeated visits. The saved-chat capture helper used
`VOX_RETAIN_GRID_ABSPOS_WALK=1` in control children.

| Walk | Absolute positioning instructions | Through PNG encoding |
| --- | ---: | ---: |
| Full | 969,656,716 | 10,793,834,036 |
| Filtered | 947,736,313 | 10,852,904,427 |
| Filtered | 947,970,547 | 10,782,892,700 |
| Full | 962,751,891 | 10,833,973,381 |

Absolute positioning used 1.9% fewer instructions on average. The
through-encoding average rose by 0.04%. Twelve uninstrumented pairs
alternated order starting with the full walk. Load was 19–21 on 18
logical CPUs. All times below are launch to PNG in milliseconds.

| Walk | Times in pair order | Median |
| --- | --- | ---: |
| Full | 1306, 1631, 1629, 1430, 1534, 1669, 1564, 1522, 1447, 1291, 1320, 1485 | 1503.5 |
| Filtered | 1437, 1569, 1561, 1524, 1599, 1807, 1456, 1417, 1323, 1268, 1359, 1488 | 1472 |

Each path won six pairs. The means were 1485.7 and 1484 ms respectively.
There is no clear end-to-end speedup. The guarded driver with
`--pairs 7 --require-commit 979d5b5ae` produced the following times at
one-minute load 17–20.

| First | Vox | Chrome |
| --- | ---: | ---: |
| Vox | 1388 | 1465 |
| Chrome | 1491 | 987 |
| Vox | 1482 | 1195 |
| Chrome | 1455 | 1368 |
| Vox | 1425 | 970 |
| Chrome | 2688 | 1109 |
| Vox | 2236 | 1767 |
| Median | 1482 | 1195 |

Chrome won six pairs, with 723 sheets and 20 message bodies in each
capture and four distinct PNG hashes. All 36 Vox document crops and the
three sampled crops matched the reference. Captures, drivers and guards
exited zero.

## Local stylesheet preparation

The parallel C build at dirty HEAD `e2704de0e` had executable SHA-256
`b88768e8b45d17afe365abd120a318e9ea9cd6154f7bce34aa99e71bb1356c08`
and build inputs
`11290cc42214a9eed00e574af979775bdc98b386aa8dc32a295473e8e6219d85`.
The fixture, libraries and Chrome were unchanged from the grid run.
In a separate capture with `VOX_PRELOADED_STYLESHEET_SYNTAX_DIAGNOSTICS=1`,
the worker prepared the 785,114-byte sheet following 345 links. The
installer adopted the staged syntax and used all 44 prepared selectors.
The focused local preparation and preloaded syntax tests passed, including
a second local test run with arena poisoning.

The serial control used `VOX_SERIAL_LOCAL_STYLESHEET_SYNTAX=1` in the
same binary. Each diagnostic recorded 728 parses. The parsing interval
can include concurrent work and does not isolate worker CPU cost.

| Path in run order | CSS parsing instructions | Instructions through PNG encoding |
| --- | ---: | ---: |
| Serial | 2,140,944,285 | 10,817,126,587 |
| Worker | 2,118,901,286 | 10,723,750,784 |
| Worker | 2,116,110,341 | 10,587,733,799 |
| Serial | 2,128,587,237 | 10,693,680,475 |

Twelve uninstrumented launch-to-PNG pairs alternated order starting
with serial at load 9.15–9.43 on 18 logical CPUs.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| Serial | 1159, 1096, 1168, 1224, 1206, 1073, 1045, 1048, 885, 897, 955, 1048 | 1060.5 |
| Worker | 1062, 1054, 1170, 1296, 1196, 1070, 1042, 1044, 842, 843, 1020, 1074 | 1058 |

The worker won eight pairs. The 2.5 ms median difference is too small
relative to run variation to establish an end-to-end gain.

The guarded `tools/measure_discord_chat.py --pairs 7 --require-commit e2704de0e`
run used fresh private profiles and the static saved chat with author
scripts disabled at 1280×800 and 1× scale. Load was 8.42–9.04.
Times cover launch through PNG capture in milliseconds.

| First | Vox | Chrome 159.0.8154.6 |
| --- | ---: | ---: |
| Vox | 834 | 639 |
| Chrome | 927 | 667 |
| Vox | 745 | 549 |
| Chrome | 922 | 635 |
| Vox | 858 | 584 |
| Chrome | 1065 | 678 |
| Vox | 1089 | 824 |
| Median | 922 | 639 |

Chrome won all seven pairs. Vox took 44.3% longer by median. Host load
fell substantially since the grid run, so the change between cohorts
cannot be attributed to the worker. Chrome reported 723 sheets and 20
message bodies in every capture with three distinct PNG hashes. All 36
Vox crops matched the prior Vox reference. This confirms same-engine
stability only. Known icon differences remain. Captures, drivers and
guards exited zero. This workload does not exercise live Discord or
validate ad and tracker blocking.

## Direct CSS variable lookup, 2026-12-14

The parallel C baseline at verified dirty HEAD `bada90a35` had executable
SHA-256 `76cd1d0fdcd6ab0cc8835e285ce3606b316172a119ad9ff5883335e93aec3647`.
The guarded chat driver with `--profile` recorded 2,713,104,009 instructions
in recursive style updates and 10,862,744,789 through PNG encoding.
Three 1 ms samples captured repeated variable substitution under style
computation. An earlier sampler wrapper exited 1 before launch, and three
more captures produced no usable samples when sampling began too early.
All seven baseline document crops matched the prior Vox hash.

Commit `c3c0478a4` bypasses argument streams for a single custom-property
identifier in `var()`. It keeps function-local lookup, cycle detection
and expansion limits. The guarded preallocation tests passed for
`css/substitution_flattening_test.v` with both paths and for
`css/substitution_argument_spans_test.v` with arena poisoning.

The production parallel C build at verified dirty HEAD `27f8c5c1b`
had executable SHA-256
`7d3e602a5e6323864feca2cfd434ff7176d4a4562f62208dbf436b04266d872f`
and build inputs
`3b234f12e779fde88a5762d97458c6661388682ad537cf9ee0e3054c9f96859a`.
Libraries, Chrome and fixture hashes matched the baseline. A separate
capture with `VOX_LEAF_SUBSTITUTION_DIAGNOSTICS=1` recorded 7,421 direct
lookups. The same binary with `VOX_DISABLE_DIRECT_VAR_LOOKUP=1` supplied
the control. Four instrumented captures without lookup logging followed.

| Path in run order | Recursive style instructions | Instructions through PNG encoding |
| --- | ---: | ---: |
| Control | 2,702,369,503 | 10,755,928,426 |
| Direct | 2,696,481,500 | 10,719,617,982 |
| Direct | 2,691,986,150 | 10,760,283,347 |
| Control | 2,696,154,778 | 10,776,857,901 |

The mean recursive style count was 0.19% lower with direct lookup.
The two ranges overlap. A concurrent production build also overlapped
the timing runs on this 18-logical-CPU host.

Eight alternating uninstrumented pairs started with the control at
load 8.39–11.40. Direct lookup lost seven of eight pairs. Times are
launch through PNG write in milliseconds.

| Path | Times in pair order | Median |
| --- | --- | ---: |
| Control | 1325, 1554, 1526, 1409, 1385, 1895, 1558, 1667 | 1540 |
| Direct | 1436, 1587, 1623, 1536, 1410, 1985, 1568, 1565 | 1566.5 |

The guarded `tools/measure_discord_chat.py` run with
`--pairs 7 --require-commit c3c0478a4` followed at load 11.72–12.03.
It used the same static chat with author scripts disabled, private
profiles, 1280×800 viewport and 1× scale.

| First | Vox with direct lookup | Chrome 159.0.8154.6 |
| --- | ---: | ---: |
| Vox | 1133 | 1211 |
| Chrome | 1367 | 867 |
| Vox | 1266 | 1082 |
| Chrome | 2174 | 1150 |
| Vox | 1619 | 1499 |
| Chrome | 1665 | 1443 |
| Vox | 1722 | 1307 |
| Median | 1619 | 1211 |

Chrome won six pairs, with three distinct PNG hashes, 723 sheets and
20 message bodies per capture. These times include host contention and
do not establish a change from the previous browser cohort.

After the concurrent compilation finished, 12 more pairs alternated
starting with direct lookup. The executable, native libraries and
fixture hashes were identical to the first batch. One-minute load
fell from 33.53 to 22.68, so this was still a busy host.

| Path | Times in pair order | Median |
| --- | --- | ---: |
| Control | 1454, 1352, 1385, 1176, 1100, 1156, 1243, 1263, 1183, 1129, 1325, 1308 | 1253 |
| Direct | 1587, 1237, 1239, 1168, 1091, 1275, 1423, 1083, 1071, 1086, 1198, 1164 | 1183 |

Direct lookup won nine of these pairs and ten of twenty overall.
The shortcut removes redundant parsing, but the conflicting cohorts
do not establish a repeatable wall-time improvement. All candidate
captures, drivers and guards exited zero. All 52 candidate document
crops matched the existing Vox reference. This checks Vox rendering
stability only. Live Discord and filtering were outside this test.

## SVG mask path readback, 2026-12-14

Three guarded 1 ms samples of the previous parallel build
(`7d3e602a5e6323864feca2cfd434ff7176d4a4562f62208dbf436b04266d872f`)
showed the main thread waiting for Metal readback while rasterizing SVG
mask paths. All three document crops matched the prior Vox reference.
Commit `a45ba61e3` keeps up to 16 uncomposited path images in a frame
for reuse with identical paint, device transform, geometry, dimensions
and color space. Each placement still applies its own context state.

The guarded `ggshape/svg_mask_path_darwin_test.v` passed with the staged
GG modules and linker flags
`-Wl,-U,_vox_document_capture_host,-U,_vox_run_document_canvas` for
optional browser hooks. Initial attempts without the linker flags or
with stock GG failed at link and compile respectively. The standalone
cache check passed. The native mask layer and pixel tests passed with
`-Wno-unused-function` after the default warning policy rejected four
unused scan worker helpers. The layer test in `a38f61f73` reuses an image
at changed context alpha across six path placements.

The parallel C build at verified dirty HEAD `7d1db5b2e` had executable
SHA-256 `a6469aaff815860d4d684833b6add63dd2f9c2a17501486000d65a21b01f1695`
and build inputs
`9c97510bdb773d462669a29bdd22ce9abe1834301b901c67c8e10b84aa2924f0`.
Separate `VOX_MASK_PATH_TRACE=1` captures recorded 52 raster calls with
`VOX_DISABLE_MASK_PATH_CACHE=1` and 38 calls with 14 hits by default.
Through PNG encoding they recorded 10,685,469,427 and 10,719,414,413
instructions respectively. The following uninstrumented pairs used
the same executable, alternating order starting with reuse enabled.

| Path | Launch through PNG write in ms | Median |
| --- | --- | ---: |
| Disabled | 1297, 1124, 1103, 1098, 974, 1136, 1186, 1260, 1107, 1042, 933, 937 | 1105 |
| Enabled | 1351, 1058, 1141, 1070, 1027, 1104, 1217, 1323, 1287, 1078, 940, 990 | 1091 |

At load 11.16–13.75 on 18 logical CPUs, reuse won only three pairs and
increased mean time from 1099.75 to 1132.17 ms. Fewer readbacks did
not establish faster loading. The guarded `tools/measure_discord_chat.py`
run with `--pairs 7 --require-commit a45ba61e3` followed at load 9.95–12.92.
The static local chat, disabled author scripts, fresh profiles, retained
OS caches, unavailable loopback SOCKS proxy and 1280×800 1× viewport
followed the previous protocol.

| First | Vox ms | Chrome 159.0.8154.6 ms |
| --- | ---: | ---: |
| Vox | 1080 | 1157 |
| Chrome | 1095 | 772 |
| Vox | 1003 | 702 |
| Chrome | 1112 | 874 |
| Vox | 1007 | 774 |
| Chrome | 1931 | 1291 |
| Vox | 1546 | 913 |
| Median | 1095 | 874 |

Chrome won six pairs with four distinct screenshot hashes. All 33 Vox
crops matched the existing reference. Captures, drivers and guards
exited zero.

### Fully clipped paths

Commit `474ef380d` checks the context clip before allocating or looking
up a path image. The 1×1 backing store alone cannot establish an empty
clip. Both native suites and the GG mask path tests passed again with
the flags above. The build worker superseded two builds when source
inputs changed. The measured parallel C executable at verified dirty
HEAD `45a0ba7c9` had SHA-256
`bb77fc4f228d9cdedc60328922492674e463bb9fb12fb117f4ebaf4b8b4d65da`
and build inputs
`bc59361e99e648d3a85b7a465e66c1cb820e2bf45c0088567bf1491163a8f265`.
The library, Chrome and fixture hashes remained unchanged.

With `VOX_MASK_PATH_TRACE=1`, the `VOX_FORCE_EMPTY_MASK_PATHS=1`
control recorded 38 raster calls and 14 cache hits. The default skipped
nine fully clipped paths, retained 14 hits and made 29 raster calls.
The instrumented totals through PNG encoding were 10,799,356,748 and
10,662,992,270 instructions respectively. These are single diagnostics.
The following alternating uninstrumented pairs started with the default.

| Path | Launch through PNG write in ms | Median |
| --- | --- | ---: |
| Forced draws | 1621, 1437, 1184, 1188, 1185, 1147, 1409, 1561, 1542, 1386, 1402, 1247 | 1394 |
| Skip empty clips | 1527, 1263, 1192, 1192, 1199, 1180, 1290, 1405, 1399, 1309, 1288, 1184 | 1275.5 |

Skipping empty clips won eight pairs at load 12.31–13.49 and reduced
the observed median by 8.5%. The variation and four losses make the
size of any repeatable gain uncertain. The same guarded chat driver
with `--pairs 7 --require-commit 474ef380d` then ran at load 11.73–12.23.

| First | Vox ms | Chrome 159.0.8154.6 ms |
| --- | ---: | ---: |
| Vox | 1102 | 1099 |
| Chrome | 1463 | 828 |
| Vox | 1240 | 816 |
| Chrome | 1572 | 926 |
| Vox | 1387 | 847 |
| Chrome | 1491 | 765 |
| Vox | 1494 | 917 |
| Median | 1463 | 847 |

Chrome won every pair with three distinct PNG hashes. Both browser
cohorts reported 723 stylesheets and 20 message bodies in every Chrome
capture. All 33 additional Vox document crops matched the Vox reference.
All captures, drivers and guards exited zero. Concurrent font and LibJS
changes between builds prevent attributing the difference between browser
cohorts to the clip check. The static chat measures neither live Discord
nor ad and tracker filtering.

## Concurrent local stylesheet reads, 2026-12-14

Three 1 ms samples of the previous parallel executable
(`bb77fc4f228d9cdedc60328922492674e463bb9fb12fb117f4ebaf4b8b4d65da`)
showed repeated local file opens in stylesheet synchronization. All
three document crops matched the prior Vox reference. Commit `a30f86e6d`
tries up to three workers for batches of 96–384 local links in file
documents on macOS preallocation builds. Workers read regular files
up to 64 KiB at stat time. The main thread rechecks link policy each
pass, handles larger files and failed reads, copies results out of
worker storage and installs sheets in document order.

The guarded preallocation tests for `css/local_stylesheet_reads_test.v`
passed with arena poisoning and separately with serial reads. Tests
cover missing, empty and larger files, link type, order and live file
changes. The guarded `link_media_mutation` and `remote_link_style_sheet`
suites passed with arena poisoning. A production attempt stopped when
the frozen input `platform/js_heap_gc.c` changed. The shared worker
retried before timing.

The production parallel C build at verified dirty HEAD `a30f86e6d`
had executable SHA-256
`067fc7b554a12cb9e4f356b35dc06671c3649ebec887237d77ebf56c2acc9fcb`
and build inputs
`0f025ed13b7e33a4c552d172ef0ede356b7229fbe731a3eac0f58c3836d30fbe`.
Chrome, native library and fixture hashes matched the prior run.
Separate captures with `VOX_TRACE_LOCAL_SHEET_READS=1` recorded
10,814,830,303 instructions through encoding in the serial control
(`VOX_SERIAL_LOCAL_SHEET_READS=1`) and 10,948,721,428 by default.
The default made three passes over 722 links, copying 383 of 384 and
337 of 338 responses from the workers per pass. The other two reads
per pass stayed on the main thread.

The first 12 uninstrumented alternating pairs started with workers
enabled at load 9.70–10.20 on 18 logical CPUs. Times are launch through
PNG write in milliseconds.

| Path | Times in pair order | Median |
| --- | --- | ---: |
| Serial | 1212, 1125, 1051, 1121, 1337, 1166, 1210, 1098, 1228, 1311, 1272, 1227 | 1211 |
| Workers | 1215, 964, 856, 1302, 1491, 1117, 1115, 1065, 1091, 1282, 1354, 1264 | 1166 |

Workers won seven pairs. The guarded `tools/measure_discord_chat.py`
run with `--pairs 7 --require-commit a30f86e6d` followed at load
11.12–11.41. The same static 1280×800 1× workload used disabled
author scripts, fresh profiles and browser caches, retained OS caches
and an unavailable loopback SOCKS endpoint.

| First | Vox ms | Chrome 159.0.8154.6 ms |
| --- | ---: | ---: |
| Vox | 1360 | 1287 |
| Chrome | 1384 | 1000 |
| Vox | 1292 | 845 |
| Chrome | 1224 | 882 |
| Vox | 1153 | 744 |
| Chrome | 1261 | 846 |
| Vox | 1345 | 965 |
| Median | 1292 | 882 |

Chrome won all seven pairs and reported 723 sheets and 20 message
bodies each time, with three distinct PNG hashes.

A second alternating batch began with serial reads at load 10.90–14.24.
The executable, libraries and fixture were unchanged.

| Path | Times in pair order | Median |
| --- | --- | ---: |
| Serial | 1129, 1256, 1356, 969, 1205, 2094, 1874, 1742, 1961, 1636, 1603, 1564 | 1583.5 |
| Workers | 1067, 1119, 1145, 1037, 2210, 1786, 1685, 1728, 1811, 1749, 1576, 1560 | 1630.5 |

Workers won nine pairs despite the higher second-batch median. Across
24 pairs, the median paired saving was 31 ms and the mean was 6.6 ms.
The largest regression was 1005 ms. Host contention and variation leave
the size of the benefit uncertain. All 57 candidate document crops
matched the Vox reference. Captures, drivers and guards exited zero.
This test does not establish cross-browser pixel equality or live
Discord performance.

## Local stylesheet reads during initial geometry, 2026-12-14

Font selection, image discovery and geometry each prepare style inputs.
Commit `869b4dcbe` shares successful local link responses within a
synchronous first layout when the embedder disabled scripting for a
file document. Each pass still checks link policy, owner identity and
resolved URL and synchronizes media. Missing responses are retried.
A file edited during this scope can keep its original bytes until the
next layout. The scope ends even on an early return to the event loop.
The control uses `VOX_REREAD_INITIAL_SHEETS=1` in the same binary.

Guarded tests passed with the staged V compiler, `-memory-limit 10G
-enable-globals -prealloc -gc none -d vox_js_heap -cc clang` and
`VOX_ARENA_POISON=1`. They covered `css/local_stylesheet_reads_test.v`,
`css/link_media_mutation_test.v`, `css/remote_link_style_sheet_test.v`
and `layout/initial_style_reuse_test.v`.

The worker superseded an earlier build after a source change. The measured
parallel C build at verified dirty HEAD `8915a7bfb` had executable SHA-256
`9bed0fa3dcd2e9eb598fe2fe43d68583cc5ccd42eb27432d987db8f9a0ec952e`
and build inputs
`ed5b1edee53b4f0fc7d5d2fd67e2a4c6912b3e857647f6d95a13a802606ce54d`.
Chrome, native library and saved chat hashes matched the preceding run.

With `VOX_TRACE_LOCAL_SHEET_READS=1`, the control read all 722 links
three times. The default read them twice and reused 722 responses once.
Instructions through PNG encoding were 10,942,264,647 and 10,601,318,664
respectively. These single diagnostics were excluded from timing.

The first 12 uninstrumented pairs alternated order starting with reuse
enabled at load 8.66–9.72 on 18 logical CPUs. Times cover launch through
PNG write in milliseconds.

| Path | Times in pair order | Median |
| --- | --- | ---: |
| Reread | 1090, 1074, 1064, 1126, 1076, 1169, 1243, 1343, 1228, 1229, 1109, 1231 | 1147.5 |
| Reuse | 1037, 945, 1029, 1130, 982, 1229, 1210, 1173, 1147, 1167, 1057, 1079 | 1104.5 |

Reuse won ten pairs. The guarded `tools/measure_discord_chat.py` run
with `--pairs 7 --require-commit 869b4dcbe` followed at load 9.15–9.46.
The static saved chat used disabled author scripts, fresh private profiles
and caches, retained OS caches, unavailable loopback SOCKS and a
1280×800 viewport at 1× scale.

| First | Vox ms | Chrome 159.0.8154.6 ms |
| --- | ---: | ---: |
| Vox | 1068 | 1137 |
| Chrome | 1078 | 747 |
| Vox | 1096 | 737 |
| Chrome | 1038 | 738 |
| Vox | 1108 | 794 |
| Chrome | 1059 | 706 |
| Vox | 1047 | 925 |
| Median | 1068 | 747 |

Chrome won six pairs with three distinct screenshot hashes, 723 sheets
and 20 message bodies in each capture. The same executable and fixture
then ran another 12 alternating pairs starting with rereads at load
10.92–12.75.

| Path | Times in pair order | Median |
| --- | --- | ---: |
| Reread | 1139, 898, 1077, 1080, 1101, 1191, 1103, 1008, 1132, 778, 868, 1028 | 1078.5 |
| Reuse | 1068, 877, 1030, 1078, 1146, 1309, 1125, 978, 1204, 966, 1015, 1122 | 1073 |

Reuse won only five pairs in the second batch. Across both batches
it won 15 of 24 pairs, saving a median 31.5 ms and mean 11.75 ms per
pair, with a worst regression of 188 ms. The reduction in file reads
was clear, but elapsed gains varied. All 57 Vox crops matched the
previous Vox reference. The browser, driver and guard exits were zero.
This comparison does not validate live Discord or filtering.

## Lazy relational selector caches at scope boundaries, 2026-12-14

Three guarded 1 ms samples of the preceding parallel executable
`9bed0fa3dcd2e9eb598fe2fe43d68583cc5ccd42eb27432d987db8f9a0ec952e`
showed map allocations while walking candidate ancestors for CSS
`@scope`. All three document crops matched the previous Vox reference.
Commit `73b19153e` starts each boundary check without a `:has()` result
cache. The existing matcher initializes its four maps if it encounters
a relational selector. The ordinary style pass keeps its shared cache.

The guarded `css/css_scope_matching_test.v`, `css/css_scope_invalidation_test.v`
and `css/has_result_cache_test.v` passed under the staged compiler with
`-memory-limit 10G -enable-globals -prealloc -gc none -d vox_js_heap -cc clang`
and arena poisoning. The scope matching suite also passed with the eager
control. A new regression changes the target's classes to exercise both
a relational scope root and a relational scope limit.

The production parallel C build at verified dirty HEAD `0f3b79fe3` had
executable SHA-256
`67523ea2d547956d031f12b314391f59974f003210c58828a42d64ce568b9450`
and build inputs
`695388169d7fc8f527b8cc85c585cbeb3b43da42e796d7bc34049c07dc852b09`.
Chrome, native library and fixture hashes were unchanged. A separate
`VOX_TRACE_SCOPE_HAS_CACHE=1` capture reported 77,420 candidate checks
and zero allocated boundary caches. Four profiles without that trace
compared the same executable with `VOX_EAGER_SCOPE_HAS_CACHE=1` and
the lazy default.

| Path in run order | Recursive style instructions | Instructions through PNG encoding |
| --- | ---: | ---: |
| Eager | 2,688,863,584 | 10,684,464,045 |
| Lazy | 2,494,830,389 | 10,530,342,433 |
| Lazy | 2,492,934,842 | 10,364,750,637 |
| Eager | 2,705,295,376 | 10,612,455,695 |

Mean instructions decreased 7.53% in recursive style updates and 1.89%
through encoding. These diagnostics were excluded from timing.

The first 12 uninstrumented pairs started with eager allocation and
alternated order. One-minute load was 8.19–9.74 on 18 logical CPUs.
Times cover launch through PNG write in milliseconds.

| Path | Times in pair order | Median |
| --- | --- | ---: |
| Eager | 1193, 1011, 860, 1004, 978, 845, 876, 1042, 1062, 1078, 1248, 1057 | 1026.5 |
| Lazy | 1195, 1165, 881, 893, 873, 913, 893, 848, 1033, 1063, 1131, 1037 | 973 |

Lazy allocation won seven pairs. The guarded `tools/measure_discord_chat.py`
run with `--pairs 7 --require-commit 73b19153e` followed at load
9.40–10.57. The static saved chat used disabled author scripts, fresh
profiles and browser caches, retained OS caches, unavailable loopback
SOCKS and a 1280×800 viewport at 1× scale.

| First | Vox ms | Chrome 159.0.8154.6 ms |
| --- | ---: | ---: |
| Vox | 874 | 961 |
| Chrome | 1014 | 700 |
| Vox | 875 | 723 |
| Chrome | 1054 | 750 |
| Vox | 1052 | 734 |
| Chrome | 1066 | 719 |
| Vox | 966 | 755 |
| Median | 1014 | 734 |

Chrome won six pairs, with 723 sheets and 20 message bodies each time
and three distinct screenshot hashes. A second batch with identical
inputs started with lazy allocation at load 8.63–10.68.

| Path | Times in pair order | Median |
| --- | --- | ---: |
| Eager | 940, 921, 893, 981, 754, 771, 791, 852, 723, 710, 706, 702 | 781 |
| Lazy | 876, 1038, 1043, 1188, 944, 813, 772, 829, 766, 693, 694, 725 | 821 |

Lazy allocation won five pairs here and 12 of 24 overall. Across both
batches the median paired saving was 5 ms, but mean time increased
12.83 ms and the largest regression was 207 ms. The change removes
unused allocations and reduced profiled instructions. There is no
consistent wall-time gain. All 60 candidate crops matched the prior
Vox reference. Captures, drivers and guards exited zero. This workload
does not establish live Discord performance or filtering effectiveness.

## Rejecting absent class roots, 2026-12-14

The saved stylesheets contain a single `@scope` root selector consisting
of one class. The previous diagnostic recorded 77,420 ancestor checks.
Commit `e05b835b7` consults the existing document class history before
walking ancestors for a single positive class outside shadow matching.
Only definite absence can reject the scope. Once the document has seen
the class or the bounded history fills, ordinary matching applies.
Compound and relational selectors retain their normal dependency checks.

Guarded tests passed under the staged compiler with
`-memory-limit 10G -enable-globals -prealloc -gc none -d vox_js_heap -cc clang`
and arena poisoning for `css/css_scope_matching_test.v`,
`css/css_scope_invalidation_test.v` and
`css/document_class_absence_query_test.v`. The matching suite also
passed with `VOX_RETAIN_SCOPE_CLASS_WALK=1`. It covers class addition,
removal, case folding and fallback for more complex selectors.

After the worker superseded an earlier build with changed inputs, the
measured parallel C build at verified dirty HEAD `fce99898d` had
executable SHA-256
`2c63266a2d370fdc29c8e30ae569a2c25231d9e881e46ef17b9cfa15fdb49a7a`
and build inputs
`79f3d1412b1eb97102edb634dbe333e640a3ccb47fca2dd3a07f1def3f68e7fb`.
The Chrome, native library and fixture hashes matched the previous
comparison. Same-binary profiles without per-candidate logging recorded
the following counts.

| Path in run order | Recursive style instructions | Instructions through PNG encoding |
| --- | ---: | ---: |
| Full walk | 2,507,417,383 | 10,475,073,699 |
| Class check | 2,432,969,157 | 10,367,672,105 |
| Class check | 2,446,265,872 | 10,396,942,161 |
| Full walk | 2,503,001,590 | 10,407,486,423 |

Mean counts decreased 2.62% in recursive style updates and 0.56%
through encoding. Diagnostics were separate from elapsed time trials.

Separate captures with `VOX_TRACE_SCOPE_CLASS_WALK=1` and
`VOX_TRACE_SCOPE_HAS_CACHE=1` confirmed 77,420 ancestor checks in the
control. The class check rejected 3,186 whole searches and left 1,845
individual candidate checks. The first 12 uninstrumented pairs alternated
order starting with full walks. Load was 12.01–13.60 on 18 logical CPUs.
Times are launch through PNG write in milliseconds.

| Path | Times in pair order | Median |
| --- | --- | ---: |
| Full walk | 1116, 1087, 1195, 1119, 1207, 1387, 1287, 1340, 1595, 1201, 1332, 1258 | 1232.5 |
| Class check | 1046, 1039, 1326, 1174, 1229, 1289, 1266, 1207, 1351, 1231, 1381, 1358 | 1248.5 |

Each path won six pairs. The guarded `tools/measure_discord_chat.py`
run with `--pairs 7 --require-commit e05b835b7` followed at load
11.53–12.22. The static saved chat used disabled author scripts,
fresh profiles and browser caches, retained OS caches, unavailable
loopback SOCKS and a 1280×800 viewport at 1× scale.

| First | Vox ms | Chrome 159.0.8154.6 ms |
| --- | ---: | ---: |
| Vox | 1208 | 1267 |
| Chrome | 1285 | 858 |
| Vox | 1256 | 845 |
| Chrome | 1322 | 923 |
| Vox | 1332 | 916 |
| Chrome | 1208 | 860 |
| Vox | 1231 | 735 |
| Median | 1256 | 860 |

Chrome won six pairs, with 723 sheets and 20 message bodies in every
capture and three distinct PNG hashes. A second batch of alternating
same-binary pairs started with the class check at load 10.18–11.13.

| Path | Times in pair order | Median |
| --- | --- | ---: |
| Full walk | 1175, 1143, 1185, 1351, 1319, 1242, 1218, 1115, 958, 1031, 1052, 1115 | 1159 |
| Class check | 1101, 1167, 1144, 1235, 1181, 1113, 1093, 1053, 901, 822, 861, 1112 | 1106.5 |

The class check won 11 pairs here and 17 of 24 overall. The median
paired saving was 59.5 ms and the mean was 56.17 ms, with a largest
regression of 131 ms. The batches differed substantially, so the
elapsed gain remains uncertain. All 61 Vox crops matched the previous
Vox reference. Browser, driver and guard exits were zero. These results
do not establish live Discord performance or filtering effectiveness.

## Selection ancestor filtering, 2026-12-14

A diagnostic on dirty parallel build `fce99898d` recorded 11,913 style
construction attempts and 3,142 property computations. During top-down
style updates, `82ae2e6b1` reuses the populated ancestor filter to skip
`::selection` candidates whose required ancestors are absent. Unseeded
and shadow contexts keep the existing check.

Guarded preallocation tests with `-gc none -d vox_js_heap` passed for
pseudo recomputation, highlight inheritance and pseudo subject indexing.
The initial regression failed on both paths after directly appending
a stylesheet. The test now requests a full update for that insertion.
Class addition and removal pass incrementally (`0ae7137b8`).

The dirty parallel production receipt at `82ae2e6b1` pinned executable
`04d9f7b8b37677f859f19ffa06f15852bd93d79fbcf56ea0c57f51e1b17e2e42`
and build inputs
`f879cc88c60645092bdc9b004917fc1b0538ed4abe25506b5b88afbcb0d5c2ca`.
Library, fixture and Chrome hashes matched the saved chat table above.
The trace counted 2,867 skips. Four separate instrumented launches
used `VOX_RETAIN_SELECTION_ANCESTOR_WALK=1` for controls.

| Path in order | Recursive style instructions | Through capture encoding |
| --- | ---: | ---: |
| Control | 2436294267 | 10353979187 |
| Filter | 2424580888 | 10270730871 |
| Filter | 2424970591 | 10284478620 |
| Control | 2430929498 | 10313219098 |

The guarded runs used the same offline saved chat, disabled author scripts,
unavailable loopback SOCKS, fresh profiles and browser caches, retained OS
caches and 1280×800 document at 1×. Times span fresh launch through PNG
modification, including Vox chrome. Same-binary pairs alternated order,
starting with control in batch one and filter in batch two. Between batches,
`tools/measure_discord_chat.py` ran `--pairs 7 --require-commit 82ae2e6b1`
starting with Vox. All times below are uninstrumented milliseconds.

| Batch | Times in pair order | Median |
| --- | --- | ---: |
| Control 1 | 1062, 854, 972, 1397, 1196, 1169, 1101, 969, 980, 1064, 1194, 1117 | 1082.5 |
| Filter 1 | 1074, 927, 1131, 1291, 1156, 1057, 1075, 1074, 995, 1002, 1179, 1170 | 1074.5 |
| Vox | 1085, 1096, 988, 1143, 1179, 1368, 1213 | 1143 |
| Chrome 159.0.8154.6 | 1152, 780, 694, 803, 905, 874, 812 | 812 |
| Control 2 | 1809, 1796, 1865, 1550, 1555, 1786, 1771, 1901, 1389, 1148, 1038, 1046 | 1663 |
| Filter 2 | 1309, 1585, 1728, 1846, 1619, 1647, 1701, 1819, 1662, 955, 829, 1169 | 1633 |

On 18 CPUs, one-minute loads were 8.99–9.56, 8.99–9.14 and 9.75–16.71
respectively. The filter won 6 then 8 pairs. Median paired saving was
33 ms, mean 30.375 ms and worst regression 296 ms. The load shift and
first batch's 4.67 ms mean regression make elapsed gains uncertain.
Recursive style instructions fell about 0.36% on average.

Chrome won six pairs and recorded 723 sheets and 20 message bodies
each time, with three distinct PNGs. All 61 Vox document crops matched
the prior Vox reference. All benchmark browser, driver and guard exits
were zero. These static results leave live performance and ad blocking
unverified.

## Inherited font metrics, 2026-12-14

A 1 ms sample of the previous parallel build (`04d9f7b8b376` above)
showed repeated font metric work in property context construction.
One of six diagnostic launches produced a usable sample. The new
path (`a7e355b29`) retrieves inherited metrics and their viewport
dependency together and skips constructing a parent length context
whose metrics, query cache and subject were overwritten.

The staged compiler with `-memory-limit 10G -enable-globals -prealloc
-gc none -d vox_js_heap -cc clang` and arena poisoning passed
`computation_context_on_demand` on both paths, `length_resolution`
and `scalar_font_computation`. A preliminary test that wrote into an
already published style faulted on both paths (138). The regression
instead uses a viewport-relative font size and checks the computed
metrics of a child and its pseudo-element.

The dirty parallel production build at `a7e355b29` pinned executable
`acf3f30705e5b4daea1407da4ccd36e68cf09cfb04e232c55a0ba5d0afb23847`
and inputs
`1dc347a01ab356bc1bddfc1b7585e0be908de0ba4580ae902e7af8ec1af46258`.
The trace recorded 1,274 direct parent metric lookups. The same-binary
control (`VOX_RETAIN_FONT_PARENT_CONTEXT=1`) restores parent context
construction. Both paths share the consolidated inheritance lookup.
Four instrumented captures followed the trace.

| Path in order | Recursive style instructions | Through capture encoding |
| --- | ---: | ---: |
| Control | 2416707818 | 10393644896 |
| Direct | 2432022775 | 10238605684 |
| Direct | 2418754295 | 10239983623 |
| Control | 2420032510 | 10361952376 |

Recursive style costs overlapped. The lower through-encoding counts
cannot be attributed to faster style computation alone.

Guarded calls to `tools/measure_discord_chat.py`'s capture helper used
the same saved files, library and Chrome hashes above, disabled author
scripts, fresh profiles and browser caches, retained OS caches, offline
loopback SOCKS and a 1280×800 viewport at 1×. Uninstrumented launch
through PNG modification times include Vox chrome. Launch order
alternated starting with control, then with Vox for the browser pairs.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| Control | 927, 1108, 1017, 1183, 1199, 1071, 1011, 1181, 1158, 957, 995, 1027 | 1049 |
| Direct | 1060, 1151, 896, 998, 1130, 1039, 983, 1110, 1032, 965, 1155, 1071 | 1049.5 |
| Vox | 975, 1075, 1034, 1044, 1045, 1358, 1244 | 1045 |
| Chrome 159.0.8154.6 | 1107, 830, 827, 702, 877, 956, 972 | 877 |

On 18 CPUs, one-minute load ranged from 10.99 to 12.77 for controls
and 10.75 to 11.65 for browser comparisons. Direct lookup won seven
of twelve pairs with a median paired saving of 30 ms, mean 20.33 ms
and worst regression of 160 ms. The nearly identical batch medians
leave elapsed improvement unresolved. Chrome won six pairs with 723
sheets and 20 message bodies each time and three distinct PNGs.
All 42 Vox document crops matched the reference. Benchmark browser,
driver and guard exits were zero. This measures the static export only.

## Reusing the compiled declaration index, 2026-12-14

The previous parallel build (`acf3f30705e5` above) wrote 71 compiled
stylesheets per fresh profile. A diagnostic with `VOX_CSS_CACHE=0`
recorded 9943803490 and 10026286569 instructions through PNG encoding,
versus 10341691028 and 10247341603 with caching. Four uninstrumented
pairs took 1303, 1203, 1140, 1136 ms disabled and 1484, 1274, 1494,
1382 ms enabled. That switch removes persistent caching and was only
used to locate work.

Commit `f5f770fcb` uses the declaration table already built for the
cache file to resolve rule references. It checks source equality on
hash matches and keeps a separate map for blocks absent from the table.
The guarded `css/compiled_stylesheet_test.v` suite passed with arena
poisoning in default, original-map and read-only mapping configurations
using the staged compiler with `-memory-limit 10G -enable-globals
-prealloc -gc none -d vox_js_heap -cc clang`. Coverage includes forced
collisions, probe wraparound and repeated unindexed blocks.

Two shared builds were superseded. The published dirty parallel build
at `fc83bf6b3` had executable SHA-256
`a7c1068581b9a35ccb5b94dbc3be55e02f590d3cb050c7c7402a711912182414`
and build inputs
`17b93a22e0025c4daa0abf409dc72478bcaa6f71e690f66f06310ae4b40ff928`.
Library, Chrome and saved chat hashes matched the earlier table.
A separate trace reported 9,442 rule source hits. Four instrumented
captures with thread stage diagnostics followed, using
`VOX_RETAIN_COMPILED_SOURCE_MAP=1` for controls.

| Path in order | Encoding thread instructions, 71 sheets | Process through PNG encoding |
| --- | ---: | ---: |
| Control | 120544687 | 14391781549 |
| Index | 112409053 | 14442664256 |
| Index | 112623256 | 14436404651 |
| Control | 120579837 | 14424975335 |

Encoding averaged 6.67% fewer instructions. Both process totals were
higher with the index. The guarded capture helper from
`tools/measure_discord_chat.py` measured uninstrumented fresh launch
through PNG modification on the static chat with scripts disabled,
unavailable loopback SOCKS, fresh profiles and browser caches, retained
OS caches and 1280×800 document at 1×. Launch order alternated starting
with control, then Vox for the browser pairs.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| Control | 926, 907, 1155, 1177, 1212, 1094, 1076, 1057, 1037, 1099, 1016, 1098 | 1085 |
| Index | 921, 818, 1280, 1233, 1195, 1133, 1164, 1200, 950, 1070, 1036, 982 | 1101.5 |
| Vox | 1074, 1182, 988, 1227, 1224, 1115, 1153 | 1153 |
| Chrome 159.0.8154.6 | 1055, 821, 682, 766, 740, 733, 818 | 766 |
| Control, second batch | 1185, 833, 934, 1010, 1003, 1147, 854, 903, 849, 1004, 1217, 1000 | 1001.5 |
| Index, second batch | 1253, 840, 938, 899, 997, 1151, 1027, 950, 855, 1012, 1165, 849 | 973.5 |

The second batch started with the index. One-minute loads on 18 CPUs
were 10.85–11.71, 10.73–11.71 and 10.50–11.21 respectively. The index
won 10 of 24 pairs, with a median paired slowdown of 5 ms, mean
slowdown of 5.21 ms and worst regression of 173 ms. This establishes
no overall launch gain. Chrome won seven pairs with 723 sheets and
20 message bodies in every capture and four distinct PNG hashes.
The 71 cache files matched byte for byte across all 60 Vox launches
on this build. All 73 Vox document crops including diagnostics matched
the previous Vox reference. Benchmark browser, driver and guard exits
were zero. Live Discord and blocking were outside this measurement.

## Reserving the equal-text validation index, 2026-12-14

On the parallel production build `a7c1068581b9` above, three diagnostic
captures showed about 210, 219 and 356 ms of document layout by log
receipt time. These intervals include instrumentation and scheduling.
The first wrapper exited 1 before launch due to reversed pipe arguments.
Four 1 ms samples included the walk that records text, style and DOM
identity for future equal-text replacements.

Commit `a041edecd` reserves a new validation vector from the root's
current preorder range, including text. Existing buffers keep their
capacity. Copied nodes and invalidated ranges fall back to normal growth.
The original byte-count test reported 0 for both paths with the collected
heap enabled and failed on both. Arena-only preallocation passed. The
byte-count fixture now uses transient document storage so the allocator
being measured owns the vector. Snapshot and relayout tests retain
normal document ownership.

The guarded `layout/native_equal_text_cache_storage_test.v` passed with
arena poisoning on both paths using the staged compiler with
`-memory-limit 10G -enable-globals -prealloc -gc none -d vox_js_heap -cc clang`.
Over 16 discarded indexes of 1,286 inputs each, arena growth fell from
6,295,545 to 1,979,372 bytes. Refills using existing storage grew by
zero on both paths. These counts measure the test arena only.

The dirty parallel production receipt at `a041edecd` recorded executable
`4950fd30afdea9d7efe126759a0955618133113538c8ce3f115aba77bc51a3bb`
and inputs
`873fcdef53f05e67401efb653a74d8c427c8f353a49e8afc62dfc2d357278361`.
Chrome, library and chat hashes matched the previous table. The trace
reported one reservation for 2,776 nodes. Four separate profiles used
`VOX_RETAIN_EQUAL_TEXT_GROWTH=1` for controls. The layout marker covers
all update calls including early returns and nested calls. Of 59 calls,
the largest accounted for about 95% of summed inclusive instructions.

| Path in order | Largest layout interval | Through PNG encoding |
| --- | ---: | ---: |
| Control | 1648569996 | 10262904840 |
| Reserve | 1647764185 | 10370761612 |
| Reserve | 1655555594 | 10349257905 |
| Control | 1626751826 | 10335165337 |

Guarded uninstrumented runs used the capture helper in
`tools/measure_discord_chat.py`, fresh launch to PNG modification,
fresh profiles and browser caches, retained OS caches, disabled author
scripts, unavailable loopback SOCKS and a 1280×800 document at 1×.
Order alternated starting with control, then Vox for browser pairs.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| Control | 1205, 1226, 1288, 961, 858, 973, 1116, 1028, 1018, 1183, 1234, 1243 | 1149.5 |
| Reserve | 1050, 1135, 1196, 1094, 926, 959, 1195, 1105, 1108, 1208, 1187, 1225 | 1121.5 |
| Vox | 1248, 1216, 1179, 1077, 1147, 1165, 1155 | 1165 |
| Chrome 159.0.8154.6 | 1403, 857, 823, 797, 927, 1046, 880 | 880 |

On 18 CPUs, one-minute loads were 10.95–11.43 and 10.97–11.50.
Reservation won six of twelve pairs with a median paired slowdown of
5.5 ms, mean slowdown of 4.58 ms and worst regression of 133 ms.
The allocation reduction did not produce a consistent launch gain.
Chrome won six pairs with 723 sheets and 20 message bodies per capture
and three distinct PNGs. All 43 Vox crops matched the prior reference.
Benchmark browser, driver and guard exits were zero. This comparison
covers only the static export.

## Flex and grid measurement inputs, 2026-12-14

A guarded diagnostic on `4950fd30afde` above showed both rejected
and reused measurements during initial layout. Commit `2e25eb8fc`
retains the collector's private vector in its existing measurement
arena and copies borrowed text and image data into that vector.
Rejected measurements no longer reserve a second unused buffer.

The parallel production build at dirty HEAD `640a8cc85` had executable
`37ac9e859e5d9e588124c1e3919efaddaba12d5677457be895957f86b8f81d72`
and build inputs
`d7c15430fef6b08e0d5a101048927e09eaaae0a3a08ee503ca451a2e5ab2d8b7`.
Chrome, fixture and library hashes matched the earlier table. The
trace recorded 239 accepted vectors with 2,014 entries and 182
rejections with 1,793 entries collected. Four vectors were empty. The other 417 avoid requests for
639,576 bytes of duplicate vector capacity, excluding allocator overhead.
Four instrumented captures used `VOX_COPY_MEASUREMENT_INPUTS=1`
as the same-binary control.

| Path in order | Largest absolute positioning interval | Through PNG encoding |
| --- | ---: | ---: |
| Control | 824173275 | 10278418354 |
| Reuse | 823989305 | 10190866638 |
| Reuse | 823628093 | 10335987798 |
| Control | 825629153 | 10260317695 |

The guarded capture helper from `tools/measure_discord_chat.py` measured
fresh launch through PNG modification using disabled author scripts,
unavailable loopback SOCKS, empty profiles and browser caches, retained
OS caches and 1280×800 document at 1×. Uninstrumented pairs alternated
starting with control then Vox. Focused test compilations overlapped
these runs on the shared 18-CPU host.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| Control | 1072, 1259, 1092, 1234, 1188, 1086, 910, 1056, 1080, 1029, 1196, 977 | 1083 |
| Reuse | 1089, 1299, 992, 1068, 1171, 1091, 875, 1064, 924, 1019, 1145, 1067 | 1067.5 |
| Vox | 980, 906, 1004, 962, 766, 835, 745 | 906 |
| Chrome 159.0.8154.6 | 946, 636, 781, 759, 563, 699, 550 | 699 |

One-minute loads were 9.84–11.04 and 10.48–11.80. Reuse won seven
pairs with median paired saving 13.5 ms, mean 31.25 ms and worst
regression 90 ms. Contention and overlapping process instruction counts
leave the elapsed effect uncertain. Chrome won all seven pairs with
723 sheets and 20 message bodies every time and three distinct PNGs.
All 37 Vox document crops matched the previous Vox reference. Benchmark
browser, driver and guard exits were zero. This measures the static export.

Guarded preallocation tests used the staged compiler with
`-memory-limit 10G -enable-globals -prealloc -gc none -d vox_js_heap -cc clang`
and arena poisoning. Image measurement and flex/grid storage passed.
The original flex and grid suites faulted on both paths (138). The
tests edited immutable document SVG data, retained a probe after an
assertion failure, accessed retired snapshots and misidentified equal
inline geometry as replay. Intermediate checks also exposed a stale
expectation for non-percentage tracks and one compiler error during
a concurrent lexer edit. A tentative change to teardown order was
reverted. With test corrections in `f62ee2386`, both layout suites
and the image suite passed on both paths, retaining the comparisons
against uncached geometry after pool release.

## Partial border tile transfers, 2026-12-14

Three guarded leaf timing diagnostics on parallel build
`a5e615fc4ac9a586f17d6506bbf1ef8af3387ebc3938ca0f33b75655fdeb5c38`
recorded 17,049, 17,067 and 16,691 µs for the same partial rounded
border. Replay covered 607 steps in 210,454, 210,882 and 211,169 µs.
Three 1 ms samples showed GPU readbacks during painting. A geometry
trace placed the 307×772 raster on four 1280×256 compositor tiles.

Commit `00662f419` keeps the GPU surface and sample positions unchanged.
In the straight middle of a left border with no right side, the inner
and outer right edges coincide on a pixel boundary. Only the strip
near the left edge needs backdrop upload and readback. Corner tiles,
fractional placement, filters and unsupported transforms retain the
full transfer.

The guarded `ggshape/leaf_region_darwin_test.v` passed with the staged
preallocation compiler, `-memory-limit 10G -enable-globals -prealloc
-gc none -cc clang`, staged GG modules, arena poisoning and linker
flags `-Wl,-U,_vox_document_capture_host,-U,_vox_run_document_canvas`
on both paths. The first 2× test expected the optimization at a
fractional local coordinate and failed. The corrected case uses an
integral coordinate and separately checks fractional fallback. GPU
checks compare whole-surface and region pixels including row padding
at 1× and 2× with and without multisampling.

Two builds were superseded before publication. The dirty parallel
production receipt at `03b227307` pinned executable
`5a10cba16ca2ac851789c441530f8776e8f4e01c589f0c7a2a86a6e988b8ad3b`
and build inputs
`d68e400a063ee21e948c2e5e455cfc3407d36a161b1401f0a20eaf90bca52b11`.
The library, fixture and Chrome hashes matched the prior table.
A separate trace showed 307×210, 16×256, 16×256 and 307×56
transfers, saving 148,992 pixels in each direction. Four leaf timing
captures followed with `VOX_RETAIN_FULL_BORDER_TRANSFERS=1` for controls.

| Path in order | Partial border µs | Replay µs |
| --- | ---: | ---: |
| Full | 14022 | 182604 |
| Narrow | 12449 | 165287 |
| Narrow | 13319 | 167869 |
| Full | 13206 | 158198 |

Guarded calls to the capture helper in `tools/measure_discord_chat.py`
timed fresh launch through PNG modification with author scripts disabled,
unavailable loopback SOCKS, fresh profiles and browser caches, OS caches
retained and 1280×800 document at 1×. Uninstrumented pairs alternated
launch order, starting with full transfers and then with Vox.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| Full | 1069, 1291, 1167, 1028, 943, 1020, 1123, 1060, 1182, 889, 979, 1053 | 1056.5 |
| Narrow | 1193, 1211, 1062, 1015, 983, 975, 1036, 955, 1171, 1022, 990, 1111 | 1029 |
| Vox | 1046, 1118, 1071, 1034, 954, 1413, 1280 | 1071 |
| Chrome 159.0.8154.6 | 1145, 836, 696, 830, 779, 1051, 864 | 836 |

On 18 CPUs one-minute load ranged from 9.58 to 11.52 and 11.16 to
11.95 respectively. Narrow transfers won seven pairs with median
paired saving 12 ms, mean 6.67 ms and worst regression 133 ms.
The overlap leaves the overall timing gain uncertain. Chrome won
six pairs with 723 sheets and 20 message bodies each time and two
distinct PNGs. All 43 Vox document crops matched the prior reference.
Browser, benchmark and guard exits were zero. The comparison covers
only the static export.

## Trimming SVG mask fills, 2026-12-14

Three traces on the preceding partial border build showed 17 mask path
rasters 1265 pixels wide. Commit `4a82835e0` bounds large axis-aligned
fills by their endpoints and Bézier control points, keeping the device
origin fixed. The guarded GG mask path test passed with the staged
preallocation compiler, arena poisoning and optional hook linker flags
above. Both native mask suites passed with `-Wno-unused-function`,
including fallback and fractional coverage checks. A reused guard report
name prevented one test launch. The rerun used a fresh name.

The parallel C production build at verified dirty HEAD `578f145d5` had
executable SHA-256
`ea400d4dbb4e4ce1c798fb4f778c99ea0453dc3e06a9c586e6fdddf1c40e5c9e`
and build inputs
`2eb05ea0b168fbdb1452e15454c038d6ee21fd0fcf79a68f9cba63530323c785`.
Library, Chrome and fixture hashes remained unchanged. Two preceding
builds were superseded. Five separate captures with `VOX_MASK_PATH_TRACE=1`
and `VOX_LEAF_TIMING_DIAGNOSTICS=1` showed 29 rasters covering 8,885,785
pixels and 14 hits with `VOX_FULL_MASK_FILL=1` versus 15 rasters covering
619,850 pixels and 28 hits by default. One 1265×480 raster remained.
Replay took 174135 and 144490 µs for full staging and 147252, 142225
and 136650 µs for trimmed staging.

Guarded uninstrumented runs used the capture helper in
`tools/measure_discord_chat.py` with input checks around every launch.
The static local export used fresh profiles and browser caches, retained
OS caches, unavailable loopback SOCKS, disabled scripts and a 1280×800
document at 1×. Times cover launch through PNG modification. Pairs
alternated order starting with full staging and then Vox.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| Full | 1131, 1017, 1000, 1111, 922, 1068, 1078, 962, 1073, 902, 1022, 1139 | 1045 |
| Trimmed | 1110, 986, 1056, 1227, 777, 936, 1012, 951, 1029, 1015, 1035, 1014 | 1014.5 |
| Vox | 1176, 999, 974, 1048, 1119, 1265, 1149 | 1119 |
| Chrome 159.0.8154.6 | 1215, 660, 806, 783, 1093, 913, 999 | 913 |

One-minute load on 18 logical CPUs ranged from 13.25 to 16.53 and
12.76 to 13.25 respectively. Trimming won eight pairs, saving a median
26 ms and mean 23.08 ms per pair with a worst regression of 116 ms.
Variation leaves the overall speedup uncertain. Chrome won six pairs,
with 723 sheets, 20 message bodies and three distinct PNG hashes.
All 39 Vox crops including the three preliminary traces matched the
prior reference. Browser, benchmark and completed guard exits were zero.

## Combined containment checks, 2026-12-14

Three instruction profiles and three 1 ms samples of the preceding
mask build included stacking context checks reaching atomic inline
classification through layout containment. Commit `6263557eb` checks
the computed containment and content visibility first for stacking and
positioning. The guarded `layout/layout_containment_baseline_test.v`
passed on both paths with the staged compiler, arena poisoning and
`-memory-limit 10G -enable-globals -prealloc -gc none -d vox_js_heap -cc clang`.

The parallel C executable at verified dirty HEAD `7e5252800` had SHA-256
`2874000b48c18baaa8a3a668657105b6ae83ff040a2cc93530774a8139d9f3e6`
and build inputs
`c7151e728ced62578995b7b44d298e8fac933f7338d16012d3db5b91e62fc7bd`.
Library, Chrome and export hashes remained unchanged. One separate
`VOX_TRACE_CONTAINMENT_CHECKS=1` capture skipped eligibility 15,194
times. Two diagnostic pairs through PNG encoding recorded 10,255,799,471
and 10,135,188,033 instructions with `VOX_SEPARATE_CONTAINMENT_CHECKS=1`
versus 10,186,536,189 and 10,246,604,270 by default.

Guarded uninstrumented runs used the `tools/measure_discord_chat.py`
capture helper and verified inputs around every launch. The static local
export used disabled scripts, unavailable loopback SOCKS, fresh profiles
and browser caches, retained OS caches and a 1280×800 document at 1×.
Times cover launch through PNG modification. Order alternated starting
with separate checks and then Vox.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| Separate | 3352, 2820, 2552, 1807, 2062, 2800, 3128, 3486, 2569, 3788, 3344, 3086 | 2953 |
| Combined | 2978, 3022, 1831, 2218, 1890, 2679, 3025, 2928, 2344, 3260, 2799, 2704 | 2751.5 |
| Vox | 2612, 2286, 2294, 1917, 1680, 2229, 2426 | 2286 |
| Chrome 159.0.8154.6 | 2383, 1320, 1455, 1397, 1645, 1521, 1814 | 1521 |

Combined checks won ten pairs with median paired saving 299.5 ms, mean
259.67 ms and worst regression 411 ms. One-minute load on 18 logical
CPUs ranged from 125.30 to 158.11 and 121.01 to 159.18 respectively.
Severe contention and mixed instruction results leave the size of any
speedup unresolved. Chrome won all seven pairs with 723 sheets and
20 message bodies per capture and four distinct PNGs. All 42 Vox crops
including diagnostics matched the existing reference. Browser, driver
and guard exits were zero.

## Sparse SVG mask conversion, 2026-12-14

One of three 1 ms sampling attempts on the preceding containment build
captured mask conversion. The sampler could not attach twice. All three
browser launches completed. Commits `6096feffd` and `7176749c4` skip
conversion of trailing zero rows in tightly packed in-place RGBA masks
of at least 512 KiB. The scan still reads the skipped pixels. Guarded
native mask layer and pixel tests passed on both paths with clang
`-O2 -Wall -Wextra -Werror -Wno-unused-function`, including single bits
at each byte offset of a 4096-byte block.

A guarded clang -O3 diagnostic timed 100 in-place luminance conversions
per batch using thread CPU time, nine alternating pairs per 1265×480
bitmap. The first harness attempt lost stdin and failed to link (exit 1).
With 42 nonzero rows the zero-buffer comparison regressed from 91.68 to
118.22 µs per conversion. The ARM vector scan measured 56.15 µs versus
89.87 µs for full conversion, and 87.35 versus 87.88 µs on a dense
bitmap. These are medians for repeated conversions of a warm buffer.

The parallel C production executable at verified dirty HEAD `95a79cff5`
had SHA-256
`20d63d6449b6fd66a8743590e57d823977bb9d4c5ff35bb41ee386e4ffdbaec0`
and build inputs
`320a4ce2760e31095bb52afd3be5ebdc0937f30196b14350cfc836fac1c0ac2b`.
Library, Chrome and fixture hashes remained unchanged. A separate
`VOX_MASK_ROWS_TRACE=1` capture converted 1,334,575 of 15,191,385 pixels
across 27 eligible masks. Two diagnostic pairs through PNG encoding
recorded 10,261,175,822 and 10,251,989,126 instructions with
`VOX_FULL_MASK_ROWS=1` versus 10,279,083,188 and 10,255,096,321 by default.

Guarded uninstrumented runs used the capture helper in
`tools/measure_discord_chat.py` with identity checks before and after
each launch. The static export used disabled scripts, unavailable
loopback SOCKS, fresh profiles and browser caches, retained OS caches
and a 1280×800 document at 1×. Times cover launch through PNG modification.
Order alternated starting with full conversion and then Vox.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| Full | 2709, 3185, 2733, 2872, 3378, 3373, 2925, 3545, 3678, 3621, 3773, 2967 | 3279 |
| Sparse | 3188, 3810, 3437, 3313, 3605, 3235, 3302, 2954, 3269, 2644, 4182, 3222 | 3285.5 |
| Vox | 2995, 3517, 3330, 2506, 2748, 1777, 1920 | 2748 |
| Chrome 159.0.8154.6 | 2755, 2411, 1310, 1452, 1433, 1789, 1383 | 1452 |

Sparse conversion won four pairs with median paired regression 316 ms,
mean regression 116.83 ms and worst regression 704 ms. One-minute load
on 18 CPUs ranged from 128.30 to 173.69 and 126.15 to 144.34 respectively.
The run shows no overall speedup under heavy contention. Chrome won six
pairs with 723 sheets, 20 message bodies and five distinct PNG hashes.
All 39 Vox crops matched the prior reference. Browser, benchmark and
benchmark guard exits were zero.

## Preparing smaller local stylesheets, 2026-12-14

Two diagnostic launches on the preceding sparse mask build showed 722
local stylesheet reads per batch of links and only the 785,114-byte
sheet prepared off-thread. Commit `435282a10` gives one additional worker
up to four small local responses ahead of the installer. CSSOM installation
stays in document order. The guarded local preparation suite passed with
both settings and the preloaded syntax suite passed with the default.
All used arena poisoning and the staged V compiler with
`-memory-limit 10G -enable-globals -prealloc -gc none -d vox_js_heap -cc clang`.

After a superseded build the parallel C executable at verified dirty HEAD
`49ca34693` had SHA-256
`de58ed0b92c9e862f4e66283b1fd4aa5a6fae80677bbad3891d392a484743bcb`
and build inputs
`7c0b577d0e89d49306a1e332a95f68f6658953d9ff7829266ae34a9e66df5ef5`.
Library, Chrome and export hashes were unchanged. A separate
`VOX_PRELOADED_STYLESHEET_SYNTAX_DIAGNOSTICS=1` capture consumed
190 off-thread preparations totaling 2,292,351 bytes. Four diagnostic
captures each recorded 728 CSS parsing intervals. These intervals can
include concurrent work and omit preparation done before installation.

| In launch order | CSS parsing instructions | Through PNG encoding |
| --- | ---: | ---: |
| Small sheets serial | 2,136,593,508 | 10,254,243,134 |
| Worker | 2,031,612,043 | 10,293,696,095 |
| Worker | 2,009,799,783 | 10,179,865,868 |
| Small sheets serial | 2,138,018,298 | 10,281,248,978 |

The guarded uninstrumented pairs used the capture helper from
`tools/measure_discord_chat.py`, verifying inputs around each launch.
Times cover launch through PNG modification for the static export,
disabled scripts, unavailable loopback SOCKS, fresh profiles and browser
caches, retained OS caches and 1280×800 at 1×. Launch order alternated
starting with `VOX_SERIAL_SMALL_LOCAL_SHEETS=1` and then Vox.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| Small sheets serial | 2690, 2932, 2852, 3828, 3189, 2986, 3325, 4457, 3364, 3326, 3603, 3327 | 3325.5 |
| Worker | 3379, 3536, 2926, 3342, 3027, 3141, 2968, 3588, 3318, 3531, 3579, 3614 | 3360.5 |
| Vox | 3482, 4706, 4784, 2381, 2950, 3020, 2571 | 3020 |
| Chrome 159.0.8154.6 | 2755, 2394, 3454, 1789, 1687, 1805, 1484 | 1805 |

The worker won six pairs with median paired regression 25 ms, mean
regression 5.83 ms and worst regression 689 ms. One-minute load on 18
logical CPUs ranged from 146.59 to 168.33 and 126.46 to 152.30 respectively.
Lower parsing counts did not establish faster loading. Chrome won seven
pairs with 723 sheets, 20 message bodies and three distinct PNGs. All
38 Vox document crops matched the existing reference. Browser, test,
benchmark and guard exits were zero.

## Claiming queued local stylesheets, 2026-12-14

Three 1 ms samples of the preceding build were inconclusive. Two had
empty call graphs and the third missed the stylesheet queue. Commit
`a1a9594a9` lets the installer claim a sheet when its worker has yet
to start it. The worker skips those jobs without sending a completion.
Guarded `css/local_stylesheet_preparation_test.v` passed with both
settings using the staged compiler, arena poisoning and
`-memory-limit 10G -enable-globals -prealloc -gc none -d vox_js_heap -cc clang`.
The new test forces two installer claims before starting the worker.

After a superseded build, the parallel C executable at verified dirty
HEAD `fbc1c03ee` had SHA-256
`8076a150b59e0716319a7b5ac1e8009756fe2de3985ea6b31eb7596529efb59a`
and build inputs
`696eda4b15009041f6c113f2278c0fbff8b1e9def24ef902cb34984304f2d9ab`.
Library, Chrome and fixture hashes remained unchanged. Five separate
`VOX_PRELOADED_STYLESHEET_SYNTAX_DIAGNOSTICS=1` captures each queued
192 small sheets. The default claimed 4, 0 and 0 sheets on the installer
and spent 894, 50,585 and 2,869 µs receiving worker completions.
The `VOX_WAIT_FOR_QUEUED_SHEETS=1` control spent 8,778 and 19,418 µs.
Claims were infrequent and the installer can still wait on active work.

Guarded uninstrumented pairs used the capture helper from
`tools/measure_discord_chat.py` with input checks around every launch.
Times cover launch through PNG modification for the static local export,
disabled author scripts, unavailable loopback SOCKS, fresh profiles and
browser caches, retained OS caches and 1280×800 at 1×. Order alternated
starting with the waiting control and then Vox.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| Wait | 2653, 2409, 2034, 2733, 3676, 3196, 3386, 3162, 3014, 2790, 3279, 3116 | 3065 |
| Claim | 2607, 2523, 2242, 2803, 3205, 3158, 3332, 2899, 4116, 2788, 3165, 2929 | 2914 |
| Vox | 3037, 3767, 2762, 2577, 2467, 2108, 2169 | 2577 |
| Chrome 159.0.8154.6 | 2032, 1761, 1738, 2003, 1618, 1735, 1526 | 1738 |

Installer claims won eight pairs with median paired saving 42 ms, mean
regression 26.58 ms and worst regression 1102 ms. One-minute load on 18
logical CPUs ranged from 109.88 to 147.02 and 112.10 to 141.01 respectively.
The mixed results do not establish an overall speedup. Chrome won all
seven pairs with 723 sheets, 20 message bodies and four distinct PNGs.
All 39 Vox crops matched the prior reference. Browser, test, benchmark
and guard exits were zero.

## Reusing deferred custom-property token storage, 2026-12-14

Three timing captures and a thread profile on the preceding queue build
showed a single custom-property interval of 307,290,411 instructions.
Commit `901491665` reuses a token vector and ASCII input tables within
deferred blocks of at least 32 declarations. Custom values longer than
256 bytes or requiring Unicode decoding or filtering use the ordinary
path. The first focused compile failed on a leftover return value.
After correction the guarded `css/borrowed_token_spelling_test.v` passed
on both paths and `css/deferred_declarations_test.v` passed by default.
Tests used arena poisoning and the staged compiler with
`-memory-limit 10G -enable-globals -prealloc -gc none -d vox_js_heap -cc clang`.

After a superseded build the parallel C executable at verified dirty
HEAD `f25ca8e85` had SHA-256
`067ff7b88c67561eca28209cd619bdbe1cabc899438ecc310b5ce454dd7aab3b`
and build inputs
`a830e1147282ace4cff3ea463465bf71a4f875fa27cf72110300f4ae0527e622`.
Library, Chrome and export hashes were unchanged. A separate
`VOX_CUSTOM_TOKEN_BUFFER_DIAGNOSTICS=1` capture exercised the path in
11 blocks containing 6,230 declarations, including a block of 2,828.
Four profiles with `VOX_DIAGNOSTIC_THREAD_LOAD_STAGES=1` each recorded
3,142 custom-property intervals. Instrumentation adds substantial cost.

| Path in launch order | Largest custom-property interval | Sum of custom-property intervals | Instructions through PNG encoding |
| --- | ---: | ---: | ---: |
| Separate | 304074691 | 619362941 | 14146175306 |
| Reuse | 270581515 | 584353465 | 14251796361 |
| Reuse | 271880842 | 587029052 | 14148452504 |
| Separate | 306118050 | 620831094 | 14147698709 |

Guarded uninstrumented pairs used the capture helper from
`tools/measure_discord_chat.py` with identity checks around every launch.
Times cover launch through PNG modification for the static local export,
disabled author scripts, unavailable loopback SOCKS, fresh profiles and
browser caches, retained OS caches and 1280×800 at 1×. Order alternated
starting with `VOX_SEPARATE_CUSTOM_TOKEN_BUFFERS=1` and then Vox.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| Separate | 3313, 2497, 2681, 3312, 1862, 1683, 2156, 2601, 2399, 2396, 1789, 1882 | 2397.5 |
| Reuse | 2923, 2743, 3266, 2336, 2027, 2108, 1974, 1962, 2111, 2286, 1860, 2342 | 2198.5 |
| Vox | 2258, 2476, 1910, 2145, 1919, 2294, 3121 | 2258 |
| Chrome 159.0.8154.6 | 2661, 1527, 1563, 1813, 1662, 1880, 1774 | 1774 |

Reuse won six pairs with median paired saving 19.5 ms, mean saving
52.75 ms and worst regression 585 ms. One-minute load on 18 logical CPUs
ranged from 102.99 to 125.42 and 104.27 to 130.48 respectively. The
smaller custom-property interval did not establish a consistent overall
speedup. Chrome won six pairs with 723 sheets, 20 message bodies and
four distinct PNGs. All 40 Vox document crops matched the prior reference.
Browser, benchmark and benchmark guard exits were zero.

## Identical custom-property spellings, 2026-12-14

Commit `58228322a` reuses temporary component trees for identical values
within one deferred declaration block. The index holds at most 4,096
spellings of 8–256 bytes. Each property gets its own retained tree and
priority. Guarded `css/borrowed_token_spelling_test.v` passed on both
paths and `css/deferred_declarations_test.v` passed with reuse enabled.
Tests used arena poisoning and the staged V compiler with
`-memory-limit 10G -enable-globals -prealloc -gc none -d vox_js_heap -cc clang`.

The parallel C executable at verified dirty HEAD `14bd26933` had SHA-256
`43ccfaf17bf6d62a61b2177337f5842cb0bae5386c846522de730c66b14926f8`
and build inputs
`a5b18f853f3adce0a4bca20aff1a3ff2ee221546c9054028ecdecc4ee62edb97`.
Library, Chrome and export hashes were unchanged. A separate
`VOX_CUSTOM_TOKEN_BUFFER_DIAGNOSTICS=1` capture recorded 1,387 hits
across 11 blocks. Four profiles with `VOX_DIAGNOSTIC_THREAD_LOAD_STAGES=1`
each recorded 3,142 custom-property intervals. Instrumentation contributes
to these counts.

| Path in launch order | Largest custom-property interval | Sum of custom-property intervals | Instructions through PNG encoding |
| --- | ---: | ---: | ---: |
| Retokenize | 270891831 | 587226280 | 14213216890 |
| Reuse | 251243999 | 566806535 | 14033935067 |
| Reuse | 250298686 | 565180914 | 14150665492 |
| Retokenize | 271375591 | 586341941 | 14211207631 |

Guarded uninstrumented pairs used the capture helper from
`tools/measure_discord_chat.py` with identity checks around every launch.
Times cover launch through PNG modification for the static local export,
disabled author scripts, unavailable loopback SOCKS, fresh profiles and
browser caches, retained OS caches and 1280×800 at 1×. Order alternated
starting with `VOX_RETOKENIZE_CUSTOM_VALUES=1` and then Vox.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| Retokenize | 4057, 2129, 2249, 2739, 2696, 2999, 2854, 2085, 2326, 2504, 2245, 2829 | 2600 |
| Reuse | 2253, 2225, 2284, 2909, 2348, 2197, 2226, 2493, 2602, 2833, 2985, 2370 | 2359 |
| Vox | 3714, 2783, 2848, 3986, 3797, 2777, 2492 | 2848 |
| Chrome 159.0.8154.6 | 2997, 1854, 1650, 1921, 1669, 1339, 1719 | 1719 |

Reuse won five pairs with median paired regression 65.5 ms, mean saving
165.58 ms and worst regression 740 ms. One-minute load on 18 logical CPUs
ranged from 69.05 to 78.83 and 66.74 to 76.52 respectively. The lower
aggregate median did not establish a consistent launch improvement.
Chrome won all seven pairs with 723 sheets, 20 message bodies and four
distinct PNGs. All 36 Vox document crops matched the prior reference.
Browser, test, benchmark and guard exits were zero.

## Inline measurement storage on the cached chat

Change `a6397a0b1` keeps the collector vector in the measurement arena,
detaches nonempty rendering strings and reserves space for styled descendants.
Guarded `layout/inline_measurement_layout_test.v` passed on both paths and
`layout/previous_inline_measurement_test.v` passed on the default path with
the staged V flags above and arena poisoning. A separate
`VOX_TRACE_INLINE_MEASUREMENT_STORAGE=1` launch recorded 108 vectors with
252 inputs (42,336 bytes of duplicate records avoided) and 25 snapshots
in 25 reserved slots. This counts vector payload, not process RSS.

The leased parallel C production build at verified dirty HEAD `d770a9a7b`
had executable SHA-256
`18999330cec96d4eb2daafe1e86275e8017406cc8d7d65b5ff14203efff17a67`
and build inputs
`6e11a8a33591603d7f61e89d6519e07f710f337a76bfc97ddaa0305d6f34fce9`.
The library, Chrome and export hashes were unchanged. Four separate
instruction profiles each included ten absolute positioning intervals.
These intervals can overlap and include other work.

| Launch order | Largest absolute positioning interval | Instructions through PNG encoding |
| --- | ---: | ---: |
| Copy | 833763987 | 10162387089 |
| Reuse | 833200174 | 10073753755 |
| Reuse | 833405089 | 10086058310 |
| Copy | 838529677 | 10156442024 |

The guarded capture helper from `tools/measure_discord_chat.py` checked
identities around every launch. Uninstrumented pairs alternated order,
starting with `VOX_COPY_INLINE_MEASUREMENT_INPUTS=1` against reuse and
then Vox against Chrome. Times cover fresh launch through PNG modification
for the static export with author scripts disabled, unavailable loopback
SOCKS, fresh profiles and browser caches, retained OS caches and a 1280×800
document at 1×.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| Copy | 4789, 3807, 4451, 5800, 4926, 5483, 4883, 4341, 3911, 4586, 3594, 3586 | 4518.5 |
| Reuse | 4688, 4331, 4334, 3792, 4395, 4204, 4857, 5428, 4295, 3965, 3755, 3872 | 4313 |
| Vox | 4339, 3326, 3120, 3369, 3600, 4951, 4025 | 3600 |
| Chrome 159.0.8154.6 | 3359, 2161, 3074, 1637, 1670, 2385, 1997 | 2161 |

Reuse won seven of twelve pairs with median paired saving 63.5 ms, mean
saving 186.75 ms and worst regression 1087 ms. One-minute load on 18
logical CPUs ranged from 118.50 to 156.91 and 118.99 to 158.66 respectively.
Variation and contention preclude attributing a consistent launch gain.
Chrome won all seven pairs with 723 sheets, 20 message bodies and three
distinct PNGs. All 40 Vox crops including four exploratory captures on
the previous build matched the existing Vox reference. Browser, test,
benchmark and guard exits were zero.

## Natural aspect ratio lookup experiment (withdrawn)

A guarded macOS sample of the previous build placed 73 observations at
`Box.preferred_aspect_ratio` under height resolution. Change `6090c1cb7`
skipped the auto-size lookup for ordinary boxes without any natural ratio
source. A separate `VOX_TRACE_ABSENT_NATURAL_RATIO=1` launch recorded
56,569 skips. The shortcut lost 17 of 24 uninstrumented launch pairs, so
the original sizing code was restored. The new metadata and CSS fallback
regression tests remain.

The parallel C production build at verified dirty HEAD `e95d918e5` had
SHA-256 `7a3f990f21a587a6701c4c8025f65e75a70418adcf0727d0a7712e605e5d028c`
and inputs `a405a786d9494bf0a414cd496cd0e92e6ca4d948a9995b8b2fb75131dcdad1f7`.
Library, Chrome and export hashes were unchanged. Four instrumented
launches each recorded ten absolute positioning intervals.

| Path in launch order | Largest positioning interval | Instructions through PNG encoding |
| --- | ---: | ---: |
| Probe | 835923904 | 10079340275 |
| Skip | 812116734 | 10113450472 |
| Skip | 811938027 | 10086352472 |
| Probe | 836949838 | 10143037870 |

The guarded `tools/measure_discord_chat.py` capture helper checked
identities around every launch. The static export ran with scripts
disabled, unavailable loopback SOCKS, fresh processes, profiles and
browser caches, retained OS caches and a 1280×800 document at 1×.
Uninstrumented launch through PNG modification pairs alternated order
starting with `VOX_PROBE_ABSENT_NATURAL_RATIO=1`, then Vox against Chrome,
then a follow-up starting with the shortcut on the same build.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| Probe | 2809, 3188, 2630, 2428, 3451, 2697, 3158, 2882, 2547, 2653, 2599, 2541 | 2675 |
| Skip | 2929, 3275, 2733, 2594, 2736, 3375, 3499, 3022, 3324, 3175, 2718, 2460 | 2975.5 |
| Vox with shortcut | 2384, 2784, 2831, 2183, 2053, 2560, 1908 | 2384 |
| Chrome 159.0.8154.6 | 2982, 2120, 2522, 2018, 1635, 1417, 1639 | 2018 |
| Skip follow-up | 2042, 2019, 1693, 1895, 1959, 1846, 2077, 1879, 4800, 2101, 2263, 1889 | 1989 |
| Probe follow-up | 2182, 1631, 1558, 2435, 2339, 2071, 1965, 2054, 1769, 1913, 2048, 1819 | 2006.5 |

Median paired regressions were 130 and 91 ms, worst 777 and 3031 ms.
One-minute loads on 18 logical CPUs ranged from 86.00 to 134.23,
114.29 to 138.14 and 95.45 to 110.49 respectively. Contention limits
causal attribution. Chrome won six pairs with 723 sheets, 20 message
bodies and three distinct PNGs. All 62 Vox document crops including
two initial diagnostics matched the previous reference. Browser,
benchmark and associated guard exits were zero.

The first test compile exited 1 due to a helper local to another test.
After making the fixture independent, guarded `layout/special_boxes_test.v`
passed on both paths and `layout/grid_definite_aspect_ratio_test.v`
passed with the shortcut, using the staged V flags above with arena poisoning.
The special boxes tests also passed after restoring the original implementation.

## Earlier generated content check (withdrawn)

The saved chat on the prior build had 5,630 content misses in 5,906
generated pseudo-element checks. Experiment `2258211f0` checked for
missing content before entering style construction for absent before/after
records during top-down recomputation. This lost 19 of 24 launch pairs.
The original check was restored and the class-change regression test kept.

The parallel C production build at verified dirty HEAD `2258211f0` had
SHA-256 `2487c12c83b8974025466ffe613c6a93566d044d840839d377ecf11d9c814567`
and build inputs
`a80ba06a9e999d816fbcc7da2bf26123cd70c8ee6b1fb1766f0c445f6807890c`.
Library, Chrome and fixture hashes were unchanged. A separate
`VOX_TRACE_EARLY_PSEUDO_CONTENT=1` capture recorded 5,630 skips.
With `VOX_DIAGNOSTIC_THREAD_LOAD_STAGES=1` the early check recorded
3,416 style construction calls versus 9,046 for the late check. Removing
those calls also removes their tracing cost. Four profiles without
per-call tracing showed little difference across 13 recursive updates.

| Path in launch order | Sum of recursive update instructions | Instructions through PNG encoding |
| --- | ---: | ---: |
| Late | 2332605120 | 10106656872 |
| Early | 2331162284 | 10161106674 |
| Early | 2345485050 | 10230968980 |
| Late | 2346427667 | 10221045646 |

The guarded `tools/measure_discord_chat.py` capture helper verified
identities around every fresh launch. Uninstrumented times cover launch
through PNG modification on the static export with author scripts disabled,
unavailable loopback SOCKS, fresh profiles and browser caches, retained OS
caches and a 1280×800 document at 1×. Pairs alternated order starting
with `VOX_RETAIN_LATE_PSEUDO_CONTENT_CHECK=1`, then Vox against Chrome,
then a follow-up starting with the early check on the same build.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| Late | 2152, 2246, 2223, 2383, 2508, 2082, 2538, 2076, 2343, 2388, 2629, 2224 | 2294.5 |
| Early | 2006, 2254, 2496, 2913, 2213, 2236, 3060, 2852, 2717, 2466, 2526, 2294 | 2481 |
| Experimental Vox | 3401, 2938, 2377, 2583, 2220, 2780, 2480 | 2583 |
| Chrome 159.0.8154.6 | 2633, 1586, 1503, 1354, 1860, 1568, 1573 | 1573 |
| Early follow-up | 3286, 2420, 2574, 2618, 2167, 2628, 2316, 2177, 2117, 2074, 2257, 1830 | 2286.5 |
| Late follow-up | 3239, 2099, 2226, 2321, 1881, 2071, 2087, 2096, 2136, 1927, 1949, 2219 | 2097.5 |

Median paired regressions were 116 and 257.5 ms, worst 776 and 557 ms.
One-minute loads on 18 logical CPUs ranged from 90.26 to 116.24,
106.05 to 128.64 and 100.20 to 110.26 respectively. Host contention
limits attribution. Chrome won all seven pairs with 723 sheets, 20 message
bodies and three distinct PNGs. All 64 Vox document crops including two
initial diagnostics matched the previous reference. Browser, benchmark
and guard exits were zero.

Guarded `css/generated_pseudo_content_candidates_test.v` passed on both
paths and after restoration. `css/generated_pseudo_content_preflight_test.v`
also passed with the early check. Tests used the staged V flags above
and arena poisoning.

## Simple resource paths

Change `11fd19afd` skips rune conversion for unreserved ASCII file paths
and relative resource paths on file, HTTP and HTTPS bases. Standalone
references without a colon fail before scheme parsing. Authority changes,
dot segments beyond a leading ./, escaping and query or fragment handling
stay with the state machine. Four exploratory captures on the previous
build (middle two with cookie banners disabled) isolated image setup from
banner survey costs in the shared timing interval. All subsequent runs
kept normal blocking enabled.

The parallel C production executable at verified dirty HEAD `11fd19afd`
had SHA-256 `68a46a98960b52abc9d750edf7d65c0a854c4162622dc5ce43803a9e44352a68`
and inputs `7b15961cc600d6e88bf5b449e6cefaefe6ec0011cb39ac173475fd55cba0727b`.
Libraries, Chrome and export hashes were unchanged. A separate
`VOX_TRACE_RESOURCE_PATHS=1` capture counted 10,191 file results and
2,971 early failures without a scheme. Four profiles measured preload
from parse_document through preload_resources, including concurrent work.

| Path in launch order | Preload instructions | Instructions through PNG encoding |
| --- | ---: | ---: |
| General | 327771017 | 10126927775 |
| Simple | 155211449 | 9927797548 |
| Simple | 155619429 | 9915161751 |
| General | 300704107 | 10172073405 |

The guarded capture helper in `tools/measure_discord_chat.py` checked
identities around every launch. Uninstrumented times cover fresh launch
through PNG modification on the static export, disabled author scripts,
unavailable loopback SOCKS, fresh profiles and browser caches, retained
OS caches and a 1280×800 document at 1×. Pairs alternated order starting
with `VOX_RETAIN_RESOURCE_PATH_PARSER=1`, then Vox against Chrome, then
the simple path first in a follow-up on the same build.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| General | 4868, 2786, 3194, 5028, 4027, 4787, 5782, 3258, 3285, 4614, 5592, 2976 | 4320.5 |
| Simple | 4703, 3463, 3036, 4094, 3289, 3611, 4255, 2862, 4138, 4770, 3783, 2742 | 3697 |
| Vox | 4382, 5718, 4444, 6394, 6340, 6600, 7173 | 6340 |
| Chrome 159.0.8154.6 | 3529, 3437, 2451, 4362, 4686, 4086, 5044 | 4086 |
| Simple follow-up | 6699, 5260, 5513, 5023, 5109, 6163, 5495, 7526, 6671, 7516, 6828, 5486 | 5838 |
| General follow-up | 7201, 6424, 5578, 5090, 6754, 6106, 6560, 6854, 5607, 4780, 6223, 6467 | 6323.5 |

The simple path won 9 and 7 pairs with median paired savings of 315 and
66 ms, mean savings of 454.25 and 29.58 ms and worst regressions of 853
and 2736 ms. One-minute loads on 18 logical CPUs ranged from 117.46 to
212.97, 171.07 to 210.49 and 146.56 to 186.10 respectively. The URL
suite overlapped part of the first cohort. The follow-up ran separately.
Contention and variation limit conclusions about launch speed. Chrome won
all seven pairs with 723 sheets, 20 message bodies and six distinct PNGs.
All 64 Vox crops matched the existing Vox reference. Browser, benchmark
and associated guard exits were zero.

Guarded staged V tests passed for simple resource paths (default GC and
preallocation, including a preallocation control), parser workspace and
file paths. The staged compiler could not locate the source tree for
suite discovery (exit 1). With V 0.5.3 `837e39b`,
`VJOBS=2 v -memory-limit 10G -enable-globals -w -cc clang test url`
passed 22 of 27 files. The five failures repeated with the optimization
disabled (exit 1 for both runs). Authority encoding, host, IDNA ACE scan
and parser tests disagree with the current non-strict ASCII domain
behavior. The input buffer reuse test expects different replacement
characters for malformed input. The standalone staged parser test also
failed on both paths at the xn--a assertion.

## Sharing repeated SVG path geometry

A guarded macOS sample reached SVG layout and number parsing. The export
contained 324 path attributes with 77 distinct spellings. Change
`8da002c2a` indexes up to 512 immutable, document-owned geometries by
computed path text of at most 8192 bytes during a layout pass. Stroke and
transform handling remain per box. Guarded
`layout/svg_path_geometry_cache_test.v` passed on both paths with arena
poisoning and the staged V compiler using
`-memory-limit 10G -enable-globals -prealloc -gc none -d vox_js_heap -cc clang`.

The parallel C build at verified dirty HEAD `df1a66483` had SHA-256
`2c38aff03ea8e5bef15feb7eedaefd8e41968bf84d969e3ee75ab17dba39b891`
and build inputs
`96f127cd0e9e5ba490f458a9fe838d2ce6c3c98b01ddf8b68e97e64bf00096ea`.
Library, Chrome and export hashes were unchanged. A separate
`VOX_TRACE_SHARED_SVG_GEOMETRY=1` capture recorded 111 hits covering
36,548 bytes of computed path text. Four instruction profiles each
included ten absolute positioning intervals.

| Launch order | Largest positioning interval | Instructions through PNG encoding |
| --- | ---: | ---: |
| Separate | 835046332 | 9865816109 |
| Shared | 824319877 | 9897612077 |
| Shared | 826925268 | 9866808328 |
| Separate | 834979718 | 9893701346 |

The guarded capture helper in `tools/measure_discord_chat.py` verified
identities around every fresh launch. Uninstrumented times cover launch
through PNG modification for the static export, disabled author scripts,
unavailable loopback SOCKS, fresh profiles and browser caches, retained
OS caches and a 1280×800 document at 1×. Pairs alternated order starting
with `VOX_SEPARATE_SVG_GEOMETRY=1` against sharing, then Vox against Chrome.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| Separate | 5026, 4156, 4260, 7009, 6329, 5452, 5753, 6201, 5645, 4678, 5414, 6201 | 5548.5 |
| Shared | 5066, 4998, 5078, 5812, 5856, 6107, 5121, 5116, 7040, 5283, 4604, 5824 | 5202 |
| Vox | 5154, 4506, 3916, 5004, 5401, 3896, 3778 | 4506 |
| Chrome 159.0.8154.6 | 3283, 3231, 2235, 2089, 2538, 2704, 2455 | 2538 |

Sharing won six pairs with median paired saving 168.5 ms, mean saving
18.25 ms and worst regression 1395 ms. One-minute loads on 18 logical
CPUs ranged from 105.53 to 139.65 and 118.23 to 178.90 respectively.
The reduction in positioning work did not establish a consistent launch
gain. Chrome won all seven pairs with 723 sheets, 20 message bodies and
five distinct PNGs. All 38 Vox document crops including two initial
diagnostics matched the previous reference. Browser, sampler, test,
benchmark and guard exits were zero.

## Lowering the local stylesheet queue threshold (withdrawn)

Experiment `b20de62a9` lowered the minimum for preparing large batches of
local stylesheets from 4 KiB to 1 KiB while keeping the existing worker,
four-job window and network threshold. The 1 KiB threshold lost 14 of 24
launch pairs. The 4 KiB threshold was restored.

The leased parallel C production build at verified dirty HEAD `d123097f8`
had SHA-256 `ca8e3a7ef51d64070c16097a1f25616468bd46e0d846449cf66d3affcc675363`
and build inputs
`efba4d7451d6a961c512d9307f0d80d4531557c6008e80d7a8864e030c08a97e`.
Library, Chrome and fixture hashes were unchanged. With
`VOX_PRELOADED_STYLESHEET_SYNTAX_DIAGNOSTICS=1`, the smaller threshold
queued 481 sheets versus 192. The installer claimed three versus zero
and waited 62,485 versus 7,757 microseconds. It consumed 288 worker results
below 4 KiB covering 655,331 bytes. These waits come from one diagnostic
pair. Four separate profiles recorded 728 CSS parsing intervals each.
Moving work out of those intervals did not lower total instructions.

| Threshold in launch order | Sum of CSS parsing instructions | Instructions through PNG encoding |
| --- | ---: | ---: |
| 4 KiB | 1997598779 | 9914310663 |
| 1 KiB | 1666426764 | 9962678108 |
| 1 KiB | 1781774358 | 9934465105 |
| 4 KiB | 1960277881 | 9910135529 |

The guarded capture helper in `tools/measure_discord_chat.py` verified
identities around each launch. Uninstrumented times cover fresh launch
through PNG modification for the static export with author scripts disabled,
unavailable loopback SOCKS, fresh profiles and browser caches, retained OS
caches and a 1280×800 document at 1×. Pairs alternated order starting
with `VOX_RETAIN_LOCAL_SHEET_MINIMUM=1`, then experimental Vox against
Chrome, then 1 KiB first for the follow-up on the same build.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| 4 KiB | 3463, 2478, 2952, 3238, 2551, 4135, 4027, 3822, 4356, 3859, 3413, 4542 | 3642.5 |
| 1 KiB | 3631, 2659, 3118, 3207, 4100, 4379, 4310, 3603, 4114, 3993, 4422, 3599 | 3812 |
| Experimental Vox | 3781, 4560, 3231, 3933, 4290, 7244, 7167 | 4290 |
| Chrome 159.0.8154.6 | 3063, 2052, 1934, 1920, 2561, 3152, 4388 | 2561 |
| 1 KiB follow-up | 6680, 5944, 8934, 7078, 7497, 7956, 7202, 6960, 6973, 6855, 7136, 9181 | 7107 |
| 4 KiB follow-up | 6156, 5963, 7905, 7165, 8291, 8457, 7711, 6809, 6841, 7482, 6649, 7700 | 7323.5 |

Median paired regressions were 167 and 56.5 ms, worst 1549 and 1481 ms.
One-minute loads on 18 logical CPUs ranged from 160.87 to 212.03,
177.78 to 212.03 and 151.65 to 180.12 respectively. Contention limits
attribution. Chrome won all seven pairs with 723 sheets, 20 message bodies
and three distinct PNGs. All 62 Vox document crops including one initial
diagnostic matched the previous reference. Browser, benchmark and guard
exits were zero.

Guarded `css/local_stylesheet_preparation_test.v` passed on both paths
and after restoration with new queue boundary coverage.
`css/preloaded_stylesheet_syntax_test.v` passed with the smaller threshold.
Tests used arena poisoning and the staged compiler with
`-memory-limit 10G -enable-globals -prealloc -gc none -d vox_js_heap -cc clang`.

## Bounded reads for small local stylesheets, 2026-12-15

Change `1b0ba84b9` reads at most the worker's regular-file size plus
one byte, avoiding another size lookup via seeks. Any length mismatch
or read failure defers to the existing synchronous reader. The 64 KiB
worker limit and 4 KiB syntax threshold are unchanged. Guarded
`css/local_stylesheet_reads_test.v` passed with and without
`VOX_SEEK_LOCAL_SHEETS=1`, arena poisoning and the staged compiler using
`-memory-limit 10G -enable-globals -prealloc -gc none -d vox_js_heap -cc clang`.

Both cohorts used the parallel C production build at verified dirty HEAD
`597bd68b9`, executable SHA-256
`1af8597f9a903cd44fbb36b404b4053b9d6b211c4402d7c8e467bdb5bf3261bd`,
build inputs
`acfc1e235c90d37a0ab4b8e4453f89abeeefd91d75d3495c7cedb10c87536470`.
Library, Chrome and fixture hashes were unchanged. The original diagnostic
and all twelve profiles recorded 1,440 worker responses over four batches.
The sum of batch durations includes worker launch, fallback reads, join
and result copying. Its median was 28,861 µs with bounded reads and
33,408.5 µs with seeks. These instrumented observations include contention.

| Profile order | Batch total µs | Instructions through PNG encoding |
| --- | ---: | ---: |
| Bounded | 30554 | 9786593405 |
| Seek | 32941 | 9869382941 |
| Seek | 34768 | 9886612241 |
| Bounded | 33880 | 9757582408 |
| Bounded | 35713 | 9701962115 |
| Seek | 49405 | 9810582827 |
| Seek | 33876 | 9813933701 |
| Bounded | 27002 | 9662836768 |
| Bounded | 25539 | 9679955180 |
| Seek | 23992 | 9604370388 |
| Seek | 30458 | 9827254728 |
| Bounded | 27168 | 9602153985 |

The guarded capture helper from `tools/measure_discord_chat.py` verified
identities around each launch. Uninstrumented times cover fresh launch
through PNG modification for the static export with disabled author scripts,
unavailable loopback SOCKS, fresh profiles and browser caches, retained OS
caches and a 1280×800 document at 1×. Order alternated starting with seek
and then Vox. The follow-up reversed both starting orders.

| Path | Milliseconds in pair order | Median |
| --- | --- | ---: |
| Seek | 1452, 1680, 1480, 1414, 1351, 1802, 1516, 1598, 1557, 1589, 1560, 1743 | 1558.5 |
| Bounded | 1726, 1806, 1484, 1814, 1355, 1787, 1428, 1612, 1497, 1768, 1477, 1697 | 1654.5 |
| Vox | 1243, 1645, 1694, 1329, 1370, 1452, 1314 | 1370 |
| Chrome 159.0.8154.6 | 1807, 1557, 1931, 1151, 1448, 1163, 1240 | 1448 |
| Bounded follow-up | 1782, 2140, 1350, 1335, 1245, 1361, 1318, 1522, 1337, 1153, 1157, 1527 | 1343.5 |
| Seek follow-up | 1432, 1568, 1494, 1383, 1187, 1461, 1364, 1441, 1221, 1456, 1292, 1302 | 1407.5 |
| Chrome follow-up | 1186, 1314, 1132, 958, 951, 932, 816, 977, 970, 868, 829, 788, 999, 939 | 954.5 |
| Vox follow-up | 1673, 1781, 1182, 1352, 1417, 1368, 1124, 1141, 1158, 1066, 1019, 1018, 1176, 1126 | 1167 |

Bounded reads won 11 of 24 launch pairs with median paired regression
4 ms, mean regression 55.625 ms and worst regression 572 ms. The change
retains the read bound and avoids redundant seeks. End-to-end acceleration
is unproven. One-minute loads on 18 logical CPUs ranged from 20.66 to
24.70, 19.73 to 21.88, 16.85 to 27.69 and 18.55 to 25.33 respectively.
Vox won three of seven browser pairs and none of the next fourteen.
Pooled medians were 1314 ms for Vox and 999 ms for Chrome. Chrome recorded
723 sheets, 20 message bodies and seven distinct PNGs. All 82 Vox crops
matched the prior reference. Browser, test, benchmark and guard exits
were zero.

## SVG pattern attachment experiment (withdrawn), 2026-12-15

Three delayed startup samples showed SVG resource attachment during layout.
An earlier attempt missed the process at launch. In `a731ed525` a single
resolved content pointer replaced the pattern map for fill and stroke.
The diagnostic flag `VOX_TRACE_SVG_PATTERN_ATTACHMENT=1` recorded 573
eligible boxes per chat load. The same-binary control used
`VOX_RETAIN_SVG_PATTERN_MAP=1`. Both paths shared the fixed property list
and computed values lookup. After fixing a compiler error in the control,
both passed `layout/svg_pattern_attachment_test.v` with arena poisoning,
preallocation and GC disabled. The test covers separate owners, aliases,
shared and distinct tiles, stroke alone and no references.

Parallel production build started at `a731ed525`, verified dirty HEAD
`281aa73ae`, executable
`7b1adb7f68840a365bfc54bb0154be60ccf043218e9be9a31c409123f3644455`,
build inputs
`81c9fd4a630b3e166cdb6984c3e29d8209bc299ed66b6b3795549f46f5681e75`.
Library, fixture and Chrome hashes unchanged. Guarded
`tools/measure_discord_chat.py` captures checked identity around every
launch. Each group ran two diagnostics, four instruction profiles,
12 alternating Vox pairs and seven alternating browser pairs. Map and
Vox ran first in group A, slot and Chrome first in B. Timings are fresh
launch through PNG modification in ms, static export, author scripts off,
unavailable loopback SOCKS, fresh profiles and browser caches, retained OS
caches and 1280×800 at 1×. One-minute loads on 18 CPUs ranged from
13.25 to 15.67 in A and 11.13 to 12.33 in B.

| Group | Observations | Median |
| --- | --- | ---: |
| A map | 1111, 1183, 1191, 1400, 1226, 1417, 1187, 1237, 1430, 1072, 1183, 1065 | 1189 |
| A slot | 1114, 1212, 1230, 1351, 1252, 1492, 1182, 1172, 1264, 1192, 1213, 1085 | 1212.5 |
| B map | 1097, 1124, 1011, 1116, 949, 1126, 1200, 1219, 1204, 1103, 1123, 1065 | 1119.5 |
| B slot | 1027, 966, 981, 969, 882, 1522, 1303, 1216, 1415, 1118, 1108, 1125 | 1113 |
| A Vox | 1127, 1209, 1210, 1218, 1256, 1306, 1418 | 1218 |
| A Chrome | 1504, 1092, 1011, 897, 990, 954, 1081 | 1011 |
| B Vox | 1132, 1091, 1195, 1061, 1066, 1058, 1305 | 1091 |
| B Chrome | 959, 878, 1175, 840, 942, 944, 1096 | 944 |

The slot won 11/24 with a 9 ms median paired regression, 14.7 ms mean
regression and 396 ms worst regression. Layout tree construction counts
overlapped (slot 345.68–346.68 million, map 324.17–347.45 million).
The implementation was withdrawn and the test retained. Experimental
Vox won 1/14 against Chrome for Testing 159.0.8154.6 with pooled medians
1202 and 974.5 ms respectively. Chrome counted 723 sheets and 20 message
bodies each time with three distinct PNGs per group. All 80 Vox crops
including the six sampling launches matched the prior reference. Both
benchmarks, browsers and their guards exited zero.

The restored path passed the same test. A guarded run of
`tools/measure_discord_chat.py` with `--pairs 7 --require-commit d6bb541e5`
started with Vox under the same capture policy. Parallel production
executable `659da304a3e67e0ca3724b08f0b5474fbb224e65c57048f94be27752bafca77c`
had verified dirty HEAD `5cfca6f48` and build inputs
`db3170e5c689f988be94d70da80c1f4ff7febde126d67658dd216e984120e1f1`.
Other hashes stayed fixed. Load ranged from 9.97 to 10.23. The different
host load and build preclude attributing timing changes to the withdrawal.

| Browser | Launch through PNG write, ms | Median |
| --- | --- | ---: |
| Vox | 1333, 860, 960, 1102, 965, 1071, 1341 | 1071 |
| Chrome | 806, 698, 851, 960, 666, 718, 1020 | 806 |

Chrome won all seven pairs with the same content counts and three
distinct PNGs. All seven Vox crops matched the reference. Browser,
test, benchmark and guard exits were zero.

## Additional local stylesheet preparation, 2026-12-15

The initial guarded profile on the restored browser above recorded 728
CSS parsing intervals totaling 1,982.8 million process instructions during
a 9,682.95 million instruction capture. In addition to the 785,114 byte
sheet already prepared off-thread, four linked local sheets (44,817,
33,930, 34,714 and 70,303 bytes) exceeded the 32 KiB small queue cutoff.

### Separate worker (withdrawn)

Change `d6b925f41` assigned those sheets to one more worker. After a
superseded build the parallel production binary at verified dirty HEAD
`68490b9eb` had SHA-256
`64df9c9c1d2383e3f97e2a098485007721e541a05000403c25e91921b29859d2`
and build inputs
`723defe11c735b7039b12f7190c0980b6b6718ad5804f37b2019ae1bd63a3a7c`.
Library, Chrome and fixture hashes were unchanged. The same binary with
`VOX_SINGLE_LARGE_LOCAL_SHEET=1` limited preparation above 32 KiB to the
original largest sheet. Both diagnostic pairs with
`VOX_PRELOADED_STYLESHEET_SYNTAX_DIAGNOSTICS=1` confirmed use of all five
large results versus one in the control.

Guarded `tools/measure_discord_chat.py` captures verified identities around
every launch. Each group used two diagnostics, four instruction profiles,
12 alternating control/candidate pairs and seven alternating browser pairs.
The control and Vox started A, the candidate and Chrome started B.
All times below cover fresh launch through PNG modification in ms with
fresh profiles and caches, retained OS caches, scripts off, unavailable
loopback SOCKS and the saved chat at 1280×800 and 1×.

| Group | Observations | Median |
| --- | --- | ---: |
| A control | 963, 1281, 1115, 1056, 1152, 944, 899, 919, 897, 966, 954, 971 | 964.5 |
| A extra worker | 2518, 1579, 1105, 1099, 1081, 1022, 959, 946, 804, 977, 921, 902 | 999.5 |
| A Vox | 964, 894, 977, 1053, 1958, 1655, 2196 | 1053 |
| A Chrome | 816, 751, 687, 667, 1090, 974, 937 | 816 |
| B control | 866, 964, 896, 863, 865, 750, 975, 901, 892, 985, 1008, 962 | 898.5 |
| B extra worker | 856, 987, 963, 824, 945, 786, 885, 743, 762, 1008, 1020, 1041 | 915 |
| B Vox | 1017, 982, 945, 966, 1154, 1400, 995 | 995 |
| B Chrome | 874, 2132, 925, 1438, 1122, 1323, 781 | 1122 |

A's process counts include overlapping worker activity. Summed CSS parsing
intervals were 1,984.09 and 1,995.75 million instructions for control,
1,986.82 and 1,993.23 million for the extra worker. B added
`VOX_DIAGNOSTIC_THREAD_LOAD_STAGES=1` during profiling. Main-thread
CSS parsing fell from 1,126.74 and 1,120.64 million to 1,037.41 and
1,028.11 million. The extra worker won 10/24 timing pairs with a 17.5 ms
median paired regression, mean regression 70.375 ms and worst regression
1,555 ms. Vox won 2/14 browser pairs. One-minute loads on 18 CPUs spanned
9.85–21.37 in A and 14.77–18.84 in B. All 75 Vox crops including the initial
profile matched the prior reference. Chrome 159.0.8154.6 counted 723 sheets
and 20 message bodies, with four distinct PNGs per group.

### Sharing the local queue

Commit `938bddce7` instead routes at most seven additional sheets through
the existing four-job window, subject to the shared byte budget and
512 KiB per additional source. The largest eligible later sheet retains
its dedicated worker. The installer can claim queued work. Stylesheet
installation remains ordered. The guarded
`css/local_stylesheet_preparation_test.v` passed with the preallocation
compiler, arena poisoning and GC disabled for both implementations and
their controls. It covers ordering, live replacements, source eligibility,
duplicates, worker limits and installer claims.

The second parallel production build at verified dirty HEAD `17999cf6f`
had executable SHA-256
`e308dddf8499a68763176d1a9185fd372a7b6155a6ab9bdd0a470e9e99b49d82`,
build inputs
`d4c5e26b2e22c4fd546d464cc3226cb7fe6f7ba54ac27179eae70eeac0ae5376`
and unchanged library, Chrome and fixture hashes. Group C followed A's
order with B's profiling settings. The queue grew from 192 to 196 jobs
and all four additional sheets used worker results. The installer claimed
one job versus zero in control, with 20,651 versus 6,198 µs waiting in
these diagnostics. Main-thread CSS parsing was 1,029.85 and 1,045.18
million instructions versus 1,122.60 and 1,122.71 million in control.
One-minute loads ranged from 125.26 to 143.04 for Vox pairs and 91.03
to 124.20 for browser pairs.

| Group | Observations | Median |
| --- | --- | ---: |
| C control | 2033, 2113, 2048, 2149, 2173, 1858, 2043, 2062, 2281, 1940, 1848, 2292 | 2055 |
| C queue | 2000, 1944, 2048, 1961, 2137, 2140, 2053, 2073, 2056, 2335, 2294, 2350 | 2064.5 |
| C Vox | 1928, 1796, 1970, 1944, 1758, 2616, 2745 | 1944 |
| C Chrome | 1946, 1166, 1369, 1373, 1323, 1295, 1710 | 1369 |
| D control | 2698, 2477, 3131, 3440, 2313, 2163, 2405, 2243, 2444, 2061, 2357, 2400 | 2402.5 |
| D queue | 2747, 2321, 2359, 2444, 2201, 2427, 2542, 2425, 2414, 2085, 2293, 2498 | 2419.5 |
| D Vox | 2779, 2355, 2518, 3165, 1857, 1913, 1569 | 2355 |
| D Chrome | 1812, 1709, 2027, 1914, 1880, 1328, 2071 | 1880 |

D reversed the order on the same pinned binary. Loads ranged from 82.81
to 94.74 for Vox pairs and 91.80 to 118.71 for browser pairs. Several
Chrome launches had long delays after PNG creation, outside the interval.
Both diagnostic runs consumed all queued jobs, waiting 3,908 µs with
196 jobs versus 44,565 µs with 192. All four additional sheets used
worker results. Main-thread CSS parsing took 1,041.90 and 1,040.44 million
instructions versus 1,130.89 and 1,120.72 million for control.

The shared queue stays for the reproducible reduction in main-thread
parsing work (about 7.5% across four profiles) without another thread.
End-to-end benefit is unproven. It won 11/24 pairs with one tie, median
paired regression 5 ms, mean saving 34.375 ms and worst regression 446 ms.
The pooled launch medians were 2,293.5 ms for the queue and 2,208 ms
for control. Under heavy contention Vox won 3/14 browser pairs with
medians 1,957 ms versus Chrome's 1,709.5 ms. These cohorts cannot establish
a speed change against earlier builds under lighter load. All 74 Vox
crops matched the reference. Chrome counted 723 sheets and 20 message
bodies and produced three distinct PNGs per group. Focused tests,
captures, benchmark drivers and guards exited zero throughout A–D.

## CSS shorthand classification, 2026-12-15

After profiling declaration inputs, change `0f67dfb38` uses the PropertyID
range for classification. It avoids constructing a longhand list just to
test its length. The generated tables remain the source for expansion.
Guarded `css/shorthand_classification_test.v` checked every enum member
against generated metadata plus two invalid IDs. It and
`css/longhand_callback_lifetime_test.v` passed with the production
preallocation compiler and GC disabled. The latter also passed with
V 0.5.3 837e39b and default GC for the ownership checks.

The parallel production build at verified dirty HEAD `866917932` had
executable SHA-256
`43513a0643758453804c75a4b4f0b12a3399efa9091c8dac519edb95cbe9d1cc`
and build inputs
`6ef781d9ef20a422a8608cdd0f6431ef1350a53559971d25fdec4bf2e5bb868f`.
Both `VOX_TRACE_SHORTHAND_CHECKS=1` runs counted 2,643 shorthand and
18,420 longhand checks. The same-binary control
`VOX_RETAIN_SHORTHAND_LISTS=1` used the original list lookup.

Guarded `tools/measure_discord_chat.py` captures verified hashes around
every launch. Libraries, Chrome and fixture hashes remained unchanged.
Each group used two diagnostics and four separate thread instruction
profiles before 12 alternating Vox pairs and seven alternating browser
pairs. A started with control and Vox, B reversed both. Times cover fresh
launch through PNG modification in ms, saved export, scripts disabled,
unavailable loopback SOCKS, fresh profiles and browser caches, OS caches
retained, 1280×800 at 1×. One-minute loads on 18 CPUs ranged from 30.86
to 55.22 in A and 35.15 to 76.02 in B.

| Group | Observations | Median |
| --- | --- | ---: |
| A list | 1063, 1158, 1080, 967, 975, 1057, 1244, 1093, 1108, 1199, 1102, 1045 | 1086.5 |
| A range | 1084, 1143, 968, 954, 1080, 1079, 1193, 1221, 1170, 1171, 1070, 1236 | 1113.5 |
| A Vox | 966, 1086, 1120, 1021, 962, 793, 817 | 966 |
| A Chrome | 1116, 804, 864, 860, 629, 656, 687 | 804 |
| B list | 2122, 2003, 2301, 2030, 1971, 1733, 1924, 1996, 2071, 2141, 2014, 1637 | 2008.5 |
| B range | 2025, 1766, 2090, 1870, 1974, 2037, 1882, 2152, 2246, 2224, 1904, 1311 | 1999.5 |
| B Vox | 1122, 1157, 944, 953, 1014, 955, 952 | 955 |
| B Chrome | 989, 827, 754, 759, 780, 802, 779 | 780 |

Range won 13/24 with 14 ms median and 7.67 ms mean paired savings,
worst regression 304 ms. Host variation leaves wall-time benefit
uncertain. Vox won 1/14 browser pairs with pooled medians 964 ms versus
791 ms for Chrome 159.0.8154.6. All 75 Vox crops including the exploratory
profile matched the existing reference. Chrome counted 723 sheets and 20
message bodies and produced three distinct PNGs per group. All tests,
captures, benchmark drivers and guards exited zero.

## URL path serialization, 2026-12-15

Change `8aa1fc45f` joins multi-segment paths in linear time. Previously
each segment copied the prefix again. The tests include 1,024 segments,
empty segments, a hostless path, non-ASCII bytes and percent escapes.
Guarded `url/url_record_test.v` passed in both modes with preallocation
and GC disabled. It also passed with default GC alongside
`url/simple_resource_path_test.v` and `url/parser_workspace_test.v`.

After a superseded build the parallel production executable at verified
dirty HEAD `f53ec95d6` had SHA-256
`9e21a59aacad6ab126e504e5bef3fb4decf0909d729ac2e0e6de8c4cc463d32f`
and build inputs
`9d7bc44e8137e917b4b31eeff5046f50da63adf9d9bba1ec6bfbd710b3c18d14`.
Other hashes stayed fixed. Groups C and D repeated A and B's protocol
respectively with `VOX_RETAIN_INCREMENTAL_PATH_SERIALIZATION=1` as
control. The CSS range check was enabled throughout both groups.
C's diagnostic with `VOX_TRACE_JOINED_PATHS=1` counted 8,032 joins.

| Group | Observations | Median |
| --- | --- | ---: |
| C incremental | 847, 950, 1012, 915, 864, 917, 811, 868, 871, 1095, 1086, 931 | 916 |
| C join | 875, 857, 958, 964, 902, 897, 880, 935, 931, 959, 1023, 938 | 933 |
| C Vox | 972, 1012, 932, 1616, 1129, 1188, 1048 | 1048 |
| C Chrome | 820, 763, 750, 839, 841, 983, 796 | 820 |
| D incremental | 1361, 1096, 1241, 1324, 1113, 1197, 1116, 1189, 1059, 1107, 1134, 1069 | 1125 |
| D join | 1075, 1133, 1214, 1139, 1146, 1280, 1155, 1339, 1229, 1110, 1171, 1012 | 1150.5 |
| D Vox | 1023, 945, 1189, 1148, 1085, 1015, 1009 | 1023 |
| D Chrome | 903, 760, 1028, 829, 765, 804, 738 | 804 |

D counted 8,020 joins. The four main-thread initial resource preload
intervals in millions of instructions were 154.03, 153.58, 153.71 and
153.92 versus 154.30, 154.39, 154.88 and 158.92 incremental. This interval
also includes other preload work. One-minute loads on 18 CPUs ranged
from 10.86 to 12.55 in C and 12.26 to 13.30 in D. The join won 9/24 with
median paired regression 30.5 ms, mean saving 2.125 ms and worst regression
170 ms. The change retains linear copying for deep paths. Neither group
establishes a launch speedup.

Chrome won 14/14 with pooled median 812 ms versus 1,035.5 ms for Vox.
All 74 Vox crops matched the prior reference. Chrome reported 723 sheets
and 20 message bodies with three distinct PNGs in each group. All focused
tests, browser captures, benchmarks and guards exited zero.

## Deferred CSS value slots, 2026-12-15

Change `ce5803746` waits for the first successfully parsed simple value
before reserving the temporary typed index for blocks of 32 or more
declarations. The index preserves source positions in mixed blocks.
Guarded `css/simple_declaration_value_reuse_test.v` passed on both paths
with preallocation, arena poisoning and GC disabled. It covers a custom
block, late cache use, invalid input, priorities and variable fallback.

The parallel production executable at verified dirty HEAD `ac9ccb668`
had SHA-256
`78352f06f0c8edaa6c7ca5c72d7ffb586f85d6fddbcd96b9c68030fb4a084459`
and build inputs
`7d9ab45d8822cec91e23e96944c5c0e147f3cbff00712bc0a73635b60ef05486`.
Libraries, Chrome and fixture hashes stayed unchanged. Both
`VOX_TRACE_DEFERRED_VALUE_SLOTS=1` diagnostics skipped 6,230 slots
across 11 blocks, the largest with 2,828 entries. The control used
`VOX_EAGER_DEFERRED_VALUE_SLOTS=1` in the same binary.

Guarded `tools/measure_discord_chat.py` captures verified identities
around every launch. Each group used two diagnostics and four separate
thread instruction profiles before 12 alternating Vox pairs and seven
alternating browser pairs. A started with control and Vox, B reversed
both. Times cover fresh launch through PNG modification in ms, saved
export with author scripts disabled, unavailable loopback SOCKS, fresh
profiles and browser caches, retained OS caches and 1280×800 at 1×.
One-minute loads on 18 CPUs spanned 12.48–16.04 in A and 10.32–12.91 in B.

| Group | Observations | Median |
| --- | --- | ---: |
| A eager | 720, 675, 757, 759, 1215, 796, 663, 742, 751, 714, 679, 704 | 731 |
| A lazy | 613, 616, 886, 764, 1831, 1073, 727, 761, 767, 741, 667, 676 | 751 |
| A Vox | 641, 651, 693, 1368, 1915, 740, 616 | 693 |
| A Chrome | 549, 503, 595, 597, 784, 590, 511 | 590 |
| B eager | 647, 642, 627, 620, 679, 642, 611, 640, 628, 630, 654, 620 | 635 |
| B lazy | 640, 616, 637, 619, 626, 631, 622, 623, 633, 629, 634, 628 | 628.5 |
| B Vox | 627, 633, 637, 627, 631, 626, 622 | 627 |
| B Chrome | 561, 482, 508, 466, 477, 479, 480 | 480 |

Lazy allocation won 12/24 pairs with median regression 2 ms, mean
regression 35.21 ms and worst regression 616 ms. The temporary storage
saving is verified. Launch acceleration is unproven. Chrome 159.0.8154.6
won 14/14 with pooled median 509.5 ms versus 635 ms for Vox. All 75 Vox
crops including the initial timing profile matched the reference. Chrome
counted 723 sheets and 20 message bodies with three distinct PNGs in A
and two in B. All tests, browsers, benchmark drivers and guards exited zero.

## Dynamic pseudo-class cache membership, 2026-12-15

Change `3f90b92df` checks the retained selector bitmap against a mask
derived from the seven dynamic pseudo-class caches. Selectors without
retained data keep the existing membership checks. Ordinary indexing
still runs for every selector. Guarded `css/pseudo_class_cache_array_test.v`
passed on both paths with the same compiler settings, including nested
membership in `:is(:hover,:focus)` and ordinary bucket coverage.

After a superseded build, the parallel production executable at verified
dirty HEAD `5383bccf1` had SHA-256
`fb5db93e0cf26144c10fff7392fca7e60e31bf7cfae465a8b27a1d2d65b6fcc3`
and build inputs
`c45e0ca9a63ac311eb63567344b3f837a87688fed358d62bada8ef11a82c0011`.
Other hashes remained fixed. Groups C and D repeated A and B's protocols,
respectively, with `VOX_SCAN_ALL_PSEUDO_CLASS_CACHES=1` as control.
Both paths used deferred slots. Separate diagnostics used
`VOX_TRACE_PSEUDO_CACHE_SKIPS=1`. Concurrent changes to image handling
and variation across trials preclude comparing builds for attribution.

| Group | Observations | Median |
| --- | --- | ---: |
| C scan | 938, 1094, 1340, 1006, 1030, 1115, 1093, 975, 982, 1134, 1079, 1214 | 1086 |
| C mask | 947, 1024, 1286, 1033, 1105, 1107, 1050, 1065, 1148, 1216, 1235, 1247 | 1106 |
| C Vox | 1206, 1116, 1055, 1302, 1146, 1163, 1040 | 1146 |
| C Chrome | 1262, 914, 808, 1056, 1038, 1137, 808 | 1038 |
| D scan | 1224, 1266, 1186, 1313, 1240, 1212, 1276, 1252, 1198, 1244, 1173, 1064 | 1232 |
| D mask | 1153, 1331, 1233, 1270, 1311, 1320, 1201, 1391, 1313, 1218, 1219, 1000 | 1251.5 |
| D Vox | 1209, 1205, 1066, 1339, 1803, 1713, 1556 | 1339 |
| D Chrome | 911, 907, 907, 1755, 1679, 1431, 1639 | 1431 |

Both diagnostics counted 28,057 skips. Main-thread rule cache intervals
in millions of instructions were 443.87, 438.48, 441.08 and 439.34 with
the mask versus 449.26, 451.82, 451.91 and 448.31 with the scan. The mask
won only 9/24 launch pairs and regressed in both orders (median paired
regression 39.5 ms, mean 32.29 ms and worst 166 ms). The optimization
was withdrawn and the nested membership test retained.

Loads spanned 12.10–13.76 in C and 12.25–18.57 in D. Experimental Vox
won 3/14 pairs with medians 1,205.5 ms versus Chrome's 1,047 ms. All 74
Vox crops matched the reference. Chrome preserved the same counts with
three distinct PNGs in C and five in D. Browser, test, benchmark and guard
exits were zero.

After withdrawal in `972fe34cf`, the retained regression passed and
the guarded driver ran `--pairs 7 --require-commit 972fe34cf` under
the same conditions, starting with Vox. Parallel production executable
`5f8f094e60eb10c287e29bbf3f5103dbbfe43c5c0c250bd8df181d61c6b4aea8`
had verified dirty HEAD `972fe34cf` and build inputs
`de2cfde374c1617bbf64701d5c7cc882c7a1f876361aef4a4118ec458ea09e52`.
Other hashes stayed fixed. One-minute load ranged from 13.41 to 14.46.

| Browser | Fresh launch through PNG write, ms | Median |
| --- | --- | ---: |
| Vox | 832, 1006, 973, 810, 755, 1008, 907 | 907 |
| Chrome | 689, 756, 765, 740, 661, 797, 692 | 740 |

Chrome won all seven with identical PNGs and unchanged content counts.
All seven Vox crops matched the prior Vox reference. The test, browser
captures, benchmark and guards exited zero.

## DOM sibling order during stylesheet insertion, 2026-12-15

Change `342d66d4c` uses the child indexes maintained by DOM insertion
and removal. Comparing siblings no longer constructs two ancestor lists.
For different branches, the first pair of children below the common
ancestor uses the same index comparison. This removes a quadratic walk
when CSSOM inserts many linked sheets whose owners are siblings.

The first test compile used an attribute record directly. After wrapping
it with `Attr.from_attribute_record`, guarded
`dom/document_position_index_test.v` passed in both modes and
`dom/dom_smoke_test.v` passed by default with arena poisoning, preallocation
and GC disabled. Tests include reordered siblings, attributes, disconnected
nodes, containment and diverging subtrees.

After one superseded build, the parallel production executable at verified
dirty HEAD `2a362ef16` had SHA-256
`9c7c2c4b2df4b301cdda3ae3661083b6b29a3c3d9313cf2b8ddb6e7e6ac75f36`
and build inputs
`c13ab3dc5c24f3533bc6754b23b74297b2f90ac5d11c0e30c3a31a91d2dd55e1`.
Libraries, Chrome and fixture hashes were unchanged. The same binary
used `VOX_WALK_POSITION_SIBLINGS=1` as control.

The exploratory CSS parse trace showed five initial sheets followed by
722 local sheets and one final sheet. Each thread profile had 728 parse
intervals. Summing the 721 gaps between the linked sheets (end of parse
6 to start of 7, through end of 726 to start of 727) includes CSSOM
installation, other work between parses and instrumentation. This
diagnostic excludes parsing and measures only the main thread.

| Main-thread instructions in gaps | Group A | Group B |
| --- | --- | --- |
| Walk | 163630971, 164402184 | 163993100, 164081639 |
| Index | 135023182, 137929573 | 134532786, 135331377 |

The median fell 17.6% from 164.04 to 135.18 million in this interval.
Guarded `tools/measure_discord_chat.py` captures checked identities
around each launch. Each group ran two diagnostics, four profiles, 12
alternating uninstrumented Vox pairs and seven alternating browser pairs.
A began with walk and Vox. B reversed both orders. Times cover fresh
launch through PNG modification in ms, saved chat with author scripts
disabled, unavailable loopback SOCKS, fresh profiles and browser caches,
retained OS caches and 1280×800 at 1×.

| Group | Observations | Median |
| --- | --- | ---: |
| A walk | 1553, 1607, 1792, 1427, 1447, 1802, 1799, 1708, 1842, 2006, 2116, 1896 | 1795.5 |
| A index | 1400, 1514, 2032, 2008, 1610, 1790, 2039, 2195, 1708, 1929, 1637, 2010 | 1859.5 |
| A Vox | 1827, 1860, 1471, 1591, 1625, 1698, 1441 | 1625 |
| A Chrome | 1233, 1117, 1234, 1694, 1240, 1610, 1253 | 1240 |
| B walk | 2934, 3217, 2565, 2038, 1676, 2227, 2226, 2218, 1970, 1516, 1829, 1705 | 2128 |
| B index | 3123, 2152, 2729, 1541, 1748, 1988, 1747, 2101, 1933, 1629, 1724, 1346 | 1840.5 |
| B Vox | 1589, 1577, 1355, 1643, 1870, 1631, 1788 | 1631 |
| B Chrome | 1274, 1358, 1438, 1370, 1483, 1407, 1514 | 1407 |

Both `VOX_TRACE_POSITION_INDEX=1` diagnostics recorded 1,069 indexed
comparisons. Live child indexes and list lengths imply 321,354 avoided
calls to next_sibling(), up to 722 per comparison. Indexed order won
14/24 launch pairs with median paired saving 57 ms, mean saving 61.79 ms
and worst regression 581 ms. Pooled medians were 1,859.5 ms indexed
and 1,835.5 ms walking. The two groups disagreed on timing direction.
One-minute loads ranged from 35.05 to 46.89 in A and 51.68 to 68.51
in B on 18 CPUs. End-to-end acceleration is uncertain.

Vox won 2/14 against Chrome for Testing 159.0.8154.6 with pooled medians
1,628 and 1,364 ms respectively. Chrome reported 723 sheets and 20 message
bodies each time, with four distinct PNGs per group. All 75 Vox crops
including the exploratory capture matched the prior Vox reference.
After the test fixture correction, test, browser, benchmark and guard
exits were zero.

## Reusing an installed CoreText family, 2026-12-15

Three startup samples on the preceding build showed CoreText enumerating
family members during initial style computation. Change `4ac61fbf9`
retains the last successful family name and member array under the
existing CoreText cache lock. Availability and face selection can share
that enumeration. Weight and slant still select individual descriptors
and the requested size still determines metrics. Misses leave the last
successful entry intact. The cache has no separate font-registry change
notification, so changes to an installed family may require a fresh
process to observe.

Guarded `platform/coretext_match_cache_test.v` passed with reuse and with
`VOX_RESCAN_CT_MEMBERS=1`. The tests alternate families, check missing
names and distinguish regular, italic and bold faces and scaled metrics.
`platform/coretext_face_storage_test.v` also passed with the preallocation
compiler, GC disabled and arena poisoning.

The parallel production executable at verified dirty HEAD `4ac61fbf9`
had SHA-256
`819e91fb08c3dd94bdb5883c5b33b1ac93b561df43930d3ac1d656f25a93b81d`
and build inputs
`4d6cd7edc1f5ffdd124c94518f7256d7a9e297174188307c53fa207df3c05128`.
Library, Chrome and fixture hashes were unchanged. Guarded captures via
`tools/measure_discord_chat.py` verified identities around every launch.
Each group ran two diagnostics and four separate instruction profiles
before 12 alternating Vox pairs and seven alternating browser pairs.
A began with rescan and Vox, B reversed both orders. Both diagnostics
with `VOX_TRACE_CT_MEMBERS=1` showed five hits and 37 enumerations with
reuse versus 42 enumerations with the same-binary rescan control.

Times cover fresh launch through PNG modification in ms, saved chat,
author scripts disabled, unavailable loopback SOCKS, fresh browser caches
and profiles, retained OS caches and a 1280×800 document at 1×.

| Group | Observations | Median |
| --- | --- | ---: |
| A rescan | 2138, 1739, 1671, 1725, 1837, 1844, 1942, 1915, 2078, 2211, 2057, 1840 | 1879.5 |
| A reuse | 1613, 1389, 2027, 2044, 2261, 1927, 1784, 1786, 1834, 4863, 1728, 1741 | 1810 |
| A Vox | 2453, 1926, 1945, 2013, 1544, 1729, 1690 | 1926 |
| A Chrome | 2291, 1710, 1830, 1618, 1740, 1539, 1380 | 1710 |
| B rescan | 1487, 1634, 1450, 1852, 1517, 2879, 1356, 1263, 2007, 1945, 2523, 2352 | 1743 |
| B reuse | 1682, 1464, 1584, 1685, 1564, 1495, 1925, 1387, 2228, 1879, 1973, 2515 | 1683.5 |
| B Vox | 2293, 1951, 1907, 1617, 1741, 1806, 1812 | 1812 |
| B Chrome | 1813, 1479, 1624, 1390, 1555, 1523, 1770 | 1555 |

Reuse won 12/24 with median paired saving 9.5 ms, mean regression 46.5 ms
and worst regression 2,652 ms. Pooled medians were 1,785 ms with reuse
and 1,848 ms with rescanning. One-minute loads on 18 logical CPUs ranged
from 38.32 to 51.85 in A and 28.00 to 36.51 in B. The reduced number of
family enumerations is verified. End-to-end acceleration remains uncertain.

Chrome for Testing 159.0.8154.6 won 13/14 browser pairs with pooled median
1,621 ms versus 1,859.5 ms for Vox. Chrome counted 723 sheets and 20
message bodies with three distinct PNGs in A and two in B. All 77 Vox
document crops including the three sampling launches matched the existing
reference. Tests, samplers, captures, drivers and memory guards exited zero.

## Inherited initial values, December 15

Commit `da590d825` keeps the inheritance bit and skips redundant writes
when the parent holds the child's immutable initial pointer. Explicit
declarations, animated parents, inherited computation and font dependencies
keep the general path. Guarded preallocation tests with arena poisoning
passed for computed_property_schedule (both paths) and logical_context_deferred.

The production parallel C receipt had dirty verified HEAD `5c5f45162`,
build inputs `052c500c8041e7bc17783b5d8823f268cb78b541ad31ee4b14433bb676f90a7c`
and executable `b1a3ab85afd5398c3af9204d9ebdb33ab054689e3c3ea529277eff0b7fbd3fc7`.
Library, Chrome, chat and resource hashes above were unchanged. Both guarded
groups used tools/measure_discord_chat.py capture and identity checks around
every launch. Each began with two VOX_TRACE_INHERITED_DEFAULTS launches
(178,322 skips enabled, zero with VOX_RETAIN_GENERAL_INHERITED_DEFAULTS=1)
and four separate thread profiles. The 3,142 style_computed_properties
scopes used 1,097,397,818 / 1,095,703,816 / 1,095,916,051 / 1,094,322,969
instructions in controls and 1,063,404,420 / 1,069,431,660 / 1,066,445,652 /
1,069,637,431 with reuse, down 2.61% on average.

Uninstrumented fresh launch to PNG modification in ms, saved chat at
1280×800 1×, scripts disabled, unavailable loopback SOCKS, fresh profiles
and browser caches, OS caches retained. Pairs alternated, beginning with
control and Vox in A and reversing both in B.

| Group | Observations | Median |
| --- | --- | ---: |
| A control | 4287, 3121, 3270, 3192, 3356, 3991, 3163, 2613, 2954, 2662, 2541, 2256 | 3142 |
| A reuse | 2768, 3253, 3274, 3127, 2942, 3217, 3500, 3032, 3000, 3042, 2209, 2091 | 3037 |
| A Vox | 2513, 3013, 2496, 2520, 2766, 2593, 2416 | 2520 |
| A Chrome | 2119, 1601, 1619, 1475, 1493, 1489, 1424 | 1493 |
| B control | 3446, 3196, 3142, 2706, 2495, 2402, 2376, 2242, 2105, 2061, 3298, 3549 | 2600.5 |
| B reuse | 3435, 2923, 2878, 2499, 2280, 2370, 2440, 2209, 2349, 2575, 2617, 3413 | 2537 |
| B Vox | 2557, 2825, 2722, 2659, 3207, 3207, 2541 | 2722 |
| B Chrome | 2422, 1654, 1778, 1608, 1744, 1890, 1401 | 1744 |

Reuse won 15/24, median paired saving 49 ms, mean 124.2 ms, worst
regression 514 ms. Pooled control and reuse medians were 3037.5 and
2900.5 ms. One-minute loads ranged from 128.25 to 159.41 in A and 79.60
to 103.54 in B on 18 logical CPUs. Contention prevents attributing the
timing difference confidently to reuse. Chrome for Testing 159.0.8154.6
won 14/14 with median 1613.5 ms versus Vox 2626 ms. Chrome reported
723 sheets and 20 message bodies throughout, with three distinct PNGs
per group. All 75 Vox crops including the preliminary profile matched the
existing reference. Captures, drivers and guards exited zero.

## Simple inline declaration blocks, December 15

Commit `57421ed21` uses the existing validated value cache and CSSOM
builder for short inline blocks. Any unsupported declaration sends the
entire block through the tokenizer. Guarded preallocation tests with arena
poisoning passed for simple_declaration_value_reuse on both paths and
parsed_value_cache_lifetime.

Parallel C build, dirty verified HEAD `f9fa50e1b`, input SHA-256
`afa82b35793722500ff84d4df40a52b54f05ede695dd68b7cde30ee6dab63833`,
executable `5595f3d36edeee767d56f60bc6705c126e2c16024ae0f589d14986e94a057bf0`.
Libraries, Chrome, saved chat and resource hashes remained as above.
Both memory-guarded groups used tools/measure_discord_chat.py with identity
checks before and after each capture. VOX_TRACE_SIMPLE_INLINE_BLOCKS=1
reported 277 blocks in each diagnostic launch and zero with control
VOX_TOKENIZE_INLINE_BLOCKS=1. Four separate thread profiles per group
recorded 3,142 style_declaration_inputs calls per load. Control instruction
totals were 519575008, 519676460, 522402605, 518668644 and reuse totals
were 507658957, 509287322, 509526126, 507939341, down 2.21% on average.

Uninstrumented fresh launch to PNG modification in ms, 1280×800 at 1×,
saved chat with author scripts disabled, unavailable loopback SOCKS, fresh
profiles and browser caches, OS caches retained. Alternating pairs started
with control and Vox in A and reversed in B.

| Group | Observations | Median |
| --- | --- | ---: |
| A control | 2704, 2514, 2578, 2139, 2200, 2160, 1836, 1751, 1630, 1471, 1664, 1287 | 1987.5 |
| A reuse | 2401, 2356, 2280, 2149, 1763, 2049, 1760, 1570, 1360, 1315, 1359, 1306 | 1761.5 |
| A Vox | 1276, 1385, 1555, 1189, 1799, 1722, 1389, 1540 | 1464.5 |
| A Chrome | 1463, 1176, 1312, 1055, 1545, 1388, 1089, 1010 | 1244 |
| B control | 1340, 1280, 1621, 1511, 1519, 1252, 1285, 1202, 1639, 1472, 1241, 1345 | 1342.5 |
| B reuse | 1628, 1318, 1490, 1578, 1605, 1160, 1205, 1158, 1321, 1266, 1196, 1224 | 1292 |
| B Vox | 1308, 1505, 1404, 1327, 1305, 1294, 1297, 1293 | 1306.5 |
| B Chrome | 1011, 1148, 1182, 1181, 1028, 1135, 1363, 949 | 1141.5 |

Reuse won 18/24, median paired saving 116 ms, mean 117.7 ms, worst
regression 288 ms. Pooled medians were 1570 ms control and 1425 ms reuse.
One-minute loads on 18 logical CPUs ranged from 53.87 to 98.21 in A and
25.74 to 40.92 in B. The wide variation limits attribution of launch time
to the parser. Chrome for Testing 159.0.8154.6 won 14/16 browser pairs
with median 1162 ms versus Vox 1356 ms. Chrome reported 723 sheets and
20 message bodies throughout, with four distinct PNGs per group. All 77
Vox crops including the preliminary profile matched the prior reference.
Captures, drivers and guards exited zero.

## Inline fetch task storage (withdrawn), December 15

Two of three 1 ms macOS samples on the preceding build showed a heap
collection triggered by an allocation inside map deletion on fetch task
completion. Experiment `173d8ea4c` stored the first two tasks inline.
`VOX_TRACE_FETCH_TASK_STORAGE=1` showed all 28 completions used the new
path in both diagnostic launches. Both controls used the map 28 times
with `VOX_RETAIN_FETCH_TASK_MAP=1`. Separate thread profiles showed one
collection per launch either way. Collection instructions in launch order
were 79,447,370 (map), 71,270,734 and 91,515,550 (inline), 87,119,889 (map).
The allocation site was a poor predictor of savings.

Parallel C build, dirty verified HEAD `1d61cbff7`, input SHA-256
`be3c865a72fa4ea8d7b6ebf12efb11e69cbaee51e95ad7d6aeea336757b3c071`,
executable `affebbd2b0de79df1f5fa2cb861ebb94e14ad1db4c63fe1ad06ce11be2fe631a`.
Library, chat, resource and Chrome hashes were unchanged. Both guarded
groups used tools/measure_discord_chat.py with identity checks before and
after each capture. Separate cumulative profiles through PNG encoding
recorded map totals 9593608610, 9748863576, 9721398872, 9590868579 and
inline totals 9717397149, 9649208038, 9690603669, 9703548828.

Uninstrumented fresh launch to PNG modification in ms, saved chat with
author scripts disabled, 1280×800 at 1×, unavailable loopback SOCKS, fresh
profiles and browser caches, OS caches retained. Alternating pairs began
with map and experimental Vox in A and reversed in B.

| Group | Observations | Median |
| --- | --- | ---: |
| A map | 1727, 1328, 1215, 1212, 1301, 1643, 2007, 1707, 1731, 2144, 1990, 1720 | 1713.5 |
| A inline | 1535, 1270, 1391, 1308, 1273, 1329, 2475, 2007, 1940, 1725, 1446, 1714 | 1490.5 |
| A Vox | 1597, 1703, 1525, 1958, 1812, 2133, 1467, 1233 | 1650 |
| A Chrome | 2443, 1354, 1749, 1646, 1651, 1517, 1210, 1081 | 1581.5 |
| B map | 1405, 1636, 1050, 1011, 1162, 1037, 1508, 1289, 1155, 1016, 1099, 992 | 1127 |
| B inline | 1530, 1489, 1165, 1258, 1346, 1109, 1403, 1153, 1130, 1125, 1092, 1041 | 1159 |
| B Vox | 1608, 1341, 1962, 1852, 1604, 1539, 1496, 1296 | 1571.5 |
| B Chrome | 1149, 1015, 1360, 993, 895, 1787, 2026, 1255 | 1202 |

Inline won 12/24, with paired regressions of 21.5 ms median, 7.0 ms mean
and 468 ms worst. Pooled medians were 1314.5 ms map and 1337.5 ms inline.
One-minute loads on 18 logical CPUs ranged from 35.11 to 42.10 in A and
19.38 to 29.21 in B. Chrome for Testing 159.0.8154.6 won 12/16 with
median 1357 ms versus experimental Vox 1600.5 ms. Chrome counted 723 sheets
and 20 message bodies each time, with five distinct PNGs in A and four
in B. All 84 Vox crops matched the existing reference. Commit `706cc4ddf`
restored the map and kept behavioral tests. Guarded preallocation tests
with arena poisoning passed for fetch/task_storage_test.v on both paths
and after restoration, and fetch/runtime_test.v on the experiment.
Samplers, browsers, drivers and guards exited zero.

## Scheduling inherited initial values (withdrawn), December 15

Experiment `446213dfa` removed unchanged inherited defaults from the
property schedule before computation. Production parallel C, dirty
verified HEAD `243c37fe3`, executable
`ec55ba91c35781a7c19b0d9829469e7003a3b8e13c54bb959a638eed09dfb4e7`,
build inputs `b4cbf4d1710e3eab3ad83be1c4f4ce4a5c9dd6a56687c7b00e06b7f26fb43183`.
Each VOX_TRACE_INHERITED_DEFAULTS diagnostic counted 178,322 prepass
hits or 178,322 individual hits with VOX_RETAIN_INDIVIDUAL_INHERITED_DEFAULTS=1.
Across 3,142 style_computed_properties calls per profile, individual
instruction sums were 1066098732, 1067831645, 1069798864, 1065950434.
Prepass sums were 1038317164, 1041558430, 1041752076, 1038885920.

For both inheritance experiments, guarded tools/measure_discord_chat.py
captures checked the binary, libraries, Chrome, saved chat and resource
hashes before and after each launch. Libraries, Chrome and fixture hashes
matched the previous comparison. Each group ran two path diagnostics,
four separate thread profiles, then uninstrumented alternating pairs,
control and Vox first in A, reversed in B. Times cover fresh launch to
PNG modification in ms, scripts disabled, unavailable loopback SOCKS,
1280×800 document at 1×, fresh browser caches and profiles, OS caches retained.

| Group | Observations | Median |
| --- | --- | ---: |
| A individual | 1559, 1266, 1292, 1416, 1345, 1449, 1386, 1688, 1412, 1556, 1359, 2033 | 1414 |
| A prepass | 1409, 1325, 1475, 1573, 1415, 1877, 1336, 1351, 1415, 1566, 1372, 1559 | 1415 |
| A Vox | 1571, 1409, 1400, 1241, 1193, 1351, 1207, 1385 | 1368 |
| A Chrome | 2214, 1238, 1313, 1113, 1278, 1155, 1152, 1218 | 1228 |
| B individual | 1362, 1348, 1304, 1319, 1306, 1588, 1442, 1667, 1739, 1601, 1415, 1826 | 1428.5 |
| B prepass | 1393, 1429, 1687, 1703, 1328, 1465, 1602, 1694, 1406, 1669, 1748, 1753 | 1635.5 |
| B Vox | 1391, 1306, 1372, 1909, 1659, 1555, 1668, 1425 | 1490 |
| B Chrome | 1227, 1198, 1207, 1968, 1602, 1129, 1405, 1673 | 1316 |

Prepass won 7/24 with paired regressions of 29 ms median, 36.3 ms mean
and 428 ms worst. Pooled medians were 1415.5 ms individual and 1470 ms
prepass. Chrome for Testing 159.0.8154.6 won 12/16, median 1232.5 ms
versus Vox 1395.5 ms. One-minute loads on 18 logical CPUs ranged from
18.71 to 24.50 in A and 18.77 to 24.84 in B. All 77 Vox crops including
the preliminary trace matched the reference. Chrome counted 723 sheets
and 20 message bodies with three distinct PNGs per group. Guarded
computed_property_schedule tests on both paths and logical_context_deferred
passed. Captures, drivers and guards exited zero. Removed in `659745c57`.

## Indexed inheritance flag writes (withdrawn), December 15

Commit `659745c57` used the scheduled longhand index to update inheritance
flags in the existing loop. Production parallel C at dirty verified HEAD
`9433092b0`, executable
`638f6f2bb9c115a25298530caaa620971d648fa62857683bb05f5906de3fbaad`,
build inputs `7dac28604e6afbc2ed9d8b371994603224eb22faf330cf80bb92ad59c1e22b04`.
The diagnostic counted 178,322 unchanged initial values per launch on
both paths. The control selected VOX_RETAIN_INHERITED_FLAG_SETTER=1.
Across 3,142 style_computed_properties calls, control instruction totals
were 1072122286, 1073127726, 1070896802, 1068069584. Indexed totals were
1048195976, 1053862260, 1050913781, 1053061509, down 1.82% on average.

| Group | Launch through PNG modification in ms | Median |
| --- | --- | ---: |
| A setter | 1407, 1537, 1218, 1094, 1167, 1181, 1239, 1089, 1027, 1031, 1184, 1541 | 1182.5 |
| A indexed | 1279, 2211, 1088, 1066, 1030, 1094, 2380, 1266, 967, 940, 2508, 2355 | 1180 |
| A Vox | 1163, 1776, 2795, 2963, 2910, 6110, 5277, 5548 | 2936.5 |
| A Chrome | 3188, 2422, 1970, 1734, 2383, 3252, 3182, 3214 | 2802 |
| B setter | 3437, 2896, 3014, 2629, 2526, 2465, 2281, 2476, 3424, 2933, 2921, 2690 | 2793 |
| B indexed | 3559, 2977, 3900, 2965, 2369, 2796, 2534, 3029, 2937, 2679, 2928, 3660 | 2951 |
| B Vox | 3022, 3343, 2411, 2531, 4313, 3502, 3717, 3645 | 3422.5 |
| B Chrome | 2944, 3291, 1787, 1856, 1601, 2208, 2125, 3884 | 2166.5 |

Indexed won 10/24 with paired regressions of 101.5 ms median, 254.6 ms
mean and 1324 ms worst. Pooled medians were 1911 ms setter and 2444 ms
indexed. Chrome won 13/16 with median 2402.5 ms versus experimental Vox
3182.5 ms. One-minute loads on 18 logical CPUs ranged from 17.01 to
88.90 in A and 99.15 to 173.74 in B. Contention prevents attributing
the timing differences to the code. Neither experiment established a
launch improvement. All 76 Vox document crops matched the prior reference.
Chrome counted 723 sheets and 20 message bodies throughout with five
distinct PNGs in A and four in B. Captures, drivers and guards exited zero.

Guarded preallocation tests with arena poisoning passed for
computed_property_schedule on both paths and computed_mutation_revision.
Commit `5e6a5b283` restored the setter and retained the all-longhand
regression for inheritance bits and revision changes. The restored
schedule tests passed twice.

## Restoring committed layout records, December 15

A 1 ms macOS sample on the preceding build showed arena entry while
carrying committed layout records. Commit `b6ce3dbe8` reuses the previous
slot lookup and skips entering the allocation scope when none of the
three pass maps has a record. Subgrid and retained layout caches still
transfer. Both VOX_TRACE_LAYOUT_RECORD_RESTORE diagnostics counted 7,501
skipped scopes, versus zero with VOX_REPEAT_LAYOUT_RECORD_LOOKUP=1.

Parallel C build at dirty verified HEAD `b6ce3dbe8`, executable
`7ccb987534b26820a37fb42c9abd84ad23d2e072958428bfaf6dc471539ea067`,
build inputs `036357200c72634a314d24300870a2b7a85963f6a6bfa05273e312a445afef79`.
Libraries, Chrome and fixture hashes matched the preceding comparison.
Guarded tools/measure_discord_chat.py captures checked identities before
and after each launch. Separate thread profiles recorded ten layout_geometry
stages per capture. Control instruction sums were 1112988394, 1114972934,
1111269637, 1111207677. Reuse sums were 1112392076, 1114341077, 1108711613,
1105554890. Reuse was lower in all four pairs, down 0.21% on average.

Uninstrumented fresh launch to PNG modification in ms, saved chat,
author scripts disabled, 1280×800 document at 1×, unavailable loopback
SOCKS, fresh profiles and browser caches, OS caches retained. Alternating
pairs began with control and Vox in A and reversed in B.

| Group | Observations | Median |
| --- | --- | ---: |
| A control | 3866, 1916, 1856, 1680, 1756, 1447, 1615, 2721, 2098, 1870, 2072, 1849 | 1863 |
| A reuse | 2158, 2357, 1725, 1749, 1788, 1724, 1870, 1730, 2413, 2032, 1679, 1669 | 1768.5 |
| A Vox | 1861, 1711, 1814, 1864, 1598, 1582, 1485, 1744 | 1727.5 |
| A Chrome | 2093, 1417, 1344, 1805, 1351, 1369, 1511, 1411 | 1414 |
| B control | 1309, 1450, 1491, 1434, 1399, 1565, 1794, 1845, 1395, 1638, 1184, 1200 | 1442 |
| B reuse | 1270, 1325, 1748, 1596, 1460, 1810, 1381, 1626, 1632, 1883, 1211, 1197 | 1528 |
| B Vox | 1112, 1155, 1628, 1881, 2249, 2661, 2871, 2810 | 2065 |
| B Chrome | 955, 935, 1146, 1690, 1539, 1580, 1580, 1522 | 1530.5 |

Reuse won 10/24. Paired results showed a 46.5 ms median regression,
59.0 ms mean saving and 441 ms worst regression. Pooled medians were
1659 ms control and 1724.5 ms reuse. One-minute loads on 18 logical CPUs
ranged from 64.07 to 131.53 in A and 30.25 to 62.01 in B. The reduced
layout work has no established launch speedup. Chrome for Testing
159.0.8154.6 won 14/16 with median 1464 ms versus Vox 1779 ms. Chrome
reported 723 sheets and 20 message bodies throughout, with one distinct
PNG in A and four in B. All 80 Vox document crops including preliminary
profiling and three sampling runs matched the existing reference.

Guarded preallocation tests with arena poisoning passed for
layout/committed_values_lookup_test.v on both paths and
layout/incremental_retained_caches_test.v with reuse. Tests, samplers,
browsers, drivers and guards exited zero.

## Selector name ownership, December 15

Commit `ab4382486` retains the owned slice of a simple selector name
without cloning it a second time. The regression test overwrites the
source buffer and checks the names, lowercase forms, serialization and
source text. Guarded preallocation tests with arena poisoning passed for
simple_selector_construction on both paths and selector_prelude_copy.

Production parallel C at dirty verified HEAD `36964f986`, executable
`24de35833fa99c8c4b593d40230cee937151de25f1e30142bc31cd4ed1e6ff21`,
build inputs `d11772d06ae559249348e12e16ac1d88fbce8c5754d44966d9f6a520f42be0ae`.
Libraries, Chrome, chat and resource hashes matched the preceding comparison.
Guarded tools/measure_discord_chat.py captures checked identities before
and after each launch. Separate VOX_TRACE_SELECTOR_NAME_COPIES diagnostics
recorded 27,909 and 28,091 avoided clones, zero in both controls with
VOX_REPEAT_SELECTOR_NAME_COPY=1. Across 728 css_parsing scopes per load,
thread instruction totals were 1040629831, 1031071871, 1091514139,
1025734348 for control and 1070384762, 1024395470, 1043280886, 1020597619
for reuse. Work on background threads is outside those counts.

Uninstrumented fresh launch to PNG modification in ms, saved chat,
scripts disabled, 1280×800 at 1×, unavailable loopback SOCKS, fresh browser
caches and profiles, retained OS caches. Alternating pairs started with
control and Vox in A and reversed both in B.

| Group | Observations | Median |
| --- | --- | ---: |
| A control | 1540, 2247, 1695, 1847, 1688, 1656, 1589, 1553, 1663, 1490, 1246, 1436 | 1622.5 |
| A reuse | 1668, 1976, 1828, 1561, 1454, 1542, 1607, 1701, 1303, 1409, 1354, 1455 | 1551.5 |
| A Vox | 1194, 1876, 1662, 1477, 1377, 1497, 1673, 1327 | 1487 |
| A Chrome | 1683, 1605, 1582, 1786, 1694, 1413, 1649, 1128 | 1627 |
| B control | 1053, 1180, 1175, 1126, 1626, 1413, 1563, 1307, 1574, 1433, 1298, 1249 | 1302.5 |
| B reuse | 1180, 1225, 1165, 1228, 1174, 1513, 1298, 1323, 1318, 1719, 1448, 1681 | 1308 |
| B Vox | 1245, 1166, 1244, 1200, 1092, 1105, 1234, 1299 | 1217 |
| B Chrome | 1303, 1043, 970, 1010, 957, 989, 1203, 990 | 1000 |

Reuse won 10/24 with median paired regression 18.5 ms, mean saving
21.5 ms and worst regression 432 ms. Pooled medians were 1515 ms control
and 1451 ms reuse. One-minute loads on 18 logical CPUs ranged from
40.36 to 57.95 in A and 29.78 to 43.43 in B. These results leave a
launch speedup uncertain. Chrome for Testing 159.0.8154.6 won 12/16
with median 1253 ms versus Vox 1272 ms and median paired lead 100 ms.
Chrome reported 723 sheets and 20 message bodies throughout with four
distinct PNGs per group. All 77 Vox document crops including the preliminary
profile matched the prior reference. Browsers, drivers and guards exited zero.

A separate guarded preallocation probe built `article`, `.MessageText_0123456`,
`#root` and `.card.item > section.Child` 1,000 times apiece with
simple_owned_selector in a fresh arena. Both runs returned 58,000 source
bytes and exited zero. Arena usage grew by 2,127,995 bytes for control
and 2,079,990 for reuse, a 2.26% reduction on this small selector mix.
This measures allocation in the probe only.

## Single-pass selector serialization, December 15

Commit `5941f2876` validates and writes short selector text in one pass,
reserving space for the terminator. On unsupported tokens or overflow
the parser discards the partial buffer and uses the full serializer.
Guarded preallocation tests with arena poisoning passed for
selector_prelude_copy on both paths and simple_selector_construction.
The capacity tests check guard bytes, exact fits, nested punctuation and
non-ASCII input.

Production parallel C at dirty verified HEAD `5941f2876`, executable
`37a01decd73a05c968bf3cf05006b737a42dc19538f5fa00dec988dc0160b175`,
build inputs `8d090d78620493347284430d4639b7b00450fec268734df5929f585f92c66873`.
Libraries, Chrome, saved chat and resource hashes matched the preceding
comparison. Guarded tools/measure_discord_chat.py captures checked identities
before and after each launch. Both VOX_TRACE_SELECTOR_PRELUDE_WRITES
diagnostics logged 29,045 single-pass writes and both controls with
VOX_MEASURE_SELECTOR_PRELUDE_FIRST=1 logged zero. Across 728 css_parsing
scopes per load, thread instruction totals were 1032515989, 1057777389,
1028756548, 1030430475 for control and 1032294642, 1070744953, 1026238434,
1032433164 for single pass. These profiles exclude background work and
show no consistent reduction across the complete CSS parsing stage.

Uninstrumented fresh launch to PNG modification in ms, saved chat,
scripts disabled, 1280×800 at 1×, unavailable loopback SOCKS, fresh browser
profiles and caches, OS caches retained. Alternating pairs started with
control and Vox in A and reversed in B.

| Group | Observations | Median |
| --- | --- | ---: |
| A control | 1345, 1490, 1577, 1561, 1473, 1329, 1264, 1344, 1244, 1174, 1249, 1116 | 1336.5 |
| A single | 1453, 1458, 1487, 1692, 1340, 1411, 1277, 1321, 1157, 1137, 1148, 1103 | 1330.5 |
| A Vox | 1159, 1180, 1430, 1583, 1822, 1425, 1580, 1341 | 1427.5 |
| A Chrome | 1505, 975, 1583, 1432, 1591, 1391, 1394, 1236 | 1413 |
| B control | 1542, 1595, 1800, 1722, 2066, 2118, 2870, 2746, 2074, 2213, 4078, 3559 | 2096 |
| B single | 1172, 1697, 1583, 1641, 2091, 1891, 2032, 2392, 1946, 2356, 3215, 2037 | 1989 |
| B Vox | 2368, 2205, 1986, 2094, 2214, 2176, 1437, 1505 | 2135 |
| B Chrome | 1570, 1369, 1643, 1485, 1408, 1406, 1512, 1251 | 1446.5 |

Single pass won 17/24 with median paired saving 84 ms, mean saving
188 ms and worst regression 143 ms. Pooled medians were 1569 ms control
and 1535 ms single pass. One-minute loads on 18 logical CPUs ranged from
49.05 to 71.54 in A and 40.35 to 146.27 in B. Contention and widely
varying controls prevent attributing the launch difference confidently.
Chrome for Testing 159.0.8154.6 won 13/16 with median 1420 ms versus
Vox 1581.5 ms and median paired lead 218 ms. Chrome counted 723 sheets
and 20 message bodies throughout, with four distinct PNGs in A and three
in B. All 77 Vox document crops including the preliminary profile matched
the existing reference. Browsers, drivers and guards exited zero.

A separate guarded preallocation probe in a non-production test binary
measured thread instructions for 10,000 direct_selector_prelude_text calls
per pretokenized input. It checked the sum of returned lengths with
tracing disabled. Both runs exited zero.

| Selector | Control | Single pass |
| --- | ---: | ---: |
| `.card` | 12608997 | 10345421 |
| `.MessageText_0123456` | 12845758 | 10564408 |
| `#root` | 10391789 | 8931789 |
| `.card.item > section.Child` | 40289459 | 29154432 |
| `:is(.one,:not(.two))` | 39422804 | 28326450 |
| `a[title="abc"]` | 28375603 | 21124576 |

The 24.7% reduction from 143,934,410 to 108,447,076 instructions applies
only to this serialization loop.

## Plain DOM type queries, December 15

Commit `c25327d76` accepts a matching local name without repeating the
compound match when a DOM query consists of one case-invariant type and
has default or wildcard namespace. Guarded preallocation tests with arena
poisoning passed for independent_dom_query on both paths. The standalone
leaf_query_walk invocation failed to compile because its helpers live in
independent_dom_query_test.v. Running both in a combined test file passed.

Production parallel C, verified dirty HEAD `c25327d76`, executable
`951fc3f5771df164afc68727e002e8be1939555f496bb449b579653eae0d0e57`,
build inputs `22ebefda709cbc10a551930eff0bf756e3667608f3ddf8326d56b729019de542`.
The guarded tools/measure_discord_chat.py captures checked identities
before and after every launch. Both groups used the same libraries,
Chrome for Testing 159.0.8154.6, saved chat and resources. Fresh profiles,
JavaScript disabled, offline loopback SOCKS, OS caches retained, 1280×800
at 1×, fresh launch through PNG modification. A started timing with the
control and Vox respectively. B reversed both alternating orders.

Separate VOX_TRACE_DIRECT_TAG_QUERIES runs counted 3,493 matches each
(3,318 link), zero with VOX_RETAIN_GENERAL_TAG_QUERIES=1. Over 20
dom_independent_tag_query scopes per profile, control thread instructions
were 22994697, 23057231, 22979857, 22994271 and direct were 21947006,
21934105, 21948701, 21931280. The 4.6% reduction is local to these
walks. For scale, the last profile spent 4,864,360,372 thread instructions
in style_construction alone.

| Unprofiled launch | Milliseconds in run order | Median |
| --- | --- | ---: |
| A control | 1221, 1219, 1243, 1217, 1230, 1100, 1055, 1048, 1069, 1171, 1201, 1210 | 1205.5 |
| A direct | 1159, 1166, 1190, 1203, 1182, 1099, 1194, 1168, 1064, 1051, 1173, 1142 | 1167 |
| B control | 1045, 1029, 1054, 1045, 1235, 1216, 1139, 1159, 1788, 1828, 1336, 2186 | 1187.5 |
| B direct | 1014, 1054, 1055, 1025, 1049, 1243, 1293, 1164, 1329, 1510, 1173, 1616 | 1168.5 |
| A Vox | 1169, 1234, 1139, 2064, 2830, 1210, 1063, 1785 | 1222 |
| A Chrome | 1360, 1004, 993, 949, 1601, 929, 1188, 1133 | 1068.5 |
| B Vox | 1271, 2391, 1883, 1499, 1678, 1733, 1928, 1877 | 1805 |
| B Chrome | 1069, 1230, 1292, 1294, 1375, 1195, 1210, 1131 | 1220 |

Direct won 17/24 with pooled medians 1167 vs 1205.5 ms, paired savings
29.5 ms median and 72 ms mean, worst regression 154 ms. One-minute
load ranged from 22.81 to 30.73 in A and 24.23 to 57.66 in B on 18
logical CPUs. Contention and control variation make launch attribution
uncertain. Chrome won 14/16 with median 1191.5 vs Vox 1705.5 ms and
paired median lead 420.5 ms. Chrome counted 723 sheets and 20 message
bodies throughout, with four distinct PNGs in A and five in B. All 77
Vox document crops including the preliminary profile matched the existing
reference. All benchmark browsers, drivers and guards exited zero.

## Plain CSS variable validation, December 15

Commit `82ec73964` recognizes a sole var() with one valid custom-property
identifier at both substitution validation entry points. The recursive
parser handles other inputs. An initial C compilation failed on a nested
sum-type field access. Using the ComponentValue accessors fixed it.
Guarded preallocation tests with arena poisoning passed for
arbitrary_substitution_presence with both paths and for
substitution_validation_storage. Differential cases compare errors and
accumulated flags, including invalid names and malformed fallbacks.

Separate guarded non-production preallocation probes with arena poisoning
and tracing off measured thread instructions for 10,000 validations of
each pretokenized input. Both checked the flag count and exited zero.

| Input | Control | Direct |
| --- | ---: | ---: |
| var(--foreground) | 188863437 | 12601702 |
| VAR(--Color) | 189949479 | 13451791 |
| var(--x, red) | 230113786 | 234669309 |
| calc(1px + var(--x)) | 207022060 | 207530589 |
| rgb(1 2 3) | 159169408 | 161340185 |

Parallel production C, verified dirty HEAD `82ec73964`, executable
`52726c1da85351212e487db4c6417500586b4e79105c7b3a29cd6f27ff63ecb8`,
build inputs `568a78e71e8d052f61342097f9698056d97e712e006b0f5fde94e9610c92244c`.
Guarded tools/measure_discord_chat.py captures checked hashes before and
after each launch. Library, Chrome, chat and asset hashes matched the
preceding comparison. Fresh processes and profiles, OS caches retained,
offline loopback SOCKS, JavaScript disabled, 1280×800 at 1× from launch
through PNG modification. A started timing with control and Vox,
B reversed both alternating orders.

Separate VOX_TRACE_VAR_VALIDATION runs each recorded 1,599 direct checks
and zero with VOX_RETAIN_VAR_VALIDATION_WORKSPACE=1. Thread instructions
for style_declaration_inputs were 507348264, 509147294, 507122468,
510456551 control and 504447408, 506431672, 504311339, 506480345 direct.
The broader style_construction ranges overlapped.

| Unprofiled launch | Milliseconds in run order | Median |
| --- | --- | ---: |
| A control | 1009, 974, 1047, 1014, 962, 1003, 971, 938, 1015, 1026, 1033, 1065 | 1011.5 |
| A direct | 992, 953, 1043, 1033, 965, 1002, 939, 930, 1008, 1015, 1064, 1046 | 1005 |
| B control | 1024, 1044, 1018, 1096, 1035, 1036, 1093, 1031, 1115, 1157, 1255, 1087 | 1065.5 |
| B direct | 1007, 1021, 1014, 1004, 1015, 1126, 1112, 1054, 1183, 1132, 1194, 1087 | 1070.5 |
| A Vox | 1065, 1158, 1106, 1028, 1002, 1004, 1037, 1052 | 1044.5 |
| A Chrome | 1228, 963, 878, 791, 776, 788, 796, 852 | 824 |
| B Vox | 1276, 1096, 1113, 1039, 1106, 1109, 1126, 1054 | 1107.5 |
| B Chrome | 1057, 1055, 967, 866, 965, 914, 938, 928 | 951.5 |

Direct won 16/24 with one tie, pooled medians 1018 vs 1032 ms,
paired savings 7.5 ms median and 4.54 ms mean, worst regression 90 ms.
One-minute load on 18 logical CPUs ranged from 15.14 to 20.21 in A
and 14.22 to 20.39 in B. The reversal in group medians and host
variation leave launch gains uncertain. Chrome for Testing 159.0.8154.6
won 15/16 with median 921 vs Vox 1080.5 ms and paired median lead
195 ms. Chrome counted 723 sheets and 20 message bodies throughout,
with three distinct PNGs in A and two in B. All 77 Vox document crops
including the preliminary profile matched the existing reference.
Benchmark browsers, drivers and guards exited zero.

## Document root parent check (withdrawn), December 15

Experiment `de223b6a0` rejected detached and nested elements before
scanning the document children for the first element. It lost 17/24
paired launches. Commit `631e65148` restored the original implementation
and kept the test for reparenting with a leading comment. Guarded
preallocation tests with arena poisoning passed for document_element_identity
on both paths and after restoration, and sparse_rule_bucket on the candidate.

Two isolated guarded non-production preallocation probes measured 100,000
calls per case with tracing off and verified the number of matches.
Thread instructions changed from 31,495,410 to 6,101,792 for a nested
element, 31,418,629 to 4,801,792 for a detached element and 32,001,393
to 34,414,743 for the actual root. Both probes exited zero.

Parallel production C, verified dirty HEAD `1d11bc23b`, executable
`6f7f5c784901c57233f1e3f18012e4921ab670954cf2d3e1a0d5886b964c1312`,
build inputs `f6695b34a3deff8d77157d6f5d8278631add6c50836cfcf9ebbe147b46f997b9`.
Guarded tools/measure_discord_chat.py captures verified hashes around
each launch. Libraries, Chrome, chat and assets matched the preceding
comparison. Separate VOX_TRACE_ROOT_PARENT diagnostics counted 34,653
skips each, zero with VOX_SCAN_DOCUMENT_FOR_ALL_ELEMENTS=1. Four thread
profiles per group showed overlapping recursive style update counts.

Fresh launch through PNG modification, private profiles, OS caches
retained, offline loopback SOCKS, JavaScript disabled, 1280×800 at 1×.
A started timing with control and Vox. B reversed both alternating orders.

| Unprofiled launch | Milliseconds in run order | Median |
| --- | --- | ---: |
| A control | 1487, 1676, 1915, 1504, 1581, 1681, 1575, 1547, 1338, 1593, 1816, 1446 | 1578 |
| A parent check | 1558, 1661, 1673, 1394, 1591, 1403, 1593, 1451, 1399, 1647, 1587, 1656 | 1589 |
| A Vox | 1302, 1484, 1487, 1246, 1543, 1428, 1365, 1370 | 1399 |
| A Chrome | 1458, 1145, 1155, 981, 1327, 1161, 1159, 1022 | 1157 |
| B control | 1155, 1324, 1261, 1367, 1388, 1352, 1168, 1197, 1379, 1410, 1564, 1230 | 1338 |
| B parent check | 1052, 1435, 1282, 1448, 1425, 1374, 1258, 1343, 1386, 1426, 1627, 1273 | 1380 |
| B Vox | 1369, 1361, 1336, 1126, 1389, 1291, 1304, 1309 | 1322.5 |
| B Chrome | 1127, 1247, 1084, 1124, 1464, 1192, 1037, 1173 | 1150 |

The parent check won 6/12 in A and 1/12 in B. Pooled medians were
1428 ms control and 1430.5 ms candidate. Median paired regression was
21.5 ms, worst regression 210 ms and mean saving 0.5 ms. One-minute
load ranged from 49.38 to 67.50 in A and 35.54 to 42.38 in B on 18
logical CPUs. Contention limits attribution. Chrome for Testing
159.0.8154.6 won 14/16 with median 1157 vs candidate Vox 1363 ms and
median paired lead 229 ms. Chrome counted 723 sheets and 20 message
bodies throughout, with four distinct PNGs in A and five in B. All
77 Vox document crops including the preliminary profile matched the
existing reference. All benchmark browsers, drivers and guards exited
zero. These timings describe the experimental binary before restoration.

## Deferred CSS variable tokens, December 15

Commit `bca371e8e` constructs the three token spans for a single ASCII
var(--name) reference in deferred custom property blocks. Other syntax
uses the existing tokenizer. Guarded preallocation tests with arena
poisoning passed for borrowed_token_spelling and deferred_declarations on
both paths. They check exact positions and independent retained values.
The initial macOS sample attempt exited 255 because it could not attach.
The browser timing trace completed. Production profiles below used Vox
thread counters separately from launch timing.

Guarded non-production preallocation probes with tracing off checked
argument counts for 10,000 calls to DeferredCustomTokens.parse per input.
Both exited zero. Fallback cases added 0.9–2.7% to these instruction counts.

| Input | Control | Direct enabled |
| --- | ---: | ---: |
| var(--foreground) | 147135692 | 46163367 |
| var(--x, red) | 209015732 | 214594043 |
| calc(1px + var(--x)) | 319938591 | 322973811 |
| rgb(1 2 3) | 248587993 | 252016897 |

Parallel production C, verified dirty HEAD `43358e00d`, executable
`f2484bbf384fe53bded2c3e7153e20c4999f3792f4f8a808b83cb1db76c22838`,
build inputs `99e3a8b0d0cf902970d05273cf46681c474169c0d292997f6f60b4285d58dcf4`.
Guarded tools/measure_discord_chat.py captures verified hashes around
each launch. Libraries, Chrome, chat and assets matched the preceding
comparison. Separate VOX_TRACE_VAR_TOKENS diagnostics counted 755 direct
conversions each, zero with VOX_TOKENIZE_PLAIN_VAR_REFERENCES=1.
Over 3,142 style_declaration_inputs intervals per profile, control thread
instruction totals were 507190893, 504802769, 506390133, 507634779 and
direct totals were 504426464, 504940334, 501821536, 500532438. The mean
fell 0.71%. The largest interval averaged 227901929 vs 224855714.

Fresh launch through PNG modification, private profiles, OS caches
retained, offline loopback SOCKS, JavaScript disabled, 1280×800 at 1×.
A started timing with control and Vox. B reversed both alternating orders.

| Unprofiled launch | Milliseconds in run order | Median |
| --- | --- | ---: |
| A control | 1233, 1388, 1658, 1536, 1531, 1678, 1544, 1652, 1545, 1598, 1496, 1335 | 1540 |
| A direct | 1363, 1404, 1558, 1468, 1496, 1678, 1728, 1630, 1515, 1736, 1443, 1377 | 1505.5 |
| A Vox | 1414, 1375, 1516, 1470, 1628, 1757, 1525, 1652 | 1520.5 |
| A Chrome | 1644, 1262, 1356, 1330, 1122, 1280, 1325, 1458 | 1327.5 |
| B control | 1728, 1618, 1912, 1633, 1479, 1543, 1690, 1594, 1315, 1386, 1438, 1317 | 1568.5 |
| B direct | 1702, 1695, 1562, 1417, 1430, 1660, 1691, 1615, 1717, 1391, 1362, 1329 | 1588.5 |
| B Vox | 1393, 1310, 1336, 1453, 1494, 1475, 1375, 1358 | 1384 |
| B Chrome | 1284, 1019, 1039, 1166, 1285, 1191, 1266, 1277 | 1228.5 |

Direct won 11/24 with one tie. Pooled medians were 1543.5 ms control
and 1536.5 ms direct. Paired regressions were 0.5 ms median, 5 ms mean
and 402 ms worst. One-minute load ranged from 52.12 to 60.99 in A and
49.43 to 65.37 in B on 18 logical CPUs. No launch gain is established.
Chrome for Testing 159.0.8154.6 won 15/16 with median 1278.5 vs Vox
1461.5 ms and median paired lead 197 ms. Chrome counted 723 sheets
and 20 message bodies throughout, with four distinct PNGs in A and
three in B. All 77 Vox document crops including the preliminary capture
matched the existing reference. Benchmark browsers, drivers and guards
exited zero.

## Narrow partial border surfaces (withdrawn), December 15

A preliminary VOX_LEAF_TIMING_DIAGNOSTICS run timed command 7 at
18,910 µs of 187,901 µs replay. Replacing rounded clips with a solid
rectangle changed one green channel from 24 to 25 in the translucent
backdrop test. That local experiment was discarded. Commit `dee418ecd`
kept the clips and narrowed the GPU target on straight tiles. Commit
`9cccd3dca` restored the original sizing after the comparison below and
kept the wide-tile test. Guarded ggshape/leaf_region_darwin_test.v
passed with both surface widths and after restoration at 1× and 2×
with and without multisampling. The initial standalone link lacked two
host symbols. The staged preallocation flags and linker options from
Partial border tile transfers above resolved them.

Parallel production C, verified dirty HEAD `69367ca61`, executable
`8dfe14a0f7897a34e812831efb70cbd6766a825ba0d94bab8d8db2b7603445a3`,
build inputs `e54f450b7913bd6e81c4a500b80c59769984382fd4749a42d5908ee22a80c9c9`.
Guarded tools/measure_discord_chat.py captures verified hashes around
every launch. Libraries, Chrome, chat and assets matched the prior
comparison. VOX_TRACE_BORDER_TRANSFERS showed two 1280 to 128 reductions
per diagnostic launch and none with VOX_RETAIN_FULL_BORDER_SURFACES=1.
Separate leaf timings in µs for command 7 were 16404, 18367, 17371,
17493 full and 19736, 18120, 20564, 16928 narrow. Medians were 17432
and 18928 respectively.

Fresh launch through PNG modification, private profiles, OS caches
retained, offline loopback SOCKS, JavaScript disabled, 1280×800 at 1×.
A started timing with control and Vox. B reversed both alternating orders.

| Unprofiled launch | Milliseconds in run order | Median |
| --- | --- | ---: |
| A full | 1420, 1285, 1358, 1297, 1339, 1822, 1639, 1312, 1270, 1277, 1381, 1581 | 1348.5 |
| A narrow | 1371, 1389, 1400, 1350, 1336, 1826, 1510, 1477, 1418, 1423, 1603, 1407 | 1412.5 |
| A Vox | 1321, 1434, 1677, 1475, 1696, 1801, 1543, 1553 | 1548 |
| A Chrome | 1865, 1273, 1208, 1250, 1351, 1330, 1295, 1181 | 1284 |
| B full | 1599, 1758, 1391, 1724, 1852, 1929, 1567, 1788, 1927, 1418, 2185, 1553 | 1741 |
| B narrow | 1477, 1494, 1447, 1573, 1554, 1610, 1639, 1564, 1517, 1629, 1929, 1564 | 1564 |
| B Vox | 1866, 2231, 1911, 1884, 2201, 1994, 2262, 2179 | 2086.5 |
| B Chrome | 1577, 1313, 1511, 1926, 1261, 1512, 1493, 1335 | 1502 |

Narrow won 4/12 in A and 8/12 in B. Pooled medians were 1560 ms full
and 1502 ms narrow. Paired median regression was 0.5 ms, mean saving
48.54 ms and worst regression 222 ms. One-minute load ranged from
28.07 to 32.34 in A and 28.55 to 48.78 in B on 18 logical CPUs.
Variation and contention prevent attributing a launch gain. Chrome
for Testing 159.0.8154.6 won 14/16 with median 1332.5 vs experimental
Vox 1833.5 ms and median paired lead 386 ms. Chrome counted 723
sheets and 20 message bodies throughout, with three distinct PNGs per
group. All 79 Vox document crops including the three preliminary
captures matched the existing reference. Benchmark browsers, drivers
and guards exited zero. Timings precede restoration.

## Transparent rows in SVG mask placements, December 15

Commit `8fe5c3785` uses the existing conversion scan to omit transparent
trailing rows from large, sparse, integral 1× and 2× mask placements.
It preserves the top edge and four logical pixels of transparent margin.
Shared rasters keep their original dimensions. Cropping reduces the area
composited and may retain the original backing allocation.

The first native test exited 134 because its 512×256 alpha image was
at the small-mask cutoff. The corrected 640×256 fixture exercises the
crop. Guarded native_svg_mask_layer_test.c and native_svg_mask_pixels_test.c
passed with clang -O2 -Wall -Wextra -Werror -Wno-unused-function on the
default, VOX_FULL_MASK_PLACEMENT=1 and VOX_FULL_MASK_ROWS=1 paths.
Pixel comparisons cover alpha and luminance clips and layers with
integer and fractional origins at both scales.

Parallel production C, verified dirty HEAD `10c2e5c00`, executable
`2a738f2d2262961e24e28d95661a68b553d7d5a60a59d4646ac814419f63a108`,
build inputs `b5569eefdcf249b32d0cb597d83a0a0ba8d286a270786c5b73a1da036250ac92`.
Guarded tools/measure_discord_chat.py captures verified hashes around
every launch. Libraries, Chrome, chat and assets matched the preceding
comparison. Both VOX_MASK_ROWS_TRACE runs trimmed 27 mask placements
from 15,191,385 to 1,471,195 pixels. Neither full-placement control
trimmed any. Separate instrumented captures measured the following.

| Order | Replay µs | Process instructions through PNG encoding |
| --- | ---: | ---: |
| A full | 183263 | 9597429647 |
| A trimmed | 146263 | 9533364506 |
| A trimmed | 152427 | 9484468384 |
| A full | 164748 | 9613505487 |
| B trimmed | 128743 | 9443403068 |
| B full | 147621 | 9577730358 |
| B full | 146566 | 9663445709 |
| B trimmed | 147587 | 9483383461 |

Fresh launch through PNG modification, private profiles, OS caches
retained, offline loopback SOCKS, JavaScript disabled, 1280×800 at 1×.
A started timing with control and Vox. B reversed both alternating orders.

| Unprofiled launch | Milliseconds in run order | Median |
| --- | --- | ---: |
| A full | 1050, 940, 901, 956, 874, 891, 960, 852, 862, 831, 857, 954 | 896 |
| A trimmed | 1102, 967, 849, 895, 773, 823, 892, 807, 936, 883, 840, 899 | 887.5 |
| A Vox | 890, 960, 913, 1245, 1034, 1050, 974, 997 | 985.5 |
| A Chrome | 1064, 800, 783, 842, 821, 826, 682, 737 | 810.5 |
| B full | 967, 946, 942, 950, 996, 975, 1019, 1025, 911, 951, 980, 1062 | 971 |
| B trimmed | 1007, 962, 1032, 917, 981, 945, 1057, 981, 938, 1008, 977, 1017 | 981 |
| B Vox | 952, 935, 1342, 1268, 1275, 1331, 1274, 1310 | 1274.5 |
| B Chrome | 810, 824, 1436, 1038, 1255, 1241, 1250, 1135 | 1188 |

Trimmed won 14/24 with pooled medians 941.5 vs 950.5 ms. Paired
savings were 16 ms median and 6.83 ms mean, worst regression 90 ms.
One-minute load ranged from 16.03 to 21.66 in A and 13.63 to 19.14
in B on 18 logical CPUs. The group medians moved in opposite directions,
so a consistent launch gain remains uncertain. Chrome for Testing
159.0.8154.6 won 14/16 with median 834 vs Vox 1042 ms and median
paired lead 151 ms. Chrome counted 723 sheets and 20 message bodies
throughout, with four distinct PNGs per group. All 78 Vox document
crops including two preliminary traces matched the existing reference.
Benchmark browsers, drivers and guards exited zero.

## Bounding SVG masks before allocation, December 15

Commit `7c71b6f21` bounds fallback mask bitmap height before Quartz
allocation using the solid fill paths' transformed endpoints and
Bézier controls. The top edge stays fixed. The check requires integral
1× or 2× placement, a large bitmap, and more than half its rows unused.
Strokes, images, filters and unsupported geometry retain full storage.
The preceding conversion-time crop remains available.

Guarded native_svg_mask_layer_test.c and native_svg_mask_pixels_test.c
passed with clang -O2 -Wall -Wextra -Werror -Wno-unused-function.
The new tests cover control points, scroll and page offsets, scaling,
fractional placement, dense ink, skew, invalid coordinates and arcs.

Parallel production C, verified dirty HEAD `7c71b6f21`, executable
`5ea61a5033ef29c81536291b95892a40829a0ed5176ed7b6297946b52d98a0a5`,
build inputs `b1342f54ed6b09377d021655840bd41db344b26f704ebefcc184a073654c09ec`.
Guarded tools/measure_discord_chat.py captures verified hashes before
and after every launch. Libraries, Chrome, chat and assets matched the
preceding comparison. Both VOX_MASK_ROWS_TRACE runs reduced 26 allocations
from 14,584,185 to 1,480,050 pixels, saving 52,416,540 requested RGBA
bytes cumulatively. Peak resident memory was not measured by this count.
VOX_FULL_SVG_MASK_BITMAP=1 disabled the check in both controls. Separate
instrumented captures measured replay and process instructions.

| Order | Replay µs | Process instructions through PNG encoding |
| --- | ---: | ---: |
| A full | 159277 | 9512979987 |
| A bounded | 139407 | 9446332319 |
| A bounded | 156101 | 9395961052 |
| A full | 160414 | 9503234168 |
| B bounded | 178487 | 9438941263 |
| B full | 185455 | 9627391596 |
| B full | 199186 | 9459632718 |
| B bounded | 177998 | 9419212200 |

Fresh launch through PNG modification, private profiles, OS caches
retained, offline loopback SOCKS, JavaScript disabled, 1280×800 at 1×.
A started timing with control and Vox. B reversed both alternating orders.

| Unprofiled launch | Milliseconds in run order | Median |
| --- | --- | ---: |
| A full | 1228, 1148, 1145, 1091, 1266, 1090, 1099, 1304, 1194, 1122, 1117, 1133 | 1139 |
| A bounded | 1116, 1081, 1111, 1075, 1192, 1117, 1094, 1119, 1113, 1086, 1172, 1136 | 1114.5 |
| A Vox | 1140, 1119, 1021, 1051, 1085, 1127, 1078, 1133 | 1102 |
| A Chrome | 1359, 919, 877, 904, 921, 920, 956, 997 | 920.5 |
| B full | 1292, 1353, 1247, 1107, 937, 954, 1013, 1062, 1180, 1171, 1040, 915 | 1084.5 |
| B bounded | 1400, 1366, 1398, 1007, 1010, 999, 944, 999, 1057, 1179, 1181, 903 | 1033.5 |
| B Vox | 937, 908, 1239, 1170, 1103, 1173, 947, 987 | 1045 |
| B Chrome | 786, 835, 1003, 867, 939, 966, 804, 858 | 862.5 |

Bounded won 14/24 with pooled medians 1112 vs 1127.5 ms. Paired
savings were 14 ms median and 14.71 ms mean, worst regression 151 ms.
One-minute load ranged from 14.59 to 16.19 in A and 18.74 to 21.78
in B on 18 logical CPUs. A won 9/12 but B won only 5/12 and averaged
14.33 ms slower. Launch gains remain uncertain. Chrome for Testing
159.0.8154.6 won 15/16 with median 919.5 vs Vox 1094 ms and median
paired lead 149 ms. Chrome counted 723 sheets and 20 message bodies
throughout, with four distinct PNGs per group. All 76 Vox document
crops matched the existing reference. Benchmark browsers, drivers and
guards exited zero.

## Empty CSS subject masks (withdrawn), December 15

Three 1 ms samples reached style_scope_add_masked_other_rules on
`7c71b6f21`. A separate trace counted 4,940,867,688 instructions
between unsized_script_images and build_boxes out of 9,359,662,506
through PNG encoding. This interval includes other style and layout work.

Experiment `bb2492381` retained an ordered list of unmasked rules.
When the subject matched no indexed alternatives it checked the live
pointer vector and visited just that list. The first diagnostic hit kept
42 of 45 rules. The same binary with VOX_SCAN_EMPTY_SUBJECT_MASKS=1
scanned the split vectors, so this comparison isolates the shortcut
and excludes the cost difference from the original storage layout.

Parallel production C, verified dirty HEAD `8c2f62ec9`, executable
`7cb5115229100461ce7d836db9bbb22f08a958ac79cf9ec44d27146ec0020a19`,
inputs `5eadee22e7e3bf71ed3772a6f0d47b3455c22ca76762250b8cde4ade9fa56ded`.
Libraries, Chrome, chat and assets matched the previous comparison.
Guarded tools/measure_discord_chat.py captures checked identity around
each launch. A preliminary control recorded 9,472,161,976 instructions
before the driver failed while reading the pixel checker’s environment.
Its crop was verified separately. After fixing the driver, instrumented
process counts through encoding were 9,465,818,950 scan, 9,453,566,108
shortcut, 9,455,676,474 shortcut and 9,455,389,272 scan.

Fresh launch through PNG modification, private profiles, OS caches
retained, offline loopback SOCKS, scripts disabled, 1280×800 at 1×.
Pairs alternated starting with scan and then with Vox against Chrome.

| Unprofiled launch | Milliseconds in run order | Median |
| --- | --- | ---: |
| Scan | 2062, 1518, 1565, 2117, 2385, 2438, 2003, 2823, 2369, 1973 | 2089.5 |
| Shortcut | 2034, 1852, 1905, 1860, 2326, 2260, 2553, 2124, 2050, 1890 | 2042 |
| Vox with shortcut | 1642, 1605, 1843, 1548, 1734, 1337, 1372, 1531 | 1576.5 |
| Chrome for Testing 159.0.8154.6 | 1760, 1187, 1674, 1348, 1153, 1281, 1303, 1391 | 1325.5 |

Shortcut won 7/10 with median paired saving 71 ms, mean 39.9 ms
and worst regression 550 ms. One-minute load ranged from 74.47 to
110.91 during controls and 110.91 to 195.82 against Chrome on 18 CPUs.
The mixed instruction deltas and contention leave the speedup unresolved.
Removed the extra cache in `fb93a958c`. Chrome won 7/8 with median paired lead 154.5 ms,
723 sheets and 20 message bodies throughout, three PNG hashes. All 37
Vox crops including diagnostics matched the pre-change RGBA baseline
at y=60 (`52f5d26c22bb31857f3d6765d69b1b3c4a4995436a2b76152997a2a53d076c63`).
Completed cohort browsers, driver and guard exited zero. Timings precede
restoration and do not measure live Discord.

Retained the order, 64-bit overflow and replacement test. Its initial
assertion used u32 instead of uint and failed. After correction, guarded
`v -memory-limit 10G -enable-globals css/disjunctive_subject_masks_test.v`
passed with V 837e39b in default GC and with `-gc none` on the experiment,
and in default GC after restoration.

## Classifying initial resource requests once, December 15

Commit `04ce757f1` skips empty request classifications and SVG discovery
without candidate URLs. The initial fetch uses the type map already
computed during discovery. Cached responses still need classification
even without URLs to fetch. After style installation the foreground
pass still checks current roles. No request filter or stylesheet
installation was removed. The saved HTML contains 1,106 link tags.

The shared parallel production build picked up the edit before commit.
Verified dirty HEAD `068df5444`, build inputs
`d3159c2c913d81054f7a276603a68cdae21c1c5c633dfb8b1b2d7d7af38294d3`,
executable
`a13d742c04b184db44ead499d1b1884344d54f9c9b3545afd5a32183877b0872`.
Libraries, Chrome, chat and assets matched the previous comparison.
Guarded tools/measure_discord_chat.py captures held the shared bundle
lease and verified inputs around every launch. VOX_RETAIN_EMPTY_PRELOAD_SCANS=1
restored empty surveys and repeated asynchronous request classification.
VOX_TRACE_PRELOAD_SCANS confirmed four skipped classifications per
candidate launch, including one inside initial_resource_preload.

| Instrumented order | Initial preload process instructions | Through PNG encoding |
| --- | ---: | ---: |
| Scan | 152223921 | 9519022091 |
| Reuse | 106981230 | 9481035089 |
| Reuse | 98379917 | 9497539091 |
| Scan | 152461106 | 9560452797 |

Fresh launch through PNG modification, private profiles, OS caches
retained, offline loopback SOCKS, page JavaScript disabled, 1280×800
at 1×. Pairs alternated starting with scan and then Vox against Chrome.

| Unprofiled launch | Milliseconds in run order | Median |
| --- | --- | ---: |
| Scan | 1546, 1713, 2014, 2095, 1763, 1437, 1572, 1652 | 1682.5 |
| Reuse | 1739, 1905, 1776, 1896, 1520, 1757, 1485, 1649 | 1748 |
| Vox | 1453, 1492, 1928, 1535, 1819, 1812, 1687, 2034 | 1749.5 |
| Chrome for Testing 159.0.8154.6 | 1960, 1239, 1584, 1491, 1230, 1415, 1411, 1397 | 1413 |

Reuse won 5/8 with median paired saving 45 ms, mean 8.125 ms and worst
regression 320 ms. Its separate median was 65.5 ms slower. One-minute
load ranged from 58.85 to 80.97 during controls and 71.89 to 80.88
against Chrome on 18 CPUs. Retained for reduced preload work. No
reliable wall-time gain established. Chrome won 7/8 with median paired
lead 310 ms, 723 sheets and 20 message bodies throughout and three
distinct PNG hashes. All 28 Vox document crops matched the previous
RGBA baseline. Browsers, benchmark driver and guard exited zero.

Guarded V 837e39b builds via tools/test_address_bar.sh with
`-b c -memory-limit 10G -cc clang -gc none -w` and separate 3 GiB
runtime guards passed resources/preload_resource_types_test.v and
initial/resources_test.v on both paths. The latter initially timed out
on the final decode with and without proxy environment variables.
The one-shot server sent no explicit freshness. Commit `4fff1916e`
makes that fixture public for 60 seconds under the existing disk
policy. The corrected loopback runs used no proxy. Two of 323 Python
tests initially lacked Pillow. With temporary Pillow 13.0.0,
`python3.11 -m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py`
passed all 323 with tools on PYTHONPATH. Final tests and guards exited zero.

## File-relative preload discovery, December 15 (withdrawn)

Experiment `3aa9d62c7` skipped 1,103 file-relative references in the
HTTP preload queue on each VOX_TRACE_PRELOAD_SCANS candidate trace.
VOX_RETAIN_LOCAL_PRELOAD_RESOLUTION=1 restored ordinary resolution.
The lower preload cost did not translate to faster launches in either
order. Restored the implementation in `54c582069` and kept the regression
covering remote alternates selected by local titles and HTTP base URLs.

Parallel production C, verified dirty HEAD `3aa9d62c7`, executable
`3b88267019a1742fb5866cff2cc5fd619097cee6f7b68bfbbed9ebb217eade33`,
build inputs `b0c2611de8dd1fa8e075e6bbef5e9abdb3401673b4105ef529edf97f1c24abb8`.
Library, Chrome, chat and asset hashes matched the preceding comparison.
Guarded tools/measure_discord_chat.py captures held a shared bundle lease
and checked input identities before and after each launch.

| Instrumented order | Preload instructions | Process instructions through PNG encoding |
| --- | ---: | ---: |
| A resolve | 102749995 | 9264913842 |
| A skip | 73681801 | 9303540922 |
| A skip | 82877929 | 9343441930 |
| A resolve | 98175296 | 9296441147 |
| B skip | 73544629 | 9315794894 |
| B resolve | 102192201 | 9416686905 |
| B resolve | 101068496 | 9389791966 |
| B skip | 73462760 | 9279939371 |

Fresh launch through PNG modification, private profiles, OS caches
retained, offline loopback SOCKS, page JavaScript disabled, 1280×800
at 1×. A alternated starting with resolve and Vox. B reversed both.

| Unprofiled launch | Milliseconds in run order | Median |
| --- | --- | ---: |
| A resolve | 1015, 1060, 988, 942, 991, 897, 948, 939, 823, 869, 934, 961 | 945 |
| A skip | 1028, 1011, 1026, 1013, 932, 947, 956, 937, 920, 901, 953, 942 | 950 |
| A Vox | 888, 949, 939, 980, 920, 901, 921, 981 | 930 |
| A Chrome | 1002, 733, 775, 862, 770, 718, 798, 779 | 777 |
| B resolve | 884, 935, 746, 842, 886, 889, 937, 939, 1008, 932, 929, 922 | 925.5 |
| B skip | 954, 908, 819, 828, 867, 761, 981, 968, 945, 955, 1018, 1120 | 949.5 |
| B Vox | 992, 1031, 950, 889, 1332, 1236, 1037, 943 | 1011.5 |
| B Chrome | 762, 1133, 835, 869, 1000, 1031, 1007, 664 | 934.5 |

Skip won 9/24 with paired regression 21 ms median, 19.75 ms mean
and 198 ms worst. One-minute load ranged from 11.79 to 13.77 in A
and 10.16 to 17.58 in B on 18 CPUs. Chrome for Testing 159.0.8154.6
won 14/16 against experimental Vox with pooled medians 816.5 vs
949.5 ms and paired median lead 157 ms. Chrome counted 723 sheets
and 20 message bodies with four distinct PNG hashes per group.
All 72 Vox crops matched the previous RGBA baseline. Browsers, drivers
and guards exited zero. All timings precede restoration.

The `--profile` output in `8c97b239b` now reports inclusive stage counts
and calls through capture_encoded. It merges overlapping intervals of
the same stage per process. Different stages can overlap and should
not be added. Reprocessing all eight logs gave 2.273–2.277 billion
instructions in style updates and 1.978–2.068 billion across 728 CSS
parsing calls. Three paint recordings accounted for 206–243 million.

Guarded V 837e39b builds via tools/test_address_bar.sh with
`-b c -memory-limit 10G -cc clang -gc none -w` and separate 3 GiB
runtime guards passed resources/resource_discovery_test.v on both
paths and after restoration. With temporary Pillow 13.0.0 and tools on
PYTHONPATH, `python3.11 -m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py`
passed 323 tests before profiler changes and 324 after. All exited zero.

## Single class selector construction, December 15 (withdrawn)

Experiment `e96853a20` built a one-class selector directly after
validation. VOX_RETAIN_CLASS_SELECTOR_BUILDER=1 kept the normal
compound builder. Separate VOX_TRACE_CLASS_SELECTOR_BUILDER launches
reported 16,370 and 16,190 direct constructions and zero for controls.
These include all selector inputs, not just author stylesheet rules.

Parallel production C, verified dirty HEAD `e96853a20`, executable
`1d2582f077c81e8514d75e4f49958d8def96565fbf691c0d1c97c8bd255555d4`,
build inputs `8703a8e676b5cd30828ab40e163c88015ad96ab78f8ba94a7dcb05be8c386b6c`.
Libraries, Chrome, chat and assets matched the preceding comparison.
Guarded tools/measure_discord_chat.py captures held a shared bundle
lease and verified identities before and after every launch.

| Instrumented order | CSS parsing instructions | Process instructions through PNG encoding |
| --- | ---: | ---: |
| A builder | 1990913671 | 9450289656 |
| A direct | 1978519273 | 9519437136 |
| A direct | 1986198509 | 9475087224 |
| A builder | 1952250940 | 9492089139 |
| A builder | 1974036718 | 9394610438 |
| A direct | 2011910228 | 9395396774 |
| A direct | 1976061748 | 9296435883 |
| A builder | 1988689070 | 9377370635 |
| B direct | 2007165852 | 9369191648 |
| B builder | 1982246286 | 9437692114 |
| B builder | 1993400912 | 9396977526 |
| B direct | 2011266826 | 9460196966 |
| B direct | 2058926244 | 9401100925 |
| B builder | 1983005844 | 9390136745 |
| B builder | 1933620867 | 9426685487 |
| B direct | 2019875041 | 9374119803 |

All profiles recorded 728 CSS parsing calls. Inclusive process counts
during parsing rose in 6/8 pairs, by a paired median 29,433,567.5
instructions. They include concurrent work. Whole-process counts
through encoding fell in 4/8 pairs.

Fresh launch through PNG modification, private profiles, OS caches
retained, offline loopback SOCKS, JavaScript disabled, 1280×800 at 1×.
A alternated starting with builder and Vox. B reversed both orders.

| Unprofiled launch | Milliseconds in run order | Median |
| --- | --- | ---: |
| A builder | 1087, 1269, 1184, 1422, 1252, 1428, 1327, 1587, 1492, 1407, 1447, 1252 | 1367 |
| A direct | 1144, 1311, 1275, 1225, 1256, 1211, 1150, 1175, 1329, 1420, 1359, 1234 | 1245 |
| A Vox | 1337, 1383, 1241, 1282, 1355, 1245, 1196, 1188 | 1263.5 |
| A Chrome | 1692, 1189, 1067, 1289, 1309, 1304, 1062, 1099 | 1239 |
| B builder | 1710, 1754, 1548, 1318, 1471, 1352, 1188, 1294, 1470, 1364, 1255, 1293 | 1358 |
| B direct | 1962, 1672, 1549, 1157, 1342, 1430, 1406, 1337, 1262, 1280, 1255, 1769 | 1374 |
| B Vox | 1455, 1228, 2231, 1915, 1252, 1286, 1273, 1356 | 1321 |
| B Chrome | 1393, 1071, 1293, 1067, 1102, 1090, 1156, 1286 | 1129 |

Direct won 12/24 and tied once. Paired savings were 9 ms median
and 27.54 ms mean, worst regression 476 ms. One-minute load ranged
from 23.82 to 36.78 in A and 49.07 to 61.02 in B on 18 CPUs.
Contention, the order reversal and mixed instruction results leave
the launch gain unresolved. Chrome for Testing 159.0.8154.6 won 13/16
against experimental Vox, pooled medians 1172.5 vs 1284 ms and median
paired lead 125.5 ms. Chrome counted 723 sheets and 20 message bodies
throughout with four PNG hashes in A and five in B. All 84 Vox document
crops matched the previous RGBA baseline. Browsers, drivers and guards
exited zero. Timings precede restoration.

Restored the original builder in `8d3ad0fce` and kept the case,
specificity and input buffer lifetime regression. The first test build
failed because V 837e39b lacked bytes.fill. After replacing that call
with a loop, guarded `v -memory-limit 10G -enable-globals css/simple_selector_construction_test.v`
passed in default GC and with `-gc none` on the experiment and in
default GC after restoration. With temporary Pillow 13.0.0 and tools
on PYTHONPATH, `python3.11 -m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py`
passed all 324 tests. Final tests and guards exited zero.

## Avoiding oversized stylesheet cache copies, December 15

In `2bdf8c66d` the prealloc cache estimates 192 bytes per syntax node
plus source length before copying a rule tree. A worker refusal also
suppresses the synchronous retry. This can skip a compact tree that
would fit, so a revisit may need to parse it again. The final arena
capacity check still applies. No rules are dropped from conversion.

Two diagnostics per mode with `VOX_PRELOADED_STYLESHEET_SYNTAX_DIAGNOSTICS=1`
and `VOX_STYLESHEET_RULE_CACHE_DIAGNOSTICS=1` confirmed identical behavior
for the 785,114-byte source in both orders. Both adopted prepared selectors
and converted 100 rules off the same 44,559,275-byte raw arena. With
`VOX_COPY_LARGE_RULE_CACHE_ENTRIES=1` the worker copied 97,903 nodes
and the owner rejected the payload. Default admission skipped that copy,
reducing staged capacity from 68,152,235 to 44,821,419 bytes. The 22.25 MiB
saving measures arena capacity for this sheet, not peak process RSS.

Used guarded Python calls to `tools/measure_discord_chat.py` prepare,
identity and capture with the canonical bundle lease. Launch through PNG
write, fresh profiles, offline SOCKS sink, JavaScript disabled, 1280×800
document, OS caches retained. Alternating pairs began with copy or Vox
respectively in A and reversed in B. Identity checked around every launch.
Two preceding builds were superseded. Parallel production receipt
`20261215-063710-aca218c1` recorded dirty head `64a6cd120`.

| Identity | SHA-256 |
| --- | --- |
| Build inputs | `c6851e7439dd08ddc18bd725cca3f483c38d00b078e865e3f73b910735ba718e` |
| Vox | `c37d07b7d50c3bb04a96e0c77a07a6714e81f618b67805d69fe68fea08734636` |
| Libraries | `7ee7a7f4f79d52fe9e72b46bf0883d97e8d8ca1be92128a5a739fc95b8885d7e` |
| Chrome for Testing 159.0.8154.6 | `cc8feb37062c287a2670c2dcb5d4de081a5fbeeb4a1a152e0ad2399b5bc6416f` |
| Cached export | `572461f9a213ac92bc35c73bc18c27a5876b4244f0a379a10866e212b6664bbf` |
| Prepared HTML | `e29742cc5ac0dbd1d24d4664ee5827a29c27506bbdc2e0f9ed8eaa870ab32a0d` |
| Vox document RGBA | `52f5d26c22bb31857f3d6765d69b1b3c4a4995436a2b76152997a2a53d076c63` |

Separate profiles through PNG encoding, A then B in pair order.

| Mode | Process instructions | Inclusive CSS parsing instructions |
| --- | --- | --- |
| A copy | 9321010701, 9344101892, 9256314984, 9403179208 | 1938070298, 1964406088, 2008761357, 1991460577 |
| A default | 9356692803, 9448139322, 9275569760, 9425397628 | 1920498404, 1941619916, 1942569332, 1950273546 |
| B copy | 9422049116, 9429319344, 9417383679, 9416912612 | 1929691325, 1963075997, 1915678368, 1974472416 |
| B default | 9281315994, 9389372985, 9261883959, 9411194237 | 1937701961, 1942845338, 1917509119, 1896769334 |

CSS intervals include overlapping work. Default used fewer instructions
in 6/8 CSS comparisons. Process totals increased in every A pair and
decreased in every B pair, leaving the overall effect unresolved.

| Uninstrumented mode | Launch to PNG, ms | Median |
| --- | --- | ---: |
| A copy | 1390, 1498, 1446, 1314, 1332, 1582, 1999, 1564, 1518, 1571, 1625, 1490 | 1508 |
| A default | 1273, 1445, 1398, 1429, 1232, 1599, 1691, 1677, 1613, 1490, 1732, 1520 | 1505 |
| B copy | 1587, 1362, 1904, 1504, 1556, 1507, 1388, 1436, 1451, 1639, 1340, 1480 | 1492 |
| B default | 1409, 1525, 1600, 1437, 1653, 1427, 1665, 1495, 1532, 1444, 1791, 1295 | 1510 |
| A Vox | 1557, 1709, 1516, 1370, 1441, 1360, 1395, 1465 | 1453 |
| A Chrome | 1989, 1402, 1537, 1563, 1193, 1331, 1428, 1331 | 1415 |
| B Vox | 1422, 1434, 1368, 1330, 1460, 1519, 1679, 1399 | 1428 |
| B Chrome | 1312, 1293, 1332, 1222, 1353, 1365, 1421, 1320 | 1326 |

Default won 12/24 against copy with a worst regression of 451 ms.
One-minute load ranged from 55.36 to 76.06 on 18 CPUs. Retain the
staging reduction without claiming a launch gain. Chrome won 12/16,
pooled medians 1342.5 ms vs 1437.5 ms for Vox. All 84 Vox document
crops matched the earlier reference. Chrome counted 723 sheets and
20 message bodies throughout with four PNG hashes in each cohort.
This does not establish cross-engine pixel equality or live Discord speed.

Guarded V 837e39b with `-memory-limit 10G -enable-globals` passed
`css/stylesheet_rule_cache_test.v` in default GC and with the production
compiler and `-prealloc -gc none`. The latter also passed
`css/preloaded_stylesheet_syntax_test.v`. Set `VOX_ARENA_POISON=1`
for these checks. With tools and temporary Pillow 13.0.0 on PYTHONPATH,
`python3.11 -m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py`
passed 324 tests. Tests, browsers, drivers and guards exited zero.

## Calculated box edges, December 15 (reuse withdrawn)

The initial guarded profile recorded 914,234,259 instructions in ten
absolute positioning intervals. One of three macOS sample attempts
attached and showed single-pixel calc resolution in uncached box edges.
Two sample attachments exited 255. All three browser crops matched.

Fixed the typed margin and padding getter in `9aa65cf5a`. Rereading the
source property ignored typed setters and could round a calculation
differently from layout. At a basis of 100,000,000 the existing test
reported 536874751 vs 536874752 raw units with reuse both enabled and
disabled. Both passed after the getter fix. An initial new test also
hit poisoned storage (exit 138) while setting up source properties.
The final regression builds the typed snapshot directly.

Experiment `f3b12a73d` extended the existing absolute/percentage memo
to single px calculations. Both diagnostic pairs confirmed a cache hit
only in the candidate with VOX_RESOLVED_EDGE_REUSE_DIAGNOSTICS=1 and
no VOX_VERIFY_SINGLE_PX_CALC_LENGTHS=1 mismatch. The control set
VOX_DISABLE_PX_CALC_EDGE_REUSE=1. Both included the getter fix.

Used guarded Python calls to tools/measure_discord_chat.py prepare,
identity and capture under the canonical bundle lease. Same offline
1280×800 launch through PNG protocol, JavaScript disabled, fresh
profiles and caches, OS caches retained. Parallel production receipt
`20261215-065102-66f268fe`, dirty verified head `e49841f27`, inputs
`55daedcb811bea26f35d85c4c8121873e29c27cfe47e85d44e293183df0dbf09`,
Vox `039a16dc986a8f668172661a1461359ae39dd252ea1213f08440f430b5cc4771`.
Libraries, export, prepared HTML, Chrome and RGBA hashes match the
preceding section. Checked identities around every launch. Alternating
pairs started with control against candidate and candidate against
Chrome in A. B reversed both. C started with control against Chrome.

| Cohort and metric | Samples in launch order per mode | Median |
| --- | --- | ---: |
| A control process instructions | 9233462538, 9242119907, 9256012420, 9261925387 | 9249066163.5 |
| A candidate process instructions | 9175738998, 9224360623, 9249704788, 9122942239 | 9200049810.5 |
| A control absolute instructions | 914337767, 913711928, 913288743, 913589911 | 913650919.5 |
| A candidate absolute instructions | 910580286, 910350506, 912786662, 910266391 | 910465396.0 |
| A control reuse test ms | 1016, 997, 1039, 1056, 1020, 1022, 1072, 1126, 989, 1022, 938, 1136 | 1022.0 |
| A candidate reuse test ms | 988, 998, 1073, 1048, 1077, 1075, 1133, 1181, 1024, 994, 964, 1035 | 1041.5 |
| A candidate browser test ms | 1035, 1191, 1084, 1116, 1100, 1020, 1082, 1090 | 1087.0 |
| A chrome browser test ms | 1347, 968, 961, 922, 843, 935, 849, 871 | 928.5 |
| B control process instructions | 9219261087, 9136597271, 9358480282, 9432240335 | 9288870684.5 |
| B candidate process instructions | 9146042986, 9220098427, 9322831875, 9277900902 | 9248999664.5 |
| B control absolute instructions | 913975250, 914097214, 914366039, 913305814 | 914036232.0 |
| B candidate absolute instructions | 910837797, 915027105, 912529552, 910345741 | 911683674.5 |
| B control reuse test ms | 1047, 1053, 1144, 1022, 1086, 1050, 1072, 946, 1400, 1255, 1108, 1024 | 1062.5 |
| B candidate reuse test ms | 1089, 1009, 1000, 1199, 1266, 994, 1037, 1173, 1357, 1197, 1111, 1108 | 1109.5 |
| B candidate browser test ms | 1140, 1365, 1239, 1198, 1210, 1083, 1037, 971 | 1169.0 |
| B chrome browser test ms | 863, 884, 1161, 884, 897, 884, 905, 802 | 884.0 |
| C control vs browser ms | 930, 943, 908, 979, 1002, 768, 823, 880, 914, 923, 986, 1020 | 926.5 |
| C chrome vs browser ms | 831, 700, 757, 827, 774, 739, 738, 755, 879, 825, 830, 906 | 799.5 |

The candidate saved a paired median 3,048,763 absolute positioning
instructions but lost 14/24 unprofiled launches to control, with a
14.5 ms paired median regression and a worst loss of 227 ms. Chrome
won 15/16 against the candidate and 12/12 against the control.
One-minute load on 18 CPUs ranged from 16.05–19.48 in A, 15.62–16.99
in B and 11.74–12.31 in C. C measured the control before withdrawal.
It cannot establish timing for the rebuilt binary. All 96 comparison
Vox crops matched. Chrome for Testing 159.0.8154.6 reported 723 sheets
and 20 message bodies throughout, with 2/4/4 PNG hashes respectively.
Browser, driver and guard exits were zero.

Withdrew reuse in `c57d7693c` and retained the getter and rounding tests.
Guarded V 837e39b with -memory-limit 10G -enable-globals and production
-prealloc -gc none with VOX_ARENA_POISON=1 passed the CSS tests
single_px_calc, resolved_box_model_edges, browser_layout_unit and
device_layout_style after the getter change. Reran the first two after
withdrawal. The experimental single_px_calc also passed default GC.
With temporary Pillow 13 and tools on PYTHONPATH, python3.11 -m unittest
tools/measure_discord_chat_test.py tools/*browser_instructions_test.py
passed all 324 tests. Final checks and guards exited zero.

## API path filtering and cookie survey, December 15

`ea99db551` requires a root API path for Discord telemetry and sponsored
quest rules. A pathless host followed by a query or fragment containing
/api/science no longer triggers the rule. The matcher also handles www,
canary and ptb on discordapp.com. `d88bd038a` rejects ordinary identities
before the 36 fixed patterns and token tests when none of their required
stems occurs. Vendor and semantic-dialog checks remain independent.

A fresh public https://discord.com/ run with VOX_PROXY from the SOCKS5
environment, private profile and cache, default JavaScript, VOX_ADBLOCK_LOG,
VOX_TRACE_CAPTURE_READINESS, LADYBIRD_DEBUG_TIMING and a two-second delay
reached ready. The 1280×884 window PNG showed the headline, artwork,
navigation, login and both main buttons, plus an unhandled promise
rejection reporting a terminated request. Browser and guard exited zero,
30.53 s launch through exit. Of 704 logged checks, five blocked (two each
for GTM and OtAutoBlock, one for /api/v9/track/ott), zero engine errors.
Checks can repeat. This does not establish signed-in behavior, complete
tracker coverage or the cause of the rejection.

Live and offline runs used parallel receipt `20261215-070221-2414b5ba`,
dirty verified head `d88bd038a`, executable
`263060932b790a840ed86b69af26147b8162d6b270b184fd6d3630131275abac`,
inputs `bc910e39d7590f1e392ce32e259066d3ce061b7767f46b6c4d6f9b4d1322bb51`.
Library, Chrome, chat, export and crop hashes match the oversized cache
copy section. Guarded Python used tools/measure_discord_chat.py prepare,
identity and capture under the bundle lease, checking hashes around
each launch. Same offline SOCKS sink, 1280×800 document, scripts off,
fresh profiles/caches and retained OS caches. Full scan set
VOX_FULL_COOKIE_IDENTITY_SCAN=1. Separate profiles added
cookie_banner_survey to PROFILE_STAGES. Alternating pairs started
with full against default and default against Chrome in A, reversed
in B. One-minute load on 18 CPUs ranged 13.43–21.21 and 26.54–42.29.

| Cohort and metric | Samples per mode in launch order | Median |
| --- | --- | ---: |
| A full process instructions | 9328235478, 9283840955, 9314194953, 9214772336 | 9299017954.0 |
| A default process instructions | 9395295974, 9173032605, 9262502759, 9283739605 | 9273121182.0 |
| A full survey instructions | 16673953, 16614262, 16592041, 16595146 | 16604704.0 |
| A default survey instructions | 9496228, 9459727, 9457377, 9504432 | 9477977.5 |
| A full scan test ms | 1060, 1180, 1314, 1136, 1193, 1262, 1369, 1230, 1081, 1029, 975, 1055 | 1158.0 |
| A default scan test ms | 1175, 2158, 1318, 1273, 1163, 1201, 1361, 1180, 1169, 1023, 1235, 1041 | 1190.5 |
| A default browser test ms | 1063, 1179, 1142, 1975, 1952, 1158, 1293, 1656 | 1236.0 |
| A chrome browser test ms | 1504, 1070, 1041, 989, 1101, 903, 1355, 1411 | 1085.5 |
| B full process instructions | 9201692066, 9292755875, 9292140962, 9360350055 | 9292448418.5 |
| B default process instructions | 9341617010, 9185941574, 9324044268, 9388466088 | 9332830639.0 |
| B full survey instructions | 16834519, 17112713, 16636282, 16751768 | 16793143.5 |
| B default survey instructions | 10057181, 9712929, 10103856, 9976667 | 10016924.0 |
| B full scan test ms | 1671, 1746, 1805, 2229, 1913, 2254, 1291, 1145, 1230, 1149, 1188, 1511 | 1591.0 |
| B default scan test ms | 2102, 1467, 1557, 2304, 1493, 2080, 1501, 1054, 1055, 1076, 1067, 1713 | 1497.0 |
| B default browser test ms | 1168, 1012, 1725, 1907, 1045, 1027, 1068, 979 | 1056.5 |
| B chrome browser test ms | 967, 821, 1048, 1460, 930, 965, 935, 909 | 950.0 |

Survey instructions fell in all eight pairs, median paired reduction
7,112,689. Process instructions rose in five pairs. Default won 14/24
launch-to-PNG pairs, median paired saving 11 ms but pooled medians
1254 vs 1230 ms and worst loss 978 ms. No overall speedup established.
Chrome for Testing 159.0.8154.6 won 14/16, pooled medians 1015 vs
1163 ms. All 84 Vox crops matched the earlier reference. Chrome counted
723 sheets and 20 message bodies throughout, three PNG hashes per cohort.
Browser, driver and guard exits were zero.

Guarded V 837e39b with -memory-limit 10G -enable-globals passed
adblock/discord_test.v with default GC (TCC fell back) and -cc clang
-gc none. VOX_CHROME_TEST_FILE=blocking/cookie_blocker_test.v with
sh tools/test_address_bar.sh -b c -memory-limit 10G -cc clang -gc none -w
and a job-local output built the 15 tests. Separate 3 GiB runs passed
both modes. With tools and temporary Pillow on PYTHONPATH, python3.11
-m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py
passed all 324 tests. Checks and guards exited zero.

## CSS selector bucket append, December 15 (withdrawn)

A first style pass visited 2,954 elements. The main-thread trace attributed
about 446 million instructions to building rule caches. Tested direct map
array append in `313a1e1cb`. Production V treats pointer-array map access
warnings as errors. After failed builds, `778cd8971` scoped unsafe to the
append. An intervening compile was superseded. Restored explicit writes
in `69f037849` after the results below and kept the growth, identity,
ordering and delete/reinsert test.

Parallel receipt `20261215-071757-bd9bc116`, dirty verified head
`778cd8971`, inputs
`0828fe14e859f24002eaf7f16bcb573b287161c2cec4b9537d1a8da0855db724`,
Vox `40a87c9154f8cd75171fda814c9e25758409b0663558d78e6593cfbd8e925aba`.
Libraries, Chrome, export, HTML and crop hashes match the oversized
cache copy section. Guarded calls to tools/measure_discord_chat.py
prepare, identity and capture with the bundle lease and hashes checked
around each capture. Same offline SOCKS sink, fresh profiles and
caches, OS caches retained, 1280×800 document and JavaScript disabled.
VOX_RETAIN_RULE_BUCKET_WRITEBACK=1 selected control. Separate diagnostics
counted 515 attribute/tag bucket inserts in each mode per cohort.
Alternating pairs started with control against direct and direct against
Chrome in A. B reversed both. Profiles used VOX_DIAGNOSTIC_THREAD_LOAD_STAGES=1.
Each measured 12 rule cache intervals. Launch times exclude these runs.

| Cohort and metric | Observations in launch order per mode | Median |
| --- | --- | ---: |
| A control cache instructions | 450584523, 448461974, 452595771, 451289887 | 450937205.0 |
| A direct cache instructions | 451825074, 452063983, 450231018, 451019796 | 451422435.0 |
| A control append test ms | 2178, 2136, 1760, 1585, 2029, 1770, 1630, 1491, 1655, 1807, 1535, 1792 | 1765.0 |
| A direct append test ms | 1991, 2186, 1720, 1543, 1838, 1647, 1678, 1639, 1613, 1635, 1561, 1782 | 1662.5 |
| A direct browser test ms | 1400, 1602, 1820, 1559, 1814, 1610, 1507, 1827 | 1606.0 |
| A chrome browser test ms | 2134, 1470, 1453, 1706, 1413, 1469, 1482, 1307 | 1469.5 |
| B control cache instructions | 451327533, 450251354, 447746459, 449627729 | 449939541.5 |
| B direct cache instructions | 446832562, 449896122, 451874236, 451396226 | 450646174.0 |
| B control append test ms | 2275, 2445, 2383, 2498, 2534, 2432, 2603, 2385, 2378, 2261, 2342, 2527 | 2408.5 |
| B direct append test ms | 1912, 2326, 2538, 2473, 2559, 2522, 2856, 2295, 2306, 2470, 2501, 2450 | 2471.5 |
| B direct browser test ms | 2518, 2356, 2364, 2339, 2289, 2399, 2281, 2276 | 2347.5 |
| B chrome browser test ms | 2123, 1557, 1402, 1574, 1537, 1750, 1495, 1535 | 1547.0 |

Direct won 14/24 launch-through-PNG pairs, paired median saving 32.5 ms,
worst regression 253 ms. B regressed by 63 ms comparing medians, and
the instruction results were mixed. One-minute load ranged 102.98–142.40
in A and 77.71–99.09 in B on 18 CPUs. No gain established. Chrome for
Testing 159.0.8154.6 won 14/16 against experimental Vox, pooled medians
1515 vs 2051.5 ms. Chrome counted 723 sheets and 20 message bodies with
three PNG hashes per cohort. All 84 comparison Vox crops matched.
Timings precede restoration. Browser, driver and guard exits were zero.

Use `python3 tools/measure_discord_chat.py OUTPUT --profile-thread`
under the guard with CHROME and PW configured as for the ordinary
benchmark. This is one diagnostic Vox launch. The main_thread_inclusive_stages
field reports main-thread instructions separately from inclusive_stages
(process counters). Child intervals overlap parents. Instrumentation adds
substantial overhead. The parser reproduced all 16 cache totals and a
fresh CLI run on the same binary recorded 452,127,323 instructions over
12 cache intervals with the same crop.

Guarded V 837e39b with -memory-limit 10G -enable-globals passed
css/cached_rule_bucket_lookup_test.v in default GC before the compiler fix.
The production compiler with -prealloc -gc none and VOX_ARENA_POISON=1
passed that test and css/lazy_rule_capacity_test.v before and after the
fix and again after restoration. With temporary Pillow and tools on
PYTHONPATH, python3.11 -m unittest tools/measure_discord_chat_test.py
tools/*browser_instructions_test.py passed 324 tests before and 325 after
the profiling addition. Final tests and guards exited zero.

## Reusing nondefault inherited values, December 15

`a1f368c55` reuses the parent value already read during the initial-value
check for inherited longhands with no local winner, font dependency,
parent animation or recomputation requirement. Missing values, initial
and unset still use the general path. Two separate diagnostics with
VOX_TRACE_INHERITED_DEFAULTS=1 counted 15,993 additional uses per
candidate, zero on control and 178,322 initial-value hits in all four
runs. VOX_RETAIN_GENERAL_INHERITED_VALUES=1 selected control.

Parallel production receipt `20261215-073517-bd062a3a`, dirty verified
head `6bcc4cb03`, build inputs
`523df0954cd4ffa4b6b1215b83aace24a8278501c12262c3232deaa7dbe600a3`,
Vox `87479ff808b4eeb674f5a37a519a1dfdef1e762f1d6fffb4e381da56438030ba`.
Libraries, Chrome, saved export, prepared HTML and RGBA crop hashes
match the oversized cache copy section. Guarded Python used
tools/measure_discord_chat.py prepare, identity and capture with the
canonical bundle lease and hashes checked before and after each launch.
Fresh processes, empty profiles and caches, OS caches retained, offline
SOCKS sink, scripts disabled and 1280×800 document. Alternating pairs
started control then reuse and Vox then Chrome in A, reversed in B.
Each separate thread profile measured 3,142 style_computed_properties
intervals. Uninstrumented times cover launch through PNG write.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A control computed style instructions | 1064260780, 1068078987, 1068991983, 1068294930 | 1068186958.5 |
| A reuse computed style instructions | 1062756607, 1063822541, 1061411836, 1070132948 | 1063289574.0 |
| A control inheritance test ms | 1547, 1716, 1477, 1680, 1504, 1578, 1740, 1462, 1385, 1547, 1595, 1707 | 1562.5 |
| A reuse inheritance test ms | 1579, 1501, 1551, 1534, 1479, 1475, 1476, 1643, 1400, 1515, 1529, 1571 | 1522.0 |
| A reuse browser test ms | 1487, 1559, 1875, 1676, 1423, 1536, 1503, 1347 | 1519.5 |
| A chrome browser test ms | 1843, 1482, 1407, 1445, 1248, 1228, 1275, 1234 | 1341.0 |
| B control computed style instructions | 1068905461, 1065604623, 1065477152, 1065683907 | 1065644265.0 |
| B reuse computed style instructions | 1064277347, 1063148728, 1062924590, 1064707183 | 1063713037.5 |
| B control inheritance test ms | 1372, 1267, 1433, 1394, 1262, 1231, 1245, 1180, 1151, 1256, 1192, 1126 | 1250.5 |
| B reuse inheritance test ms | 1264, 1304, 1304, 1264, 1186, 1212, 1210, 1212, 1153, 1205, 1166, 1259 | 1212.0 |
| B reuse browser test ms | 1378, 1296, 1243, 1379, 1470, 1694, 1420, 1270 | 1378.5 |
| B chrome browser test ms | 1338, 1139, 1038, 1198, 1503, 1469, 1281, 1414 | 1309.5 |

Reuse reduced computed-style instructions in 7/8 pairs by a paired
median of 2,504,228.5 instructions. It won 8/12 launch pairs in each
order. Paired median saving 33.5 ms, worst regression 181 ms. On 18 CPUs
one-minute load ranged 57.33–74.48 in A and 28.34–44.72 in B. The
stage reduction is small and contention limits attribution of wall time.
Chrome for Testing 159.0.8154.6 won 13/16 against reuse, pooled medians
1309.5 vs 1446.5 ms. Chrome counted 723 sheets and 20 message bodies,
three PNG hashes in A and five in B. All 84 Vox comparison crops matched
the earlier reference. Browsers, drivers and guards exited zero. These
offline measurements exclude live Discord scripts and network performance.

Guarded V 837e39b with -memory-limit 10G -enable-globals passed
css/computed_property_schedule_test.v with default GC and the production
compiler with -prealloc -gc none and VOX_ARENA_POISON=1. The latter also
passed the same test in control mode and css/animated_inherit_lookup_test.v
on reuse. With tools and temporary Pillow on PYTHONPATH, python3.11 -m
unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py
passed 325 tests. Tests and guards exited zero.

## Local stylesheet worker threshold, December 15

`067cecfbc` allows the existing four-job local queue to stage stylesheets
from 2 KiB. Network fetches and the token cache keep the 4 KiB threshold.
The installer still consumes sheets in source order. In separate
VOX_PRELOADED_STYLESHEET_SYNTAX_DIAGNOSTICS=1 launches the default
used all 159 extra 2–4 KiB sheets off-thread in each order. With
VOX_RETAIN_LOCAL_SHEET_THRESHOLD=1 the control used none of those sheets.
The queue grew from 196 to 355 jobs with no installer claims. Waits
increased from 3423 to 15209 µs in A and 3258 to 13431 µs in B.

Parallel production receipt `20261215-075004-b9c642ab`, dirty verified
head `adc14c77a`, build inputs
`37668c48c3b0e3d02ee75845576f98feaaa68c5af1d336993b8fa39b8a7acd5e`,
Vox `5d495260123f1c6e5ba36768c12718bd413e8cd4bbed70638d2ecaa56744ff3e`.
Libraries, Chrome, export, HTML and RGBA reference hashes match the
oversized cache copy section. Guarded Python called prepare, identity
and capture in tools/measure_discord_chat.py under the bundle lease.
Checked hashes around each trial. Fresh processes, empty profiles and
browser caches, retained OS caches, offline SOCKS sink, JavaScript off,
1280×800 at 1×. A alternated starting with control against default
and Vox against Chrome. B reversed both. Separate main-thread profiles
covered 728 CSS parsing intervals each. Launch through PNG write times
exclude diagnostics and profiles.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A control CSS instructions | 1026753257, 1026672036, 1029038071, 1022202375 | 1026712646.5 |
| A default CSS instructions | 839042610, 835311954, 823745463, 831997670 | 833654812.0 |
| A control threshold test ms | 1072, 897, 807, 915, 907, 872, 945, 936, 964, 845, 892, 726 | 902.0 |
| A default threshold test ms | 1007, 970, 786, 866, 838, 802, 1080, 1017, 792, 856, 957, 827 | 861.0 |
| A default browser test ms | 929, 892, 881, 954, 929, 1026, 932, 1744 | 930.5 |
| A chrome browser test ms | 1322, 778, 835, 836, 786, 960, 757, 931 | 835.5 |
| B control CSS instructions | 1020054963, 1020243817, 1035467752, 1029907161 | 1025075489.0 |
| B default CSS instructions | 833720019, 866374178, 859345691, 843219653 | 851282672.0 |
| B control threshold test ms | 1243, 1260, 1078, 1095, 1671, 1574, 1316, 2143, 1288, 1755, 2784, 1151 | 1302.0 |
| B default threshold test ms | 1183, 1208, 1078, 1084, 1333, 1176, 1129, 1834, 1288, 1754, 1387, 1120 | 1195.5 |
| B default browser test ms | 1204, 1151, 1169, 1265, 1075, 1012, 1149, 1104 | 1150.0 |
| B chrome browser test ms | 1483, 981, 1005, 979, 941, 889, 1003, 990 | 985.5 |

Main-thread CSS parsing instruction counts fell in 8/8 pairs. The median
fell 18.5% from 1,026,712,646.5 to 837,177,282. Worker instructions
are outside that metric. Default won 16/24 timing pairs and tied twice.
Paired median saving 40 ms, worst regression 135 ms, pooled medians
1079 ms default and 1075 ms control. One-minute load on 18 CPUs ranged
12.07–15.77 in A and 25.12–37.07 in B. The large variation and longer
queue waits leave overall launch improvement unresolved.

Chrome for Testing 159.0.8154.6 won 14/16, pooled medians 950.5 ms
Chrome and 1050.5 ms Vox. Chrome counted 723 sheets and 20 message bodies
throughout with three PNG hashes in A and four in B. All 84 Vox crops
matched the earlier document reference. Browsers, drivers and guards
exited zero. This change targets local exports only.

Guarded V 837e39b using the staged compiler with VOX_ARENA_POISON=1
and -memory-limit 10G -enable-globals -prealloc -gc none -d vox_js_heap
-cc clang passed css/local_stylesheet_preparation_test.v at both thresholds
and css/preloaded_stylesheet_syntax_test.v at the new threshold. With
tools and temporary Pillow on PYTHONPATH, python3.11 -m unittest
tools/measure_discord_chat_test.py tools/*browser_instructions_test.py
passed all 325 tests. Test and guard exits were zero.

## Two local stylesheet workers, December 15 (withdrawn)

`2bd898ceb` split the four outstanding jobs between two FIFO queues for
large local batches. `ce32a3e57` restored one worker and retained the
194-link order and replacement regression. The second worker reduced
installer waits but lost 32 of 60 launch pairs. Pooled medians favored two
workers (944 vs 970.5 ms), while the paired median was 3 ms slower and
the mean was 31 ms slower. Changes ranged from 227 ms faster to 765 ms
slower. The extra worker did not deliver a consistent launch improvement.

Parallel production receipt `20261215-075621-5c893af3`, dirty verified
head `73a3fca42`, inputs
`20a3ca46aa8ce24401d894412bb11026612d4820a210dc168ff9f421d4a1ace2`,
Vox `ecd37732b7bb99518ceeca989e7550ffbcea74961bca628b0808c22b4a93b1f6`.
Libraries, Chrome, export, HTML and RGBA hashes match the oversized cache
copy section. Guarded Python called prepare, identity and capture from
tools/measure_discord_chat.py under the bundle lease, checking identity
around each launch. Same binary with VOX_SINGLE_LOCAL_SHEET_WORKER=1
for control. Fresh profiles, browser processes and caches, OS caches
retained, offline SOCKS sink, JavaScript disabled, 1280×800 at 1×.
Measured launch through PNG write. A alternated starting with control
and then Vox against Chrome. B reversed both. After mixed timings C
added 36 worker pairs starting with two workers. One-minute load on
18 CPUs ranged 12.43–14.88, 12.86–15.67 and 11.95–18.81 respectively
during timing runs.

Separate VOX_PRELOADED_STYLESHEET_SYNTAX_DIAGNOSTICS=1 runs showed
355 jobs and zero installer claims throughout. Waits in µs for one/two
workers were 13971/6977 in A, 15327/7508 in B and 17453/8805,
18087/9278, 15173/7504, 13832/8233 in C. Separate main-thread profiles
covered 728 CSS parsing intervals each. Across all 16 profiles median
inclusive style construction cost was 4.805 billion instructions and CSS
parsing cost 832 million. These counts exclude worker threads.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A one worker CSS instructions | 824018190, 827626001, 840764218, 838268484 | 832947242.5 |
| A two workers CSS instructions | 825988087, 837238678, 830312445, 842854670 | 833775561.5 |
| A one worker launch ms | 922, 950, 1029, 999, 966, 995, 962, 838, 865, 886, 892, 875 | 936.0 |
| A two workers launch ms | 936, 913, 1201, 1052, 988, 1010, 944, 890, 874, 904, 939, 917 | 937.5 |
| A Chrome browser test ms | 1138, 760, 687, 713, 734, 750, 800, 786 | 755.0 |
| A two workers browser test ms | 843, 897, 825, 856, 843, 922, 994, 934 | 876.5 |
| B one worker CSS instructions | 832985406, 823131565, 959178309, 1070846244 | 896081857.5 |
| B two workers CSS instructions | 838563401, 827746433, 828873162, 829285167 | 829079164.5 |
| B one worker launch ms | 975, 1108, 1038, 1087, 1032, 985, 957, 882, 1055, 977, 988, 918 | 986.5 |
| B two workers launch ms | 935, 1092, 1036, 1099, 1130, 979, 904, 941, 1023, 938, 944, 905 | 961.5 |
| B Chrome browser test ms | 744, 746, 728, 683, 747, 941, 837, 718 | 745.0 |
| B two workers browser test ms | 829, 802, 824, 837, 1290, 1617, 976, 920 | 878.5 |
| C one worker launch ms | 947, 857, 913, 903, 900, 829, 885, 994, 1041, 1022, 929, 874, 864, 883, 971, 996, 1088, 1009, 858, 850, 968, 1000, 833, 933, 1323, 1197, 1336, 1268, 1265, 1266, 1165, 1189, 1318, 1261, 970, 837 | 970.5 |
| C two workers launch ms | 951, 860, 911, 925, 975, 830, 854, 1759, 1721, 1010, 932, 817, 910, 848, 891, 990, 1041, 922, 839, 853, 891, 887, 863, 1006, 1512, 1171, 1197, 1295, 1341, 1229, 1186, 1261, 1432, 1034, 1323, 823 | 963.0 |

Chrome for Testing 159.0.8154.6 won 15/16 against the experimental
two-worker build, median 746.5 vs 876.5 ms. Chrome counted 723 sheets
and 20 message bodies in each trial with three PNG hashes in A and
four in B. All 164 Vox document crops matched the Vox reference.
This comparison covers the saved chat only. All browser, driver and
guard exits were zero.

Guarded V tests used the staged compiler and flags from the preceding
section. local_stylesheet_preparation_test.v passed with one worker,
two workers, forced queue waits and after restoration.
preloaded_stylesheet_syntax_test.v and the same 325 Python benchmark
tests passed. Test and guard exits were zero.

## Direct pseudo-element lookup, December 15 (withdrawn)

Experiment `50429273b` checked the direct pseudo-element bucket before
class, ID and tag keys in existence queries. Full matching retained
source order. VOX_TRACE_DIRECT_PSEUDO_LOOKUP=1 recorded 8,859 early hits
in each diagnostic order. VOX_ELEMENT_FIRST_PSEUDO_LOOKUP=1 restored
element-first lookup in the same binary and recorded zero early hits.
The original implementation was restored after timing. The new test
keeps coverage of live rule targets and class fallback.

Parallel production receipt `20261215-080826-feedaa52`, dirty verified
head `50429273b`, inputs
`0a008c7cc090b51161e8efd1b49ebba8e9ee6acd3c356eb2f6954f0c3c7a9030`,
Vox `b515344633d55f9ce149cb3f9292556cace8b02ba1b5edc930880d829cf35dc0`.
Library, Chrome, export, HTML and RGBA reference hashes match the
oversized cache copy section. Guarded Python called prepare, identity
and capture from tools/measure_discord_chat.py under the canonical
bundle lease. Verified identity before and after every trial. Fresh
processes, profiles and browser caches, OS caches retained, offline
SOCKS sink, JavaScript off, 1280×800 at 1×. A alternated starting
with element first against pseudo first and experimental Vox against
Chrome. B reversed both. Launch through PNG write timings exclude
diagnostics and profiles. The 18-CPU host was heavily contended with
one-minute load averages of 87.60–119.12 in A and 69.36–99.78 in B.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A element first pseudo instructions | 1151354965, 1163710318, 1150049714, 1156990483 | 1154172724.0 |
| A pseudo first pseudo instructions | 1168027297, 1139713931, 1146349527, 1143646773 | 1144998150.0 |
| A element first lookup test ms | 2348, 2375, 2155, 2311, 2226, 1682, 1823, 2079, 2000, 1477, 1597, 1616 | 2039.5 |
| A pseudo first lookup test ms | 2288, 2336, 2193, 2198, 2192, 1958, 2071, 2266, 1758, 1480, 1704, 1786 | 2131.5 |
| A Chrome browser test ms | 1632, 1425, 1257, 1307, 1398, 1244, 1315, 1282 | 1311.0 |
| A pseudo first browser test ms | 1511, 1621, 1568, 2001, 1915, 1581, 1617, 1558 | 1599.0 |
| B element first pseudo instructions | 1149447293, 1152152495, 1180255432, 1150521265 | 1151336880.0 |
| B pseudo first pseudo instructions | 1156151174, 1156725546, 1155185099, 1147749067 | 1155668136.5 |
| B element first lookup test ms | 1633, 1613, 2071, 1994, 1667, 2222, 1931, 1810, 1475, 1887, 2343, 2742 | 1909.0 |
| B pseudo first lookup test ms | 1649, 1672, 1901, 2047, 1954, 1973, 2016, 1806, 1689, 1732, 2013, 2370 | 1927.5 |
| B Chrome browser test ms | 2116, 1323, 1447, 1509, 1393, 2375, 1888, 1496 | 1502.5 |
| B pseudo first browser test ms | 2314, 2364, 2543, 2563, 2374, 3112, 3005, 2614 | 2553.0 |

Each profile covered 2,988 main-thread style_pseudo_element_recompute
intervals. Pseudo first used fewer instructions in 5/8 pairs. Pooled
medians differed by 0.02% (1,151,753,730 element first and 1,151,467,083
pseudo first). Pseudo first won 11/24 timing pairs with a paired median
slowdown of 9.5 ms and changes from 372 ms faster to 287 ms slower.
There was no convincing launch benefit.

Chrome for Testing 159.0.8154.6 won 15/16 with median 1411.5 ms versus
2157.5 ms for experimental Vox. Load variation limits interpretation.
Chrome counted 723 sheets and 20 message bodies in every trial, with
four PNG hashes in A and three in B. All 84 Vox document crops matched
the Vox reference. Browsers, driver and guard exited zero.

Guarded staged V tests with VOX_ARENA_POISON=1 and -memory-limit 10G
-enable-globals -prealloc -gc none -d vox_js_heap -cc clang passed
pseudo_subject_rule_index on both paths and after restoration, plus
pseudo_recompute_inventory and generated_pseudo_content_candidates on
the experimental path. The same 325 Python benchmark tests as in the
threshold section passed. Test and guard exits were zero.

## Deferred variable colors, December 15

Commit `7877a4de6` builds the component tree directly for simple
`hsl(var(--name)/0.5)` and `rgb(var(--name)/1)` forms in large deferred
custom property blocks. The variable remains unresolved. Other spellings
use the tokenizer. Separate VOX_TRACE_VARIABLE_COLORS=1 launches counted
1,676 direct conversions in each order and zero with the same binary's
VOX_TOKENIZE_VARIABLE_COLORS=1 control.

Parallel production receipt `20261215-082625-0a22bdfc`, verified dirty
head `7877a4de6`, inputs
`763144f1d448b8a13dc2fe667da7f3278e43dbad3c4bd48a6b2cf85b23dc2cbb`,
Vox `efd0dcbd4e8df0c1a01d2563950dc9ba2a4d122cddadc988614bf346722ed57e`.
Library, Chrome, export, HTML and document reference hashes match the
oversized cache copy section. Guarded Python used prepare, identity
and capture from tools/measure_discord_chat.py under the bundle lease,
checking hashes around every trial. Fresh processes, profiles and browser
caches, retained OS caches, offline SOCKS sink, JavaScript off, 1280×800
at 1×. A alternated starting with tokenizer against direct and Vox against
Chrome. B reversed both. Launch through PNG write timings exclude
diagnostics and profiles. One-minute load averages on 18 CPUs ranged
39.64–49.53 in A and 36.67–41.87 in B during timing runs.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A tokenizer declaration instructions | 504650844, 503037302, 503114253, 502246838 | 503075777.5 |
| A direct declaration instructions | 490204023, 491469841, 490124597, 488166649 | 490164310.0 |
| A tokenizer parser test ms | 1955, 1834, 2053, 1780, 2026, 1994, 1458, 1787, 2028, 1777, 1769, 1923 | 1878.5 |
| A direct parser test ms | 1896, 1910, 1828, 1809, 1858, 1573, 1642, 1893, 1728, 2024, 1773, 1859 | 1843.0 |
| A Chrome browser test ms | 1783, 1273, 1198, 1154, 1252, 1255, 1545, 1351 | 1264.0 |
| A direct browser test ms | 1777, 1797, 1936, 1916, 1566, 2026, 1588, 1917 | 1856.5 |
| B tokenizer declaration instructions | 502772272, 506970038, 501845379, 502699150 | 502735711.0 |
| B direct declaration instructions | 489728956, 491021637, 488421935, 491318890 | 490375296.5 |
| B tokenizer parser test ms | 2083, 2045, 1958, 1789, 1622, 1946, 1811, 1841, 2173, 1542, 1483, 1443 | 1826.0 |
| B direct parser test ms | 2553, 2243, 2025, 1818, 2025, 1657, 1808, 1532, 1756, 1684, 1391, 1630 | 1782.0 |
| B Chrome browser test ms | 1449, 1260, 1208, 1516, 1233, 1422, 1601, 1330 | 1376.0 |
| B direct browser test ms | 1348, 1295, 1439, 1390, 1307, 1357, 1835, 2032 | 1373.5 |

Across 3,142 style_declaration_inputs intervals per profile, main-thread
instructions fell in 8/8 pairs. The pooled median fell 2.53% from
502,904,787 to 490,164,310. Paired savings ranged from 11,380,260 to
15,948,401 instructions. Direct won 11/24 launch pairs with pooled
medians of 1813.5 ms direct and 1837.5 ms control. The paired median
was 16.5 ms slower, with changes from 421 ms faster to 470 ms slower.
The stage saving is consistent. Overall launch improvement remains
unresolved under contention.

Chrome for Testing 159.0.8154.6 won 12/16 with median 1301.5 ms versus
1682.5 ms for Vox. Chrome counted 723 sheets and 20 message bodies
throughout, with three distinct PNGs in A and six in B. All 84 Vox
document crops matched the existing Vox reference. Browser, driver
and guard exits were zero. This comparison covers the saved chat only.

Guarded staged V with VOX_ARENA_POISON=1 and -memory-limit 10G
-enable-globals -prealloc -gc none -d vox_js_heap -cc clang passed
borrowed_token_spelling on both paths and deferred_declarations on
the direct path. The added repeated-color ownership case passed on
the direct path. Python 3.11 with tools and temporary Pillow on
PYTHONPATH passed 325 tests via -m unittest tools/measure_discord_chat_test.py
tools/*browser_instructions_test.py. Test and guard exits were zero.

## Nested CSS variable validation, December 15

Commit `e83ba92db` validates a dashed name and optional literal fallback
directly when collecting substitution flags. Blocks, functions and
potential syntax errors still use the full argument grammar. Separate
VOX_TRACE_NESTED_VAR_VALIDATION=1 launches counted 6,261 direct checks
in each order and zero with VOX_RETAIN_NESTED_VAR_GRAMMAR=1 in the
same binary.

After one superseded build, parallel production receipt
`20261215-084334-70166759` recorded dirty verified head `0f6c891d8`,
inputs `e9bcf879a021c6576bcacc23403ba6f9ccb0f521b6c237b286dfa3941d1d037b`,
Vox `ac8ee54154c8a5ade765ec5b8c580fa3d57a392f290a1387a79d03ed9be2b724`.
Libraries, Chrome, export, HTML and RGBA reference hashes match the
oversized cache copy section. Guarded Python called prepare, identity
and capture in tools/measure_discord_chat.py under the bundle lease,
checking hashes before and after every trial. Fresh processes, profiles
and browser caches, retained OS caches, offline SOCKS sink, JavaScript
disabled, 1280×800 at 1×. A alternated starting with full grammar
against direct and Vox against Chrome. B reversed both. Launch through
PNG write times exclude diagnostics and profiles. One-minute load on
18 CPUs ranged 46.80–55.02 in A and 39.06–46.43 in B during timing.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A full grammar declaration instructions | 488289284, 490171585, 489866018, 490833791 | 490018801.5 |
| A direct declaration instructions | 482864553, 480938926, 482670399, 480627235 | 481804662.5 |
| A full grammar validation test ms | 2431, 3037, 3543, 2455, 2257, 1941, 2002, 2445, 1958, 2048, 2239, 2577 | 2344.0 |
| A direct validation test ms | 2444, 2930, 2236, 2123, 2099, 2455, 2121, 2047, 2284, 2397, 2219, 2163 | 2227.5 |
| A Chrome browser test ms | 1964, 1637, 1376, 1382, 1443, 1368, 1469, 1154 | 1412.5 |
| A direct browser test ms | 2245, 2301, 1938, 2127, 2140, 1651, 1788, 2018 | 2072.5 |
| B full grammar declaration instructions | 491172911, 495642066, 492119896, 490985263 | 491646403.5 |
| B direct declaration instructions | 482539633, 485630941, 478733280, 483537973 | 483038803.0 |
| B full grammar validation test ms | 2015, 2279, 2325, 2414, 2252, 2094, 1633, 1814, 1979, 1661, 1855, 2174 | 2054.5 |
| B direct validation test ms | 1952, 2288, 2149, 2329, 2281, 1958, 1653, 2212, 2113, 1686, 1962, 2332 | 2131.0 |
| B Chrome browser test ms | 1369, 1552, 1434, 1347, 1334, 1308, 1385, 1613 | 1377.0 |
| B direct browser test ms | 2047, 1907, 2281, 2257, 2139, 2417, 2310, 2437 | 2269.0 |

Each profile covered 3,142 style_declaration_inputs intervals.
Main-thread instructions fell in 8/8 pairs, from a median of 490,909,527
to 482,605,016 (1.69%). Paired savings ranged from 5,424,731 to
13,386,616 instructions. Direct won 11/24 launch pairs with pooled
medians 2187.5 ms direct and 2206.5 ms control. The paired median
was 11 ms slower. Changes ranged from 1307 ms faster to 514 ms slower.
The stage saving is consistent. Launch improvement remains unresolved.

Chrome for Testing 159.0.8154.6 won 16/16 with median 1383.5 ms versus
2139.5 ms Vox on this contended host. Chrome counted 723 sheets and
20 message bodies throughout, with three PNG hashes in A and four in B.
All 84 Vox crops matched the Vox reference. Browser, driver and guard
exits were zero. These timings cover the saved chat only.

Guarded staged V used VOX_ARENA_POISON=1 and -memory-limit 10G
-enable-globals -prealloc -gc none -d vox_js_heap -cc clang.
The first substitution_presence_validation run exited 1. Commit
`26b29e454` fixed a function token constructor and the dashed name in
the allocation fixture. Both substitution_presence_validation and
arbitrary_substitution_presence then had passing results for each
parser setting. Python 3.11 with tools and temporary Pillow on PYTHONPATH
passed all 325 tests via -m unittest tools/measure_discord_chat_test.py
tools/*browser_instructions_test.py. Final test and guard exits were zero.

## Local stylesheet reader concurrency, December 15

On the preceding nested-variable build, a separate thread profile
recorded 6,352 million instructions in style update and 1,809 million
in layout. Three separate macOS sample runs (2 seconds at 1 ms, started
280 ms after launch) recorded 30 samples in file opens under
read_sized_local_sheet. All four diagnostic crops matched the existing
reference. The profile, samples, browsers and guards exited zero.

Commit `123a6df6b` uses six readers for local batches of 288–384 requests
on macOS preallocation builds with at least 12 logical CPUs. Smaller
batches keep their previous scheduling. The batch size, 64 KiB file
limit, synchronous fallback and installation order are unchanged.
VOX_RETAIN_THREE_SHEET_READERS=1 selected the three-reader control.

After two superseded builds, parallel production receipt
`20261215-090232-56fb949a` recorded dirty verified head `16f530eb8`,
inputs `574c58d077046f0b2ed92d99bbb833792e32c5c4e703ae7259f5d7760a002fa7`,
Vox `bf0aa5b0f5aa354a5c4646404a19b220a9bd7924ed46cd3732a762d21157adba`.
Libraries, Chrome, export, HTML and RGBA hashes match the oversized
cache copy section. Guarded Python called prepare, identity and capture
in tools/measure_discord_chat.py under the canonical bundle lease,
verifying hashes around every trial. Fresh processes, profiles and
browser caches, retained OS caches, offline SOCKS sink, JavaScript off,
1280×800 at 1×. A alternated starting with three readers against six
and Vox against Chrome. B reversed both. One-minute load on 18 CPUs
ranged 45.64–84.21 in A and 64.90–77.67 in B.

Read times sum four batches per VOX_TRACE_LOCAL_SHEET_READS=1 launch,
including worker startup, synchronous fallbacks, joins and copying.
All 24 diagnostics verified the requested reader counts, 1,440 worker
responses and one snapshot reuse of 722 sheets. Launch through PNG
write timings exclude diagnostics.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A three read µs | 36274, 34224, 33559, 47383, 42562, 67266 | 39418.0 |
| A six read µs | 32892, 29288, 23756, 31130, 35779, 28755 | 30209.0 |
| A three reader comparison ms | 1763, 1733, 1795, 1630, 1425, 1514, 1554, 1617, 1564, 1462, 1348, 1424 | 1559.0 |
| A six reader comparison ms | 1600, 1596, 1532, 1634, 1411, 1635, 1504, 1660, 1621, 1294, 1317, 1216 | 1564.0 |
| A Chrome browser comparison ms | 1837, 1116, 1207, 1145, 1283, 1567, 1213, 1548 | 1248.0 |
| A six browser comparison ms | 1623, 1593, 1351, 1565, 1516, 1476, 1466, 1587 | 1540.5 |
| B three read µs | 47658, 46029, 39785, 35511, 35978, 38535 | 39160.0 |
| B six read µs | 29605, 42576, 31698, 35278, 35203, 24973 | 33450.5 |
| B three reader comparison ms | 1440, 1667, 1554, 1733, 1661, 1535, 1449, 1943, 1417, 1570, 1573, 1695 | 1571.5 |
| B six reader comparison ms | 1478, 1465, 2013, 1531, 1750, 1619, 1453, 2469, 1857, 1466, 1554, 1643 | 1586.5 |
| B Chrome browser comparison ms | 1256, 1524, 1654, 1486, 1389, 1279, 1457, 1341 | 1423.0 |
| B six browser comparison ms | 1744, 1700, 2590, 1682, 1700, 1772, 2007, 1728 | 1736.0 |

Six readers won all 12 read comparisons. Median read time fell 19.8%
from 39,160 to 31,414 µs. Paired savings ranged from 233 to 38,511 µs.
Six won 13/24 launch pairs with a paired median saving of 16.5 ms,
mean regression of 10.5 ms and worst regression of 526 ms. Pooled
medians were 1567 ms for three and 1575 ms for six. The read improvement
was consistent. Full launch improvement remains uncertain under load.

Chrome for Testing 159.0.8154.6 won 14/16 with median 1365 ms versus
1652.5 ms for Vox. Chrome counted 723 sheets and 20 message bodies in
every trial, with four distinct PNG hashes in A and three in B. All
88 Vox document crops in these cohorts matched the Vox reference.
Browser, driver and guard exits were zero. This measures a local export.

Guarded css/local_stylesheet_reads_test.v passed with six, three and
serial readers using staged V, VOX_ARENA_POISON=1 and -memory-limit 10G
-enable-globals -prealloc -gc none -d vox_js_heap -cc clang. Python 3.11
with tools and temporary Pillow on PYTHONPATH passed all 325 tests via
-m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py.
Test and guard exits were zero.

## Empty line buffers during intrinsic layout, December 15 (withdrawn)

Experiment `c151f4014` kept the independent empty array initialized in
each measurement slot when the source line array had zero capacity.
Separate VOX_TRACE_EMPTY_MEASUREMENT_LINES=1 launches skipped 22,727
clones in each order, zero with VOX_CLONE_EMPTY_MEASUREMENT_LINES=1.
The original clone was restored after timing. Tests retain coverage for
independent writes and reserved capacity across reused slots.

Parallel production receipt `20261215-091816-903ea23d`, dirty verified
head `a32e92cfc`, inputs
`5a0702533174df60e3cdb8be62f5d8d0b39115d486228b8f2af21a6027a72be2`,
Vox `a40a289d06791280a1ce327db715d838411df4e608f3b96bcf4d952b7e40ec49`.
Libraries, Chrome, export, HTML and RGBA reference hashes match the
oversized cache copy section. Guarded Python called prepare, identity
and capture in tools/measure_discord_chat.py under the bundle lease
and checked identity around every trial. Fresh processes, profiles and
browser caches, retained OS caches, offline SOCKS sink, JavaScript off,
1280×800 at 1×. A alternated starting with clone against skip and
experimental Vox against Chrome. B reversed both. Launch through PNG
write times exclude diagnostics and profiles. One-minute load on
18 CPUs ranged 46.59–74.23 in A and 37.32–48.44 in B during timing.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A clone absolute instructions | 985171331, 985734022, 981332656, 982387343 | 983779337.0 |
| A skip absolute instructions | 984901636, 983881430, 981116682, 979417182 | 982499056.0 |
| A clone layout instructions | 1739911249, 1768602267, 1757772394, 1738218128 | 1748841821.5 |
| A skip layout instructions | 1745211925, 1765556479, 1745048246, 1758794302 | 1752003113.5 |
| A clone clone test ms | 2041, 1777, 1767, 1664, 1728, 2170, 1473, 1883, 1657, 1537, 1870, 1522 | 1747.5 |
| A skip clone test ms | 1467, 1488, 1754, 1691, 2128, 2659, 1728, 1911, 1727, 1726, 1626, 1602 | 1726.5 |
| A Chrome browser test ms | 1778, 1335, 1244, 1548, 1301, 1196, 1790, 1605 | 1441.5 |
| A skip browser test ms | 1507, 1512, 1541, 1509, 1495, 1388, 1479, 1951 | 1508.0 |
| B clone absolute instructions | 991221427, 988701559, 990338989, 989678997 | 990008993.0 |
| B skip absolute instructions | 989405085, 985600695, 988312543, 985924963 | 987118753.0 |
| B clone layout instructions | 1776363596, 1751910100, 1757297135, 1774981194 | 1766139164.5 |
| B skip layout instructions | 1758574440, 1773857322, 1774023341, 1775353605 | 1773940331.5 |
| B clone clone test ms | 2033, 1629, 1867, 1479, 1693, 1547, 1585, 1522, 1614, 1657, 1356, 1645 | 1621.5 |
| B skip clone test ms | 1970, 1663, 1644, 1630, 1619, 1484, 1434, 1417, 1783, 1800, 1523, 1852 | 1637.0 |
| B Chrome browser test ms | 1976, 1302, 1488, 1454, 1320, 1415, 1399, 1405 | 1410.0 |
| B skip browser test ms | 1458, 1659, 2044, 1736, 1654, 1906, 1750, 1837 | 1743.0 |

Main-thread instructions across ten absolute positioning intervals fell
in 8/8 pairs, a 0.20% reduction in pooled medians. Inclusive document
layout instructions rose in 5/8 pairs, with median up 0.26%. Skipping
clones won 10/24 uninstrumented launches, median 1677 ms versus 1657 ms
control. Paired changes ranged from 574 ms faster to 489 ms slower with
a median regression of 31 ms. This offered no clear launch benefit.

Chrome for Testing 159.0.8154.6 won 12/16 against the experiment, median
1410 ms versus 1597.5 ms for Vox. Chrome counted 723 sheets and 20
message bodies throughout, with five distinct PNGs in A and three in B.
All 84 Vox document crops matched the Vox reference. Browser, driver
and guard exits were zero. These measurements cover the saved chat.

Guarded staged V used VOX_ARENA_POISON=1 and -memory-limit 10G
-enable-globals -prealloc -gc none -d vox_js_heap -cc clang.
measurement_arena passed on both paths. retained_line_buffers failed
on both (exit 1) because the test assumed block-cache replay even when
incremental layout restored the committed subtree. An initial check
using the already-cleared traversal map also exited 1. `99850f6bf`
checks both line and fragment pointers against the committed buffers
for this incremental fixture and the block cache with
VOX_DISABLE_INCREMENTAL_LAYOUT=1. Both configurations passed.
Python 3.11 with tools and temporary Pillow on PYTHONPATH passed all
325 tests via -m unittest tools/measure_discord_chat_test.py
tools/*browser_instructions_test.py.
After restoration both V suites passed. Final test and guard exits were zero.

## Intrinsic ancestor lookup, December 15 (withdrawn)

`903828042` passed the resolved source slot directly to the geometry copy
when seeding intrinsic probes. VOX_REPEAT_INTRINSIC_SOURCE_LOOKUP=1
repeated the lookup through the lazy population API in the same binary.
Two separate VOX_TRACE_INTRINSIC_SOURCE_LOOKUP=1 diagnostics confirmed
22,612 direct copies each, zero in both controls.

Parallel production receipt `20261215-093830-5cbbd7a4`, dirty verified
head `903828042`, inputs
`252c03d7471c1e33105e7f0ad4d1741fddb77adb5a8300d67df091e4f3f70a62`,
Vox `03887e714e3aeb2237407f8a382c839312486504cad2a9925235347fe73ca77b`.
Libraries, Chrome, export, HTML and RGBA hashes match the oversized
cache copy section. Guarded Python ran prepare, identity and capture
from tools/measure_discord_chat.py under the canonical bundle lease.
Identity matched before and after every capture. Fresh processes,
profiles and browser caches, OS caches retained, offline SOCKS sink,
JavaScript disabled, 1280×800 document at 1×. Times cover launch to
PNG write. A alternated control and candidate, then candidate and
Chrome. B reversed the starting orders. One-minute load during timing
ranged 22.08–35.29 in A and 32.09–50.75 in B on 18 CPUs.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A control absolute instructions | 982881292, 980748374, 981307780, 981138135 | 981222957.5 |
| A single lookup absolute instructions | 981153416, 982145610, 982806203, 981185075 | 981665342.5 |
| A control layout instructions | 1759371750, 1756494035, 1734216928, 1734175237 | 1745355481.5 |
| A single lookup layout instructions | 1759047288, 1761357838, 1743523211, 1735793950 | 1751285249.5 |
| A control lookup test ms | 1130, 996, 1017, 909, 959, 1019, 991, 1091, 1012, 1169, 1025, 1046 | 1018.0 |
| A single lookup lookup test ms | 1201, 1042, 1101, 1081, 1014, 1188, 1012, 1078, 1009, 1105, 994, 947 | 1060.0 |
| A Chrome browser test ms | 1268, 846, 928, 1084, 1003, 928, 937, 998 | 967.5 |
| A single lookup browser test ms | 1086, 1111, 1042, 1371, 1231, 1129, 1088, 1386 | 1120.0 |
| B control absolute instructions | 985174111, 986935098, 990626963, 990998541 | 988781030.5 |
| B single lookup absolute instructions | 990145080, 986168665, 987131930, 991231616 | 988638505.0 |
| B control layout instructions | 1767243091, 1769840292, 1784524984, 1754906197 | 1768541691.5 |
| B single lookup layout instructions | 1776583918, 1750723931, 1749235192, 1780780476 | 1763653924.5 |
| B control lookup test ms | 1676, 1517, 1584, 1779, 1360, 1214, 1110, 1040, 1093, 1109, 1097, 1120 | 1167.0 |
| B single lookup lookup test ms | 1649, 1673, 1446, 1589, 1505, 1226, 1204, 1065, 1227, 1053, 1042, 1126 | 1226.5 |
| B Chrome browser test ms | 1388, 1052, 1060, 989, 890, 883, 894, 899 | 944.0 |
| B single lookup browser test ms | 1156, 1154, 1217, 1117, 1026, 1044, 1036, 1034 | 1080.5 |

Inclusive main-thread document layout instructions fell 0.17% by
median but rose in 5/8 pairs, as did absolute layout instructions.
Unprofiled launch median rose from 1095 to 1103 ms. The candidate won
10/24 pairs with a median paired slowdown of 16.5 ms and changes
ranging from 190 ms faster to 172 ms slower. No consistent gain.

Chrome for Testing 159.0.8154.6 won 14/16 pairs at 963 ms median
against 1114 ms for experimental Vox. Chrome reported 723 sheets and
20 message bodies throughout with four distinct PNGs in A and three
in B. All 84 Vox document crops matched the Vox reference. Browser,
driver and guard exits were zero. This measures only the frozen chat.

Staged V ran with VOX_ARENA_POISON=1 and -memory-limit 10G
-enable-globals -prealloc -gc none -d vox_js_heap -cc clang.
intrinsic_containing_block_seed passed on both paths. intrinsic_seed_visits
initially exited 138 on both during pool release. The scratch test
enabled disposable probes without a document owner for shared cache
storage. After `6d707b11f` both paths passed. Guarded Python 3.11
with tools and temporary Pillow on PYTHONPATH passed all 325 tests via
-m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py.
Both V suites passed after restoration. Final test and guard exits were zero.

## CSS snapshot page scan, December 15 (withdrawn)

A separate guarded one-second macOS sample on the preceding ancestor
lookup build showed raw property reads under begin_initial_layout_snapshot.
The experiment in `c111dcdef` walked each 16-slot property page directly.
VOX_SCALAR_SNAPSHOT_SCAN=1 selected indexed reads in the same executable.
Separate VOX_TRACE_SNAPSHOT_SCAN=1 captures recorded 2,444 page scans
in each order and zero on the controls.

Parallel production receipt `20261215-094636-dae3724b` included the
uncommitted scan on dirty verified head `dbb1f7c84`, inputs
`410ce6ac77f69ef673ca01a7f91b27b4ab45f00c72d3974c1e5092ddf5bb8051`,
Vox `d8c45c13b83f41491a7c2d9bc4bcf691b47757fd8b5bea883dd1eda8d2cccef4`.
Libraries, Chrome, export, HTML and crop reference hashes match the
oversized cache copy section. Guarded Python used prepare, identity and
capture from tools/measure_discord_chat.py under the canonical bundle
lease, checking identity around every run. Fresh processes, profiles and
browser caches, retained OS caches, offline SOCKS sink, JavaScript off,
1280×800 document at 1×. A alternated scalar and pages, then pages and
Chrome. B reversed both starting orders. One-minute load during timing
ranged 15.76–22.99 in A and 12.24–15.70 in B on 18 CPUs.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A scalar style instructions | 6348055765, 6339300823, 6357197009, 6366074321 | 6352626387.0 |
| A pages style instructions | 6353891666, 6389169699, 6363493083, 6369969162 | 6366731122.5 |
| A scalar capture instructions | 13708465617, 13620078470, 13735124074, 13576551702 | 13664272043.5 |
| A pages capture instructions | 13655456519, 13659799067, 13653552246, 13649475929 | 13654504382.5 |
| A scalar scan test ms | 920, 882, 802, 881, 762, 1168, 936, 678, 756, 750, 881, 781 | 841.5 |
| A pages scan test ms | 905, 908, 846, 863, 1144, 1479, 814, 679, 786, 680, 756, 712 | 830.0 |
| A Chrome browser test ms | 1001, 641, 690, 749, 602, 594, 640, 659 | 650.0 |
| A pages browser test ms | 722, 804, 757, 829, 802, 752, 843, 720 | 779.5 |
| B scalar style instructions | 6360799940, 6359223707, 6357493358, 6309335163 | 6358358532.5 |
| B pages style instructions | 6377888755, 6380970132, 6335776234, 6371439483 | 6374664119.0 |
| B scalar capture instructions | 13675344234, 13643700638, 13689260206, 13583059366 | 13659522436.0 |
| B pages capture instructions | 13629325237, 13717027984, 13601264977, 13757159657 | 13673176610.5 |
| B scalar scan test ms | 710, 738, 854, 775, 712, 671, 1056, 1120, 697, 697, 662, 820 | 725.0 |
| B pages scan test ms | 807, 740, 695, 687, 709, 785, 1514, 928, 814, 759, 676, 720 | 749.5 |
| B Chrome browser test ms | 627, 585, 680, 736, 807, 650, 723, 578 | 665.0 |
| B pages browser test ms | 745, 685, 736, 816, 919, 792, 736, 693 | 740.5 |

Inclusive main-thread style update instructions rose in 7/8 pairs,
median up 0.21%. Process instructions through PNG encoding decreased
in 4/8, median down 0.04%. Unprofiled launch through PNG write took
785.5 ms median versus 778 ms scalar, winning 11/24 pairs. Paired
changes ranged from 192 ms faster to 458 ms slower with median 1.5 ms
slower. No consistent benefit.

Chrome for Testing 159.0.8154.6 won 15/16 pairs, median 654.5 ms
against 754.5 ms for experimental Vox. Chrome reported 723 sheets and
20 message bodies throughout, with three distinct PNGs in each group.
All 84 Vox document crops matched the reference. Browser, driver and
guard exits were zero. These are frozen chat measurements only.

Staged V ran with VOX_ARENA_POISON=1 and -memory-limit 10G
-enable-globals -prealloc -gc none -d vox_js_heap -cc clang.
initial_layout_snapshots initially exited 1 on both paths. Disabling
document heap routing fixed the empty arena readings. Also disabling
identical-input retention left a one-byte shortfall. Priming and
aligning interval boundaries alone still missed eight bytes across
a block refill. `112524ff2` uses uncollected storage for the two
allocation tests, excludes identical-input retention for repeated
resolution and checks both intervals stay in one block. Thresholds
are unchanged. Both modes passed. Guarded Python 3.11 with tools and
temporary Pillow on PYTHONPATH passed all 325 tests via -m unittest
tools/measure_discord_chat_test.py tools/*browser_instructions_test.py.
After restoration initial_layout_snapshots and identical_layout_inputs
passed. Final test and guard exits were zero.

## Deferred generated content checks, December 15 (withdrawn)

`3ff8b6e04` cached whether deferred declarations included content or
all. VOX_RESCAN_DEFERRED_CONTENT=1 used the original name scan in the
same binary. Separate VOX_TRACE_DEFERRED_CONTENT=1 launches found 26
hits each, zero on both controls. The 2,988 pseudo-element recomputations
per profile include other work and are not a count of deferred checks.

Parallel production receipt `20261215-100331-9f290c3e`, dirty verified
head `6eced0d20`, inputs
`1ff4de6de1b22ee01f4deba2e8dd7d5725fff25c62cd735665efea078f6babba`,
Vox `8979eb05df5e81cf64d2b94413cefc3841d0b9b9981a5a98bb4542273d064713`.
Libraries, Chrome, export, HTML and crop reference hashes match the
oversized cache copy section. Guarded Python ran prepare, identity and
capture from tools/measure_discord_chat.py under the canonical bundle
lease with matching identities before and after each launch. Fresh
processes, profiles and browser caches, retained OS caches, offline
SOCKS sink, author JavaScript off, 1280×800 at 1×. A alternated rescan
and cached, then cached and Chrome. B reversed the starting orders.
One-minute load during timing ranged 99.14–159.56 in A and
113.41–143.04 in B on 18 CPUs.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A rescan pseudo instructions | 1184485055, 1165713484, 1166189487, 1166387316 | 1166288401.5 |
| A cached pseudo instructions | 1170456320, 1159489425, 1188226407, 1149725155 | 1164972872.5 |
| A rescan capture instructions | 13910965676, 13766675136, 13857601069, 13799330848 | 13828465958.5 |
| A cached capture instructions | 13731643518, 13824725380, 13856382752, 13737222756 | 13780974068.0 |
| A rescan content test ms | 1743, 3041, 2929, 1995, 3158, 2451, 4858, 3401, 2709, 2858, 2734, 2481 | 2796.0 |
| A cached content test ms | 1621, 2286, 1812, 2203, 3637, 1710, 3590, 3030, 3261, 2970, 2734, 2448 | 2591.0 |
| A Chrome browser test ms | 2301, 2005, 2127, 2135, 1869, 1722, 1799, 2734 | 2066.0 |
| A cached browser test ms | 3054, 4409, 2992, 3075, 3049, 3741, 3234, 3433 | 3154.5 |
| B rescan pseudo instructions | 1163494996, 1147205069, 1149750575, 1174311252 | 1156622785.5 |
| B cached pseudo instructions | 1145432832, 1145778282, 1148729588, 1150082391 | 1147253935.0 |
| B rescan capture instructions | 13785888381, 13850992481, 13819106593, 13893766251 | 13835049537.0 |
| B cached capture instructions | 13796077332, 13768553318, 13834392913, 13787099300 | 13791588316.0 |
| B rescan content test ms | 2396, 2573, 2620, 2445, 3593, 2384, 3944, 3785, 2864, 3263, 4434, 4053 | 3063.5 |
| B cached content test ms | 2879, 3189, 2722, 2904, 3968, 2961, 3138, 3148, 2756, 4008, 4094, 3009 | 3073.5 |
| B Chrome browser test ms | 2648, 1743, 2467, 1847, 1983, 1338, 1592, 1472 | 1795.0 |
| B cached browser test ms | 2215, 3632, 3660, 3089, 1866, 1957, 1991, 1825 | 2103.0 |

Inclusive main-thread pseudo recomputation instructions fell in 7/8
profile pairs, median down 1.38%. Process instructions through PNG
encoding fell in 5/8, median down 0.31%. The small hit count and heavy
contention make attribution uncertain. Unprofiled launch through PNG
write took 2965.5 ms median versus 2861 ms rescan. Caching won 12/24
pairs with one tie, ranging from 1268 ms faster to 745 ms slower,
median paired improvement 16.5 ms. No consistent launch gain.

Chrome for Testing 159.0.8154.6 won 14/16 pairs at 1926 ms median
versus 3064.5 ms for experimental Vox. Chrome counted 723 sheets and
20 message bodies in every capture with five distinct PNGs in A and
three in B. All 84 Vox crops matched the Vox reference. Browser,
driver and guard exits were zero. These results cover the frozen chat
under load and cannot establish a regression against earlier cohorts.

Staged V ran with VOX_ARENA_POISON=1 and -memory-limit 10G
-enable-globals -prealloc -gc none -d vox_js_heap -cc clang.
Initial checks exited 1 due to a helper in another test file, then
an assumption about all surviving a content edit. The regression now
checks shorthand removal separately. Concurrent runs sharing a test
executable produced a missing binary on one path (exit 1). Serial
deferred_declarations runs passed in both modes and
generated_pseudo_content_candidates passed. Guarded Python 3.11 with
tools and temporary Pillow on PYTHONPATH passed all 325 tests via
-m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py.
Both CSS suites passed again after restoration. Final test and guard exits were zero.

## Skipping empty important cascades, December 15

`e92be5f5a` collects importance flags from the typed declarations already
inspected during normal cascade, including inline styles and rules with
only important declarations. If no matched declaration is important,
the reverse pass has nothing to apply. The flags are local to one
cascade so a stylesheet edit takes effect on the next lookup.

Separate VOX_TRACE_IMPORTANT_CASCADE=1 launches skipped 1,295 passes
in each order. VOX_FORCE_IMPORTANT_CASCADE=1 forced both passes in
the same executable and reported zero skips. Each profile recorded
1,352 style_cascade calls.

Parallel production receipt `20261215-102817-fe1edf18`, dirty verified
head `a7d12bd37`, inputs
`55d8831ff7bff3a97b897f379775b88ae52fd6129db003d2a95a3f75edcbc1f9`,
Vox `ee37ef1441b37808b996acdc2df655733394b07bdb73ae25c9d51ffb1ba3db83`.
Libraries, Chrome, export, HTML and crop reference hashes match the
oversized cache copy section. Guarded Python used prepare, identity
and capture from tools/measure_discord_chat.py under the canonical
bundle lease. Identities matched around each trial. Fresh processes,
profiles and browser caches, retained OS caches, offline SOCKS sink,
author JavaScript disabled, 1280×800 document at 1×. Group A alternated
full and skip, then skip and Chrome. B reversed starting orders.
One-minute load during timing ranged 97.10–135.95 in A and 88.74–122.46
in B on 18 CPUs.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A full cascade instructions | 168434610, 166838666, 167361054, 168013215 | 167687134.5 |
| A skip cascade instructions | 186350730, 165715112, 165400618, 164327646 | 165557865.0 |
| A full capture instructions | 13818600380, 13688124546, 13819409594, 13848235714 | 13819004987.0 |
| A skip capture instructions | 13703987727, 13760807109, 13716024428, 13709596632 | 13712810530.0 |
| A full cascade test ms | 2712, 2764, 2162, 2206, 2642, 2524, 2460, 2031, 2099, 3515, 3980, 2984 | 2583.0 |
| A skip cascade test ms | 2181, 2377, 2120, 2709, 2718, 2157, 2255, 2334, 3226, 3442, 3714, 3598 | 2543.0 |
| A Chrome browser test ms | 3628, 2116, 2046, 1693, 1814, 1548, 1852, 2028 | 1940.0 |
| A skip browser test ms | 3036, 3866, 3465, 2919, 3189, 3301, 2908, 3487 | 3245.0 |
| B full cascade instructions | 167673192, 167007256, 167156456, 167229119 | 167192787.5 |
| B skip cascade instructions | 165530069, 165069233, 164920055, 165098528 | 165083880.5 |
| B full capture instructions | 13721759900, 13734508998, 13887473453, 13818646816 | 13776577907.0 |
| B skip capture instructions | 13794987890, 13684523281, 13738384847, 13798898943 | 13766686368.5 |
| B full cascade test ms | 3372, 3219, 3854, 2846, 3852, 3464, 3735, 3480, 4126, 4485, 4906, 3774 | 3754.5 |
| B skip cascade test ms | 2654, 2693, 3061, 3069, 3842, 4029, 4488, 3622, 4185, 4676, 5193, 4071 | 3935.5 |
| B Chrome browser test ms | 3642, 2037, 2021, 1682, 2373, 2402, 1939, 1911 | 2029.0 |
| B skip browser test ms | 3545, 3085, 3477, 2912, 3149, 3335, 2862, 3434 | 3242.0 |

Inclusive main-thread cascade instructions fell in 7/8 profile pairs,
median down 1.22%. The first pair regressed by 17,916,120 instructions,
enough to raise the mean by 337,303. Process instructions through PNG
encoding fell in 6/8 pairs, median down 0.66%. The cascade reduction
alone cannot explain that whole-process difference.

Unprofiled launch through PNG write took 3147.5 ms median versus
3295.5 ms full. Skipping won 11/24 pairs. Paired differences ranged
from 793 ms faster to 1127 ms slower with a median slowdown of 67.5 ms.
Group A improved and B regressed. Keep the reduction in repeated CSS
work. These timings under contention do not establish a launch speedup.

Chrome for Testing 159.0.8154.6 won 14/16 pairs at 2024.5 ms median
against 3245 ms for Vox. Chrome reported 723 sheets and 20 message
bodies throughout, with four distinct PNGs per group. All 84 Vox
document crops matched the Vox reference. Browser, driver and guard
exits were zero. This measures only the frozen chat.

Guarded staged V with VOX_ARENA_POISON=1 and -memory-limit 10G
-enable-globals -prealloc -gc none -d vox_js_heap -cc clang passed
css/logical_context_deferred_test.v in both modes and
css/flow_context_declaration_index_test.v with skipping enabled.
Guarded Python 3.11 with tools and temporary Pillow on PYTHONPATH
passed all 325 tests via -m unittest tools/measure_discord_chat_test.py
tools/*browser_instructions_test.py. Test and guard exits were zero.

## Short presentation hint lists, December 15

`612091ee1` checks lists of up to eight hints for later occurrences of
the same property in at most 28 comparisons. It preserves the last
value and the source order of survivors. Larger lists keep the map.
VOX_RETAIN_HINT_MAP=1 uses the map for every list in the same binary.

Separate VOX_TRACE_HINT_LISTS=1 captures in each order recorded 3,038
short lists apiece, zero on controls. Counts for lengths zero through
eight were 2118, 195, 233, 263, 161, 54, 8, 4 and 2. A focused test
repeatedly checked eight distinct properties 256 times in a fresh arena.
The map consumed 118,785 temporary bytes and the scan consumed zero.
This measures the test fixture only. Most lists on the chat were empty.

Parallel production receipt `20261215-110240-d7b23bea`, dirty verified
head `35563c952`, inputs
`c4479c318631869088d1b9f7641a5549422e471710245bfbe7c81d1be669db8b`,
Vox `eec8d515cbc85beec894bb16234b972e87587c429d362afd3b4a0d83fe10670a`.
Libraries, Chrome, export, HTML and crop reference hashes match the
oversized cache copy section. Guarded Python used prepare, identity
and capture from tools/measure_discord_chat.py under the canonical
bundle lease. Identities matched around each capture. Fresh processes,
profiles and browser caches, retained OS caches, offline SOCKS sink,
author JavaScript disabled, 1280×800 document at 1×. A alternated
map and scan, then scan and Chrome. B reversed starting orders.
One-minute load during timing ranged 81.85–97.48 in A and 128.16–211.23
in B on 18 CPUs.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A map style construction instructions | 4777047455, 4763458549 | 4770253002.0 |
| A scan style construction instructions | 4778239371, 4767378068 | 4772808719.5 |
| A map capture instructions | 13806840547, 13818382495 | 13812611521.0 |
| A scan capture instructions | 13835677382, 13736127680 | 13785902531.0 |
| A map hint test ms | 3355, 4004, 4348, 3605, 4975, 4438 | 4176.0 |
| A scan hint test ms | 3519, 3330, 3365, 3695, 4567, 4829 | 3607.0 |
| A Chrome browser test ms | 3345, 2498, 1795, 2139 | 2318.5 |
| A scan browser test ms | 4313, 3688, 3364, 3547 | 3617.5 |
| B map style construction instructions | 4804004927, 4825019049 | 4814511988.0 |
| B scan style construction instructions | 4761968444, 4789686907 | 4775827675.5 |
| B map capture instructions | 13883378661, 13943859818 | 13913619239.5 |
| B scan capture instructions | 13778417207, 13836742246 | 13807579726.5 |
| B map hint test ms | 5836, 7077, 8252, 9183, 7436, 9292 | 7844.0 |
| B scan hint test ms | 6178, 7092, 9733, 7120, 7417, 6795 | 7106.0 |
| B Chrome browser test ms | 5815, 6965, 5862, 11180 | 6413.5 |
| B scan browser test ms | 9234, 8551, 13434, 13807 | 11334.0 |

Inclusive main-thread style construction instructions fell in 2/4
profile pairs, median down 0.37%. Process instructions through PNG
encoding fell in 3/4 pairs, median down 0.32%. Unprofiled launch to
PNG write took 5503.5 ms median versus 5405.5 ms with the map.
Scanning won 6/12 pairs. Paired changes ranged from 2497 ms faster
to 1481 ms slower with a median improvement of 2 ms. The change
removes temporary allocations. These variable results under high
contention do not establish an end-to-end speedup.

Chrome for Testing 159.0.8154.6 won all eight pairs at 4580 ms median
against 6432 ms for Vox. Chrome counted 723 sheets and 20 message
bodies throughout with four distinct PNGs per group. All 44 Vox
document crops matched the Vox reference. Browser, driver and guard
exits were zero. These timings cover the frozen chat only.

Guarded staged V with VOX_ARENA_POISON=1 and -memory-limit 10G
-enable-globals -prealloc -gc none -d vox_js_heap -cc clang passed
css/presentational_hint_order_test.v in both modes and
css/svg_hint_applicability_test.v with scanning enabled. The scan
allocation test used -o Build/dsc1045/hint_test followed by a separate
guarded execution. Guarded Python 3.11 with tools and temporary Pillow
on PYTHONPATH passed all 325 tests via -m unittest
tools/measure_discord_chat_test.py tools/*browser_instructions_test.py.
Test and guard exits were zero.

## SVG presentation cache keys, December 15

`bc1ef4782` groups the document's SVG presentation values by property
and quirks mode. Hits borrow the original attribute string. The string
map owns keys on insertion. The 4,096-entry cap covers all groups.
VOX_FORMAT_SVG_HINT_KEYS=1 uses one map of formatted keys in the same
executable. Group tables have their own storage overhead.

Two separate VOX_TRACE_SVG_HINT_KEYS=1 launches each recorded 2,038 hits
covering 117,508 source bytes, zero borrowed keys on the controls.
A focused preallocation test measured 256 hits on one 1,029-byte path.
Formatting keys consumed 264,960 temporary bytes and grouped lookups
consumed zero. This excludes misses and table construction.

Parallel production receipt `20261215-115052-e05b79e0`, dirty verified
head `4f9b9c409`, inputs
`a5fa05ce6fc1f8273a1234e0a7fff928a4f6e79b3b05fcce0ae169e50ec7ae94`,
Vox `d9cfad95680847c59b2839cacf25668fc120bc084e595d4633dcf631da20ac8a`.
Libraries, Chrome, export, HTML and crop reference hashes match the
oversized cache copy section. Guarded Python used prepare, identity
and capture from tools/measure_discord_chat.py under the canonical
bundle lease. Inputs matched before and after each launch. Fresh
processes, profiles and browser caches, retained OS caches, offline
SOCKS sink, author JavaScript off, 1280×800 document at 1×. A alternated
formatted and grouped keys, then grouped and Chrome. B reversed both
starting orders. One-minute load on 18 CPUs during timing ranged
112.57–135.62 in A and 127.51–191.07 in B.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A formatted style construction instructions | 4749316765, 4701547803 | 4725432284.0 |
| A grouped style construction instructions | 4744422274, 4767648289 | 4756035281.5 |
| A formatted capture instructions | 13778804884, 13640205171 | 13709505027.5 |
| A grouped capture instructions | 13741801679, 13876870956 | 13809336317.5 |
| A formatted hint test ms | 3948, 3878, 3863, 4236, 3954, 3492 | 3913.0 |
| A grouped hint test ms | 3601, 3521, 3959, 4526, 3789, 3371 | 3695.0 |
| A Chrome browser test ms | 3086, 1909, 1777, 3294 | 2497.5 |
| A grouped browser test ms | 3250, 3354, 3492, 3934 | 3423.0 |
| B formatted style construction instructions | 4773415911, 4725272470 | 4749344190.5 |
| B grouped style construction instructions | 4753963039, 4776929859 | 4765446449.0 |
| B formatted capture instructions | 13857167287, 13630649776 | 13743908531.5 |
| B grouped capture instructions | 13831937808, 13702146215 | 13767042011.5 |
| B formatted hint test ms | 3988, 3110, 3984, 4734, 5930, 6696 | 4361.0 |
| B grouped hint test ms | 4919, 3394, 3266, 4556, 5206, 6818 | 4737.5 |
| B Chrome browser test ms | 5154, 6426, 4026, 6212 | 5683.0 |
| B grouped browser test ms | 6975, 7137, 6617, 7351 | 7056.0 |

Inclusive main-thread style construction instructions and process
instructions through PNG encoding each fell in 2/4 pairs. Their
medians rose 0.50% and 0.56% respectively. Unprofiled launch through
PNG write took 3874 ms median versus 3969 ms formatted. Grouping won
7/12 pairs with a median paired saving of 143 ms. Changes ranged from
724 ms faster to 931 ms slower. Under this contention the timings do
not establish an end-to-end speedup.

Chrome for Testing 159.0.8154.6 won all eight pairs at 3660 ms median
versus 5275.5 ms for Vox. Chrome reported 723 sheets and 20 message
bodies throughout with four distinct PNGs in A and three in B. All
44 Vox crops matched the Vox reference. Browser, driver and guard
exits were zero. This comparison covers the frozen chat only.

Guarded staged V compiled css/svg_presentation_hint_reuse_test.v with
-memory-limit 10G -enable-globals -prealloc -gc none -d vox_js_heap
-cc clang -o Build/dsc1135/current_test. Separate guarded execution
passed in both modes with VOX_ARENA_POISON=1. Guarded Python 3.11
with tools and temporary Pillow on PYTHONPATH passed all 325 tests via
-m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py.
Test and guard exits were zero.

## HTML presentation hint dispatch, December 15

Commit `e7e7c6831` uses the DOM's lowercase name and skips unrelated
hint rules for common text elements. VOX_RETAIN_GENERAL_HTML_HINTS=1
restores lowercasing and the general scan. In each separate diagnostic
VOX_TRACE_HTML_HINTS=1 counted 1057 alignment paths and 667 empty paths
in direct mode and neither in general mode. In 256 focused lookups per
tag, arena usage fell from 1024 bytes for div and 1280 for span to zero
for both. This is the reason for keeping the change.

Parallel production receipt `20261215-122229-bc6fe4c7`, initial head
`be03cf0a5`, dirty verified head `82faa163b`, build inputs
`c39755665654e5903630768e0680549d515b1a4f34b3e3e938c53396829272b9`,
Vox `7502ebc2e453a588b802024c8b49837c0deb9987694b7fc52ce8602b219029f6`.
Libraries, Chrome, export, HTML and crop reference hashes match the
oversized cache copy section. Guarded Python used prepare, identity
and capture from tools/measure_discord_chat.py under the canonical
bundle lease. Inputs matched before and after each launch. Fresh
processes, profiles and browser caches, retained OS caches, offline
SOCKS sink, author JavaScript off, 1280×800 document at 1×. A alternated
general and direct, then direct and Chrome. B reversed both starting
orders. One-minute load on 18 CPUs during timing ranged 100.19–133.82
in A and 142.15–173.61 in B.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A general style construction instructions | 4804736337, 4775275642 | 4790005989.5 |
| A direct style construction instructions | 4773938712, 4759774282 | 4766856497.0 |
| A general capture instructions | 13885078348, 13795188925 | 13840133636.5 |
| A direct capture instructions | 13824275518, 13867234173 | 13845754845.5 |
| A general hint test ms | 5054, 5209, 4380, 4632, 4869, 4544 | 4750.5 |
| A direct hint test ms | 4503, 4869, 4269, 5298, 4504, 4293 | 4503.5 |
| A Chrome browser test ms | 4513, 2921, 4890, 3056 | 3784.5 |
| A direct browser test ms | 4233, 5267, 4819, 6372 | 5043.0 |
| B general style construction instructions | 4799902005, 4754366297 | 4777134151.0 |
| B direct style construction instructions | 4810472286, 4854029774 | 4832251030.0 |
| B general capture instructions | 13990177384, 13849355979 | 13919766681.5 |
| B direct capture instructions | 13798951953, 13934137606 | 13866544779.5 |
| B general hint test ms | 6130, 6021, 5464, 5081, 5435, 5741 | 5602.5 |
| B direct hint test ms | 5131, 6547, 5874, 5084, 4860, 6428 | 5502.5 |
| B Chrome browser test ms | 4962, 4478, 4441, 2826 | 4459.5 |
| B direct browser test ms | 5604, 5705, 5380, 5437 | 5520.5 |

Profiles recorded 9046 style construction calls each. Median style
instructions rose 0.10% and capture instructions fell 0.15%. Each metric
improved in two of four pairs. Unprofiled launch through PNG write took
4976.5 ms median versus 5145 ms general. Direct won 7/12 pairs with a
median paired saving of 181 ms, ranging from 999 ms faster to 687 ms
slower. The variation under load leaves the end-to-end gain uncertain.

Chrome for Testing 159.0.8154.6 won 6/8 pairs at 4459.5 ms median
versus 5408.5 ms for Vox. Chrome reported 723 sheets and 20 message
bodies throughout with four distinct PNGs per group. All 44 Vox crops
matched the Vox reference. Browser, driver and guard exits were zero.
This measures only the frozen chat.

Guarded staged V compiled css/html_hint_dispatch_test.v with
-memory-limit 10G -enable-globals -prealloc -gc none -d vox_js_heap
-cc clang -o Build/dsc1212/current_test. Separate guarded execution
passed in both modes with VOX_ARENA_POISON=1. Guarded Python 3.11
with tools and temporary Pillow on PYTHONPATH passed all 325 tests via
-m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py.
Test and guard exits were zero.

## Short custom property tokens, December 15

An initial guarded --profile-thread run on the HTML hint build recorded
480,330,548 main-thread instructions in 3142 declaration input intervals.
Commit `58803be1a` extends the existing deferred block index to nonempty
values under eight bytes. Each separate VOX_CUSTOM_TOKEN_BUFFER_DIAGNOSTICS=1
run confirmed 180 avoided tokenizations with reuse and zero with
VOX_RETOKENIZE_SHORT_CUSTOM_VALUES=1. Only identical source spellings
share scratch components. CSSOM exports still own independent tokens.

Parallel production receipt `20261215-130854-7f04af57`, dirty verified
head `ca7a4a891`, inputs
`dec9bddbdef73582e4fc7b5ee854fb4146eecc51a4c52277e44cb45bd0020cfb`,
Vox `92d27d34ada8da549826bfbd3e6ddcf689873a9329e959ffab190c304b2af019`.
Libraries, Chrome, export, HTML and crop reference hashes match the
oversized cache copy section. Guarded Python used prepare, identity
and capture from tools/measure_discord_chat.py under the canonical
bundle lease. Inputs matched before and after each launch. Fresh
processes, profiles and browser caches, retained OS caches, offline
SOCKS sink, author JavaScript off, 1280×800 document at 1×. A alternated
retokenization and reuse, then reuse and Chrome. B reversed both starting
orders. One-minute load on 18 CPUs during timing ranged 147.76–191.99
in A and 120.71–151.68 in B.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A retokenize declaration input instructions | 485588919, 480610195 | 483099557.0 |
| A reuse declaration input instructions | 481885097, 542969632 | 512427364.5 |
| A retokenize capture instructions | 13967509079, 13869796524 | 13918652801.5 |
| A reuse capture instructions | 13839848690, 13846113066 | 13842980878.0 |
| A retokenize token test ms | 8380, 7498, 7014, 7818, 6580, 7124 | 7311.0 |
| A reuse token test ms | 8353, 8345, 8181, 6537, 6540, 7376 | 7778.5 |
| A Chrome browser test ms | 5514, 4824, 4799, 5790 | 5169.0 |
| A reuse browser test ms | 6642, 7087, 5636, 5574 | 6139.0 |
| B retokenize declaration input instructions | 491197257, 485023598 | 488110427.5 |
| B reuse declaration input instructions | 480813332, 511271583 | 496042457.5 |
| B retokenize capture instructions | 14109083288, 13852238956 | 13980661122.0 |
| B reuse capture instructions | 13844712085, 13829162094 | 13836937089.5 |
| B retokenize token test ms | 6216, 6259, 8954, 8996, 7050, 7868 | 7459.0 |
| B reuse token test ms | 5909, 7805, 7082, 6979, 8527, 7745 | 7413.5 |
| B Chrome browser test ms | 5898, 5799, 2254, 2735 | 4267.0 |
| B reuse browser test ms | 8498, 8596, 3728, 4920 | 6709.0 |

Each profile covered 3142 declaration input intervals. Median instructions
there rose 2.32% with two wins in four pairs. Process instructions through
capture fell in all four pairs with a 0.55% lower median. Retained for the
confirmed reduction in repeated parsing. The profiles cannot attribute
the full process difference to the change.

Unprofiled launch through PNG write took 7560.5 ms median with reuse
versus 7311 ms retokenizing. Reuse won 7/12 pairs with a median paired
saving of 33.5 ms. Results ranged from 2017 ms faster to 1546 ms slower.
Under this contention there is no demonstrated launch speedup.

Chrome for Testing 159.0.8154.6 won 7/8 pairs at 5169 ms median versus
6139 ms for Vox. Chrome reported 723 sheets and 20 message bodies throughout
with four distinct PNGs in A and three in B. All 44 Vox crops matched
the Vox reference. Browser, driver and guard exits were zero. These
results cover only the static saved chat.

Guarded staged V compiled css/borrowed_token_spelling_test.v with
-memory-limit 10G -enable-globals -prealloc -gc none -d vox_js_heap
-cc clang -o Build/dsc1240/current_test. Separate guarded execution
passed in both modes with VOX_ARENA_POISON=1. Guarded Python 3.11
with tools and temporary Pillow on PYTHONPATH passed all 325 tests via
-m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py.
Test and guard exits were zero.

## Early generated pseudo content check, December 15 (withdrawn)

Commit `ac94589b4` checks for possible content before opening a fresh
::before or ::after style batch during the seeded style walk. Existing
records still take the cleanup and invalidation path. The control used
VOX_RETAIN_LATE_PSEUDO_CONTENT_CHECK=1. Separate runs with
VOX_GENERATED_PSEUDO_CONTENT_DIAGNOSTICS=1 counted 5630 early skips
in each candidate and zero in each control. Style construction calls
fell from 9046 to 3416 in every detailed pair.

Parallel production receipt `20261215-135609-ddd983a6`, dirty verified
head `52920f772`, inputs
`995ea74daaf4c1fe214f5414c9773f39a4eca9d28f1e13b9aeece05efeaac107`,
Vox `42aa80e0914e600b0de508157f7582ae4da190a9decb6506d12240dc8a57d91b`.
Libraries, Chrome, export, HTML and crop reference hashes match the
oversized cache copy section. Guarded Python used prepare, identity
and capture from tools/measure_discord_chat.py under the canonical
bundle lease. Checked identity before and after every launch and
across cohorts. Fresh processes, profiles and browser caches, retained
OS caches, offline SOCKS sink, author JavaScript off, 1280×800 document
at 1×. A alternated late and early checks, then early and Chrome. B
reversed both starting orders. One-minute load on 18 CPUs during timing
ranged 150.30–177.25 in A and 148.68–175.31 in B.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A late pseudo recomputation instructions | 1144035881, 1136111246 | 1140073563.5 |
| A early pseudo recomputation instructions | 442666222, 443536711 | 443101466.5 |
| A late capture instructions | 13895736220, 13841105484 | 13868420852.0 |
| A early capture instructions | 13100367213, 13090167607 | 13095267410.0 |
| A late pseudo test ms | 3773, 3801, 3875, 4723, 6981, 5483 | 4299.0 |
| A early pseudo test ms | 4348, 3972, 4276, 4270, 5462, 5734 | 4312.0 |
| A Chrome browser test ms | 3064, 1978, 1664, 2184 | 2081.0 |
| A early browser test ms | 5268, 3228, 3802, 3868 | 3835.0 |
| B late pseudo recomputation instructions | 1154148395, 1142656830 | 1148402612.5 |
| B early pseudo recomputation instructions | 446012931, 442747311 | 444380121.0 |
| B late capture instructions | 13855011946, 13759314947 | 13807163446.5 |
| B early capture instructions | 13093525836, 13013846918 | 13053686377.0 |
| B late pseudo test ms | 2513, 3185, 2834, 2728, 3797, 4309 | 3009.5 |
| B early pseudo test ms | 2628, 2991, 3034, 3034, 4124, 3502 | 3034.0 |
| B Chrome browser test ms | 2119, 1653, 1979, 2007 | 1993.0 |
| B early browser test ms | 2945, 3111, 2957, 3061 | 3009.0 |

Detailed profiles reported 61.24% fewer median instructions across
2988 pseudo recomputation intervals and 5.46% fewer through PNG encoding.
Skipping 5630 pairs of stage counter reads and log writes inflates these
differences. To isolate that overhead, repeated with VOX_PROFILE_INSTRUCTIONS=1
alone, disabling both stage traces, font invalidation and style reason
diagnostics. Verified no stage entries in those logs. Load was 81.76–85.88.
The cumulative process median fell 0.67% with six wins in eight pairs
and a median paired reduction of 62,150,406 instructions.

Unprofiled launch through PNG write in A and B took 4048 ms median
early versus 3799 ms late. Early won 4/12 pairs with a paired median
regression of 185.5 ms. Chrome won all eight browser pairs at 1993 ms
median versus 3169.5 ms for Vox. Chrome had one distinct PNG in A and
three in B.

The follow-up ran two groups of four pairs per metric with the same
alternation and reversed starting orders. The following rows join the
two groups in launch order. Only the first two rows used counters.

| Mode and metric | Observations | Median |
| --- | --- | ---: |
| late capture instructions | 9254826284, 9095051669, 9205125361, 9163388103, 9178825330, 9171428429, 9095481372, 9201070432 | 9175126879.5 |
| early capture instructions | 9092622702, 9187850412, 9186824247, 9104309775, 9099426292, 9035090228, 9122390782, 9135847948 | 9113350278.5 |
| late pseudo test ms | 1627, 1559, 1766, 2644, 1558, 1700, 1714, 1712 | 1706.0 |
| early pseudo test ms | 1914, 1733, 1736, 1807, 1695, 1924, 1671, 1822 | 1771.5 |
| Chrome browser test ms | 2253, 1102, 1297, 1161, 1812, 1381, 1340, 2112 | 1360.5 |
| early browser test ms | 3333, 2403, 2210, 1700, 2280, 3401, 1904, 1756 | 2245.0 |

At load 79.48–95.67 the early check won 3/8 unprofiled pairs with a
paired median regression of 123.5 ms. Chrome won 7/8 with two and four
distinct PNGs respectively. Across both timing cohorts the early
check lost 13/20 pairs. With both cohorts showing higher median launch
time, withdrew the implementation and retained the dynamic regression
test. The small instruction reduction did not translate to faster loads.

All 84 Vox crops matched the Vox reference. Chrome for Testing
159.0.8154.6 reported 723 sheets and 20 message bodies in every run.
Browser, driver and guard exits were zero. This measures the static
saved chat only.

Guarded staged V compiled css/pseudo_recompute_inventory_test.v and
css/generated_pseudo_content_candidates_test.v with -memory-limit 10G
-enable-globals -prealloc -gc none -d vox_js_heap -cc clang -o
Build/dsc1332/{inventory,content}_test. Guarded runs passed in both
modes with VOX_ARENA_POISON=1. Guarded Python 3.11 with tools and
temporary Pillow on PYTHONPATH passed all 325 tests via
-m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py.
Recompiled and reran the inventory suite after restoration in 2cacf08f9.
All test and guard exits were zero.

## Reusing media settings during stylesheet walks, December 15

Commit `68ae15052` adds a single-launch diagnostic. Run
`python3 tools/measure_discord_chat.py OUTPUT --profile-total` under
the memory guard with CHROME and PW set as for timing. It enables only
VOX_PROFILE_INSTRUCTIONS and reports the cumulative process count at
capture_encoded. The driver rejects mixed profiling modes and stage
traces. The standalone CLI smoke run on the preceding build reported
9,267,382,374 instructions. A separate stage profile there measured
31,764,418 instructions in 13 style_media_evaluation intervals.

Commit `8ad309cdd` reuses the current media environment across cache
hits within one document or shadow scope walk. Each sheet still checks
the structure generation. A miss discards the snapshot before evaluating
rules. VOX_MEDIA_ENVIRONMENT_PER_SHEET=1 restores individual reads.
Two separate VOX_TRACE_MEDIA_ENVIRONMENT_REUSE=1 launches per mode
recorded 146,047 reuses each in the candidate and zero in the control.
These counts include media evaluations outside the style update hook.

Parallel production receipt `20261215-144159-e632e5d1`, dirty verified
head `72f542d34`, inputs
`24c47999d80b89a0168b477d4bc54623831f7a3d1ffe815eb0995f1865ad840e`,
Vox `cd2975690887de74d79dff4a0c54d6b4ab85e7902a88de760818c1d65e23f97e`.
Libraries, Chrome, export, HTML and crop reference hashes match the
oversized cache copy section. Guarded Python used prepare, identity
and capture from tools/measure_discord_chat.py under the canonical
bundle lease. Inputs matched before and after each launch. Fresh
processes, profiles and browser caches, retained OS caches, offline
SOCKS sink, author JavaScript off, 1280×800 document at 1×. A alternated
individual reads and reuse, then reuse and Chrome. B reversed both
starting orders. One-minute load on 18 CPUs during timing ranged
146.59–177.12 in A and 132.57–153.50 in B.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A per sheet media evaluation instructions | 32631950, 32488263 | 32560106.5 |
| A reuse media evaluation instructions | 19362323, 18838748 | 19100535.5 |
| A per sheet capture instructions | 9110558791, 9170197367, 9200209002, 9167971091 | 9169084229.0 |
| A reuse capture instructions | 9073146731, 9085114094, 9146268153, 9227120122 | 9115691123.5 |
| A per sheet media test ms | 2741, 2295, 3057, 4033, 3861, 3010 | 3033.5 |
| A reuse media test ms | 2310, 2841, 3631, 3537, 2749, 3330 | 3085.5 |
| A Chrome browser test ms | 2867, 1702, 1952, 2655 | 2303.5 |
| A reuse browser test ms | 2758, 3069, 3340, 4968 | 3204.5 |
| B per sheet media evaluation instructions | 33568064, 32751375 | 33159719.5 |
| B reuse media evaluation instructions | 18537041, 24532394 | 21534717.5 |
| B per sheet capture instructions | 9240110683, 9300191865, 9343483638, 9240331228 | 9270261546.5 |
| B reuse capture instructions | 9375931111, 9349544155, 9279194150, 9354883279 | 9352213717.0 |
| B per sheet media test ms | 4360, 4143, 6312, 5759, 3383, 4343 | 4351.5 |
| B reuse media test ms | 4040, 4525, 4443, 3035, 3005, 5335 | 4241.5 |
| B Chrome browser test ms | 2911, 2468, 2393, 2208 | 2430.5 |
| B reuse browser test ms | 4488, 5204, 3192, 3121 | 3840.0 |

Stage profiles included style_media_evaluation in PROFILE_STAGES.
Across 13 intervals per launch the median fell 41.57% with improvements
in all four pairs. Separate total-only process counts through PNG
encoding rose 0.36% at the median with four wins in eight pairs.
Retained for the consistent reduction in media evaluation work.

Unprofiled launch through PNG write took 3433.5 ms median with reuse
versus 3947 ms per sheet. Reuse won 7/12 pairs with a median paired
saving of 349 ms. Results ranged from 2724 ms faster to 992 ms slower.
Host load and timing variation leave the overall speedup uncertain.

Chrome for Testing 159.0.8154.6 won 7/8 pairs at 2430.5 ms median
versus 3266 ms for Vox. Chrome reported 723 sheets and 20 message
bodies throughout with three distinct PNGs in A and four in B. All
60 comparison Vox crops matched the Vox reference. Browser, driver
and guard exits were zero. This measures only the static export.

Guarded staged V compiled css/media_evaluation_memo_test.v and
css/registered_shadow_media_test.v with -memory-limit 10G -enable-globals
-prealloc -gc none -d vox_js_heap -cc clang -o Build/dsc1431/{memo,shadow}_test.
Each passed guarded execution with VOX_ARENA_POISON=1 in default mode,
with VOX_MEDIA_ENVIRONMENT_PER_SHEET=1 and with VOX_DISABLE_MEDIA_EVALUATION_MEMO=1.
Guarded Python 3.11 with tools and temporary Pillow on PYTHONPATH passed
328 tests via -m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py.
Test and guard exits were zero.

## Starting media snapshots at the first stale sheet, December 15

Commit `aa3504c59` checks the current prefix of active sheets during
enumeration. Once a sheet needs evaluation the snapshot retains that
sheet and every subsequent active sheet in order. An intervening
structural generation change falls back to a full snapshot.
VOX_FULL_MEDIA_SNAPSHOT=1 restores the full list. Two separate
VOX_TRACE_MEDIA_SNAPSHOT=1 diagnostics per mode counted 233 empty
snapshots each on the pending path and zero on the full path. The
diagnostic covers the whole load, including walks outside style updates.

Parallel production receipt `20261215-151551-ae7533fa`, dirty verified
head `3ec88f932`, inputs
`471b317195aeec0d036a63343392881ac8788ede1f3683385a1c89011b463167`,
Vox `33a67190da6aa20e76331051dde737fe96d995a2322d1c9114ca5becf8592aca`.
Libraries, Chrome, export, HTML and crop reference hashes match the
oversized cache copy section. Guarded Python used prepare, identity
and capture from tools/measure_discord_chat.py under the canonical
bundle lease. Inputs matched before and after each launch. Fresh
processes, profiles and browser caches, retained OS caches, offline
SOCKS sink, author JavaScript off, 1280×800 document at 1×. A alternated
full and pending snapshots, then pending and Chrome. B reversed both
starting orders. One-minute load on 18 CPUs during timing ranged
127.31–159.00 in A and 139.44–202.17 in B.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A full media evaluation instructions | 20171981, 19901903 | 20036942.0 |
| A pending media evaluation instructions | 9196137, 9121366 | 9158751.5 |
| A full capture instructions | 9242093654, 9231208771, 9185093134, 9327892265 | 9236651212.5 |
| A pending capture instructions | 9157878369, 9233461130, 9233703381, 9191141405 | 9212301267.5 |
| A full media test ms | 5221, 6163, 5705, 5280, 6436, 5054 | 5492.5 |
| A pending media test ms | 5778, 5179, 5565, 6273, 5928, 5989 | 5853.0 |
| A Chrome browser test ms | 4041, 3463, 3773, 4037 | 3905.0 |
| A pending browser test ms | 4768, 6347, 6057, 4525 | 5412.5 |
| B full media evaluation instructions | 20141235, 19888981 | 20015108.0 |
| B pending media evaluation instructions | 9149295, 9123751 | 9136523.0 |
| B full capture instructions | 9121463334, 9130330939, 9119675032, 9129846254 | 9125654794.0 |
| B pending capture instructions | 9222091606, 9121269829, 9137311806, 9104863177 | 9129290817.5 |
| B full media test ms | 4226, 4453, 3936, 4514, 4427, 4345 | 4386.0 |
| B pending media test ms | 4460, 4278, 3692, 3730, 4275, 5006 | 4276.5 |
| B Chrome browser test ms | 3295, 2793, 3029, 2273 | 2911.0 |
| B pending browser test ms | 4359, 3939, 4669, 4322 | 4340.5 |

Stage profiles included style_media_evaluation in PROFILE_STAGES.
Across 13 intervals per launch the median fell 54.37% with improvements
in all four pairs. Separate total-only process counts through PNG
encoding rose 0.18% at the median with four wins in eight pairs.
Retained for the consistent reduction in media evaluation work.

Unprofiled launch through PNG write took 5092.5 ms median with pending
snapshots versus 4784 ms full. Pending won 7/12 pairs with a median
paired saving of 146 ms and a mean regression of 32.75 ms. Results
ranged from 984 ms faster to 993 ms slower. The mixed timing results
under load do not establish a launch speedup.

Chrome for Testing 159.0.8154.6 won all eight pairs at 3379 ms median
versus 4597 ms for Vox. Chrome reported 723 sheets and 20 message
bodies throughout with two distinct PNGs in A and four in B. All
60 comparison Vox crops matched the Vox reference. Browser, driver
and guard exits were zero. This measures only the static export.

Guarded staged V compiled css/media_evaluation_memo_test.v and
css/registered_shadow_media_test.v with -memory-limit 10G -enable-globals
-prealloc -gc none -d vox_js_heap -cc clang -o Build/dsc1500/{memo,shadow}_test.
Each passed guarded execution with VOX_ARENA_POISON=1 in default mode,
with VOX_FULL_MEDIA_SNAPSHOT=1 and with VOX_DISABLE_MEDIA_EVALUATION_MEMO=1.
Guarded Python 3.11 with tools and temporary Pillow on PYTHONPATH passed
328 tests via -m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py.
Test and guard exits were zero.

## Linked stylesheet key comparisons, December 15

An initial guarded saved-chat trace on the media snapshot build found
1444 reused link locations and 722 reused local reads. Commit `b91efe43e`
compares the ordered source keys in place before materializing a replacement.
Owner, location, response URL and text remain part of the key. Media
changes still reach the existing CSSOM objects. VOX_EAGER_LINK_SOURCE_KEYS=1
restores the temporary array. In each separate VOX_TRACE_LOCAL_SHEET_READS=1
diagnostic the candidate avoided two arrays of 722 keys. The control
avoided none. The focused 722-entry comparison used zero temporary arena
bytes versus 57,791 on the eager path.

Parallel production receipt `20261215-154722-5dbc7f8d`, dirty verified
head `fb8134150`, inputs
`e409a5a780944d34cae2dabf660c0c3712697b43ff695bb830741c1be2ec00f9`,
Vox `503d1febf34e1dc8168ec08e68778c3d16179820664414d962df8aedadfd2a44`.
Libraries, Chrome, export, HTML and crop reference hashes match the
oversized cache copy section. Guarded Python used prepare, identity
and capture from tools/measure_discord_chat.py under the canonical
bundle lease. Inputs matched before and after each launch. Fresh
processes, profiles and browser caches, retained OS caches, offline
SOCKS sink, author JavaScript off, 1280×800 document at 1×. A alternated
eager and in-place comparisons, then Vox and Chrome. B reversed both
starting orders. One-minute load on 18 CPUs during timing ranged
68.63–84.53 in A and 66.06–87.70 in B.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A eager capture instructions | 9190419339, 9101603277, 9182949238, 9060254828 | 9142276257.5 |
| A in place capture instructions | 9220003133, 9230937354, 9059903621, 9129709396 | 9174856264.5 |
| A eager key test ms | 1890, 1804, 2226, 2228, 1911, 1708 | 1900.5 |
| A in place key test ms | 1674, 1724, 1865, 1820, 2020, 2144 | 1842.5 |
| A Chrome browser test ms | 2553, 1956, 1589, 1504 | 1772.5 |
| A in place browser test ms | 1814, 1686, 1716, 1809 | 1762.5 |
| B eager capture instructions | 9248281138, 9174242708, 9113006839, 9251598580 | 9211261923.0 |
| B in place capture instructions | 9352992037, 9167461578, 9095985859, 9226357687 | 9196909632.5 |
| B eager key test ms | 1744, 1622, 2034, 2179, 1661, 1857 | 1800.5 |
| B in place key test ms | 1875, 2184, 1612, 1634, 1634, 1857 | 1745.5 |
| B Chrome browser test ms | 1739, 1510, 1441, 1525 | 1517.5 |
| B in place browser test ms | 1666, 1693, 1684, 1515 | 1675.0 |

Total-only process instructions through PNG encoding rose 0.16% at
the median with four wins in eight pairs. Unprofiled launch through
PNG write took 1838.5 ms median in place versus 1873.5 ms eager.
The candidate won seven pairs, tied one and lost four with a median
paired saving of 53.5 ms. Results ranged from 545 ms faster to 562 ms
slower. Retained for the verified allocation reduction. The timing
variation under load leaves the overall speedup uncertain.

Chrome for Testing 159.0.8154.6 and Vox each won four pairs. Chrome
took 1557 ms median versus 1689.5 ms for Vox. Chrome reported 723
sheets and 20 message bodies throughout with two distinct PNGs in A
and three in B. All 52 comparison Vox crops matched the Vox reference.
Browser, driver and guard exits were zero. This measures the static
export only.

Guarded staged V compiled css/local_stylesheet_reads_test.v and
css/link_media_mutation_test.v with -memory-limit 10G -enable-globals
-prealloc -gc none -d vox_js_heap -cc clang -o Build/dsc1537/{allocation,media}_test.
Each passed guarded execution with VOX_ARENA_POISON=1 in default mode
and with VOX_EAGER_LINK_SOURCE_KEYS=1. Guarded Python 3.11 with tools
and temporary Pillow on PYTHONPATH passed 328 tests via
-m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py.
Test and guard exits were zero.

## Resource link relation scanning, December 15

Commit `678fa616c` scans ASCII rel tokens for stylesheet, alternate,
preload, modulepreload and icon membership. The resource loaders keep
their existing fields delimiters. The separate space-only preload
classifier is unchanged. An initial DOM test failed on Unicode case
folding (exit 1). Non-ASCII input now uses the previous parser.
The corrected test measured zero temporary arena bytes for 722 lowercase
stylesheet values versus 80,863 with VOX_SPLIT_RESOURCE_RELATIONS=1.
This control splits the same attributes and computes all five flags,
where the original callers sometimes checked fewer tokens.

A and B used parallel production receipt `20261215-155752-308acab0`,
dirty verified head `386467e47` containing the pending parser before
commit, inputs
`f9f8c894b8db40028685396909a81568080fe49708d4354a4678eddcaf6c9352`,
Vox `b135d4b74c21ac8fa9358872f62013d4524bea3c69a822e4fee8c5dda4a50f91`.
C and D used parallel production receipt `20261215-160725-cc0e18c4`,
dirty verified head `678fa616c`, inputs
`2a3b4ac1e6439ffb2ea9969f493f3841ea20340bf346a7e697afc11e7ba50a36`,
Vox `fc9dc469712150f10e2b3d5c302c222f733397a0d0e2a6720425e603df43eac7`.
Other checkout inputs changed between builds. Compare modes within
each build separately.

Libraries, Chrome, export, HTML and crop reference hashes match the
oversized cache copy section. Guarded Python used prepare, identity
and capture from tools/measure_discord_chat.py under the canonical
bundle lease. Inputs matched before and after each launch. Fresh
processes, profiles and browser caches, retained OS caches, offline
SOCKS sink, author JavaScript off, 1280×800 document at 1×. A and C
alternated split and scan, then Vox and Chrome. B and D reversed both
starting orders. Process instruction totals through PNG encoding used
profile_total without stage tracing. Timings cover unprofiled launch
through PNG write.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A split capture instructions | 9051985065, 9174682125, 9186117445, 9008655759 | 9113333595.0 |
| A scan capture instructions | 9073540965, 9020204325, 9014781699, 9030571405 | 9025387865.0 |
| A split relation test ms | 1328, 1471, 1567, 1610, 1525, 1375 | 1498.0 |
| A scan relation test ms | 1414, 1565, 1635, 1442, 1929, 1688 | 1600.0 |
| A Chrome browser test ms | 2286, 1240, 1681, 1459 | 1570.0 |
| A scan browser test ms | 1349, 1468, 1400, 1370 | 1385.0 |
| B split capture instructions | 9120325801, 9165444959, 9218130600, 9493392640 | 9191787779.5 |
| B scan capture instructions | 9135617598, 9076999040, 9083021499, 9074130835 | 9080010269.5 |
| B split relation test ms | 1364, 1387, 2236, 2078, 1643, 2292 | 1860.5 |
| B scan relation test ms | 1338, 1327, 1863, 1440, 1458, 2396 | 1449.0 |
| B Chrome browser test ms | 1549, 1674, 1353, 1833 | 1611.5 |
| B scan browser test ms | 2066, 1662, 1969, 1544 | 1815.5 |
| C split capture instructions | 9140448863, 9234937038, 9151263615, 9201854732 | 9176559173.5 |
| C scan capture instructions | 9261094780, 9245871632, 10176669235, 9089282433 | 9253483206.0 |
| C split relation test ms | 1498, 1587, 1428, 1587, 2238, 1350 | 1542.5 |
| C scan relation test ms | 1668, 1769, 1605, 1868, 1563, 1482 | 1636.5 |
| C Chrome browser test ms | 1095, 1086, 1214, 1375 | 1154.5 |
| C scan browser test ms | 1377, 1408, 1572, 1623 | 1490.0 |
| D split capture instructions | 9446490322, 9199561359, 9212409548, 9062618310 | 9205985453.5 |
| D scan capture instructions | 9241872181, 9199526656, 9128180430, 9041457964 | 9163853543.0 |
| D split relation test ms | 1611, 1488, 1680, 1307, 2344, 2149 | 1645.5 |
| D scan relation test ms | 2022, 2513, 1980, 1229, 1407, 1147 | 1693.5 |
| D Chrome browser test ms | 1546, 1246, 1595, 1387 | 1466.5 |
| D scan browser test ms | 1952, 1390, 1420, 2043 | 1686.0 |

Separate VOX_TRACE_RESOURCE_RELATIONS=1 runs recorded 10,338 scans in
each candidate and zero in every control. One-minute load on 18 CPUs
during timing ranged 36.41–44.50 in A, 29.59–50.83 in B, 51.98–68.84
in C and 45.78–55.42 in D.

In A/B the scan reduced median instructions 1.05% and won 6/12 timing
pairs, with a median paired regression of 21 ms. Median time fell from
1546 to 1511.5 ms. In C/D median instructions rose 0.22%, including a
10,176,669,235 instruction scan observation. Median time rose from 1587
to 1636.5 ms with 4/12 wins and a median paired regression of 173.5 ms.
Retained for the verified allocation reduction. These runs do not
establish an overall launch improvement.

Vox won 5/8 browser pairs in A/B at 1506 ms median versus 1611.5 ms
for Chrome. In C/D Vox won only 1/8 at 1496 ms versus 1310.5 ms.
Chrome for Testing 159.0.8154.6 reported 723 sheets and 20 message
bodies throughout with 2, 3, 3 and 3 distinct PNGs by group. All 104
Vox crops matched the Vox reference. Browser, driver and guard exits
were zero. No consistent lead on the frozen export or live-site
performance claim follows from these comparisons.

Guarded staged V compiled dom/resource_link_relations_test.v and
css/fallback_stylesheet_links_test.v with -memory-limit 10G -enable-globals
-prealloc -gc none -d vox_js_heap -cc clang. Guarded V 837e39b via
tools/test_address_bar.sh used -b c -memory-limit 10G -cc clang -gc none -w
for resources/external_styles_test.v, script/module_preload_test.v and
resources/tokenized_preloads_test.v. Final runs passed under separate
3 GiB guards with VOX_ARENA_POISON=1 in both modes. Guarded Python 3.11
with tools and temporary Pillow on PYTHONPATH passed 328 tests via
-m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py.
Final test and guard exits were zero.

## Retained SVG input comparison on the saved Discord chat

Three guarded sample runs (2 seconds at 1 ms starting about 160 ms
after launch) on parallel Vox
`fc9dc469712150f10e2b3d5c302c222f733397a0d0e2a6720425e603df43eac7`
found 23 array access samples under retained SVG input validation during
grid measurement. The initial sampling wrapper exited 1 before launch
due to an unsupported Popen argument. The corrected run passed all
three Vox crop checks. Commit 59455006c checks each pair of list lengths
once before comparing ordered attributes and child identities.
VOX_SVG_ITEM_LOOKUPS=1 selects the item lookup control. Both modes
include c978ee1fc, which invalidates layout on SVG viewport and transform
edits after a viewBox test exposed stale geometry in both modes.

Production receipt `20261215-164017-b8de2d8c`, parallel, dirty verified
head `8ff60969e`, inputs
`ec0c873fc2095074460d7eada81f2fbf909ee445e767b9ee3c590a81f3d286b2`,
Vox `98f5462a3bb10d60e0b52141e1052e1ea9b93e95f2ddfd5ad72a6f74e057bf6f`.
The library, Chrome, cached export, HTML and Vox crop hashes match the
oversized cache copy section. Guarded Python used prepare, identity
and capture from tools/measure_discord_chat.py under the canonical
bundle lease, checking inputs around each launch. Fresh processes,
profiles and browser caches, OS caches retained, offline SOCKS sink,
author scripts disabled, 1280×800 document at 1×. Times run from launch
through PNG file modification, including browser setup and encoding.
A alternated item and paired lookups, then paired and Chrome.
B reversed both starting orders. Separate diagnostics recorded
VOX_TRACE_SVG_INPUT_COMPARISON hits and inclusive absolute positioned
layout instructions. Capture instruction trials disabled stage tracing.
All timed pairs ran without profiling.

Both paired diagnostics logged 1,166 calls each, both controls zero.
One-minute load on 18 CPUs during timing ranged from 102.89 to 137.31
in A and 114.44 to 171.43 in B.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A item absolute layout instructions | 928452980, 923274416 | 925863698.0 |
| A paired absolute layout instructions | 914049002, 919047159 | 916548080.5 |
| A item capture instructions | 9012036979, 9117512644, 9106079200, 9154538619 | 9111795922.0 |
| A paired capture instructions | 9083005855, 9117757581, 9133360188, 9084202202 | 9100979891.5 |
| A item SVG test ms | 4150, 3705, 3339, 3213, 3020, 3338 | 3338.5 |
| A paired SVG test ms | 3013, 3859, 2799, 3097, 3481, 2824 | 3055.0 |
| A Chrome browser test ms | 2501, 2421, 3718, 1815 | 2461.0 |
| A paired browser test ms | 3467, 3963, 2884, 3414 | 3440.5 |
| B item absolute layout instructions | 920519313, 919336759 | 919928036.0 |
| B paired absolute layout instructions | 916739601, 922496183 | 919617892.0 |
| B item capture instructions | 9127969979, 9169325667, 9175036913, 9098660162 | 9148647823.0 |
| B paired capture instructions | 9214623891, 9132817072, 9066189375, 9180313441 | 9156565256.5 |
| B item SVG test ms | 3368, 3470, 3476, 5530, 5737, 5754 | 4503.0 |
| B paired SVG test ms | 2953, 3248, 3581, 4769, 4772, 6993 | 4175.0 |
| B Chrome browser test ms | 4370, 2736, 4708, 2894 | 3632.0 |
| B paired browser test ms | 6332, 6377, 7668, 6331 | 6354.5 |

The median across four absolute layout observations per mode fell
0.43% (921,896,864.5 to 917,893,380 instructions, ten calls per run).
Median total capture instructions rose 0.03% across eight pairs.
Paired lookups won 8/12 timing pairs, with median capture time falling
from 3473 to 3364.5 ms. Individual changes ranged from 1137 ms faster
to 1239 ms slower. Given contention and the spread in control timings,
these observations cannot establish a repeatable end-to-end gain.

Chrome for Testing 159.0.8154.6 won 7/8 pairs. Chrome's median was
2815 ms and Vox's was 5147 ms. All 60 Vox crops matched the fixed Vox
reference. Chrome reported 723 sheets and 20 message bodies throughout,
with three distinct PNG hashes in each group. Browser, driver and guard
exits were zero. Cross-browser pixel equality and live performance
remain unverified.

Guarded staged V compiled layout/retained_simple_svg_input_storage_test.v,
layout/retained_simple_svg_test.v and layout/retained_flow_svg_trees_test.v
with -memory-limit 10G -enable-globals -prealloc -gc none -d vox_js_heap
-cc clang. The initial storage compile exceeded a 3 GiB guard (125,
child 137). All three suites passed after compilation under the default
12 GiB guard and execution under 3 GiB with VOX_ARENA_POISON=1 in
both lookup modes. The flow suite initially failed on SVG text because
in-place sibling edits skipped the builder. Disabling in-place updates
confirmed the cause. Commit 68a6aed9c isolates flow validation, which
also passed with VOX_DISABLE_RETAINED_FLOW_SVG_TREES=1. Guarded Python
3.11 with tools and temporary Pillow on PYTHONPATH passed 328 tests via
-m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py.
Final test and guard exits were zero.

## Literal custom property names in CSS substitution, December 15

Three guarded macOS sample runs on the preceding section's Vox build
started about 220 ms after launch (3 seconds at 1 ms). The first also
traced process and thread stages. The second showed 49 samples in
ParserTokenStream.consume_a_token under replace_a_var_function_from_spans.
All three Vox reference crops passed. Commit 3655e3620 reads a lone
identifier directly after the argument grammar accepts it, including
in var() calls with fallbacks and inherit(). Dynamic names and extra
tokens still use the stream. VOX_STREAM_SUBSTITUTION_NAMES=1 selects
the stream control in the same binary. Two separate runs per mode with
VOX_LEAF_SUBSTITUTION_DIAGNOSTICS=1 recorded 8,495 literal name reads
each on the new path and zero on the control.

Parallel production receipt `20261215-170509-60a4ce8e`, dirty verified
head `753e97beb`, inputs
`9b8e8557f4eae3765e3cfe3b1a12f2fb880b86a22bfc6b0f118519a6465816c4`,
Vox `8c0a094a4ff676a8546f18684574b5bedbfa89aa97f4bae528c703f7af557cb4`.
Libraries, Chrome for Testing 159.0.8154.6, export, HTML and Vox crop
hashes match the retained SVG comparison. Guarded Python called prepare,
identity and capture from tools/measure_discord_chat.py with the canonical
bundle lease and input checks before and after each capture. Fresh
processes, profiles and browser caches, OS caches retained, offline
SOCKS sink, author JavaScript off, 1280×800 document at 1×. Launch
through PNG file modification including setup and encoding. Stage
profiling, total-only counting and unprofiled timings ran separately.
A alternated stream and literal, then literal and Chrome. B reversed
both starting orders. One-minute load on 18 CPUs during timing ranged
58.12–72.15 in A and 39.12–47.89 in B.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A stream recursive style instructions | 2161767404, 2164882542 | 2163324973.0 |
| A literal recursive style instructions | 2159305156, 2156796108 | 2158050632.0 |
| A stream capture instructions | 9062688813, 8971578924, 8982067978, 8954880616 | 8976823451.0 |
| A literal capture instructions | 9000165978, 9096116192, 8963577101, 8969186186 | 8984676082.0 |
| A stream substitution test ms | 2526, 2054, 2406, 2746, 2184, 1842 | 2295.0 |
| A literal substitution test ms | 1731, 1783, 2596, 2135, 3067, 2805 | 2365.5 |
| A Chrome browser test ms | 2422, 1674, 1225, 1309 | 1491.5 |
| A literal browser test ms | 2444, 1451, 1418, 1425 | 1438.0 |
| B stream recursive style instructions | 2160256128, 2160874780 | 2160565454.0 |
| B literal recursive style instructions | 2153694812, 2158240883 | 2155967847.5 |
| B stream capture instructions | 8974474491, 9023474771, 9023635138, 9128014881 | 9023554954.5 |
| B literal capture instructions | 9004676607, 9105745101, 9012673676, 8947744945 | 9008675141.5 |
| B stream substitution test ms | 1618, 1594, 1293, 1391, 1172, 1168 | 1342.0 |
| B literal substitution test ms | 1442, 1437, 1291, 1456, 1304, 1168 | 1370.5 |
| B Chrome browser test ms | 1076, 1377, 1576, 1594 | 1476.5 |
| B literal browser test ms | 1196, 1352, 1240, 2708 | 1296.0 |
| C Chrome browser test ms | 1770, 1616, 2101, 1744, 3008, 1902, 2252, 1804 | 1853.0 |
| C literal browser test ms | 2236, 2207, 2216, 4722, 3032, 2851, 2442, 3078 | 2646.5 |
| D Chrome browser test ms | 2490, 1757, 2319, 1577, 2844, 1655, 1676, 1720 | 1738.5 |
| D literal browser test ms | 3054, 2776, 3007, 2904, 2695, 2909, 2078, 2150 | 2840.0 |

Recursive style update instructions fell in 4/4 pairs (13 calls per
launch), with a median paired reduction of 4,597,606.5 instructions.
The median across each mode fell 0.18%. Total capture instructions
were essentially flat (9,002,771,374.5 versus 9,002,421,292.5).
Literal names won 6/12 unprofiled pairs with one tie. The medians
were 1730 ms for streams and 1593.5 ms for literal names, but the
median paired saving was only 1 ms. The change simplifies the common
name parser and reduced measured style work. Overall speedup remains
inconclusive.

In A/B Vox won 3/8 browser pairs despite the lower median (1421.5 ms
versus 1476.5 ms). C/D repeated the same alternating browser protocol
with eight pairs per group on identical inputs. Host load rose again,
ranging from 58.06 to 146.87 in C and 96.02 to 144.40 in D. Vox won
1/16 pairs at 2813.5 ms median versus 1787 ms for Chrome. All 76 Vox
crops matched the Vox reference. Chrome reported 723 sheets and 20
message bodies throughout with 4, 2, 4 and 4 distinct PNGs by group.
Browser, driver and guard exits were zero. These runs do not establish
cross-browser pixel equality, a consistent speed lead or live behavior.

Guarded staged V compiled css/substitution_argument_spans_test.v and
css/substitution_flattening_test.v with -memory-limit 10G -enable-globals
-prealloc -gc none -d vox_js_heap -cc clang. Both passed under 3 GiB
guards with VOX_ARENA_POISON=1 in both modes. Guarded Python 3.11
with tools and temporary Pillow on PYTHONPATH passed 328 tests via
-m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py.
Test and guard exits were zero.

## Batching inherited initial values, December 15

Three guarded 5-second sample attempts on the preceding section's
Vox build passed the crop check but yielded no useful top-of-stack
summary. The earlier inherited-value counts motivated this experiment.
Commit cb28130c1 uses the existing eligibility flags to collect indices
when the computation order is initialized. On a fresh unobserved style
with no parent animation to inherit, a pass marks inherited properties
that already hold the identical initial pointer and have no local winner.
It clears those entries from the schedule before walking dependency order.
VOX_SCHEDULE_INHERITED_DEFAULTS=1 keeps them in the loop. Separate
VOX_TRACE_INHERITED_DEFAULTS=1 diagnostics counted 178,322 initial
values and 15,993 nondefault values per launch. All initial hits moved
to the batch on the new path.

Parallel production receipt `20261215-174037-45874091`, dirty verified
head `0f0034fe6`, inputs
`b249a0004102b75833dfc49717ba0af3db6b16d6d98c28109a977db0ec36e84c`,
Vox `871a5c0dba36ee19f1ce7e225f8637e2a99d777a8eb42962799e0e920f43c6bb`.
Libraries, Chrome for Testing 159.0.8154.6, export, HTML and Vox crop
hashes match the preceding comparison. Guarded Python called prepare,
identity and capture from tools/measure_discord_chat.py under the canonical
bundle lease, checking input hashes around every launch. Fresh processes,
profiles and browser caches, OS caches retained, offline SOCKS sink,
author JavaScript off, 1280×800 document at 1×. Launch through PNG
file modification including setup and encoding. Main-thread computed
property counts, total process counts through encoding and unprofiled
timings ran separately. A alternated loop and batch, then batch and
Chrome. B reversed both starting orders.
One-minute load on 18 CPUs ranged from 206.67 to 248.35 during A timing
and 220.07 to 266.13 during B.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A loop computed property instructions | 1069737989, 1071954384 | 1070846186.5 |
| A batch computed property instructions | 1057167722, 1034695752 | 1045931737.0 |
| A loop capture instructions | 9401040605, 9177593323, 9210365920, 9133653321 | 9193979621.5 |
| A batch capture instructions | 9182067193, 9177022528, 9119936990, 9178372597 | 9177697562.5 |
| A loop inheritance test ms | 7232, 4869, 4701, 6020, 5875, 5996 | 5935.5 |
| A batch inheritance test ms | 6033, 5634, 5897, 6775, 4926, 5502 | 5765.5 |
| A Chrome browser test ms | 4005, 4149, 3987, 3634 | 3996.0 |
| A batch browser test ms | 6527, 4806, 6258, 7214 | 6392.5 |
| B loop computed property instructions | 1069555298, 1071908748 | 1070732023.0 |
| B batch computed property instructions | 1032203689, 1035913122 | 1034058405.5 |
| B loop capture instructions | 9195792572, 9156467730, 9229184855, 9186814824 | 9191303698.0 |
| B batch capture instructions | 9184500172, 9103998827, 9136619017, 9168483594 | 9152551305.5 |
| B loop inheritance test ms | 6055, 7961, 7219, 6902, 7198, 8643 | 7208.5 |
| B batch inheritance test ms | 5275, 9176, 9207, 6745, 7225, 9154 | 8189.5 |
| B Chrome browser test ms | 8633, 8923, 8325, 9715 | 8778.0 |
| B batch browser test ms | 9913, 10569, 17238, 18422 | 13903.5 |

Batching reduced computed property instructions in all four pairs
(3,142 calls each), with a 3.32% reduction in the median. Total capture
instructions fell in 7/8 pairs, with a 0.20% reduction in the median
and a median paired saving of 35,400,066.5 instructions. Unprofiled
capture medians were 6478.5 ms for the loop and 6389 ms for the batch.
The batch won only 5/12 pairs and the median paired regression was
269 ms. Retained for the reduction in instructions. Severe contention
and timing variation leave the effect on elapsed time unresolved.

Chrome won all eight pairs at 6237 ms median versus 8563.5 ms for Vox.
Chrome reported 723 sheets and 20 message bodies in every run with
two distinct PNG hashes in A and three in B. All 60 Vox benchmark
crops matched the fixed Vox reference. Browser, driver and guard exits
were zero. These offline captures do not verify cross-browser pixel
equality or live Discord behavior.

Guarded staged V compiled css/computed_property_schedule_test.v and
css/layout_inheritance_proof_test.v with -memory-limit 10G -enable-globals
-prealloc -gc none -d vox_js_heap -cc clang. Both passed under 3 GiB
guards with VOX_ARENA_POISON=1 in both modes. The schedule suite also
passed separately with VOX_USE_FULL_COMPUTED_PROPERTY_ORDER=1,
VOX_USE_COMPUTED_PROPERTY_ORDER_FLAGS=0 and
VOX_RETAIN_GENERAL_INHERITED_DEFAULTS=1. Guarded Python 3.11 with tools
and temporary Pillow on PYTHONPATH passed 330 tests via
-m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py.
Test and guard exits were zero.

## Discord advertising, metrics and response headers, December 15

The saved client's scripts define advertising attribution, creative
preview and client metrics endpoints, including a POST to metrics/v2.
Commit 515754c83 blocks the ads and metrics route segments under the
same root API, version, host and non-navigation restrictions as Science.
This can disable creative previews and metrics reporting. The public
homepage did not request those routes. The tests exercise them directly.

Commit 2eaf13e8e lets browsernet and Fetch wait for the retained request
verdict before copying response fields. A missing verdict or potential
header filter still requires the fields. Diagnostic logging also keeps
the complete repeated header list. Neither the logged live run nor the
offline file benchmark isolates a speed change from this optimization.

Live and cached runs used parallel production receipt
`20261215-182329-74e3a121`, dirty verified head `7241d3c20`, inputs
`aeab198fa90a3bd04ebb24e550e06e84eb0f30cbaa71b67a276a7ba4bc354a70`,
Vox `c5b085da30fa70bb0253a850f51259791d4e7075058861f515bde4282ef9d0c0`.
Library, Chrome, export, prepared HTML and crop hashes matched the
previous section. Guarded Python used the canonical bundle lease and
tools/measure_discord_chat.py identity checks around each launch.

A private profile and cache, VOX_PROXY from the configured SOCKS5
environment, default scripting, VOX_ADBLOCK_LOG, VOX_TRACE_CAPTURE_READINESS,
LADYBIRD_DEBUG_TIMING and a two-second screenshot delay reached ready on
https://discord.com/ in a 1280×884 window. Launch through exit took
31.72 seconds. The screenshot showed navigation, login, headline, artwork
and both main buttons. The console still showed an unhandled promise
rejection for a terminated request. There were 412 request and 249
response checks, zero engine errors and five blocked checks (two each
for gtm.js and OtAutoBlock.js, one for /api/v9/track/ott). Checks may
repeat. No account was used. Signed-in behavior and universal blocking
remain unverified.

The cached chat used prepare and capture, fresh processes, profiles and
browser caches, retained OS caches, offline SOCKS sink, author scripts
off and a 1280×800 document at 1×. Two separate total-only Vox profiles
recorded 9,075,724,600 and 9,120,601,110 instructions through encoding.
Eight unprofiled pairs alternated starting with Vox, measuring launch
through PNG modification including setup and encoding.

| Browser | Times in launch order (ms) | Median (ms) |
| --- | --- | ---: |
| Vox | 6154, 6141, 5299, 7970, 8500, 9938, 8678, 7013 | 7491.5 |
| Chrome for Testing 159.0.8154.6 | 5319, 4014, 4011, 2586, 4378, 3954, 3567, 3818 | 3982.5 |

Chrome won all eight pairs. One-minute load on 18 CPUs ranged from
189.81 to 236.63, limiting timing conclusions. All ten Vox crops matched
the Vox reference. Chrome reported 723 sheets and 20 message bodies
throughout with four distinct PNG hashes. Cross-browser pixel equality
was not established. Browser, driver and guard exits were zero.

Guarded V 837e39b with -memory-limit 10G -enable-globals -cc clang
compiled adblock/discord_test.v (default GC and -gc none),
adblock/response_headers_test.v, browsernet/response_headers_test.v
and fetch/adblock_response_test.v. All binaries passed with
VOX_ARENA_POISON=1 under 3 GiB guards. Guarded Python 3.11 with tools
and temporary Pillow on PYTHONPATH passed 330 tests via
-m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py.
Test and guard exits were zero.

## Local file references and Discord error reporting, December 15

The saved client loads a named Sentry bootstrap with a hexadecimal build
suffix. Its reporting configuration uses /error-reporting-proxy/web.
Commit 4cf305328 blocks that endpoint and the plain and hashed Sentry
bootstrap paths on the existing Discord hosts. This can disable crash
reporting. The saved client also contains a generic request failure handler
with the same rejection text seen on the homepage. The message alone
does not identify an individual request.

A private public homepage run used the configured SOCKS5 endpoint via
VOX_PROXY, default scripting, empty profile and cache, VOX_ADBLOCK_LOG,
VOX_CONSOLE_DIAGNOSTICS, VOX_TRACE_CAPTURE_READINESS, LADYBIRD_DEBUG_TIMING
and a two-second screenshot delay. The 1280×884 window reached ready.
The screenshot showed the headline, illustration, login, navigation and
both primary actions. Launch through exit took 51.48 seconds. Out of 436
request and 247 response checks, five were blocked (OtAutoBlock.js and
gtm.js twice each, /api/v9/track/ott once), with zero filter errors.
The unhandled rejection persisted. The new Sentry rules were exercised
by focused tests. No signed-in page or universal blocking claim follows.

Commit 8e01ccff9 joins simple file references after validating both
paths with the existing unreserved segment rules. VOX_RETAIN_FILE_REFERENCE_RECORDS=1
uses the URL record path. Two VOX_TRACE_RESOURCE_PATHS=1 diagnostics per
mode each counted 7,275 simple file records on control versus 4,293
records and 1,491 direct resolutions on the new path.

Live and offline checks used parallel receipt `20261215-185801-b7f61927`,
dirty verified head `e153cbcad`, inputs
`22e30359844aab3ed8f381d4adcef18f5116c04f5c476ada358eb1ea20e45a56`,
Vox `12deca928ef022b126d6519b95b745b6af48f299cd2e25abd0189576104a042f`.
The receipt includes the URL change before its commit. Libraries, Chrome,
prepared HTML, export and crop hashes matched the preceding comparison.
Guarded Python used tools/measure_discord_chat.py prepare, identity and
capture with the canonical bundle lease and input checks around each
launch. Offline SOCKS sink, author scripts off, 1280×800 document at 1×,
fresh processes, profiles and browser caches, retained OS caches. Total
process instructions through encoding ran separately from unprofiled
launch through PNG file modification. A alternated record and direct,
then direct and Chrome. B reversed both starting orders.
One-minute load on 18 CPUs ranged from 196.31 to 223.88 during timing
in A and 233.82 to 259.83 in B.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A record capture instructions | 9203162660, 9214072112 | 9208617386.0 |
| A direct capture instructions | 9107394439, 9171458150 | 9139426294.5 |
| A record URL test ms | 7598, 9968, 7873, 7939 | 7906.0 |
| A direct URL test ms | 7249, 7672, 7254, 7038 | 7251.5 |
| A Chrome browser test ms | 5518, 4851, 4891, 4551 | 4871.0 |
| A direct browser test ms | 8605, 7393, 7365, 7875 | 7634.0 |
| B record capture instructions | 9115568304, 9178941520 | 9147254912.0 |
| B direct capture instructions | 9121586130, 9191670638 | 9156628384.0 |
| B record URL test ms | 9109, 8489, 6670, 6573 | 7579.5 |
| B direct URL test ms | 9002, 8050, 6748, 7315 | 7682.5 |
| B Chrome browser test ms | 6083, 4075, 5790, 6958 | 5936.5 |
| B direct browser test ms | 9104, 7379, 7876, 8429 | 8152.5 |

Direct resolution reduced median capture instructions by 0.48%, with
two wins in A and two regressions in B. It won 6/8 timing pairs with
a median paired saving of 394 ms and a worst regression of 742 ms.
The pooled medians were 7906 ms for records and 7284.5 ms for direct
resolution. Severe contention limits attribution of elapsed time.
Chrome for Testing 159.0.8154.6 won 8/8 browser pairs at 5204.5 ms
median versus 7875.5 ms for Vox. All 36 Vox benchmark crops matched
the Vox reference. Chrome reported 723 sheets and 20 message bodies
throughout with three and four distinct PNG hashes by group. This
does not establish cross-browser pixel equality. Browser, driver and
guard exits were zero.

Guarded V 837e39b with -memory-limit 10G -enable-globals -cc clang
passed adblock/discord_test.v and url/simple_resource_path_test.v with
default GC and the URL suite again with -prealloc -gc none. Using
VOX_CHROME_TEST_FILE=resources/url_resolution_storage_test.v with
sh tools/test_address_bar.sh -b c -memory-limit 10G -cc clang -gc none -w
and job-local output passed both URL modes. Runtime checks used 3 GiB
guards and VOX_ARENA_POISON=1. Guarded Python 3.11 with tools and
temporary Pillow on PYTHONPATH passed 330 tests via
-m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py.
Test and guard exits were zero.

## Converting plain file URLs to local paths, December 15

Commit 979c37405 lets the CSS bridge use the same unreserved relative
path resolution as resource discovery. The browser and CSS bridge copy
the path out of a plain absolute file URL with an empty authority.
Other inputs still go through parsing and platform conversion.
VOX_RETAIN_LOCAL_RESOURCE_RECORDS=1 selects the previous paths.
Two VOX_TRACE_RESOURCE_PATHS=1 diagnostics per mode counted 1,596 direct
filesystem conversions per candidate versus zero per control. Serialized
relative resolutions rose from 1,491 to 2,935 and simple file record
constructions fell from 4,293 to 1,252 in both groups.

Parallel production receipt `20261215-193828-9615d48f`, dirty verified
head `44ec21fc2`, inputs
`9b8da2bd11126bac0863141ebfa6134d3f95b3bb41e4401e691292d23c274300`,
Vox `f55fc9986e51bec1f931ecb3b2c50e5cfbe2761a89985c7a3113e60ebd0fc852`.
Libraries, Chrome, prepared HTML, saved export and crop hashes matched
the preceding comparison. Guarded Python used prepare, identity and
capture from tools/measure_discord_chat.py with the canonical bundle
lease and input checks around each launch. Offline SOCKS sink, author
JavaScript disabled, 1280×800 document at 1×, fresh processes, profiles
and browser caches, retained OS caches. Total process instructions
through encoding ran separately from unprofiled launch through PNG
modification. A alternated record and direct, then direct and Chrome.
B reversed both starting orders. One-minute load on 18 CPUs during timing
ranged from 118.22 to 139.42 in A and 108.43 to 168.35 in B.

| Group and metric | Observations per mode in launch order | Median |
| --- | --- | ---: |
| A record capture instructions | 8972680077, 9054837567 | 9013758822.0 |
| A direct capture instructions | 9011353416, 8928604808 | 8969979112.0 |
| A record path test ms | 2524, 2725, 3114, 2826 | 2775.5 |
| A direct path test ms | 2681, 2431, 2813, 2893 | 2747.0 |
| A Chrome browser test ms | 2562, 2077, 2596, 1822 | 2319.5 |
| A direct browser test ms | 3163, 2639, 2803, 3222 | 2983.0 |
| B record capture instructions | 9039346562, 8990180295 | 9014763428.5 |
| B direct capture instructions | 9018932993, 9029317619 | 9024125306.0 |
| B record path test ms | 2651, 2460, 5200, 5675 | 3925.5 |
| B direct path test ms | 2721, 2867, 4055, 2954 | 2910.5 |
| B Chrome browser test ms | 1971, 2569, 3038, 2253 | 2411.0 |
| B direct browser test ms | 4432, 4223, 5942, 4950 | 4691.0 |

Direct conversion won 2/4 instruction pairs. Median process instructions
rose from 9,014,763,428.5 to 9,015,143,204.5. It won 4/8 timing pairs
with a median paired saving of 113.5 ms, but pooled median capture time
rose 2.32% from 2775.5 to 2840 ms. Chrome for Testing 159.0.8154.6 won
all eight browser pairs with a median of 2407.5 ms versus 3722.5 ms for
Vox. The host was heavily loaded. No end-to-end improvement established.

A separate main-thread diagnostic added parser_external_styles and
fallback_stylesheet_link_query to THREAD_STAGES. Four alternating
pairs reversed starting order after two pairs. Initial resource preload
fell in every pair, down 16.45% by median. External stylesheet installation
was effectively unchanged. Retained for the preload savings and fewer
temporary URL records.

| Main-thread instructions | Record | Direct |
| --- | --- | --- |
| Initial preload (1 call) | 62914838, 64521489, 62909596, 63219273 | 52747270, 52643091, 52741745, 52227562 |
| Parser external styles (1 call) | 191407, 191593, 191641, 191270 | 191766, 191391, 191425, 191696 |
| Fallback link query (19 calls) | 2811869, 2666943, 2697408, 2702463 | 2666696, 2710012, 2847720, 2699157 |

All 44 Vox crops including diagnostics matched the fixed Vox reference.
Chrome counted 723 sheets and 20 message bodies throughout with three
and four distinct PNG hashes by group. Browser, driver and guard exits
were zero. Cross-browser pixel equality and live-site performance
remain unverified.

Guarded V 837e39b with -memory-limit 10G -enable-globals -cc clang
compiled url/file_path_test.v with default GC and css/local_file_path_test.v
with -prealloc -gc none -d vox_js_heap. Both passed with the control
and default paths under 3 GiB guards with VOX_ARENA_POISON=1. Guarded
Python 3.11 with tools and temporary Pillow on PYTHONPATH passed 330
tests via -m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py.
Test and guard exits were zero.

## Plain selector chains, December 15

In `34d7c81eb`, skip attribute and pseudo analysis when every compound
uses only classes, IDs, tags and universal selectors. Keep invalidation,
namespace filtering and subject indexing. VOX_FULL_SELECTOR_INSIGHTS=1
restores the full walk. Two separate VOX_TRACE_PLAIN_SELECTORS=1 runs
per mode reported 24,695 skips each by default and zero in the control.

Parallel production receipt `20261215-200632-450414c8`, dirty verified
head `d24ded934`. SHA-256 identities checked around every launch under
the canonical bundle lease were

- inputs `017ecdb25f43edf2136673055caa02ca0db47a839a4f62161ae43a1eb4ba41c7`
- Vox `54e435f295c01de852bebb9d2d62afce5d502652babf46764991863ca2bcb513`
- libraries `7ee7a7f4f79d52fe9e72b46bf0883d97e8d8ca1be92128a5a739fc95b8885d7e`
- Chrome for Testing 159.0.8154.6 `cc8feb37062c287a2670c2dcb5d4de081a5fbeeb4a1a152e0ad2399b5bc6416f`
- prepared chat `e29742cc5ac0dbd1d24d4664ee5827a29c27506bbdc2e0f9ed8eaa870ab32a0d`
- cached export `572461f9a213ac92bc35c73bc18c27a5876b4244f0a379a10866e212b6664bbf`

Guarded Python used prepare, identity and capture in
tools/measure_discord_chat.py. Same offline SOCKS sink, disabled author
JS, fresh browser processes, profiles and caches, retained OS caches,
1280×800 document at 1×. Separate runs measured 12 main-thread rule
cache intervals, process instructions through PNG encoding and
unprofiled launch to PNG modification. A alternated control and plain,
then plain and Chrome. B reversed starting order. One-minute load
during timings on 18 CPUs ranged from 121.90 to 164.68 in A and
152.68 to 177.03 in B.

| Group and measure | Trials | Median |
| --- | --- | --- |
| A control rule cache instructions | 445063722, 445481962 | 445272842.0 |
| A plain rule cache instructions | 430349263, 431155174 | 430752218.5 |
| A control capture instructions | 9276966488, 8941346892 | 9109156690.0 |
| A plain capture instructions | 8968708866, 9034104583 | 9001406724.5 |
| A control CSS test ms | 2615, 2805, 3098, 3040 | 2922.5 |
| A plain CSS test ms | 3331, 3301, 3856, 2434 | 3316.0 |
| A Chrome browser test ms | 2206, 1330, 1467, 1512 | 1489.5 |
| A plain browser test ms | 2707, 2126, 2066, 2225 | 2175.5 |
| B control rule cache instructions | 445692532, 442082441 | 443887486.5 |
| B plain rule cache instructions | 431818863, 432259966 | 432039414.5 |
| B control capture instructions | 9056638080, 9061548330 | 9059093205.0 |
| B plain capture instructions | 8943353130, 9027210670 | 8985281900.0 |
| B control CSS test ms | 1947, 2440, 2266, 2147 | 2206.5 |
| B plain CSS test ms | 2401, 2039, 2302, 2248 | 2275.0 |
| B Chrome browser test ms | 1446, 1509, 1694, 1475 | 1492.0 |
| B plain browser test ms | 2158, 1829, 2432, 2544 | 2295.0 |

Rule cache instructions fell in all four pairs, down 3.10% by median.
Process instructions fell in three pairs, down 0.67% by median.
Pooled median launch time decreased from 2527.5 to 2417.5 ms, but the
plain path won only two of eight pairs and the median paired regression
was 277.5 ms. Retained for the consistent reduction in rule cache work.
No reliable launch improvement under this contention. Chrome won all
eight browser pairs, median 1492 ms against 2191.5 ms for Vox.

All 44 Vox crops matched RGBA reference
`52f5d26c22bb31857f3d6765d69b1b3c4a4995436a2b76152997a2a53d076c63`.
Each Chrome run counted 723 sheets and 20 message bodies, with two
distinct PNG hashes in A and three in B. Cross-browser pixel equality
and live Discord performance remain unverified.

Guarded V 837e39b -memory-limit 10G -enable-globals -cc clang compiled
css/plain_rule_selector_test.v with -prealloc -gc none -d vox_js_heap
and css/part_pseudo_rule_targets_test.v with default GC. Both passed
in both modes with VOX_ARENA_POISON=1 under 3 GiB guards. Python 3.11
-m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py
passed 330 checks. Browser, driver, test and guard exits were zero.

## Token-only CSS function arguments, December 15

Commit `b6ef4dc9c` skips substitution validation workspaces for a single
ordinary function whose arguments contain only tokens. Custom functions,
substitutions and nested arguments still use the existing checks.
VOX_FULL_FLAT_VALIDATION=1 restores the full walk in the same binary.
VOX_TRACE_FLAT_VALIDATION=1 counted 1,013 skips in each of two separate
diagnostics and zero in both controls.

Parallel production receipt `20261215-203829-81131b24`, dirty verified
head `ad70e6201`, inputs
`0a0ec0b56c6523f5ecb1d2512d86f1854f38a4d2377d8c072582261597d112b8`,
Vox `63e1131b1548e6914ae99f900fb95124560da01d66f7f197736cf1a020d7cf13`.
Libraries, Chrome for Testing 159.0.8154.6, prepared HTML, saved export and
crop reference hashes matched the preceding plain selector comparison.
Guarded Python used prepare, identity and capture from
tools/measure_discord_chat.py with a canonical bundle lease and identity
checks around each launch. Fresh processes, browser caches and profiles,
retained OS caches, offline SOCKS sink, author JS disabled, 1280×800 at 1×.
Main-thread stage instructions, process instructions through encoding
and unprofiled launch to PNG modification ran separately. A alternated
control and flat, then flat and Chrome. B reversed the starting orders.
Timing load on 18 CPUs ranged from 167.43 to 198.82 in A and 112.94 to
142.33 in B (one-minute average).

| Group and measure | Trials | Median |
| --- | --- | --- |
| A control declaration inputs | 577476909, 569183387 | 573330148.0 |
| A flat declaration inputs | 573014366, 573668487 | 573341426.5 |
| A control CSS parsing | 908807546, 1073499000 | 991153273.0 |
| A flat CSS parsing | 880895333, 1021344646 | 951119989.5 |
| A control custom properties | 364686405, 322892543 | 343789474.0 |
| A flat custom properties | 327812232, 324931506 | 326371869.0 |
| A control capture | 8817445759, 9681832700 | 9249639229.5 |
| A flat capture | 9359381749, 8877296768 | 9118339258.5 |
| A control Vox ms | 2492, 3875, 5043, 3663 | 3769.0 |
| A flat Vox ms | 3778, 3309, 4458, 3810 | 3794.0 |
| A Chrome browser ms | 3292, 1883, 1659, 2377 | 2130.0 |
| A flat browser ms | 4986, 2814, 2878, 4600 | 3739.0 |
| B control declaration inputs | 576280710, 572673431 | 574477070.5 |
| B flat declaration inputs | 575344004, 578914601 | 577129302.5 |
| B control CSS parsing | 990608638, 1098244506 | 1044426572.0 |
| B flat CSS parsing | 853354001, 1106152575 | 979753288.0 |
| B control custom properties | 326984134, 324228504 | 325606319.0 |
| B flat custom properties | 325772840, 326791383 | 326282111.5 |
| B control capture | 9318076580, 9007964067 | 9163020323.5 |
| B flat capture | 9402048179, 9381765927 | 9391907053.0 |
| B control Vox ms | 3758, 3277, 3809, 3431 | 3594.5 |
| B flat Vox ms | 3440, 3333, 3010, 3304 | 3318.5 |
| B Chrome browser ms | 2648, 2185, 1637, 1845 | 2015.0 |
| B flat browser ms | 2659, 3300, 2952, 3757 | 3126.0 |

Median CSS parsing instructions fell 7.84% with three of four pairs
lower, while declaration inputs and custom properties rose 0.01% and
0.21%. Total capture instructions rose 2.27% and only one pair improved.
Flat won five of eight Vox timing pairs with a pooled median of 3386.5 ms
versus 3710.5 ms and a median paired saving of 222.5 ms. Retained for
the verified workspace reduction. Variation and high contention prevent
attributing an overall speedup. Chrome won all eight browser pairs,
median 2034 ms against 3126 ms. All 44 Vox crops matched. Chrome counted
723 stylesheets and 20 message bodies every time, with three distinct
PNG hashes in each group. No cross-browser pixel or live-site claim.

Guarded V 837e39b -memory-limit 10G -enable-globals -cc clang compiled
css/arbitrary_substitution_presence_test.v with default GC and with
-prealloc -gc none -d vox_js_heap. Both passed in both modes with
VOX_ARENA_POISON=1 under 3 GiB guards. Python 3.11 -m unittest
tools/measure_discord_chat_test.py tools/*browser_instructions_test.py
passed 330 tests. Guard, browser, driver and test exits were zero.

## Empty rule lists, December 15 (withdrawn)

Commit `57f849bce` skipped document-root checks for empty root lists and
stopped before returning empty fallback lists in rule-only CSS walks.
VOX_KEEP_EMPTY_RULE_LISTS=1 restored the original behavior. Separate
VOX_TRACE_EMPTY_RULE_LISTS=1 diagnostics counted 19,757 skips of each
kind in both candidate runs and zero in both controls.

Parallel production receipt `20261215-210431-7983839d`, dirty verified
head `e5780e991`, inputs
`94581e7cad1d4f06cc2bb2dac1c271ad942d8f6cc6fc01ab39a2affc8ede7762`,
Vox `ba58e113c1652df7e1a8f1e7b02ff343c5f90e543d1f9b0c11bdb95652952df3`.
Library, Chrome for Testing 159.0.8154.6, prepared chat, export and
crop reference hashes matched the plain selector comparison.
Guarded Python used prepare, identity and capture from
tools/measure_discord_chat.py under the canonical bundle lease and
checked identity around each launch. Fresh processes, browser caches and
profiles, retained OS caches, offline SOCKS sink, author JS disabled,
1280×800 at 1×. Separate runs measured 2,988 main-thread pseudo-element
recomputations, process instructions through PNG encoding and unprofiled
launch through PNG modification. A alternated control and skip, then
skip and Chrome. B reversed starting orders. One-minute load on 18 CPUs
during timing ranged 138.81–180.60 in A and 166.97–196.90 in B.

| Group and measure | Trials | Median |
| --- | --- | --- |
| A control pseudo instructions | 1685900530, 1656893535 | 1671397032.5 |
| A skip pseudo instructions | 1655637948, 1677063176 | 1666350562.0 |
| A control capture instructions | 8900047141, 8935719080 | 8917883110.5 |
| A skip capture instructions | 9013933420, 8941138722 | 8977536071.0 |
| A control Vox ms | 3299, 3243, 3379, 3678 | 3339.0 |
| A skip Vox ms | 3635, 3231, 2857, 3241 | 3236.0 |
| A Chrome browser ms | 3284, 2168, 2229, 1930 | 2198.5 |
| A skip browser ms | 3200, 3187, 3136, 3443 | 3193.5 |
| B control pseudo instructions | 1661136065, 1660501079 | 1660818572.0 |
| B skip pseudo instructions | 1645793480, 1652974457 | 1649383968.5 |
| B control capture instructions | 8937347847, 8939973331 | 8938660589.0 |
| B skip capture instructions | 8954331079, 9007312651 | 8980821865.0 |
| B control Vox ms | 3226, 3240, 2685, 2994 | 3110.0 |
| B skip Vox ms | 3545, 3734, 3052, 2925 | 3298.5 |
| B Chrome browser ms | 2082, 2460, 2253, 1928 | 2167.5 |
| B skip browser ms | 3109, 3597, 3046, 3182 | 3145.5 |

Median pseudo-element instructions dropped 0.39%, but total capture
instructions increased in all four pairs, up 0.50% by median. The
candidate won four of eight timing pairs with pooled medians of 3236 ms
versus 3241.5 ms and a median paired regression of 153.5 ms. Withdrew
the shortcut and kept coverage for attribute rules between empty root
and fallback lists. Chrome won seven of eight pairs against the candidate
with median 2198.5 ms versus 3184.5 ms. All 44 Vox crops matched the
reference. Chrome counted 723 sheets and 20 message bodies throughout,
with four distinct PNG hashes in A and three in B. No cross-browser
pixel equality or live-site speed claim.

Guarded V 837e39b -memory-limit 10G -enable-globals -cc clang compiled
css/rule_bucket_iterator_test.v with -prealloc -gc none -d vox_js_heap
and css/generated_pseudo_content_candidates_test.v with default GC.
Both passed in both modes with VOX_ARENA_POISON=1 under 3 GiB guards.
Python 3.11 -m unittest tools/measure_discord_chat_test.py
tools/*browser_instructions_test.py passed 330 tests. Browser, driver,
test and guard exits were zero.
The restored iterator passed the expanded preallocation test as well.

## Empty initial stylesheet media, December 15

Three guarded macOS sample runs on the preceding empty-list experiment
build started 250 ms after launch (2 seconds at 1 ms). All three crops
matched. The third found 106 samples in font rule presence checks below
MediaList.set_media_text during linked sheet installation. Resetting
an empty list expires the shared media and font structure generation.

Commit `a49c8378c` preserves an already empty list on a new, unevaluated
sheet with no registered owners when its requested media string is empty.
Nested queries still evaluate before activating fonts for an owner node.
Later setters and nonempty lists retain the complete mutation path.
VOX_RESET_EMPTY_INITIAL_MEDIA=1 restores the control. Separate runs
with VOX_TRACE_EMPTY_INITIAL_MEDIA=1 recorded 723 avoided resets in
each candidate and zero in both controls.

Parallel production receipt `20261215-214037-5e6af710`, dirty verified
head `a49c8378c`, inputs
`0fe9a41fca3118d801f8dacdbc8509eefb2c489b940b6a020c979b1364234414`,
Vox `30f2032d12acfde69ccd990527eae1ae48e92a6a11ae1afcb1f10f7460451ff3`.
Library, Chrome for Testing 159.0.8154.6, prepared chat, saved export
and crop hashes matched the plain selector comparison. Guarded Python
used prepare, identity and capture from tools/measure_discord_chat.py
with the canonical bundle lease, verifying identities around every
launch and between cohorts. Fresh processes, browser caches and profiles,
retained OS caches, offline SOCKS sink, author JS disabled, 1280×800 at
1×. Separate runs measured main-thread style updates (61 calls except
67 in the second A control), process instructions through PNG encoding
and unprofiled launch through PNG modification. A alternated control
and preserve, then preserve and Chrome. B reversed the starting orders.
Timing load on 18 CPUs ranged 86.06–103.01 in A and 63.83–83.01 in B
(one-minute averages).

| Group and measure | Trials | Median |
| --- | --- | --- |
| A control style update instructions | 6180203749, 6204933991 | 6192568870.0 |
| A preserve style update instructions | 6258821863, 6234534033 | 6246677948.0 |
| A control capture instructions | 8922072353, 8884566068 | 8903319210.5 |
| A preserve capture instructions | 8906847285, 8794946473 | 8850896879.0 |
| A control Vox ms | 1999, 2172, 2273, 2251 | 2211.5 |
| A preserve Vox ms | 2193, 2095, 2074, 2002 | 2084.5 |
| A Chrome browser ms | 1930, 1669, 1470, 1394 | 1569.5 |
| A preserve browser ms | 2225, 3231, 2293, 2048 | 2259.0 |
| B control style update instructions | 6348413736, 6373269416 | 6360841576.0 |
| B preserve style update instructions | 6312201500, 6345601962 | 6328901731.0 |
| B control capture instructions | 8783539166, 8848456287 | 8815997726.5 |
| B preserve capture instructions | 8917452108, 8795819432 | 8856635770.0 |
| B control Vox ms | 1775, 1606, 1594, 1497 | 1600.0 |
| B preserve Vox ms | 2336, 1493, 1497, 1929 | 1713.0 |
| B Chrome browser ms | 1516, 1569, 1199, 1267 | 1391.5 |
| B preserve browser ms | 1388, 1554, 1479, 1815 | 1516.5 |

Style update instructions rose 0.14% by median. Capture instructions
fell 0.17% with three of four pairs lower. The candidate won five of
eight timing pairs with a median paired saving of 87 ms but pooled
median rose 8% from 1887 to 2038 ms. Chrome won six of eight browser
pairs, median 1493 ms versus 1931.5 ms. Chrome counted 723 sheets and
20 message bodies throughout, with three distinct PNG hashes in A and
two in B.

A follow-up at load 42.98–51.81 used four groups of four alternating
pairs, reversing starting order between groups. Candidate won nine
of 16 with median paired saving of 137 ms. All times in ms follow.

| Mode | Follow-up launch times | Median |
| --- | --- | --- |
| Control | 1362, 2074, 2520, 1580, 2427, 1903, 1947, 1560, 1763, 1547, 2452, 1593, 1687, 3061, 1891, 1967 | 1897 |
| Preserve | 1488, 1743, 2328, 2028, 1628, 1611, 1544, 1734, 2195, 1610, 1820, 1511, 1770, 2783, 2111, 1538 | 1738.5 |

All 76 Vox benchmark crops matched the fixed reference. Retained for
the avoided invalidations. The conflicting timing medians under varying
host load leave the overall gain uncertain. No live-site or cross-browser
pixel equality claim.

Guarded V 837e39b -memory-limit 10G -enable-globals -cc clang compiled
css/font_rule_presence_test.v with -prealloc -gc none -d vox_js_heap
and css/media_evaluation_memo_test.v with default GC. The initial font
fixture used a reserved family name and a separate sheet list and failed
in both modes (exit 1). With valid names and the document list both
suites passed in both modes under 3 GiB guards with VOX_ARENA_POISON=1.
Python 3.11 -m unittest tools/measure_discord_chat_test.py
tools/*browser_instructions_test.py passed 330 tests. Final test,
sample, browser, driver and guard exits were zero.

## Local stylesheet queue depth, December 15

Three diagnostics with VOX_TRACE_LOCAL_SHEET_READS=1 and
VOX_PRELOADED_STYLESHEET_SYNTAX_DIAGNOSTICS=1 on the preceding media
build recorded 34,603, 72,593 and 23,310 µs waiting for 355 queued jobs.
All three crops matched. Commit `61470fb27` lets the single worker
prepare up to the existing small staging slot count (eight by default).
The 16 MiB small cache budget, large sheet limits, source eligibility
and installation order remain unchanged. VOX_FOUR_LOCAL_SHEET_JOBS=1
selects the four-job control.

An earlier build failed in prepare_ui2 on an obsolete dangling generated
GG test symlink. Removed that link. Parallel production receipt
`20261215-220511-30a403bd` succeeded at dirty verified head `65b64b01b`,
inputs `bf295c409216f14c0b06febba4177e51356c56cd2357d0ca2631cf95f4929cbb`,
Vox `01bdaeaec90c16e28835d5cf98c7592c51725603927ac5615d4074d70b761011`.
Library, Chrome for Testing 159.0.8154.6, saved export, prepared chat
and crop hashes matched the plain selector comparison. Guarded Python
used prepare, identity and capture in tools/measure_discord_chat.py
with the canonical bundle lease and identity checks around every launch.
Fresh processes, profiles and browser caches, retained OS caches,
offline SOCKS sink, author JS disabled, 1280×800 document at 1×.

Each group ran two diagnostic pairs with stylesheet syntax diagnostics,
one pair counting process instructions through PNG encoding, six
unprofiled Vox pairs, then two unprofiled browser pairs timed from
launch through PNG modification. Order alternated within each group
and reversed between groups. One-minute load ranges on 18 CPUs during
timing were 120.69–139.60, 113.55–134.84, 135.71–181.22 and 119.14–161.09.

| Group and measure | Trials | Median |
| --- | --- | --- |
| A four installer claims | 24, 130 | 77.0 |
| A eight installer claims | 59, 27 | 43.0 |
| A four wait µs | 170276, 161774 | 166025.0 |
| A eight wait µs | 9211, 364771 | 186991.0 |
| A four capture instructions | 9041277979 | 9041277979 |
| A eight capture instructions | 9055545430 | 9055545430 |
| A four Vox ms | 4602, 4599, 4349, 3402, 4071, 3777 | 4210.0 |
| A eight Vox ms | 4073, 4044, 4676, 5032, 3894, 3696 | 4058.5 |
| A Chrome browser ms | 3660, 2436 | 3048.0 |
| A eight browser ms | 3990, 3795 | 3892.5 |
| B four installer claims | 71, 92 | 81.5 |
| B eight installer claims | 41, 8 | 24.5 |
| B four wait µs | 149564, 164742 | 157153.0 |
| B eight wait µs | 176740, 325086 | 250913.0 |
| B four capture instructions | 8977641881 | 8977641881 |
| B eight capture instructions | 9027514215 | 9027514215 |
| B four Vox ms | 5486, 5354, 4236, 4700, 5554, 6144 | 5420.0 |
| B eight Vox ms | 4431, 4050, 4513, 4612, 5753, 6451 | 4562.5 |
| B Chrome browser ms | 3602, 3107 | 3354.5 |
| B eight browser ms | 3912, 4922 | 4417.0 |
| C four installer claims | 51, 87 | 69.0 |
| C eight installer claims | 14, 19 | 16.5 |
| C four wait µs | 190484, 119404 | 154944.0 |
| C eight wait µs | 99132, 114834 | 106983.0 |
| C four capture instructions | 8950598683 | 8950598683 |
| C eight capture instructions | 8900516827 | 8900516827 |
| C four Vox ms | 6099, 10794, 8471, 5981, 6353, 5069 | 6226.0 |
| C eight Vox ms | 7514, 7122, 7514, 6860, 8209, 4788 | 7318.0 |
| C Chrome browser ms | 4648, 4347 | 4497.5 |
| C eight browser ms | 4751, 4172 | 4461.5 |
| D four installer claims | 65, 65 | 65.0 |
| D eight installer claims | 13, 37 | 25.0 |
| D four wait µs | 152258, 226271 | 189264.5 |
| D eight wait µs | 212554, 141892 | 177223.0 |
| D four capture instructions | 8989900173 | 8989900173 |
| D eight capture instructions | 9043584430 | 9043584430 |
| D four Vox ms | 4822, 3734, 3829, 4603, 3861, 3570 | 3845.0 |
| D eight Vox ms | 2969, 3963, 4285, 4089, 3658, 5062 | 4026.0 |
| D Chrome browser ms | 5455, 4764 | 5109.5 |
| D eight browser ms | 5184, 2954 | 4069.0 |

All diagnostics confirmed the requested window and 355 jobs. Median
installer claims fell from 68 to 23, with 585 versus 218 claims overall.
Median wait fell from 163,258 to 159,316 µs but paired median wait rose
11,303 µs. Median process instructions rose 0.58% with three regressions
in four pairs. Eight jobs won 13/24 launch pairs, pooled medians 4651.5
versus 4562.5 ms and a paired median saving of 84.5 ms. Retained for the
reduced main-thread parsing work. High contention and mixed results
leave the launch improvement uncertain.

Chrome won five of eight browser pairs with a median of 4003.5 ms versus
4081 ms for Vox. Each Chrome trial counted 723 sheets and 20 message
bodies with two distinct PNG hashes per group. All 80 Vox benchmark
crops matched the reference. No live Discord or cross-browser pixel
equality claim.

Guarded V 837e39b -memory-limit 10G -enable-globals -cc clang -prealloc
-gc none -d vox_js_heap compiled css/local_stylesheet_preparation_test.v
and css/preloaded_stylesheet_syntax_test.v. Both passed with four and
eight jobs under 3 GiB guards with VOX_ARENA_POISON=1. Python 3.11
-m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py
passed 330 tests. Test, driver, browser and benchmark guard exits were zero.

## Wrapped text geometry, December 15

On the preceding queue build three guarded macOS sample runs (4 s at
1 ms, started 500 ms after launch) returned empty call graphs. Three
shorter runs (1 s at 1 ms after 250 ms) included ten samples in
inline_relative_offset under uncached_text_lines_from_typed_layout in
the third run. All six diagnostic crops matched the fixed reference.

Commit `f7aa4221a` reuses ancestor offsets and the zero-spacing decision
across consecutive text fragments from the same layout node within one
projection. VOX_REPEAT_FRAGMENT_GEOMETRY=1 repeats these calculations
per fragment. Both paths reuse the offset within a fragment when computing
the Chromium line origin. Separate VOX_TRACE_FRAGMENT_GEOMETRY=1 launches
counted 671 hits per candidate and zero per control in both groups.

After one superseded build, parallel production receipt
`20261215-230154-e5e0b42b` recorded dirty verified head `96c3b9729`,
inputs `b67d15ab9a2dfc914a607ec62432637eb4f6beb7473dea45cea78992ff1864fa`,
Vox `4e9cb7dc02e0c95b86752ba199216b357094063f87fd9bf50045185aed334b9b`.
Libraries, Chrome for Testing 159.0.8154.6, prepared chat, saved export
and crop hashes matched the plain selector comparison. Guarded Python
used prepare, identity and capture from tools/measure_discord_chat.py
under the canonical bundle lease with checks around every launch.
Fresh processes, profiles and browser caches, retained OS caches,
offline SOCKS sink, author JS disabled, 1280×800 document at 1×.
Separate profiles counted ten main-thread paint_projection intervals
(added to THREAD_STAGES) and process instructions through PNG encoding.
Unprofiled times span launch to PNG modification. A alternated control
and reuse, then reuse and Chrome. B reversed starting orders. One-minute
load on 18 CPUs during timing ranged 48.33–57.83 in A and 42.41–49.36 in B.

| Group and measure | Trials | Median |
| --- | --- | --- |
| A control projection instructions | 159586230, 159458041 | 159522135.5 |
| A reuse projection instructions | 159230857, 158941907 | 159086382.0 |
| A control capture instructions | 8818456928, 8909957363 | 8864207145.5 |
| A reuse capture instructions | 8886839885, 8860083870 | 8873461877.5 |
| A control Vox ms | 1553, 1726, 1703, 1903 | 1714.5 |
| A reuse Vox ms | 1571, 1623, 1894, 1716 | 1669.5 |
| A Chrome browser ms | 2070, 1674, 1809, 1812 | 1810.5 |
| A reuse browser ms | 1676, 1795, 1720, 1707 | 1713.5 |
| B control projection instructions | 159726877, 159119804 | 159423340.5 |
| B reuse projection instructions | 159053760, 158941323 | 158997541.5 |
| B control capture instructions | 8773283038, 8884697671 | 8828990354.5 |
| B reuse capture instructions | 8791775744, 8790194331 | 8790985037.5 |
| B control Vox ms | 1579, 1744, 1714, 1615 | 1664.5 |
| B reuse Vox ms | 1914, 1596, 1695, 2075 | 1804.5 |
| B Chrome browser ms | 1548, 1729, 1615, 1649 | 1632.0 |
| B reuse browser ms | 1513, 1785, 1852, 1585 | 1685.0 |

Projection instructions dropped in all four pairs, down 0.33% by median.
Total instructions fell 0.29% by median with two wins in four pairs.
Reuse won four of eight timing pairs with a median paired saving of
0.5 ms. Retained for reduced projection work. No reliable overall
launch improvement established. Vox won five of eight browser pairs
but its pooled median of 1713.5 ms exceeded Chrome's 1701.5 ms.
All 44 Vox crops matched. Chrome counted 723 sheets and 20 message bodies
throughout, with two distinct PNG hashes in A and one in B.

The follow-up verified the same hashes and ran four more groups of
six unprofiled alternating pairs. Vox started first in C and E, Chrome
in D and F. Loads ranged 42.23–46.45, 43.72–66.52, 63.03–69.28 and
53.49–62.80 respectively.

| Group | Launch times in ms | Median |
| --- | --- | --- |
| C Chrome | 1650, 1695, 1609, 1617, 1498, 1677 | 1633.5 |
| C Vox | 1520, 2119, 2012, 1842, 1899, 2955 | 1955.5 |
| D Chrome | 1730, 1703, 1715, 1926, 1887, 1648 | 1722.5 |
| D Vox | 2665, 2714, 3455, 3568, 3289, 2885 | 3087.0 |
| E Chrome | 1779, 1769, 1524, 1768, 1800, 1890 | 1774.0 |
| E Vox | 2810, 2430, 2458, 2220, 2094, 1950 | 2325.0 |
| F Chrome | 1808, 1788, 1682, 1591, 1937, 1553 | 1735.0 |
| F Vox | 2039, 2019, 2216, 2107, 2150, 2082 | 2094.5 |

Chrome won 23 of 24 follow-up pairs, median 1709 ms versus Vox at
2183 ms. Across all 32 browser pairs Chrome won 26, median 1709 ms
versus 2088 ms with a median paired gap of 402 ms. All 24 additional
Vox crops matched. Chrome counted 723 sheets and 20 message bodies
throughout with five distinct PNG hashes. Contention and the variation
between groups limit generalization. This measures frozen-page capture.
Cross-browser pixel equality and live Discord speed remain unverified.

Guarded V 837e39b -memory-limit 10G -enable-globals -cc clang compiled
layout/text_fragment_storage_test.v with -prealloc -gc none -d vox_js_heap
and layout/relative_inline_atomic_position_test.v with default GC.
Both passed in both modes under 3 GiB guards with VOX_ARENA_POISON=1.
Python 3.11 -m unittest tools/measure_discord_chat_test.py
tools/*browser_instructions_test.py passed 330 tests. Test, sample,
driver, browser and guard exits were zero.

## Empty flex and grid measurement caches, December 15

A guarded thread profile on the wrapped text build recorded 990,649,819
main-thread instructions in absolute positioning within 1,727,273,415
in document layout. Its crop matched the fixed reference. In `94ba79c90`
final flex and grid layout consult the measurement pool before building
ancestor percentage bases. No candidates means no key is needed. Probes
can still record new measurements and existing entries get all the same
checks. VOX_EAGER_MEASUREMENT_KEYS=1 restores key construction on misses.
Each VOX_TRACE_MEASUREMENT_KEY_SKIPS=1 diagnostic counted 684 flex and
10 grid skips in the candidate and zero in the control.

Parallel production receipt `20261215-231908-7428146d`, dirty verified
head `d56fff181`, inputs
`11c8f3b534ea59c153b462a1abe62b10cd2fc37c452e5c9b227df8a81c43be6a`,
Vox `204f68066ffff18566d6aef0021b136a9d1169f122cf7bf31750879ebf0805b1`.
Libraries, Chrome for Testing 159.0.8154.6, prepared chat, saved export
and reference crop hashes matched the plain selector comparison.
Guarded Python used prepare, identity and capture from
tools/measure_discord_chat.py with a canonical bundle lease and identity
checks around every launch. Fresh processes, profiles and browser caches,
retained OS caches, offline SOCKS sink, author JavaScript off, 1280×800
document at 1×. Separate runs measured inclusive main-thread layout and
absolute positioning, process instructions through encoding and unprofiled
launch to PNG modification. Layout calls numbered 59 except for 65 in
both modes of the first pair in B. A alternated eager and skip, then
skip and Chrome. B reversed starting orders. One-minute load on 18 CPUs
during timing ranged 30.41–39.56 in A and 23.35–27.06 in B.

| Group and measure | Trials | Median |
| --- | --- | --- |
| A eager layout instructions | 1740123961, 1734644169 | 1737384065.0 |
| A skip layout instructions | 1734022744, 1728349877 | 1731186310.5 |
| A eager absolute instructions | 982397827, 979385991 | 980891909.0 |
| A skip absolute instructions | 977169249, 974567154 | 975868201.5 |
| A eager capture instructions | 8972914675, 8937342920 | 8955128797.5 |
| A skip capture instructions | 8878529270, 8901069705 | 8889799487.5 |
| A eager Vox ms | 1552, 1992, 1524, 1484 | 1538.0 |
| A skip Vox ms | 1393, 1966, 1991, 2072 | 1978.5 |
| A Chrome browser ms | 2533, 1876, 1370, 1658 | 1767.0 |
| A skip browser ms | 2411, 1463, 1740, 1913 | 1826.5 |
| B eager layout instructions | 1712515282, 1735405588 | 1723960435.0 |
| B skip layout instructions | 1734787904, 1727228253 | 1731008078.5 |
| B eager absolute instructions | 978233239, 979628725 | 978930982.0 |
| B skip absolute instructions | 977036024, 973636366 | 975336195.0 |
| B eager capture instructions | 8778279052, 8706921608 | 8742600330.0 |
| B skip capture instructions | 8709516093, 8804250994 | 8756883543.5 |
| B eager Vox ms | 1343, 1506, 1229, 1731 | 1424.5 |
| B skip Vox ms | 1632, 1477, 1606, 1360 | 1541.5 |
| B Chrome browser ms | 2434, 1803, 1578, 2424 | 2113.5 |
| B skip browser ms | 2152, 2012, 1843, 2209 | 2082.0 |
| C eager Vox ms | 2048, 1832, 2008, 2099 | 2028.0 |
| C skip Vox ms | 2202, 2038, 1821, 1866 | 1952.0 |
| C Chrome browser ms | 2001, 2093, 2053, 2674 | 2073.0 |
| C skip browser ms | 2070, 2683, 2221, 2243 | 2232.0 |
| D eager Vox ms | 2333, 1738, 2073, 2051 | 2062.0 |
| D skip Vox ms | 2144, 1659, 1979, 2194 | 2061.5 |
| D Chrome browser ms | 1954, 2335, 1847, 1933 | 1943.5 |
| D skip browser ms | 1776, 2067, 2026, 2083 | 2046.5 |
| E eager Vox ms | 1957, 1861, 1704, 1988 | 1909.0 |
| E skip Vox ms | 1772, 1777, 1786, 2005 | 1781.5 |
| E Chrome browser ms | 1752, 1968, 1836, 1323 | 1794.0 |
| E skip browser ms | 1721, 2180, 1893, 1761 | 1827.0 |
| F eager Vox ms | 1863, 1752, 1585, 1880 | 1807.5 |
| F skip Vox ms | 1740, 1982, 1941, 1541 | 1840.5 |
| F Chrome browser ms | 1820, 1489, 1580, 1892 | 1700.0 |
| F skip browser ms | 1767, 1422, 2169, 2617 | 1968.0 |

Absolute positioning instructions fell in all four pairs, down 0.38%
by median. Layout and capture instructions each fell in three pairs,
down 0.22% and 0.19% respectively. In A and B the candidate won four
of eight timing pairs against eager but pooled median increased 6.86%
from 1515 to 1619 ms. Chrome also won four of eight, median 1839.5 ms
versus 1962.5 ms for Vox.

C through F repeated the timing pairs under the same verified hashes,
alternating with A's starting order in C and E and B's in D and F.
Load ranges were 29.39–38.78, 33.93–38.78, 31.45–36.70 and 28.72–31.45.
The candidate won 9/16 follow-up pairs against eager and 6/16 against
Chrome. Across all 24 pairs versus eager, median launch time fell from
1846.5 to 1843.5 ms, median paired saving 27.5 ms, mean regression
33.8 ms. Retained for the consistent reduction in absolute positioning
work. No reliable overall launch improvement established.

Across 24 browser pairs Chrome won 14, median 1884 ms versus 2046.5 ms
for Vox. All 92 Vox benchmark crops matched the fixed reference.
Chrome counted 723 sheets and 20 message bodies throughout with three
distinct PNG hashes in A, one in B and four across C–F. No live site
speed or cross-browser pixel equality claim.

Guarded V 837e39b -memory-limit 10G -enable-globals -cc clang -prealloc
-gc none -d vox_js_heap compiled layout/flex_measurement_layout_test.v
and layout/grid_measurement_layout_test.v. Both passed in both modes
under 3 GiB guards with VOX_ARENA_POISON=1. Python 3.11 -m unittest
tools/measure_discord_chat_test.py tools/*browser_instructions_test.py
passed 330 tests. Test, driver, browser and guard exits were zero.

## Empty inline measurement lookups, December 15

Commit `a45f3e902` checks for a same-pass entry before testing the
inline workspace, building a key or reading the font generation in
final layout. Probes can still reuse a previous layout or record a
new measurement. VOX_TRACE_INLINE_SKIPS=1 recorded 599 skips in each
diagnostic and zero with VOX_EAGER_INLINE_CHECKS=1.

Parallel production receipt `20261215-233439-97202336`, dirty verified
head `d83d8cff7`, inputs
`22f3c0fcc147a5f1908d65f95c324ac68c7ca319ecd6c6702a71300e21813e33`,
Vox `759687801604e2fb5de69240e9c9147bf0fc5010a32c784b7b5ca8df1839b54a`.
Libraries, Chrome for Testing 159.0.8154.6, saved export, prepared chat
and reference crop hashes matched the plain selector comparison.
Guarded Python called prepare, identity and capture from
tools/measure_discord_chat.py under the bundle lease with identity
checks around every launch. Fresh processes, private profiles and
browser caches, OS caches retained, offline SOCKS sink, author scripts
disabled, 1280×800 document at 1×. Separate runs measured inclusive
main-thread layout and absolute positioning, process instructions
through PNG encoding and unprofiled launch to PNG modification.
Layout ran 59 times except for A's second skip, B's first eager and
B's second skip at 65. A alternated eager and skip, then skip and
Chrome. B reversed starting orders.

| Group and measure | Trials | Median |
| --- | --- | --- |
| A eager layout instructions | 1708546600, 1731259998 | 1719903299.0 |
| A skip layout instructions | 1727705197, 1708918500 | 1718311848.5 |
| A eager absolute instructions | 975005437, 976448224 | 975726830.5 |
| A skip absolute instructions | 974496444, 974723665 | 974610054.5 |
| A eager capture instructions | 8783812953, 8820786490 | 8802299721.5 |
| A skip capture instructions | 8896748626, 8832574941 | 8864661783.5 |
| A eager Vox ms | 1182, 1084, 1476, 1065 | 1133.0 |
| A skip Vox ms | 1062, 1063, 1247, 1111 | 1087.0 |
| A Chrome browser ms | 1538, 1022, 1217, 1102 | 1159.5 |
| A skip browser ms | 1045, 1255, 1226, 1202 | 1214.0 |
| B eager layout instructions | 1730976967, 1733825056 | 1732401011.5 |
| B skip layout instructions | 1727008556, 1737316527 | 1732162541.5 |
| B eager absolute instructions | 974203887, 975838880 | 975021383.5 |
| B skip absolute instructions | 973848157, 977664183 | 975756170.0 |
| B eager capture instructions | 8875824200, 8727673293 | 8801748746.5 |
| B skip capture instructions | 8800627508, 8729205503 | 8764916505.5 |
| B eager Vox ms | 1170, 1224, 1493, 1939 | 1358.5 |
| B skip Vox ms | 1248, 1140, 1208, 1236 | 1222.0 |
| B Chrome browser ms | 1123, 1168, 1042, 1601 | 1145.5 |
| B skip browser ms | 1831, 1284, 1469, 1921 | 1650.0 |
| C eager Vox ms | 2048, 2178, 2142, 2116 | 2129.0 |
| C skip Vox ms | 2169, 2102, 2165, 2129 | 2147.0 |
| C Chrome browser ms | 1718, 1408, 1397, 1060 | 1402.5 |
| C skip browser ms | 1985, 1424, 1410, 1203 | 1417.0 |
| D eager Vox ms | 1409, 1251, 1281, 1404 | 1342.5 |
| D skip Vox ms | 1305, 1617, 1570, 1218 | 1437.5 |
| D Chrome browser ms | 1702, 956, 1384, 1209 | 1296.5 |
| D skip browser ms | 1346, 1229, 1235, 1099 | 1232.0 |
| E eager Vox ms | 1574, 1204, 1209, 1098 | 1206.5 |
| E skip Vox ms | 1608, 1195, 1176, 1092 | 1185.5 |
| E Chrome browser ms | 1103, 987, 919, 816 | 953.0 |
| E skip browser ms | 1080, 1294, 1117, 927 | 1098.5 |
| F eager Vox ms | 949, 868, 981, 924 | 936.5 |
| F skip Vox ms | 933, 966, 1128, 844 | 949.5 |
| F Chrome browser ms | 759, 824, 916, 736 | 791.5 |
| F skip browser ms | 946, 943, 939, 931 | 941.0 |

C through F repeated timings with A's starting orders in C and E
and B's in D and F. One-minute host load ranges on 18 CPUs were
13.56–14.46, 12.57–16.07, 26.38–43.60, 29.96–37.27, 26.13–30.12
and 21.93–25.24 across A–F.

Median layout instructions fell 0.22% with two wins in four pairs.
Absolute positioning fell 0.08% while process instructions through
encoding rose 0.16%. Against eager, skip won 6/8 timings in A–B and
8/16 in C–F. Pooled medians fell from 1237.5 to 1213 ms with a
12.5 ms median paired saving. The mixed counters and variation under
load leave the overall speedup uncertain.

Chrome won 19/24 browser pairs. Median launch to PNG took 1102.5 ms
in Chrome and 1227.5 ms in Vox, a median paired gap of 117.5 ms.
All 92 Vox crops matched the reference. Chrome reported 723 sheets
and 20 message bodies throughout with four PNG hashes. This saved
page comparison establishes neither live performance nor pixel parity.

Guarded V 837e39b -memory-limit 10G -enable-globals -cc clang compiled
layout/inline_measurement_layout_test.v with -prealloc -gc none
-d vox_js_heap and layout/previous_inline_measurement_test.v with
default GC. Both passed in both modes with VOX_ARENA_POISON=1 under
3 GiB guards. Python 3.11 -m unittest tools/measure_discord_chat_test.py
tools/*browser_instructions_test.py passed 330 tests. Compiler, test,
driver, browser and guard exits were zero.

## Compiled stylesheet records, December 15

A thread profile and three sample runs on the preceding inline
benchmark binary showed 71 cache encodes per profiled load and work
in selector serialization. Commit `3caafca68` zeros alignment padding
and record space together, remembers the empty string address and
shares identical selector name spellings. VOX_SCALAR_CSS_RECORDS=1
restores individual padding appends and ordinary text lookups.

Parallel production receipt `20261215-234807-367026e4`, dirty verified
head `3caafca68`, inputs
`39c705d5daa8e494bbd6d4228a62be89219418943898f0f60dc7589f8784910b`,
Vox `da51b087e84885a8beb28053732e02fa1ec48019b0f23f4622f0129ccd8a28ec`.
Libraries, Chrome 159.0.8154.6, export, chat and reference crop hashes
matched the preceding comparison. Guarded Python called prepare,
identity and capture in tools/measure_discord_chat.py with the bundle
lease and hashes checked around every launch. Fresh processes, private
profiles and caches, retained OS caches, offline SOCKS sink, author JS
disabled, 1280×800 document at 1×. Added compiled_stylesheet_encode
to THREAD_STAGES in the driver process. Measured inclusive main-thread
encoding and CSS parsing, process instructions through PNG encoding
and unprofiled launch to PNG modification in separate runs.

A alternated scalar then batch and batch then Chrome, B reversed.
C through F repeated the timings with A and B starting orders in turn.
One-minute load ranges on 18 CPUs were 14.80–16.34, 14.24–19.11,
16.03–17.78, 13.84–16.03, 12.41–13.84 and 11.57–14.19.

| Group and measure | Trials | Median |
| --- | --- | --- |
| A scalar encode instructions | 109446901, 109924483 | 109685692.0 |
| A batch encode instructions | 102879146, 104109482 | 103494314.0 |
| A scalar CSS parse instructions | 816818065, 823396011 | 820107038.0 |
| A batch CSS parse instructions | 809450533, 828111425 | 818780979.0 |
| A scalar capture instructions | 8831671459, 8990623776 | 8911147617.5 |
| A batch capture instructions | 8967265473, 8924625386 | 8945945429.5 |
| A scalar Vox ms | 949, 1010, 950, 969 | 959.5 |
| A batch Vox ms | 1031, 1111, 962, 1013 | 1022.0 |
| A Chrome browser ms | 1184, 807, 819, 797 | 813.0 |
| A batch browser ms | 938, 1030, 991, 1144 | 1010.5 |
| B scalar encode instructions | 109914159, 110411542 | 110162850.5 |
| B batch encode instructions | 102480730, 103068631 | 102774680.5 |
| B scalar CSS parse instructions | 824648073, 819843255 | 822245664.0 |
| B batch CSS parse instructions | 809799818, 811497390 | 810648604.0 |
| B scalar capture instructions | 8847681101, 8816740098 | 8832210599.5 |
| B batch capture instructions | 8839767955, 8795744475 | 8817756215.0 |
| B scalar Vox ms | 983, 959, 900, 2530 | 971.0 |
| B batch Vox ms | 946, 839, 751, 1335 | 892.5 |
| B Chrome browser ms | 950, 837, 1341, 836 | 893.5 |
| B batch browser ms | 2043, 1840, 1036, 981 | 1438.0 |
| C scalar Vox ms | 936, 973, 954, 954 | 954.0 |
| C batch Vox ms | 948, 890, 951, 946 | 947.0 |
| C Chrome browser ms | 799, 1036, 777, 715 | 788.0 |
| C batch browser ms | 961, 1075, 1078, 942 | 1018.0 |
| D scalar Vox ms | 988, 879, 1124, 1091 | 1039.5 |
| D batch Vox ms | 976, 883, 1103, 986 | 981.0 |
| D Chrome browser ms | 822, 906, 826, 810 | 824.0 |
| D batch browser ms | 926, 991, 959, 953 | 956.0 |
| E scalar Vox ms | 950, 845, 885, 830 | 865.0 |
| E batch Vox ms | 963, 915, 818, 709 | 866.5 |
| E Chrome browser ms | 786, 730, 871, 898 | 828.5 |
| E batch browser ms | 835, 882, 845, 939 | 863.5 |
| F scalar Vox ms | 967, 963, 843, 877 | 920.0 |
| F batch Vox ms | 951, 874, 851, 946 | 910.0 |
| F Chrome browser ms | 781, 1084, 920, 965 | 942.5 |
| F batch browser ms | 1075, 2214, 2060, 1483 | 1771.5 |

All four profiles per mode recorded 71 encodes. Median encoding
instructions fell 6.32% with four paired wins. CSS parsing fell 1.34%.
Process instructions rose 0.48% by pooled median despite three paired
wins. Batch won 14/24 unprofiled pairs against scalar, medians 947
and 954 ms, paired median saving 10 ms. No reliable overall gain.
Chrome won 21/24 browser pairs, median 831 ms versus Vox 991 ms.
Chrome counted 723 sheets and 20 message bodies with five PNG hashes.
All 92 Vox crops matched the fixed reference.

VOX_CSS_CACHE_DIAGNOSTICS=1 showed 71 writes in both diagnostics per
mode. In the first pair 70 files matched, one had 205 versus zero
selector entries. Both variants occurred in both modes. Grouping all
6,532 files by key and selector count yielded 88 groups, each with one
SHA-256. Of those, 75 spanned both modes covering all 71 keys. An
additional untimed pair with VOX_SERIAL_PRELOADED_STYLESHEET_SYNTAX=1
matched all 71 files byte for byte and both reference crops.

V 837e39b -memory-limit 10G -enable-globals -cc clang compiled
css/compiled_stylesheet_test.v with default GC and separately with
-prealloc -gc none -d vox_js_heap. Both passed with VOX_ARENA_POISON=1
under 3 GiB guards in default, scalar and VOX_CSS_CACHE_READ_ONLY=1
modes. Python 3.11 -m unittest tools/measure_discord_chat_test.py
tools/*browser_instructions_test.py passed 330 tests. Compiler, test,
driver, browser and guard exits were zero.

## CSS substitution replacement scans, December 16

A diagnostic on the preceding stylesheet benchmark binary recorded
6,236,866,885 inclusive main-thread style update instructions.
Commit `2375c2bb0` validates each replacement and detects nested
children in one pass. Both dashed functions and built-ins share the
same expansion limit check. VOX_SEPARATE_SUBSTITUTION_SCANS=1 restores
the two checks on replacements. Both modes skip an additional scan
when entering expansion with a known nested source, so these pairs
cannot measure that change. VOX_LEAF_SUBSTITUTION_DIAGNOSTICS=1
reported 8,660 flat and 7,246 nested classifications in each combined
run, zero in both controls and 7,421 direct var lookups in all four.

Parallel production receipt `20261215-235831-dc13d905`, dirty verified
head `2375c2bb0`, inputs
`ffb2670d48168cc159ed58d1907b56d30e1d02887e76a934362ffceab8a56cd9`,
Vox `2466ca63557a6f43996adc102df7ca333d9bd0a1c74ba3a39099bf7d901e2142`.
Libraries, Chrome for Testing 159.0.8154.6, export, chat and reference
crop hashes matched the preceding comparison. Guarded Python used
prepare, identity and capture from tools/measure_discord_chat.py under
the bundle lease with hashes checked around each launch. Fresh processes,
profiles and browser caches, retained OS caches, offline SOCKS sink,
author scripts disabled, 1280×800 document at 1×. Separate launches
measured inclusive main-thread custom property and style construction
instructions, process instructions through PNG encoding and unprofiled
launch to PNG modification. Each profile had 3,142 custom property calls.

A alternated separate and combined, then combined and Chrome. B reversed
starting orders. C through F repeated the timings with A and B starting
orders in turn. One-minute load ranges on 18 CPUs were 9.63–10.53,
8.85–9.18, 8.35–8.86, 7.97–8.37, 8.32–8.66 and 8.32–8.99.

| Group and measure | Trials | Median |
| --- | --- | --- |
| A separate custom property instructions | 235982052, 237105532 | 236543792.0 |
| A combined custom property instructions | 237724851, 235891976 | 236808413.5 |
| A separate style construction instructions | 4700216756, 4701106698 | 4700661727.0 |
| A combined style construction instructions | 4708697612, 4687070792 | 4697884202.0 |
| A separate capture instructions | 8977384719, 8847735725 | 8912560222.0 |
| A combined capture instructions | 8906661443, 8823161486 | 8864911464.5 |
| A separate Vox ms | 722, 826, 893, 860 | 843.0 |
| A combined Vox ms | 723, 722, 932, 931 | 827.0 |
| A Chrome browser ms | 1160, 725, 726, 736 | 731.0 |
| A combined browser ms | 828, 841, 803, 849 | 834.5 |
| B separate custom property instructions | 239494963, 238940369 | 239217666.0 |
| B combined custom property instructions | 239224006, 239930501 | 239577253.5 |
| B separate style construction instructions | 4726809435, 4744254102 | 4735531768.5 |
| B combined style construction instructions | 4728803915, 4736686542 | 4732745228.5 |
| B separate capture instructions | 8842110868, 8956468089 | 8899289478.5 |
| B combined capture instructions | 8860645002, 8945367461 | 8903006231.5 |
| B separate Vox ms | 823, 770, 938, 923 | 873.0 |
| B combined Vox ms | 835, 825, 850, 927 | 842.5 |
| B Chrome browser ms | 776, 714, 720, 702 | 717.0 |
| B combined browser ms | 858, 815, 876, 855 | 856.5 |
| C separate Vox ms | 834, 825, 862, 800 | 829.5 |
| C combined Vox ms | 776, 809, 877, 814 | 811.5 |
| C Chrome browser ms | 703, 729, 714, 715 | 714.5 |
| C combined browser ms | 808, 854, 784, 854 | 831.0 |
| D separate Vox ms | 838, 847, 826, 859 | 842.5 |
| D combined Vox ms | 794, 863, 850, 855 | 852.5 |
| D Chrome browser ms | 747, 710, 705, 736 | 723.0 |
| D combined browser ms | 868, 828, 832, 790 | 830.0 |
| E separate Vox ms | 866, 794, 802, 908 | 834.0 |
| E combined Vox ms | 831, 787, 800, 853 | 815.5 |
| E Chrome browser ms | 782, 726, 739, 716 | 732.5 |
| E combined browser ms | 931, 850, 781, 857 | 853.5 |
| F separate Vox ms | 871, 869, 778, 839 | 854.0 |
| F combined Vox ms | 886, 807, 805, 811 | 809.0 |
| F Chrome browser ms | 777, 936, 983, 751 | 856.5 |
| F combined browser ms | 975, 958, 1123, 944 | 966.5 |

Custom property and style construction median instruction counts rose
0.19% and 0.10% respectively with two wins each in four pairs. Median
capture instructions fell 0.21% with three wins. Combined won 12/24
unprofiled pairs against separate, pooled medians 828 and 838.5 ms,
median paired saving 0.5 ms. The shared expansion logic removes
redundant checks but the timings show no reliable speedup.

Chrome won 23/24 browser pairs, median 727.5 ms versus Vox 852 ms.
The median paired gap was 119.5 ms. All 92 Vox crops matched the
reference. Chrome counted 723 sheets and 20 message bodies throughout
with five distinct PNG hashes. Live performance remains unverified.

Guarded V 837e39b -memory-limit 10G -enable-globals -cc clang compiled
css/substitution_flattening_test.v with default GC and separately
with -prealloc -gc none -d vox_js_heap. Both passed in both scan modes
with VOX_ARENA_POISON=1 under 3 GiB guards. Python 3.11 -m unittest
tools/measure_discord_chat_test.py tools/*browser_instructions_test.py
passed 330 tests. Compiler, test, browser, driver and guard exits were zero.

## Shared CSS serialization buffer, December 16

On the preceding substitution build, one of three guarded 1 ms sample
attempts produced a usable trace. It showed nested Function.to_string
calls during CSS serialization and some waits for GPU readback. The
second sampler reported a PID error despite exiting zero and the
third exited 255. All three browser crops matched the reference.

Commit `60bebbfd9` writes nested functions and blocks into the enclosing
builder. VOX_NESTED_CSS_BUILDERS=1 restores temporary child builders.
Both modes share the new token separator checks and omit the synthetic
EOF token, so these measurements cannot isolate those changes.
VOX_TRACE_CSS_BUILDERS=1 recorded 9,798 functions and 46 blocks in
each shared diagnostic and zero in both controls.

Parallel production receipt `20261216-001016-84f7e27f`, dirty verified
head `60bebbfd9`, inputs
`ec059ca2a0d42c83587c1163f112ffe1d53bd67af4a280748c2fac9545ad89f8`,
Vox `6e9485c7badd88f97770a862f0795579b529956b909509f75780454e1e8ac48a`.
Libraries, Chrome for Testing 159.0.8154.6, export, chat and reference
crop hashes matched the preceding comparison. Guarded Python used
prepare, identity and capture from tools/measure_discord_chat.py under
the bundle lease with hashes verified around every launch. Fresh
processes, profiles and browser caches, retained OS caches, offline
SOCKS sink, author scripts disabled, 1280×800 document at 1×.
Separate launches measured inclusive main-thread declaration input
and style construction instructions, process instructions through PNG
encoding and unprofiled launch to PNG modification. Each profile
recorded 3,142 declaration input calls.

A alternated nested and shared, then shared and Chrome. B reversed
starting orders. C through F repeated the timings with A and B starting
orders in turn. Another production build overlapped the measurements.
One-minute load ranges on 18 CPUs were 15.62–17.69, 14.22–28.98,
26.27–28.34, 26.71–35.77, 31.20–39.87 and 30.96–36.66.

| Group and measure | Trials | Median |
| --- | --- | --- |
| A nested declaration instructions | 484565893, 488007565 | 486286729.0 |
| A shared declaration instructions | 483290365, 487254246 | 485272305.5 |
| A nested style construction instructions | 4705050284, 4756371981 | 4730711132.5 |
| A shared style construction instructions | 4670573835, 4702591325 | 4686582580.0 |
| A nested capture instructions | 8879092779, 8856487384 | 8867790081.5 |
| A shared capture instructions | 8781148068, 8763181674 | 8772164871.0 |
| A nested Vox ms | 1092, 1207, 1210, 1054 | 1149.5 |
| A shared Vox ms | 1110, 1099, 1216, 1108 | 1109.0 |
| A Chrome browser ms | 1382, 1090, 1016, 929 | 1053.0 |
| A shared browser ms | 1003, 1291, 1150, 1129 | 1139.5 |
| B nested declaration instructions | 489852359, 486414663 | 488133511.0 |
| B shared declaration instructions | 485394759, 487423730 | 486409244.5 |
| B nested style construction instructions | 4783829308, 4708769087 | 4746299197.5 |
| B shared style construction instructions | 4733147374, 4749279329 | 4741213351.5 |
| B nested capture instructions | 8719787547, 8872314649 | 8796051098.0 |
| B shared capture instructions | 8816557729, 8757135098 | 8786846413.5 |
| B nested Vox ms | 2065, 2181, 1987, 1885 | 2026.0 |
| B shared Vox ms | 1166, 2136, 1923, 4889 | 2029.5 |
| B Chrome browser ms | 1971, 1650, 1818, 1637 | 1734.0 |
| B shared browser ms | 1678, 1769, 2018, 1760 | 1764.5 |
| C nested Vox ms | 1707, 1712, 1346, 1212 | 1526.5 |
| C shared Vox ms | 1796, 1777, 1185, 1202 | 1489.5 |
| C Chrome browser ms | 1695, 1366, 1363, 2306 | 1530.5 |
| C shared browser ms | 1261, 1616, 2948, 1318 | 1467.0 |
| D nested Vox ms | 1527, 1571, 1543, 1260 | 1535.0 |
| D shared Vox ms | 1226, 1356, 3774, 1332 | 1344.0 |
| D Chrome browser ms | 1012, 1064, 1018, 1254 | 1041.0 |
| D shared browser ms | 1143, 1136, 2041, 1644 | 1393.5 |
| E nested Vox ms | 1282, 2018, 1770, 3278 | 1894.0 |
| E shared Vox ms | 3602, 4528, 1734, 3358 | 3480.0 |
| E Chrome browser ms | 3079, 1475, 976, 1355 | 1415.0 |
| E shared browser ms | 3382, 1280, 1147, 1245 | 1262.5 |
| F nested Vox ms | 1318, 1295, 1174, 1296 | 1295.5 |
| F shared Vox ms | 1455, 1224, 1245, 1331 | 1288.0 |
| F Chrome browser ms | 1384, 1044, 1183, 961 | 1113.5 |
| F shared browser ms | 1263, 1135, 1263, 1398 | 1263.0 |

Median declaration input, style construction and capture instructions
fell 0.18%, 0.31% and 1.04% respectively with three wins in four
pairs each. Shared won 10/24 unprofiled pairs against nested. Pooled
medians were 1344 versus 1436.5 ms but the median paired regression
was 26.5 ms and the mean regression was 365.9 ms. The shared mode
took as long as 4889 ms. No reliable launch speedup established.

Chrome won 17/24 browser pairs. Vox had the lower pooled median
(1285.5 versus 1359 ms) but took 127 ms longer by median paired
difference. High and variable contention limits interpretation.
All 92 Vox benchmark crops matched the fixed reference. Chrome counted
723 sheets and 20 message bodies throughout with five PNG hashes.
The saved page results do not establish live Discord performance.

Guarded V 837e39b -memory-limit 10G -enable-globals -cc clang compiled
css/component_serialization_test.v with default GC and separately with
-prealloc -gc none -d vox_js_heap. The latter flags also compiled
css/custom_function_scope_test.v. Both suites passed in both builder
modes with VOX_ARENA_POISON=1 under 3 GiB guards. Python 3.11
-m unittest tools/measure_discord_chat_test.py tools/*browser_instructions_test.py
passed 330 tests. Compiler, test, benchmark driver, browser and guard
exits were zero.

## Whole-surface SVG path caching, December 16 (withdrawn)

Five guarded 1 ms sample attempts on parallel Vox
`818f4485280c838049da9ac728df00445f032fb8c64634e9e066e75cf1a77a17`
took 3307, 2815, 3240, 2292 and 2658 ms through PNG modification.
All crops matched. Four traces contained main-thread stacks, the fifth
was empty despite exit zero. Metal flush stacks included 85 samples
under path regions, 72 under shape regions and 32 under mask path
images. These samples cannot explain all of the stalls.

Commit `f9ccfb27d` extended leaf caching to whole-surface paths.
VOX_TRACE_WHOLE_PATHS=1 reported zero hits and 21 draws in both
diagnostics per mode, including VOX_UNCACHED_WHOLE_PATHS=1.
Withdrawn in `e4ecf035a` because the chat paid for cache keys and
storage without avoiding a single draw.

Parallel receipt `20261216-002152-4f3ac9ab`, dirty verified head
`f9ccfb27d`, inputs
`2bcacd3d8b8c3aa88a33a8e46c90033afea9d8c8ad3967affad01c5e5727a81c`,
Vox `eb57ecda5be15cb6c26c40b1922789fa5d95892b3663c1b7b808ef26ce6332f8`.
The first experiment used the preceding serialization comparison's
library, Chrome for Testing 159.0.8154.6, export, chat and crop hashes.
Guarded Python called prepare, identity and capture from
tools/measure_discord_chat.py under a bundle lease with hashes checked
around every launch. Fresh processes, profiles and browser caches,
retained OS caches, offline SOCKS sink, author scripts disabled,
1280×800 document at 1×. Separate launches measured inclusive stages,
process instructions through PNG encoding and unprofiled launch to PNG
modification. A alternated control and candidate, then candidate and
Chrome. B reversed starting orders. C through F repeated the timings
with A and B starting orders in turn. Other builds and tests overlapped
these measurements. One-minute load on 18 CPUs ranged 16.55–19.26,
13.59–15.18, 14.17–14.84, 14.65–24.92, 26.13–37.55 and 29.49–37.55
during timing. Raster replay ran ten times except A's second control
with eleven.

| Group and measure | Trials | Median |
| --- | --- | --- |
| A uncached thread raster instructions | 693095020, 685855274 | 689475147.0 |
| A cached thread raster instructions | 691190211, 689430355 | 690310283.0 |
| A uncached process raster instructions | 884724794, 878367299 | 881546046.5 |
| A cached process raster instructions | 883504937, 882975698 | 883240317.5 |
| A uncached capture instructions | 8811042788, 8822770072 | 8816906430.0 |
| A cached capture instructions | 8762576581, 8777545491 | 8770061036.0 |
| A uncached Vox ms | 953, 888, 822, 780 | 855.0 |
| A cached Vox ms | 1106, 1008, 810, 765 | 909.0 |
| A Chrome browser ms | 1041, 673, 669, 719 | 696.0 |
| A cached browser ms | 766, 836, 741, 863 | 801.0 |
| B uncached thread raster instructions | 686129474, 693408000 | 689768737.0 |
| B cached thread raster instructions | 688486637, 688308693 | 688397665.0 |
| B uncached process raster instructions | 879796543, 884882688 | 882339615.5 |
| B cached process raster instructions | 878137808, 879900630 | 879019219.0 |
| B uncached capture instructions | 8766152574, 8823297303 | 8794724938.5 |
| B cached capture instructions | 8797613230, 8763530085 | 8780571657.5 |
| B uncached Vox ms | 872, 956, 1944, 1793 | 1374.5 |
| B cached Vox ms | 887, 998, 971, 1075 | 984.5 |
| B Chrome browser ms | 1229, 1090, 1242, 963 | 1159.5 |
| B cached browser ms | 1781, 1037, 1255, 1215 | 1235.0 |
| C uncached Vox ms | 1018, 971, 950, 1168 | 994.5 |
| C cached Vox ms | 971, 957, 1017, 1028 | 994.0 |
| C Chrome browser ms | 1402, 1036, 952, 1054 | 1045.0 |
| C cached browser ms | 1200, 1177, 1124, 1275 | 1188.5 |
| D uncached Vox ms | 1099, 1184, 2506, 1134 | 1159.0 |
| D cached Vox ms | 1166, 1146, 1163, 1101 | 1154.5 |
| D Chrome browser ms | 1357, 1577, 1697, 1624 | 1600.5 |
| D cached browser ms | 1167, 1301, 2343, 1875 | 1588.0 |
| E uncached Vox ms | 1964, 1614, 1780, 1563 | 1697.0 |
| E cached Vox ms | 1593, 2726, 1846, 1586 | 1719.5 |
| E Chrome browser ms | 2140, 1767, 1260, 1456 | 1611.5 |
| E cached browser ms | 1773, 1643, 1580, 1247 | 1611.5 |
| F uncached Vox ms | 1049, 1177, 1121, 1248 | 1149.0 |
| F cached Vox ms | 1089, 1191, 1201, 1190 | 1190.5 |
| F Chrome browser ms | 1062, 1017, 1080, 1128 | 1071.0 |
| F cached browser ms | 1157, 1159, 1665, 1325 | 1242.0 |

Cached won 12/24 versus uncached with a 1 ms median paired regression.
Chrome won 16/24 with median 1109 ms versus 1231 ms for cached Vox.
All 92 Vox crops matched the reference. Chrome had six distinct PNG
hashes and counted 723 sheets and 20 message bodies on each run.
Guarded ggshape/leaf_region_darwin_test.v passed in both modes with
the staged production module path and linker flags
`-Wl,-U,_vox_document_capture_host,-U,_vox_run_document_canvas`.

## Position checks during subtree reuse, December 16 (withdrawn)

The same samples showed subtree_reuse_blocked_with during layout.
Commit `68401b701` uses the styled child already needed to look up
committed geometry and checks its position once. The absolute-position
predicate includes fixed positioning. VOX_REPEAT_REUSE_POSITION=1
restores the repeated checks on styled children. Both modes omit the
redundant checks for children without style. The cache experiment
above was already withdrawn.

VOX_TRACE_REUSE_POSITION=1 counted 26,941 checks per candidate
diagnostic and zero per control. Parallel receipt
`20261216-002929-3ffa075d`, dirty verified head `8ec416006`, inputs
`05bf54f386c8b084bca5dad91121405ed5e555bf6f0bef328fc91781f9ce35f5`,
Vox `5b1190f2862837f3d4e93f46bd418bf0122277de573b24686332eb43785583be`.
This build included a separate PNG change. The library hash was
`4f221085086d0c6027ed761f824febbfb431fb5eb6e2e589300d1f472145923b`
in both modes. Same protocol and ordering as the preceding experiment,
with inclusive main-thread layout and absolute positioning profiles.
Layout ran 59 times except for A's second control and B's first
candidate with 65. One-minute load ranges were 18.00–21.89,
18.22–26.80, 23.40–31.50, 29.83–32.75, 37.10–46.35 and 31.25–38.76.

| Group and measure | Trials | Median |
| --- | --- | --- |
| A repeat layout instructions | 1705942432, 1707557865 | 1706750148.5 |
| A single layout instructions | 1726811882, 1726471119 | 1726641500.5 |
| A repeat absolute instructions | 974078649, 973309618 | 973694133.5 |
| A single absolute instructions | 973811630, 973859112 | 973835371.0 |
| A repeat capture instructions | 8879974517, 8932983456 | 8906478986.5 |
| A single capture instructions | 8861517099, 8857536025 | 8859526562.0 |
| A repeat Vox ms | 853, 891, 1111, 1001 | 946.0 |
| A single Vox ms | 892, 961, 2188, 1101 | 1031.0 |
| A Chrome browser ms | 1674, 1076, 956, 1008 | 1042.0 |
| A single browser ms | 2005, 1952, 1243, 1059 | 1597.5 |
| B repeat layout instructions | 1727028159, 1704598029 | 1715813094.0 |
| B single layout instructions | 1731395136, 1726934039 | 1729164587.5 |
| B repeat absolute instructions | 974183690, 974411506 | 974297598.0 |
| B single absolute instructions | 975022522, 973536333 | 974279427.5 |
| B repeat capture instructions | 8718064432, 8901382899 | 8809723665.5 |
| B single capture instructions | 8813116134, 8832579779 | 8822847956.5 |
| B repeat Vox ms | 874, 861, 1003, 1764 | 938.5 |
| B single Vox ms | 972, 854, 941, 2006 | 956.5 |
| B Chrome browser ms | 1020, 1424, 1295, 885 | 1157.5 |
| B single browser ms | 1407, 2014, 2329, 1114 | 1710.5 |
| C repeat Vox ms | 1053, 1073, 1115, 1311 | 1094.0 |
| C single Vox ms | 1108, 1159, 1196, 1468 | 1177.5 |
| C Chrome browser ms | 1458, 1383, 1647, 1927 | 1552.5 |
| C single browser ms | 1581, 2245, 2529, 2208 | 2226.5 |
| D repeat Vox ms | 2489, 1375, 1800, 1801 | 1800.5 |
| D single Vox ms | 1185, 1617, 2058, 1906 | 1761.5 |
| D Chrome browser ms | 2598, 1514, 1448, 1641 | 1577.5 |
| D single browser ms | 1578, 1715, 1762, 1952 | 1738.5 |
| E repeat Vox ms | 1788, 1510, 1788, 1298 | 1649.0 |
| E single Vox ms | 2213, 1691, 2194, 1381 | 1942.5 |
| E Chrome browser ms | 1250, 1542, 905, 894 | 1077.5 |
| E single browser ms | 1984, 1276, 1201, 1072 | 1238.5 |
| F repeat Vox ms | 1109, 1106, 1134, 1026 | 1107.5 |
| F single Vox ms | 1097, 1114, 1148, 1006 | 1105.5 |
| F Chrome browser ms | 1075, 929, 952, 869 | 940.5 |
| F single browser ms | 917, 1025, 1004, 1068 | 1014.5 |

Layout instructions rose in all four pairs, pooled median up 1.18%.
Median capture instructions fell 0.51% but the candidate won just
5/24 timing pairs against repeated checks. Median paired regression
84.5 ms. Chrome won 21/24, median 1272.5 ms versus Vox 1579.5 ms.
All 92 Vox crops matched the reference. Chrome had seven PNG hashes
and reported 723 sheets and 20 message bodies throughout. Withdrew
the change in `5c76476b5` and retained the fixed and absolute
containing block regression.

Guarded layout/unlaid_node_reuse_test.v passed on both candidate
modes and on restored code with -d vox_js_heap. Both layout and GG
tests used V 837e39b -memory-limit 10G -enable-globals -cc clang
-prealloc -gc none with VOX_ARENA_POISON=1 and 3 GiB runtime guards.
Python 3.11 -m unittest tools/measure_discord_chat_test.py
tools/*browser_instructions_test.py passed 330 tests before the paired
summary change and 332 after it.

## Restored production comparison, December 16

Verified both experiment switches absent. Parallel production receipt
`20261216-003514-7543c0de`, dirty verified head `67dd491ff`,
inputs `f93858558a5affdda599a4351ac61aacfa7e5847d62a1185a6c6c69f9bc16dd0`,
Vox `a415dd9b54e21a735fc605b8ad1486b7dd43a671fba31918e34168054031a1e2`.
Same library, Chrome, chat and crop hashes as the position experiment.
Same guarded unprofiled offline launch through PNG modification,
alternating order starting with Vox. One-minute load 16.16–23.10.

| Browser | Launch times in pair order (ms) | Median | Maximum |
| --- | --- | --- | --- |
| Vox | 956, 948, 929, 947, 841, 1286, 1528, 1481, 2620, 974, 979, 1289 | 976.5 | 2620 |
| Chrome | 1153, 827, 806, 845, 937, 1470, 1643, 1367, 1043, 821, 1368, 1159 | 1098 | 1643 |

The paired summary added in `67dd491ff` shows Chrome won seven of
twelve pairs. Vox took 108 ms longer by median paired difference
despite its lower pooled median. The 2620 ms Vox launch paired with
1043 ms in Chrome. No consistent speed lead or stall resolution.
All twelve Vox crops matched the reference. Chrome had four distinct
PNG hashes and counted 723 stylesheets and 20 message bodies throughout.
Compiler, test, sampler, browser, driver and guard exits were zero.

## Narrow partial border transfers, December 16

On the preceding restored build, VOX_LEAF_TIMING_DIAGNOSTICS=1
identified command 7 (partial rounded border) as the slowest step
in four replays, taking 30461, 25987, 18408 and 20623 µs. Four
additional thread profiles showed inclusive native raster wall/CPU
times of 254/138, 249/147, 260/151 and 261/154 ms. Border painting
accounted for 33/10, 35/11, 32/11 and 29/11 ms. The difference can
include scheduling delays and instrumentation as well as GPU waits.
It does not explain the full launch stalls.

Commit `0db5f4982` excludes the corner radius from the transfer
width below the arc and extends the strip through a square bottom
without a bottom border. VOX_WIDE_BORDER_STRIPS=1 selects the old
bounds. VOX_TRACE_BORDER_TRANSFERS=1 showed widths 307, 16, 16, 307
versus 307, 5, 5, 5 in both diagnostic pairs. For tile heights 210,
256, 256, 56 this reduces the transferred area from 89,854 to 67,310
pixels per direction while keeping the original raster surface.

Parallel production receipt `20261216-004306-fff21c5a`, dirty verified
head `8b321247d`, inputs
`d70941e7f4f092831f644c8a5d8b6d654703113125fec37916e5fbdcf85dd8fc`,
Vox `4d59b2b8913b399fcd0b23edc47828845f8ae6fd0c3af6236baecd228a6f236c`.
Libraries, Chrome for Testing 159.0.8154.6, chat, export and reference
crop hashes matched the restored comparison. Guarded Python used
tools/measure_discord_chat.py prepare, identity and capture with a
bundle lease and identity checks around every launch. Fresh processes,
profiles and browser caches, retained OS caches, offline SOCKS sink,
author scripts disabled, 1280×800 at 1×. Separate runs measured leaf
timings, inclusive main-thread border (11 calls) and raster instructions,
process instructions through encoding and unprofiled launch to PNG
modification. Group A alternated wide and narrow, then narrow and
Chrome. B reversed starting orders. C and D repeated timing with the
same respective orders. One-minute load ranges on 18 CPUs were
12.86–16.65, 12.55–15.01, 14.73–17.31 and 12.95–16.37.

| Mode and metric | Trials | Median |
| --- | --- | --- |
| wide border draw µs | 13371, 14837, 14146, 17376, 17954, 15511, 18214, 25822, 26398, 21884, 20799, 20582, 19053, 13971, 15951, 16319, 18008, 17079 | 17665.0 |
| narrow border draw µs | 13804, 13306, 15448, 21563, 15847, 17862, 21825, 25757, 23720, 18294, 17232, 18800, 16721, 15373, 16986, 16841, 16339, 15252 | 16913.5 |
| wide border instructions | 39286952, 31142407, 41562465, 38997247 | 39142099.5 |
| narrow border instructions | 40032495, 30506325, 36786697, 41123962 | 38409596.0 |
| wide raster instructions | 696308245, 682064953, 687423469, 686235775 | 686829622.0 |
| narrow raster instructions | 693062411, 683567568, 682062683, 686964732 | 685266150.0 |
| wide capture instructions | 8724330921, 8894746905, 8771467206, 8807598866 | 8789533036.0 |
| narrow capture instructions | 8865821643, 8789391080, 8845337820, 8812820385 | 8829079102.5 |
| wide Vox ms | 981, 962, 928, 1028, 948, 1334, 1095, 1118, 1102, 1269, 1301, 1845, 1258, 1462, 1309, 1509, 1612, 1608, 966, 983, 948, 960, 947, 901 | 1098.5 |
| narrow Vox ms | 975, 1049, 898, 926, 963, 1341, 1172, 1176, 1197, 1290, 1346, 1619, 1308, 1429, 1204, 1319, 1651, 1522, 969, 1001, 930, 964, 935, 954 | 1174.0 |
| Chrome browser ms | 1204, 856, 847, 843, 967, 1018, 1354, 1415, 1151, 1421, 1143, 1189, 1168, 1201, 1040, 1084, 1142, 1059, 897, 885, 864, 885, 761, 649 | 1049.5 |
| narrow browser ms | 1061, 1075, 969, 1071, 1109, 1441, 1338, 1167, 1310, 1394, 1499, 1461, 1442, 1432, 1330, 1380, 1148, 1235, 968, 1077, 1058, 1171, 826, 741 | 1169.0 |

The narrower transfer won 10/18 instrumented border pairs, median
paired saving 798 µs. Capture instruction median rose 0.45%. Narrow
won 10/24 unprofiled launch pairs with a median paired regression of
5.5 ms. Retained for smaller transfers with unchanged pixels. No
reliable full launch improvement. Chrome won 20/24 browser pairs,
median paired advantage 184 ms. All 128 Vox comparison crops matched
the reference. Chrome reported 723 sheets and 20 message bodies in
every launch, with five PNG hashes. These are offline results only.

Guarded V 837e39b -memory-limit 10G -enable-globals -cc clang -prealloc
-gc none compiled ggshape/leaf_region_darwin_test.v with staged modules
and -Wl,-U,_vox_document_capture_host,-U,_vox_run_document_canvas.
Default, wide and full transfers passed under 3 GiB guards with
VOX_ARENA_POISON=1. Python 3.11 -m unittest tools/measure_discord_chat_test.py
tools/*browser_instructions_test.py passed 332 tests and 333 after
`593f10675` exposed inclusive CPU and elapsed nanoseconds in
--profile-thread. Replayed all 12 thread logs through the new parser.
Compiler, test, browser, driver and guard exits were zero.

## Compiled stylesheet directory creation, December 16 (withdrawn)

On the preceding border build two instrumented chat launches took
230 and 244 ms inside CSS parsing with 143 and 134 ms of main-thread
CPU time. Commit `19b25ecc9` attempted direct creation of each cache
subdirectory before falling back to recursive creation. Both
VOX_CSS_CACHE_DIAGNOSTICS=1 pairs showed 61 direct creations in 71
writes versus zero in 71 with VOX_RECURSIVE_CSS_DIRS=1.

Parallel production receipt `20261216-005239-8f084e2f`, dirty verified
head `19b25ecc9`, inputs
`530ae87592b1e07c805e990e3fce464c91b2100f99827b7845d6c30ab1d41dab`,
Vox `568888482b8d2654257906feba80c33df14686cfdffbd7838f5e68f27da61daf`.
Libraries, Chrome for Testing 159.0.8154.6, export, chat and reference
crop hashes matched the preceding comparison. Guarded Python called
tools/measure_discord_chat.py prepare, identity and capture under a
bundle lease with hashes checked around every launch. Fresh processes,
profiles and browser caches, OS caches retained, offline SOCKS sink,
author scripts disabled, 1280×800 document at 1×. Separate runs
measured main-thread publication after encoding (including directory
creation, write, rename and pruning), process instructions through PNG
encoding and unprofiled launch to PNG modification.

A alternated recursive and direct, then direct and Chrome. B reversed
starting orders. C and D repeated total counts and timings with A
and B orders respectively. One-minute load ranges on 18 CPUs were
15.82–25.95, 13.16–17.35, 18.98–22.92 and 20.29–51.81. Other builds
overlapped the comparison.

| Mode and metric | Trials | Median |
| --- | --- | --- |
| recursive publish instructions | 176063453, 169201507, 170047393, 172829759, 181829768, 170941936 | 171885847.5 |
| direct publish instructions | 159403824, 159330666, 160835421, 167979126, 164306260, 161875588 | 161355504.5 |
| recursive publish CPU ns | 35984294, 25355125, 31693164, 30216248, 37043002, 32700579 | 32196871.5 |
| direct publish CPU ns | 27270165, 24391164, 28874256, 31371626, 37266042, 30666248 | 29770252.0 |
| recursive publish wall ns | 36412996, 25768215, 32620413, 31000124, 85244043, 33733333 | 33176873.0 |
| direct publish wall ns | 27599834, 24683463, 29364006, 35890332, 52150547, 31240540 | 30302273.0 |
| recursive capture instructions | 8751311163, 8794281570, 8822049237, 8729385613, 8792057921, 8942314426, 8915164671, 8900586004 | 8808165403.5 |
| direct capture instructions | 8832547957, 8844242764, 8784226276, 8917213117, 8815928782, 8873532789, 8921527403, 8924078512 | 8858887776.5 |
| recursive Vox ms | 1100, 1079, 1278, 983, 1052, 862, 837, 991, 873, 825, 819, 824, 746, 737, 771, 654, 966, 1134, 1298, 1043, 1875, 2846, 2442, 884, 2512, 2598, 2291, 2112, 1862, 1724, 1454, 1548 | 1065.5 |
| direct Vox ms | 1086, 1018, 1069, 1086, 895, 862, 930, 1016, 886, 855, 872, 824, 774, 853, 905, 741, 1938, 2104, 1942, 1634, 1298, 1839, 1438, 984, 2881, 2689, 2008, 1814, 1761, 1850, 2158, 1554 | 1086.0 |
| Chrome browser ms | 1171, 901, 753, 748, 896, 852, 1169, 975, 665, 733, 611, 819, 881, 776, 761, 1211, 1661, 904, 1068, 1008, 1844, 1827, 1910, 1329 | 902.5 |
| direct browser ms | 977, 941, 881, 875, 984, 1162, 1240, 1129, 670, 813, 868, 964, 982, 943, 936, 1995, 960, 1019, 969, 1401, 1587, 1600, 1365, 1406 | 979.5 |

Direct creation reduced median publication instructions by 6.13%,
CPU time by 7.54% and elapsed time by 8.66%. However, median capture
instructions rose 0.58%. Direct won 4/16 unprofiled launches in A–B
and 6/16 in C–D against recursive. The median paired regression was
29 ms overall. Host contention limits attribution. Withdrew the
directory change in `35abf2489` and retained the publication stage
and a write test covering directory removal and a conflicting file.

Chrome won 18/24 against the experimental build with median 902.5 ms
versus Vox 979.5 ms and a 94.5 ms median paired advantage. These
figures describe the withdrawn candidate only. All 120 Vox comparison
crops matched the fixed reference. Chrome counted 723 sheets and 20
message bodies throughout with five PNG hashes.

Guarded V 837e39b -memory-limit 10G -enable-globals -cc clang compiled
css/compiled_stylesheet_test.v with default GC and with -prealloc
-gc none -d vox_js_heap. Both passed in direct, recursive and read-only
cache configurations. Restored code passed the preallocation suite
in default and read-only cache modes. Runtime tests used 3 GiB guards
and VOX_ARENA_POISON=1. Python 3.11 -m unittest
tools/measure_discord_chat_test.py tools/*browser_instructions_test.py
passed 333 tests and 334 after `12431964e`. Replayed all twelve thread
profiles with 71 encodes and publications each. Compiler, browser,
driver, test and guard exits were zero.
