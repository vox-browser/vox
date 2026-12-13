# YouTube home replay against Brave

The signed-out homepage capture lives under
[Tests/Browser/Brave/archives/youtube-home-20261208](../Tests/Browser/Brave/archives/youtube-home-20261208/).
It retains 135 original HTTP responses, including page HTML, author scripts, stylesheets,
fonts, images, and the guest API responses observed in Brave 158.1.100.62. The
main HTML is 998,858 bytes with SHA-256
`986466659da30be805b75945006cd107cf3bdf00f135a9cc7498a75a53a8df28`.
The content-addressed bodies stay local alongside the tracked manifest and reference.

The pinned Brave reference comes from a fresh offline replay at 1200×800 CSS
pixels and device pixel ratio 1. It includes the guest consent prompt above
the signed-out home. A second fresh Brave replay matched all 960,000 pixels.
Brave and Vox replay the recorded responses at their original URLs, with
fresh profiles and no live forwarding. The replay verifies each delivered
body and discards response cookies. Optional requests outside the archive,
such as background update checks or media preloads, receive an offline miss.

Run the exact comparison from the repository root:

```sh
sh tools/run_v_tool.sh run_memory_bounded --limit-gib 3 \
  --lock Build/youtube-pixels-UNIQUE.lock \
  --report Build/youtube-pixels-UNIQUE-guard.json -- \
  python3 tools/youtube_home_pixels.py --output Build/youtube-pixels-UNIQUE
```

The check requires both engines to render the homepage and its consent dialog,
a stable Brave reference, and zero differing RGBA pixels. The initial Vox executable
`936e75c8d49d43cc1a82942dc77e38d895ff6edb69777dfc54acfcff6ce35d0b`
received the same main HTML and stopped with `InjectionToken(PAGE_TOKEN)`.
Its placeholder capture differed in 758,627 pixels.

Vox executable `eabb7b2edfc662c53f24779ae1a49fd3704133e43cc089dbf75d54f4fe7c1df5`
passed the initial homepage DOM readiness checks after the connection-state and
custom-element reaction fixes. The signed-out feed and navigation replaced
the placeholders. With the same archive and reference, 480,767 of 960,000
pixels differed. The Brave replay matched its reference again. The Vox image
was missing the guest consent prompt and differed in the masthead, navigation
icons, and feed sizing.

After the constructor callback and fragment selector fixes, Vox executable
`5b0f6f40aa527f1dbe54dd7193c90378a2cad2c6ff36654bcfa0d6d9ebdaac3c`
rendered the consent dialog and matched Brave's search field geometry. The
Brave reference stayed exact. The captures differed in 477,241 pixels.
Brave's dialog was 700×800 at (250, 0). Vox's was 700×460 at (250, 170).
Formatted strings had no visible text, and a player box that was hidden in
Brave appeared behind the dialog in Vox. The Vox console reported one native
script exception from an author `complete()` method masked by the image
completion property. Four SVG reftests covering script-driven image and
paint-server changes matched their references exactly on this executable.

Vox executable `98cbd3ba82b3e20c3daa6e6b0ac3043f446aa636fbbd0dc868dcde167947938f`
rendered the formatted text after the Node text-content fix. The replay
reported zero native script exceptions, and the consent dialog matched
Brave's size and position. The reference was again stable. The pixel gap
fell to 148,842 of 960,000, with 8,800 pixels differing by more than three
channel levels. A one-level difference in the gray backdrop accounted for
107,240 pixels. The largest remaining differences were in navigation icons
and the consent buttons.

The HTML `hidden` reflection fix was also exercised on executable
`1780e70f7f4a78924a45686838694fd8c3684951b2507642bcb158897ed4ea0d`.
The document completed with the same pixel gap and zero native script
exceptions. The checked-in Brave image and archive hashes matched throughout.

The legacy `document.all` binding restored the four sidebar icons. On executable
`852709ac4599cc58c1a062bb780e104a006c252554bbdd84e0ad8224c54a9c43`,
147,401 pixels differed, with 6,605 differing by more than three levels. The
binding supports indexed and named access and calls. JavaScriptCore's public
embedding API leaves the legacy `typeof`, boolean and loose-equality behavior
unimplemented.

Executable `783034d51124a1db1e05e28b1f616f8aa3ff56f5ea214b6ee95af22b49f16cf7`
restored the masthead menu icon by preserving author properties during
custom-element upgrade. It also painted the consent button rims using the two
opaque gradient masks. The managed receipt is `20261208-220147-3c2547d4`
at commit `9b0d5104f`. Both engines completed the offline readiness check,
Brave matched all 960,000 reference pixels, and Vox reported zero native
script exceptions. The exact cross-browser check exited 1 with this result.

| Metric | Result |
| --- | ---: |
| Differing pixels | 144,111 of 960,000 |
| Pixels differing by more than 3 levels | 2,498 |
| Pixels differing by more than 10 levels | 1,017 |
| Pixels differing by more than 25 levels | 367 |
| Maximum channel error | 37 |
| Mean absolute channel error | 0.1378 |

The same executable completed a fresh-profile live navigation to
`https://www.youtube.com/` using the local network proxy. At 1200×800 and
scale 1, JavaScriptCore reached `complete`. The masthead, search field,
signed-out feed and consent dialog rendered with zero reported script errors.
The placeholder skeleton was absent. The browser and 3 GiB memory guard both
exited 0. A separate startup smoke check and four SVG reftests covering image
replacement, hidden inherited styles and ID collisions passed. Each SVG
reftest had zero pixel differences.

The device-pixel mask snapping change in `6d2909bba` made the square corners
exact in a separate 32-box gradient-mask reduction. Differences across all
boxes fell from 8,064 to 2,586, with the residual confined to the rounded boxes.
On the unmodified homepage, executable
`41995b314ac35911454e4e602a0030d7aedbec17db741d8cb8d74c72927d7b72`
differed in 144,092 pixels, with a maximum error of 36 and 2,498 pixels
differing by more than three levels.

The isolated blurred-highlight fixture reproduced an 18-level difference
when the source crossed an overflow clip. Moving the clip to the filter
output in `9b0499f64` reduced the maximum error to 2 in that fixture. With
the original replay, executable
`e3cf53abf90daad2ff3a3388e91c6e60050ce0bae8f9415cf5b27c34feab278b`
differed in 140,888 pixels, with 433 differing by more than three levels.
The largest channel error was 40 and the mean absolute channel error was
0.1203. Both browsers reached document readiness with the pinned HTML
hash, Brave matched every reference pixel, and Vox reported zero native
script errors. The exact replay check exited 1. This executable also passed a
fresh live navigation with the same signed-out readiness checks.

The feed card's thin border had matching computed styles and box geometry,
but its paint commands were discarded after consent opened. `6caad1b40`
keeps the viewport inside the root raster interest rectangle when the root's
scrollable content is smaller. The border returned on executable
`7bf24498a2b4646802c5a384b50738707a12a6da3b4b5ef03d06a85aab6cbe64`
from managed receipt `20261208-222448-b769a091`. The original replay differed
in 140,721 pixels, with 141 differing by more than three levels and a mean
absolute channel error of 0.1132. A fresh live navigation, the startup smoke
check and all four SVG reftests passed on this executable.

`55529c9fa` retained the original corner radii where the snapped mask image
edges cut the rounded clip. This reduced the strict replay to 140,619
differing pixels on executable
`ac9ca3dece0f16d45ead099ef915e3a187fe9f4c531e8e4d276e308594950857`.
Only 37 pixels differed by more than three levels, and the maximum channel
error fell to 10. The standalone mask reduction fell from 2,586 to 2,328
differing pixels and from maximum error 255 to 75. Startup and all four SVG
reftests passed again. The strict comparison still requires zero differences.

The default cookie blocker previously hid YouTube's consent lightbox and
left its separate backdrop across the viewport. `16818d577` preserves
consent lightboxes and their controls, and the exact comparison now runs
with the ordinary blocker enabled. Executable
`e4433f7c625281177c515feab6b6271d1544cfe1b03ece649b0ae73b151f87c5`
from managed receipt `20261208-223339-c8578fb8` produced a Vox PNG identical
to the preceding replay, with the same 140,619 differing pixels against
Brave. The independent Brave capture matched all 960,000 reference pixels.
Of the differing pixels, 137,968 differed by one level, including 107,326
in the backdrop band. Both browsers reached readiness, Vox reported zero
native script errors, and the exact check exited 1.

The same executable loaded the live homepage with the default blocker in a
fresh profile. The feed and consent dialog rendered, the two consent buttons
had nonzero layout, and the audit found zero blocked elements, skeleton
elements or native script errors. The live browser, startup check, four
pixel-exact SVG regressions and their memory guards exited 0.

## Reduced backdrop case

A standalone black fixed backdrop at opacity 0.3 and a shadowed white box
reproduce the main low-level difference without page scripts. Save this HTML
and open it in a 1200×800 document viewport at scale 1.

```html
<!doctype html>
<style>
  html, body { margin: 0; background: white; }
  #backdrop { position: fixed; inset: 0; background: black; opacity: .3; }
  #dialog {
    position: fixed; left: 250px; top: 0; width: 700px; height: 800px;
    background: white; border-radius: 2px;
    box-shadow: 0 16px 24px 2px rgba(0,0,0,.14),
                0 6px 30px 5px rgba(0,0,0,.12),
                0 8px 10px -5px rgba(0,0,0,.4);
  }
</style>
<div id="backdrop"></div><div id="dialog"></div>
```

The reduction produced 138,028 differing pixels with a maximum channel
error of 2 under the original GPU settings. At the left edge, Brave renders
gray 179 from rows 211 through 464 and gray 178 elsewhere. Vox renders gray
178 from top to bottom. A fresh Brave run with `--disable-gpu-rasterization`
also renders gray 178 from top to bottom, with GPU compositing still enabled.
`--disable-gpu` produces the same flat column. A trace of the default run
confirmed Graphite and GPU rasterization, and the traced screenshot matched
the untraced reduction byte for byte. The full-page comparison keeps the
original GPU settings and reference. The highest remaining errors in that
comparison are on the outline of the consent dialog's sign-in button.

## Load time against Brave

`tools/measure_load_against_brave.py` replays the same archive in both
browsers. Each run uses a fresh profile and cache. The runs use 1200×800 at
scale 1, take no settle period, and are ready once
`ytd-feed-nudge-renderer` matches. Both final captures showed the feed and
the consent dialog. The selector `ytd-masthead` is unsuitable because the
masthead skeleton matches it before scripts run.

```sh
sh tools/run_v_tool.sh run_memory_bounded --limit-gib 6 \
  --lock Build/yt-load-UNIQUE.lock --report Build/yt-load-UNIQUE-guard.json -- \
  python3 tools/measure_load_against_brave.py \
    --archive Tests/Browser/Brave/archives/youtube-home-20261208/archive \
    --output Build/yt-load-UNIQUE --repeat 5 --width 1200 --height 800 \
    --screenshot-scale 1 --ready-selector ytd-feed-nudge-renderer
```

On 2026-12-10, a private build of `55a969d6b` (executable
`11cd0e2ad9df3fe1…`, parallel C, `-prod`) ran five alternating rounds against
Brave 158.1.100.62 (Chrome/158.0.8127.108). The host load average was 22–50.
Vox took 3.35–6.21 s from launch to PNG (median 4.83 s), and Brave took
1.54–2.37 s (median 1.69 s). No round was faster in Vox. The median Vox
process used 5.1 s of CPU, while Brave's process tree used 3.4 s, spread over
several processes. Before these changes, the shared bundle from `9f6f81e39`
measured 7.75 s against Brave's 2.63 s in three rounds at load 100–110.
Those load conditions differ, so the two cohorts are not a matched A/B.

Main-thread stage counters (`VOX_PROFILE_INSTRUCTIONS=1
VOX_DIAGNOSTIC_LOAD_STAGES=1 VOX_DIAGNOSTIC_THREAD_LOAD_STAGES=1`,
`tools/summarize_thread_load_stages.py`) changed as follows over two cold
runs per build:

| Stage | Before | After |
| --- | ---: | ---: |
| Box-shadow raster (`paint_leaf_shadow`) | 1.10B, 1.09B | 0.40B, 0.39B |
| Layout text chunking (`layout_text_chunks`) | 0.83B, 0.82B | 0.11B, 0.16B |
| Requests for the homepage URL | 2 | 1 |

The first row is `44b035215`, which reuses a search-field inset shadow that
was rasterized six times. The text-chunking stage had included a LibJS parse
of the 11 MB application bundle, made for a CSP source location on web-font
requests; `f28ed7237` removed it. `5f827e991` stopped `<img src="">`
requests for the document itself. Whole-load totals vary from 25B to 32B
instructions between runs of the same build, because YouTube's own work
differs from run to run.

A loop of small DOM operations in a 3-element page, run several thousand
times, showed where the time goes. Before these changes,
`classList.contains` took 11.7 µs per call; `55a969d6b` reduces it to about
2 µs. Other per-call costs were `createElement` about 40 µs, `setAttribute`
17 µs, `style.width =` 33 µs, and `getBoundingClientRect` on a clean layout
30–45 µs. An `offsetWidth` read after a style change took about 500 µs, and
one YouTube load makes about 106 such geometry reads (≈0.74 s). Wall times
were noisy at this host load. Chromium completes these operations in well
under a microsecond, except the forced layout, which takes a few
microseconds. The remaining main-thread work in a cold load is about 11–14B
instructions of JavaScript and bindings, ~5B for style, 2.6B for parsing the
3.8 MB stylesheet (0.3B on a repeat visit), 0.8–1.1B for collecting the V
JavaScript heap, and 0.5–0.9B for absolutely positioned layout.

The remaining gap comes from the following structural costs:

- One load makes about 79,000 JavaScript-to-native calls. Element queries
  send requests and replies as JSON through `__queryElements`. Each style or
  attribute write also returns the element's whole attribute state.
- Recomputing one element's style takes about 400K instructions. A forced
  layout restyles and lays out more than the change requires.
- JavaScriptCore re-parses the 11 MB application bundle on every visit. Classic
  scripts do not use a bytecode cache.
- Brave runs parsing, raster and compositing on other threads. Vox runs on
  about one core.
- The early preload scan stops at 512 KB of markup, while YouTube's HTML is
  1 MB. As a result, the 11 MB application bundle is requested only when the
  parser reaches it, at 0.75–1.3 s instead of Brave's 0.22 s.

### Using more cores

The next round, `32a26d84c` through `b448eb9e3`, moves the cold stylesheet
parse off the main thread. Fetch workers now stage every stylesheet larger
than 32 KB, up to 8 MB. Before, only Old Reddit did this, and only up to
512 KB. YouTube's 3.8 MB sheet is staged on its worker with a 256 MB
arena. The main thread adopts the worker's 19,088 prepared selectors.
Main-thread `css_parsing` fell from 2.65B to 0.86B instructions in a cold
load, and sampled peak RSS did not grow (803 MiB vs 851–902 MiB).
Several JavaScript-to-native replies now skip `json2`'s generic encoder,
while keeping its bytes. Short ASCII strings reach JavaScriptCore without a
CFString. `setAttribute` fell from about 13.3 to 8.8–10.2 µs.

A five-round cold cohort on a private build of `b448eb9e3` measured Vox
4.82–6.91 s (median 5.40 s) against Brave 2.07–3.92 s (median 2.16 s), a
2.50× ratio at host load 25–30. An alternating four-pair old/new Vox A/B on
the same host could not resolve the wall-time change (medians 5.97 vs 5.81
s, ±30% within each build). Average busy cores rose from 1.21 to 1.31.

The remaining main-thread work has no off-thread path in the current design:

- The system JavaScriptCore only reads or writes bytecode caches in a
  "data vault" directory. `JSScript` reports `Cache directory … is not a
  data vault`, and creating one needs an Apple-restricted entitlement. A
  background VM therefore cannot compile scripts for the page's VM. Disabling
  concurrent GC (`JSC_useConcurrentGC=false`) to avoid the GC handoff waits
  inside host callbacks did not help.
- JavaScriptCore drops its lock for every C-API host callback, so each JSC
  call that Vox's binding code makes re-takes the lock and heap access. In
  DOM-heavy loops, 12–16% of samples wait for the collector to hand access
  back.
- Style, layout, DOM and CSSOM objects live in single-thread `platform`
  arenas, as described in [load parallelism](LOAD_PARALLELISM.md). Workers can
  only stage results that the main thread adopts, as the stylesheet path
  does.
- A forced layout after a style change costs about 6.5M instructions even on
  a three-element page. Each element style costs ~400K instructions, spread
  over ~400 longhands' computation, hashing, interning and copying, with no
  single hotspot.

### Repeat visits and style work

`e6fd4ef1b` fixes repeat visits. The disk cache reused a script only when its
response declared `immutable`. YouTube's scripts are `public,
max-age=31536000` without that directive, so a second visit downloaded 16.4 MB
again, including the 11 MB application script and the 3.4 MB player. A second
visit now transfers 1.46 MB, most of it the `no-cache` HTML. A few scripts that
send `Vary: Origin` (about 0.3 MB) still miss, because the disk keys do not
include Origin. The replay cannot show the network time this saves, because
it serves responses locally.

`8526433d3` repairs production builds. They had failed since the V UI rename
because the parallel C compiler is built from V sources older than its binary,
and those sources could not read V UI's `value_semantics` manifest key. The
staged module's manifest now omits that key.

On a quiet host (load average 7), five cold rounds on a private build of
`e6fd4ef1b` measured Vox at 2.25–3.60 s (median 2.52 s) and Brave at 1.02–1.36 s
(median 1.20 s), a ratio of 2.10.

YouTube styles about 8,600 elements per load. Counting recomputations by
element address found 2,223 addresses, matching Brave's final DOM of 2,205
elements. The addresses that recurred belong to Polymer template clones that
are created by `innerHTML` and inserted without a computed style. That
pattern fits new elements reusing freed addresses rather than a redundant
restyle of one element. The cost per element, about 400K instructions spread
across the longhand machinery, remains the style lever.

### Parallel marking of the collected JavaScript heap

Collections of the V JavaScript heap marked on the main thread alone, about
4% of the main-thread samples in a YouTube load. The heap's libgc is built for
parallel marking, but it configured a single marker unless `GC_MARKERS` was
set. `76661b76e` sets that variable only while the collector initializes and
starts up to four markers. `VOX_JS_HEAP_PARALLEL_MARK=0` restores the single
marker in the same binary. In three cold loads with each setting, collections
took 12–31 ms on the main thread (about 70–90M instructions each), against
32–68 ms (about 230M) with the single marker. CNN, Guardian, The Verge, Stack
Overflow and Hacker News produced pixel-identical captures in both settings.

The remaining main-thread waits in a load are JavaScriptCore's GC handoff
(about 4%) and synchronous GPU readbacks while painting rounded rectangles
(about 1.4%). Each rectangle is drawn on the GPU and read back on its own.

### JavaScriptCore heap policy

From `7abae9a6b`, the browser forced JavaScriptCore's Mini VM mode with a
1.10 heap growth factor to lower memory use. Every Mini VM collection is a
full one. A cold YouTube load ran 26–35 full collections, each re-marking a
~105 MB heap to free less than 1 MB. `7242f790d` restores the engine's
ordinary generational policy, which uses 8 mostly eden collections.
`VOX_JSC_MINI_VM_GROWTH=1.10` brings back the compact heap. Setting `JSC_*`
variables in the launch environment does not reproduce the startup path,
because the browser's VM then kept the ordinary eden budgets.

Each Mini VM factor in the table below was set through the browser's own
startup path. All runs used the same binary.

| Policy | Collections | Process CPU (2 runs) | Peak RSS (2 runs) |
| --- | --- | ---: | ---: |
| Mini VM 1.10 (former default) | 26–29 full | 6,194 / 3,884 ms | 820 / 971 MiB |
| Mini VM 1.5 | 16–18 full | 6,556 / 3,513 ms | 914 / 963 MiB |
| Mini VM 2.0 | 15 full | 4,959 / 3,493 ms | 955 / 1,038 MiB |
| Ordinary (new default) | 8, mostly eden | 2,768 / 3,345 ms | 1,062 / 1,035 MiB |

Five alternating cold rounds against Brave then measured Vox at 2.02–3.28 s
(median 2.19 s) and Brave at 1.18–1.38 s (median 1.23 s), a 1.77× ratio.
Vox used a median of 2,630 ms of process CPU, close to Brave's process
tree at 2,589 ms. Most of the remaining gap is that Brave spreads that work
across cores. The memory cost of the ordinary policy is about 70–120 MiB of
peak RSS on YouTube. On GitHub, the compact mode had saved about 56 MB of
settled footprint (see [GitHub JS engines](GITHUB_VLANG_JS_ENGINES.md)).

### Main-thread restyles

With CPU at parity, the wall time follows the main thread, which is busy for
about 90% of a load. A style-pass diagnostic (`VOX_STYLE_PASS_DIAGNOSTICS=1`)
showed eight consecutive passes in one rendering task. Each pass recomputed
the same ~670 elements in the hidden consent dialog, about 11.5 ms each.
Iron-fit refits the dialog with one inline style write and one forced layout
per step. Every inline write invalidated the element's whole subtree.
`b399ea73e` now recomputes only the element. The style walk still passes
inherited values, `inherit`, font- and root-relative lengths, display,
direction and custom properties to the descendants that depend on them. Its
test checks each case against a complete style pass. Full recomputations in
a load fell from 8,090 to about 3,350. The repeated dialog passes are gone.

YouTube inserts its onepick and player stylesheets, and two Google Fonts
sheets, after the first layout. When one of them completed before the
capture, the browser restyled the whole document and tore down its boxes:
two full passes over about 2,160 elements (38 and 69 ms). `bd2815c34` gives
YouTube the path GitHub already used: the sheet's own invalidation selects
the affected elements, and broad rules still ask for a full pass. One full
pass remained in such runs. `VOX_DISABLE_YOUTUBE_STYLESHEET_LAYOUT_REUSE=1`
is the same-binary control. In five alternating pairs, the medians matched
(1,523 and 1,526 ms), because the sheets arrived before the capture in only
two of the ten loads. The two captures that included them differ by at most
2 levels per channel, on the dialog's backdrop scrim. All other captures
were identical.

`f37781155` indexes custom element definitions by name and constructor.
Element creation and `define()` had scanned all of YouTube's definitions,
about 1% of the main thread's samples.

Five alternating cold rounds then measured Vox at a median of 1,495 ms
(slowest 1,838 ms) and Brave at 818 ms (fastest 793 ms), a 1.83× ratio, on a
less loaded host than the previous comparison. Vox used 1,835 ms of process
CPU and Brave's process tree 1,777 ms. In a main-thread sample, Vox's own
code took 42% and JavaScriptCore 32%, with no hot spot left in either. The
JavaScript bridge calls that take longest (`appendNode`, `insertNode`,
`geometry`) spend most of their time in a few calls, which run custom element
callbacks and forced layouts. Repeat visits with a warm cache measured
1.43–1.77 s, close to cold loads.

### Stylesheets that arrive during the load

YouTube adds about 15 small sheets to its head after the first style pass,
followed by two Google Fonts sheets and, in some loads, the 3,511-rule player
sheet. Each addition can extend the rule cache rather than rebuild it, but
three conditions forced complete builds or full passes:

- Inserted sheets take an index inside the gap between two kept sheets,
  halving it. The 4096 stride lasted 12 insertions at one place. The Google
  Fonts sheets found no index space on every load and rebuilt every rule
  cache, including the 3.8 MB main sheet's (about 30 ms). `f0758d62c` uses a
  2^20 stride (`VOX_RULE_CACHE_SHEET_INDEX_STRIDE=4096` restores the old
  one).
- An inserted sheet with `@keyframes` or `@function` was refused extension
  whenever a later sheet had rules. Only a name that a later sheet also
  defines depends on processing order. `ac3c8bd1c` refuses only on such a
  name; the player sheet now extends the cache
  (`VOX_RETAIN_ORDER_DEPENDENT_EXTENSION_REFUSAL=1` restores the refusal).
- One player rule, `.ytp-ad-grid-card-text__metadata__description
  :not(:first-child)`, has a subject with no feature to target, so the sheet
  restyled the whole document (64 ms). `391d4e806` invalidates what the
  combinator reaches from its anchor, as for a trailing `*`. It also stops
  taking candidates from inside `:not()`: inserting `.a ~ :not(.b)` used to
  target only elements with class `b` and left matching siblings stale
  (`VOX_RETAIN_BROAD_FILTER_COMPOUND_INVALIDATION=1` restores both).

With these changes, warm visits extended the rule cache 12–13 times with no
complete build. When the player sheet arrived before the capture, its pass
recomputed about 1,450 elements in 38–42 ms, instead of a 32 ms rebuild plus
a 64 ms full pass.

### Parsing scripts on fetch workers

With CPU at parity, the main thread carries most of the remaining gap. Its
style, layout and DOM work lives in arenas owned by that thread; JavaScript
parsing does not. JavaScriptCore parsed every script on the main thread when
it first evaluated it, about 11% of the main thread's samples. `119cc5631`
parses large classic scripts on the fetch worker that delivered them. The
worker decodes the text and creates a `JSScript` (JavaScriptCore SPI,
resolved at run time) in the main thread's agent group, under the VM's API
lock. The parser records each function's extent in a cache that belongs to
that script's source provider. Evaluating the same `JSScript` on the main
thread then skips the function bodies already scanned. In isolation, the
11 MB bundle's main-thread evaluation fell from about 190 to 130 ms and the
3.4 MB player script's from 37 to 12 ms.

Entries are keyed by the exact text and URL at line 1. The main thread waits
for a parse in progress, and marks a text it evaluated first so that a late
worker skips it. `VOX_DISABLE_JSC_PREPARSE=1` is the same-binary control, and
`VOX_JSC_PREPARSE_DIAGNOSTICS=1` prints the counts at each capture. In
YouTube loads the workers parsed 4–5 scripts, and the main thread used all of
them; it waited for a parse in progress once or twice per load.

In a CPU sample, the main thread's parser samples fell from 208 to 143, and
a fetch worker took 72. Its UTF-8 decoding fell from 32 samples to 4, and its
total from 1,708 samples to 1,517. What remains is JavaScriptCore compiling
each function on its first call, which the API cannot start ahead of
execution. Alternating pairs on a loaded host (load average 10–13) measured:

| Visits (7 pairs) | Capture, with / without | Main-thread CPU, with / without |
| --- | ---: | ---: |
| Cold | 2,299 / 2,423 ms | 1,859 / 2,074 ms |
| Warm (after one visit each) | 1,974 / 2,007 ms | 1,627 / 1,702 ms |

The captures were identical in both arms. The larger remaining main-thread
items are not parallel today: JavaScript execution (29%), the DOM bridge
(18%), style (16%), layout and DOM (10%). Moving style, layout or raster to
other threads needs the arena model to allow worker-built document objects;
GPU readback waits (4%) and raster (5%) would move with a raster thread.

### Holding scripts while their worker parse runs

Even with parsing on workers, the main thread reached the 11 MB bundle while
its worker was still parsing it, and waited in the evaluation once or twice
per load. `42b95f0b8` has workers reserve a script's parse before they publish
its response. The script loader treats a parser-inserted classic script whose
parse is in progress as still downloading. The parser stays paused, the main
thread keeps running tasks and frames, and the worker wakes it when the parse
ends; a hold lasts at most a second. The resource pool now parses each script
on its own thread as soon as it arrives, rather than after the rest of its
batch. `VOX_DISABLE_SCRIPT_PREPARSE_HOLD=1` is the same-binary control.

With the hold, the main thread no longer waited in any evaluation (`waited=0`
against 1 without it). Eight alternating warm pairs (the first visit of each
arm discarded, load average 8–9) measured a median capture of 1,603 ms against
1,806 ms, and 1,330 against 1,488 ms of main-thread CPU. Captures differed
only where the consent dialog's backdrop fade was caught at a different
moment, in both arms. Five alternating cold rounds against Brave on the same
host then measured Vox at 1,709–2,106 ms (median 1,882) and Brave at
968–1,175 ms (median 1,081): 1.74×, with process CPU at 2,314 and 2,335 ms.

A worker parse holds the VM's API lock for its whole duration (about 60 ms
for the bundle), and main-thread JavaScript waits for it. On warm visits
the bundle can arrive from the cache while the main thread installs the
document runtime's host functions. In one of two sampled visits that cost the
main thread 54 ms of lock waiting; in the other, 1 sample. The main thread's
parsing still fell from 152–174 to 123–126 samples per load. Nine
alternating warm pairs on one pinned bundle (`ee4cd246d`, load average 8–10)
measured a median capture of 1,567 ms against 1,639 ms with
`VOX_DISABLE_JSC_PREPARSE=1`, and 1,309 against 1,415 ms of main-thread CPU,
winning 7 of 9 pairs. The main thread is otherwise busy for the whole load:
its instrumented timeline had 67 ms of gaps, 49 of them before the first
stage. Within JavaScript execution, JavaScriptCore's sampling profiler
attributes 65% of samples to Vox's native host functions, the DOM bridge
and the style and layout it triggers, rather than to the page's code.

### Bridge overhead and data: URL fetches

Across three sampled warm visits, half of the main thread's samples were
inside native host functions called from JavaScript. Of those, 45% ran
nested JavaScript (custom element reactions during insertion: Polymer
code that runs in every browser), 34% did DOM, style, layout or HTML
work, and 21% was the bridge itself. That bridge share, about 10% of the
main thread, is spread over some 40 operations: JSON query decoding,
reply encoding, `fetch()` and attribute calls each take 1–2%.

YouTube fetches its initial data from 82 and 350 KB `data:` URLs, and each
fetch's CSP checks parsed the complete URL six times. A `data:` URL has no
host and an opaque origin, so only its scheme can match a source, and
reports keep only the scheme. `defa60c1e` gives it a payload-free record
(`VOX_RETAIN_FULL_DATA_URL_CSP_RECORDS=1` restores the full parse). Main-thread
samples in `fetch()`'s main path fell from 29–33 to 4–13 per load, those in
CSP URL parsing from 14–17 to none.

Lower JavaScriptCore JIT thresholds
(`JSC_thresholdForJITAfterWarmUp=100`, `=30`, and with earlier DFG
thresholds) did not change warm loads consistently in alternating pairs;
they raised process CPU by 20–30%.

### Attr reads without the JSON bridge

The largest bridge operation by total time was `nativeAttribute`: 8,782
calls per warm load, 38 ms with the query diagnostics on. Most were Attr
reads from Polymer's template stamping, which walks `element.attributes`
and reads each Attr's `name` and `value`. Every read was a JSON query that
replied with the Attr's whole state, including its owner element.
`b52c7b43f` answers Attr string fields (`__ladybirdAttrField`) and indexed
attributes (`__ladybirdAttrAt`) natively while no facade edits are pending,
as `__ladybirdAttributeValue` already did for `getAttribute`. JSON
`nativeAttribute` calls fell to 4,426 per load (18 ms). In three sampled
warm visits, bridge overhead was 7% of the main thread's samples, against
10% before this and the `data:` URL change.
`VOX_RETAIN_ATTRIBUTE_NODE_JSON_READS=1` is the same-binary control. Ten
alternating warm pairs could not resolve the change (median 1,431 against
1,442 ms; faster in 4 of 9 pairs). Five cold rounds against Brave then
measured Vox at 1,453–1,797 ms (median 1,593) and Brave at 861–920 ms
(median 880): 1.81×, with process CPU at 2,012 and 1,901 ms. The remaining
gap is the page's JavaScript and the DOM, style and layout work it drives,
all on the main thread.

### Web fonts in the disk cache

The capture waited for the load event after its ready selector matched: in a
warm visit, about 330 ms, held by web fonts fetched again from
fonts.gstatic.com. Fetch stored only scripts and ordinary `fetch()` responses,
so `browser_cached_font_response` never found a font. `77b360f8b` stores
public, fresh font responses for it (`VOX_RETAIN_UNCACHED_FETCH_FONTS=1` keeps
them out). In a following visit the YouTube Sans and one Roboto face came
from the cache. A face that finishes just before the capture can still miss
the store, because the benchmark process exits at the capture.

### How much style and layout could gain from threads

Blink, Brave's engine, also runs style and layout on its main thread, so
this is not the source of Brave's lead here. Measured on warm visits with
`VOX_STYLE_PASS_DIAGNOSTICS=1` (instrumented, so inflated about 2×):

| Style passes per load | Count | Time |
| --- | ---: | ---: |
| Under 50 elements | 36–37 | 112–134 ms |
| 50–300 elements | 8 | 63–66 ms |
| 300–1,000 elements | 2 | 31–42 ms |
| 1,000 or more elements | 4 | 98–101 ms |

Perfect six-thread scaling of the passes of 300 or more elements would save
108–119 ms of those instrumented times, about 4% of an ordinary load. Most
small-pass time is one pass that first builds the 19,845-rule cache of
YouTube's main sheet (about 20 ms ordinarily; selector invalidation data is
two-thirds of it). Style was 14.8% and layout 5.8% of the main thread's
samples. Running per-element style on workers needs a document-owned
allocation scope per worker, which V's prealloc scopes can provide
(`prealloc_scope_leave`, then `prealloc_scope_free_after` from the owner).
It also needs every piece of shared state that the computation writes to be
made per-thread or locked: the StyleComputer's page interner and arena,
scratch pools, the reuse caches, the font computer, and the animation and
transition storage, besides 151 globals in the css module.

### Selector invalidation data on workers

The contained first step: when a stylesheet of 2,000 or more rules joins a
document, workers build its selector invalidation data while the main thread
runs scripts, and the first rule cache build uses it instead of analyzing
YouTube's 21,870 selectors itself (`css/prepared_sheet_invalidation.v`;
`VOX_SERIAL_RULE_INVALIDATION=1` is the same-binary control,
`VOX_PREPARED_RULE_INVALIDATION_DIAGNOSTICS=1` prints plan, merge, worker and
wait figures). Main-thread samples (1 ms) in `css__StyleScope__build_rule_cache`,
warm visits of the replay:

| Bundle | Serial | Workers | Remaining cost |
| --- | ---: | ---: | --- |
| `a53984544`, one worker, publication copies 10,452 plans | 29–32 | 24–25 | copy 15–16 |
| `262225b60`, one worker, plans adopted | 32–34 | 22–25 | waiting for the worker 11 |
| `a94a16263`, three workers | 21–25 | 10–12 | waiting 4–6 ms, lock contention |

`262225b60` adopts the workers' plans instead of copying them (only 111
dependencies that earlier sheets share are merged), and keeps the workers'
scopes until the document releases its storage. The worker then needed
17–18 ms but started only about 7 ms before the first build, so the main
thread waited about 11 ms. `a94a16263` splits a large sheet into up to three
contiguous parts; parts of a component-ordered sheet share few dependencies
(972 merged of 11,313 plans). Each worker then took 21–23 ms for a third of
the selectors, because every selector's analysis opened and closed its own
scratch scope, and every arena block is registered under one process-wide
lock; the main thread also waited 1–4 ms on that lock. `89467f01f` lets each
worker rewind one scratch scope between selectors (`ThreadScratchScope.rewind`,
through V's `prealloc_scope_reenter`). On `3986c7335`, with other builds
keeping the host at a load average of 10–20, the quietest run's three
workers took 7–8 ms each and the main thread did not wait; the other runs
ranged from 6 to 48 ms per worker and 5–32 ms of waiting, and the serial
control itself rose to 40–49 samples. A quiet host is needed for figures
comparable with the rows above.

The `a94a16263` row comes from a bundle built with the V compiler of
2026-12-12 (bfc44fbd85 and later), which crashed later in the YouTube load
in both modes: V had moved its closure bookkeeping, including the live map
that holds each closure's captured context, to the C heap under -prealloc,
where Vox's JS heap collector does not look, so it reclaimed the context of
the `performance.timing` provider while the closure was still callable.
`767d42148` keeps that bookkeeping in Vox's registered closure metadata
arena again, and `b6af7e327` rebases the parallel C patch, so production
builds split into C units again.

On `767d42148` (parallel C, host load average 12–38), warm visits, four
alternating pairs: the serial build took 52–57 main-thread samples, the
workers' 23–25 (5–7 publishing, 1–3 waiting); the workers took 8–23 ms each.
Cold visits against Brave, five rounds: Vox 2,417 ms median, Brave 1,476 ms
(1.64×), with CPU at parity (Vox 3.09 s, Brave's process tree 3.14 s).

### Web fonts on a worker

On warm and cold visits alike, the capture waited about 330 ms with one
load-event delayer: a web font request. Main-thread curl transfers advance
only between the main thread's tasks, and the request that gated the load
event (the replay's missing Roboto subset, answered with 404) took 420 ms
from start to headers, of which curl itself needed 129–148 ms. Other
main-thread requests waited 5–70 ms the same way. `a70a49d0f` performs
network font requests on a worker through the browser's resource path
(blocking, disk cache, redirects; cross-origin fonts carry `Origin` and no
cookies) and resolves Fetch's pending response in the frame loop
(`VOX_MAIN_THREAD_FONT_FETCHES=1` is the control). On `032477e2d`, three
alternating warm pairs on a host at a load average of 160–230: that
request took 1,290–1,440 ms on the main run loop and 11–32 ms on the
worker. The whole-load times (3.9–6.1 s on that host) need a quiet host to
compare. Other main-thread fetches (`fetch()`, XHR, module scripts) still
use the main run loop's curl connection.

### A network thread for the main thread's requests

`fc15c503f` moves the transfers of the main thread's shared curl pools
(`fetch()`, XHR, module scripts, fonts outside the worker path) to one
network thread per pool on macOS (`requestserver/curl_net_thread.h`). That
thread drives curl with `curl_multi_poll`; its callbacks only queue bytes,
and the main thread applies headers, bodies and completions from a run-loop
source (`VOX_MAIN_THREAD_CURL=1` is the control). Three alternating cold
pairs on `fc15c503f`, host load average 130–230 (so absolute times are
inflated about 2×):

| Mode | Capture ready | Requests' wait for the main thread (sum / max) |
| --- | ---: | ---: |
| Main run loop | 5,329, 4,707, 5,060 ms | 1,400/110, 995/109, 121/35 ms |
| Network thread | 4,073, 3,855, 4,121 ms | 170/42, 124/36, 157/48 ms |

The remaining wait is the delivery of a finished response to a busy main
thread. The ratio against Brave needs a quiet host.

### Correction: worker fonts waited for frames

`a70a49d0f` resolved worker font responses only when the frame loop polled
for background results. During YouTube's script-heavy offscreen load frames
were rare, so finished fonts waited, the load event stayed delayed, and the
capture also waited for stylesheets that YouTube inserts after load. Cold
runs against Brave on `c4ef9bc94` (four rounds each, host load average
16–26): Vox 3.2–3.8 s by default against 2.2–2.5 s with
`VOX_MAIN_THREAD_FONT_FETCHES=1`, and 4.27 s against 3.32 s of CPU; the
network-thread and scroll-offset controls alone did not change the result.
`ba2c09771` queues each delivery on the main dispatch queue, which the run
loop services between tasks. On `ba2c09771` the default and the control are
equal (3.7–4.4 s and 3.6–4.2 s, CPU 4.30 s and 4.21 s, on a host whose load
average rose to 217 during the runs, so neither is comparable with the
earlier figures).

### Element scroll offsets without layout

`f30a122b6` answers `scrollTop`/`scrollLeft` of an element that is not a
scroll container from its computed overflow, without laying out the
document (the root, body and form controls keep the layout path;
`VOX_RETAIN_SCROLL_OFFSET_LAYOUT=1` is the control). Three alternating warm
pairs on `c4ef9bc94`: these getters took 79–101 main-thread samples with the
control and 23–39 without; geometry queries as a whole fell from 173–246 to
101–154 samples. Some of the deferred layout happens later in the frame, so
the document layout total falls less.

### Main-thread profile after the network thread

Self time of the main thread over two warm visits on `ba2c09771` (5,280
samples; host load average above 100, so only the shares are meaningful):

| Share | Where |
| ---: | --- |
| 49.4% | JavaScriptCore executing page scripts (interpreter, JIT code, runtime) |
| 9.2% | style |
| 9.1% | JS→DOM bridge (compact queries, bindings) |
| 6.1% | DOM operations |
| 4.8% | waits: Metal readbacks of GPU-drawn rounded rectangles and SVG paths during frame paint (125 samples), the JSC API lock and heap access held by fetch-worker script pre-parses (119) |
| 4.5% | layout |
| 3.8% | frame and paint |
| 3.0% | content blocking: synchronous `fetch()` checks in the filter worker process, cosmetic-filter refreshes |

What can still move off the main thread: rasterization (Brave rasterizes on
worker threads and the GPU process; Vox paints and reads back GPU shapes on
the main thread), asynchronous content-blocking decisions for main-thread
Fetch, and pre-parses that do not hold the JSC API lock while the main
thread runs other scripts. The page's own script execution is half of the
main thread, as in Brave's renderer.

### GPU shape readbacks

A warm YouTube visit draws 111 document shapes through the GPU path
(`VOX_GG_DIAGNOSTICS=1`; 76 of them single-tile leaves), each with its own
command buffer and readback wait, about 0.5 ms apiece on a loaded host.
Repeated sizes (12 avatars at 36×36, 12 thumbnails at 353×200) sit at
different positions over different pixels. A cache of results keyed by the
shape, its placement and its backdrop (`2cecf4e54`) hit almost never: the
readback samples stayed at 54–65 against 53–54 without it, and its hashing
added 7–9, so `e71e2109e` reverted it. Avoiding these waits needs the
paint pass to continue past a shape whose GPU work is in flight until a
later command overlaps it, or rasterization off the main thread.

### JavaScriptCore bytecode cache: unavailable

In a slow warm visit, compiling page scripts on the main thread took
`prepareForExecution` 184 and function bytecode generation 157 of 2,052
samples, plus 124 waiting for the JSC lock that fetch-worker pre-parses
hold (a faster visit showed 43, 35 and 4 of 1,181). A persistent bytecode
cache would remove most of it on repeat visits, but the system
JavaScriptCore's `JSScript` refuses a cache directory that is not a
macOS data vault (`Cache directory … is not a data vault`), which only
Apple-entitled processes can create; the framework offers no option
around it. Repeat-visit compilation can only shrink through the existing
fetch-worker pre-parse or through LibJS's own native cache.

### Against Brave on 443c7d169

Cold visits on `443c7d169` (Vox executable `ddde5d392904`), host load
average 12–30 (another session compiling V in bursts):

| Run | Vox median | Brave median | Ratio | Vox CPU | Brave CPU |
| --- | ---: | ---: | ---: | ---: | ---: |
| 7 rounds, defaults | 2,253 ms | 1,278 ms | 1.76× | 2.92 s | 2.69 s |
| 4 rounds, this round's changes off¹ | 3,024 ms | 1,622 ms | 1.86× | 3.75 s | 3.20 s |
| 4 rounds, defaults | 2,436 ms | 1,474 ms | 1.65× | 3.14 s | 3.19 s |

¹ `VOX_MAIN_THREAD_CURL=1 VOX_MAIN_THREAD_FONT_FETCHES=1
VOX_RETAIN_SCROLL_OFFSET_LAYOUT=1 VOX_SERIAL_RULE_INVALIDATION=1`.

Brave's times varied with the host between the runs, so the ratios are the
comparison; Vox's CPU fell 16% with the changes. Vox produced two capture
variants: six rounds (`b0d4ce0b…`, the usual capture since 12-10) show the
consent dialog without its grey page backdrop, and round 5 (`bda4807e…`,
2,463 ms, within the usual range) shows the backdrop, as Brave's captures
do. The backdrop is `tp-yt-iron-overlay-backdrop`: it starts at
`opacity:0`, its `opened` class (opacity 0.3) is set from an animation-frame
callback (`__openedRaf`), and it fades in over `transition: opacity .2s`.
Vox's capture readiness (`capture/ready_selector.v` and
`document_resources_ready_for_capture`) waits for the complete document,
fonts, clean layout and the ready selector, but not for pending
animation-frame callbacks or running finite transitions, so it usually
captures before the backdrop shows; with a one-second settle delay every
Vox capture has it (and the icons). Brave's endpoint, after the load event
and `document.fonts.ready`, already includes it. The Vox endpoint is
therefore slightly earlier than Brave's for this page. An equivalent
endpoint needs a protocol change (for example, both browsers waiting for
pending animation frames and finite transitions); per the measurement
rules it would need the earlier cohorts kept and the corrected protocol
rerun.

### Retired instructions with settled animations

Wall time on this host stayed unusable (load average 75–130), so the
corrected protocol was measured in retired CPU instructions
(`measure_load_against_brave.py --settle-animations`, seven alternating
cold rounds, Vox executable `637d84d84b78`, process-tree lower bounds from
launch to each browser's PNG, excluding GPU and WindowServer):

| Browser | Instructions (B) | Median |
| --- | --- | ---: |
| Vox | 31.22, 31.14, 36.17, 33.14, 31.64, 31.08, 31.36 | 31.36 B |
| Brave | 20.18, 19.52, 19.88, 19.61, 20.67, 20.01, 20.06 | 20.01 B |

Vox retires 1.57× Brave's instructions. Every Vox capture now shows the
consent backdrop (two variants differ only in which icons had loaded;
Brave's three variants differ the same way). Brave's counts omit the final
readings of 1–6 short-lived helper processes per run, so its true total is
somewhat higher. The earlier wall-clock cohorts in this document used the
unsettled endpoint and stay as recorded.

### Retired instructions after the 12-13 changes

Changes since the previous cohort:

- `2e2fe4c78`: the document waits for a fetch worker's in-progress parse of
  the 3.8 MB sheet instead of parsing it again. Main-thread `css_parsing`
  fell from 3.07 B to 1.78 B (instrumented runs).
- `dc5276d1e`, `0500e1247`, `2ff00fd03`: a late stylesheet marks only the
  elements its rules can match. Before, `www-player.css` marked 1,591
  elements through rightmost compounds such as `.ytp-x svg`, `a:hover`,
  `.x :first-child` and `.ytp-chrome-bottom[aria-hidden=true]`. That restyle
  cost one 2.15 B style update.
- `98eead038`: FTL starts after 1,000,000 executions instead of 100,000.
  The JIT threads fell from about 1.9 B to 0.83 B, and the load from 29.8 B
  to 28.5 B in each of 5 pairs, with an unchanged main thread.

The capture endpoint also changed:

- `da9bcc7a6` and `3c81e46b8`: a settling capture no longer waits for
  stylesheets that a script requests after the load event, or for the
  load-event delayers they add. Brave's endpoint, readyState plus
  `document.fonts.ready` plus settled frames, never waited for them. YouTube
  requests its player sheet while the page settles, so the earlier Vox counts
  usually included fetching and applying it.

These two endpoint commits are scope corrections, not engine work.

With only the endpoint correction, the ready selector
`ytd-feed-nudge-renderer` was met before YouTube rendered its icons in 3 of
7 Vox runs. Those runs captured 18 fewer `<svg>` elements and a lighter
backdrop (23.87–26.76 B against 28.8–29.7 B). Brave's captures always had
the icons. That cohort (`Build/yt-cmp-032023`: Vox median 28.81 B, Brave
19.93 B) mixed two endpoints and is kept only as a record.

The corrected cohort requires the feed and a rendered consent-dialog icon in
both browsers. It uses `--ready-selector 'html:has(ytd-feed-nudge-renderer)
li.icon-li yt-icon svg' --settle-animations --repeat 7` on Vox `9b7e0da65`
(executable `436a817c18bf`, literal `-prod -parallel-cc`), with guard and
harness exits of 0 and a one-minute host load of 19–25:

| Browser | Instructions (B) | Median |
| --- | --- | ---: |
| Vox | 29.15, 29.94, 29.21, 29.41, 28.66, 28.69, 29.16 | 29.17 B |
| Brave | 19.68, 19.64, 19.43, 19.77, 19.70, 19.65, 19.82 | 19.68 B |

Vox retires 1.48× Brave's instructions (1.57× before). Its wall-clock
median is 2,524 ms against Brave's 1,355 ms. All seven Vox PNGs are
identical. Brave's two variants differ in 18 pixels, and its counts remain
lower bounds.

Per-thread counts (`proc_pidinfo(PROC_PIDTHREADCOUNTS)`) for one Vox load
of about 29.5 B:

- main thread 20.4 B;
- unnamed V workers 6.0 B, mostly the 3.8 MB sheet's fetch and parse
  (2.15 B) and the 11 MB script preparse (1.9 B);
- JavaScriptCore JIT 0.83 B and GC 0.45 B.

Parsing the main sheet in isolation costs 1.11 B in one C unit with literal
`-prod` and 1.22 B with `-prod -parallel-cc`. The split build, which links
without LTO, retires about 10% more instructions on that code.
