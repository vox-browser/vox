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
