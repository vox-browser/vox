# BBC border radius projection, 14 December 2026

Commit 22b9e23c9 skips length and font metric setup for initial square
corners. Rounded corners share one length context. Chromium geometry
keeps layout dimensions for percentages and overflow clips, recalculating
the border constraints only when snapping changes the size.

**Paint projection cost less per pass in two diagnostics.** The seven-round
launch comparison did not establish a consistent improvement. Brave still
used fewer instructions in every round.

## Protocol

A six-second live check and eight-worker prefetch used HTTP proxy
127.0.0.1:52610. tools/page_archive.py and tools/bbc_replay_clock.py
sealed 574 responses including the malformed Freight URL's 404.
Original-origin SOCKS/TLS replay had no forwarding and retained author
scripts. The fixed Date [amplifies timer work](BBC_TIMER_WAKEUPS.md).

Guarded tools/bbc_browser_instructions.py --capture-reference --repeat 1
recorded diagnostic Vox 26128005907 and Brave 14828881980–14834440515
instructions. The reference used the production build verified at
fbc1c03ee. Trials, driver and guard exited zero. Only its PNGs served as
references.

The same driver used --repeat 7 --timeout 65 --control-vox-app Build/v/Vox.app
with --expected-vox and --expected-brave. A run_trial wrapper set
VOX_RETAIN_RADIUS_CONTEXTS=1 only on control. This restores context
creation for square corners and separate resolution of layout and paint
radii for rounded Chromium boxes. Both arms share the per-corner context
in the fixed-point path, so that change receives no measurement credit.
Both leased the same production -prod parallel C build with 33 units,
dirty 22b9e23c9 verified at f25ca8e85. Vox used JavaScriptCore with
observed timer dispatch. Brave 158.1.100.62 used V8.

Fresh processes and empty private profiles and caches, 1024×768 at 2×,
two seconds to settle, OS filesystem and shader caches retained. Exclusive
coalition counters cover startup, window and target setup, owned services
and exited helpers through encoded document PNG availability. Vox stops
before file write. Brave brackets CDP delivery. External replay, content
audits, teardown, GPU execution and outside services are excluded.

## Separate diagnostics

Only discovery and validation enabled radius, timer, layout and
instruction-stage logging during the comparison. Candidate logged at least
15000 and 17000 square-corner shortcuts respectively. Neither control
logged skips.

| Calling-thread paint_projection | Passes | Total instructions | Median per pass |
| --- | ---: | ---: | ---: |
| Discovery control | 9 | 662769869 | 72997985 |
| Discovery candidate | 7 | 487502813 | 68220486 |
| Validation control | 9 | 659592082 | 72511764 |
| Validation candidate | 8 | 557534923 | 69152906.5 |

Median per-pass counts fell 6.54% and 4.63%. The stage projects committed
layout into paint boxes and excludes raster. Different pass counts prevent
assigning the full change in totals to the shortcut.

## Unprofiled launch instructions

| Round | Control | Candidate | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 18138270776 | 17930668667 | 14855458498 | 14878500969 |
| 2 | 18044487190 | 18175202534 | 14350973992 | 14363059641 |
| 3 | 18160448893 | 17881769822 | 14311014836 | 14315512923 |
| 4 | 17936037366 | 18020354663 | 14371406204 | 14375197422 |
| 5 | 17638679683 | 17841818923 | 14294711538 | 14298447452 |
| 6 | 17998880957 | 17833447372 | 14415454066 | 14419789981 |
| 7 | 17732058544 | 18068829965 | 14350575650 | 14378260844 |

Medians were 17998880957, 17930668667 and 14350973992–14375197422.
Candidate used 0.38% fewer instructions than control and 24.94% more
than Brave's lower median. Highest candidate divided by lowest Brave
was 1.27146. The 10% gate failed. Rounds one, three and six improved.
The other four regressed. The median paired difference was an increase
of 84317297 instructions. The 18-CPU host saw one-minute load 70.79–130.48
at trial starts during 21:17:48–21:20:58 MSK. Control variation exceeded
the difference between medians.

All 21 browser and kernel exits were zero. Every capture matched its
engine's reference, with 86 headlines and body SHA-256
5230b4718a282526064d82460921ddde7f76beb274ea70827a5c37765e4224bd.
Vox decoded three visible images and Brave two. The references differed
by 2424841 of 3145728 pixels. Driver and guard exited 1 with 80 adopted
processes, no adoption error and 918896640 bytes peak sampled RSS.

## Other checks

Guarded tools/bbc_three_browser_instructions.py --pilot-only measured
Vox 18383535080, Brave 14267218810–14282076581 and Firefox 162.0
47283841139–47286265205. Vox and Brave reproduced the reference PNGs.
Firefox decoded two visible images and established its own reference.
One pilot provides no Firefox median. Trials, driver and guard exited zero.

The live six-second proxy check reached complete with 87 headlines,
JavaScriptCore timer dispatch and at least 39000 square-corner skips.
The NGAS bootstrap failed CORS and timed out. Browser and guard exited
zero. The initial live check saw 86 headlines. These are path checks
only and do not establish a live timing improvement.

V 0.5.3 4f0af06 used -memory-limit 10G -cc clang -enable-globals -d vox_ui2
-w -skip-running -o CHECK with repository and Build/v/modules on the module
path. Separate 3 GiB guards ran layout/chromium_border_radius_test.v under
-prealloc -gc none and layout/chromium_snapped_radius_constraint_test.v
under default GC and -prealloc -gc none, each in both modes. A first
projection test assumed a 25.5 CSS pixel element yielded a 25.5-unit
border box. Both modes returned a 38.5 radius instead of 13 and exited 1
in both configurations. The revised projection test supplies explicit
layout dimensions and separately checks the 13 painted and 12.75 clip
radii. The existing end-to-end tests still check display-list output
at 1× and 2×. Final compilers, tests and guards exited zero.

Guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh passed
seven of eleven cases. Differences against upstream were inline-node 6106,
ordered-list 2345, text-decorations 9976 and canvas-text 2033 pixels.
Rerunning those four with VOX_RETAIN_RADIUS_CONTEXTS=1 produced
byte-identical PNGs. Both scripts and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
| --- | --- |
| Replay HTML | 62fe3f1feadac9e33414e6bdfa201d53f9149f9eda15d365a021d6c20ed44f20 |
| Vox refs | 8076a150b59e0716319a7b5ac1e8009756fe2de3985ea6b31eb7596529efb59a |
| Vox paired | 067ff7b88c67561eca28209cd619bdbe1cabc899438ecc310b5ce454dd7aab3b |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| fixed/manifest.json | 0c5e4dfe2892e06f78a7ee40976a709f5deda6f03e668a9ae635310f9f6a10ba |
| paired/inputs.json | 1a0d0538b52439787fb473c7681da08d0327b0745d6d67f4a722daa942e0389a |
| paired/runtime-libraries.json | 56980a467772092389a9c33bdd395647b56b2cccfcad9e857f025bd97f8ed65b |
| refs/pair-1-vox/document.png | 7c4b03cd3565a1ce0b1dde4970afca6b6afa28731643c15a6db7ee30be7e3c6e |
| refs/pair-1-brave/document.png | b8687c1557946615f0a758cd76261f1f93968b8482ce2043b5973633fac1deaf |
| tri/firefox-0/document.png | 55cf0fe7df1a58a76530b2017ab5f62be6b94302aae9f58ee95aea336c1e8b95 |
