# BBC overflow layout, 14 December 2026

Commit 4777aa2df resolves normal-flow child margins and unions line
fragments into alignment bounds only for scroll containers. Only these
boxes use those bounds to calculate overflow from end padding. Visible
overflow from actual fragments and descendant border boxes still
propagates through non-scrolling parents.

## Workload

A fresh six-second live capture used HTTP proxy 127.0.0.1:52610.
A second live launch under sample showed scrollable overflow measurement
in the layout stacks. A private resource cache and eight-worker proxy
prefetch supplied tools/page_archive.py and tools/bbc_replay_clock.py.
The sealed archive has 581 responses including the malformed Freight
URL's 404. Original scripts ran through original-origin SOCKS/TLS replay
without forwarding. Date was fixed at response time, which amplifies
[timer activity](BBC_TIMER_WAKEUPS.md). Each trial launched fresh with
a private empty profile and cache, a 1024×768 document at 2× and two
seconds to settle. OS filesystem and shader caches were retained.

The guarded tools/bbc_browser_instructions.py --capture-reference --repeat 1
pilot used host callback, instruction stage and layout diagnostics.
Vox recorded 23263858979 instructions and Brave 14479318613–14482789356.
Both browsers, driver and guard exited zero. An attempted one-pair query
diagnostic exited 2 at argument validation before launching browsers.
A separate --capture-reference --reference-engine vox diagnostic exited
zero and matched the original Vox PNG. It counted 4582 DOM queries,
including 2463 childNodes and 780 cssSheet calls. No diagnostic counts
enter the medians and both original references remained unchanged.

| Input | SHA-256 |
| --- | --- |
| Original HTML | a962dbddb58016eff8ae75277ad0a95adc709d3fd03cb1a81203807a97d84825 |
| Fixed manifest | e242dc2ba37e7f55a345fe82792f28b25bb13eba9f5625c7b4861a0535221e93 |
| Pilot Vox | 67523ea2d547956d031f12b314391f59974f003210c58828a42d64ce568b9450 |
| Vox reference | a7ed88de8eacae082cd43cd9efcca2d4e0dd991e4729ec9e9cf13b6855f753e2 |
| Brave reference | 9eb650101fb4e513f5909db1d415e470539ca482214a5dd4d586ab109612175d |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |

## Method

The driver used --archive, --output, --timeout 65, --repeat 7,
--control-vox-app Build/v/Vox.app, --expected-vox and --expected-brave.
A run_trial wrapper set VOX_RETAIN_UNUSED_ALIGNMENT_BOUNDS=1 only on
control. Both arms use the same cached scroll-container flag. Only
discovery and validation enabled overflow, timer and instruction logging.
Input hashes were checked throughout with a canonical bundle lease.
The 12 GiB guard used the driver's --memory-guard-registry file for
--adopt-pids-from.

Exclusive coalition counts include startup, window and target setup,
exited helpers and owned services through encoded document PNG availability.
Vox stops before file write. Brave brackets CDP delivery. Replay, audits,
teardown, GPU execution and outside services are excluded. This measures
whole workflow instructions, including script execution.

Separate discovery recorded 79564809 main-thread instructions across
six overflow passes for control and 91553122 across eight for candidate.
Validation recorded 106409259 across eight and 81178713 across seven.
The first passes alone cost 13301125 and 13274585 for control versus
11492620 and 11358769 for candidate. Both candidate runs logged skipped
alignment bounds on BBC. Varying pass counts limit attribution.

## Alternating rounds

| Round | Control | Candidate | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 18579858286 | 18095027872 | 14601189938 | 14615418861 |
| 2 | 18346891206 | 18322193173 | 14290944015 | 14303423864 |
| 3 | 18644065837 | 18426552604 | 14421224707 | 14444940185 |
| 4 | 18621241549 | 18792405882 | 14321191291 | 14350017005 |
| 5 | 18544885020 | 18707130829 | 14466200174 | 14491680890 |
| 6 | 18612420493 | 18546949482 | 14325749277 | 14329150100 |
| 7 | 18618030172 | 18505544835 | 14420142465 | 14420142465 |

The median fell from 18612420493 to 18505544835 (0.57%). Five rounds
improved and rounds four and five regressed. Both Brave interval medians
were 14420142465. The candidate median was 28.33% higher and worst Vox
divided by lowest Brave was 1.31499. The overall change is within trial
variation. The per-pass measurements do not explain the entire difference.

Every content audit passed with 87 headlines and body SHA-256
ba64030b480943178f5bf66cd80bb76817aa229d521f0be3cd51dfccbbc6e1f4.
Vox matched every reference. Brave rounds two and four differed by
314842 and 188 pixels. All kernel exits were zero and only those two
trial verdicts failed. The reference PNGs differ across engines by
2436883 of 3145728 pixels. Vox decoded three visible images and Brave
two. This cohort fails the pixel and instruction gates.

Driver and guard exited 1 with 77 adopted processes, no adoption error
and peak sampled RSS 933150720 bytes. The 18-CPU host saw one-minute
load 10.18–16.87 at trial starts during 18:45:35–18:47:38 MSK.
Both arms used one -prod parallel C build with 33 units, built from
dirty fce99898d with this change before commit. The marker in both
diagnostic candidate runs confirmed inclusion.

| Input | SHA-256 |
| --- | --- |
| Vox | 2c63266a2d370fdc29c8e30ae569a2c25231d9e881e46ef17b9cfa15fdb49a7a |
| Build inputs | 79f3d1412b1eb97102edb634dbe333e640a3ccb47fca2dd3a07f1def3f68e7fb |
| Runtime library manifest | 855ef61d1c6a19d262129ec129012c8434b69c4477f020c053b53eb06e28b8ce |
| Benchmark inputs | b648ed277509cbb8d7492a7d012918d7c7ed99f739befc22e471afff3038df09 |

## Separate checks

The same build's guarded tools/bbc_three_browser_instructions.py
--pilot-only trial measured Vox 18423055608, Brave 14312035017–14313567374
and Firefox 162.0 through WebDriver PNG delivery 48141069875–48153770082.
All content audits passed, browser trials, driver and guard exited zero,
and Vox matched its original PNG. Brave differed by 188 pixels.
Firefox decoded two visible images and had no prior reference on this
fixture. Its executable SHA-256 was
6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c
and its pilot PNG was
b621bc7d8b68e52c5368d6f2d21f82b450973c59ab191e12f85b2caa6d9c2433.

The six-second live proxy candidate capture at 1024×768 and 2× logged
the shortcut and reached complete with 87 headlines and 121 images.
Browser and guard exited zero. Both live and replay selected and ran
JavaScriptCore with native timer dispatch. Vox reported Arial unavailable
for BBCReithSans-fallback. NGAS dotcom-bootstrap.js failed CORS and
timed out live. Live timing was not controlled.

V 0.5.3 4f0af06 compiled with -memory-limit 10G -enable-globals -d vox_ui2
-w -skip-running -o CHECK, default GC, repository and Build/v/modules
on the module path. Tests ran under 3 GiB guards. The initial test used
an unavailable internal layout record in both modes. The committed
layout/overflow_alignment_test.v checks the published paintable geometry
and passed in both modes. The three overflow cases in
layout/document_tree_builder_test.v passed with -run-only.

layout/smooth_scroll_operations_test.v initially failed in both modes
because the test sampled before the distance-dependent animation finished.
a94493c11 samples until scrollend with a bounded loop and retains the
position, event-count and promise assertions. Both modes then passed.
Final compilers, focused tests and guards exited zero.

Guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh matched
seven upstream images. The four differences were inline-node 6106 pixels,
ordered-list 2345, text-decorations 9976 and canvas-text 2033. The same
four cases with VOX_RETAIN_UNUSED_ALIGNMENT_BOUNDS=1 produced byte-identical
actual PNGs. Both comparisons and guards exited 1.
