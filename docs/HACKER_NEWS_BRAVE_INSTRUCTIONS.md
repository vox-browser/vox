# Hacker News instructions against Brave, 2026-11-01

## 2026-12-10: ad-free site list (Vox-only diagnostic)

`5296bda13` lists `news.ycombinator.com` as an ad-free site (see
[Ad blocking](ADBLOCK.md#ad-free-sites)): its pages skip the filter engine,
and a launch onto it does not start the filter worker. The sealed fixture is
replayed from `127.0.0.1`, so the canonical command above still filters it and
its results do not include this change. To measure the policy the live site
receives, a Vox-only wrapper around `tools/hacker_news_browser_instructions.py`
ran five alternating pairs on bundle `b399ea73e` (Vox SHA-256 `35448036…`),
the control without and the candidate with `VOX_AD_FREE_SITES=127.0.0.1`.
The launch-scope coalition counts were:

| Variant | Median | Range | Filter worker in coalition |
| --- | ---: | --- | --- |
| Filtered (control) | 1,859,392,095 | 1,857,003,477 – 1,910,235,710 | 5 of 5 |
| Ad-free | 1,677,409,153 | 1,669,310,152 – 1,680,752,838 | 0 of 5 |

The median falls by 182M (9.8%). All ten captures exited zero, matched the
reference pixels exactly with the same PNG hash, and found all 30 stories; the
guard exited zero with 15 adopted processes. Host load was 7.6/11.8/12.4 at the
start, 18 CPUs. This is a diagnostic of fewer than seven pairs without Brave,
not an acceptance cohort.

## 2026-12-10: 1.905B

Two seven-pair cohorts with the canonical launch-scope command. Every launch
matched the reference pixels and all 30 stories and exited zero; both guards
exited zero. OS file and shader caches were retained.

| Cohort | Bundle (Vox / worker SHA-256) | Host load | Vox median (range) | Brave median | Ratio |
| --- | --- | --- | ---: | ---: | ---: |
| A | `da72a06b1` (`a8e8300d…`) | 5.6/8.3/11.8 | 1,916,547,725 (1,905,733,151 – 1,936,398,032) | 7,741,192,548 | 0.256 |
| B | `a72295c4f` (`9a2c3645…` / `60052e90…`) | 8.7/9.9/10.0 | 1,904,792,774 (1,891,134,411 – 1,912,007,483) | 7,725,249,415 | 0.250 |

Cohort B's pairs (Vox, Brave lower bound): 1,912,007,483 / 8,216,459,238;
1,906,172,680 / 7,748,886,553; 1,891,134,411 / 7,768,331,976;
1,905,146,882 / 7,649,097,171; 1,901,570,360 / 7,725,249,415;
1,904,792,774 / 7,676,871,853; 1,899,347,219 / 7,704,604,554. The 1.9B goal
is within run-to-run variation (same-binary controls moved by up to 25M
between batches) but the median is 4.8M above it.

**Changes since 2,033M** (same-binary controls, five or six alternating rounds):

| Commit | Change | Paired effect |
| --- | --- | ---: |
| `843ea715f`, `3204edc85` | Table cells' min-content widths measured only when the table's width depends on them (`VOX_EAGER_TABLE_MIN_CONTENT=1`) | −73.0M, −75.3M |
| `866992fd1` | Indexed loops in the platform-function marking walk | about −1/5 of the walk in a harness |
| `da72a06b1` | A table row's missing cells share one resolved anonymous style | ~−9M (sampled) |
| `3c11b075a`, `b55f80424` | Bundled snapshot's trie checksums not rehashed (`VOX_VERIFY_BUNDLED_ADBLOCK_SNAPSHOT=1` restores them with the CRC) | worker startup ~107M → ~94M |
| `5247246b0` | Reduced motion/transparency settings read on first use | ~−3.5M (sampled) |

The table change dominates. Hacker News nests its story table in `#hnmain`
(`width:85%`, `min-width:796px`); measuring the outer table's cells measured
every story cell's min-content width, which breaks at every word. A layout of
the archived page fell from about 412M to 342M instructions in a scratch
harness. With deferral, a table whose max-content width fits its used width
never measures them; any consumer that could depend on them measures them
first. Rendering 140 pages (upstream table layout tests and the Brave table
fixtures) with and without `VOX_EAGER_TABLE_MIN_CONTENT=1` gave no stable
difference: the few differing captures also varied between repeats of one
mode. `VOX_TABLE_MIN_CONTENT_AUDIT=1` reported no deferred cell whose
min-content width exceeded its max-content width.

**Measurement note.** The driver runs Vox with `VOX_PROFILE_INSTRUCTIONS=1`,
so every stage checkpoint writes an unbuffered stderr line inside the measured
interval: about 6 main-thread samples per launch (~5M). Brave carries no such
instrumentation. The numbers above include it.

**Remaining costs** (main-thread samples): JavaScript runtime setup ~19% (the
bootstrap factory ~87 samples, the marking walk ~27, about 40 host installs
of a few each), layout ~18% (max-content cell measurement ~49 samples, tree
build ~101 of which anonymous boxes and computed-value resolution dominate),
style ~14% (CoreText family queries ~28M, mostly first-use registry work),
final frame ~12% (CoreGraphics glyph rasterization for parity), AppKit
launch ~11%. Measured without effect: a larger JSC small-heap minimum, one
GC marker, the main process's JIT threshold in the worker, and a cold filter
worker.

## 2026-12-09 (evening): toward 1.9B

Goal: launch through PNG at or below 1.9B coalition instructions. Not reached:
the acceptance cohort below has a Vox median of 2,033,282,468.

**Cohort.** The canonical seven-pair command, launch scope, on shared bundle
`bc1c1a347` (Vox SHA-256 `709d02e3…`, VoxAdblockWorker `9b16ec01…`; built
from a dirty tree that included other sessions' uncommitted CSS and paint
edits) against Brave 1.100.62. Host: 18 CPUs, load 10.6/14.1/18.7. OS file and
shader caches were retained. All 14 launches matched the reference pixels and
all 30 stories and exited zero; the guard exited zero.

| Pair | Vox | Brave (lower bound) |
| ---: | ---: | ---: |
| 1 | 2,033,282,468 | 7,935,833,049 |
| 2 | 2,034,673,075 | 7,658,912,733 |
| 3 | 2,021,552,900 | 7,592,022,498 |
| 4 | 2,042,753,629 | 7,730,067,247 |
| 5 | 2,023,706,471 | 7,699,883,575 |
| 6 | 2,014,461,783 | 7,582,302,544 |
| 7 | 2,048,852,795 | 7,673,617,226 |

Medians 2,033,282,468 and 7,673,617,226; the conservative ratio is 0.270
(2,048,852,795 / 7,582,302,544), so the 10% gate passes. The morning cohort's
median was 2,382,094,957.

**Changes and same-binary controls** (Vox-only launches through
`hacker_news_browser_instructions.run_browser`, exact pixels throughout):

| Commit | Change | Paired effect |
| --- | --- | ---: |
| `673ae0d8a` | Restore the libdeflate/pixel-run snapshot PNG compressor | about −200M (Vox-only pilots, 2.38B → 2.14–2.19B) |
| `90c4d9d92` | Metal document pipelines on first use (`VOX_EAGER_GG_METAL_PIPELINES=1`) | −17 to −29M |
| `ba66e7f87` | Stored (level 0) adblock engine and metadata gzip members, copied instead of inflated (`VOX_INFLATE_STORED_ADBLOCK_GZIP=1`) | −11 to −21M; −35M against the compressed assets (harness) |
| `3caa1efdc` | Platform function `toString` text formatted on first use (`VOX_EAGER_PLATFORM_FUNCTION_SOURCE=1`) | −1 to −4M |
| `bca791561` | No payload CRC for the app bundle's adblock snapshot (`VOX_VERIFY_BUNDLED_ADBLOCK_SNAPSHOT=1`) | −22.0M (6/6) |
| `bc1c1a347` | Direct WeakMap calls in the platform function registry | −7.2M in `javascript_document_bindings` |

All four controls together added a paired median of 90.1M on `bc1c1a347`.

**Where it goes now** (main-thread samples and per-process counts): Vox about
1.85B and its adblock worker about 0.2B. On the main thread: layout ~20%,
JavaScript runtime setup ~17%, final frame ~11% (CoreGraphics glyph raster
for parity), style ~11%, AppKit launch ~11%. The platform-function marking
walk still costs about 38M (`VOX_PLAIN_BRIDGE_FUNCTION_SOURCE=1` removes it
and its toString behavior); its time is reflection over every platform
object, not the text. The final-frame stage of `bc1c1a347` was about 30M
above `aecd9a348`'s, with only documentation and these JavaScript/adblock
commits in between; the dirty tree's in-progress paint edits are the likely
cause.

Measured and rejected: one JSC GC marker and a 32 MB small-heap minimum (no
reliable change), a cold filter worker (no change), and caching CoreText
family queries (14 queries, 16M, mostly one-time registry warm-up). A Mini VM
heap growth factor of 2 instead of 1.10 saved 17.7M (5/5) but trades the
compact-heap RAM policy from `72c486f9c`, so it is not applied. JSC bytecode
caching through `JSScript` is unavailable: it requires a system data-vault
cache directory. Disabling the FTL or DFG tier saved roughly 25M each; the
compiled functions are the marking walk's.

**Cold launches.** The 8.23B first launch in the morning cohort was
`MTLCompilerService` compiling Vox's Metal shaders and pipelines after a miss
in the per-app shader cache, inside Vox's coalition; the Vox process itself
counted its usual ~2.17B. It recurred in about 2 of 35 launches and did not
track bundle publication. Pipelines created on first use leave the cold path
fewer pipelines to compile; that effect was not measured.

## 2026-12-09: instructions and RAM against Brave

Measured on shared production bundle `cbe38f7dd` (Vox SHA-256 `622e5f63…`)
against Brave 1.100.62 (Chromium 158.0.8127.108), with one-minute host load
6–9 and other user browsers active. Both runs replayed the archived homepage
at 1024×768 and 2×; every capture matched the reference PNG.

**Instructions.** `tools/hacker_news_browser_instructions.py
--instruction-scope launch --repeat 7`, launch through the saved PNG, exclusive
resource coalitions:

| | Median | Range |
| --- | ---: | ---: |
| Vox | 2,382,094,957 | 2,374,454,582 – 8,231,522,263 |
| Brave (lower bound) | 7,673,784,944 | 7,638,852,649 – 7,747,150,103 |

The Vox median is 69.0% below Brave's. All 14 launches passed pixels, content,
ownership and exits, but the conservative gate fails at 1.078 (maximum Vox
upper bound over minimum Brave lower bound): the first Vox launch after the
bundle was published counted 8,231,522,263, and the other six counted
2,374,454,582–2,384,168,457. The Vox median rose from 1,918,074,453 on
2026-11-04 with a month of other changes; Brave's fell from 8,056,201,640.

**RAM.** `tools/optimized_sites_memory.py --site hacker-news --repeat 4`,
separate runs with the external footprint observer (median observed peak
simultaneous process-tree physical footprint):

| | Median | Runs |
| --- | ---: | --- |
| Vox | 279.2 MiB (292,734,848 B) | 290,506,648 – 296,699,824 B |
| Brave | 549.6 MiB (576,290,352 B) | 574,316,056 – 593,207,120 B |

Vox used 49.2% less. The 2026-11-02 measurement in
[the optimized-site RAM report](OPTIMIZED_SITES_MEMORY.md) recorded 559.7 MiB
for Vox and 639.2 MiB for Brave. All eight runs matched the reference pixels
and content and exited normally.

## 2026-11-04: toward 1.8B

The 1,800,000,000 target is **not met**. A complete seven-pair cohort on shared
build `ad0e4e39` (receipt `20261104-123650-0a409f4e`, HEAD `b35fac88d`) measures a
**Vox median of 1,918,074,453** (maximum 1,927,596,995) against a **Brave median
lower bound of 8,056,201,640** (minimum 7,939,314,934): 76.19% fewer. All 14
launches pass pixels, stories, ownership and exits (`passed: true`, guard exit 0);
the conservative maximum-Vox/minimum-Brave ratio is 0.2428. One-minute host load
was 36–48 while other sessions compiled. The previous section's cohorts measured
2,011,557,697–2,048,165,192; the shared builds include concurrent work.

Five commits:

- `1bc242c98` creates a curl connection's multi handle with its first transfer.
  The XMLHttpRequest and fetch hosts built a connection for every scripted
  document, which loaded the bundled libcurl with OpenSSL, nghttp2/3 and
  compression libraries; Hacker News never makes a curl transfer. Five Vox-only
  launches: 2,021,948,270 → 1,923,118,586 median (with concurrent commits).
- `301f49be4` collects descendants directly for `query_selector_all(root, '*')`,
  which native script hosts run twelve times per load (about 10M → 1M).
- `486ea20d4` unrolls the filter worker's trie checksum (5.06 → 3.05 instructions
  per word, identical results).
- `a1f7527e0` writes cache header/status companions in place and drops the
  page-markup cache, unread since `e9c63bd9f`. Probed writes: 21 calls 36.0M → 19
  calls 24.6M. Bodies and redirect URLs keep atomic replacement.
- `b512ff759` builds the WebGL interfaces with their first context or global read,
  using intrinsics captured during the bootstrap. In JavaScriptCore sampling the
  eager build was 16.3% of all JavaScript execution on this page.

**Private API caching is unavailable.** `JSScript` with a bytecode cache fails
with "Cache directory … is not a data vault"; data vaults need a restricted Apple
entitlement. The exported C++ bytecode functions would need a `SourceProvider`
subclass matching an unpublished, per-release ABI. Removing the factory's outer
function does not help either: its pre-parse costs 19.3M, but parsing the same
body as a top-level block costs 21.6M.

**Other findings.** A `v -profile` build (main thread, C -O1) supplied call counts;
instruction-accurate attribution came from per-thread lldb probes and 1 ms samples.
With JIT enabled, `JSGlobalContextCreate` costs 37.5M versus 8M without, mostly
eager time-zone canonicalization in `VM::VM`; `forceMiniVMMode` skips it but an
A/B shows no net gain (1,913,376,092 vs 1,914,102,974 medians). Remaining measured
costs: AppKit startup through the first frame ~496M (Writing Tools ~54M still moves
to `NSTextInputContext`); JavaScript setup 185M (factory 88M, JSC context 36.7M);
style 130.6M; table shrink-to-fit 68.5M, mostly min-content inline layout of every
cell; final paint 156M; the filter worker ~205M (engine parse/compile ~58M). UI2
reads accessibility labels before overriding them (13.1M on first call), but
`nil` does not restore AppKit defaults, so that read stays.

Raw evidence is under `Build/hn-1800-20261104/`; the
[ledger](benchmark-results/hacker-news-1800-attempt-2026-11-04.json) retains the
cohort, Vox-only trials, probes, private-API results and rejected experiments.
Focused tests pass in default and prealloc modes (curl transports, XHR/fetch
hosts, selector queries, native snapshot checks, nine WebGL files, three
main-module cache/navigation files); broad suites have not run.

## 2026-11-04: 2.1B reached

The 2,100,000,000 target is met by two complete seven-pair cohorts:

| Cohort | Shared build | Vox median | Vox maximum | Brave median lower | Brave minimum lower | Fewer |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 1 | `5ec5d123` (receipt `20261104-094434-5b2699fb`, HEAD `504cf01cc`) | **2,021,169,989** | 2,031,664,578 | 8,024,928,010 | 7,990,477,907 | 74.81% |
| 2 | `74270cfc` (receipt `20261104-100327-a67dd60d`, HEAD `1d8447382`) | **2,048,165,192** | 2,063,697,542 | 7,969,122,901 | 7,942,602,577 | 74.30% |

All 14 launches in each cohort exit cleanly, match the reference at every pixel
and retain all 30 story IDs; every helper stays in its coalition, so both are
complete Vox/Brave acceptance cohorts (`passed: true`, guard exit 0). The
conservative maximum-Vox/minimum-Brave ratios are 0.2543 and 0.2598. Host
one-minute load was 5.0–6.1 for cohort 1 and 12.3–13.3 for cohort 2, while other
sessions compiled. Both builds are dirty shared-tree builds that contain
concurrent sessions' work, so the drop from the previous section's 2,415,799,258
cannot be attributed only to the changes below.

**Environment.** With the user's approval, 699 LaunchServices bundle records whose
paths no longer existed were unregistered with `lsregister -u`. The ten Vox
bundles still on disk stayed registered. The earlier renamed-clone comparison
put this machine artifact at about 240M per Vox launch; it was not re-measured
separately. `tools/prune_stale_launchservices.py` (`684e1b64e`) reports new
stale records and, with `--apply`, unregisters only paths that are missing at
that moment. It reported none after these cohorts.

**Duplicate libraries.** The case-mapping bridge linked Homebrew ICU 79 while
everything else used the vcpkg ICU 78 build, so both copies loaded. `fc6f92871`
links the bridge to vcpkg ICU 78. `DYLD_PRINT_LIBRARIES` now shows one copy each of
ICU 78.2, freetype, libpng and brotli, besides the system's own `libicucore`
and ImageIO `libPng`. With `MallocSpaceEfficient=1` preset, as
LaunchServices supplies it, `Vox --no-such-option` now retires a median of
**143,727,433** instructions (seven launches on `69b3556c`), down from about 236M.
The drop also contains concurrent sessions' lazy libcurl loading and library
deduplication. Without the preset, Vox re-executes itself and the median is
252,502,360.

**Toolbar glyphs.** UI2's AppKit buttons and labels ignored
`TextStyle.font_family`, so `ⓘ`, `◎` and `◷` were measured in the system face,
which builds CoreText's fallback cascade (`TFontCascade::CreateFallback`).
`1faaf32c4` applies a declared family to native labels and buttons. The
history button names Menlo (pixel-identical), the address-bar `ⓘ` is a filled
UI2 vector path (at most 43/255 channel difference on 199 pixels), and the
bookmark placeholder is `○` instead of `◎`. `07bc5117f` stops UI2 from clearing an
image a button never had, which measured the title before the family was
applied. Probed `BrowserApp__mount_ui2_chrome` falls 112.5M → 109.4M → 100.6M.
One 33.7M fallback remained after `07bc5117f`: the tooltip installed later in
`render_element` measured the `◷` title in the 17 pt system face.
`4099177ce` applies the family right after native creation instead; updates
keep applying it. On `642ceefd` (receipt `20261104-102329-8a5408fe`) the probe
records no `CreateFallback` call, the mount falls to **63.8M**, and a chrome
capture is pixel-identical to the `1faaf32c4` build.

A seven-pair cohort on `642ceefd` measures a **Vox median of 2,011,557,697**
(maximum 2,090,182,179; all seven Vox launches pass pixels, stories and
ownership; load 14.9–15.9). It is not an acceptance cohort: Brave pair 3
failed its ownership audit because a helper left its coalition. It is
retained, and no replacement cohort was run.

**Not implemented.**

- JavaScript bytecode caching: system JavaScriptCore offers `JSScript` caching
  only through an entitled data vault and has no cache-path option.
  `JSC_reportParseTimes` and `JSC_reportBytecodeCompileTimes` put all parse and
  bytecode compilation on this page at about 13.5 ms (367 functions), so even
  a bootstrap rework is capped at roughly 35–45M.
- Style and layout: after the cached font matching above, the profile is flat
  and no single hotspot remains.
- Writing Tools: another session rejected the opt-out because its cost moves to
  `NSTextInputContext`.

Raw evidence is under `Build/hn-2100-20261104/` (`cohort3`, `cohort4`, `floor`,
`probe-*`). The [ledger](benchmark-results/hacker-news-2100-reached-2026-11-04.json)
retains every count, PNG hash, load, guard exit and probe, including the
incomplete cohort. Broad suites have not
run; the focused ICU, UI and bookmark tests pass in default and prealloc modes.

## 2026-11-04: progress toward 2.1B

The follow-up target is a Vox median of **2,100,000,000**. It remains open.
Two seven-pair cohorts on shared build `5283f5ee` (receipt
`20261104-082044-8804e823`, HEAD `fbaa09e7a`) measure Vox medians of
**2,429,806,150** and **2,415,799,258** (maximums 2,473,793,577 and
2,423,249,629), down from the 2,477,573,492 window-indexing cohort below.
All 14 Vox launches pass pixels, stories and exits. Brave medians are
8,234,549,289 and 8,183,702,872. Each cohort has one Brave launch whose
helper left its resource coalition, so neither is a complete Vox/Brave
acceptance cohort. One-minute host load was 29–54 while other sessions compiled.

Three commits address costs found with debugger-free CPU samples and
per-thread instruction probes:

- `ce8ee0c1d` stops remapping an arena with at least 1 MiB of capacity after a
  reset cycle that used no more than one 256 KiB scope block. Font scratch
  arenas reset once or twice per element, so a load made 1,734 `mmap` calls;
  it now makes 108. Three matched injected pairs on one executable estimate
  **33.8M** (median paired saving).
- `badeb3692` keeps the fallback sans-serif face's design-unit metrics instead
  of rereading and decoding the font file for every point size. Probed
  `fallback_font_pixel_metrics` falls **21.8M → 4.8M** (nine calls).
- `fbaa09e7a` caches CoreText family selection and the collection index
  per face. Probed `resolve_system_font_face` falls **21.1M → 14.3M** for
  the same 46 calls.

Concurrent sessions changed the same shared build, including lazy libcurl
loading (`b7ab66b8f`) and earlier background prefetching (`891c11fb8`).
The cohort-to-cohort difference therefore cannot be attributed only to
these commits. Focused prealloc and default-GC tests pass for all three
(arena, fallback metrics and CoreText suites); broad suites have not run.

Remaining measured costs, none changed here:

- Startup before page work: `Vox --no-such-option` retires about 236M,
  mostly dyld loading and initializers; `_vinit` is 33M, including a 15.9M
  user-agent stylesheet parse. ICU 78.2 and 79.1 are both loaded, as are
  duplicate freetype, libpng and brotli copies.
- The UI2 toolbar mount costs about 112M. CoreText's fallback cascade for
  the `ⓘ`, `◎` and `◷` glyphs is about 35M; UI2 buttons and labels ignore
  `TextStyle.font_family`.
- Every page parses a 241,996-byte bootstrap factory and a 68,721-byte state
  JSON (about 90M). The filter worker evaluates the 168 KB uBO engine (about
  130M) and checksums its 28.6 MB trie. The public JavaScriptCore SDK offers
  no bytecode cache.
- First glyph rasterization through CoreGraphics dominates painting.
- LaunchServices lists 475 `org.ladybirdbrowser.vox` registrations, 465 of them
  missing on disk, and launch-time bundle lookups compare them. This is a
  machine artifact and was not changed.

Rejected diagnostics: presetting `MallocSpaceEfficient` saves nothing,
because LaunchServices already supplies it through `LSEnvironment`. A
private no-op for AppKit's AppIntents registration saves only about 17M.
Raw evidence is under `Build/hn-2100-20261104/`; the
[ledger](benchmark-results/hacker-news-2100-progress-2026-11-04.json)
retains every count, probe and guard result.

## 2026-11-04: window-indexing opt-out

A fresh seven-pair cohort on the latest shared bundle (`9ebd66e2`, receipt
`20261104-054422-ce11c3fb`) measures a **Vox median of 2,720,274,906**
(maximum 2,737,779,104) against a **Brave median lower bound of 8,109,046,423**:
66.45% fewer instructions. The requested goal was a further 5% reduction, i.e. a
Vox median at or below 2,584,261,160.

Per-process sampling inside Vox's coalition shows macOS's CascadeSets
`SetStoreUpdateService` retiring **238.5–238.9M instructions per launch**, more
than the whole target. Debugger probes trace it to AppKit's
`UIIntelligenceIntents.WindowTabIndexer`. That indexer donates each window to
Spotlight as one `com.apple.window-tab` item, and CoreSpotlight's donation
starts that XPC service in the caller's coalition. AppKit re-donates on window
title changes; a five-title-change probe re-indexes four times. Brave pays the
same service. AppKit reads the `NSEnableWindowTabIndexing` default first. Vox
now registers `NO` in the registration domain before creating its first
window (`dd8ce6d7a`). Vox's tabs are UI2-owned, so only the window-title
Spotlight record is lost. An explicit
`defaults write org.ladybirdbrowser.vox NSEnableWindowTabIndexing -bool YES`
still re-enables it. The focused native window-state test checks the
registration domain and that precedence.

The candidate shared build (`698536dc`, receipt `20261104-071720-d70691ae`,
HEAD `dd8ce6d7a`) measures a **Vox median of 2,477,573,492** (maximum
2,492,665,267) against a **Brave median lower bound of 8,124,779,792**: **69.51%
fewer**. The conservative maximum-Vox/minimum-Brave ratio is 0.3084. The Vox
median falls by **242,701,414 (8.92%)**, and every candidate launch is below the
5% ceiling. All 28 captures in the two complete cohorts match the reference at
every pixel and retain all 30 story IDs. The candidate is a dirty shared-tree
build that also contains concurrent sessions' work. The isolated attribution is
therefore the matched comparison below.

On that same executable, seven alternating pairs inject either an
argument-domain `NSEnableWindowTabIndexing=YES` (AppKit's default restored) or
an injection-cost-only control. Medians are **2,744,315,387 indexing-on versus
2,486,520,559 default**. The paired saving is 233,942,141–263,303,719; its
median is **257,060,367**, and all seven pairs improve. All fourteen launches
pass pixels, stories, ownership and input pins. In correctly attached samples,
SetStoreUpdateService (238.9–240.7M) appears only in the indexing-on arm.
A diagnostic sampler in other trials attached to unrelated processes; those
per-process samples are inconclusive, while coalition counts are unaffected.

An earlier candidate cohort is retained and invalid: Brave pair 2 failed its
ownership audit because a Brave helper left its coalition. Its seven Vox launches
pass all gates, with a median of 2,477,230,135. Host one-minute load was
3.4–5.3 for the baseline but 10.9–15.8 for later runs, because other sessions
were compiling. The baseline/candidate loads are therefore unmatched. The matched
pairs share one load period and supply the attribution. OS filesystem/shader
caches were retained.
Three intervening shared builds were rejected before C preprocessing because
other sessions changed inputs; none is counted.

The baseline phase markers also show style/box construction at about 248M,
versus about 209M in the 2026-11-03 `codec-default` cohort. This regression comes
from concurrent work and is unchanged here. Raw evidence is under
`Build/hn-5pct-20261104/`; the durable
[ledger](benchmark-results/hacker-news-window-indexing-2026-11-04.json) retains
every count, identity, PNG hash and guard exit. These are frozen-page
startup/capture counts; GPU and services outside the coalition remain excluded.

Broad verification is partial. The default 11-case screenshot smoke set passes
on the later shared bundle `67a6b379` (HEAD `1ba30d7f`, containing the change):
8 cases are exact and 3 are within their existing tolerances. Full translation
batches, the LibJS AST corpus and broad SVG batches have not been run. This
change touches neither translated packages nor LibJS.

## 2026-11-01 scope correction

The previous headline of roughly three times Brave's instructions used
**asymmetric startup boundaries**. Wikipedia and Old Reddit count browser
startup; Hacker News subtracted it after Brave's window initialization but
before Vox's window initialization. That interval cannot establish comparable
page-only instruction costs. In the previous V-profile cohort it omitted a
median **7,124,921,654 instructions from Brave** and **638,105,410 from Vox**.
Those same observations already had full-startup medians of 4,873,836,713 for
Vox and 8,520,270,605 for Brave. The 3× headline was misleading.

Seven fresh alternating pairs using the **same pinned browser binaries** now
give startup-through-capture medians of **4,877,590,820 for Vox** and
**8,554,149,229 for Brave: 42.98% fewer instructions**. The highest Vox count
is 41.61% below the lowest Brave count, passing the requested 10% gate. All 14
captures match the unchanged Brave reference at every pixel and preserve all
30 story IDs. No engine optimization is credited for correcting the boundary.

## Scope correction and fresh measurements

The default in `tools/hacker_news_browser_instructions.py` is now `launch`,
with the requested 0.90 target for both home and discussion fixtures. Progress
output previously printed navigation counts even when `launch` was selected;
it now names the selected scope and prints both intervals separately. The
historical `--instruction-scope navigation` remains available as an explicitly
asymmetric diagnostic. No counters, original resources, scripts, reference
pixels, density, viewport or settle duration changed for this audit.

The selected interval uses the cumulative exclusive resource-coalition reading
from coalition creation through encoded document PNG availability, including
exited browser helpers and the explicitly allowed coalition-owned services.
Vox's endpoint precedes the PNG file write; Brave's includes CDP screenshot
delivery and its earlier target/window setup. GPU execution, outside services,
the observer and replay server are excluded. This measures browser startup and
capture workflows; it does not isolate parsing, layout or rendering.

| Pair | Vox startup instructions | Brave startup lower bound | Brave startup upper bound |
| --- | ---: | ---: | ---: |
| 1 | 4,939,453,409 | 20,414,767,238 | 20,431,126,782 |
| 2 | 4,879,036,590 | 8,540,690,999 | 8,542,775,446 |
| 3 | 4,857,481,030 | 8,653,965,214 | 8,668,202,072 |
| 4 | 4,873,871,013 | 8,529,961,814 | 8,559,949,963 |
| 5 | 4,877,590,820 | 8,554,149,229 | 8,571,099,582 |
| 6 | 4,883,764,693 | 8,459,695,225 | 8,474,754,507 |
| 7 | 4,870,785,476 | 8,629,219,677 | 8,659,612,151 |

Every observation is retained, including the first large Brave count. The
conservative maximum-Vox/minimum-Brave ratio is **0.583880776**, below 0.90.
All browser, benchmark and guard exit codes are zero. Fresh private browser
profiles and caches are used for every process; operating-system filesystem
and shader caches are not flushed. The host has 18 logical CPUs and recorded
one-minute load averages of 8.25–9.49. The adoption-aware 12 GiB memory guard
observes 907.53 MiB peak aggregate process-tree RSS over 58.81 seconds. No
elapsed-time improvement is claimed.

The audited Vox executable SHA-256 is
`ac11c56baaa7d18a5ee0275c45c1e7a3f5409b81b7db3d13d87939878c39f81d`,
with native Skia library
`d31bb4331568cf01992c47a020f55fcddd8fc8117872afd2f62937aacb55ac65`.
These are the earlier transparent-gradient candidate, reused to isolate the
measurement correction from unrelated shared production changes. Brave is
156.1.98.60 (Chromium 156.0.8078.48). Executable/library fingerprints remain
unchanged after every observation. No production build was requested or run.

This aligns the inclusion of startup with the
[Wikipedia](WIKIPEDIA_BRAVE_INSTRUCTIONS.md) and
[Old Reddit](OLD_REDDIT_INSTRUCTIONS.md) reports. Their process-tree counter
backend, 1× captures and scripting policies differ from this windowed 2×,
original-scripts-enabled workload. Cross-site instruction totals therefore
should not be treated as identical experiments.

The old candidate's first large Vox observation and its failing conservative
startup gate remain in the V-profile result below; this later cohort does not
erase that observation or establish a cold-system guarantee. The fresh
cohort's asymmetric navigation diagnostic still reports medians of
4,237,857,649 for Vox and 1,414,657,394 for Brave. Both intervals remain in
every result. A fair warm-navigation experiment would need to start both
browsers after equivalent window setup.

All raw commands, PID identities, membership audits, PNGs, counter brackets,
host loads and receipts are under `Build/hn-scope-audit-20261101/`. The durable
[scope audit](benchmark-results/hacker-news-scope-audit-2026-11-01.json)
retains all counts and artifact hashes. All 57 focused benchmark, memory-guard,
process-counter and coalition-counter tests pass, including the default-scope
regression. The tooling fix is `cb17c436`; no runtime savings accumulate toward
the next broad regression checkpoint.

## V-profile continuation

This historical cohort used the asymmetric navigation diagnostic. Its
within-Vox control/candidate comparison retains the transparent-gradient
optimization in `215b6e4`: the median decreases from 4,268,701,477.5 to
4,237,070,157 instructions (0.741%). Its cross-browser navigation ratio is
not a valid page-only cost comparison.

The diagnostic builds the canonical checkout with current V's **`-profile`**
for all functions, including inline functions. It produces 8,112 populated
function rows. Build outputs are isolated under
`Build/hn-vprofile-20261101/instrumented/`; the existing production application
is preserved. The guarded build completes in 292.46 seconds with 11.43 GiB
sampled peak process-tree RSS, inside the unchanged 12 GiB budget. The diagnostic
capture exits zero and matches the original Hacker News reference exactly.

The profile identifies 42 calls to `draw_native_css_gradient_tile`, initially
127.571 ms inclusive. The homepage's vote-arrow backgrounds include
`linear-gradient(transparent, transparent)`, which was still building shaders,
allocating raster storage and entering the native GPU renderer. The new native
gate returns successfully before that work for finite, zero-alpha CSS stops.
It preserves tiny nonzero alpha, invalid stops, SVG spread modes, and the
caller's surrounding clip/effect state.

A separate instrumented native library confirms **42 successful fast-path
uses** and an exact full-content capture. Source isolation verifies that the
matched control and candidate native inputs differ only by this gate and its
header include. Both applications share the same unprofiled V executable,
helper, other native libraries and resources. No source checkout or worktree
was copied.

A follow-up uses the same V-profile executable and switches only the matched
native libraries. Both report 42 gradient calls and 808 command draws. The
gradient wrapper's inclusive time is 229.611 ms for control and 0.267 ms for
candidate. **These are diagnostic elapsed times, not retired instructions or
whole-page savings.** V profiling has shared, non-thread-safe counters, and
other native timings vary substantially between those runs. No profiling
measurement contributes instruction-count credit.

Eight alternating unprofiled control/Brave/candidate triples retain every
observation, with no retries or exclusions:

| Trial | Vox control | Vox candidate | Brave lower bound | Paired instruction saving |
| --- | ---: | ---: | ---: | ---: |
| 1 | 4,312,688,821 | 12,422,457,130 | 1,490,046,281 | -8,109,768,309 |
| 2 | 4,255,677,098 | 4,222,571,609 | 1,385,150,503 | 33,105,489 |
| 3 | 4,268,624,967 | 4,207,813,654 | 1,404,552,953 | 60,811,313 |
| 4 | 4,268,915,261 | 4,259,673,883 | 1,311,470,117 | 9,241,378 |
| 5 | 4,253,174,120 | 4,246,734,028 | 1,384,428,954 | 6,440,092 |
| 6 | 4,268,777,988 | 4,224,735,354 | 1,378,065,027 | 44,042,634 |
| 7 | 4,246,577,351 | 4,243,383,944 | 1,407,594,981 | 3,193,407 |
| 8 | 4,306,634,509 | 4,230,756,370 | 1,384,562,404 | 75,878,139 |

The first candidate observation is a substantial regression, and its cause
is not isolated. Consequently, this does **not** establish a cold-start gain:
the arithmetic mean regresses by 984,631,982.125 instructions. Seven pairs
improve. The paired median saving is 21,173,433.5 instructions; a fixed-seed
50,000-resample percentile bootstrap interval is [3,193,407, 60,811,313]. The
difference between engine medians is 31,631,320.5 instructions. All 24 captures
match all 3,145,728 pixels and retain all 30 story IDs in source order, with
successful browser exits. The conservative candidate/Brave ratio is 9.4722,
which fails the unchanged 0.90 target. OS filesystem/shader caches are not
flushed; all browsers still receive fresh private profiles and caches.

The observed median reduction crosses the 5,000,000-instruction broad-check
threshold. Completed validation includes the focused native gate and its
actual bridge entry point, AddressSanitizer/UndefinedBehaviorSanitizer checks,
eight broader native gradient/text/SVG checks, and 21 screenshot comparisons.
Eighteen screenshots are exact; three default smoke cases pass their existing
platform bounds. The eight source/paint-server mutation cases and both
turbulence cases are exact. The broader region check includes 192 exact
integration comparisons, and the independent modern-Skia interpolation check
includes four exact GPU comparisons. Fresh headless startup and strict deep
signature verification pass. A fresh candidate process also loads the live
Hacker News homepage completely with 30 stories and zero reported JavaScript
errors; this receives no paired live instruction credit.

Initial test-launch failures are retained: strict compilation reported unused
functions in the included preexisting native implementation; its focused test
now explicitly suppresses that warning. The first broad interpolation command
selected old LibWeb Skia headers, and the first region launch omitted its
required reference-library environment. Corrected commands pass without changing
assertions or pixel tolerances. The initial nonzero receipts are not described
as successful whole-suite runs. After the completed broad checkpoint,
additional accumulated instruction savings for this slice are zero.

The memory-guard repair is committed separately as `0f56fb13`. A benchmark can
atomically register LaunchServices PIDs and their creation times through
`--memory-guard-registry`; the outer guard adopts them through
`--adopt-pids-from`. PID reuse does not adopt an unrelated process. Twenty-six
focused tests pass, including a real independently launched process exceeding
its memory budget. The final cohort's guard accounts for the reparented browser
trees, records all adopted identities, observes 896 MiB peak RSS and exits 1
because the benchmark's instruction target fails. These RSS observations do not
include non-descendant system services. The earlier guard limitation below
remains applicable to historical runs without adoption.

All commands, profiles, complete observations, failure receipts, pixel outputs,
compiler flags, executable/native identities and fixed-seed assessment are
under `Build/hn-vprofile-20261101/`. The durable
[V-profile result](benchmark-results/hacker-news-v-profile-2026-11-01.json)
records every count and artifact hashes. The accepted candidate is a pinned
completed app with the changed native library; it does not replace another
session's shared production bundle. The reproduction command below can use
`--vox-app Build/hn-vprofile-20261101/gradient-candidate/Vox.app`, with the same
private PID registry passed to the outer guard and benchmark.

## Initial comparison and removed experiments

The original asymmetric navigation diagnostic failed the 10% gate. Eight
alternating control/candidate/Brave trials retain a control Vox median of
**4,271,112,593.5** retired instructions and a Brave median lower bound of
**1,429,892,080.5**. Vox uses 2.987 times the instructions at this endpoint.
No runtime optimization from this investigation is retained or credited.

The measurement definition matters. Including each fresh browser's complete
startup through capture gives medians of **4,909,481,277** for Vox and
**8,576,464,123.5** for Brave: Vox's median is **42.76% lower**. This is a
different workload boundary. The navigation measurement includes Vox's native
window initialization after its navigation request, whereas Brave initializes
and resizes its blank window before `Page.navigate`. Startup totals include
Brave's target/window setup. Neither isolates parser/layout/rendering work.

The conservative maximum-Vox/minimum-Brave 0.90 gate fails at **both**
boundaries. All first, much larger observations remain included. Their cause
has not been isolated. A median startup advantage does not establish a
repeatable 10% navigation advantage or a cold-system startup guarantee.

| Trial | Vox control navigation | Vox candidate navigation | Brave navigation lower bound | Vox control startup | Brave startup lower bound |
| --- | ---: | ---: | ---: | ---: | ---: |
| 1 | 13,755,939,078 | 13,466,591,108 | 3,674,937,165 | 14,407,387,229 | 20,827,544,966 |
| 2 | 4,271,363,459 | 4,282,928,087 | 1,423,479,238 | 4,910,320,874 | 8,569,361,256 |
| 3 | 4,270,861,728 | 4,289,911,243 | 1,442,732,799 | 4,908,641,680 | 8,602,847,495 |
| 4 | 4,274,840,482 | 4,258,758,518 | 1,421,927,122 | 4,916,455,761 | 8,555,636,509 |
| 5 | 4,257,885,981 | 4,308,732,814 | 1,352,523,854 | 4,894,800,237 | 8,490,596,121 |
| 6 | 4,283,983,731 | 4,262,939,727 | 1,436,692,481 | 4,924,597,667 | 8,583,566,991 |
| 7 | 4,252,863,301 | 4,326,057,852 | 1,406,310,329 | 4,896,929,897 | 8,569,350,334 |
| 8 | 4,266,411,875 | 4,310,921,865 | 1,436,304,923 | 4,903,012,818 | 8,642,494,028 |

All 24 observations exit successfully and preserve the unchanged Brave reference
at all **3,145,728 pixels**, with all 30 story IDs in source order. Nothing is
masked or tolerated. The initial three-pair production baseline also has six
exact captures and a failing navigation gate; its Vox median is 4,328,861,454
and Brave median lower bound is 1,412,713,691. These initial observations are
retained separately, without replacing them with the later cohort.

The frozen original homepage and five resources come from
`Tests/Browser/Brave/hn-home-instructions`. Original author scripts execute.
The HTML SHA-256 is
`d5e63157ceadf74ed71d03dcce668588521fb18cf7479acf27c6c74344b2fc53`.
Both engines use loopback HTTP replay, fresh private profiles/caches, a
1024×768 CSS viewport, native 2× density, and two seconds of settlement.
Operating-system filesystem and shader caches are not flushed.

Hardware resource-coalition counters include exited owned helpers and the
explicitly allowed coalition-owned system services. GPU execution and services
outside that coalition are excluded. Brave's polling brackets produce a lower
and upper bound. Native Vox markers end after PNG encoding, before the file
write; Brave's endpoint includes delivery of its CDP screenshot response.
Content auditing follows the measured endpoint in both engines.

Two experiments were removed:

- Routing explicitly supplied opaque black glyph colors through the existing
  CPU path produced an exact diagnostic capture but no established saving.
- A bounded, owned cache of serialized font packets passed corrected native
  tests, including byte equivalence, eviction, retained packet lifetime and
  fallback. Its first test expected four system faces to fit in 32 MiB; the
  corrected multi-face test uses an explicit 128 MiB budget. The browser probe
  validates native-library UUID `45438B85-8D46-3766-A64B-963AD512A17D` and the
  actual entry/miss/hit addresses, and observes **zero calls and zero hits**.
  Consequently, it cannot explain differences on this workload. Its median
  navigation count increases to 4,299,322,028.5, with three improving and five
  regressing pairs. No performance credit or broad-verification ledger advance
  is justified.

The benchmark now records both instruction boundaries, each observation's
timestamp and host load, and an explicit `--instruction-scope` selection. The
default at that time was `navigation`; the scope correction above supersedes
that default without replacing historical results. All 49 focused benchmark,
process-counter and coalition-counter tests pass. No reference, tolerance,
scripting policy, or production browser
was changed. Broad runtime suites were not run for the removed experiments.

A fresh live navigation on the pinned production executable (PID 73300) exits
zero and audits `https://news.ycombinator.com/`, title `Hacker News`, complete
readiness, 30 stories and zero reported native JavaScript errors. It is a
document-load diagnostic, without cross-browser live performance credit.
Its guard observes 392.4 MiB peak process-tree RSS under a 3 GiB budget.
The earlier live wrapper's incorrect audit field name and nonzero exit are
retained alongside the corrected run.

Evidence is under `Build/hn-instructions-20261101/`. The durable
[machine-readable result](benchmark-results/hacker-news-macos-coalition-brave-2026-11-01.json)
contains every count, process identity, host load and artifact hashes. The
pinned production executable SHA-256 is
`068c409166506105949b7ba18416367c6fd5cfd1785fa78b38b308577c652356`.
Its native library control was compiled from the canonical checkout; the
candidate differs by the removed font cache. The shared production bundle was
left untouched, and no source checkout, worktree or duplicate production build
was created.

The outer memory guard records its command and actual nonzero benchmark exit
for the failed target, but its RSS excludes LaunchServices-reparented browsers.
That RSS is **not** a browser memory bound or peak measurement. Direct native
diagnostics and live subprocess launches are included in their guards. This
limitation was repaired in `0f56fb13` before the V-profile cohort and scope
audit above. The empty system sampler graphs and crashed asynchronous LLDB
sampler earn no profiling credit; the synchronous breakpoint probes succeed.

Reproduce with a fresh output directory and report filename:

```sh
env -u ALL_PROXY -u HTTP_PROXY -u HTTPS_PROXY \
    -u all_proxy -u http_proxy -u https_proxy \
  python3 tools/run_memory_bounded.py \
    --lock Build/hn-repeat.lock --report Build/hn-repeat-guard.json \
    --adopt-pids-from Build/hn-repeat-pids.json -- \
  python3 tools/hacker_news_browser_instructions.py \
    --output Build/hn-repeat \
    --vox-app Build/hn-vprofile-20261101/gradient-candidate/Vox.app \
    --brave-app 'Build/hn-vprofile-20261101/control-cohort/brave/Brave Browser.app' \
    --memory-guard-registry Build/hn-repeat-pids.json \
    --home-archive Tests/Browser/Brave/hn-home-instructions \
    --target-vox-fraction .9 --instruction-scope launch --repeat 7 \
    --diff-tool Build/hn-home-instructions-20261031/pixel_diff
```
