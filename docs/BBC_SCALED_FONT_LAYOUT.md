# BBC scaled layout and unrelated font loads, 14 December 2026

## Why scrollWidth was expensive

On live BBC, the JavaScriptCore query trace showed creation of a
next-route-announcer, a body append and then a scrollWidth read. The
instrumented pre-change replay recorded a body node_insert_before
invalidation at that read. The incremental layout diagnostic reported
too-many-changes and the cumulative uncommitted count went from zero
to 3567. The cost varied with when other resources settled. Live layout
at that read took about 169 million process instructions, while the
instrumented reference replay took about 1968 million.

## Capture

The proxy at 127.0.0.1:52610 supplied the live HTTPS homepage and
resources. A private native cache and eight-worker prefetch fed
page_archive.py and bbc_replay_clock.py. The sealed 580-response replay
retained original scripts, fixed JavaScript Date to the HTTP response
time and served the original origins over local SOCKS/TLS without
forwarding. Filesystem and shader caches were retained.

The guarded tools/bbc_browser_instructions.py --capture-reference pilot
with layout diagnostics recorded 30186789643 for Vox and
14345590616–14361347404 for Brave. Both browsers, driver and guard
exited zero. The pilot PNGs remained fixed.

| Input | SHA-256 |
| --- | --- |
| Original HTML | c2e9c734313f9fab7031aa61559b8cd04568a7086015f8885549f86b9940ceda |
| Fixed manifest | 0e816c66ad380cd19d8a46fac47d8097f1ab04c7cbcad32f38a933cfec075ba9 |
| Vox pilot | 73de01f8ba024630fb5b410bea54cf231b71ef8d1d696d82169b478ca1198de9 |
| Vox reference | 25d3a6d0b548bed3ca3d7975520ef31c5723b2f194500b8d73725d0a298d5579 |
| Brave reference | f412f69bd8495644af28880981b485c4e58da4b8b5a89fe844324d4454b92f81 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |

## Rejected leaf append experiment

The first experiment let the full tree builder keep clean descendants
when appending a detached empty element. That did not address BBC's
in-place update. Both arms rebuilt 2178 boxes for style differences
and kept 632 at the body insertion. The control and experimental
scrollWidth reads took approximately 1941 and 1940 million process
instructions in discovery, 1931 and 1959 million in verification.
The patch and exploratory tests were removed. The existing layout
test file also had three identity and reuse assertion failures in both
modes. An attempted test of the experiment assumed a full invalidation
necessarily replaced every box, but separate reuse paths can retain it.

The discarded binary was 5c758dc91b930113705099bd6a14bdc5071bc0b380b210cd20d8c73817facebd
(dirty 8ea135f7e, 33 parallel production C units). Runtime manifest
4031b3bb81411131e679844942ae9f9e68dae04af1a11a8673ba4655414b5de3.
The control set VOX_RETAIN_FULL_LEAF_APPEND_REBUILD=1. The seventh
control crashed with signal 11 (kernel status 35584) in URL.serialize
during an image worker's user-agent lookup. All other launches exited
zero and passed content and pixel checks. No sample was replaced.
Driver and guard exited 1. The guard adopted 78 processes and observed
924991488 bytes peak RSS. The 18-CPU host sampled one-minute load
72.80–112.49 at 16:59:02–17:01:35 MSK, including a concurrent diagnostic
and test compilation.

| Round | Control | Experiment | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 20062986772 | 20110097007 | 14679372971 | 14679372971 |
| 2 | 20446250079 | 19940721097 | 14572172527 | 14586786977 |
| 3 | 19881187017 | 19853582560 | 14488416785 | 14488876503 |
| 4 | 20004847837 | 20031297825 | 14515381480 | 14523567928 |
| 5 | 19967849901 | 20861719905 | 14437421576 | 14445751052 |
| 6 | 19948560260 | 20204826412 | 14605549183 | 14618287396 |
| 7 | unavailable | 19693297534 | 14368444498 | 14368444498 |

## Scaled font projection

A separate replay with VOX_RETAINED_LAYOUT_STYLE_DIAGNOSTICS and
VOX_IN_PLACE_TREE_UPDATE_DIAGNOSTICS showed 1388 font-generation
rejections at scale 2. It exited zero with 29173793084 instructions.
The live proxy diagnostic at scale 1 had retained the existing body
children, so it did not reproduce this expensive rebuild.

Commit 368d8447d records whether the original font cascade was settled
when deriving a physical-pixel style. Existing provenance checks can
then keep that projection after unrelated loads. They still require
the same live cascade, subject, scale, viewport and property graph.
Pending faces keep the conservative policy.

V 0.5.3 4f0af06 with -memory-limit 10G -enable-globals -d vox_ui2 -w,
the repository module path and -skip-running -o CHECK compiled
css/device_layout_retained_style_test.v. Both default and -gc none
compilations exited zero. The eight tests passed under 3 GiB guards
in both default-GC modes and under -gc none with diagnostics, including
a matching-family invalidation after an unrelated-family cache hit.

## Protocol

The guarded tools/bbc_browser_instructions.py runs used --archive, --output,
--timeout 60, --memory-guard-registry matching --adopt-pids-from,
--control-vox-app Build/v/Vox.app, --repeat 7 and --expected-vox and
--expected-brave pointing to the original references. Odd rounds ran
control, default and Brave. Even rounds reversed the order. Only library
discovery and verification enabled per-stage tracing. Each trial launched
fresh with private empty profiles and caches, a 1024×768 document at 2×
and two seconds of settlement. Exclusive coalition counts include startup,
native target setup, owned services and exited helpers through encoded
PNG before file write in Vox and the CDP delivery bracket in Brave.
Semantic audits, teardown, GPU execution, outside services and replay
are excluded. The new control alone set VOX_RETAIN_DEVICE_FONT_GENERATION_MISSES=1.

## Measured build and results

Vox 52eb5bafa5af6ef07842ac246b904564a32dc97af980977858c84e643a05d9cd
used -prod with 33 parallel C units. Dirty input 368d8447d verified at
19bc30ba1 with build input hash
4942b972045dac5b80eae082c59413dffda4840ad20bc15a6a3ba34146b61d3d.
Runtime library manifest
589eff06af27789b620bf387216ab10f533857a59feb2782334174afba1183ca,
benchmark inputs
a34e8f18d88d99d0621b6bade9801c6892a0a609413fd168dbc623d07c1a0f2c.
Both modes used that same executable. The four diagnostic launches
loaded JavaScriptCore, evaluated the bootstrap and executed scripts.
All exited zero and matched the original content and Vox PNG.

Both controls rebuilt 2178 boxes and kept 632 at the body append.
Both defaults built just the new box. Each default logged five device
projection reuses across font changes. Font generation rejections fell
from 1388 to 34 in each trace. The scrollWidth layout in discovery
fell from 1462 to 170 million process instructions and in verification
from 1467 to 170 million. Instrumentation overhead is included in these
component observations.

| Round | Control | Default | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 20015522203 | 19468497489 | 14567898816 | 14591349067 |
| 2 | 19708343442 | 18893241698 | 14383585246 | 14398544197 |
| 3 | 19900026503 | 18459055499 | 14395704911 | 14395704911 |
| 4 | 20299624441 | 18774017963 | 14326868506 | 14336667109 |
| 5 | 20022759231 | 18953551737 | 13997537828 | 14018677991 |
| 6 | 19956670004 | 19021361191 | 14128566614 | 14130707865 |
| 7 | 19946619504 | 18702074337 | 14296628418 | 14296628418 |
| Median | 19956670004 | 18893241698 | 14326868506 | 14336667109 |

**Median Vox instructions fell by 1063428306 (5.33%).** All seven
pairs improved, by 547024714 to 1525606478 instructions. Maximum default
divided by minimum control was 0.98783. Maximum default divided by minimum
Brave lower bound was 1.39085. Vox needs 24.17% fewer instructions
to match the observed Brave lower median. Neither the 10% reduction nor
the Brave target was met. The launch totals do not measure isolated
rendering time.

All 21 browser exits were zero. Each content audit matched 87 headlines
and body hash 075faba3eac06c1b1505349a5cd5f7a680851453e096eecd91c2a687e7e4dc65.
All per-engine references were exact. The references differed between
engines at 2439753 of 3145728 pixels. Vox had three decoded viewport
images and Brave two. Vox reported Arial unavailable for BBCReithSans-fallback.
The driver and guard exited 1 on the speed gate. The guard adopted 80
processes without errors and observed 952401920 bytes peak RSS.
The 18-CPU host was heavily contended, with one-minute load 132.47–169.87
at 17:10:05–17:13:30 MSK. This limits attribution of the exact gain.

## Firefox diagnostic

A separate guarded tools/bbc_three_browser_instructions.py --pilot-only
run with the same archive, binary and PID adoption policy recorded Vox
19594703839, Brave 14088853091–14102333947 and Firefox 162.0
46723474846–46730332784 through WebDriver PNG delivery. All browser,
driver and guard exits were zero. Vox and Brave matched their original
PNGs. Firefox matched the body and headline count with two visible
decoded images. Firefox executable
6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c,
pilot PNG 24096b2b056eee4a0061089a7fb60eac49242a00c8f69e3c9a54e32a3b71f113.
This single point is separate from the seven-round medians.


## Live and screenshot checks

A fresh private profile with VOX_TEST_WINDOW=1 and
VOX_PROXY=http://127.0.0.1:52610 reached complete at https://www.bbc.com/
after a six-second settle at 1024×768 and 2×. The audit found 87 headlines
and 123 images. JavaScriptCore executed scripts and the trace showed five
projection reuses and 170 million instructions for the scrollWidth layout.
The browser and guard exited zero. The NGAS dotcom-bootstrap.js request
failed CORS on live and replay. This live diagnostic confirms the path
ran. It provides no matched live timing comparison.

The guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh
captured all eleven cases. Seven matched upstream exactly. The four
differences were inline-node (6106 pixels), ordered-list (2345),
text-decorations (9976) and canvas-text (2033). Repeating those four
with VOX_RETAIN_DEVICE_FONT_GENERATION_MISSES=1 on the same executable
produced byte-identical actual PNGs. Both comparisons exited 1.
