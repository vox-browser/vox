# BBC positioned raster images and scrollable overflow, 15 December 2026

A six-second live https://www.bbc.com/ trace through HTTP proxy
127.0.0.1:52610 recorded six flow layout passes and eighteen geometry
updates in total. A separate live diagnostic with
`VOX_DOCUMENT_LAYOUT_DIAGNOSTICS=1 VOX_INCREMENTAL_LAYOUT_DIAGNOSTICS=1`
reported 16 layout updates. Nine listed an image update as the first
invalidation. Both reached complete readiness with 83 headlines, using
executable SHA-256
6f7f5c784901c57233f1e3f18012e4921ab670954cf2d3e1a0d5886b964c1312.
Both browsers and guards exited zero. The archived markup includes
absolutely positioned placeholders with width 100% and a card rule
setting aspect-ratio to 16/9. The adjacent in-flow images also have
percentage widths. Intrinsic measurements can depend on those images.

Commit a7b7a9ef5 permits a raster repaint when a positioned image has
a definite width, an automatic height and a usable explicit CSS ratio.
Existing checks for the containing block, min/max constraints and SVG
content still apply. A ratio with auto can switch to the decoded ratio.
It stays on the prior path, as do normal-flow percentage widths.
The control sets `VOX_RELAYOUT_CSS_RATIO_IMAGES=1`.

## Focused checks

The staged compiler used `-memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -skip-running` and production module paths on
layout/image_contents_repaint_test.v with default GC and
`-prealloc -gc none`. Both binaries ran with the control at 0 and 1.
The new test checks initial decode, replacement with a different natural
ratio, bitmap height, layout identity and display list equality after
a full rebuild. It also covers auto with a fallback ratio, a degenerate
ratio, an intrinsic maximum and static positioning. Each updated run
logged two successful CSS ratio repaints. Controls logged none.
All compilers, tests and guards exited zero. Compilation used 12 GiB
guards and focused test execution used 3 GiB guards.

## Isolated grid

A temporary preallocated test created 24 positioned images in a
three-column grid of 160×90 containers under Chromium font rendering.
Each image used width 100%, aspect-ratio 16/9 and object-fit cover.
After initial layout at 1024×768, calling-thread counters included
the synchronous delivery of an 8×6 bitmap per image, updating layout
and recording the display list after each delivery. All 24 bitmaps
were present. The final display list matched a forced rebuild.
Fresh process counts in order were control 232834843, updated
30964464 and 30672002, control 232560717. Both controls needed
24 relayouts and both updated runs needed zero. Median instructions
fell 86.76% in this loop. Compiler, test and guard exits were zero.
Test source SHA-256 was
776d6923924c8554d779d00fc051c75524e2b83c3734961a4a234c9c8c930b30.

## Browser protocol

The private native cache and eight-worker proxy prefetch supplied
tools/page_archive.py. The preliminary HTML used to discover URLs
differed from the final page. Only the final sealed capture entered
replay. It held 536 responses including the malformed Freight font
URL's 404. Archive preparation and tools/bbc_replay_clock.py exited
zero. Original author scripts ran on original-origin SOCKS/TLS replay
without forwarding. [Fixed Date amplifies timers](BBC_TIMER_WAKEUPS.md).

Fresh processes, private profiles and caches, a 1024×768 document
at 2× and two seconds of settlement were used throughout. OS filesystem
and shader caches were retained. Exclusive coalition counts include
startup, window or target setup, owned services and exited helpers
through document PNG encoding. Individual exited identities are
unavailable. Vox ends before file write, Brave brackets CDP delivery
and Firefox brackets WebDriver delivery. Audits, teardown, replay,
GPU execution and outside services are excluded.

Guarded tools/bbc_three_browser_instructions.py --pilot-only counted
Vox 16855653540, Brave 158.1.100.62 14507015929–14522588235 and Firefox
162.0 49361580380–49362109700. Trials, driver and guard exited zero.
Firefox reported no separate kernel status. Each pilot supplied its
own pixel reference. All three passed with 83 headlines and body text
SHA-256 c0557d3a480e8eafd336ac4e9c7c187ea404948b2e549129942055c4a02e475d.
Vox decoded three visible images versus two in each peer. Live and
replayed Vox audits reported a CORS error for dotcom-bootstrap.js.

## Image comparison

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 16440341551 | 16958548916 | 14371908285 | 14396622440 |
| 2 | 16588884398 | 16719195349 | 14035651867 | 14044735755 |
| 3 | 16559362404 | 16690199106 | 14074298369 | 14084423054 |
| 4 | 16780811277 | 16484339690 | 14257769147 | 14258347399 |
| 5 | 16678639596 | 16522277388 | 14159523591 | 14163121761 |
| 6 | 16692897183 | 16886015246 | 14131899489 | 14133474689 |
| 7 | 16994436555 | 16517560593 | 14112107350 | 14113134338 |
| Median | 16678639596 | 16690199106 | 14131899489 | 14133474689 |

Both comparisons used guarded tools/bbc_browser_instructions.py with
`--repeat 7 --timeout 90 --control-vox-app Build/v/Vox.app`, the sealed
fixed archive, pilot Vox and Brave PNGs, and a private PID registry
shared with the guard. A run_trial wrapper set the control variable
only for control launches. Odd rounds ran control, Vox, Brave and even
ones reversed this order. Separate runtime discovery and validation
enabled layout, path, timer and object receiver diagnostics. The
timed rounds had no such instrumentation. Within each comparison the
same production executable served both Vox arms under a publication
lease. The shared checkout was active, so comparisons across builds
cannot isolate a change. Both used C with `-prod -parallel-cc`.

The first run covered 04:45:14–04:47:50 MSK on 18 CPUs with one-minute
load 43.05–86.03. The 33-unit build started at a7b7a9ef5 and verified
inputs at 9a75fcfdd. The median rose 0.07% vs control. Vox/Brave was
1.1810 by median and 1.2082 at highest Vox over lowest Brave lower
bound. All content checks passed. Round five Brave failed its pixel
check with 70,996 differences in a 472×266 region at (32,882), maximum
channel delta 15 and identical audit. All kernel exits were zero.
The failed trial, driver and guard returned 1. Other trials returned
zero. Cross-browser references differed by 2,413,775 pixels. The
pilot and comparison guards adopted 20 and 80 processes without errors,
peaking at 2501722112 and 846692352 sampled RSS bytes respectively.

Both Vox diagnostic arms executed JavaScriptCore callbacks. Neither
updated replay used the CSS ratio shortcut. The six-second live proxy
check also had zero hits in 17 updates, 12 led by image invalidations.
It reached complete readiness with 83 headlines and exited zero,
as did the guard. The grid savings cannot explain BBC results.

| Input | SHA-256 |
|---|---|
| Original HTML | 2f0ab1aad595066568d5e92b4c652f82d7ccbd2922c610ab46a3cab697c18a4b |
| Pilot Vox | 6f7f5c784901c57233f1e3f18012e4921ab670954cf2d3e1a0d5886b964c1312 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 620a3c99351181a911b3dd51aaccc889a2342196426e99f6df1367a2b8dd7ee4 |
| Build inputs | b633ad7e11c466bc10d457c4fadcfa2e446c368e79144a1539f36770067eefd1 |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| fixed/manifest.json | 7c1252921b9ec617f317c28445703ff28815719e0d7b9cf1b6042be4226cb120 |
| refs/inputs.json | 02b7e2808ebdec622cb939e32ab7c96e5a85a3264b71b9382a8ff88d33e637d8 |
| paired/inputs.json | 703d7f527217f201e473851ceeee75a25971b7c24b037fbe00e482b8244319d8 |
| paired/runtime-libraries.json | 73ebb859fd376719abd73ad5bd17d6484a784dcf25b1021ebdcfd5f752c72fab |
| refs/vox-0/document.png | caf229ae12d39d05f3113b7d5cae06159b781fb955f6d021c970b4af0c0b1936 |
| refs/brave-0/document.png | 1331cbc57e8c988da2162a844db1e8eaedf7693c533a2192f77f2d8bbe8f024f |
| refs/firefox-0/document.png | 43c6a4f817dca33eed3c87e441f83b9d014f8fdaf3a85eff3aa4aa8ceec0f8a2 |
| after/document.png | 745ec3f61dc71fcf3e6878d8e1b316240ad2c51cb3a41b33f4e98d0dcc9e1d96 |

## Scrollable overflow

Commit 69367ca61 indexes containing blocks by layout ordinal for a
full document. One-based slots reserve zero for an absent group. Each
group preserves traversal order. The slot table is capped at 1 MiB.
Larger stores, out-of-range ordinals and subtree passes use a map.
The control sets `VOX_HASH_OVERFLOW_BOXES=1` on the same executable.
It still shares the new calling convention and lookup wrapper.

The same compiler and guard settings as above passed
layout/overflow_alignment_test.v in both memory modes with each switch
value. Coverage includes propagation, margins, translation and pointer
order for 80 interleaved entries across dense and sparse groups. The
diagnostic showed 4–5 dense groups per document with zero sparse ones
on the indexed path. Control used only the map.

An isolated preallocated test laid out 500 scroll containers with
two oversized children each at 1024×768. Calling-thread instructions
covered 30 iterations of collecting children and querying every slot
in the layout store. All four fresh processes counted 45060 entries.
Control 110264402, indexed 64499432 and 65716904, control 110227851
gave a 40.94% median reduction for collection and lookup alone.
Compilation, tests and guards exited zero. Temporary test SHA-256 was
1afbf695a50f305366b124fdbced9687af87db438b7d75c31e9cb7ac67f8f83d.

## Overflow comparison

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 16653260043 | 17046307906 | 14238830278 | 14246186479 |
| 2 | 16878566329 | 16873900590 | 14081541187 | 14098909316 |
| 3 | 16819238359 | 16654103688 | 14077037223 | 14079354846 |
| 4 | 16778824709 | 16813187681 | 14119815433 | 14129767132 |
| 5 | 16869171595 | 16844667875 | 14035866985 | 14045272419 |
| 6 | 16992225400 | 17017550506 | 14037145522 | 14037145522 |
| 7 | 16922073576 | 16796662769 | 14127065841 | 14129227173 |
| Median | 16869171595 | 16844667875 | 14081541187 | 14098909316 |

The second run covered 04:54:24–04:56:58 MSK with one-minute load
28.55–35.84 on the same host. The 33-unit build started at dee418ecd
with the index already in the checkout and verified the same build
inputs at 69367ca61. All 21 trial and kernel exits were zero. Each
engine matched its own reference and passed content checks. The
cross-browser difference remained 2,413,775 pixels. The guard adopted
79 processes without errors and sampled a peak of 922222592 bytes.
The driver and guard returned 1 for the unmet instruction target.

Vox used 0.15% fewer instructions at the median than the map control.
Four rounds favored the index. Variation exceeds this difference,
so these runs establish no reliable page speedup. Vox used 19.62% more
than Brave by median lower bound. The conservative ratio was 1.2145,
above both parity and the 0.90 target. This comparison measures launch
through capture on replay. It cannot establish live rendering latency.

Both updated replay diagnostics used 1405–1525 dense groups per pass
with zero sparse groups, over nine and ten passes. Control used only
the map over nine and eleven passes. All four executed JavaScriptCore
callbacks and matched the pilot Vox reference. The six-second live
proxy check used the dense index on all 22 passes. Fourteen updates
listed image invalidation first. JavaScriptCore callbacks ran, readiness
was complete with 83 headlines and browser and guard exited zero.

| Input | SHA-256 |
|---|---|
| Matched Vox | 8dfe14a0f7897a34e812831efb70cbd6766a825ba0d94bab8d8db2b7603445a3 |
| Build inputs | e54f450b7913bd6e81c4a500b80c59769984382fd4749a42d5908ee22a80c9c9 |
| boxpairs/inputs.json | 8edc27d3817a7a92eb9ade9708de79fd8f69aea238e3f4515979f1be4101385e |
| boxpairs/runtime-libraries.json | 6b85dcf47e2afc11b111bb25deb803a41e533fd8fc37b02d2b89b106149e720f |
| boxlive/document.png | 83c37610b52a12fc23fc2069c1fddfd6b08f7c294091e845e62b54bdbde0bad1 |

## Screenshot checks

For both builds, guarded `SCREENSHOT_REUSE_PRODUCTION=1 sh
compare_screenshots.sh svg-image-source-switch-same-size` was pixel
exact with exit zero. The default suite had seven exact passes and
canvas-text within tolerance (2033 differing pixels). Three failures
remained against upstream references, inline-node (6106), ordered-list
(2345) and text-decorations (9976). All four non-exact PNGs were byte
identical to their respective same-build control captures. Each default
suite, four-case control run and corresponding guard returned 1.
No reference or tolerance changed.
