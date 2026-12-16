# BBC empty image layers, 15 December 2026

Commit 4266e21f3 checks retained background and mask image keywords before
projecting layers. An attached SVG mask still takes precedence. Absent
values and nonempty comma lists containing only none can skip both CSS
mask paths. Mixed lists, serialized values and noncomma lists keep
the original handling. The query uses the effective animated property.

## Checks and protocol

The staged V compiler used -enable-globals -memory-limit 10G -cc clang
-skip-running for css/coordinating_value_queries_test.v and layout's
no_image_allocation_test.v, paint_color_context_demand_test.v and
css_gradient_mask_test.v. An initial layout compile caught a redundant
option unwrap. After correction all four ran with
VOX_TRACE_EMPTY_IMAGE_LAYERS=1 and again with VOX_RETAIN_IMAGE_LAYER_READS=1
under 3 GiB guards. Final compiler, test and guard exits were 0.

A six-second live capture and eight-worker prefetch used HTTP proxy
127.0.0.1:52610. tools/page_archive.py and tools/bbc_replay_clock.py
sealed 587 responses including a malformed Freight URL returning 404.
Original scripts ran at original origins over SOCKS/TLS replay without
forwarding. [Fixed Date increases timer activity](BBC_TIMER_WAKEUPS.md).

Exclusive coalition instructions cover fresh launch, window setup,
owned services and exited helpers through encoded document PNG. Vox ends
before writing the file. Brave brackets CDP delivery and Firefox brackets
WebDriver delivery. External services, GPU execution, replay, content audits
and teardown are excluded. Each launch used a private profile and cache,
retained OS caches, a 1024×768 document at 2× and two seconds to settle.
Browser drivers used 12 GiB guards with PID adoption.

tools/bbc_three_browser_instructions.py --pilot-only supplied unchanged
per-engine PNGs. Vox used 16664318919 instructions, Brave 158.1.100.62
used 14092045799–14116253227 and Firefox 162.0 used
48986365743–48990199423. All had 89 headlines and body text SHA-256
0d7784737a02c5ac2ca43a3766cba5190796b4ecfb674d5a1037e732ffa40215.
Vox decoded three visible images, Brave and Firefox two. All browsers,
driver and guard exited 0. Firefox has only this pilot.

## Matched comparison

tools/bbc_browser_instructions.py --repeat 7 --timeout 65 used the pilot
references and --control-vox-app Build/v/Vox.app under a publication
lease. A run_trial wrapper set VOX_RETAIN_IMAGE_LAYER_READS=1 only on
control and VOX_TRACE_EMPTY_IMAGE_LAYERS=1 only during discovery and
validation.

The same dirty production binary covered both modes. Production used
-prod -parallel-cc with 33 units. Source HEAD moved from 4266e21f3 to
68490b9eb during the build with identical build input SHA-256
723defe11c735b7039b12f7190c0980b6b6718ad5804f37b2019ae1bd63a3a7c.
Discovery used 17088849410 control and 17154743977 candidate instructions,
validation 17030642924 and 16991644050. All four exited 0 with exact
captures. Candidate traces reached 47000 and 42000 skips respectively.

Odd rounds ran left to right and even rounds in reverse. The 18-CPU
host had one-minute load averages from 13.03 to 126.27 during the rounds
(00:36:16–00:38:58 MSK), with concurrent builds.

| Round | Control | Direct check | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 16968684663 | 16832557230 | 14112422517 | 14113174120 |
| 2 | 16918180294 | 16817963448 | 14067440888 | 14078460103 |
| 3 | 16880780656 | 16866933128 | 14112385643 | 14140118604 |
| 4 | 16896459327 | 16910655833 | 14182203141 | 14201657966 |
| 5 | 16904137258 | 17155158808 | 14244183747 | 14252306407 |
| 6 | 16720477796 | 17499281133 | 14324768283 | 14330027587 |
| 7 | 16767639745 | 16958608333 | 14251897042 | 14253628634 |
| Median | 16896459327 | 16910655833 | 14182203141 | 14201657966 |

All 21 browser processes exited 0 and matched the pilot text and headline
counts. All 14 Vox images matched. Brave round 7 differed by 55228 pixels
in a 472×266 rectangle at (32,882). This trial, driver and guard exited 1.
No attempts were dropped or retried. Guard adoption recorded 19 pilot and
78 comparison PIDs without errors, peak RSS 2524348416 and 923926528 bytes.
Vox and Brave images differed by 2432557 of 3145728 pixels across engines.

The cohort fails acceptance. Four rounds regressed against control and
median launch cost rose 0.084%. Vox exceeded Brave's lower median by
19.24%, with a worst ratio of 17499281133 / 14067440888 = 1.244.
There is no demonstrated launch improvement or elapsed time result.

## Live diagnostics and regressions

Both six-second live captures through the same proxy reached complete
with 89 headlines. Audit data showed initialized JavaScriptCore and
timer logs confirmed callback dispatch. Both browser and guard exits were 0.

Four more fresh live captures enabled VOX_DIAGNOSTIC_LOAD_STAGES,
VOX_DIAGNOSTIC_THREAD_LOAD_STAGES and VOX_PROFILE_INSTRUCTIONS.
These are calling-thread counts for paint_projection with instrumentation.
Live resources and the number of passes can vary.

| Mode | Passes | Median instructions per pass | Browser and guard exit |
| --- | ---: | ---: | ---: |
| Control | 20 | 69291425.0 | 0 |
| Direct check | 16 | 67270071.5 | 0 |
| Direct check | 12 | 67228481.5 | 0 |
| Control | 14 | 69234822.0 | 0 |

Both direct checks showed lower typical projection cost. The full launch
results above leave the net effect unresolved.

SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh passed seven
cases exactly and canvas-text within tolerance (2033 different pixels).
Failures were inline-node (6106), ordered-list (2345) and text-decorations
(9976). Running those four nonexact cases with the control produced
byte-identical PNGs for each. Both commands and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
| --- | --- |
| Original HTML | 6caa14773941a75e499624e804addf5ddb00fb34244b5b6a7d428b8b46be17ee |
| Pilot Vox | 659da304a3e67e0ca3724b08f0b5474fbb224e65c57048f94be27752bafca77c |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 64df9c9c1d2383e3f97e2a098485007721e541a05000403c25e91921b29859d2 |
| fixed/manifest.json | 0effdc26c1caa1f6bfe92bddcd89894af68a4f758e508dc9287cf9f65f0ab646 |
| tri/inputs.json | 88c2faa6664cad9f71a5b792f07a9ee0d6382d57f613a5332cc5de33116424cc |
| paired/inputs.json | 0f52722a6726e8ce289334d9cf89e53f4cb7c5aa7e48b0f2118bd899831ad652 |
| paired/runtime-libraries.json | a51fd4a9059a7a2615551bd9456899a1a36e9d864b44c3bbb7f5ce546236bdf1 |
| tri/vox-0/document.png | c96403ec8e01a14abf28305519709b2feeecf9da919b4ca875f1a133fcd9eddf |
| tri/brave-0/document.png | 65fc36558825b5540ac365295732865b0ce554fe80ece2194a50c408a4f094f2 |
| tri/firefox-0/document.png | 1c3f91fe6cd592d3d3aa8d7efe864c54888ee94505256cf159da4e0ae3fe909f |
| paired/pair-7-brave/document.png | b1364f902508d251fd4928027bffb62f49a89373737251345a75f9057346167d |
| after/document.png | 2ac204a0805b2145d292af496e95197944bb980b41a928be46fea87f40a3d0b2 |
